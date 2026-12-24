local h = require("harness")

h.test("bundled references open on demand without taking over the picker or key hints", function()
  h.eq(nil, package.loaded.cheatsheet, "lazy loaded")
  local hint = vim.fn.maparg("<leader>?", "n", false, true)
  h.feed("<leader>s?", "mx")
  h.eq("TelescopePrompt", vim.bo.filetype, "reference picker")
  h.eq("snacks", LazyVim.pick.picker.name, "default picker")
  vim.wait(200, function()
    return false
  end)
  for _, group in ipairs({ "TelescopeNormal", "TelescopePromptNormal", "TelescopeBorder", "TelescopeTitle" }) do
    h.eq(nil, vim.api.nvim_get_hl(0, { name = group, link = false }).bg, group .. " background")
  end
  vim.cmd.stopinsert()
  require("telescope.actions").close(vim.api.nvim_get_current_buf())
  h.eq(hint, vim.fn.maparg("<leader>?", "n", false, true), "buffer key hints")
  vim.cmd.Cheatsheet()
  h.eq("TelescopePrompt", vim.bo.filetype, "command opens reference picker")
  vim.cmd.stopinsert()
  require("telescope.actions").close(vim.api.nvim_get_current_buf())
end)
