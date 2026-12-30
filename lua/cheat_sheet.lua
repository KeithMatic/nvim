-- The cheat sheet: the README, every keymap and feature, read-only in a float
-- over whatever is open, the way LazyVim shows its news. k opens it from the
-- Dashboard (lua/dashboard.lua); q closes it.
local M = {}

M.file = vim.fn.stdpath("config") .. "/README.md"

--- Open the cheat sheet. It's the README's text in a scratch buffer, not the
--- file: nothing lints, saves or language-serves it.
---@return snacks.win
function M.open()
  local lines = vim.fn.readfile(M.file)
  local search = Snacks.win({
    show = false,
    border = "rounded",
    bo = { buftype = "nofile", filetype = "snacks_input", undolevels = -1 },
    wo = {
      spell = false,
      wrap = false,
      statuscolumn = "%#SnacksPickerPrompt# " .. require("util.icons").ui.Search .. " ",
    },
  })
  local sheet = Snacks.win({
    show = false,
    text = lines,
    border = "rounded",
    title = " Keymaps & Features ",
    title_pos = "center",
    bo = { filetype = "markdown", modifiable = false },
    wo = { spell = false, wrap = false, signcolumn = "yes", statuscolumn = " ", conceallevel = 3 },
  })
  local layout = Snacks.layout.new({
    show = false,
    wins = { search = search, sheet = sheet },
    layout = {
      box = "vertical",
      width = 0.8,
      height = 0.8,
      { win = "search", height = 1 },
      { win = "sheet" },
    },
  })
  layout:show()
  sheet:focus()

  for _, buf in ipairs({ sheet.buf, search.buf }) do
    vim.keymap.set("n", "q", function()
      layout:close()
    end, { buffer = buf, desc = "Close Keymaps and Features" })
  end

  local ns = vim.api.nvim_create_namespace("cheat_sheet_search")
  local function filter()
    local query = vim.api.nvim_buf_get_lines(search.buf, 0, 1, false)[1]:lower()
    vim.api.nvim_buf_clear_namespace(search.buf, ns, 0, -1)
    if query == "" then
      vim.api.nvim_buf_set_extmark(search.buf, ns, 0, 0, {
        virt_text = { { "Search keymaps and features  /", "Comment" } },
        virt_text_pos = "overlay",
      })
    end
    local matches = vim.tbl_filter(function(line)
      return line:lower():find(query, 1, true) ~= nil
    end, lines)
    vim.bo[sheet.buf].modifiable = true
    vim.api.nvim_buf_set_lines(sheet.buf, 0, -1, false, #matches > 0 and matches or { "No matches" })
    vim.bo[sheet.buf].modifiable = false
    vim.api.nvim_win_set_cursor(sheet.win, { 1, 0 })
  end
  filter()
  vim.api.nvim_create_autocmd({ "TextChangedI", "TextChanged", "InsertLeave" }, {
    buffer = search.buf,
    callback = filter,
  })
  vim.keymap.set("n", "/", function()
    search:focus()
    vim.cmd.startinsert({ bang = true })
  end, { buffer = sheet.buf, desc = "Search Keymaps and Features" })
  vim.keymap.set("i", "<C-u>", function()
    vim.api.nvim_set_current_line("")
  end, { buffer = search.buf, desc = "Clear Search" })
  local function show_matches()
    vim.cmd.stopinsert()
    sheet:focus()
  end
  for _, key in ipairs({ "<CR>", "<Esc>" }) do
    vim.keymap.set({ "n", "i" }, key, show_matches, { buffer = search.buf, desc = "Return to Matches" })
  end
  return sheet
end

return M
