local h = require("harness")

local function write(path, lines)
  vim.fn.mkdir(vim.fs.dirname(path), "p")
  vim.fn.writefile(lines, path)
end

-- A plain project of single-file fixtures, a Cargo project, and a loose .rs file.
-- Resolved, as buffer names are (on macOS the temp dir is under a /var symlink).
local project = vim.fn.tempname()
vim.fn.mkdir(project, "p")
project = vim.fn.resolve(project)
write(project .. "/Cargo/Cargo.toml", {
  "[package]",
  'name = "scratch"',
  'version = "0.1.0"',
  'edition = "2021"',
  'default-run = "a2"',
})
write(project .. "/Cargo/src/main.rs", { "fn main() {}" })
write(project .. "/Cargo/src/bin/a1.rs", {
  'fn main() { println!("{}", std::fs::read_to_string("input.txt").unwrap()); }',
})
write(project .. "/Cargo/input.txt", { "CURRENT_FILE_A1" })
-- A broken sibling catches accidental all-target linting or running default-run.
write(project .. "/Cargo/src/bin/a2.rs", { "not valid Rust" })
write(project .. "/Cargo/src/bin/nested/main.rs", { "fn main() {}" })
write(project .. "/Cargo/examples/demo.rs", { "fn main() {}" })
write(project .. "/Cargo/src/utils.rs", { "pub fn helper() {}" })
write(project .. "/Custom path's/Cargo.toml", {
  "[package]",
  'name = "custom"',
  'version = "0.1.0"',
  'edition = "2021"',
  "[[bin]]",
  'name = "chosen-name"',
  'path = "program.rs"',
})
write(project .. "/Custom path's/program.rs", { "fn main() {}" })
write(project .. "/Workspace/Cargo.toml", { "[workspace]", 'members = ["one", "two"]', 'resolver = "2"' })
for _, member in ipairs({ "one", "two" }) do
  write(project .. "/Workspace/" .. member .. "/Cargo.toml", {
    "[package]",
    'name = "' .. member .. '"',
    'version = "0.1.0"',
    "[[bin]]",
    'name = "shared"',
    'path = "src/main.rs"',
  })
  write(project .. "/Workspace/" .. member .. "/src/main.rs", { 'fn main() { println!("MEMBER_' .. member .. '"); }' })
end

--- Open `file` (relative to the project; created if missing) and return its path.
local function open(file, lines)
  local path = project .. "/" .. file
  if vim.fn.filereadable(path) == 0 then
    write(path, lines or {})
  end
  vim.cmd.edit({ vim.fn.fnameescape(path), bang = true })
  return path
end

--- The command `:RunFile` would run for `file`, without running it.
local function dry_run(file)
  open(file)
  return require("runner").run({ dry_run = true })
end

local q = vim.fn.shellescape

local interpreted = {
  { file = "main.py", ft = "python", cmd = "python3 %s" },
  { file = "main.go", ft = "go", cmd = "go run %s" },
  { file = "main.js", ft = "javascript", cmd = "node %s" },
  { file = "main.ts", ft = "typescript", cmd = "deno run %s" },
  { file = "main.lua", ft = "lua", cmd = "nvim -l %s" },
}
for _, case in ipairs(interpreted) do
  h.test(("dry run: %s runs with %s"):format(case.ft, case.cmd:format("<file>")), function()
    h.eq(case.cmd:format(q(project .. "/" .. case.file)), dry_run(case.file))
  end)
end

--- Assert `cmd` compiles `src` with `compiler` to a binary outside the project, then runs it.
local function assert_compiles(cmd, compiler, src)
  local prefix = compiler .. " " .. q(src) .. " -o "
  h.eq(prefix, cmd:sub(1, #prefix), "compiles " .. src .. ": " .. cmd)
  local out, ran = cmd:sub(#prefix + 1):match("^(.-) && (.*)$")
  h.eq(out, ran, "runs the binary it compiled: " .. cmd)
  -- Unquoted, with its (existing) directory resolved like the project's.
  local binary = out and vim.fn.resolve(vim.fs.dirname(out:sub(2, -2))) .. "/" .. vim.fs.basename(out:sub(2, -2))
  h.eq(true, binary ~= nil and not vim.startswith(binary, project .. "/"), "binary outside the project: " .. cmd)
end

h.test("dry run: c compiles with clang to a temp binary, then runs it", function()
  assert_compiles(dry_run("main.c"), "clang", project .. "/main.c")
end)

h.test("dry run: cpp compiles with clang++ to a temp binary, then runs it", function()
  assert_compiles(dry_run("main.cpp"), "clang++", project .. "/main.cpp")
end)

local function cargo_command(manifest, flag, name)
  local args = " --manifest-path " .. q(project .. "/" .. manifest) .. " " .. flag .. " " .. q(name)
  return "cargo clippy" .. args .. " && cargo run" .. args
end

h.test("dry run: Cargo main.rs selects its named binary for Clippy and execution", function()
  h.eq(cargo_command("Cargo/Cargo.toml", "--bin", "scratch"), dry_run("Cargo/src/main.rs"))
end)

h.test("dry run: nested Cargo binaries and executable examples select their target", function()
  h.eq(cargo_command("Cargo/Cargo.toml", "--bin", "nested"), dry_run("Cargo/src/bin/nested/main.rs"))
  h.eq(cargo_command("Cargo/Cargo.toml", "--example", "demo"), dry_run("Cargo/examples/demo.rs"))
end)

h.test("dry run: explicit Cargo names and quoted custom paths come from metadata", function()
  h.eq(cargo_command("Custom path's/Cargo.toml", "--bin", "chosen-name"), dry_run("Custom path's/program.rs"))
end)

h.test("dry run: workspace members with the same binary name select the current package", function()
  h.eq(cargo_command("Workspace/two/Cargo.toml", "--bin", "shared"), dry_run("Workspace/two/src/main.rs"))
end)

h.test("dry run: the current Rust binary is selected in a multi-binary Cargo project", function()
  local cmd = dry_run("Cargo/src/bin/a1.rs")
  h.eq(true, cmd:find("--bin " .. q("a1"), 1, true) ~= nil, "selects a1 instead of an ambiguous cargo run: " .. cmd)
end)

h.test("dry run: a standalone .rs compiles with rustc to a temp binary, then runs it", function()
  assert_compiles(dry_run("loose.rs"), "rustc", project .. "/loose.rs")
end)

--- Terminal buffers shown in a window.
local function terminal_windows()
  return vim.tbl_filter(function(win)
    return vim.bo[vim.api.nvim_win_get_buf(win)].buftype == "terminal"
  end, vim.api.nvim_list_wins())
end

--- Wait for output; Cargo fixtures allow extra time for a cold compile and link.
local function terminal_shows(win, want, timeout)
  local lines
  local found = vim.wait(timeout or 5000, function()
    lines = vim.api.nvim_buf_get_lines(vim.api.nvim_win_get_buf(win), 0, -1, false)
    return vim.iter(lines):any(function(l)
      return l:find(want, 1, true) ~= nil
    end)
  end, 50)
  h.eq(true, found, ("terminal shows %q: %s"):format(want, vim.inspect(lines)))
end

h.test(":RunFile saves the buffer, then shows its output in a bottom split terminal", function()
  h.close_splits()
  local path = open("hello.lua", { 'print("first")' })
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'print("second")' })
  local code_win = vim.api.nvim_get_current_win()
  vim.cmd.RunFile()

  h.eq({ 'print("second")' }, vim.fn.readfile(path), "saved before running")
  local wins = terminal_windows()
  h.eq(1, #wins, "one terminal window")
  terminal_shows(wins[1], "second")
  h.eq(vim.o.columns, vim.api.nvim_win_get_width(wins[1]), "full-width split")
  local below = vim.api.nvim_win_call(wins[1], function()
    return vim.fn.winnr("j")
  end)
  h.eq(vim.fn.win_id2win(wins[1]), below, "nothing below the terminal")
  h.eq(code_win, vim.api.nvim_get_current_win(), "focus stays in the code")
end)

h.test("running again reuses the one terminal split", function()
  h.close_splits()
  open("again.lua", { 'print("second")' })
  vim.cmd.RunFile()
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'print("third")' })
  vim.cmd.RunFile()

  local wins = terminal_windows()
  h.eq(1, #wins, "still one terminal window")
  terminal_shows(wins[1], "third")
  local terminals = vim.tbl_filter(function(buf)
    return vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].buftype == "terminal"
  end, vim.api.nvim_list_bufs())
  h.eq(1, #terminals, "no leftover terminal buffers")
end)

h.test(":RunFile runs the selected Cargo file with Clippy, ignoring broken siblings and default-run", function()
  h.close_splits()
  open("Cargo/src/bin/a1.rs")
  local cwd = vim.fn.getcwd()
  vim.cmd.RunFile()
  local wins = terminal_windows()
  h.eq(1, #wins)
  terminal_shows(wins[1], "CURRENT_FILE_A1", 30000)
  h.eq(cwd, vim.fn.getcwd(), "editor directory stays unchanged")
end)

h.test(":RunFile saves a new Cargo target before resolving it", function()
  h.close_splits()
  local path = project .. "/Cargo/src/bin/new-target.rs"
  vim.cmd.edit({ vim.fn.fnameescape(path), bang = true })
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'fn main() { println!("NEW_TARGET_SAVED"); }' })
  vim.cmd.RunFile()
  h.eq(1, vim.fn.filereadable(path))
  terminal_shows(terminal_windows()[1], "NEW_TARGET_SAVED", 30000)
end)

h.test(":RunFile runs the current workspace member", function()
  h.close_splits()
  open("Workspace/two/src/main.rs")
  vim.cmd.RunFile()
  terminal_shows(terminal_windows()[1], "MEMBER_two", 30000)
end)

h.test(":RunFile resolves relative files from a standalone script's folder", function()
  h.close_splits()
  write(project .. "/script folder/input.txt", { "SIBLING_INPUT" })
  open("script folder/read.lua", { 'print(assert(io.open("input.txt")):read("*a"))' })
  local cwd = vim.fn.getcwd()
  vim.cmd.RunFile()
  terminal_shows(terminal_windows()[1], "SIBLING_INPUT")
  h.eq(cwd, vim.fn.getcwd())
end)

--- Run the public command while collecting its user-facing feedback.
local function run_with_notifications()
  local messages = {}
  local notify = vim.notify
  ---@diagnostic disable-next-line: duplicate-set-field -- Replace Neovim's callback to capture feedback.
  vim.notify = function(msg)
    table.insert(messages, msg)
  end
  local ok, err = pcall(vim.cmd.RunFile)
  vim.notify = notify
  h.eq(true, ok, tostring(err))
  return messages
end

h.test("a Rust module reports that it is not runnable instead of choosing another binary", function()
  h.close_splits()
  open("Cargo/src/utils.rs")
  local messages = run_with_notifications()
  h.eq(1, #messages)
  h.eq(true, messages[1]:find("not a runnable Cargo binary or example", 1, true) ~= nil, messages[1])
  h.eq({}, terminal_windows())
end)

h.test("invalid Cargo manifests report discovery failure and run nothing", function()
  h.close_splits()
  write(project .. "/Broken/Cargo.toml", { "invalid TOML" })
  open("Broken/src/main.rs", { "fn main() {}" })
  local messages = run_with_notifications()
  h.eq(1, #messages)
  h.eq(true, messages[1]:find("Cannot resolve Cargo target:", 1, true) ~= nil, messages[1])
  h.eq({}, terminal_windows())
end)

h.test("Clippy failure prevents running the selected target", function()
  h.close_splits()
  open("Cargo/src/bin/lint-failure.rs", {
    "#[deny(clippy::eq_op)]",
    'fn main() { let _ = 1 == 1; println!("MUST_NOT_EXECUTE"); }',
  })
  local cmd = require("runner").run({ dry_run = true })
  local result = vim.system({ vim.o.shell, "-c", cmd }, { cwd = project .. "/Cargo", text = true }):wait(10000)
  h.eq(true, result.code ~= 0, "Clippy rejects the target")
  h.eq(true, result.stderr:find("equal expressions", 1, true) ~= nil, result.stderr)
  h.eq(false, result.stdout:find("MUST_NOT_EXECUTE", 1, true) ~= nil, "program never runs")
end)

h.test("an unsupported filetype reports no runner and runs nothing", function()
  h.close_splits()
  open("notes.md")
  local messages = run_with_notifications()
  h.eq({ "No runner for markdown" }, messages)
  h.eq({}, terminal_windows(), "no terminal opened")
  h.eq(nil, require("runner").run({ dry_run = true }), "dry run resolves nothing")
end)

h.test(":RunFile writes a new file that was never saved", function()
  h.close_splits()
  local path = project .. "/new.lua"
  vim.cmd.edit(vim.fn.fnameescape(path))
  vim.cmd.RunFile()
  h.eq(1, vim.fn.filereadable(path), "written before running")
end)

h.test("<leader>cx runs the file, and is LazyVim's only <leader>cx mapping", function()
  local lhs = vim.g.mapleader .. "cx"
  local maps = vim.tbl_filter(function(m)
    return vim.startswith(m.lhs, lhs)
  end, vim.api.nvim_get_keymap("n"))
  h.eq(1, #maps, "one global normal mapping under <leader>cx: " .. vim.inspect(maps))
  h.eq("Run File", maps[1].desc, "which-key description")

  h.close_splits()
  open("keyed.lua", { 'print("keyed")' })
  vim.api.nvim_feedkeys(lhs, "mx", false)
  local wins = terminal_windows()
  h.eq(1, #wins, "one terminal window")
  terminal_shows(wins[1], "keyed")
end)
