-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
--
-- Add any additional autocmds here
-- with `vim.api.nvim_create_autocmd`
--
-- Or remove existing autocmds by their group name (which is prefixed with `lazyvim_` for the defaults)
-- e.g. vim.api.nvim_del_augroup_by_name("lazyvim_wrap_spell")

require("semicolon").setup()
require("runner").setup()
require("autosave").setup()

if vim.fn.exists("##TextPutPost") == 1 then
  -- Native operator events know the register type, including blockwise puts.
  local group = vim.api.nvim_create_augroup("lazyvim_highlight_yank", { clear = true })
  vim.api.nvim_create_autocmd({ "TextYankPost", "TextPutPost" }, {
    group = group,
    callback = function(ev)
      vim.hl.hl_op({ higroup = ev.event == "TextYankPost" and "UgYank" or "UgPaste", timeout = 160 })
    end,
  })
end
