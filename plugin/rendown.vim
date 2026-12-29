" rendown.vim - Render Markdown in the buffer you edit
" Maintainer:   Hung Nguyen
" Version:      0.1

" Kept as legacy script so older Vims reach the version check below instead
" of failing on vim9script.
if exists('g:loaded_rendown')
    finish
endif
let g:loaded_rendown = 1

" Virtual text needs 9.0.0067.
if !has('patch-9.0.0067') || !has('textprop') || !has('conceal')
    finish
endif

command! -bar RendownEnable  call rendown#Enable()
command! -bar RendownDisable call rendown#Disable()
command! -bar RendownToggle  call rendown#Toggle()
command! -bar RendownRefresh call rendown#Refresh()

augroup rendown
    autocmd!
    autocmd FileType * call rendown#OnFileType()
    autocmd WinEnter,BufWinEnter * call rendown#OnWinEnter()
    autocmd WinScrolled * call rendown#OnViewChange()
    if exists('##WinResized')
        autocmd WinResized * call rendown#OnViewChange()
    endif
    autocmd ColorScheme * call rendown#DefineHighlights()
augroup END
