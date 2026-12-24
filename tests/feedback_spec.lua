local h = require("harness")

local function highlighted(group)
  for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(0, -1, 0, -1, { details = true })) do
    if mark[4].hl_group == group then
      return true
    end
  end
  return false
end

local function flashes(group)
  h.eq(
    true,
    vim.wait(300, function()
      return highlighted(group)
    end, 5),
    "missing " .. group
  )
  h.eq(
    true,
    vim.wait(600, function()
      return not highlighted(group)
    end),
    group .. " cleared"
  )
end

h.test("counted undo and both redo keys flash the affected text", function()
  h.open("txt")
  for _, word in ipairs({ "one", " two", " three" }) do
    h.feed("A" .. word .. "<Esc>", "mxt")
  end
  h.feed("2u", "mxt")
  h.eq("one", vim.api.nvim_get_current_line())
  flashes("UgUndo")
  h.feed("U", "mxt")
  h.eq("one two", vim.api.nvim_get_current_line())
  flashes("UgRedo")
  h.feed("<C-r>", "mxt")
  h.eq("one two three", vim.api.nvim_get_current_line())
  flashes("UgRedo")
end)

h.test("named Yanky puts, counts and dot repeat retain their editing behavior", function()
  h.open("txt")
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "alpha", "beta" })
  vim.api.nvim_win_set_cursor(0, { 1, 0 })
  h.feed('"ayiw', "mxt")
  h.eq("alpha", vim.fn.getreg("a"))
  flashes(vim.fn.exists("##TextPutPost") == 1 and "UgYank" or "IncSearch")
  h.feed('j$"a2p', "mxt")
  h.eq("betaalphaalpha", vim.api.nvim_get_current_line())
  flashes(vim.fn.exists("##TextPutPost") == 1 and "UgPaste" or "YankyPut")
  h.feed(".", "mxt")
  h.eq("betaalphaalphaalphaalpha", vim.api.nvim_get_current_line())
  h.eq("alpha", vim.fn.getreg("a"))
  h.feed("u", "mxt")
  h.eq("betaalphaalpha", vim.api.nvim_get_current_line())
  h.feed("U", "mxt")
  h.eq("betaalphaalphaalphaalpha", vim.api.nvim_get_current_line())
  h.feed(".", "mxt")
  h.eq("betaalphaalphaalphaalphaalphaalpha", vim.api.nvim_get_current_line())
end)

h.test("feedback follows theme changes and ignores deletes", function()
  h.open("txt")
  for _, theme in ipairs({ "catppuccin-mocha", "tokyonight-moon" }) do
    h.apply_theme(theme)
    for action, target in pairs({ Undo = "DiffDelete", Redo = "DiffAdd", Yank = "IncSearch", Paste = "Search" }) do
      h.eq(
        vim.api.nvim_get_hl(0, { name = target, link = false }),
        vim.api.nvim_get_hl(0, { name = "Ug" .. action, link = false }),
        theme .. " " .. action
      )
    end
  end
  h.feed("itext<Esc>dd", "mxt")
  h.eq(false, highlighted("UgYank"), "delete is not a yank")
  h.eq({}, h.errors())
end)
