-- yrw, yrW, yre and yrE's search pattern (lua/config/keymaps.lua).
local M = {}

--- A pattern matching the text just yanked, literally (\V) and in its own case
--- (\C). Where it starts or ends a word it must there too (\<, \>), so foo
--- doesn't match inside an earlier foobar.
---@return string
function M.yanked()
  local text = vim.fn.getreg("0")
  local before = vim.api.nvim_get_current_line():sub(1, vim.api.nvim_buf_get_mark(0, "[")[2])
  local starts_word = vim.fn.match(text, [[^\k]]) == 0 and vim.fn.match(before, [[\k$]]) == -1
  local ends_word = vim.fn.match(text, [[\k$]]) ~= -1
  local literal = vim.fn.escape(text, [[/\]]):gsub("\n", [[\n]])
  return [[\V\C]] .. (starts_word and [[\<]] or "") .. literal .. (ends_word and [[\>]] or "")
end

return M
