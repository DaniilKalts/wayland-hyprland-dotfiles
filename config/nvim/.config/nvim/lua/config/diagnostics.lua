local severity = vim.diagnostic.severity

vim.diagnostic.config({
  severity_sort = true,
  underline = true,
  update_in_insert = false,
  virtual_text = { source = "if_many" },
  float = { source = "if_many" },
  signs = {
    text = {
      [severity.ERROR] = "✘",
      [severity.WARN] = "",
      [severity.HINT] = "",
      [severity.INFO] = "",
    },
    numhl = {
      [severity.ERROR] = "DiagnosticSignError",
      [severity.WARN] = "DiagnosticSignWarn",
      [severity.HINT] = "DiagnosticSignHint",
      [severity.INFO] = "DiagnosticSignInfo",
    },
  },
  jump = {
    on_jump = function(diagnostic, buf)
      if diagnostic then vim.diagnostic.open_float({ bufnr = buf, scope = "cursor", focus = false }) end
    end,
  },
})

local function jump_to_error(count)
  return function() vim.diagnostic.jump({ count = count, severity = severity.ERROR }) end
end

vim.keymap.set("n", "]e", jump_to_error(1), { desc = "Next error" })
vim.keymap.set("n", "[e", jump_to_error(-1), { desc = "Previous error" })
vim.keymap.set("n", "<leader>e", vim.diagnostic.open_float, { desc = "Line diagnostics" })
