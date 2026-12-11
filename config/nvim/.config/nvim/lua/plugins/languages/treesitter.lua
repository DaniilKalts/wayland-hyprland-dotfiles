local parsers = {
  "go",
  "gomod",
  "gosum",
  "gowork",
  "gotmpl",
  "printf",
  "regex",
  "proto",
  "sql",
  "dockerfile",
  "make",
  "json",
  "yaml",
  "toml",
  "bash",
  "c",
  "cpp",
  "java",
  "python",
  "requirements",
  "html",
  "css",
  "javascript",
  "typescript",
  "tsx",
  "lua",
  "luadoc",
  "vim",
  "vimdoc",
  "query",
  "markdown",
  "markdown_inline",
  "diff",
  "gitcommit",
  "git_rebase",
  "gitignore",
}

local function is_file_buffer(buf) return vim.bo[buf].buftype == "" end

local function textobject_keys()
  local function select(query)
    return function() require("nvim-treesitter-textobjects.select").select_textobject(query, "textobjects") end
  end
  local function move(fn, query)
    return function() require("nvim-treesitter-textobjects.move")[fn](query, "textobjects") end
  end
  local xo, nxo = { "x", "o" }, { "n", "x", "o" }

  return {
    { "af", select("@function.outer"), mode = xo, desc = "Around function" },
    { "if", select("@function.inner"), mode = xo, desc = "Inside function" },
    { "ac", select("@class.outer"), mode = xo, desc = "Around type" },
    { "ic", select("@class.inner"), mode = xo, desc = "Inside type" },
    { "aa", select("@parameter.outer"), mode = xo, desc = "Around argument" },
    { "ia", select("@parameter.inner"), mode = xo, desc = "Inside argument" },
    { "]f", move("goto_next_start", "@function.outer"), mode = nxo, desc = "Next function" },
    { "[f", move("goto_previous_start", "@function.outer"), mode = nxo, desc = "Previous function" },
    { "]F", move("goto_next_end", "@function.outer"), mode = nxo, desc = "Next function end" },
    { "[F", move("goto_previous_end", "@function.outer"), mode = nxo, desc = "Previous function end" },
  }
end

return {
  {
    "nvim-treesitter/nvim-treesitter",
    pin = true,
    branch = "main",
    build = ":TSUpdate",
    lazy = false,
    config = function()
      require("nvim-treesitter").install(parsers)

      vim.api.nvim_create_autocmd("FileType", {
        group = vim.api.nvim_create_augroup("user_treesitter", { clear = true }),
        callback = function(args)
          local buf = args.buf
          local lang = vim.treesitter.language.get_lang(vim.bo[buf].filetype)
          if not is_file_buffer(buf) or not lang or not vim.treesitter.language.add(lang) then return end

          if pcall(vim.treesitter.start, buf, lang) and vim.treesitter.query.get(lang, "indents") then
            vim.bo[buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
          end
        end,
      })
    end,
  },
  {
    "nvim-treesitter/nvim-treesitter-textobjects",
    pin = true,
    branch = "main",
    keys = textobject_keys,
    opts = {
      select = { lookahead = true },
      move = { set_jumps = true },
    },
  },
  {
    "HiPhish/rainbow-delimiters.nvim",
    pin = true,
    lazy = false,
    init = function()
      vim.g.rainbow_delimiters = {
        condition = is_file_buffer,
        query = {
          [""] = "rainbow-delimiters",
          lua = "rainbow-blocks",
        },
        highlight = {
          "RainbowDelimiterViolet",
          "RainbowDelimiterCyan",
          "RainbowDelimiterGreen",
          "RainbowDelimiterYellow",
          "RainbowDelimiterOrange",
          "RainbowDelimiterRed",
        },
      }
    end,
  },
}
