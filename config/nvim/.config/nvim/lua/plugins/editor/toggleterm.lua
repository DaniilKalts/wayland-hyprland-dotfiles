local function terminal_keys()
  local keys = {
    { "<M-=>", "<Cmd>resize +5<CR>", desc = "Grow terminal" },
    { "<M-->", "<Cmd>resize -5<CR>", desc = "Shrink terminal" },
    { "<M-=>", [[<C-\><C-n><Cmd>resize +5<CR>]], mode = "t", desc = "Grow terminal" },
    { "<M-->", [[<C-\><C-n><Cmd>resize -5<CR>]], mode = "t", desc = "Shrink terminal" },
  }
  for id = 1, 6 do
    local direction = id <= 3 and "horizontal" or "vertical"
    table.insert(keys, {
      "<M-" .. id .. ">",
      "<Cmd>" .. id .. "ToggleTerm direction=" .. direction .. "<CR>",
      mode = { "n", "t" },
      desc = "Toggle terminal " .. id,
    })
  end
  return keys
end

return {
  "akinsho/toggleterm.nvim",
  pin = true,
  version = "*",
  event = "VeryLazy",
  keys = terminal_keys(),
  opts = {
    size = function(term) return term.direction == "vertical" and math.floor(vim.o.columns * 0.4) or 10 end,
    open_mapping = [[<C-t>]],
    shade_terminals = false,
    direction = "horizontal",
    shell = "zsh",
    autochdir = true,
    highlights = {
      Normal = { guibg = "#282a36", guifg = "#f8f8f2" },
      NormalFloat = { link = "Normal" },
      FloatBorder = { guifg = "#6272a4", guibg = "#282a36" },
    },
  },
}
