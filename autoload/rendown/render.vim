vim9script

import autoload 'rendown/inline.vim'
import autoload 'rendown/parser.vim'

const TYPES = {
    rendown_h1: 'RendownH1', rendown_h2: 'RendownH2', rendown_h3: 'RendownH3',
    rendown_h4: 'RendownH4', rendown_h5: 'RendownH5', rendown_h6: 'RendownH6',
    rendown_bullet: 'RendownBullet',
    rendown_unchecked: 'RendownUnchecked',
    rendown_checked: 'RendownChecked',
    rendown_progress: 'RendownProgress',
    rendown_checked_text: 'RendownCheckedText',
    rendown_code: 'RendownCode',
    rendown_code_label: 'RendownCodeLabel',
    rendown_dash: 'RendownDash',
    rendown_quote: 'RendownQuote',
    rendown_bold: 'RendownBold',
    rendown_italic: 'RendownItalic',
    rendown_bolditalic: 'RendownBoldItalic',
    rendown_strike: 'RendownStrike',
    rendown_mark: 'RendownMark',
    rendown_code_span: 'RendownCodeSpan',
    rendown_math: 'RendownMath',
    rendown_link: 'RendownLink',
    rendown_table: 'RendownTableBorder',
    rendown_table_head: 'RendownTableHead',
}
const INLINE_TYPES = {
    bold: 'rendown_bold', italic: 'rendown_italic', bolditalic: 'rendown_bolditalic',
    strike: 'rendown_strike', mark: 'rendown_mark', code: 'rendown_code_span',
    math: 'rendown_math', link: 'rendown_link', image: 'rendown_link',
}
const TYPE_NAMES = keys(TYPES)
var callout_types: list<string> = []
const MATCH_VAR = 'rendown_match'

for [name, hl] in items(TYPES)
    if empty(prop_type_get(name))
        prop_type_add(name, {highlight: hl})
    endif
endfor

# Collects what one Draw() puts on screen.  A class, since passing a
# Dictionary to a function makes Vim walk all of it to check its type.
class Frame
    var bufnr: number
    var doc: parser.Doc
    var cfg: dict<any>
    var reveal: dict<bool>
    var width: number
    public var top: number = 0
    public var bot: number = 0
    var conceal: list<list<number>> = []
    var props: list<list<any>> = []
    var signs: list<dict<any>> = []

    def new(this.bufnr, this.doc, this.cfg, this.reveal, this.width)
    enddef

    # Nodes can stick out of the range, and props out there would never get
    # cleared.
    def InRange(lnum: number): bool
        return lnum >= this.top && lnum <= this.bot
    enddef

    def Sign(lnum: number, text: string, hl: string)
        var t = trim(text)
        if !this.cfg.sign.enabled || t == '' || !this.InRange(lnum)
            return
        endif
        var name = 'rendown_' .. hl .. '_' .. str2list(t)->join('_')
        if empty(sign_getdefined(name))
            sign_define(name, {text: t, texthl: hl})
        endif
        this.signs->add({
            buffer: this.bufnr, group: 'rendown', name: name, lnum: lnum,
            priority: this.cfg.sign.priority,
        })
    enddef

    def Revealed(lnum: number): bool
        return has_key(this.reveal, lnum)
    enddef

    def Hide(lnum: number, col: number, end_col: number)
        if end_col > col && this.InRange(lnum) && !this.Revealed(lnum)
            this.conceal->add([lnum, col, end_col - col])
        endif
    enddef

    def Icon(lnum: number, col: number, text: string, type: string)
        if text != '' && this.InRange(lnum) && !this.Revealed(lnum)
            this.props->add([lnum, col, {type: type, text: text}])
        endif
    enddef

    def Highlight(lnum: number, col: number, end_col: number, type: string)
        if end_col > col && this.InRange(lnum)
            this.props->add([lnum, col, {type: type, end_col: end_col}])
        endif
    enddef

    def After(lnum: number, text: string, type: string, align: string = 'after')
        if text != '' && this.InRange(lnum)
            this.props->add([lnum, 0, {type: type, text: text, text_align: align}])
        endif
    enddef
endclass

def Line(bufnr: number, lnum: number): string
    return get(getbufline(bufnr, lnum), 0, '')
enddef

def LineEnd(bufnr: number, lnum: number): number
    return len(Line(bufnr, lnum)) + 1
enddef

def Heading(f: Frame, n: dict<any>)
    var cfg = f.cfg
    var type = 'rendown_h' .. n.level
    f.Hide(n.lnum, n.col, n.text_col)
    var icon = get(cfg.heading.icons, n.level - 1, '')
    f.Icon(n.lnum, n.col, icon, type)
    f.Highlight(n.lnum, n.text_col, LineEnd(f.bufnr, n.lnum), type)
    f.Sign(n.lnum, icon, 'RendownH' .. n.level)
enddef

def Setext(f: Frame, n: dict<any>)
    var cfg = f.cfg
    var type = 'rendown_h' .. n.level
    var text = Line(f.bufnr, n.lnum)
    var col = len(matchstr(text, '^\s*')) + 1
    var icon = get(cfg.heading.icons, n.level - 1, '')
    if !f.Revealed(n.underline)
        f.Icon(n.lnum, col, icon, type)
    endif
    f.Sign(n.lnum, icon, 'RendownH' .. n.level)
    f.Highlight(n.lnum, col, len(text) + 1, type)
    f.Hide(n.underline, 1, LineEnd(f.bufnr, n.underline))
enddef

def Bullet(f: Frame, n: dict<any>)
    var cfg = f.cfg
    if has_key(n, 'checkbox') && cfg.checkbox.enabled
        var cb = n.checkbox
        f.Hide(n.lnum, n.col, cb.end_col + 1)
        var icon = get(cfg.checkbox.icons, cb.state, '')
        f.Icon(n.lnum, n.col, icon, 'rendown_' .. cb.state)
        if cb.state == 'checked'
            var eol = LineEnd(f.bufnr, n.lnum)
            f.Highlight(n.lnum, cb.end_col + 1, eol, 'rendown_checked_text')
        endif
    elseif cfg.bullet.enabled && !empty(cfg.bullet.icons)
        var icons = cfg.bullet.icons
        f.Hide(n.lnum, n.col, n.col + 1)
        f.Icon(n.lnum, n.col, icons[n.level % len(icons)], 'rendown_bullet')
    endif
enddef

def Code(f: Frame, n: dict<any>)
    var cfg = f.cfg
    var body = getbufline(f.bufnr, n.start + 1, n.closed ? n.end - 1 : n.end)
    var label = n.lang == '' ? '' : cfg.code.label .. n.lang
    var width = max([cfg.code.min_width, strdisplaywidth(label)]
        + body->mapnew((_, l) => strdisplaywidth(l)))
    width += cfg.code.pad_right
    for lnum in range(max([n.start, f.top]), min([n.end, f.bot]))
        var text = Line(f.bufnr, lnum)
        var shown = strdisplaywidth(text)
        var is_fence = lnum == n.start || (n.closed && lnum == n.end)
        if is_fence && !f.Revealed(lnum)
            f.Hide(lnum, n.col, len(text) + 1)
            shown = strdisplaywidth(strpart(text, 0, n.col - 1))
            if lnum == n.start && label != ''
                f.Icon(lnum, n.col, label, 'rendown_code_label')
                shown += strdisplaywidth(label)
            endif
        endif
        f.Highlight(lnum, 1, len(text) + 1, 'rendown_code')
        f.After(lnum, repeat(' ', width - shown), 'rendown_code')
    endfor
enddef

def Dash(f: Frame, n: dict<any>)
    var cfg = f.cfg
    f.Hide(n.lnum, n.col, LineEnd(f.bufnr, n.lnum))
    if !f.Revealed(n.lnum)
        # Concealed text still takes up room, and the last column stays empty.
        var raw = strdisplaywidth(Line(f.bufnr, n.lnum))
        var count = cfg.dash.width > 0 ? cfg.dash.width : f.width - raw - 1
        f.After(n.lnum, repeat(cfg.dash.icons, count), 'rendown_dash')
    endif
enddef

# Callouts can be added by the user with any highlight group, so their prop
# types are made on first use.
def CalloutType(hl: string): string
    var name = 'rendown_callout_' .. hl
    if empty(prop_type_get(name))
        prop_type_add(name, {highlight: hl})
        callout_types->add(name)
    endif
    return name
enddef

def CalloutKind(f: Frame, name: string): dict<any>
    return f.cfg.callout.enabled ? get(f.cfg.callout.kinds, name, {}) : {}
enddef

def Quote(f: Frame, n: dict<any>)
    var cfg = f.cfg
    var kind = CalloutKind(f, n.callout)
    var type = empty(kind) ? 'rendown_quote' : CalloutType(kind.hl)
    for col in n.cols
        f.Hide(n.lnum, col, col + 1)
        f.Icon(n.lnum, col, cfg.quote.icons, type)
    endfor
enddef

def Callout(f: Frame, n: dict<any>)
    var kind = CalloutKind(f, n.name)
    if empty(kind)
        return
    endif
    var type = CalloutType(kind.hl)
    var eol = LineEnd(f.bufnr, n.lnum)
    var icon = get(f.cfg.callout.icons, n.name, get(kind, 'icon', ''))
    var custom = n.text_col < eol
    var label = (icon == '' ? '' : icon .. ' ') .. (custom ? '' : kind.title)
    f.Hide(n.lnum, n.col, n.text_col)
    f.Icon(n.lnum, n.col, label, type)
    f.Highlight(n.lnum, n.text_col, eol, type)
enddef

# Byte columns of the pipes that separate cells, skipping escaped ones and
# those inside code spans.
def Pipes(text: string): list<number>
    var cols: list<number> = []
    var in_code = false
    var i = 0
    while i < len(text)
        var c = text[i]
        if c == '\\'
            i += 2
            continue
        elseif c == '`'
            in_code = !in_code
        elseif c == '|' && !in_code
            cols->add(i + 1)
        endif
        i += 1
    endwhile
    return cols
enddef

# Redraws a row with box-drawing characters of the same widths, so the
# border lines up with the cells.  `ends` holds the left, middle and right
# junctions.
def Border(text: string, ends: string, horizontal: string): string
    var pipes = Pipes(text)
    if empty(pipes)
        return ''
    endif
    var junctions = split(ends, '\zs')
    var lead = matchend(text, '^\s*')
    var out = repeat(' ', strdisplaywidth(strpart(text, 0, lead)))
    var col = lead + 1
    var last = pipes[-1]
    for ch in split(text[lead :], '\zs')
        if col > last
            break
        endif
        if index(pipes, col) >= 0
            out ..= col == lead + 1 ? junctions[0]
                : col == last && text[col :] !~ '\S' ? junctions[2]
                : junctions[1]
        else
            out ..= repeat(horizontal, strdisplaywidth(ch))
        endif
        col += len(ch)
    endfor
    return out
enddef

def IsTableRow(f: Frame, lnum: number): bool
    if lnum > f.doc.n
        return false
    endif
    for node in f.doc.nodes[lnum]
        if node.kind == 'table_delim' || node.kind == 'table_row' && node.lnum == lnum
            return true
        endif
    endfor
    return false
enddef

def TableRow(f: Frame, n: dict<any>)
    var cfg = f.cfg.table
    var text = Line(f.bufnr, n.lnum)
    var pipes = Pipes(text)
    # Concealed inline markup would make its cell narrower than the others;
    # pad it back at the pipe that closes the cell.
    var pad: dict<number> = {}
    for it in InlineItems(f, text)
        var w = 0
        for [s, e] in it.hide
            w += strdisplaywidth(strpart(text, s - 1, e - s))
        endfor
        if it.kind == 'link' || it.kind == 'image'
            w -= strdisplaywidth(get(f.cfg.link.icons, it.kind, ''))
        endif
        for [s, e, sym] in get(it, 'subs', [])
            w += strdisplaywidth(strpart(text, s - 1, e - s)) - strdisplaywidth(sym)
        endfor
        var close = pipes->copy()->filter((_, c) => c >= it.hide[-1][1])
        if !empty(close)
            pad[close[0]] = get(pad, close[0], 0) + w
        endif
    endfor
    for col in pipes
        f.Hide(n.lnum, col, col + 1)
        f.Icon(n.lnum, col, repeat(' ', get(pad, col, 0)), 'rendown_table')
        f.Icon(n.lnum, col, cfg.icons.vertical, 'rendown_table')
    endfor
    if get(n, 'head', false)
        f.Highlight(n.lnum, 1, len(text) + 1, 'rendown_table_head')
        if cfg.border
            f.After(n.lnum, Border(text, cfg.icons.top, cfg.icons.horizontal),
                'rendown_table', 'above')
        endif
    endif
    if cfg.border && !IsTableRow(f, n.lnum + 1)
        f.After(n.lnum, Border(text, cfg.icons.bottom, cfg.icons.horizontal),
            'rendown_table', 'below')
    endif
enddef

def TableDelim(f: Frame, n: dict<any>)
    var cfg = f.cfg.table
    var text = Line(f.bufnr, n.lnum)
    f.Hide(n.lnum, 1, len(text) + 1)
    var border = Border(text, cfg.icons.middle, cfg.icons.horizontal)
    f.Icon(n.lnum, 1, border, 'rendown_table')
enddef

def InlineItems(f: Frame, text: string): list<dict<any>>
    var cfg = f.cfg
    return inline.Parse(text)->filter((_, it) =>
        it.kind == 'code' ? cfg.code_span.enabled
        : it.kind == 'math' ? cfg.math.enabled
        : it.kind == 'link' || it.kind == 'image' ? cfg.link.enabled
        : cfg.emphasis.enabled)
enddef

def Inline(f: Frame, lnum: number)
    var cfg = f.cfg
    for it in InlineItems(f, Line(f.bufnr, lnum))
        var kind = it.kind
        for [s, e] in it.hide
            f.Hide(lnum, s, e)
        endfor
        var type = INLINE_TYPES[kind]
        if kind == 'link' || kind == 'image'
            f.Icon(lnum, it.hide[0][0], get(cfg.link.icons, kind, ''), type)
        endif
        for [s, e, sym] in get(it, 'subs', [])
            f.Hide(lnum, s, e)
            f.Icon(lnum, s, sym, type)
        endfor
        f.Highlight(lnum, it.text[0], it.text[1], type)
    endfor
enddef

export def Clear(bufnr: number)
    var last = max([1, getbufinfo(bufnr)[0].linecount])
    prop_remove({types: TYPE_NAMES + callout_types, bufnr: bufnr, all: true}, 1, last)
    sign_unplace('rendown', {buffer: bufnr})
enddef

export def ClearWindow(winid: number)
    var id = getwinvar(winid, MATCH_VAR, 0)
    if id > 0
        silent! matchdelete(id, winid)
    endif
    setwinvar(winid, MATCH_VAR, 0)
enddef

# Props are per buffer, so all visible ranges are drawn in one go.  Drawing
# window by window would double them up where windows overlap.
export def Draw(
        bufnr: number, cfg: dict<any>, doc: parser.Doc,
        ranges: list<list<number>>, reveal: dict<bool>, width: number
): list<list<number>>
    var f = Frame.new(bufnr, doc, cfg, reveal, width)
    for [top, bot] in ranges
        f.top = top
        f.bot = bot
        for n in parser.Range(doc, top, bot + 1)
            var first = has_key(n, 'start') ? n.start : n.lnum
            var last = has_key(n, 'end') ? n.end : get(n, 'underline', n.lnum)
            if last < top || first > bot
                continue
            endif
            var kind = n.kind
            if kind == 'heading' && cfg.heading.enabled
                Heading(f, n)
            elseif kind == 'setext' && cfg.heading.enabled
                Setext(f, n)
            elseif kind == 'bullet'
                Bullet(f, n)
            elseif kind == 'code' && cfg.code.enabled
                Code(f, n)
            elseif kind == 'dash' && cfg.dash.enabled
                Dash(f, n)
            elseif kind == 'quote' && cfg.quote.enabled
                Quote(f, n)
            elseif kind == 'callout'
                Callout(f, n)
            elseif kind == 'table_row' && cfg.table.enabled
                TableRow(f, n)
            elseif kind == 'table_delim' && cfg.table.enabled
                TableDelim(f, n)
            endif
        endfor
        for lnum in range(top, min([bot, doc.n]))
            if !parser.IsLiteral(doc, lnum)
                Inline(f, lnum)
            endif
        endfor
    endfor

    Clear(bufnr)
    for [lnum, col, opts] in f.props
        opts.bufnr = bufnr
        prop_add(lnum, col, opts)
    endfor
    sign_placelist(f.signs)
    return f.conceal
enddef

export def Conceal(winid: number, positions: list<list<number>>)
    ClearWindow(winid)
    if !empty(positions)
        var id = matchaddpos('Conceal', positions, 10, -1, {window: winid, conceal: ''})
        setwinvar(winid, MATCH_VAR, id)
    endif
enddef
