return {
  "saghen/blink.cmp",
  pin = true,
  version = "1.*",
  event = { "InsertEnter", "CmdlineEnter" },
  dependencies = { { "rafamadriz/friendly-snippets", pin = true } },
  opts = {
    keymap = {
      preset = "enter",
      ["<C-j>"] = { "select_next", "fallback" },
      ["<C-k>"] = { "select_prev", "show_signature", "hide_signature", "fallback" },
      ["<C-S-j>"] = { "select_next", "fallback" },
      ["<C-S-k>"] = { "select_prev", "fallback" },
    },
    completion = {
      documentation = { auto_show = true, auto_show_delay_ms = 200 },
    },
    signature = { enabled = true },
    sources = {
      default = { "lsp", "path", "snippets", "buffer" },
      per_filetype = {
        lua = { inherit_defaults = true, "lazydev" },
      },
      providers = {
        lazydev = { name = "LazyDev", module = "lazydev.integrations.blink", score_offset = 100 },
      },
    },
  },
}
