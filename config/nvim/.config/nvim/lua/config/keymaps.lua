local map = vim.keymap.set

local function close_lsp_popup()
  local popup = vim.w.lsp_floating_bufnr and vim.api.nvim_get_current_win() or vim.b.lsp_floating_preview
  if popup and vim.api.nvim_win_is_valid(popup) then vim.api.nvim_win_close(popup, true) end
end

map("i", "jk", "<Esc>", { desc = "Exit insert mode" })
map("n", "<Esc>", function()
  close_lsp_popup()
  vim.cmd.nohlsearch()
end, { desc = "Close popup and clear search highlight" })
map("n", "<leader>h", "<Cmd>nohlsearch<CR>", { desc = "Clear search highlight" })
map("n", "<C-i>", "<C-i>", { desc = "Jump forward" })

map("x", "<", "<gv", { desc = "Indent left" })
map("x", ">", ">gv", { desc = "Indent right" })

for key, arrow in pairs({ h = "Left", j = "Down", k = "Up", l = "Right" }) do
  local desc = "Go to " .. arrow:lower() .. " window"
  map("n", "<C-" .. key .. ">", "<C-w>" .. key, { desc = desc })
  map("n", "<" .. arrow .. ">", "<C-w>" .. key, { desc = desc })
  map("t", "<C-" .. key .. ">", [[<C-\><C-n><C-w>]] .. key, { desc = desc })
end

map("n", "<leader>=", "<Cmd>vertical resize +5<CR>", { desc = "Widen window" })
map("n", "<leader>-", "<Cmd>vertical resize -5<CR>", { desc = "Narrow window" })

map("n", "gco", "o<Esc>Vcx<Esc><Cmd>normal gcc<CR>fxa<BS>", { desc = "Add comment below" })
map("n", "gcO", "O<Esc>Vcx<Esc><Cmd>normal gcc<CR>fxa<BS>", { desc = "Add comment above" })
