local h = require("harness")

h.test("runs inside the XDG sandbox, not the real Neovim directories", function()
  local sandbox = vim.fs.dirname(vim.env.XDG_DATA_HOME)
  for _, what in ipairs({ "config", "data", "state", "cache" }) do
    local path = vim.fn.stdpath(what) --[[@as string]]
    h.eq(sandbox, path:sub(1, #sandbox), what .. " dir " .. path)
  end
end)

h.test("loads LazyVim", function()
  h.eq(true, package.loaded.lazyvim ~= nil or _G.LazyVim ~= nil, "LazyVim loaded")
end)

h.test("boots with no errors or error notifications", function()
  h.eq({}, h.errors())
end)

-- With lua/config/themes.lua as it is: its added themes make the Curated ones.
h.test("the configured Mix names only Curated themes and overrides nothing the config sets", function()
  h.eq({}, require("mix").problems())
end)

h.test("a tab indent draws as blank space, with no marker", function()
  vim.cmd.enew({ bang = true })
  vim.bo.expandtab, vim.bo.tabstop = false, 4
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "\t\tx" })
  vim.cmd.redraw()
  local pos = vim.fn.screenpos(0, 1, 1)
  local drawn = {}
  for col = pos.col, pos.col + 8 do
    drawn[#drawn + 1] = vim.fn.screenstring(pos.row, col)
  end
  h.eq("        x", table.concat(drawn), "the first row as drawn")
end)
