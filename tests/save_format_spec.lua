local h = require("harness")

for _, method in ipairs({ "write", "jk", "escape" }) do
  for _, enabled in ipairs({ true, false }) do
    for _, scope in ipairs({ "global", "buffer" }) do
      h.test(("%s saves with %s format %s"):format(method, scope, tostring(enabled)), function()
        h.open("lua")
        local path = vim.api.nvim_buf_get_name(0)
        if scope == "global" then
          vim.g.autoformat = enabled
          vim.b.autoformat = nil
        else
          vim.g.autoformat = not enabled
          vim.b.autoformat = enabled
        end
        local writes = 0
        vim.api.nvim_create_autocmd("BufWritePost", {
          buffer = 0,
          callback = function()
            writes = writes + 1
          end,
        })
        local input = "local x={1,2}"
        if method ~= "write" then
          h.feed("i" .. input .. (method == "escape" and "<Esc>" or method), "xt")
          require("autosave").flush()
        else
          vim.api.nvim_buf_set_lines(0, 0, -1, false, { input })
          vim.cmd.write()
        end
        h.eq({ (method == "jk" or enabled) and "local x = { 1, 2 }" or input }, vim.fn.readfile(path), "disk contents")
        h.eq(1, writes, "single write")
        h.eq(false, vim.bo.modified, "saved buffer")
        h.eq(enabled, LazyVim.format.enabled(), "format preference preserved")
      end)
    end
  end
end

h.test("jk formats an unchanged file even with autoformat disabled", function()
  h.open("lua")
  local path = vim.api.nvim_buf_get_name(0)
  vim.fn.writefile({ "local x={1,2}" }, path)
  vim.cmd.edit()
  vim.b.autoformat = false
  h.feed("ijk", "xt")
  require("autosave").flush()
  h.eq({ "local x = { 1, 2 }" }, vim.fn.readfile(path))
end)

h.test("jk ends an active snippet before saving its contents", function()
  h.open("lua")
  h.feed([[i<Cmd>lua vim.snippet.expand("local x=$1$0")<CR>42jk]], "xt")
  require("autosave").flush()
  h.eq(false, vim.snippet.active())
  h.eq({ "local x = 42" }, vim.fn.readfile(vim.api.nvim_buf_get_name(0)))
end)

for _, keys in ipairs({ "jk", "<Esc>" }) do
  h.test(keys .. " reports a failed write, keeps edits dirty and restores autoformat", function()
    h.open("lua")
    vim.b.autoformat = true
    vim.api.nvim_create_autocmd("BufWritePre", {
      buffer = 0,
      once = true,
      callback = function()
        error("write blocked for test")
      end,
    })
    local notify = vim.notify
    local failure
    vim.notify = function(msg, level)
      if level == vim.log.levels.ERROR then
        failure = msg
      end
    end
    h.feed("ilocal x = 42" .. keys, "xt")
    require("autosave").flush()
    vim.notify = notify
    h.eq(true, vim.bo.modified)
    h.eq(true, vim.b.autoformat)
    h.eq(true, failure ~= nil and failure:find("write blocked for test", 1, true) ~= nil, "write failure")
    h.eq({}, vim.fn.readfile(vim.api.nvim_buf_get_name(0)))
    h.eq("local x = 42", vim.api.nvim_get_current_line())
  end)
end

--- A buffer whose formatter takes `seconds` and upper-cases the text: slow
--- enough to see whether saving waits for it.
---@param seconds number
local function open_with_slow_formatter(seconds)
  local conform = require("conform")
  conform.formatters.slow_upper = { command = "sh", args = { "-c", ("sleep %s; tr a-z A-Z"):format(seconds) } }
  conform.formatters_by_ft.slow_upper = { "slow_upper" }
  h.open("txt")
  vim.bo.filetype = "slow_upper"
  vim.b.autoformat = true
  return vim.api.nvim_buf_get_name(0)
end

h.test("<Esc> returns before a slow formatter finishes, then saves its result", function()
  local path = open_with_slow_formatter(0.4)
  local started = vim.uv.hrtime()
  h.feed("ihello<Esc>", "xt")
  local took = (vim.uv.hrtime() - started) / 1e6
  h.eq(true, took < 200, ("<Esc> took %d ms"):format(took))
  h.eq({}, vim.fn.readfile(path), "not yet written")
  require("autosave").flush()
  h.eq({ "HELLO" }, vim.fn.readfile(path), "disk contents")
  h.eq(false, vim.bo.modified, "saved buffer")
  h.eq(true, vim.b.autoformat, "format preference preserved")
end)

h.test("jk returns before a slow formatter finishes, then saves its result", function()
  local path = open_with_slow_formatter(0.4)
  local started = vim.uv.hrtime()
  h.feed("ihellojk", "xt")
  h.eq(true, (vim.uv.hrtime() - started) / 1e6 < 200, "jk returned at once")
  require("autosave").flush()
  h.eq({ "HELLO" }, vim.fn.readfile(path), "disk contents")
end)

--- Count the writes of the current buffer, and the warnings and errors shown.
local function watch_saves()
  local seen = { writes = 0, notices = {} }
  vim.api.nvim_create_autocmd("BufWritePost", {
    buffer = 0,
    callback = function()
      seen.writes = seen.writes + 1
    end,
  })
  local notify = vim.notify
  vim.notify = function(msg, level, ...)
    -- Noice warns that this stub replaced vim.notify: not a save's warning.
    if (level or 0) >= vim.log.levels.WARN and not tostring(msg):find("has been overwritten", 1, true) then
      table.insert(seen.notices, msg)
    end
    return notify(msg, level, ...)
  end
  function seen.stop()
    vim.notify = notify
  end
  return seen
end

h.test("quitting waits for a save still being formatted, with the usual write hooks", function()
  local path = open_with_slow_formatter(0.3)
  local seen = watch_saves()
  h.feed("ibye<Esc>", "xt")
  vim.api.nvim_exec_autocmds("QuitPre", {})
  seen.stop()
  h.eq({ "BYE" }, vim.fn.readfile(path), "written before Neovim decides to quit")
  h.eq(1, seen.writes, "BufWritePost ran for that write")
end)

h.test("an edit made while the formatter runs is formatted too", function()
  local path = open_with_slow_formatter(0.3)
  h.feed("ihello<Esc>", "xt")
  h.feed("Aworld<Esc>", "xt")
  require("autosave").flush()
  h.eq({ "HELLOWORLD" }, vim.fn.readfile(path), "disk contents")
  h.eq({ "HELLOWORLD" }, vim.api.nvim_buf_get_lines(0, 0, -1, false), "buffer")
end)

h.test("jk pressed while the formatter runs still formats and saves", function()
  local path = open_with_slow_formatter(0.3)
  vim.b.autoformat = false -- only jk formats here
  h.feed("ihello<Esc>", "xt")
  h.feed("Aworldjk", "xt")
  require("autosave").flush()
  h.eq({ "HELLOWORLD" }, vim.fn.readfile(path), "disk contents")
end)

h.test(":w while the formatter runs writes once, with no warning", function()
  local path = open_with_slow_formatter(0.3)
  local seen = watch_saves()
  h.feed("ihi<Esc>", "xt")
  vim.cmd.write()
  require("autosave").flush()
  vim.wait(500, function()
    return false
  end)
  seen.stop()
  h.eq({ "HI" }, vim.fn.readfile(path), "disk contents")
  h.eq(1, seen.writes, "writes")
  h.eq({}, seen.notices, "warnings")
end)

h.test("a formatter that never finishes doesn't hold the save forever", function()
  local path = open_with_slow_formatter(60)
  local seen = watch_saves()
  h.feed("ihang<Esc>", "xt")
  require("autosave").flush()
  seen.stop()
  h.eq({ "hang" }, vim.fn.readfile(path), "saved as typed")
  h.eq({}, seen.notices, "no notice")
  -- And saving works again afterwards.
  require("conform").formatters.slow_upper.args = { "-c", "tr a-z A-Z" }
  h.feed("Aok<Esc>", "xt")
  require("autosave").flush()
  h.eq({ "HANGOK" }, vim.fn.readfile(path), "the next save")
end)

h.test("jk quietly writes the edits when there is no formatter", function()
  h.open("txt")
  vim.bo.filetype = "no_formatter"
  local seen = watch_saves()
  h.feed("ikeep my editsjk", "xt")
  require("autosave").flush()
  seen.stop()
  h.eq({ "keep my edits" }, vim.fn.readfile(vim.api.nvim_buf_get_name(0)))
  h.eq({}, seen.notices, "no notice")
end)

for _, keys in ipairs({ "jk", "<Esc>" }) do
  h.test(keys .. " still shows a formatter's error, and saves the edits", function()
    local path = open_with_slow_formatter(0)
    require("conform").formatters.slow_upper.args = { "-c", "echo broken >&2; exit 1" }
    local seen = watch_saves()
    h.feed("ikeep" .. keys, "xt")
    require("autosave").flush()
    seen.stop()
    h.eq({ "keep" }, vim.fn.readfile(path), "saved as typed")
    h.eq(1, #seen.notices, "one notice: " .. vim.inspect(seen.notices))
    h.eq(true, seen.notices[1]:find("Formatting failed", 1, true) ~= nil, "names the failure")
  end)
end

--- Save the current buffer with :w, as typed `text`, and return the notices.
---@param text string
local function write_by_hand(text)
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { text })
  local seen = watch_saves()
  vim.cmd("write")
  vim.wait(200) -- conform shows its notices once Neovim is idle
  seen.stop()
  return seen.notices
end

h.test(":w with a formatter that isn't installed saves as typed, with no notice", function()
  local path = open_with_slow_formatter(0)
  require("conform").formatters.slow_upper.command = "no-such-formatter-installed"
  -- conform warns only when a language server could have formatted instead.
  local id = vim.lsp.start({
    name = "bystander",
    cmd = h.fake_server({ initialize = { capabilities = { documentFormattingProvider = true } } }),
    root_dir = vim.fn.getcwd(),
  })
  h.eq(
    true,
    vim.wait(3000, function()
      local client = vim.lsp.get_client_by_id(id)
      return client ~= nil and client.initialized
    end, 20),
    "bystander attached"
  )
  h.eq({}, write_by_hand("keep"), "notices")
  h.eq({ "keep" }, vim.fn.readfile(path), "saved as typed")
end)

h.test(":w with a formatter that times out saves as typed, with no notice", function()
  local path = open_with_slow_formatter(60)
  h.eq({}, write_by_hand("keep"), "notices")
  h.eq({ "keep" }, vim.fn.readfile(path), "saved as typed")
end)

h.test(":w still shows a formatter's error, and saves the edits", function()
  local path = open_with_slow_formatter(0)
  require("conform").formatters.slow_upper.args = { "-c", "echo broken >&2; exit 1" }
  local notices = write_by_hand("keep")
  h.eq(1, #notices, "one notice: " .. vim.inspect(notices))
  h.eq(true, notices[1]:find("Formatting failed", 1, true) ~= nil, "names the failure")
  h.eq({ "keep" }, vim.fn.readfile(path), "saved as typed")
end)

for name, ft in pairs({ COMMIT_EDITMSG = "gitcommit", ["git-rebase-todo"] = "gitrebase" }) do
  h.test(ft .. ": autosave leaves the file alone, so :q! still cancels; jk saves it", function()
    local dir = vim.fn.tempname()
    vim.fn.mkdir(dir, "p")
    local path = dir .. "/" .. name
    vim.fn.writefile({ "" }, path)
    vim.cmd.edit(path)
    h.eq(ft, vim.bo.filetype)
    h.feed("iunfinished<Esc>", "xt")
    vim.api.nvim_exec_autocmds("FocusLost", {})
    require("autosave").flush()
    h.eq({ "" }, vim.fn.readfile(path), "not written on <Esc> or losing focus")
    h.feed("Ajk", "xt")
    require("autosave").flush()
    h.eq({ "unfinished" }, vim.fn.readfile(path), "written by jk")
  end)
end
