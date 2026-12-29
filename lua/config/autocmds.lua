-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
--
-- Add any additional autocmds here
-- with `vim.api.nvim_create_autocmd`
--
-- Or remove existing autocmds by their group name (which is prefixed with `lazyvim_` for the defaults)
-- e.g. vim.api.nvim_del_augroup_by_name("lazyvim_wrap_spell")

-- Insert mode's plugins (completion and its snippets) load while Neovim is
-- idle after startup, not on the first i, which they held up by ~45 ms.
vim.defer_fn(function()
  --- Whether lazy.nvim would load `plugin` on InsertEnter: its own parsed
  --- events, whatever shape the spec gave them in.
  local function waits_for_insert(plugin)
    for _, event in pairs(vim.tbl_get(plugin, "_", "handlers", "event") or {}) do
      local names = type(event.event) == "table" and event.event or { event.event }
      if vim.list_contains(names, "InsertEnter") then
        return true
      end
    end
    return false
  end
  local names = {}
  for name, plugin in pairs(require("lazy.core.config").plugins) do
    if not plugin._.loaded and waits_for_insert(plugin) then
      names[#names + 1] = name
    end
  end
  if #names > 0 then
    require("lazy").load({ plugins = names })
  end
end, 100)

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
