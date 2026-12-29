redraw
" Rows match line numbers here: the code block is lines 17-20.
call assert_equal(screenattr(18, 13), screenattr(19, 13))
call assert_notequal(screenattr(18, 13), screenattr(18, 30))
call assert_notequal(screenattr(18, 13), screenattr(6, 13))
