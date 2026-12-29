vim9script
var failed = 0
var total = 0
var report: list<string> = []
for file in glob('test/test_*.vim', false, true)
    execute 'source' file
    var names = execute('function /^Test_')->split("\n")
        ->map((_, l) => matchstr(l, '\vTest_\w+'))
        ->filter((_, n) => n != '')->sort()->uniq()
    for name in names
        total += 1
        v:errors = []
        try
            call('g:' .. name, [])
        catch
            v:errors->add(v:exception .. ' @ ' .. v:throwpoint)
        endtry
        if !empty(v:errors)
            failed += 1
            report += ['FAIL ' .. name] + v:errors->mapnew((_, e) => '  ' .. e)
        endif
        execute 'delfunction g:' .. name
    endfor
endfor
report->add($'{total - failed}/{total} passed')
writefile(report, '/dev/stdout')
execute failed > 0 ? 'cquit' : 'qall!'
