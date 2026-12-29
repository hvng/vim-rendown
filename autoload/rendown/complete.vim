vim9script

import autoload 'rendown/config.vim'

const RE_CHECKBOX = '\v^\s*%(\>\s*)*%([-*+]|\d+[.)])\s+\zs\[[ xX-]?$'
const RE_CALLOUT = '\v^\s*%(\>\s*)+\zs\[%(!\w*)?$'
const CHECKBOXES = [
    {word: '[ ] ', menu: 'todo'},
    {word: '[x] ', menu: 'done'},
    {word: '[-] ', menu: 'in progress'},
]

var context = ''

# For 'completefunc': checkbox states after a list marker, callout names
# after `> [`.
export def Func(findstart: number, base: string): any
    if findstart
        var before = getline('.')->strpart(0, col('.') - 1)
        var c = match(before, RE_CHECKBOX)
        context = 'checkbox'
        if c < 0
            c = match(before, RE_CALLOUT)
            context = 'callout'
        endif
        return c < 0 ? -3 : c
    endif
    var items: list<dict<any>> = CHECKBOXES
    if context == 'callout'
        var kinds = config.Get(bufnr()).callout.kinds
        items = sort(keys(kinds))
            ->mapnew((_, k) => ({word: $'[!{toupper(k)}]', menu: kinds[k].title}))
    endif
    return items->copy()->filter((_, it) => stridx(tolower(it.word), tolower(base)) == 0)
enddef
