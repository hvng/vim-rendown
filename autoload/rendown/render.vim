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
    rendown_link: 'RendownLink',
}
const INLINE_TYPES = {
    bold: 'rendown_bold', italic: 'rendown_italic', bolditalic: 'rendown_bolditalic',
    strike: 'rendown_strike', mark: 'rendown_mark', code: 'rendown_code_span',
    link: 'rendown_link', image: 'rendown_link',
}
const TYPE_NAMES = keys(TYPES)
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
    var cfg: dict<any>
    var reveal: dict<bool>
    var width: number
    public var top: number = 0
    public var bot: number = 0
    var conceal: list<list<number>> = []
    var props: list<list<any>> = []

    def new(this.bufnr, this.cfg, this.reveal, this.width)
    enddef

    # Nodes can stick out of the range, and props out there would never get
    # cleared.
    def InRange(lnum: number): bool
        return lnum >= this.top && lnum <= this.bot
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

    def After(lnum: number, text: string, type: string)
        if text != '' && this.InRange(lnum)
            this.props->add([lnum, 0, {type: type, text: text, text_align: 'after'}])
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
    f.Icon(n.lnum, n.col, get(cfg.heading.icons, n.level - 1, ''), type)
    f.Highlight(n.lnum, n.text_col, LineEnd(f.bufnr, n.lnum), type)
enddef

def Setext(f: Frame, n: dict<any>)
    var cfg = f.cfg
    var type = 'rendown_h' .. n.level
    var text = Line(f.bufnr, n.lnum)
    var col = len(matchstr(text, '^\s*')) + 1
    if !f.Revealed(n.underline)
        f.Icon(n.lnum, col, get(cfg.heading.icons, n.level - 1, ''), type)
    endif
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

def Quote(f: Frame, n: dict<any>)
    var cfg = f.cfg
    for col in n.cols
        f.Hide(n.lnum, col, col + 1)
        f.Icon(n.lnum, col, cfg.quote.icons, 'rendown_quote')
    endfor
enddef

def Inline(f: Frame, lnum: number)
    var cfg = f.cfg
    for it in inline.Parse(Line(f.bufnr, lnum))
        var kind = it.kind
        var on = kind == 'code' ? cfg.code_span.enabled
            : kind == 'link' || kind == 'image' ? cfg.link.enabled
            : cfg.emphasis.enabled
        if !on
            continue
        endif
        for [s, e] in it.hide
            f.Hide(lnum, s, e)
        endfor
        var type = INLINE_TYPES[kind]
        if kind == 'link' || kind == 'image'
            f.Icon(lnum, it.hide[0][0], get(cfg.link.icons, kind, ''), type)
        endif
        f.Highlight(lnum, it.text[0], it.text[1], type)
    endfor
enddef

export def Clear(bufnr: number)
    var last = max([1, getbufinfo(bufnr)[0].linecount])
    prop_remove({types: TYPE_NAMES, bufnr: bufnr, all: true}, 1, last)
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
    var f = Frame.new(bufnr, cfg, reveal, width)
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
    return f.conceal
enddef

export def Conceal(winid: number, positions: list<list<number>>)
    ClearWindow(winid)
    if !empty(positions)
        var id = matchaddpos('Conceal', positions, 10, -1, {window: winid, conceal: ''})
        setwinvar(winid, MATCH_VAR, id)
    endif
enddef
