local function open() require("grug-far").open() end

local function open_with_word() require("grug-far").open({ prefills = { search = vim.fn.expand("<cword>") } }) end

return {
  "MagicDuck/grug-far.nvim",
  pin = true,
  cmd = { "GrugFar", "GrugFarWithin" },
  keys = {
    { "<C-s>", open, desc = "Search and replace" },
    { "<leader>sr", open, desc = "Search and replace" },
    { "<leader>sw", open_with_word, desc = "Search and replace word" },
  },
  opts = {
    engines = {
      ripgrep = {
        extraArgs = "--hidden --glob=!.git/** --glob=!node_modules/** --glob=!vendor/**",
      },
    },
    keymaps = {
      close = { n = "q" },
    },
  },
}
