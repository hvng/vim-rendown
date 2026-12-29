vim9script

const RE_ATX = '\v^( {0,3})(#{1,6})%(\s+|$)'
const RE_FENCE = '\v^(\s*)(`{3,}|\~{3,})\s*([^`[:space:]]*)'
const RE_DASH = '\v^ {0,3}([-*_])%(\s*\1){2,}\s*$'
const RE_SETEXT = '\v^ {0,3}(\=+|-+)\s*$'
const RE_BULLET = '\v^(\s*)([-*+])%(\s+|$)'
const RE_ORDERED = '\v^(\s*)\d{1,9}[.)]%(\s+|$)'
const RE_CHECKBOX = '\v^\[([ xX\-])\]%(\s|$)'

const CHECK_STATES = {' ': 'unchecked', 'x': 'checked', 'X': 'checked', '-': 'progress'}

def QuotePrefix(line: string): list<any>
    var cols: list<number> = []
    var i = 0
    var n = len(line)
    while true
        var j = i
        while j < n && line[j] == ' ' && j - i < 3
            j += 1
        endwhile
        if j < n && line[j] == '>'
            cols->add(j + 1)
            i = j + 1
            if i < n && line[i] == ' '
                i += 1
            endif
        else
            break
        endif
    endwhile
    return [cols, i]
enddef

export def Parse(lines: list<string>): list<dict<any>>
    var nodes: list<dict<any>> = []
    var n = len(lines)
    var i = 0

    if n > 0 && lines[0] =~ '^---\s*$'
        var j = 1
        while j < n && lines[j] !~ '^\%(---\|\.\.\.\)\s*$'
            j += 1
        endwhile
        if j < n
            nodes->add({kind: 'frontmatter', start: 1, end: j + 1})
            i = j + 1
        endif
    endif

    var fence: dict<any> = {}
    var list_stack: list<number> = []
    var prev_para = false

    while i < n
        var line = lines[i]
        var lnum = i + 1
        i += 1

        if !empty(fence)
            var m = matchlist(line, '\v^\s*(`{3,}|\~{3,})\s*$')
            if !empty(m) && m[1][0] == fence.char && len(m[1]) >= fence.len
                fence.node.end = lnum
                fence.node.closed = true
                fence = {}
            endif
            continue
        endif

        if line !~ '\S'
            prev_para = false
            continue
        endif

        var [qcols, off] = QuotePrefix(line)
        if !empty(qcols)
            nodes->add({kind: 'quote', lnum: lnum, cols: qcols})
        endif
        var body = strpart(line, off)
        var was_para = prev_para
        prev_para = false

        var fm = matchlist(body, RE_FENCE)
        # Backticks after the fence mean inline code.
        if !empty(fm) && (fm[2][0] == '~' || strpart(body, len(fm[0])) !~ '`')
            var node = {
                kind: 'code', start: lnum, end: n, col: off + len(fm[1]) + 1,
                lang: fm[3], closed: false,
            }
            nodes->add(node)
            fence = {char: fm[2][0], len: len(fm[2]), node: node}
            if fm[1] == '' && off == 0
                list_stack = []
            endif
            continue
        endif

        var am = matchlist(body, RE_ATX)
        if !empty(am)
            nodes->add({
                kind: 'heading', lnum: lnum, level: len(am[2]),
                col: off + len(am[1]) + 1, text_col: off + len(am[0]) + 1,
            })
            list_stack = []
            continue
        endif

        if was_para && empty(qcols)
            var sm = matchlist(body, RE_SETEXT)
            if !empty(sm)
                nodes->add({
                    kind: 'setext', lnum: lnum - 1, underline: lnum,
                    level: sm[1][0] == '=' ? 1 : 2,
                })
                continue
            endif
        endif

        if body =~ RE_DASH
            nodes->add({kind: 'dash', lnum: lnum, col: off + 1})
            list_stack = []
            continue
        endif

        var bm = matchlist(body, RE_BULLET)
        var om = empty(bm) ? matchlist(body, RE_ORDERED) : []
        if !empty(bm) || !empty(om)
            var indent = strdisplaywidth(!empty(bm) ? bm[1] : om[1])
            while !empty(list_stack) && list_stack[-1] > indent
                list_stack->remove(-1)
            endwhile
            if empty(list_stack) || list_stack[-1] < indent
                list_stack->add(indent)
            endif
            if !empty(bm)
                var node = {
                    kind: 'bullet', lnum: lnum, col: off + len(bm[1]) + 1,
                    level: len(list_stack) - 1,
                }
                var after = off + len(bm[0])
                var cm = matchlist(strpart(line, after), RE_CHECKBOX)
                if !empty(cm)
                    node.checkbox = {state: CHECK_STATES[cm[1]], end_col: after + 3}
                endif
                nodes->add(node)
            endif
            continue
        endif

        if empty(qcols) && line !~ '^\s'
            list_stack = []
        endif
        prev_para = empty(qcols)
    endwhile
    return nodes
enddef
