vim9script
import autoload 'rendown/parser.vim'

const POOL = [
    '', '', 'text', 'more text', '# h', '## h2', '---', '===', '***',
    '- a', '  - b', '    - c', '- [ ] t', '- [x] d', '1. one', '   - under',
    '```', '```py', '~~~', '````', '  ```', 'x ```y``` z',
    '> q', '> > q', '> - q', '> # qh', '    code',
    '| a | b |', '|---|:-:|', 'a | b', '--- | ---', '| x |',
    '> [!NOTE]', '> [!tip] Title', '> [!WARNING]-',
]

var seed: list<number>

def Pick(): string
    return POOL[rand(seed) % len(POOL)]
enddef

def RandomEdit(lines: list<string>): dict<any>
    var n = len(lines)
    var kind = rand(seed) % 3
    if kind == 0 || n < 3
        var at = rand(seed) % (n + 1) + 1
        var k = rand(seed) % 3 + 1
        lines->extend(range(k)->mapnew((_, _) => Pick()), at - 1)
        return {lnum: at, end: at, added: k, col: 1}
    elseif kind == 1
        var at = rand(seed) % n + 1
        lines[at - 1] = Pick()
        return {lnum: at, end: at + 1, added: 0, col: 1}
    endif
    var at = rand(seed) % n + 1
    var k = min([rand(seed) % 3 + 1, n - at + 1, n - 1])
    lines->remove(at - 1, at + k - 2)
    return {lnum: at, end: at + k, added: -k, col: 1}
enddef

def States(doc: parser.Doc): list<any>
    return doc.states[1 :]->mapnew((_, st) =>
        [st.para, st.list, empty(st.fence) ? 0 : st.fence.node.start])
enddef

def AssertSameAsFull(doc: parser.Doc, lines: list<string>, msg: string)
    var full = parser.Parse(lines)
    assert_equal(parser.Flatten(full), parser.Flatten(doc), msg)
    assert_equal(States(full), States(doc), msg)
enddef

def g:Test_incremental_matches_full_parse()
    seed = srand(1)
    for round in range(40)
        var lines = range(30)->mapnew((_, _) => Pick())
        var doc = parser.Parse(lines)
        for step in range(60)
            var dirty = {}
            for _ in range(rand(seed) % 3 + 1)
                dirty = parser.AddChange(dirty, RandomEdit(lines))
            endfor
            doc = parser.Update(doc, lines, dirty)
            AssertSameAsFull(doc, lines, $'round {round} step {step}')
            if len(v:errors) > 0
                return
            endif
        endfor
    endfor
enddef

# Same check with real buffer edits, so listener_add() reports the changes.
def g:Test_incremental_with_listener()
    seed = srand(2)
    new
    setline(1, range(40)->mapnew((_, _) => Pick()))
    var doc = parser.Parse(getline(1, '$'))
    var dirty = {}
    var id = listener_add((_, _, _, _, changes) => {
        for c in changes
            dirty = parser.AddChange(dirty, c)
        endfor
    })
    var cmds = ['o', 'O', 'dd', 'J', 'yyp', 'cc', 'x', '2dd', 'u', '3o']
    for step in range(300)
        var cmd = cmds[rand(seed) % len(cmds)]
        cursor(rand(seed) % line('$') + 1, 1)
        if cmd =~ '[oOc]$'
            execute $'normal! {cmd}{Pick()}'
        else
            execute $'silent! normal! {cmd}'
        endif
        if line('$') < 3
            append(0, [Pick(), Pick(), Pick()])
        endif
        listener_flush()
        doc = parser.Update(doc, getline(1, '$'), dirty)
        dirty = {}
        AssertSameAsFull(doc, getline(1, '$'), $'step {step} after {cmd}')
        if len(v:errors) > 0
            break
        endif
    endfor
    listener_remove(id)
    bwipe!
enddef
