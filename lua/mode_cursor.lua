-- The Mode cursor: the text cursor in the current mode's Mode colour, in every
-- window. 'guicursor' (lua/config/options.lua) draws every mode with this one
-- group, recoloured here: Neovim can miss the switch to another mode's group
-- (entering Visual, leaving an operator), but always sends a changed colour.
local M = {}

local theme = require("theme")

local function colour()
  vim.api.nvim_set_hl(0, "ModeCursor", { bg = theme.mode_color(theme.current_mode()) })
end

function M.setup()
  vim.api.nvim_create_autocmd({ "ModeChanged", "ColorScheme" }, {
    group = vim.api.nvim_create_augroup("mode_cursor", { clear = true }),
    callback = colour,
  })
  colour()
end

return M
