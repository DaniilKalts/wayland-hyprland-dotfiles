local function setup_move()
  local mappings = {}
  for direction, arrow in pairs({ left = "Left", down = "Down", up = "Up", right = "Right" }) do
    mappings[direction] = "<M-" .. arrow .. ">"
    mappings["line_" .. direction] = mappings[direction]

    local lhs = "<C-M-" .. arrow .. ">"
    vim.keymap.set("n", lhs, function() MiniMove.move_line(direction) end, { desc = "Move line " .. direction })
    vim.keymap.set(
      "x",
      lhs,
      function() MiniMove.move_selection(direction) end,
      { desc = "Move selection " .. direction }
    )
  end
  require("mini.move").setup({ mappings = mappings })
end

return {
  "nvim-mini/mini.nvim",
  pin = true,
  version = "*",
  event = "VeryLazy",
  config = function()
    setup_move()
    require("mini.pairs").setup()

    local hipatterns = require("mini.hipatterns")
    hipatterns.setup({ highlighters = { hex_color = hipatterns.gen_highlighter.hex_color() } })
  end,
}
