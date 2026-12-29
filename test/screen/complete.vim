call assert_equal('rendown#complete#Func', &completefunc)
call feedkeys("Go- [\<C-x>\<C-u>\<C-n>\<C-y>\<Esc>", 'xt')
call assert_equal('- [x] ', getline('$'))
call feedkeys("o> [!ti\<C-x>\<C-u>\<C-y>\<Esc>", 'xt')
call assert_equal('> [!TIP]', getline('$'))
silent undo
silent undo
RendownDisable
call assert_equal('', &completefunc)
RendownEnable
normal! gg
