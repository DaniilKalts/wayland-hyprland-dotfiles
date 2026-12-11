return {
  "akinsho/bufferline.nvim",
  pin = true,
  version = "*",
  event = "VeryLazy",
  dependencies = { "nvim-tree/nvim-web-devicons" },
  keys = function()
    local keys = {
      { "<Tab>", "<Cmd>BufferLineCycleNext<CR>", desc = "Next buffer" },
      { "<S-Tab>", "<Cmd>BufferLineCyclePrev<CR>", desc = "Previous buffer" },
      { "<leader>0", "<Cmd>BufferLineGoToBuffer -1<CR>", desc = "Go to last buffer" },
    }
    for i = 1, 9 do
      table.insert(keys, { "<leader>" .. i, "<Cmd>BufferLineGoToBuffer " .. i .. "<CR>", desc = "Go to buffer " .. i })
    end
    return keys
  end,
  opts = {
    options = {
      mode = "buffers",
      numbers = "ordinal",
      close_command = function(buf) Snacks.bufdelete(buf) end,
      right_mouse_command = function(buf) Snacks.bufdelete(buf) end,
      diagnostics = "nvim_lsp",
      offsets = {
        { filetype = "neo-tree", text = "", separator = true, text_align = "left" },
      },
      enforce_regular_tabs = true,
    },
  },
}
