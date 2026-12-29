-- The Formatter list: a saved file is formatted by its file type's list and
-- nothing else, alike by Autosave (<Esc>) and Format and save (jk).
local h = require("harness")

--- Attach a language server named `name` to the current buffer, one that
--- formats by replacing the whole file with `text`.
---@param name string
---@param text string
local function attach_formatter(name, text)
  local buf = vim.api.nvim_get_current_buf()
  local id = vim.lsp.start({
    name = name,
    cmd = h.fake_server({
      initialize = { capabilities = { documentFormattingProvider = true } },
      ["textDocument/formatting"] = {
        {
          range = {
            start = { line = 0, character = 0 },
            ["end"] = { line = vim.api.nvim_buf_line_count(buf), character = 0 },
          },
          newText = text .. "\n",
        },
      },
    }),
    root_dir = vim.fn.getcwd(),
  }, { bufnr = buf })
  h.eq(
    true,
    vim.wait(3000, function()
      return vim.lsp.get_client_by_id(id) ~= nil and vim.lsp.get_client_by_id(id).initialized
    end, 20),
    name .. " attached"
  )
end

--- Save the current buffer's edits by `keys` (<Esc> or jk) and wait for it.
---@param keys string
local function save_with(keys)
  h.feed("A" .. keys, "xt")
  require("autosave").flush()
end

---@param buf integer
---@param name string
local function wait_for_client(buf, name)
  h.eq(
    true,
    vim.wait(30000, function()
      local client = vim.lsp.get_clients({ bufnr = buf, name = name })[1]
      return client ~= nil and client.initialized and client:supports_method("textDocument/formatting")
    end, 100),
    name .. " attached"
  )
end

h.test("a Rust file is formatted by rust-analyzer only, and Clippy checks it on save", function()
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir .. "/src", "p")
  vim.fn.writefile({ "[package]", 'name = "probe"', 'version = "0.1.0"', 'edition = "2021"' }, dir .. "/Cargo.toml")
  vim.fn.writefile({ "fn main(){let x=1;}" }, dir .. "/src/main.rs")
  vim.cmd.edit(dir .. "/src/main.rs")
  local buf = vim.api.nvim_get_current_buf()
  wait_for_client(buf, "rust-analyzer")
  attach_formatter("impostor", "IMPOSTOR")
  for _, keys in ipairs({ "<Esc>", "jk" }) do
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "fn main(){let x=1;}" })
    save_with(keys)
    h.eq({ "fn main() {", "    let x = 1;", "}" }, vim.fn.readfile(dir .. "/src/main.rs"), "saved by " .. keys)
  end
  local settings = vim.lsp.get_clients({ bufnr = buf, name = "rust-analyzer" })[1].settings
  h.eq("clippy", vim.tbl_get(settings, "rust-analyzer", "check", "command"), "the check run on save")
end)

h.test("saving Rust code that is already formatted shows no notice", function()
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir .. "/src", "p")
  vim.fn.writefile({ "[package]", 'name = "probe"', 'version = "0.1.0"', 'edition = "2021"' }, dir .. "/Cargo.toml")
  local formatted = { "fn main() {", "    let x = 1;", "}" }
  vim.fn.writefile(formatted, dir .. "/src/main.rs")
  vim.cmd.edit(dir .. "/src/main.rs")
  local buf = vim.api.nvim_get_current_buf()
  wait_for_client(buf, "rust-analyzer")
  local notices = {}
  local notify = vim.notify
  vim.notify = function(msg, level, ...)
    -- Noice warns that this stub replaced vim.notify: not a save's notice.
    if (level or 0) >= vim.log.levels.WARN and not tostring(msg):find("has been overwritten", 1, true) then
      table.insert(notices, msg)
    end
    return notify(msg, level, ...)
  end
  for _, keys in ipairs({ "<Esc>", "jk" }) do
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, formatted)
    save_with(keys)
    h.eq(formatted, vim.fn.readfile(dir .. "/src/main.rs"), "saved by " .. keys)
  end
  vim.notify = notify
  h.eq({}, notices, "notices")
end)

h.test("a file type with no Formatter list is saved as typed, even with a formatting server", function()
  h.open("txt")
  attach_formatter("impostor", "IMPOSTOR")
  for _, keys in ipairs({ "<Esc>" }) do
    h.feed("ias typed" .. keys, "xt")
    require("autosave").flush()
    h.eq({ "as typed" }, vim.fn.readfile(vim.api.nvim_buf_get_name(0)), "saved by " .. keys)
  end
end)

h.test("<Esc> and jk run the same list: eslint's fixes, then prettier, and no other server", function()
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, "p")
  vim.fn.writefile({ "{}" }, dir .. "/package.json")
  vim.cmd.edit(dir .. "/sample.ts")
  local buf = vim.api.nvim_get_current_buf()
  wait_for_client(buf, "vtsls")
  attach_formatter("eslint", "const   fixedByEslint=1")
  attach_formatter("impostor", "IMPOSTOR")
  for _, keys in ipairs({ "<Esc>", "jk" }) do
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "const x = 1" })
    save_with(keys)
    h.eq({ "const fixedByEslint = 1;" }, vim.fn.readfile(dir .. "/sample.ts"), "saved by " .. keys)
  end
end)

h.test("none-ls is gone: no null-ls client attaches", function()
  h.eq(nil, require("lazy.core.config").plugins["none-ls.nvim"], "none-ls spec")
  h.open("lua")
  vim.wait(1500, function()
    return false
  end)
  h.eq({}, vim.lsp.get_clients({ bufnr = 0, name = "null-ls" }), "null-ls clients")
end)
