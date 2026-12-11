local header = table.concat({
  "███╗   ██╗ ███████╗ ██████╗  ██╗   ██╗ ██╗ ███╗   ███╗",
  "████╗  ██║ ██╔════╝██╔═══██╗ ██║   ██║ ██║ ████╗ ████║",
  "██╔██╗ ██║ █████╗  ██║   ██║ ██║   ██║ ██║ ██╔████╔██║",
  "██║╚██╗██║ ██╔══╝  ██║   ██║ ╚██╗ ██╔╝ ██║ ██║╚██╔╝██║",
  "██║ ╚████║ ███████╗╚██████╔╝  ╚████╔╝  ██║ ██║ ╚═╝ ██║",
  "╚═╝  ╚═══╝ ╚══════╝ ╚═════╝    ╚═══╝   ╚═╝ ╚═╝     ╚═╝",
}, "\n")

local exclude = { "node_modules", "vendor" }

local function pick(source, opts)
  return function() Snacks.picker[source](opts) end
end

local function close_buffer()
  if vim.bo.buftype ~= "" then
    pcall(vim.cmd.close)
    return
  end

  Snacks.bufdelete()

  local buf = vim.api.nvim_get_current_buf()
  local only_empty_left = vim.api.nvim_buf_get_name(buf) == ""
    and vim.bo[buf].buftype == ""
    and not vim.bo[buf].modified
    and #vim.fn.getbufinfo({ buflisted = 1 }) == 1
  if only_empty_left then
    Snacks.dashboard.open({ win = 0 })
    pcall(vim.api.nvim_buf_delete, buf, {})
  end
end

local function toggle_dashboard()
  if vim.bo.filetype ~= "snacks_dashboard" then
    Snacks.dashboard.open({ win = 0 })
    return
  end

  local alt = vim.fn.bufnr("#")
  if alt > 0 and vim.bo[alt].buflisted then vim.cmd.buffer(alt) end
end

local function setup_toggles()
  Snacks.toggle.inlay_hints():map("<leader>uh")
  Snacks.toggle.diagnostics():map("<leader>ud")
  Snacks.toggle.option("wrap", { name = "Line wrap" }):map("<leader>uw")
  Snacks.toggle.option("relativenumber", { name = "Relative numbers" }):map("<leader>ur")
  Snacks.toggle.option("spell", { name = "Spell check" }):map("<leader>us")
  Snacks.toggle
    .new({
      name = "Format on save",
      get = function() return vim.g.autoformat ~= false end,
      set = function(state) vim.g.autoformat = state end,
    })
    :map("<leader>uf")
end

return {
  "folke/snacks.nvim",
  pin = true,
  lazy = false,
  priority = 1000,
  keys = {
    { "<C-p>", pick("files"), desc = "Find files" },
    { "<C-g>", pick("grep"), desc = "Grep" },
    { "<leader>w", close_buffer, desc = "Close buffer" },
    { "<leader>m", toggle_dashboard, desc = "Toggle dashboard" },
    { "<leader>H", toggle_dashboard, desc = "Toggle dashboard" },

    { "<leader>ff", pick("files"), desc = "Files" },
    { "<leader>fr", pick("recent"), desc = "Recent files" },
    { "<leader>fb", pick("buffers"), desc = "Buffers" },
    { "<leader>fp", pick("projects"), desc = "Projects" },
    { "<leader>fc", pick("files", { cwd = vim.fn.stdpath("config") }), desc = "Config files" },

    { "<leader>sg", pick("grep"), desc = "Grep" },
    { "<leader>sb", pick("lines"), desc = "Lines in buffer" },
    { "<leader>ss", pick("lsp_symbols"), desc = "Symbols in file" },
    { "<leader>sS", pick("lsp_workspace_symbols"), desc = "Symbols in workspace" },
    { "<leader>sd", pick("diagnostics_buffer"), desc = "Diagnostics in file" },
    { "<leader>sD", pick("diagnostics"), desc = "Diagnostics in workspace" },
    { "<leader>sh", pick("help"), desc = "Help pages" },
    { "<leader>sk", pick("keymaps"), desc = "Keymaps" },
    { "<leader>sc", pick("command_history"), desc = "Command history" },
    { "<leader>sq", pick("qflist"), desc = "Quickfix list" },
    { "<leader>sR", pick("resume"), desc = "Resume last search" },

    { "<leader>gs", pick("git_status"), desc = "Status" },
    { "<leader>gl", pick("git_log"), desc = "Log" },
    { "<leader>gf", pick("git_log_file"), desc = "File history" },
    { "<leader>gd", pick("git_diff"), desc = "Changed hunks" },
    { "<leader>gB", pick("git_branches"), desc = "Branches" },
  },
  opts = {
    bigfile = { enabled = true },
    quickfile = { enabled = true },
    picker = {
      layout = {
        preset = function() return vim.o.columns >= 120 and "telescope" or "vertical" end,
      },
      sources = {
        files = { exclude = exclude },
        grep = { exclude = exclude },
        projects = { dev = { "~/projects" }, max_depth = 10, patterns = { ".git" } },
      },
    },
    dashboard = {
      preset = {
        header = header,
        keys = {
          { icon = " ", key = "e", desc = "New file", action = ":ene | startinsert" },
          { icon = " ", key = "f", desc = "Find file", action = pick("files") },
          { icon = "󱎸 ", key = "g", desc = "Find text", action = pick("grep") },
          { icon = " ", key = "r", desc = "Recent files", action = pick("recent") },
          { icon = " ", key = "p", desc = "Projects", action = pick("projects") },
          { icon = "󰅖 ", key = "q", desc = "Quit", action = ":qa" },
        },
      },
      sections = {
        { section = "header", padding = 3 },
        { section = "keys", gap = 1, padding = 1 },
      },
    },
  },
  config = function(_, opts)
    require("snacks").setup(opts)
    setup_toggles()
  end,
}
