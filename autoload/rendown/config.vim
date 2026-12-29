vim9script

# There's no way to tell if a Nerd Font is installed, so the default only uses
# glyphs that ordinary fonts have.
export const PRESETS = {
    unicode: {
        heading: ['◉ ', '◎ ', '○ ', '✺ ', '✸ ', '✧ '],
        bullet: ['●', '○', '◆', '◇'],
        checkbox: {unchecked: '☐', checked: '☑', progress: '◐'},
        dash: '─',
        quote: '▌',
        code_label: '',
        link: {link: '', image: ''},
        table: {vertical: '│', horizontal: '─', top: '┌┬┐', middle: '├┼┤', bottom: '└┴┘'},
        callout: {
            note: '✎',
            tip: '✦',
            important: '❖',
            warning: '▲',
            caution: '✖',
            abstract: '≡',
            summary: '≡',
            tldr: '≡',
            info: '✎',
            todo: '☐',
            success: '✔',
            check: '✔',
            done: '✔',
            question: '?',
            help: '?',
            faq: '?',
            attention: '▲',
            failure: '✘',
            fail: '✘',
            missing: '✘',
            danger: '✖',
            error: '✖',
            bug: '✱',
            example: '▸',
            quote: '❝',
            cite: '❝',
        },
    },
    nerd: {
        heading: ['󰲡 ', '󰲣 ', '󰲥 ', '󰲧 ', '󰲩 ', '󰲫 '],
        bullet: ['●', '○', '◆', '◇'],
        checkbox: {unchecked: '󰄱', checked: '󰱒', progress: '󰥔'},
        dash: '─',
        quote: '▋',
        code_label: '󰅩 ',
        link: {link: '󰌹 ', image: '󰥶 '},
        table: {vertical: '│', horizontal: '─', top: '┌┬┐', middle: '├┼┤', bottom: '└┴┘'},
        callout: {
            note: '✎',
            tip: '✦',
            important: '❖',
            warning: '▲',
            caution: '✖',
            abstract: '≡',
            summary: '≡',
            tldr: '≡',
            info: '✎',
            todo: '☐',
            success: '✔',
            check: '✔',
            done: '✔',
            question: '?',
            help: '?',
            faq: '?',
            attention: '▲',
            failure: '✘',
            fail: '✘',
            missing: '✘',
            danger: '✖',
            error: '✖',
            bug: '✱',
            example: '▸',
            quote: '❝',
            cite: '❝',
        },
    },
    ascii: {
        heading: ['', '', '', '', '', ''],
        bullet: ['*', '-', '+', '-'],
        checkbox: {unchecked: '[ ]', checked: '[x]', progress: '[-]'},
        dash: '-',
        quote: '|',
        code_label: '',
        link: {link: '', image: ''},
        table: {vertical: '|', horizontal: '-', top: '+++', middle: '+++', bottom: '+++'},
        callout: {},
    },
}

export const DEFAULTS = {
    enabled: true,
    icons: 'unicode',
    filetypes: ['markdown'],
    debounce: 50,
    margin: 10,
    anti_conceal: {enabled: true, above: 0, below: 0},
    heading: {enabled: true},
    bullet: {enabled: true},
    checkbox: {enabled: true},
    code: {enabled: true, min_width: 0, pad_right: 2},
    dash: {enabled: true, width: 0},
    quote: {enabled: true},
    emphasis: {enabled: true},
    code_span: {enabled: true},
    link: {enabled: true},
    math: {enabled: true},
    sign: {enabled: false, priority: 5},
    completion: {enabled: true},
    table: {enabled: true, border: true},
    callout: {
        enabled: true,
        kinds: {
            note: {title: 'Note', hl: 'RendownCalloutNote'},
            tip: {title: 'Tip', hl: 'RendownCalloutTip'},
            important: {title: 'Important', hl: 'RendownCalloutImportant'},
            warning: {title: 'Warning', hl: 'RendownCalloutWarning'},
            caution: {title: 'Caution', hl: 'RendownCalloutCaution'},
            abstract: {title: 'Abstract', hl: 'RendownCalloutNote'},
            summary: {title: 'Summary', hl: 'RendownCalloutNote'},
            tldr: {title: 'Tldr', hl: 'RendownCalloutNote'},
            info: {title: 'Info', hl: 'RendownCalloutNote'},
            todo: {title: 'Todo', hl: 'RendownCalloutNote'},
            success: {title: 'Success', hl: 'RendownCalloutTip'},
            check: {title: 'Check', hl: 'RendownCalloutTip'},
            done: {title: 'Done', hl: 'RendownCalloutTip'},
            question: {title: 'Question', hl: 'RendownCalloutWarning'},
            help: {title: 'Help', hl: 'RendownCalloutWarning'},
            faq: {title: 'Faq', hl: 'RendownCalloutWarning'},
            attention: {title: 'Attention', hl: 'RendownCalloutWarning'},
            failure: {title: 'Failure', hl: 'RendownCalloutCaution'},
            fail: {title: 'Fail', hl: 'RendownCalloutCaution'},
            missing: {title: 'Missing', hl: 'RendownCalloutCaution'},
            danger: {title: 'Danger', hl: 'RendownCalloutCaution'},
            error: {title: 'Error', hl: 'RendownCalloutCaution'},
            bug: {title: 'Bug', hl: 'RendownCalloutCaution'},
            example: {title: 'Example', hl: 'RendownCalloutImportant'},
            quote: {title: 'Quote', hl: 'RendownQuote'},
            cite: {title: 'Cite', hl: 'RendownQuote'},
        },
    },
}

export def Merge(base: dict<any>, over: dict<any>): dict<any>
    var out = deepcopy(base)
    for [k, v] in items(over)
        if type(v) == v:t_dict && type(get(out, k, 0)) == v:t_dict
            out[k] = Merge(out[k], v)
        else
            out[k] = deepcopy(v)
        endif
    endfor
    return out
enddef

export def Get(bufnr: number = bufnr()): dict<any>
    var cfg = Merge(DEFAULTS, get(g:, 'rendown', {}))
    cfg = Merge(cfg, getbufvar(bufnr, 'rendown', {}))
    var preset = get(PRESETS, cfg.icons, PRESETS.unicode)
    for name in keys(preset)
        if name == 'code_label'
            if !has_key(cfg.code, 'label')
                cfg.code.label = preset.code_label
            endif
        elseif !has_key(cfg[name], 'icons')
            cfg[name].icons = deepcopy(preset[name])
        endif
    endfor
    return cfg
enddef
