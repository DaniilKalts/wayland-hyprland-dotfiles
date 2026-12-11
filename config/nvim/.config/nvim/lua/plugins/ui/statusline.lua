local function gitsigns_diff()
  local status = vim.b.gitsigns_status_dict
  if status then return { added = status.added, modified = status.changed, removed = status.removed } end
end

return {
  "nvim-lualine/lualine.nvim",
  pin = true,
  event = "VeryLazy",
  dependencies = { "nvim-tree/nvim-web-devicons" },
  opts = {
    options = {
      theme = "dracula",
      disabled_filetypes = { statusline = { "snacks_dashboard" } },
    },
    sections = {
      lualine_a = { { "mode", separator = { left = "" } } },
      lualine_b = { "filename", "branch", { "diff", source = gitsigns_diff } },
      lualine_c = { "diagnostics" },
      lualine_x = { "lsp_status", "encoding", "fileformat" },
      lualine_y = { "filetype", "progress" },
      lualine_z = { { "location", separator = { right = "" } } },
    },
    inactive_sections = {
      lualine_a = { "filename" },
      lualine_b = {},
      lualine_c = {},
      lualine_x = {},
      lualine_y = {},
      lualine_z = { "location" },
    },
  },
}
