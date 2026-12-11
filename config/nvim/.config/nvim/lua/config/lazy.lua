local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
local lockfile = vim.fn.stdpath("config") .. "/lazy-lock.json"

local function locked_commit(name)
  local ok, lock = pcall(function() return vim.json.decode(table.concat(vim.fn.readfile(lockfile), "\n")) end)
  return ok and lock[name] and lock[name].commit or nil
end

if not vim.uv.fs_stat(lazypath) then
  local repo = "https://github.com/folke/lazy.nvim.git"
  local out = vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable", repo, lazypath })
  local commit = vim.v.shell_error == 0 and locked_commit("lazy.nvim")
  if commit then out = vim.fn.system({ "git", "-C", lazypath, "checkout", "--quiet", commit }) end
  if vim.v.shell_error ~= 0 then
    vim.api.nvim_echo({ { "Failed to install lazy.nvim:\n", "ErrorMsg" }, { out } }, true, {})
    return
  end
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup({
  spec = {
    { "folke/lazy.nvim", pin = true },
    { "nvim-lua/plenary.nvim", pin = true, lazy = true },
    { "nvim-tree/nvim-web-devicons", pin = true, lazy = true },
    { "MunifTanjim/nui.nvim", pin = true, lazy = true },
    { import = "plugins.ui" },
    { import = "plugins.editor" },
    { import = "plugins.languages" },
    { import = "plugins.tools" },
  },
  install = { colorscheme = { "dracula" } },
  rocks = { enabled = false },
  change_detection = { notify = false },
  git = { timeout = 300 },
  performance = {
    rtp = {
      disabled_plugins = { "gzip", "netrwPlugin", "tarPlugin", "tohtml", "tutor", "zipPlugin" },
    },
  },
})
