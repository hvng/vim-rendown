vim9script
set nomore laststatus=0 noruler noshowcmd shortmess+=I
filetype plugin on
syntax on
runtime plugin/rendown.vim
filetype detect
if exists('$RENDOWN_SETUP')
    try
        execute 'source' $RENDOWN_SETUP
    catch
        v:errors->add(v:exception .. ' @ ' .. v:throwpoint)
    endtry
endif
def Dump(_: number)
    redraw
    var out: list<string> = []
    for r in range(1, &lines - 1)
        var s = ''
        for c in range(1, &columns)
            s ..= screenstring(r, c)
        endfor
        out->add(substitute(s, '\s\+$', '', ''))
    endfor
    var status = $'-- {&ft} top={line("w0")} cur={line(".")} rows={&lines} --'
    var errors = execute('messages')->split("\n")->filter((_, l) => l =~ '^E\d\+\|Error')
    writefile(out + [status] + v:errors + errors, $RENDOWN_DUMP)
    qa!
enddef
timer_start(200, Dump)
