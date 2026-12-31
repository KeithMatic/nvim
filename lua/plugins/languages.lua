-- Languages LazyVim has no extra for: HTML, CSS, Emmet and MDX, plus the gaps
-- in the extras imported in config/lazy.lua (Rust's server, SQL's server and dialect).

-- The TypeScript SDK bundled with vtsls, which the typescript extra installs.
local vtsls_tsdk = "$MASON/packages/vtsls/node_modules/@vtsls/language-server/node_modules/typescript/lib"

-- MDX gets its own filetype, which mdx_analyzer expects. Registered now for files
-- opened at startup, and again on VeryLazy to override the markdown extra's
-- "markdown.mdx". That override relies on config/lazy.lua importing this file
-- after the extras, so this VeryLazy callback runs after theirs.
local function mdx_filetype()
  vim.filetype.add({ extension = { mdx = "mdx" } })
end
mdx_filetype()
LazyVim.on_very_lazy(mdx_filetype)
-- MDX is Markdown plus JSX; the Markdown parser highlights it well enough.
vim.treesitter.language.register("markdown", "mdx")

-- The docker extra's compose server only serves "yaml.docker-compose", which
-- nothing assigns; yaml stays first, so yamlls and prettier still apply.
vim.filetype.add({
  filename = {
    ["compose.yaml"] = "yaml.docker-compose",
    ["compose.yml"] = "yaml.docker-compose",
    ["docker-compose.yaml"] = "yaml.docker-compose",
    ["docker-compose.yml"] = "yaml.docker-compose",
  },
})

-- SQL is Postgres. The sql extra ships no server, and sqlfluff refuses to run
-- without a dialect, which only a project's config used to give it.
local sql_dialect = "postgres"

-- Every file sqlfluff reads its config from.
local sqlfluff_configs = { ".sqlfluff", "pyproject.toml", "setup.cfg", "tox.ini", "pep8.ini" }

--- Whether a config file above `filename` names sqlfluff's dialect, which
--- --dialect would override.
local function names_dialect(filename)
  local configs = vim.fs.find(sqlfluff_configs, {
    path = vim.fs.dirname(filename),
    upward = true,
    type = "file",
    limit = math.huge,
  })
  return vim.iter(configs):any(function(path)
    local text = "\n" .. table.concat(vim.fn.readfile(path), "\n")
    return text:find("sqlfluff", 1, true) ~= nil and text:find("\n%s*[%w_.]*dialect%s*=") ~= nil
  end)
end

--- sqlfluff arguments to `verb` (lint or format) `filename` from stdin: config is
--- found from the file, not Neovim's cwd, and the project's own dialect wins.
local function sqlfluff_args(verb, filename, extra)
  local args = { verb, "--stdin-filename", filename }
  if not names_dialect(filename) then
    table.insert(args, "--dialect=" .. sql_dialect)
  end
  return vim.list_extend(vim.list_extend(args, extra or {}), { "-" })
end

--- A file type's Formatter list in conform's terms: `tools` in order, then
--- (or only) the language server `server`, first when `server_first`.
---@param tools string[]
---@param server? string
---@param server_first? boolean
local function list(tools, server, server_first)
  local entry = vim.list_extend({}, tools)
  if server then
    entry.name = server
    entry.lsp_format = #tools == 0 and "prefer" or server_first and "first" or "last"
  end
  return entry
end

-- The Formatter lists: what each file type runs when it's saved, in order,
-- and nothing else (CONTEXT.md › Formatter list). eslint's fixes come first in
-- JS/TS, and only where the project has an eslint config (its server attaches
-- only there). Markdown's markdownlint-cli2 and markdown-toc steps run only when
-- they have something to do (their conditions come from LazyVim's extras).
local prettier = list({ "prettier" })
local prettier_after_eslint = list({ "prettier" }, "eslint", true)
local markdown = list({ "prettier", "markdownlint-cli2", "markdown-toc" })
local formatter_lists = {
  rust = list({}, "rust-analyzer"),
  c = list({}, "clangd"),
  cpp = list({}, "clangd"),
  python = list({}, "ruff"),
  toml = list({}, "taplo"),
  go = list({ "goimports", "gofumpt" }),
  lua = list({ "stylua" }),
  sh = list({ "shfmt" }),
  bash = list({ "shfmt" }),
  fish = list({ "fish_indent" }),
  sql = list({ "sqlfluff" }),
  mysql = list({ "sqlfluff" }),
  plsql = list({ "sqlfluff" }),
  javascript = prettier_after_eslint,
  javascriptreact = prettier_after_eslint,
  typescript = prettier_after_eslint,
  typescriptreact = prettier_after_eslint,
  vue = prettier_after_eslint,
  css = prettier,
  scss = prettier,
  less = prettier,
  html = prettier,
  json = prettier,
  jsonc = prettier,
  yaml = prettier,
  graphql = prettier,
  handlebars = prettier,
  markdown = markdown,
  ["markdown.mdx"] = markdown,
  mdx = prettier,
}

return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        html = {},
        cssls = {},
        emmet_language_server = {},
        mdx_analyzer = {
          -- mdx-analyzer won't start without a TypeScript SDK: use the project's, else vtsls's.
          before_init = function(_, config)
            local tsdk = config.root_dir and require("lspconfig.util").get_typescript_server_path(config.root_dir) or ""
            if tsdk == "" then
              tsdk = vim.fn.expand(vtsls_tsdk)
            end
            config.init_options.typescript.tsdk = tsdk
          end,
        },
        -- Without a postgres-language-server.jsonc it still checks syntax;
        -- add one (with a connection) for schema-aware completion and type checks.
        postgres_lsp = { workspace_required = false },
      },
    },
  },
  -- The rust extra's rustaceanvim expects rust-analyzer on PATH but doesn't install it;
  -- Mason's bin dir comes first on PATH, ahead of rustup's (possibly component-less) proxy.
  {
    "mason-org/mason.nvim",
    opts = { ensure_installed = { "rust-analyzer" } },
  },
  {
    "nvim-treesitter/nvim-treesitter",
    opts = { ensure_installed = { "css", "scss" } },
  },
  {
    "stevearc/conform.nvim",
    -- A function, so the Formatter lists replace the ones the extras merged in.
    opts = function(_, opts)
      -- :w and <leader>cf show a formatter's failure only, like Autosave.
      local conform = require("conform")
      conform.format = require("autosave").quiet_format(conform.format)
      opts.formatters_by_ft = formatter_lists
      -- A file type with no list is saved as typed: no language server steps in.
      opts.default_format_opts = vim.tbl_extend("force", opts.default_format_opts or {}, { lsp_format = "never" })
      opts.formatters = vim.tbl_extend("force", opts.formatters or {}, {
        sqlfluff = {
          require_cwd = false,
          args = function(_, ctx)
            return sqlfluff_args("format", ctx.filename)
          end,
        },
      })
    end,
  },
  {
    "neovim/nvim-lspconfig",
    opts = {
      setup = {
        -- eslint's fixes run from the JS/TS Formatter lists; LazyVim's own
        -- registration would run prettier a second time in their place.
        eslint = function() end,
      },
    },
  },
  {
    -- Clippy's warnings show after each save: rust-analyzer runs it in place of
    -- `cargo check`.
    "mrcjkb/rustaceanvim",
    opts = { server = { default_settings = { ["rust-analyzer"] = { check = { command = "clippy" } } } } },
  },
  {
    "mfussenegger/nvim-lint",
    opts = {
      linters = {
        -- A function, so the arguments are built for the buffer being linted.
        sqlfluff = function()
          local filename = vim.api.nvim_buf_get_name(0)
          return vim.tbl_extend("force", require("lint.linters.sqlfluff"), {
            args = sqlfluff_args("lint", filename, { "--format=json" }),
          })
        end,
      },
    },
  },
}
