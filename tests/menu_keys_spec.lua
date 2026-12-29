local h = require("harness")

local engine = (LazyVim.config.get_default("cmp") or {}).name or "none"
if engine == "nvim-cmp" then
  h.eq(true, LazyVim.has(engine), "Missing completion engine: " .. engine)
  require("completion.nvim_cmp")
  return
end
h.eq(true, LazyVim.has("blink.cmp"), "Blink mappings need blink.cmp, active engine: " .. engine)

h.test("nvim-cmp applies the same snippet preference in its live menu", function()
  h.without_saved_toggles(function()
    h.boot("completion/nvim_cmp.lua", { NVIM_CMP = "nvim-cmp" })
  end)
end)

local feed, drive = h.feed, h.drive

--- A fresh scratch buffer holding `lines`, with the cursor at `pos` ({row, col}).
local function scratch(lines, pos)
  vim.cmd.enew({ bang = true })
  vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
  vim.api.nvim_win_set_cursor(0, pos)
end

--- Type `keys` from normal mode and return the cursor ({row, col}) as it was
--- in insert mode, before the final <Esc>.
local function insert_cursor(keys)
  local cursor
  _G.menu_keys_spec_cursor = function()
    cursor = vim.api.nvim_win_get_cursor(0)
  end
  feed(keys .. "<Cmd>lua menu_keys_spec_cursor()<CR><Esc>", "xt")
  return cursor
end

local function menu_open()
  return require("blink.cmp").is_menu_visible()
end

local function menu_closed()
  return not menu_open()
end

-- blink.cmp lazy-loads on InsertEnter and sets up asynchronously; wait, in
-- insert mode, until its mappings exist so every test sees them.
require("lazy").load({ plugins = { "blink.cmp" } })
vim.cmd.enew({ bang = true })
drive("i", {
  function()
    return vim.startswith(vim.fn.maparg("<Tab>", "i", false, true).desc or "", "blink.cmp: ")
  end,
})

-- Editor

h.test("<C-j> and <C-k> move through the menu", function()
  -- Moving through the menu previews each item in the line. Item order isn't
  -- fixed (frecency), so compare previews rather than expect names.
  scratch({ "helloa", "hellob", "" }, { 3, 0 })
  local previews = {}
  local function preview()
    table.insert(previews, vim.api.nvim_get_current_line())
  end
  drive("ihel", { menu_open, "<C-j>", preview, "<C-k>", preview, "<C-j>", preview })
  local second, first = previews[1], previews[2]
  h.eq(true, vim.list_contains({ "helloa", "hellob" }, first), "a completion is previewed: " .. first)
  h.eq(true, first ~= second, "<C-j> and <C-k> select different items: " .. vim.inspect(previews))
  h.eq(second, previews[3], "<C-j> selects the next item again")
end)

h.test("<C-l> with the menu open inserts the selected item", function()
  scratch({ "helloworld", "" }, { 2, 0 })
  local line, still_open
  drive("ihel", {
    menu_open,
    "<C-l>",
    menu_closed,
    function()
      line = vim.api.nvim_get_current_line()
      still_open = menu_open()
    end,
  })
  h.eq("helloworld", line, "accepted line")
  h.eq(false, still_open, "menu closed after accepting")
end)

h.test("<C-h> with the menu open closes it and leaves the text", function()
  scratch({ "helloworld", "" }, { 2, 0 })
  local line, cursor
  drive("ihel", {
    menu_open,
    "<C-h>",
    menu_closed,
    function()
      line = vim.api.nvim_get_current_line()
      cursor = vim.api.nvim_win_get_cursor(0)
    end,
  })
  h.eq("hel", line, "typed text kept")
  h.eq({ 2, 3 }, cursor, "cursor stays after the typed text")
end)

for _, case in ipairs({
  { key = "<C-h>", dir = "left", cursor = { 2, 0 } },
  { key = "<C-l>", dir = "right", cursor = { 2, 2 } },
  { key = "<C-j>", dir = "down", cursor = { 3, 1 } },
  { key = "<C-k>", dir = "up", cursor = { 1, 1 } },
}) do
  h.test(("%s with no menu moves the cursor %s"):format(case.key, case.dir), function()
    scratch({ "abc", "def", "ghi" }, { 2, 1 })
    h.eq(case.cursor, insert_cursor("i" .. case.key))
    h.eq({ "abc", "def", "ghi" }, vim.api.nvim_buf_get_lines(0, 0, -1, false), "no text inserted")
  end)
end

h.test("<C-k> in a buffer with a language server still moves the cursor up", function()
  -- LazyVim maps insert-mode <C-k> to signature help in LSP buffers.
  local file = vim.fn.tempname() .. ".lua"
  vim.fn.writefile({ "local a = 1", "local b = 2" }, file)
  vim.cmd.edit(file)
  -- Insert before the server attaches, as a quick typist would: blink.cmp
  -- maps its keys then, so the LSP keys come after.
  feed("i<Esc>", "xt")
  -- gK comes with the same LSP keys, once the server says it has signature help.
  h.eq(
    true,
    vim.wait(20000, function()
      return vim.fn.maparg("gK", "n", false, true).buffer == 1
    end, 100),
    "lua_ls attached and LazyVim's LSP keys set"
  )
  vim.api.nvim_win_set_cursor(0, { 2, 3 })
  h.eq({ 1, 3 }, insert_cursor("i<C-k>"))
end)

h.test("<C-h> and <C-l> moves stay in the current undo step", function()
  scratch({ "abcd" }, { 1, 2 })
  feed("iX<C-h>Y<C-l><C-l>Z<Esc>", "xt")
  h.eq({ "abYXcZd" }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
  feed("u", "xt")
  h.eq({ "abcd" }, vim.api.nvim_buf_get_lines(0, 0, -1, false), "one undo removes the whole insert")
end)

-- Snippet toggle

--- The open menu's items, sorted, each as "label (Kind)".
local function menu_items()
  local kinds = require("blink.cmp.types").CompletionItemKind
  local items = vim.tbl_map(function(item)
    return ("%s (%s)"):format(item.label, kinds[item.kind])
  end, require("blink.cmp.completion.list").items)
  table.sort(items)
  return items
end

--- The menu's items after typing `da` below the word `datebook`: the buffer
--- source offers the word, friendly-snippets' global snippets `date` and co.
local function menu_after_da()
  scratch({ "datebook", "" }, { 2, 0 })
  local items
  drive("ida", {
    menu_open,
    function()
      items = menu_items()
    end,
  })
  return items
end

local with_snippets =
  { "date (Snippet)", "dateDMY (Snippet)", "dateMDY (Snippet)", "datebook (Text)", "datetime (Snippet)" }

h.test("<leader>uk hides Snippet suggestions from the menu, and shows them again", function()
  h.without_saved_toggles(function()
    h.eq(with_snippets, menu_after_da(), "shown by default")
    feed(vim.g.mapleader .. "uk", "mx")
    h.eq({ "datebook (Text)" }, menu_after_da(), "hidden")
    feed(vim.g.mapleader .. "uk", "mx")
    h.eq(with_snippets, menu_after_da(), "shown again")
  end)
end)

h.test("<C-q> with the menu open hides Snippet suggestions in place, and shows them again", function()
  h.without_saved_toggles(function()
    scratch({ "datebook", "" }, { 2, 0 })
    local hidden, shown
    drive("ida", {
      menu_open,
      -- Unmapped, <C-q> would take the closing <Esc> as a literal character.
      function()
        assert(vim.fn.maparg("<C-q>", "i") ~= "", "<C-q> isn't mapped in Insert mode")
      end,
      "<C-q>",
      function()
        return menu_open() and #menu_items() == 1 and menu_items()
      end,
      function()
        hidden = { menu_items(), vim.api.nvim_get_current_line() }
      end,
      "<C-q>",
      function()
        return menu_open() and #menu_items() > 1
      end,
      function()
        shown = { menu_items(), vim.api.nvim_get_current_line() }
      end,
    })
    h.eq({ { "datebook (Text)" }, "da" }, hidden, "menu and typed word with snippets hidden")
    h.eq({ with_snippets, "da" }, shown, "menu and typed word with snippets shown again")
  end)
end)

h.test("hidden Snippet suggestions include a language server's, but not its functions", function()
  scratch({ "" }, { 1, 0 })
  local client = assert(vim.lsp.start({
    name = "snippets",
    root_dir = vim.fn.getcwd(),
    cmd = h.fake_server({
      initialize = { capabilities = { completionProvider = {} } },
      ["textDocument/completion"] = {
        isIncomplete = false,
        items = {
          { label = "loopover", kind = 15, insertTextFormat = 2, insertText = "for ${1:i} do\n\t$0\nend" },
          -- A call that expands with its arguments, as lua_ls's callSnippet sends.
          { label = "loopcount", kind = 3, insertTextFormat = 2, insertText = "loopcount(${1:n})" },
        },
      },
    }),
  }))
  vim.wait(3000, function()
    return vim.lsp.get_client_by_id(client).initialized
  end, 20)
  local function menu_after_loop()
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { "" })
    local items
    drive("iloop", {
      menu_open,
      function()
        items = menu_items()
      end,
    })
    return items
  end
  h.without_saved_toggles(function()
    h.eq({ "loopcount (Function)", "loopover (Snippet)" }, menu_after_loop(), "shown")
    feed(vim.g.mapleader .. "uk", "mx")
    h.eq({ "loopcount (Function)" }, menu_after_loop(), "hidden")
    feed(vim.g.mapleader .. "uk", "mx")
  end)
  vim.lsp.stop_client(client, true)
end)

h.test("<C-q> with no menu open inserts the next key literally, and leaves the Snippet toggle", function()
  h.without_saved_toggles(function()
    scratch({ "" }, { 1, 0 })
    -- <C-a> is mapped in Insert mode (to the line's start), so only a literal
    -- insert puts its character in the line.
    feed("i<C-q><C-a><Esc>", "xt")
    h.eq({ "\1" }, vim.api.nvim_buf_get_lines(0, 0, -1, false))
    h.eq(with_snippets, menu_after_da(), "Snippet suggestions still shown")
  end)
end)

-- Cmdline

h.test("<C-k> and <C-j> in the cmdline with no menu recall history", function()
  vim.fn.histadd(":", "echo 'menu keys older'")
  vim.fn.histadd(":", "echo 'menu keys newer'")
  local recalled = {}
  local function record()
    table.insert(recalled, vim.fn.getcmdline())
  end
  drive(":", { "<C-k>", record, "<C-k>", record, "<C-j>", record })
  h.eq({ "echo 'menu keys newer'", "echo 'menu keys older'", "echo 'menu keys newer'" }, recalled)
end)

h.test("<C-h> and <C-l> in the cmdline with no menu move the cursor", function()
  local positions = {}
  local function record()
    table.insert(positions, vim.fn.getcmdpos())
  end
  -- A filter cmdline, where the menu doesn't open by itself.
  drive("/", { "abc", record, "<C-h>", record, "<C-h>", record, "<C-l>", record })
  h.eq({ 4, 3, 2, 3 }, positions, "cursor positions (1-based)")
end)

h.test("<C-h> in the cmdline moves before keys queued after it", function()
  -- As in a macro or a mapping: the move must happen before the X is typed.
  local line
  drive("/", {
    "ab<C-h>X",
    function()
      line = vim.fn.getcmdline()
    end,
  })
  h.eq("aXb", line)
end)

h.test("<C-j>, <C-k> and <C-l> move through and accept from the cmdline's menu", function()
  local lines = {}
  local function record()
    table.insert(lines, vim.fn.getcmdline())
  end
  -- Selecting an item inserts it into the cmdline, so compare cmdlines.
  drive(
    ":",
    { "colorscheme ", menu_open, "<C-j>", record, "<C-j>", record, "<C-k>", record, "<C-l>", menu_closed, record }
  )
  local first, second = lines[1], lines[2]
  h.eq(true, vim.startswith(first, "colorscheme ") and #first > #"colorscheme ", "an item is inserted: " .. first)
  h.eq(true, first ~= second, "<C-j> moves to another item: " .. vim.inspect(lines))
  h.eq(first, lines[3], "<C-k> moves back")
  h.eq(first, lines[4], "<C-l> accepts the selected item and closes the menu")
end)

h.test("<C-h> closes the cmdline's menu and leaves the text", function()
  local line
  drive(":", {
    "colorscheme ",
    menu_open,
    "<C-h>",
    menu_closed,
    function()
      line = vim.fn.getcmdline()
    end,
  })
  h.eq("colorscheme ", line)
end)
