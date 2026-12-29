-- Responsiveness: nothing waits that doesn't have to. Each test is one source
-- of delay that was measured and removed (README.md › Responsiveness).
local h = require("harness")

--- The delay which-key would wait before showing its popup after `keys`.
---@param keys string
local function popup_delay(keys)
  return require("which-key.state").delay({ mode = "n", keys = keys })
end

-- First, before any test enters Insert mode.
h.test("completion is loaded before the first Insert", function()
  -- Loaded on the first InsertEnter, it held up that first i by ~45 ms.
  local blink = require("lazy.core.config").plugins["blink.cmp"]
  vim.wait(1000, function()
    return blink._.loaded ~= nil
  end, 20)
  h.eq(true, blink._.loaded ~= nil, "blink.cmp loaded")
  h.eq("n", vim.api.nvim_get_mode().mode, "still in Normal mode")
end)

h.test("which-key opens at once on the leader and local leader", function()
  h.eq(0, popup_delay(" "), "after <leader>")
  h.eq(0, popup_delay(" f"), "after <leader>f")
  h.eq(0, popup_delay("\\"), "after <localleader>")
  -- which-key names its nodes' keys in keytrans notation.
  h.eq(0, popup_delay("<Space>"), "after <Space>, as which-key spells it")
  h.eq(0, popup_delay("<Space>f"), "after <Space>f, as which-key spells it")
end)

h.test("which-key still waits on motion and operator prefixes", function()
  -- Shown at once, it would flash up on every gg, dw and yy.
  for _, keys in ipairs({ "g", "z", "d", "y", "[" }) do
    h.eq(200, popup_delay(keys), "after " .. keys)
  end
end)

h.test("a save doesn't wait for the disk to flush", function()
  -- Autosave writes on every <Esc>: an fsync made each one wait ~10 ms.
  h.eq(false, vim.o.fsync)
end)

h.test("leaving Insert mode forces no extra redraw", function()
  -- Neovim redraws on its own before waiting for the next key; a forced
  -- :redraw on top (modes.nvim's, on every return to Normal) paints twice.
  h.open("lua")
  local redraws = 0
  local cached = rawget(vim.cmd, "redraw")
  rawset(vim.cmd, "redraw", function()
    redraws = redraws + 1
  end)
  local ok, err = pcall(h.feed, "ix<Esc>v<Esc>", "xt")
  rawset(vim.cmd, "redraw", cached)
  assert(ok, err)
  h.eq(0, redraws, "forced redraws")
end)
