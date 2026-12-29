let g:rendown = {'sign': {'enabled': v:true}}
RendownRefresh
call assert_equal(['RendownH1', 'RendownH2'], uniq(sort(map(sign_getplaced('', {'group': 'rendown'})[0].signs, 'sign_getdefined(v:val.name)[0].texthl'))))
RendownDisable
call assert_equal([], sign_getplaced('', {'group': 'rendown'})[0].signs)
RendownEnable
