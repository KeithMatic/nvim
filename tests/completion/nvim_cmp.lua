local h = require("harness")

h.test("only nvim-cmp owns completion and both toggle keys change the results", function()
  h.eq("nvim-cmp", (LazyVim.config.get_default("cmp") or {}).name, "active completion engine")
  h.eq(true, LazyVim.has("nvim-cmp"), "Missing nvim-cmp")
  h.eq(false, LazyVim.has("blink.cmp"), "Blink disabled")
  h.without_saved_toggles(function()
    h.open("txt")
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { "datebook", "" })
    vim.api.nvim_win_set_cursor(0, { 2, 0 })
    -- cmp.get_entries() waits for asynchronous filtering and can re-enter
    -- the harness timer. Inspect the currently drawn list without waiting.
    local function contains(label)
      return function()
        local view = require("cmp").core.view
        if not view:visible() then
          return false
        end
        for _, entry in ipairs(view:get_entries()) do
          if entry.completion_item.label == label then
            return true
          end
        end
        return false
      end
    end
    local function complete()
      require("cmp").complete()
    end
    h.feed(vim.g.mapleader .. "uk", "mx")
    h.drive("ida", {
      complete,
      contains("datebook"),
      function()
        h.eq(false, contains("date")(), "hidden on opening the menu")
      end,
      "<C-q>",
      contains("date"),
      "<C-q>",
      contains("datebook"),
      function()
        h.eq(false, contains("date")(), "hidden in the same menu")
        h.eq("da", vim.api.nvim_get_current_line())
      end,
    })
    -- LazyVim's SQL extra replaces the source list with names alone.
    require("cmp").setup.buffer({ sources = { { name = "snippets" }, { name = "buffer" } } })
    h.drive("oda", {
      complete,
      contains("datebook"),
      function()
        h.eq(false, contains("date")(), "buffer-local sources respect the same toggle")
      end,
    })
    h.feed(vim.g.mapleader .. "uk", "mx")
    h.feed("o<C-q><C-a><Esc>", "xt")
    h.eq("\1", vim.api.nvim_get_current_line(), "literal insertion with no menu")
  end)
end)
