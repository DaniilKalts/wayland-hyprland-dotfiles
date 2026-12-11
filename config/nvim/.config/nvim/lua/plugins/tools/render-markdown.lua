return {
  "MeanderingProgrammer/render-markdown.nvim",
  pin = true,
  ft = "markdown",
  dependencies = { "nvim-treesitter/nvim-treesitter", "nvim-tree/nvim-web-devicons" },
  keys = {
    { "<leader>m", "<Cmd>RenderMarkdown toggle<CR>", ft = "markdown", desc = "Toggle Markdown rendering" },
  },
  opts = {},
}
