vim9script
import autoload 'rendown/config.vim'

def g:Test_default_preset_is_unicode()
    unlet! g:rendown
    var cfg = config.Get()
    assert_equal('unicode', cfg.icons)
    assert_equal(config.PRESETS.unicode.heading, cfg.heading.icons)
enddef

def g:Test_layering()
    g:rendown = {icons: 'ascii', debounce: 10, bullet: {icons: ['>']}}
    b:rendown = {debounce: 5}
    var cfg = config.Get()
    assert_equal(5, cfg.debounce)
    assert_equal(['>'], cfg.bullet.icons)
    assert_equal('[x]', cfg.checkbox.icons.checked)
    assert_true(cfg.heading.enabled)
    unlet g:rendown b:rendown
enddef

def g:Test_unknown_preset_falls_back()
    g:rendown = {icons: 'nope'}
    assert_equal(config.PRESETS.unicode.dash, config.Get().dash.icons)
    unlet g:rendown
enddef

def g:Test_custom_callout()
    g:rendown = {callout: {kinds: {idea: {title: 'Idea', hl: 'Todo', icon: '*'}}}}
    var cfg = config.Get()
    assert_equal('Idea', cfg.callout.kinds.idea.title)
    assert_equal('Note', cfg.callout.kinds.note.title)
    unlet g:rendown
enddef
