vim9script
import autoload 'rendown/parser.vim'

def Kinds(lines: list<string>): list<string>
    return parser.Parse(lines)->mapnew((_, n) => n.kind)
enddef

def g:Test_heading()
    var n = parser.Parse(['## Title'])[0]
    assert_equal({kind: 'heading', lnum: 1, level: 2, col: 1, text_col: 4}, n)
    assert_equal(['heading'], Kinds(['   # three spaces ok']))
    assert_equal([], Kinds(['    # four spaces is code']))
    assert_equal([], Kinds(['#no-space']))
    assert_equal([], Kinds(['####### seven']))
    assert_equal(['heading'], Kinds(['#']))
enddef

def g:Test_setext()
    var nodes = parser.Parse(['Title', '===', '', 'Sub', '---'])
    assert_equal([
        {kind: 'setext', lnum: 1, underline: 2, level: 1},
        {kind: 'setext', lnum: 4, underline: 5, level: 2},
    ], nodes)
    # Without a paragraph above, --- is a thematic break.
    assert_equal(['dash'], Kinds(['', '---']))
enddef

def g:Test_bullets_and_levels()
    var nodes = parser.Parse(['- a', '  - b', '    * c', '  + d', '- e'])
    assert_equal([0, 1, 2, 1, 0], nodes->mapnew((_, n) => n.level))
    assert_equal([1, 3, 5, 3, 1], nodes->mapnew((_, n) => n.col))
    # Four-space nesting gives the same levels.
    nodes = parser.Parse(['- a', '    - b', '        - c'])
    assert_equal([0, 1, 2], nodes->mapnew((_, n) => n.level))
    # Ordered items count as list levels but are not rendered.
    nodes = parser.Parse(['1. a', '   - b'])
    assert_equal([{kind: 'bullet', lnum: 2, col: 4, level: 1}], nodes)
    # An indented fence inside a list keeps the list levels.
    nodes = parser.Parse(['- a', '  ```', '  x', '  ```', '  - b'])
    assert_equal(1, nodes[-1].level)
    # A paragraph at column 1 ends the list.
    nodes = parser.Parse(['  - a', 'para', '- b'])
    assert_equal([0, 0], nodes->mapnew((_, n) => n.level))
enddef

def g:Test_checkbox()
    var n = parser.Parse(['- [ ] todo'])[0]
    assert_equal({state: 'unchecked', end_col: 5}, n.checkbox)
    assert_equal('checked', parser.Parse(['* [x] done'])[0].checkbox.state)
    assert_equal('checked', parser.Parse(['* [X] done'])[0].checkbox.state)
    assert_equal('progress', parser.Parse(['  - [-] wip'])[0].checkbox.state)
    assert_false(has_key(parser.Parse(['- [y] no'])[0], 'checkbox'))
    assert_false(has_key(parser.Parse(['- [ ]no-space'])[0], 'checkbox'))
enddef

def g:Test_code_fence()
    var nodes = parser.Parse(['```lua', '# not heading', '- not bullet', '```', '# yes'])
    assert_equal([
        {kind: 'code', start: 1, end: 4, col: 1, lang: 'lua', closed: true},
        {kind: 'heading', lnum: 5, level: 1, col: 1, text_col: 3},
    ], nodes)
    # Closing fence must use the same char and be at least as long.
    nodes = parser.Parse(['````', '```', '~~~~', '````'])
    assert_equal([{kind: 'code', start: 1, end: 4, col: 1, lang: '', closed: true}], nodes)
    # Unclosed block runs to the end of the buffer.
    nodes = parser.Parse(['~~~ sh', 'x', 'y'])
    assert_equal({kind: 'code', start: 1, end: 3, col: 1, lang: 'sh', closed: false}, nodes[0])
    # Inline code with backticks in the info string is not a fence.
    assert_equal([], Kinds(['```foo``` bar']))
    assert_equal(3, parser.Parse(['  ```', '  ```'])[0].col)
enddef

def g:Test_dash()
    assert_equal(['dash', 'dash', 'dash'], Kinds(['***', '', '- - -', '', '_____']))
    assert_equal(['dash'], Kinds(['* * *']))
    assert_equal(['bullet'], Kinds(['- -']))
enddef

def g:Test_quote()
    var nodes = parser.Parse(['> a', '> > b', '>no-space', '> # head'])
    assert_equal([1], nodes[0].cols)
    assert_equal([1, 3], nodes[1].cols)
    assert_equal([1], nodes[2].cols)
    assert_equal('heading', nodes[4].kind)
    assert_equal(3, nodes[4].col)
enddef

def g:Test_frontmatter()
    var nodes = parser.Parse(['---', '# not heading', '---', '# heading'])
    assert_equal(['frontmatter', 'heading'], nodes->mapnew((_, n) => n.kind))
    assert_equal(4, nodes[1].lnum)
    # An unclosed frontmatter is not frontmatter.
    assert_equal(['dash', 'heading'], Kinds(['---', '# h']))
enddef
