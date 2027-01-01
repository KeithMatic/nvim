-- The Mode cursor: 'guicursor' draws every mode with ModeCursor, in the mode's Mode colour (lua/mode_cursor.lua).
local h = require("harness")
local theme = require("theme")

local function colour(group, attr)
  local value = vim.api.nvim_get_hl(0, { name = group, link = false })[attr]
  return value and ("#%06x"):format(value)
end

for _, name in ipairs({ "tokyonight-moon", "converge", "nord", "catppuccin-mocha", "converge" }) do
  h.test(name .. ": the cursor and line number take the theme's Mode colours", function()
    h.apply_theme(name)
    local palette = theme.palette()
    h.eq(palette.normal, colour("ModeCursor", "bg"), "the cursor")
    local numbers = { Insert = "insert", Visual = "visual", Delete = "delete", Replace = "delete", Format = "normal" }
    for group, colour_name in pairs(numbers) do
      h.eq(palette[colour_name], colour(("Modes%sCursorLineNr"):format(group), "fg"), group .. " line number")
    end
  end)
end

h.test("each mode gives the cursor its Mode colour, and leaving it gives normal's back", function()
  h.apply_theme("tokyonight-moon")
  h.open("lua")
  local seen
  _G.mode_cursor_capture = function()
    seen = colour("ModeCursor", "bg")
  end
  local keys = { i = "insert", v = "visual", V = "visual", gh = "visual", R = "delete", [":"] = "command" }
  for operator, name in pairs({ d = "delete", c = "delete", y = "copy", [">"] = "normal" }) do
    keys[operator] = name
  end
  for key, name in pairs(keys) do
    seen = nil
    h.feed(key .. "<Cmd>lua mode_cursor_capture()<CR><Esc>", "xt")
    h.eq(theme.mode_color(name), seen, key)
    h.eq(theme.mode_color("normal"), colour("ModeCursor", "bg"), "after " .. key)
  end
  _G.mode_cursor_capture = nil
end)

h.test("the cursor keeps its shapes, in every window", function()
  local before = vim.o.guicursor
  h.eq(true, vim.startswith(before, vim.api.nvim_get_option_info2("guicursor", {}).default), "Neovim's shapes first")
  h.eq(true, vim.list_contains(vim.opt.guicursor:get(), "a:ModeCursor"), "drawn with ModeCursor")
  vim.cmd.help()
  vim.wait(50)
  h.eq(before, vim.o.guicursor, "in a help window")
  vim.cmd.helpclose()
end)
