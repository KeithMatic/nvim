local h = require("harness")

h.test("Brewfile actions pass only the selected package to brew and stay local", function()
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, "p")
  local log = dir .. "/args"
  vim.fn.writefile({ "#!/bin/sh", 'printf "%s\\n" "$*" >> "$BREW_TEST_LOG"' }, dir .. "/brew")
  vim.fn.setfperm(dir .. "/brew", "rwx------")
  vim.env.BREW_TEST_LOG = log
  vim.env.PATH = dir
  local file = dir .. "/Brewfile"
  local lines = { 'brew "neovim"', 'cask "firefox"', 'brew "$(echo unsafe)"', 'brew "--force"' }
  vim.fn.writefile(lines, file)
  vim.cmd.edit(file)
  h.eq(0, vim.fn.filereadable(log), "opening a Brewfile is passive")
  h.eq(2, vim.fn.exists(":BrewfileInstall"))
  local choice = 2
  local confirm = vim.fn.confirm
  vim.fn.confirm = function()
    return choice
  end
  vim.cmd.BrewfileUninstall()
  h.feed("\\bi", "mx")
  vim.cmd("normal! 2G")
  h.feed("\\bu", "mx")
  choice = 1
  h.feed("\\bd", "mx")
  vim.fn.confirm = confirm
  for line = 3, 4 do
    vim.api.nvim_win_set_cursor(0, { line, 0 })
    vim.cmd.BrewfileInstall()
  end
  h.eq(
    true,
    vim.wait(3000, function()
      return vim.fn.filereadable(log) == 1 and #vim.fn.readfile(log) >= 3
    end)
  )
  local args = vim.fn.readfile(log)
  table.sort(args)
  h.eq({ "install neovim", "uninstall --cask firefox", "upgrade --cask firefox" }, args)
  h.eq({}, h.errors())
  h.eq(lines, vim.fn.readfile(file))
  h.open("rb")
  h.eq(0, vim.fn.exists(":BrewfileInstall"))
  h.eq(0, vim.fn.exists(":BrewfileDump"))
  h.eq("", vim.fn.maparg("<localleader>bi", "n"))
end)
