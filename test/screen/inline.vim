syntax off
edit test/inline.md
call assert_equal(['rendown_bold', 'rendown_bolditalic', 'rendown_italic', 'rendown_italic'],
      \ sort(map(prop_list(2), 'v:val.type')))
call assert_equal(['rendown_link', 'rendown_link'], map(prop_list(5), 'v:val.type'))
call assert_equal(['rendown_code', 'rendown_code'], map(prop_list(11), 'v:val.type'))
