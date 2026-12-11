return {
  "Mofiqul/dracula.nvim",
  pin = true,
  lazy = false,
  priority = 1000,
  opts = {
    show_end_of_buffer = false,
    transparent_bg = false,
    italic_comment = true,
    overrides = function(colors)
      return {
        NeoTreeTitleBar = { bg = colors.purple, fg = colors.menu },
        NeoTreeFileIcon = { fg = colors.purple },
        NeoTreeDirectoryIcon = { fg = colors.purple },
        NeoTreeDirectoryName = { fg = colors.purple },
        NeoTreeCursorLine = { bg = colors.selection },

        SnacksDashboardHeader = { fg = colors.purple },
        SnacksDashboardFooter = { fg = colors.fg },
        SnacksDashboardIcon = { fg = colors.green },
        SnacksDashboardDesc = { fg = colors.green },
        SnacksDashboardKey = { fg = colors.orange },
      }
    end,
  },
  config = function(_, opts)
    require("dracula").setup(opts)
    vim.cmd.colorscheme("dracula")
  end,
}
