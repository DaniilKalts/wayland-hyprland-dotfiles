local tools = { "goimports", "golangci-lint", "stylua", "prettier" }

local tailwind_configs = {
  "tailwind.config.js",
  "tailwind.config.cjs",
  "tailwind.config.mjs",
  "tailwind.config.ts",
  "postcss.config.js",
  "postcss.config.cjs",
  "postcss.config.mjs",
  "postcss.config.ts",
}

local function project_python(root)
  if vim.env.VIRTUAL_ENV then return vim.fs.joinpath(vim.env.VIRTUAL_ENV, "bin", "python") end
  for _, venv in ipairs({ ".venv", "venv" }) do
    local python = vim.fs.joinpath(root, venv, "bin", "python")
    if vim.uv.fs_stat(python) then return python end
  end
end

local function tailwind_root(buf, on_dir)
  local fname = vim.api.nvim_buf_get_name(buf)
  local markers = require("lspconfig.util").insert_package_json(vim.deepcopy(tailwind_configs), "tailwindcss", fname)
  local root = vim.fs.root(buf, markers)
  if root then on_dir(root) end
end

local servers = {
  gopls = {
    settings = {
      gopls = {
        hints = {
          compositeLiteralFields = true,
          constantValues = true,
          functionTypeParameters = true,
          parameterNames = true,
        },
      },
    },
  },
  basedpyright = {
    before_init = function(_, config)
      local python = config.root_dir and project_python(config.root_dir)
      if python then
        config.settings.python = vim.tbl_extend("force", config.settings.python or {}, { pythonPath = python })
      end
    end,
    settings = {
      basedpyright = {
        disableOrganizeImports = true,
        analysis = { typeCheckingMode = "standard" },
      },
    },
  },
  lua_ls = {
    settings = {
      Lua = {
        workspace = { checkThirdParty = false },
        completion = { callSnippet = "Replace" },
        diagnostics = { disable = { "missing-fields" } },
      },
    },
  },
  jsonls = {
    before_init = function(_, config) config.settings.json.schemas = require("schemastore").json.schemas() end,
    settings = { json = { validate = { enable = true } } },
  },
  yamlls = {
    before_init = function(_, config) config.settings.yaml.schemas = require("schemastore").yaml.schemas() end,
    settings = {
      yaml = {
        schemaStore = { enable = false, url = "" },
        keyOrdering = false,
      },
    },
  },
  tailwindcss = { root_dir = tailwind_root },
  bashls = {},
  clangd = {},
  cssls = {},
  docker_compose_language_service = {},
  dockerls = {},
  eslint = {},
  html = {},
  jdtls = {},
  marksman = {},
  ruff = {},
  sqlls = {},
  ts_ls = {},
}

local function install_missing_tools()
  local registry = require("mason-registry")
  local missing = vim.tbl_filter(function(name) return not registry.is_installed(name) end, tools)
  if #missing == 0 then return end

  registry.refresh(function()
    for _, name in ipairs(missing) do
      local ok, pkg = pcall(registry.get_package, name)
      if ok and not pkg:is_installing() then
        vim.notify("Installing " .. name, vim.log.levels.INFO, { title = "Mason" })
        pkg:install()
      end
    end
  end)
end

local function pick(source)
  return function() Snacks.picker[source]() end
end

local function on_attach(args)
  local buf = args.buf
  local client = assert(vim.lsp.get_client_by_id(args.data.client_id))

  local function map(lhs, rhs, desc) vim.keymap.set("n", lhs, rhs, { buffer = buf, desc = desc }) end

  map("gd", pick("lsp_definitions"), "Go to definition")
  map("gD", vim.lsp.buf.declaration, "Go to declaration")
  map("grr", pick("lsp_references"), "References")
  map("gri", pick("lsp_implementations"), "Implementations")
  map("grt", pick("lsp_type_definitions"), "Type definition")
  map("gO", pick("lsp_symbols"), "Symbols in file")

  map("<leader>i", vim.lsp.buf.hover, "Hover documentation")
  map("<leader>d", pick("lsp_definitions"), "Go to definition")
  map("<leader>D", pick("lsp_type_definitions"), "Go to type definition")
  map("<leader>I", pick("lsp_implementations"), "Go to implementations")
  map("<leader>R", pick("lsp_references"), "References")
  map("<leader>r", vim.lsp.buf.rename, "Rename symbol")

  if client.name == "ruff" then client.server_capabilities.hoverProvider = false end

  if client.name == "eslint" then
    vim.api.nvim_create_autocmd("BufWritePre", {
      group = vim.api.nvim_create_augroup("user_eslint_fix_" .. buf, { clear = true }),
      buffer = buf,
      command = "LspEslintFixAll",
      desc = "Fix ESLint problems on save",
    })
  end
end

return {
  {
    "neovim/nvim-lspconfig",
    pin = true,
    event = { "BufReadPre", "BufNewFile" },
    dependencies = {
      { "mason-org/mason.nvim", pin = true, cmd = "Mason", opts = {} },
      { "mason-org/mason-lspconfig.nvim", pin = true },
      { "b0o/SchemaStore.nvim", pin = true },
      "saghen/blink.cmp",
    },
    config = function()
      vim.lsp.semantic_tokens.enable(false)
      vim.lsp.inlay_hint.enable(true)

      vim.api.nvim_create_autocmd("LspAttach", {
        group = vim.api.nvim_create_augroup("user_lsp_attach", { clear = true }),
        callback = on_attach,
      })

      vim.lsp.config("*", { capabilities = require("blink.cmp").get_lsp_capabilities() })
      for name, config in pairs(servers) do
        vim.lsp.config(name, config)
      end

      local names = vim.tbl_keys(servers)
      require("mason-lspconfig").setup({ ensure_installed = names, automatic_enable = names })
      install_missing_tools()
    end,
  },
  {
    "folke/lazydev.nvim",
    pin = true,
    ft = "lua",
    opts = {
      library = {
        { path = "${3rd}/luv/library", words = { "vim%.uv" } },
        { path = "snacks.nvim", words = { "Snacks" } },
      },
    },
  },
}
