local golangcilint = {
  cmd = "golangci-lint",
  args = {
    "run",
    "--output.json.path=stdout",
    "--output.text.path=",
    "--output.tab.path=",
    "--output.html.path=",
    "--output.checkstyle.path=",
    "--output.code-climate.path=",
    "--output.junit-xml.path=",
    "--output.teamcity.path=",
    "--output.sarif.path=",
    "--issues-exit-code=0",
    "--show-stats=false",
    "--path-mode=abs",
    function() return vim.fn.expand("%:p:h") end,
  },
  append_fname = false,
  stream = "stdout",
  ignore_exitcode = true,
  parser = function(output, buf)
    local ok, decoded = pcall(vim.json.decode, output)
    if not ok or type(decoded) ~= "table" or type(decoded.Issues) ~= "table" then return {} end
    local file = vim.uv.fs_realpath(vim.api.nvim_buf_get_name(buf))
    local diagnostics = {}
    for _, issue in ipairs(decoded.Issues) do
      if issue.FromLinter ~= "typecheck" and vim.uv.fs_realpath(issue.Pos.Filename) == file then
        table.insert(diagnostics, {
          lnum = math.max(issue.Pos.Line - 1, 0),
          col = math.max(issue.Pos.Column - 1, 0),
          severity = issue.Severity == "error" and vim.diagnostic.severity.ERROR or vim.diagnostic.severity.WARN,
          source = issue.FromLinter,
          message = issue.Text,
        })
      end
    end
    return diagnostics
  end,
}

local linters_by_ft = {
  go = { "golangcilint" },
}

local function lint_buffer(lint, buf)
  if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].readonly or vim.bo[buf].buftype ~= "" then return end
  local names = vim.tbl_filter(
    function(name) return vim.fn.executable(lint.linters[name].cmd) == 1 end,
    lint.linters_by_ft[vim.bo[buf].filetype] or {}
  )
  if #names == 0 then return end
  local cwd = vim.fs.root(buf, { "go.mod", ".git" }) or vim.fs.dirname(vim.api.nvim_buf_get_name(buf))
  vim.api.nvim_buf_call(buf, function() lint.try_lint(names, { cwd = cwd }) end)
end

return {
  "mfussenegger/nvim-lint",
  pin = true,
  event = { "BufReadPost", "BufNewFile", "BufWritePost" },
  config = function()
    local lint = require("lint")
    lint.linters.golangcilint = golangcilint
    lint.linters_by_ft = linters_by_ft

    vim.api.nvim_create_autocmd({ "BufReadPost", "BufWritePost" }, {
      group = vim.api.nvim_create_augroup("user_lint", { clear = true }),
      callback = function(args)
        vim.schedule(function() lint_buffer(lint, args.buf) end)
      end,
    })
  end,
}
