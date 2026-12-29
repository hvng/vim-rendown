edit test/callout.md
call assert_equal(['rendown_callout_RendownCalloutNote'],
      \ uniq(sort(map(prop_list(3), 'v:val.type'))))
call assert_equal(['rendown_callout_RendownCalloutNote'],
      \ uniq(sort(map(prop_list(4), 'v:val.type'))))
call assert_equal(['rendown_quote'], uniq(sort(map(prop_list(12), 'v:val.type'))))
