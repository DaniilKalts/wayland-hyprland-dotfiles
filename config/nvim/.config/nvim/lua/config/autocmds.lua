local function augroup(name) return vim.api.nvim_create_augroup("user_" .. name, { clear = true }) end

local root_markers = {
  ".git",
  ".hg",
  ".svn",
  "go.work",
  "go.mod",
  "pyproject.toml",
  "setup.py",
  "Makefile",
  "package.json",
}

vim.api.nvim_create_autocmd("BufEnter", {
  group = augroup("project_root"),
  callback = function(args)
    local buf = args.buf
    if vim.bo[buf].buftype ~= "" or vim.bo[buf].readonly or vim.api.nvim_buf_get_name(buf) == "" then return end

    local root = vim.fs.root(buf, root_markers)
    if root and root ~= vim.fn.getcwd() then vim.fn.chdir(root) end
  end,
})

vim.api.nvim_create_autocmd("BufReadPost", {
  group = augroup("last_position"),
  callback = function(args)
    if vim.bo[args.buf].filetype == "gitcommit" then return end
    local mark = vim.api.nvim_buf_get_mark(args.buf, '"')
    if mark[1] > 0 and mark[1] <= vim.api.nvim_buf_line_count(args.buf) then
      pcall(vim.api.nvim_win_set_cursor, 0, mark)
    end
  end,
})

vim.api.nvim_create_autocmd({ "FocusGained", "TermClose", "TermLeave" }, {
  group = augroup("checktime"),
  callback = function()
    if vim.o.buftype ~= "nofile" then vim.cmd.checktime() end
  end,
})

vim.api.nvim_create_autocmd("BufWritePre", {
  group = augroup("create_dirs"),
  callback = function(args)
    if args.match:match("^%w%w+:[\\/][\\/]") then return end
    local file = vim.uv.fs_realpath(args.match) or args.match
    vim.fn.mkdir(vim.fn.fnamemodify(file, ":p:h"), "p")
  end,
})

vim.api.nvim_create_autocmd("TextYankPost", {
  group = augroup("highlight_yank"),
  callback = function() vim.hl.on_yank() end,
})

vim.api.nvim_create_autocmd("VimResized", {
  group = augroup("resize_splits"),
  callback = function()
    local tab = vim.fn.tabpagenr()
    vim.cmd("tabdo wincmd =")
    vim.cmd("tabnext " .. tab)
  end,
})

vim.api.nvim_create_autocmd("FileType", {
  group = augroup("close_with_q"),
  pattern = {
    "checkhealth",
    "help",
    "lspinfo",
    "qf",
    "gitsigns-blame",
  },
  callback = function(args)
    vim.bo[args.buf].buflisted = false
    vim.keymap.set(
      "n",
      "q",
      function() pcall(vim.cmd.close) end,
      { buffer = args.buf, silent = true, desc = "Close window" }
    )
  end,
})

vim.filetype.add({
  pattern = {
    ["compose%.ya?ml"] = "yaml.docker-compose",
    ["compose%.[%w%-]+%.ya?ml"] = "yaml.docker-compose",
    ["docker%-compose%.ya?ml"] = "yaml.docker-compose",
    ["docker%-compose%.[%w%-]+%.ya?ml"] = "yaml.docker-compose",
  },
})
