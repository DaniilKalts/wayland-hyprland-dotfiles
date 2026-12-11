# Neovim

Neovim 0.13.0 config for Go and Python backend work, on lazy.nvim. Starts in about 30 ms;
almost every plugin loads only when its file type, command or key is first used.

Everything is frozen: Neovim itself and every plugin stay at one fixed version
until you change it on purpose (see [Versions](#versions)).

Press `<Space>` and wait to see every mapping by group.

## Layout

```
init.lua                    loads lua/config/*, then the plugins
after/ftplugin/go.lua       Go buffers: tabs, shown 4 columns wide
after/ftplugin/markdown.lua Markdown buffers: soft wrap at words, 2-space indent
lua/config/
  options.lua               editor options, <leader> = Space
  keymaps.lua               mappings that don't belong to a plugin
  diagnostics.lua           how errors are shown, ]e [e and <Space>e
  autocmds.lua              project-root cwd, restore cursor, compose filetype, ...
  lazy.lua                  plugin manager bootstrap; every plugin pinned
lua/plugins/
  ui/          colorscheme (Dracula), statusline, bufferline, which-key
  editor/      snacks (dashboard, picker), neo-tree, gitsigns,
               grug-far, toggleterm, multi-cursor, mini,
               todo-comments
  languages/   treesitter, lsp (servers and diagnostics), completion,
               formatting, linting
  tools/       render-markdown, silicon
```

Each file holds one plugin (or a small family) with its mappings.

## Go

- **gopls** gives completion (including packages not imported yet), hover,
  rename, code actions, inlay hints and code lenses in `go.mod`.
- **Save** runs `goimports`: gofmt plus adding and removing imports.
- **golangci-lint** runs on open and save with the project's `.golangci.yml`,
  adding errcheck, staticcheck and the rest to gopls' own checks.
- Mason installs all of these (`:Mason` shows them).

## Python

- **basedpyright** gives types, completion (including auto-imports), hover,
  rename and inlay hints. It finds the project's `.venv` or `venv` (or an
  activated `$VIRTUAL_ENV`) by itself, so installed packages resolve.
  Type checking is `standard`; a `[tool.basedpyright]` section in
  `pyproject.toml` overrides it.
- **ruff** lints as you type with the project's `pyproject.toml` / `ruff.toml`.
- **Save** sorts imports and formats with ruff (black style).
- Indent is 4 spaces (Neovim's PEP 8 default).

## YAML

- **yamlls** checks files against their schema from SchemaStore (GitHub
  Actions, docker compose, Kubernetes, ...): completion, hover and errors for
  wrong keys. Compose files also get the docker compose server.
- **Save** formats with prettier (a project `.prettierrc` is respected).

## Markdown

- **marksman**: `gd` follows a link, `gO` lists headings, `<Space>r` renames a
  heading everywhere, completion for links, errors for broken links.
- **Save** formats with prettier; `<Space>m` toggles rendered view.
- Long lines wrap on screen at word boundaries.

## Keys

| Keys | Action |
| --- | --- |
| `<C-p>` / `<C-g>` | find files / grep the project |
| `<C-e>` | file tree |
| `<Tab>` / `<S-Tab>`, `<Space>1`..`9` | next / previous buffer, buffer by number |
| `<Space>w` | close buffer (the dashboard returns after the last one) |
| `<C-h/j/k/l>` (your keyboard sends them as arrows) | move between windows |
| `<C-t>`, `<M-1>`..`<M-6>` | terminal; numbered terminals (4-6 vertical) |
| `<C-s>` | search and replace across the project (on a selection: screenshot it) |
| `gd` / `<Space>d` | go to definition |
| `grr` / `<Space>R` | references |
| `gri` / `<Space>I` | implementations (interfaces) |
| `grt` / `<Space>D` | type definition |
| `K` / `<Space>i` | documentation |
| `<Space>r` | rename |
| `]d` `[d`, `]e` `[e` | next/previous diagnostic, error; `<Space>e` shows the full message |
| `]f` `[f` | next/previous function; `af` `if` `ac` `aa` select function/type/argument |
| `]h` `[h` | next/previous git change; `<Space>g…` git actions |
| `<Space>f…` / `<Space>s…` | find (files, recent, buffers, projects) / search (symbols, diagnostics, help, TODOs) |
| `<Space>u…` | toggles: inlay hints, diagnostics, wrap, relative numbers, spell, format on save |
| `gcc`, `gc{motion}`, `gco` `gcO` | comment lines; add a comment below / above |
| `<C-n>`, `<C-Down>` `<C-Up>` | multiple cursors |
| `<C-M-h/j/k/l>` (arrives as `<M-arrows>`) | move the line or selection |

Completion: `<CR>` accepts, `<C-j>` `<C-k>` (or `<C-n>` `<C-p>`) move,
`<C-Space>` opens it, `<Tab>` jumps through snippet fields.

## Notes

The code has no comments; the reasons behind the less obvious parts are here.

- The keyboard sends `Ctrl+h/j/k/l` as arrow keys, so arrows switch windows and
  `Alt`/`Ctrl+Alt` + arrows move lines (`lua/config/keymaps.lua`, `mini.lua`).
- Tailwind's server starts only in projects with a Tailwind/PostCSS config or
  `tailwindcss` in `package.json`; lspconfig's default starts it in every git repo.
- ruff's hover is off (basedpyright gives the documentation) and basedpyright's
  organize-imports is off (ruff sorts imports on save).
- golangci-lint results skip `typecheck` issues, which gopls already reports.
- LSP semantic tokens are off; highlighting comes from Tree-sitter only.

## Adding a language

1. Add its parser to `parsers` in `lua/plugins/languages/treesitter.lua`.
2. Add its server to `servers` in `lua/plugins/languages/lsp.lua` (name from
   `:help lspconfig-all`). Mason installs it on the next start.
3. If it needs a formatter other than the server's, add it to
   `formatters_by_ft` in `lua/plugins/languages/formatting.lua`.

## Versions

Nothing updates by itself, so the config keeps working as it is.

- **Neovim** is one fixed release, `NVIM_VERSION` in
  `bin/install-neovim.sh` (installed to `~/.local/opt`, linked as
  `~/.local/bin/nvim`), not Arch's `neovim` package, which follows every release.
- **Plugins** stay at the commits in `lazy-lock.json`. Every spec has
  `pin = true`, so `:Lazy update` and `:Lazy sync` leave them alone, and a
  fresh install checks out exactly those commits.
- **Parsers** come with the pinned nvim-treesitter, so they are frozen too.
- **Language servers and tools** from Mason are installed once and never
  updated on their own. They are not frozen to a version on a fresh install,
  because they have to keep up with your Go version.

To upgrade one plugin on purpose: remove its `pin = true`, run
`:Lazy update <name>`, check that everything still works, put the pin back and
commit `lazy-lock.json`. To upgrade Neovim: change `NVIM_VERSION` and
`NVIM_SHA256` in `bin/install-neovim.sh` and run it.

## Maintenance

| Command | What it does |
| --- | --- |
| `:Lazy restore` | put plugins back to the commits in `lazy-lock.json` |
| `:Lazy clean` | delete plugins that are no longer in the config |
| `:Mason` | language servers and tools |
| `:checkhealth` | check everything; `:checkhealth vim.lsp` for language servers |
| `:ConformInfo` | which formatter runs for the current file, and its log |
