# rendown.vim

Render Markdown right in the buffer you're editing.  Headings, lists,
checkboxes, code blocks, tables, rules and block quotes get icons and colors,
and the line under the cursor goes back to plain Markdown so you can edit it.

    # Heading           ->  ◉ Heading
    - [ ] todo          ->  ☐ todo
    - [x] done          ->  ☑ done
    > quote             ->  ▌ quote

There's no Treesitter and no external program involved: a small Vim9 script
parser does the work, so there's no grammar to break when something upgrades.

Math isn't rendered yet.

## Installation

Requires Vim 9.1 or newer, with `+textprop` and `+conceal`.  For
Neovim, see [render-markdown.nvim][].

Install using your favorite package manager, or use Vim's built-in package
support:

    mkdir -p ~/.vim/pack/hvng/start
    cd ~/.vim/pack/hvng/start
    git clone https://github.com/hvng/vim-rendown.git
    vim -u NONE -c "helptags vim-rendown/doc" -c q

Markdown buffers are rendered automatically.

## FAQ

> The icons show up as boxes.

The default icons are plain Unicode and should work with most fonts.  If you
have a [Nerd Font][], you can switch to it.  For no symbols at all, use
`'ascii'`:

    let g:rendown = {'icons': 'nerd'}

> How do I turn it off for a buffer?

`:RendownToggle`.  See `:help rendown` for everything else.

## Contributing

Run `make test` before sending a pull request.  The screen tests compare
against snapshots in `test/screen/`; if you meant to change the output,
`UPDATE=1 make screen` rewrites them.  Use `make test VIMPROG=path/to/vim` to
test another Vim.  `test/showcase.md` has one of everything for trying things
out by hand.

## License

MIT.  See `LICENSE`.

[render-markdown.nvim]: https://github.com/MeanderingProgrammer/render-markdown.nvim
[Nerd Font]: https://www.nerdfonts.com/
