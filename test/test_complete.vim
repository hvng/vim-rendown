vim9script
import autoload 'rendown/complete.vim'

def Complete(line: string): any
    setline(1, line)
    cursor(1, len(line) + 1)
    var start = complete.Func(1, '')
    if start < 0
        return start
    endif
    return complete.Func(0, line[start :])->mapnew((_, it) => it.word)
enddef

def g:Test_complete()
    new
    # Insert mode puts the cursor after the last character; this does too.
    setlocal virtualedit=onemore
    assert_equal(['[ ] ', '[x] ', '[-] '], Complete('- ['))
    assert_equal(['[x] '], Complete('  1. [x'))
    assert_equal(['[ ] ', '[x] ', '[-] '], Complete('> - ['))
    assert_equal(['[!NOTE]'], Complete('> [!no'))
    assert_true(index(Complete('> ['), '[!WARNING]') >= 0)
    assert_equal(-3, Complete('plain ['))
    bwipe!
enddef
