vim9script

import autoload 'rendown/config.vim'
import autoload 'rendown/parser.vim'
import autoload 'rendown/render.vim'

var state: dict<dict<any>> = {}
var highlights_defined = false

export def DefineHighlights()
    var groups = {
        RendownH1: 'Title', RendownH2: 'Constant', RendownH3: 'Statement',
        RendownH4: 'Identifier', RendownH5: 'Type', RendownH6: 'Special',
        RendownBullet: 'Special', RendownUnchecked: 'Identifier',
        RendownChecked: 'String', RendownProgress: 'Type',
        RendownCheckedText: 'Comment', RendownCodeLabel: 'Special',
        RendownDash: 'LineNr', RendownQuote: 'Comment',
    }
    for [group, target] in items(groups)
        execute 'highlight default link' group target
    endfor
    highlight default RendownBold term=bold cterm=bold gui=bold
    highlight default RendownItalic term=italic cterm=italic gui=italic
    highlight default RendownBoldItalic term=bold,italic cterm=bold,italic gui=bold,italic
    highlight default RendownStrike
        \ term=strikethrough cterm=strikethrough gui=strikethrough
    highlight default link RendownMark Search
    highlight default link RendownCodeSpan RendownCode
    highlight default link RendownLink Underlined
    highlight default link RendownMath Special
    highlight default link RendownTableBorder Delimiter
    highlight default link RendownCalloutNote Identifier
    highlight default link RendownCalloutTip String
    highlight default link RendownCalloutImportant Special
    highlight default link RendownCalloutWarning Type
    highlight default link RendownCalloutCaution WarningMsg
    highlight default RendownTableHead term=bold cterm=bold gui=bold
    # No builtin group has a faint background.
    if &termguicolors || has('gui_running') || str2nr(&t_Co) >= 256
        if &background == 'dark'
            highlight default RendownCode ctermbg=235 guibg=#262626
        else
            highlight default RendownCode ctermbg=254 guibg=#eeeeee
        endif
    else
        highlight default link RendownCode CursorColumn
    endif
enddef

def Enabled(bufnr: number): bool
    return has_key(state, bufnr)
enddef

def OnChange(bufnr: number, changes: list<dict<any>>)
    if !Enabled(bufnr)
        return
    endif
    var s = state[bufnr]
    for change in changes
        s.dirty = parser.AddChange(s.dirty, change)
    endfor
enddef

def Doc(bufnr: number): parser.Doc
    var s = state[bufnr]
    listener_flush(bufnr)
    var tick = getbufvar(bufnr, 'changedtick')
    if s.tick != tick
        var lines = getbufline(bufnr, 1, '$')
        # Without a recorded change (e.g. the first render) only a full parse
        # is safe.
        s.doc = s.doc == null_object || empty(s.dirty)
            ? parser.Parse(lines)
            : parser.Update(s.doc, lines, s.dirty)
        s.dirty = {}
        s.tick = tick
    endif
    return s.doc
enddef

def SetupWindow(winid: number)
    if getwinvar(winid, 'rendown_saved', {}) == {}
        setwinvar(winid, 'rendown_saved', {
            conceallevel: getwinvar(winid, '&conceallevel'),
            concealcursor: getwinvar(winid, '&concealcursor'),
        })
    endif
    setwinvar(winid, '&conceallevel', 2)
    setwinvar(winid, '&concealcursor', '')
enddef

def RestoreWindow(winid: number)
    var saved = getwinvar(winid, 'rendown_saved', {})
    if saved != {}
        setwinvar(winid, '&conceallevel', saved.conceallevel)
        setwinvar(winid, '&concealcursor', saved.concealcursor)
        setwinvar(winid, 'rendown_saved', {})
    endif
    render.ClearWindow(winid)
enddef

# Only the current window reveals lines.  Text properties belong to the
# buffer, so a line revealed for one window is revealed in all of them, and
# revealing every window's cursor line would leave raw lines all over.
def RevealLines(bufnr: number, cfg: dict<any>): dict<bool>
    var lines: dict<bool> = {}
    if !cfg.anti_conceal.enabled || bufnr != bufnr()
        return lines
    endif
    var [a, b] = [line('.'), line('.')]
    if mode() =~ "^[vV\<C-v>]"
        [a, b] = sort([line('v'), line('.')], 'n')
    endif
    for lnum in range(max([1, a - cfg.anti_conceal.above]), b + cfg.anti_conceal.below)
        lines[lnum] = true
    endfor
    return lines
enddef

def RevealKey(lines: dict<bool>): string
    return string(keys(lines)->sort())
enddef

def MergeRanges(ranges: list<list<number>>): list<list<number>>
    var merged: list<list<number>> = []
    for [top, bot] in sort(ranges, (a, b) => a[0] - b[0])
        if !empty(merged) && top <= merged[-1][1] + 1
            merged[-1][1] = max([merged[-1][1], bot])
        else
            merged->add([top, bot])
        endif
    endfor
    return merged
enddef

export def Render(bufnr: number = bufnr())
    if !Enabled(bufnr) || !bufexists(bufnr)
        return
    endif
    var s = state[bufnr]
    var wins = win_findbuf(bufnr)
    if empty(wins)
        return
    endif
    var linecount = getbufinfo(bufnr)[0].linecount
    var ranges: list<list<number>> = []
    var narrowest = 0
    for winid in wins
        var info = getwininfo(winid)[0]
        ranges->add([
            max([1, info.topline - s.cfg.margin]),
            min([linecount, info.botline + s.cfg.margin]),
        ])
        var w = info.width - info.textoff
        narrowest = narrowest == 0 ? w : min([narrowest, w])
    endfor
    var reveal = RevealLines(bufnr, s.cfg)
    var conceal = render.Draw(
        bufnr, s.cfg, Doc(bufnr), MergeRanges(ranges), reveal, narrowest)
    for winid in wins
        SetupWindow(winid)
        render.Conceal(winid, conceal)
    endfor
    s.reveal_key = RevealKey(reveal)
enddef

export def Schedule(bufnr: number = bufnr())
    if !Enabled(bufnr)
        return
    endif
    var s = state[bufnr]
    if s.timer != 0
        timer_stop(s.timer)
    endif
    s.timer = timer_start(s.cfg.debounce, (_) => {
        s.timer = 0
        Render(bufnr)
    })
enddef

# No debounce here: the cursor line has to turn raw right away.
def OnCursor()
    var bufnr = bufnr()
    if !Enabled(bufnr)
        return
    endif
    var s = state[bufnr]
    if s.timer == 0 && RevealKey(RevealLines(bufnr, s.cfg)) != get(s, 'reveal_key', '')
        Render(bufnr)
    endif
enddef

export def Enable(bufnr: number = bufnr())
    if Enabled(bufnr)
        Render(bufnr)
        return
    endif
    if !highlights_defined
        DefineHighlights()
        highlights_defined = true
    endif
    state[bufnr] = {
        tick: -1, doc: null_object, dirty: {}, cfg: config.Get(bufnr), timer: 0,
        listener: listener_add((b, _, _, _, changes) => OnChange(b, changes), bufnr),
    }
    # Leave a completefunc the user set alone.
    if state[bufnr].cfg.completion.enabled && getbufvar(bufnr, '&completefunc') == ''
        setbufvar(bufnr, '&completefunc', 'rendown#complete#Func')
    endif
    execute 'augroup' $'rendown_{bufnr}'
        autocmd!
        var buf = $'<buffer={bufnr}>'
        execute $'autocmd TextChanged,TextChangedI,TextChangedP {buf} Schedule({bufnr})'
        execute $'autocmd CursorMoved,CursorMovedI,ModeChanged {buf} OnCursor()'
        execute $'autocmd BufWinEnter <buffer={bufnr}> Render({bufnr})'
        execute $'autocmd BufWipeout <buffer={bufnr}> Forget({bufnr})'
    augroup END
    Render(bufnr)
enddef

def Forget(bufnr: number)
    if !Enabled(bufnr)
        return
    endif
    if state[bufnr].timer != 0
        timer_stop(state[bufnr].timer)
    endif
    listener_remove(state[bufnr].listener)
    state->remove(bufnr)
    if getbufvar(bufnr, '&completefunc') == 'rendown#complete#Func'
        setbufvar(bufnr, '&completefunc', '')
    endif
    execute $'silent! autocmd! rendown_{bufnr}'
    execute $'silent! augroup! rendown_{bufnr}'
enddef

export def Disable(bufnr: number = bufnr())
    if !Enabled(bufnr)
        return
    endif
    Forget(bufnr)
    render.Clear(bufnr)
    for winid in win_findbuf(bufnr)
        RestoreWindow(winid)
    endfor
enddef

export def Toggle(bufnr: number = bufnr())
    if Enabled(bufnr)
        Disable(bufnr)
    else
        Enable(bufnr)
    endif
enddef

export def Refresh()
    for bufnr in keys(state)->map((_, v) => str2nr(v))
        state[bufnr].cfg = config.Get(bufnr)
        Render(bufnr)
    endfor
enddef

# No debounce here either, or lines scrolled into view flash raw.
export def OnViewChange()
    var seen: dict<bool> = {}
    var wins = has_key(v:event, 'windows') ? v:event.windows
        : keys(v:event)->filter((_, k) => k =~ '^\d\+$')->map((_, k) => str2nr(k))
    for winid in wins
        var bufnr = winbufnr(winid)
        if bufnr > 0 && Enabled(bufnr) && !has_key(seen, bufnr)
            seen[bufnr] = true
            Render(bufnr)
        endif
    endfor
enddef

# Matches are per window, unlike text properties.
export def OnWinEnter()
    # The window we came from may show a buffer whose revealed line has to be
    # drawn again now that its window isn't current.
    var prev = winbufnr(winnr('#'))
    if prev > 0 && prev != bufnr() && Enabled(prev)
        Render(prev)
    endif
    if Enabled(bufnr())
        Render(bufnr())
    elseif getwinvar(0, 'rendown_saved', {}) != {}
        RestoreWindow(win_getid())
    endif
enddef

export def OnFileType()
    var bufnr = bufnr()
    var cfg = config.Get(bufnr)
    if cfg.enabled && index(cfg.filetypes, &filetype) >= 0
        Enable(bufnr)
    else
        Disable(bufnr)
    endif
enddef
