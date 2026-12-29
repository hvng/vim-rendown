vim9script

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
}
const TYPE_NAMES = keys(TYPES)
const MATCH_VAR = 'rendown_match'

for [name, hl] in items(TYPES)
    if empty(prop_type_get(name))
        prop_type_add(name, {highlight: hl})
    endif
endfor

# Nodes can stick out of the range, and props out there would never get
# cleared.
def InRange(f: dict<any>, lnum: number): bool
    return lnum >= f.top && lnum <= f.bot
enddef

def Hide(f: dict<any>, lnum: number, col: number, end_col: number)
    if end_col > col && InRange(f, lnum) && !has_key(f.reveal, lnum)
        f.conceal->add([lnum, col, end_col - col])
    endif
enddef

def Icon(f: dict<any>, lnum: number, col: number, text: string, type: string)
    if text != '' && InRange(f, lnum) && !has_key(f.reveal, lnum)
        f.props->add([lnum, col, {type: type, text: text}])
    endif
enddef

def Highlight(f: dict<any>, lnum: number, col: number, end_col: number, type: string)
    if end_col > col && InRange(f, lnum)
        f.props->add([lnum, col, {type: type, end_col: end_col}])
    endif
enddef

def After(f: dict<any>, lnum: number, text: string, type: string)
    if text != '' && InRange(f, lnum)
        f.props->add([lnum, 0, {type: type, text: text, text_align: 'after'}])
    endif
enddef

def Line(bufnr: number, lnum: number): string
    return get(getbufline(bufnr, lnum), 0, '')
enddef

def LineEnd(bufnr: number, lnum: number): number
    return len(Line(bufnr, lnum)) + 1
enddef

def Heading(f: dict<any>, cfg: dict<any>, n: dict<any>)
    var type = 'rendown_h' .. n.level
    Hide(f, n.lnum, n.col, n.text_col)
    Icon(f, n.lnum, n.col, get(cfg.heading.icons, n.level - 1, ''), type)
    Highlight(f, n.lnum, n.text_col, LineEnd(f.bufnr, n.lnum), type)
enddef

def Setext(f: dict<any>, cfg: dict<any>, n: dict<any>)
    var type = 'rendown_h' .. n.level
    var text = Line(f.bufnr, n.lnum)
    var col = len(matchstr(text, '^\s*')) + 1
    if !has_key(f.reveal, n.underline)
        Icon(f, n.lnum, col, get(cfg.heading.icons, n.level - 1, ''), type)
    endif
    Highlight(f, n.lnum, col, len(text) + 1, type)
    Hide(f, n.underline, 1, LineEnd(f.bufnr, n.underline))
enddef

def Bullet(f: dict<any>, cfg: dict<any>, n: dict<any>)
    if has_key(n, 'checkbox') && cfg.checkbox.enabled
        var cb = n.checkbox
        Hide(f, n.lnum, n.col, cb.end_col + 1)
        var icon = get(cfg.checkbox.icons, cb.state, '')
        Icon(f, n.lnum, n.col, icon, 'rendown_' .. cb.state)
        if cb.state == 'checked'
            var eol = LineEnd(f.bufnr, n.lnum)
            Highlight(f, n.lnum, cb.end_col + 1, eol, 'rendown_checked_text')
        endif
    elseif cfg.bullet.enabled && !empty(cfg.bullet.icons)
        var icons = cfg.bullet.icons
        Hide(f, n.lnum, n.col, n.col + 1)
        Icon(f, n.lnum, n.col, icons[n.level % len(icons)], 'rendown_bullet')
    endif
enddef

def Code(f: dict<any>, cfg: dict<any>, n: dict<any>)
    var body = getbufline(f.bufnr, n.start + 1, n.closed ? n.end - 1 : n.end)
    var label = n.lang == '' ? '' : cfg.code.label .. n.lang
    var width = max([cfg.code.min_width, strdisplaywidth(label)]
        + body->mapnew((_, l) => strdisplaywidth(l)))
    width += cfg.code.pad_right
    for lnum in range(max([n.start, f.top]), min([n.end, f.bot]))
        var text = Line(f.bufnr, lnum)
        var shown = strdisplaywidth(text)
        var is_fence = lnum == n.start || (n.closed && lnum == n.end)
        if is_fence && !has_key(f.reveal, lnum)
            Hide(f, lnum, n.col, len(text) + 1)
            shown = strdisplaywidth(strpart(text, 0, n.col - 1))
            if lnum == n.start && label != ''
                Icon(f, lnum, n.col, label, 'rendown_code_label')
                shown += strdisplaywidth(label)
            endif
        endif
        Highlight(f, lnum, 1, len(text) + 1, 'rendown_code')
        After(f, lnum, repeat(' ', width - shown), 'rendown_code')
    endfor
enddef

def Dash(f: dict<any>, cfg: dict<any>, n: dict<any>)
    Hide(f, n.lnum, n.col, LineEnd(f.bufnr, n.lnum))
    if !has_key(f.reveal, n.lnum)
        # Concealed text still takes up room, and the last column stays empty.
        var raw = strdisplaywidth(Line(f.bufnr, n.lnum))
        var count = cfg.dash.width > 0 ? cfg.dash.width : f.width - raw - 1
        After(f, n.lnum, repeat(cfg.dash.icons, count), 'rendown_dash')
    endif
enddef

def Quote(f: dict<any>, cfg: dict<any>, n: dict<any>)
    for col in n.cols
        Hide(f, n.lnum, col, col + 1)
        Icon(f, n.lnum, col, cfg.quote.icons, 'rendown_quote')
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
        bufnr: number, cfg: dict<any>, nodes: list<dict<any>>,
        ranges: list<list<number>>, reveal: dict<bool>, width: number
): list<list<number>>
    var f = {
        bufnr: bufnr, reveal: reveal, width: width,
        conceal: [], props: [], top: 0, bot: 0,
    }
    for [top, bot] in ranges
        f.top = top
        f.bot = bot
        for n in nodes
            var first = has_key(n, 'start') ? n.start : n.lnum
            var last = has_key(n, 'end') ? n.end : get(n, 'underline', n.lnum)
            if last < top || first > bot
                continue
            endif
            var kind = n.kind
            if kind == 'heading' && cfg.heading.enabled
                Heading(f, cfg, n)
            elseif kind == 'setext' && cfg.heading.enabled
                Setext(f, cfg, n)
            elseif kind == 'bullet'
                Bullet(f, cfg, n)
            elseif kind == 'code' && cfg.code.enabled
                Code(f, cfg, n)
            elseif kind == 'dash' && cfg.dash.enabled
                Dash(f, cfg, n)
            elseif kind == 'quote' && cfg.quote.enabled
                Quote(f, cfg, n)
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
