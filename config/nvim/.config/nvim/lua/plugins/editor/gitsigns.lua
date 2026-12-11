local function on_attach(buf)
  local gs = require("gitsigns")

  local function map(mode, lhs, rhs, desc) vim.keymap.set(mode, lhs, rhs, { buffer = buf, desc = desc }) end

  local function selection() return { vim.fn.line("."), vim.fn.line("v") } end

  local function jump(direction, diff_key)
    return function()
      if vim.wo.diff then
        vim.cmd.normal({ diff_key, bang = true })
      else
        gs.nav_hunk(direction)
      end
    end
  end

  map("n", "]h", jump("next", "]c"), "Next git hunk")
  map("n", "[h", jump("prev", "[c"), "Previous git hunk")
  map("n", "<leader>ga", gs.stage_hunk, "Stage hunk")
  map("x", "<leader>ga", function() gs.stage_hunk(selection()) end, "Stage selection")
  map("n", "<leader>gA", gs.stage_buffer, "Stage file")
  map("n", "<leader>gr", gs.reset_hunk, "Reset hunk")
  map("x", "<leader>gr", function() gs.reset_hunk(selection()) end, "Reset selection")
  map("n", "<leader>gR", gs.reset_buffer, "Reset file")
  map("n", "<leader>gp", gs.preview_hunk_inline, "Preview hunk")
  map("n", "<leader>gb", function() gs.blame_line({ full = true }) end, "Blame line")
  map({ "o", "x" }, "ih", gs.select_hunk, "Inside git hunk")
end

return {
  "lewis6991/gitsigns.nvim",
  pin = true,
  event = { "BufReadPre", "BufNewFile" },
  opts = { on_attach = on_attach },
}
