vim9script
import autoload 'rendown/parser.vim'

def Nodes(lines: list<string>): list<dict<any>>
    return parser.Flatten(parser.Parse(lines))
enddef

def Kinds(lines: list<string>): list<string>
    return Nodes(lines)->mapnew((_, n) => n.kind)
enddef

def g:Test_heading()
    var n = Nodes(['## Title'])[0]
    assert_equal({kind: 'heading', lnum: 1, level: 2, col: 1, text_col: 4}, n)
    assert_equal(['heading'], Kinds(['   # three spaces ok']))
    assert_equal([], Kinds(['    # four spaces is code']))
    assert_equal([], Kinds(['#no-space']))
    assert_equal([], Kinds(['####### seven']))
    assert_equal(['heading'], Kinds(['#']))
enddef

def g:Test_setext()
    var nodes = Nodes(['Title', '===', '', 'Sub', '---'])
    assert_equal([
        {kind: 'setext', lnum: 1, underline: 2, level: 1},
        {kind: 'setext', lnum: 4, underline: 5, level: 2},
    ], nodes)
    # Without a paragraph above, --- is a thematic break.
    assert_equal(['dash'], Kinds(['', '---']))
enddef

def g:Test_bullets_and_levels()
    var nodes = Nodes(['- a', '  - b', '    * c', '  + d', '- e'])
    assert_equal([0, 1, 2, 1, 0], nodes->mapnew((_, n) => n.level))
    assert_equal([1, 3, 5, 3, 1], nodes->mapnew((_, n) => n.col))
    # Four-space nesting gives the same levels.
    nodes = Nodes(['- a', '    - b', '        - c'])
    assert_equal([0, 1, 2], nodes->mapnew((_, n) => n.level))
    # Ordered items count as list levels but are not rendered.
    nodes = Nodes(['1. a', '   - b'])
    assert_equal([{kind: 'bullet', lnum: 2, col: 4, level: 1}], nodes)
    # An indented fence inside a list keeps the list levels.
    nodes = Nodes(['- a', '  ```', '  x', '  ```', '  - b'])
    assert_equal(1, nodes[-1].level)
    # A paragraph at column 1 ends the list.
    nodes = Nodes(['  - a', 'para', '- b'])
    assert_equal([0, 0], nodes->mapnew((_, n) => n.level))
enddef

def g:Test_checkbox()
    var n = Nodes(['- [ ] todo'])[0]
    assert_equal({state: 'unchecked', end_col: 5}, n.checkbox)
    assert_equal('checked', Nodes(['* [x] done'])[0].checkbox.state)
    assert_equal('checked', Nodes(['* [X] done'])[0].checkbox.state)
    assert_equal('progress', Nodes(['  - [-] wip'])[0].checkbox.state)
    assert_false(has_key(Nodes(['- [y] no'])[0], 'checkbox'))
    assert_false(has_key(Nodes(['- [ ]no-space'])[0], 'checkbox'))
enddef

def g:Test_code_fence()
    var nodes = Nodes(['```lua', '# not heading', '- not bullet', '```', '# yes'])
    assert_equal([
        {kind: 'code', start: 1, end: 4, col: 1, lang: 'lua', closed: true},
        {kind: 'heading', lnum: 5, level: 1, col: 1, text_col: 3},
    ], nodes)
    # Closing fence must use the same char and be at least as long.
    nodes = Nodes(['````', '```', '~~~~', '````'])
    assert_equal([
        {kind: 'code', start: 1, end: 4, col: 1, lang: '', closed: true},
    ], nodes)
    # Unclosed block runs to the end of the buffer.
    nodes = Nodes(['~~~ sh', 'x', 'y'])
    assert_equal(
        {kind: 'code', start: 1, end: 3, col: 1, lang: 'sh', closed: false},
        nodes[0])
    # Inline code with backticks in the info string is not a fence.
    assert_equal([], Kinds(['```foo``` bar']))
    assert_equal(3, Nodes(['  ```', '  ```'])[0].col)
enddef

def g:Test_dash()
    assert_equal(['dash', 'dash', 'dash'], Kinds(['***', '', '- - -', '', '_____']))
    assert_equal(['dash'], Kinds(['* * *']))
    assert_equal(['bullet'], Kinds(['- -']))
enddef

def g:Test_quote()
    var nodes = Nodes(['> a', '> > b', '>no-space', '> # head'])
    assert_equal([1], nodes[0].cols)
    assert_equal([1, 3], nodes[1].cols)
    assert_equal([1], nodes[2].cols)
    assert_equal('heading', nodes[4].kind)
    assert_equal(3, nodes[4].col)
enddef

def g:Test_frontmatter()
    var nodes = Nodes(['---', '# not heading', '---', '# heading'])
    assert_equal(['frontmatter', 'heading'], nodes->mapnew((_, n) => n.kind))
    assert_equal(4, nodes[1].lnum)
    # An unclosed frontmatter is not frontmatter.
    assert_equal(['dash', 'heading'], Kinds(['---', '# h']))
enddef

def g:Test_table()
    var nodes = Nodes(['| a | b |', '|---|:-:|', '| 1 | 2 |', 'x | y', '', '| no |'])
    assert_equal([
        {kind: 'table_row', lnum: 1, head: true},
        {kind: 'table_delim', lnum: 2},
        {kind: 'table_row', lnum: 3},
        {kind: 'table_row', lnum: 4},
    ], nodes)
    # Pipes alone don't make a table without a delimiter row.
    assert_equal([], Kinds(['| a |', '| b |']))
    # Without pipes, dashes under text are a setext heading.
    assert_equal(['setext'], Kinds(['a | b', '---']))
    assert_equal(['table_row', 'table_delim'], Kinds(['a | b', '--- | ---']))
    # A row without a pipe ends the table.
    assert_equal(['table_row', 'table_delim'], Kinds(['|a|', '|-|', 'plain']))
enddef

def g:Test_callout()
    var nodes = Nodes(['> [!Note] Custom', '> body', '', '> [!TIP]', '> > nested'])
    assert_equal({kind: 'callout', lnum: 1, name: 'note', col: 3, text_col: 11}, nodes[0])
    assert_equal(['note', 'note', 'tip', 'tip'], nodes
        ->copy()->filter((_, n) => n.kind == 'quote')->map((_, n) => n.callout))
    # Only the first line of a quote can open a callout.
    nodes = Nodes(['> text', '> [!NOTE]'])
    assert_equal(['>', '>'], nodes->mapnew((_, n) => n.callout))
enddef
