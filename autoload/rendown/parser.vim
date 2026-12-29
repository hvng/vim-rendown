vim9script

const RE_ATX = '\v^( {0,3})(#{1,6})%(\s+|$)'
const RE_FENCE = '\v^(\s*)(`{3,}|\~{3,})\s*([^`[:space:]]*)'
const RE_FENCE_CLOSE = '\v^\s*(`{3,}|\~{3,})\s*$'
const RE_DASH = '\v^ {0,3}([-*_])%(\s*\1){2,}\s*$'
const RE_SETEXT = '\v^ {0,3}(\=+|-+)\s*$'
const RE_BULLET = '\v^(\s*)([-*+])%(\s+|$)'
const RE_ORDERED = '\v^(\s*)\d{1,9}[.)]%(\s+|$)'
const RE_CHECKBOX = '\v^\[([ xX\-])\]%(\s|$)'
const RE_FRONTMATTER = '^---\s*$'
const RE_TABLE_DELIM = '\v^\s*\|?\s*:?-+:?\s*%(\|\s*:?-+:?\s*)*\|?\s*$'
const RE_PIPE = '\\\@<!|'
const RE_CALLOUT = '\v^\[!(\w+)\]([-+]?)\s*'

# `para` is 0 after anything but a paragraph line, 1 after one, and 2 after
# one with a pipe, which a delimiter row turns into a table header.
# `quote` is '' outside block quotes, '>' in one, or the callout it opened as.
const EMPTY_STATE = {fence: {}, list: [], para: 0, table: false, quote: ''}

const CHECK_STATES = {' ': 'unchecked', 'x': 'checked', 'X': 'checked', '-': 'progress'}

# Shared by every line that emits nothing, so it must never be modified.
const NONE: list<dict<any>> = []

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

def SameState(a: dict<any>, b: dict<any>): bool
    if a.para != b.para || a.table != b.table || a.quote != b.quote || a.list != b.list
        return false
    endif
    # A fence opened after the edit is a new node even if it starts on the
    # same line, and the old states past this point still point at the old one.
    if empty(a.fence) || empty(b.fence)
        return empty(a.fence) && empty(b.fence)
    endif
    return a.fence.node is b.fence.node
enddef

# A document holds, for each line, the nodes it emitted (nodes[lnum]) and the
# parser state before it (states[lnum]).  states[n + 1] is the state after the
# last line, so appending lines can resume from there.
# It's a class because Vim walks a whole Dictionary or List to check its type
# whenever one is passed to a function, which costs milliseconds per call here.
export class Doc
    public var nodes: list<list<dict<any>>> = [NONE]
    public var states: list<dict<any>> = [{}]
    public var fm_end: number = 0
    public var n: number = 0
endclass

# Returns `st` with `changes` applied, or `st` itself if nothing changed, so
# that unchanged lines share one state.
def With(st: dict<any>, changes: dict<any>): dict<any>
    for [k, v] in items(changes)
        if k == 'fence' ? v isnot st.fence : v != st[k]
            return extend(copy(st), changes)
        endif
    endfor
    return st
enddef

def ParseLine(line: string, lnum: number, n: number, st: dict<any>): list<any>
    var list_stack: list<number> = st.list
    var emitted: list<dict<any>> = []

    var [qcols, off] = QuotePrefix(line)
    var body = strpart(line, off)
    var quote = ''
    if !empty(qcols)
        quote = st.quote == '' ? '>' : st.quote
        var cm = st.quote == '' ? matchlist(body, RE_CALLOUT) : []
        if !empty(cm)
            quote = tolower(cm[1])
            emitted->add({
                kind: 'callout', lnum: lnum, name: quote,
                col: off + 1, text_col: off + len(cm[0]) + 1,
            })
        endif
        emitted->add({kind: 'quote', lnum: lnum, cols: qcols, callout: quote})
    endif

    if st.table && empty(qcols) && body =~ RE_PIPE
        emitted->add({kind: 'table_row', lnum: lnum})
        return [emitted, With(st, {para: 0, table: true, quote: quote})]
    endif

    var fm = matchlist(body, RE_FENCE)
    # Backticks after the fence mean inline code.
    if !empty(fm) && (fm[2][0] == '~' || strpart(body, len(fm[0])) !~ '`')
        var node = {
            kind: 'code', start: lnum, end: n, col: off + len(fm[1]) + 1,
            lang: fm[3], closed: false,
        }
        emitted->add(node)
        var fence = {char: fm[2][0], len: len(fm[2]), node: node}
        if fm[1] == '' && off == 0
            list_stack = []
        endif
        return [emitted, With(st, {
            fence: fence, list: list_stack, para: 0, table: false, quote: quote,
        })]
    endif

    var am = matchlist(body, RE_ATX)
    if !empty(am)
        emitted->add({
            kind: 'heading', lnum: lnum, level: len(am[2]),
            col: off + len(am[1]) + 1, text_col: off + len(am[0]) + 1,
        })
        return [emitted, With(st, {list: [], para: 0, table: false, quote: quote})]
    endif

    if st.para == 2 && empty(qcols) && body =~ RE_PIPE && body =~ RE_TABLE_DELIM
        emitted->add({kind: 'table_row', lnum: lnum - 1, head: true})
        emitted->add({kind: 'table_delim', lnum: lnum})
        return [emitted, With(st, {list: [], para: 0, table: true, quote: quote})]
    endif

    if st.para > 0 && empty(qcols)
        var sm = matchlist(body, RE_SETEXT)
        if !empty(sm)
            emitted->add({
                kind: 'setext', lnum: lnum - 1, underline: lnum,
                level: sm[1][0] == '=' ? 1 : 2,
            })
            return [emitted, With(st, {para: 0, table: false, quote: quote})]
        endif
    endif

    if body =~ RE_DASH
        emitted->add({kind: 'dash', lnum: lnum, col: off + 1})
        return [emitted, With(st, {list: [], para: 0, table: false, quote: quote})]
    endif

    var bm = matchlist(body, RE_BULLET)
    var om = empty(bm) ? matchlist(body, RE_ORDERED) : []
    if empty(bm) && empty(om)
        if empty(qcols) && line !~ '^\s'
            list_stack = []
        endif
        var para = !empty(qcols) ? 0 : body =~ RE_PIPE ? 2 : 1
        return [emitted, With(st, {
            list: list_stack, para: para, table: false, quote: quote,
        })]
    endif

    var indent = strdisplaywidth(!empty(bm) ? bm[1] : om[1])
    while !empty(list_stack) && list_stack[-1] > indent
        list_stack = list_stack[: -2]
    endwhile
    if empty(list_stack) || list_stack[-1] < indent
        list_stack = list_stack + [indent]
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
        emitted->add(node)
    endif
    return [emitted, With(st, {list: list_stack, para: 0, table: false, quote: quote})]
enddef

# Parses from `from` to the end, appending to doc.nodes and doc.states.
# Given the old document, it stops as soon as the state matches it again past
# the edited lines (`bot`), and takes the rest from there.
def Scan(doc: Doc, lines: list<string>, from: number, start: dict<any>,
        old: Doc = null_object, bot: number = 0, delta: number = 0,
        fence_was: dict<any> = {})
    var n = len(lines)
    var st = start
    var lnum = from
    while lnum <= n
        if old != null_object && lnum > bot && SameState(st, old.states[lnum - delta])
            var rest = old.nodes[lnum - delta :]
            if delta != 0
                for emitted in rest
                    for node in emitted
                        for key in ['lnum', 'start', 'end', 'underline']
                            if has_key(node, key)
                                node[key] += delta
                            endif
                        endfor
                    endfor
                endfor
            endif
            if !empty(st.fence) && !empty(fence_was)
                st.fence.node.end = fence_was.end + delta
                st.fence.node.closed = fence_was.closed
            endif
            doc.nodes += rest
            doc.states += old.states[lnum - delta :]
            return
        endif
        doc.states->add(st)

        var line = lines[lnum - 1]
        if !empty(st.fence)
            var m = matchlist(line, RE_FENCE_CLOSE)
            if !empty(m) && m[1][0] == st.fence.char && len(m[1]) >= st.fence.len
                st.fence.node.end = lnum
                st.fence.node.closed = true
                st = With(st, {fence: {}, para: 0})
            endif
            doc.nodes->add(NONE)
        elseif line !~ '\S'
            st = With(st, {para: 0, table: false, quote: ''})
            doc.nodes->add(NONE)
        else
            var [emitted, next] = ParseLine(line, lnum, n, st)
            doc.nodes->add(empty(emitted) ? NONE : emitted)
            st = next
        endif
        lnum += 1
    endwhile
    doc.states->add(st)
enddef

export def Parse(lines: list<string>): Doc
    var doc = Doc.new()
    doc.n = len(lines)
    var empty_state = EMPTY_STATE
    var first = 1
    if !empty(lines) && lines[0] =~ RE_FRONTMATTER
        var j = 1
        while j < len(lines) && lines[j] !~ '^\%(---\|\.\.\.\)\s*$'
            j += 1
        endwhile
        if j < len(lines)
            doc.fm_end = j + 1
            doc.nodes->add([{kind: 'frontmatter', start: 1, end: doc.fm_end}])
            doc.nodes += repeat([NONE], doc.fm_end - 1)
            doc.states += repeat([empty_state], doc.fm_end)
            first = doc.fm_end + 1
        endif
    endif
    Scan(doc, lines, first, empty_state)
    return doc
enddef

# Folds one listener_add() change into the pending edit: lines `first` to
# `bot` (current numbering) may differ, and `delta` lines were added.
export def AddChange(dirty: dict<any>, change: dict<any>): dict<any>
    var last = change.end - 1 + change.added
    if empty(dirty)
        return {first: change.lnum, bot: last, delta: change.added}
    endif
    var d = copy(dirty)
    if d.bot >= change.lnum
        d.bot += change.added
    endif
    d.bot = max([d.bot, last])
    d.first = min([d.first, change.lnum])
    d.delta += change.added
    return d
enddef

export def Update(old: Doc, lines: list<string>, dirty: dict<any>): Doc
    if empty(dirty) || old.n + dirty.delta != len(lines)
        return Parse(lines)
    endif
    var first = dirty.first
    # Front matter only exists when its closing line is found, so any edit
    # near it or on line 1 can create or destroy it.
    if first <= old.fm_end + 1 || first > old.n + 1
            || (old.fm_end == 0 && lines[0] =~ RE_FRONTMATTER)
        return Parse(lines)
    endif
    var doc = Doc.new()
    doc.nodes = old.nodes[: first - 1]
    doc.states = old.states[: first - 1]
    doc.fm_end = old.fm_end
    doc.n = len(lines)
    var start = old.states[first]
    var fence_was = {}
    if !empty(start.fence)
        fence_was = {end: start.fence.node.end, closed: start.fence.node.closed}
        start.fence.node.end = len(lines)
        start.fence.node.closed = false
    endif
    Scan(doc, lines, first, start, old, dirty.bot, dirty.delta, fence_was)
    return doc
enddef

# Nodes that can draw on lines [top, bot]: the code block still open at
# `top`, then everything emitted in the range.
export def Range(doc: Doc, top: number, bot: number): list<dict<any>>
    var out: list<dict<any>> = []
    if top > doc.n
        return out
    endif
    var st = doc.states[top]
    if !empty(st.fence)
        out->add(st.fence.node)
    endif
    for emitted in doc.nodes[top : min([bot, doc.n])]
        out += emitted
    endfor
    return out
enddef

# Code blocks and front matter are left as they are, inline markup included.
export def IsLiteral(doc: Doc, lnum: number): bool
    if lnum <= doc.fm_end || !empty(doc.states[lnum].fence)
        return true
    endif
    for node in doc.nodes[lnum]
        if node.kind == 'code'
            return true
        endif
    endfor
    return false
enddef

export def Flatten(doc: Doc): list<dict<any>>
    var out: list<dict<any>> = []
    for emitted in doc.nodes
        out += emitted
    endfor
    return out
enddef
