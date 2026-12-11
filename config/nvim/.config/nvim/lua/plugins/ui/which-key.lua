local spec = {
  { "<leader>f", group = "find" },
  { "<leader>g", group = "git" },
  { "<leader>s", group = "search" },
  { "<leader>u", group = "toggle" },
  { "[", group = "previous" },
  { "]", group = "next" },
  { "g", group = "goto" },
  { "gr", group = "lsp" },
  { "<leader>w", hidden = true },
  { "<leader>h", hidden = true },
  { "<leader>e", hidden = true },
  { "<leader>H", hidden = true },
}
for i = 0, 9 do
  table.insert(spec, { "<leader>" .. i, hidden = true })
end

return {
  "folke/which-key.nvim",
  pin = true,
  event = "VeryLazy",
  opts = { spec = spec },
}
