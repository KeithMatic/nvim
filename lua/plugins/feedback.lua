local function feedback()
  local glow = require("undo-glow")
  glow.setup({ animation = { enabled = false, duration = 160 } })
  local group = vim.api.nvim_create_augroup("editing_feedback", { clear = true })
  local function colors()
    for action, target in pairs({ Undo = "DiffDelete", Redo = "DiffAdd", Yank = "IncSearch", Paste = "Search" }) do
      vim.api.nvim_set_hl(0, "Ug" .. action, { link = target })
    end
  end
  colors()
  vim.api.nvim_create_autocmd("ColorScheme", { group = group, callback = colors })
end

return {
  { "y3owk1n/undo-glow.nvim", event = "VeryLazy", config = feedback },
  { "gbprod/yanky.nvim", opts = { highlight = { on_yank = false, on_put = vim.fn.exists("##TextPutPost") == 0 } } },
}
