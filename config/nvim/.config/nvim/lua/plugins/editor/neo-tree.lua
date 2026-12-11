local function load_for_directory_argument()
  local arg = vim.fn.argv(0)
  local stat = arg ~= "" and vim.uv.fs_stat(arg)
  if stat and stat.type == "directory" then require("neo-tree") end
end

return {
  "nvim-neo-tree/neo-tree.nvim",
  pin = true,
  branch = "v3.x",
  cmd = "Neotree",
  dependencies = { "nvim-lua/plenary.nvim", "nvim-tree/nvim-web-devicons", "MunifTanjim/nui.nvim" },
  keys = {
    { "<C-e>", "<Cmd>Neotree toggle<CR>", desc = "File tree" },
  },
  init = function()
    vim.api.nvim_create_autocmd("BufEnter", {
      group = vim.api.nvim_create_augroup("user_neotree_start", { clear = true }),
      once = true,
      callback = load_for_directory_argument,
    })
  end,
  opts = {
    log_level = "warn",
    close_if_last_window = true,
    window = { width = 35 },
    filesystem = {
      follow_current_file = { enabled = true },
      use_libuv_file_watcher = true,
      group_empty_dirs = true,
      hijack_netrw_behavior = "open_default",
      filtered_items = { hide_dotfiles = true, hide_gitignored = true },
    },
  },
}
