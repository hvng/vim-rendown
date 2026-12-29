vim9script
import autoload 'rendown/inline.vim'

# [kind, text] pairs, so the tests read like the markdown they check.
def Spans(line: string): list<list<string>>
    return inline.Parse(line)
        ->mapnew((_, it) => [it.kind, line[it.text[0] - 1 : it.text[1] - 2]])
        ->sort()
enddef

def Hidden(line: string): string
    var out = line
    for it in inline.Parse(line)
        for [s, e] in it.hide
            out = out[: s - 2] .. repeat('.', e - s) .. out[e - 1 :]
        endfor
    endfor
    return out
enddef

def g:Test_emphasis()
    assert_equal([['bold', 'b']], Spans('a **b** c'))
    assert_equal([['bold', 'b c']], Spans('__b c__'))
    assert_equal([['italic', 'i']], Spans('*i* and'))
    assert_equal([['italic', 'i']], Spans('_i_'))
    assert_equal([['bolditalic', 'x']], Spans('***x***'))
    assert_equal([['strike', 's']], Spans('~~s~~'))
    assert_equal([['mark', 'm']], Spans('==m=='))
    assert_equal('a ..b.. c', Hidden('a **b** c'))
enddef

def g:Test_emphasis_nests()
    assert_equal([['bold', 'a *b* c'], ['italic', 'b']], Spans('**a *b* c**'))
enddef

def g:Test_not_emphasis()
    assert_equal([], Spans('snake_case_name'))
    assert_equal([], Spans('2 * 3 * 4'))
    assert_equal([], Spans('** not bold **'))
    assert_equal([], Spans('\*escaped\*'))
    assert_equal([], Spans('a == b == c'))
enddef

def g:Test_code_span()
    assert_equal([['code', 'x']], Spans('`x`'))
    assert_equal([['code', 'a ` b']], Spans('``a ` b``'))
    assert_equal('a .*b*. c', Hidden('a `*b*` c'))
    assert_equal([], Spans('unclosed `tick'))
enddef

def g:Test_links()
    assert_equal([['link', 'text']], Spans('see [text](http://x.y) now'))
    assert_equal('see .text' .. repeat('.', 13) .. ' now',
        Hidden('see [text](http://x.y) now'))
    assert_equal([['image', 'alt']], Spans('![alt](a.png)'))
    assert_equal([['link', 'https://x.y']], Spans('<https://x.y>'))
    assert_equal([], Spans('[not a link]'))
    assert_equal([['code', '[a](b)']], Spans('`[a](b)`'))
enddef

def g:Test_math()
    assert_equal([['math', 'x^2']], Spans('so $x^2$ here'))
    assert_equal([['math', '\alpha + b']], Spans('$$\alpha + b$$'))
    assert_equal([], Spans('costs $5 and $10'))
    assert_equal([], Spans('$ x $'))
    assert_equal([], Spans('\$x$'))
    # Math is opaque: no emphasis inside it.
    assert_equal([['math', 'a*b*c']], Spans('$a*b*c$'))
    var it = inline.Parse('$\alpha \le \foo$')[0]
    assert_equal([[2, 8, 'α'], [9, 12, '≤']], it.subs)
enddef
