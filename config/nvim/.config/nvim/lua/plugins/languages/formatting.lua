return {
  "stevearc/conform.nvim",
  pin = true,
  event = "BufWritePre",
  cmd = "ConformInfo",
  opts = {
    formatters_by_ft = {
      go = { "goimports" },
      python = { "ruff_organize_imports", "ruff_format" },
      lua = { "stylua" },
      json = { lsp_format = "never" },
      jsonc = { lsp_format = "never" },
      yaml = { "prettier" },
      markdown = { "prettier" },
      dockerfile = { lsp_format = "never" },
    },
    default_format_opts = { lsp_format = "fallback" },
    notify_on_error = false,
    formatters = {
      stylua = { require_cwd = true },
    },
    format_on_save = function()
      if vim.g.autoformat == false then return end
      return { timeout_ms = 3000 }
    end,
  },
}
