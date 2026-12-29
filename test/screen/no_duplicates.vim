let g:rendown = {'margin': 0}
RendownRefresh
normal! 28Gzt
RendownRefresh
RendownRefresh
call assert_equal([], prop_list(27))
split
normal! gg
wincmd w
RendownRefresh
let s:count = len(prop_list(1, {'end_lnum': -1}))
RendownRefresh
RendownRefresh
call assert_equal(s:count, len(prop_list(1, {'end_lnum': -1})))
