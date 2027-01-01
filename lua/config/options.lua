-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here

-- LazyVim loads one completion engine per session. Its default is Blink.
vim.g.lazyvim_cmp = vim.env.NVIM_CMP or "auto"

-- Writes skip the fsync: autosave writes on every <Esc>, and on macOS each
-- fsync waited ~10 ms for the disk. The file is still written at once; only a
-- power cut in the next few seconds could lose the last save.
vim.o.fsync = false

-- The Animations start off: the Cursor trail, smooth scrolling and window
-- resizing make every jump wait for them. <leader>ua turns them on, and that
-- choice is saved (lua/persistent_toggles.lua reads this as the default).
vim.g.minianimate_disable = true

-- Rounded borders on every float that doesn't pick its own: LSP hover and
-- signature help, blink.cmp, which-key, Mason, and Snacks' `border = true`.
vim.o.winborder = "rounded"

-- The Mode cursor: Neovim's shapes, in the current mode's Mode colour
-- (lua/mode_cursor.lua).
vim.opt.guicursor:append("a:ModeCursor")

-- Dropbar highlights bar and menu entries as the mouse moves over them.
vim.o.mousemoveevent = true

-- No Trouble symbols in the statusline: Dropbar shows the Breadcrumbs.
vim.g.trouble_lualine = false

-- Tabs draw as plain space: the indent guides already show the nesting, and a
-- > on every tab level clutters tab-indented files. Trailing spaces aren't
-- marked: on a blank line inside a block they'd draw a dashed line across it.
-- Formatting on save removes them anyway.
vim.opt.listchars = { tab = "  ", nbsp = "+" }

-- No command line row: noice draws the cmdline and messages, and Neovim drops
-- the row when it takes over (on VeryLazy). Starting without it keeps the
-- window one size, so the Dashboard is laid out once rather than redrawn a
-- row lower with its colour strip briefly over the header.
vim.o.cmdheight = 0
