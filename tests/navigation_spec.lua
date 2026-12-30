local h = require("harness")

local leader = vim.g.mapleader

local function breadcrumbs()
  return vim.api.nvim_eval_statusline(vim.wo.winbar, {
    winid = vim.api.nvim_get_current_win(),
    use_winbar = true,
  }).str
end

--- Move onto `M.greet`'s body as a user would, until the Breadcrumbs show it
--- (or `ms` has passed); return whether they do. The redraw is nudged outside
--- the wait's condition: firing autocmds inside it keeps vim.wait from timing out.
local function breadcrumbs_shown(ms)
  vim.api.nvim_win_set_cursor(0, { 4, 4 })
  for _ = 1, ms / 200 do
    vim.api.nvim_exec_autocmds("CursorMoved", { buffer = 0 })
    if vim.wait(200, function()
      return breadcrumbs():find("greet", 1, true) ~= nil
    end, 20) then
      return true
    end
  end
  return false
end

--- Edit a Lua file with a couple of symbols, and wait until lua_ls has attached
--- and, unless they are hidden, Dropbar has drawn the Breadcrumbs.
local function open_lua()
  local file = vim.fn.tempname() .. ".lua"
  vim.fn.writefile(
    { "local M = {}", "", "function M.greet(name)", "  return 'hi ' .. name", "end", "", "return M" },
    file
  )
  vim.cmd.edit(file)
  h.eq(
    true,
    vim.wait(20000, function()
      return #vim.lsp.get_clients({ bufnr = 0, name = "lua_ls" }) > 0
    end, 100),
    "lua_ls attached"
  )
  breadcrumbs_shown(10000)
end

--- The normal-mode mapping of `lhs` in the current buffer, else the global one.
local function mapping(lhs)
  return vim.fn.maparg(leader .. lhs, "n", false, true)
end

h.test("<leader>cr, <leader>cs and <leader>cS stay the configured rename and symbol views", function()
  open_lua()
  h.eq(
    { cr = "Rename (inc-rename.nvim)", cs = "Aerial (Symbols)", cS = "LSP references/definitions/... (Trouble)" },
    { cr = mapping("cr").desc, cs = mapping("cs").desc, cS = mapping("cS").desc }
  )
end)

h.test("<leader>k registers no empty which-key group", function()
  local groups = vim
    .iter(require("which-key.config").mappings)
    :filter(function(m)
      return m.group and vim.keycode(m.lhs) == leader .. "k"
    end)
    :map(function(m)
      return m.desc
    end)
    :totable()
  h.eq({}, groups, "which-key groups on <leader>k")
end)

h.test("<leader>uB hides the Breadcrumbs and shows them again", function()
  open_lua()
  h.eq(true, breadcrumbs():find("greet", 1, true) ~= nil, "Breadcrumbs shown after boot: " .. breadcrumbs())

  vim.api.nvim_feedkeys(leader .. "uB", "mx", false)
  -- Moving and editing make Dropbar redraw, and must not bring them back.
  vim.api.nvim_win_set_cursor(0, { 3, 10 })
  vim.api.nvim_exec_autocmds("CursorMoved", { buffer = 0 })
  vim.wait(1000, function()
    return false
  end)
  h.eq("", vim.wo.winbar, "Breadcrumbs after the first <leader>uB")

  vim.api.nvim_feedkeys(leader .. "uB", "mx", false)
  h.eq(true, breadcrumbs_shown(3000), "Breadcrumbs after the second <leader>uB: " .. vim.wo.winbar)
end)

h.test("a file opened while the Breadcrumbs are hidden shows them once they're toggled back", function()
  open_lua()
  vim.api.nvim_feedkeys(leader .. "uB", "mx", false)
  open_lua()
  h.eq("", vim.wo.winbar, "Breadcrumbs while hidden")
  vim.api.nvim_feedkeys(leader .. "uB", "mx", false)
  h.eq(true, breadcrumbs_shown(3000), "Breadcrumbs after <leader>uB: " .. vim.wo.winbar)
end)
