-- Autosave: a file with unsaved changes is saved when you leave Insert mode,
-- switch to another file, or switch to another app. Only real files on disk:
-- not scratch, help or terminal buffers, nor read-only ones, nor git's commit
-- message and rebase list, where saving means going ahead. Saving runs the
-- usual write hooks. With format-on-save on, the file type's Formatter list
-- (lua/plugins/languages.lua) runs first, in the background, and the write
-- follows it; jk runs the same list whatever the preference.
local M = {}

---@param buf integer
local function savable(buf)
  local bo = vim.bo[buf]
  local name = vim.api.nvim_buf_get_name(buf)
  return bo.buftype == ""
    and bo.modifiable
    and not bo.readonly
    and name ~= ""
    and vim.fn.isdirectory(vim.fn.fnamemodify(name, ":h")) == 1
end

--- Run the write `command` in the current buffer, `buf`; if it fails, report
--- why and keep the buffer marked unsaved.
---@param buf integer
---@param command string
local function write_or_report(buf, command)
  local written, failure = pcall(vim.cmd, command)
  if not written then
    vim.bo[buf].modified = true
    vim.notify(tostring(failure), vim.log.levels.ERROR)
  end
end

local update = "silent lockmarks update"

-- How long a save waits on its formatter before writing the text as it is.
local format_timeout = 5000

-- Saves waiting on a formatter, by buffer. Each has its own id: a format that
-- finishes after its save was given up on (a manual :w, the timeout) is
-- ignored. `again` is a save asked for meanwhile, run once this one is done.
---@type table<integer, {id: integer, again?: fun(buf: integer)}>
local pending = {}
local last_id = 0
-- Set while autosave itself writes, to tell its writes from a manual :w.
local writing = false

---@param buf integer
---@param id integer
local function is_current(buf, id)
  return pending[buf] ~= nil and pending[buf].id == id
end

--- Write `buf` with LazyVim's format-on-save skipped: it was just formatted,
--- or isn't to be.
---@param buf integer
---@param command string
local function write_unformatted(buf, command)
  vim.api.nvim_buf_call(buf, function()
    local previous = vim.b[buf].autoformat
    vim.b[buf].autoformat, writing = false, true
    write_or_report(buf, command)
    vim.b[buf].autoformat, writing = previous, false
  end)
end

--- Whether saving `buf` formats it: the format-on-save preference is on and
--- its file type has a Formatter list (lua/plugins/languages.lua).
---@param buf integer
local function formats_on_save(buf)
  if not LazyVim.format.enabled(buf) then
    return false
  end
  local tools, server = require("conform").list_formatters_to_run(buf)
  return #tools > 0 or server
end

-- How conform ends a format that didn't fail, so none of these is reported.
local ignored_format_errors = {
  "No formatters available", -- no Formatter list: saved as typed
  -- A language server answers so when the code is formatted already: nothing
  -- to change. A server's own error is still reported, under its own text.
  "No result returned from LSP formatter",
  "concurrent modification", -- dropped for a newer edit, which is formatted next
  "was interrupted", -- cut short by a manual :w, which formats itself
  -- Too slow for a :w, which waits on it: saved as typed, as Autosave does.
  "' timeout", -- a command-line formatter
  "] timeout", -- a language server
}

--- Report a formatter's failure, as conform would, but not the
--- `ignored_format_errors`.
---@param err string
local function report_format_error(err)
  local failed = not vim.iter(ignored_format_errors):any(function(text)
    return err:find(text, 1, true) ~= nil
  end)
  if failed then
    vim.notify("Formatting failed: " .. err, vim.log.levels.ERROR)
  end
end

--- Close save `id` of `buf`: run the save asked for meanwhile (it formats and
--- writes the newer text), else write with `command`.
---@param buf integer
---@param id integer
---@param command string
local function finish(buf, id, command)
  local save = pending[buf]
  pending[buf] = nil
  if not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  if save and save.id == id and save.again then
    return save.again(buf)
  end
  write_unformatted(buf, command)
end

--- Run `buf`'s Formatter list without blocking, then write it with `command`.
--- A format that takes over `format_timeout` is given up on, quietly, and the
--- text written as it is.
---@param buf integer
---@param command string
local function format_then_write(buf, command)
  last_id = last_id + 1
  local id = last_id
  pending[buf] = { id = id }
  local function formatted(err)
    if not is_current(buf, id) then
      return
    end
    if err then
      report_format_error(err)
    end
    finish(buf, id, command)
  end
  vim.defer_fn(function()
    if is_current(buf, id) then
      pending[buf].again = nil
      finish(buf, id, command)
    end
  end, format_timeout)
  -- Quiet: conform would also warn about the formats this drops on purpose.
  local ok, err = pcall(require("conform").format, { bufnr = buf, async = true, quiet = true }, formatted)
  if not ok then
    formatted(tostring(err))
  end
end

-- Git goes ahead with whatever these files hold when Neovim quits, so saving
-- them unasked would stop :q! from cancelling. jk and :w still save them.
local saved_only_by_hand = { "gitcommit", "gitrebase" }

local function save(buf)
  if not (vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].modified and savable(buf)) then
    return
  end
  if vim.list_contains(saved_only_by_hand, vim.bo[buf].filetype) then
    return
  end
  if pending[buf] then
    -- Formatted and written once the one in flight is done.
    pending[buf].again = pending[buf].again or save
    return
  end
  local ok, formats = pcall(formats_on_save, buf)
  if not (ok and formats) then
    -- Nothing to format: a plain write, which is quick.
    return write_unformatted(buf, update)
  end
  format_then_write(buf, update)
end

local function format_save(buf)
  if vim.snippet.active() then
    vim.snippet.stop()
  end
  local name = vim.api.nvim_buf_get_name(buf)
  if not savable(buf) then
    if vim.bo[buf].buftype == "" and name ~= "" then
      vim.notify("Cannot save " .. name, vim.log.levels.ERROR)
    end
    return
  end
  if pending[buf] then
    -- jk asks for more than a plain save: it wins over one asked for already.
    pending[buf].again = format_save
    return
  end
  format_then_write(buf, "lockmarks write")
end

--- Wrap conform's `format` so the calls that don't hear the result, as
--- LazyVim's :w and <leader>cf do, report it by the same rule as Autosave:
--- a formatter's failure, and nothing else.
---@param format fun(opts?: table, callback?: fun(err?: string, did_edit?: boolean)): boolean
function M.quiet_format(format)
  return function(opts, callback)
    if callback or (opts and opts.quiet) then
      return format(opts, callback)
    end
    return format(vim.tbl_extend("force", opts or {}, { quiet = true }), function(err)
      if err then
        report_format_error(err)
      end
    end)
  end
end

--- Wait for saves still being formatted to be written.
function M.flush()
  vim.wait(format_timeout + 1000, function()
    return next(pending) == nil
  end, 10)
end

function M.setup()
  local group = vim.api.nvim_create_augroup("autosave", { clear = true })
  -- Allow BufWritePre to run when an autosave writes inside another autocmd.
  vim.api.nvim_create_autocmd({ "InsertLeave", "BufLeave" }, {
    group = group,
    nested = true,
    callback = function(ev)
      if ev.event == "InsertLeave" and vim.b[ev.buf].format_save then
        vim.b[ev.buf].format_save = nil
        return format_save(ev.buf)
      end
      -- Mid-snippet, leaving Insert only moves on to the next placeholder.
      if ev.event == "InsertLeave" and vim.snippet.active() then
        return
      end
      save(ev.buf)
    end,
  })
  -- Before Neovim checks for unsaved changes, so a save still being formatted
  -- isn't reported as one.
  -- Nested, so these writes run their usual hooks.
  vim.api.nvim_create_autocmd("QuitPre", {
    group = group,
    nested = true,
    callback = function()
      M.flush()
    end,
  })
  -- A manual :w formats and writes on its own: the save in flight is dropped,
  -- rather than writing a second time after it.
  vim.api.nvim_create_autocmd("BufWritePre", {
    group = group,
    callback = function(ev)
      if not writing then
        pending[ev.buf] = nil
      end
    end,
  })
  vim.api.nvim_create_autocmd("FocusLost", {
    group = group,
    nested = true,
    callback = function()
      for _, buf in ipairs(vim.api.nvim_list_bufs()) do
        save(buf)
      end
    end,
  })
end

return M
