vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

vim.g.loaded_node_provider = 0
vim.g.loaded_perl_provider = 0
vim.g.loaded_python3_provider = 0
vim.g.loaded_ruby_provider = 0

local opt = vim.opt

opt.termguicolors = true
opt.number = true
opt.relativenumber = true
opt.signcolumn = "yes"
opt.cursorline = true
opt.scrolloff = 999
opt.sidescrolloff = 8
opt.wrap = false
opt.showmode = false
opt.ruler = false
opt.splitright = true
opt.splitbelow = true
opt.winborder = "rounded"
opt.confirm = true

opt.tabstop = 2
opt.shiftwidth = 2
opt.softtabstop = 2
opt.expandtab = true

opt.ignorecase = true
opt.smartcase = true
opt.inccommand = "split"

opt.undofile = true
opt.virtualedit = "block"
opt.updatetime = 250
opt.timeoutlen = 300

vim.schedule(function() opt.clipboard = "unnamedplus" end)
