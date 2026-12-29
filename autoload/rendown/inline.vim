vim9script

# Each item hides its markers and highlights `text`, both as [col, end_col)
# byte ranges with 1-based columns.
const EMPHASIS = [
    ['bolditalic', '\v\\@<!\*\*\*(\S|\S.{-}\S)\*\*\*'],
    ['bold', '\v\\@<!\*\*(\S|\S.{-}\S)\*\*'],
    ['bold', '\v%(\w|_)@<!__(\S|\S.{-}\S)__%(\w|_)@!'],
    ['italic', '\v\\@<!\*@<!\*([^* \t]|[^* \t].{-}[^* \t])\*\*@!'],
    ['italic', '\v%(\w|_)@<!_([^_ \t]|[^_ \t].{-}[^_ \t])_%(\w|_)@!'],
    ['strike', '\v\\@<!\~\~(\S|\S.{-}\S)\~\~'],
    ['mark', '\v\\@<!\=\=(\S|\S.{-}\S)\=\='],
]
# `$` must hug its content, and a closing one can't be followed by a digit,
# so prices like $5 and $10 stay text.
const RE_MATH = '\v\\@<!\$@<!(\$\$?)(\S|\S.{-}[^ \t\\])\1%(\$|\d)@!'
const SYMBOLS = {
    alpha: 'α', beta: 'β', gamma: 'γ', delta: 'δ', epsilon: 'ϵ', varepsilon: 'ε',
    zeta: 'ζ', eta: 'η', theta: 'θ', vartheta: 'ϑ', iota: 'ι', kappa: 'κ',
    lambda: 'λ', mu: 'μ', nu: 'ν', xi: 'ξ', pi: 'π', varpi: 'ϖ', rho: 'ρ',
    varrho: 'ϱ', sigma: 'σ', varsigma: 'ς', tau: 'τ', upsilon: 'υ', phi: 'ϕ',
    varphi: 'φ', chi: 'χ', psi: 'ψ', omega: 'ω',
    Gamma: 'Γ', Delta: 'Δ', Theta: 'Θ', Lambda: 'Λ', Xi: 'Ξ', Pi: 'Π', Sigma: 'Σ',
    Upsilon: 'Υ', Phi: 'Φ', Psi: 'Ψ', Omega: 'Ω',
    times: '×', div: '÷', pm: '±', mp: '∓', cdot: '⋅', circ: '∘', ast: '∗',
    star: '⋆', oplus: '⊕', otimes: '⊗', cup: '∪', cap: '∩', wedge: '∧', land: '∧',
    vee: '∨', lor: '∨', neg: '¬', lnot: '¬', setminus: '∖',
    leq: '≤', le: '≤', geq: '≥', ge: '≥', neq: '≠', ne: '≠', approx: '≈',
    equiv: '≡', sim: '∼', simeq: '≃', cong: '≅', propto: '∝', ll: '≪', gg: '≫',
    in: '∈', notin: '∉', ni: '∋', subset: '⊂', supset: '⊃', subseteq: '⊆',
    supseteq: '⊇', perp: '⊥', parallel: '∥', mid: '∣',
    to: '→', rightarrow: '→', leftarrow: '←', gets: '←', leftrightarrow: '↔',
    Rightarrow: '⇒', Leftarrow: '⇐', Leftrightarrow: '⇔', implies: '⟹',
    iff: '⟺', mapsto: '↦', uparrow: '↑', downarrow: '↓',
    infty: '∞', partial: '∂', nabla: '∇', forall: '∀', exists: '∃', nexists: '∄',
    emptyset: '∅', varnothing: '∅', sum: '∑', prod: '∏', int: '∫', oint: '∮',
    sqrt: '√', ldots: '…', cdots: '⋯', dots: '…', angle: '∠', prime: '′',
    hbar: 'ℏ', ell: 'ℓ', Re: 'ℜ', Im: 'ℑ', aleph: 'ℵ', top: '⊤', bot: '⊥',
    langle: '⟨', rangle: '⟩', lceil: '⌈', rceil: '⌉', lfloor: '⌊', rfloor: '⌋',
}
const RE_LINK = '\v\\@<!(!?)\[([^\]]*)\]\(([^)]*)\)'
const RE_AUTOLINK = '\v\<%(https?|ftp|mailto):[^> \t]+\>'

def Overlaps(taken: list<list<number>>, s: number, e: number): bool
    for [ts, te] in taken
        if s < te && ts < e
            return true
        endif
    endfor
    return false
enddef

# Code spans close on a run of exactly as many backticks as they opened with.
def CodeSpans(line: string, items: list<dict<any>>, taken: list<list<number>>)
    var i = 0
    while true
        var [run, s, e] = matchstrpos(line, '`\+', i)
        if s < 0
            return
        endif
        var j = e
        var close = -1
        while true
            var [r2, s2, e2] = matchstrpos(line, '`\+', j)
            if s2 < 0
                break
            endif
            if e2 - s2 == len(run)
                close = s2
                break
            endif
            j = e2
        endwhile
        if close < 0
            i = e
            continue
        endif
        var n = len(run)
        items->add({
            kind: 'code', text: [e + 1, close + 1],
            hide: [[s + 1, e + 1], [close + 1, close + n + 1]],
        })
        taken->add([s, close + n])
        i = close + n
    endwhile
enddef

def Math(line: string, items: list<dict<any>>, taken: list<list<number>>)
    var i = 0
    while true
        var m = matchlist(line, RE_MATH, i)
        if empty(m)
            break
        endif
        var s = match(line, RE_MATH, i)
        var e = s + len(m[0])
        var d = len(m[1])
        if Overlaps(taken, s, e)
            i = s + 1
            continue
        endif
        var subs: list<list<any>> = []
        var j = s + d
        while true
            var [cmd, cs, ce] = matchstrpos(line, '\\\a\+', j)
            if cs < 0 || ce > e - d
                break
            endif
            if has_key(SYMBOLS, cmd[1 :])
                subs->add([cs + 1, ce + 1, SYMBOLS[cmd[1 :]]])
            endif
            j = ce
        endwhile
        items->add({
            kind: 'math', text: [s + d + 1, e - d + 1],
            hide: [[s + 1, s + d + 1], [e - d + 1, e + 1]], subs: subs,
        })
        taken->add([s, e])
        i = e
    endwhile
enddef

def Links(line: string, items: list<dict<any>>, taken: list<list<number>>)
    var i = 0
    while true
        var m = matchlist(line, RE_LINK, i)
        if empty(m)
            break
        endif
        var s = match(line, RE_LINK, i)
        var e = s + len(m[0])
        if !Overlaps(taken, s, e)
            var bracket = s + len(m[1])
            var text_end = bracket + 1 + len(m[2])
            items->add({
                kind: m[1] == '!' ? 'image' : 'link',
                text: [bracket + 2, text_end + 1],
                hide: [[s + 1, bracket + 2], [text_end + 1, e + 1]],
            })
            taken->add([s, e])
        endif
        i = e
    endwhile
    i = 0
    while true
        var [url, s, e] = matchstrpos(line, RE_AUTOLINK, i)
        if s < 0
            break
        endif
        if !Overlaps(taken, s, e)
            items->add({
                kind: 'link', text: [s + 2, e],
                hide: [[s + 1, s + 2], [e, e + 1]],
            })
            taken->add([s, e])
        endif
        i = e
    endwhile
enddef

export def Parse(line: string): list<dict<any>>
    var items: list<dict<any>> = []
    if line !~ '[`*_~=\[<$]'
        return items
    endif
    var taken: list<list<number>> = []
    CodeSpans(line, items, taken)
    Math(line, items, taken)
    Links(line, items, taken)
    # Markers are claimed one by one so emphasis can nest, e.g. **a *b* c**.
    for [kind, pat] in EMPHASIS
        var i = 0
        while true
            var m = matchlist(line, pat, i)
            if empty(m)
                break
            endif
            var s = match(line, pat, i)
            var e = s + len(m[0])
            var mlen = (len(m[0]) - len(m[1])) / 2
            if Overlaps(taken, s, s + mlen) || Overlaps(taken, e - mlen, e)
                i = s + 1
                continue
            endif
            items->add({
                kind: kind, text: [s + mlen + 1, e - mlen + 1],
                hide: [[s + 1, s + mlen + 1], [e - mlen + 1, e + 1]],
            })
            taken->add([s, s + mlen])
            taken->add([e - mlen, e])
            i = e
        endwhile
    endfor
    return items
enddef
