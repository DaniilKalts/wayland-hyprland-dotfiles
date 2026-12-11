return {
  "michaelrommel/nvim-silicon",
  pin = true,
  cmd = "Silicon",
  keys = {
    { "<C-s>", function() require("nvim-silicon").shoot() end, mode = "x", desc = "Screenshot selection" },
  },
  opts = {
    font = "JetBrainsMono Nerd Font=34;Noto Color Emoji=34",
    theme = "Dracula",
    background = "#21222C",
    output = function() return "~/pictures/screenshots/code_" .. os.date("%Y-%m-%d_%H-%M-%S") .. ".png" end,
    window_title = function() return vim.fn.fnamemodify(vim.api.nvim_buf_get_name(0), ":t") end,
  },
}
