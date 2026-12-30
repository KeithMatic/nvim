-- The Snippet toggle: hides or shows Snippet suggestions in the completion
-- menu, saved like the other toggles (lua/persistent_toggles.lua): <leader>uk,
-- or <C-q> while the menu is open. Hidden means every item of the Snippet
-- kind, which friendly-snippets' items and a language server's snippets share;
-- a function whose call expands with its arguments is a Function, so it stays.
local M = {}

local shown = true

-- Both engines use LSP item kinds. A function can expand like a snippet.
local function allowed(kind)
  return shown or kind ~= vim.lsp.protocol.CompletionItemKind.Snippet
end

--- blink.cmp's `sources.transform_items`: every source's items pass through it
--- each time they're fetched, so a change applies from the next menu.
---@param items table[] blink.cmp's completion items
---@return table[]
function M.filter(_, items)
  if shown then
    return items
  end
  return vim.tbl_filter(function(item)
    return allowed(item.kind)
  end, items)
end

-- nvim-cmp filters each source separately, including language-server items.
function M.filter_entry(entry)
  return allowed(entry:get_kind())
end

local toggle

--- One toggle, so <C-q> flips the one persistent_toggles saves.
function M.toggle()
  toggle = toggle
    or Snacks.toggle({
      name = "Snippet Suggestions",
      get = function()
        return shown
      end,
      set = function(state)
        shown = state
      end,
    })
  return toggle
end

--- <C-q> in the completion menu: flips the toggle while the menu is open, and
--- otherwise returns nothing, so the key falls back to its own meaning.
---@return true?
function M.flip_in_menu()
  local blink = package.loaded["blink.cmp"]
  local cmp = package.loaded.cmp
  if blink and blink.is_menu_visible() then
    M.toggle():toggle()
    blink.cancel({ callback = blink.show })
    return true
  elseif cmp and cmp.visible() then
    M.toggle():toggle()
    cmp.abort()
    vim.schedule(cmp.complete)
    return true
  end
end

return M
