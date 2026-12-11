return {
  "folke/todo-comments.nvim",
  pin = true,
  event = { "BufReadPost", "BufNewFile" },
  dependencies = { "nvim-lua/plenary.nvim" },
  keys = {
    { "]t", function() require("todo-comments").jump_next() end, desc = "Next TODO" },
    { "[t", function() require("todo-comments").jump_prev() end, desc = "Previous TODO" },
    { "<leader>st", function() Snacks.picker.pick("todo_comments") end, desc = "TODOs" },
  },
  opts = {},
}
