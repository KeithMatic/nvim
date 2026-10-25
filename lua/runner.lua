-- Code runner (VS Code Code Runner parity). `:RunFile` saves the current file
-- and runs it with the command for its filetype, in one bottom split terminal
-- that each run reuses. Rust resolves the current Cargo target and lints it
-- before execution; other filetypes run directly. The terminal is Snacks'.
-- Standalone compiled binaries go to a temp file, never the project.
local M = {}

local q = vim.fn.shellescape

--- Run `file` with `interpreter`.
local function interpret(interpreter)
  return function(file)
    return interpreter .. " " .. q(file)
  end
end

--- Compile `file` with `compiler` to a temp binary, then run that binary.
local function compile_and_run(compiler, file)
  local out = q(vim.fn.tempname())
  return ("%s %s -o %s && %s"):format(compiler, q(file), out, out)
end

--- Ask Cargo which runnable target starts at `file`. Using metadata handles
--- custom target names/paths and workspace members without parsing TOML here.
local function rust(file)
  local manifest = vim.fs.find("Cargo.toml", { path = vim.fs.dirname(file), upward = true })[1]
  if not manifest then
    return compile_and_run("rustc", file)
  end
  if vim.fn.executable("cargo") == 0 then
    return nil, "Cargo is required to run files in a Cargo project"
  end
  local result = vim
    .system({
      "cargo",
      "metadata",
      "--no-deps",
      "--offline",
      "--format-version",
      "1",
      "--manifest-path",
      manifest,
    }, { text = true, cwd = vim.fs.dirname(manifest) })
    :wait(10000)
  if result.code ~= 0 then
    return nil, "Cannot resolve Cargo target: " .. vim.trim(result.stderr or "cargo metadata failed")
  end
  local ok, metadata = pcall(vim.json.decode, result.stdout)
  if not ok or type(metadata) ~= "table" or type(metadata.packages) ~= "table" then
    return nil, "Cannot resolve Cargo target: invalid cargo metadata output"
  end
  for _, package in ipairs(metadata.packages) do
    for _, target in ipairs(package.targets) do
      if vim.fn.resolve(target.src_path) == vim.fn.resolve(file) and vim.tbl_contains(target.crate_types, "bin") then
        local flag = vim.tbl_contains(target.kind, "bin") and "--bin"
          or vim.tbl_contains(target.kind, "example") and "--example"
        if flag then
          local args = (" --manifest-path %s %s %s"):format(q(package.manifest_path), flag, q(target.name))
          return "cargo clippy" .. args .. " && cargo run" .. args, nil, vim.fs.dirname(package.manifest_path)
        end
      end
    end
  end
  return nil, "This Rust file is not a runnable Cargo binary or example; open its entry file (main.rs or src/bin/*.rs)"
end

-- Per filetype, the shell command that runs `file`.
---@type table<string, fun(file: string): string?, string?, string?>
local runners = {
  python = interpret("python3"),
  go = interpret("go run"),
  javascript = interpret("node"),
  typescript = interpret("deno run"),
  lua = interpret("nvim -l"),
  rust = rust,
  c = function(file)
    return compile_and_run("clang", file)
  end,
  cpp = function(file)
    return compile_and_run("clang++", file)
  end,
}

-- The last run's terminal (a Snacks terminal, which LazyVim ships).
---@type snacks.win?
local term

--- Run `cmd` in a bottom split terminal that replaces the previous run's,
--- stopping it if it's still going. Focus stays where it was.
local function run_in_terminal(cmd, cwd)
  if term then
    term:close() -- also deletes the buffer, which stops its job
  end
  term = Snacks.terminal.open(cmd, {
    cwd = cwd,
    -- Not interactive: no insert mode, and the output stays after the program exits.
    interactive = false,
    win = { position = "bottom", height = 0.3, enter = false },
  })
  -- A terminal window only follows new output while its cursor is on the last line.
  vim.api.nvim_win_call(term.win, function()
    vim.cmd.normal({ "G", bang = true })
  end)
end

--- Save the current file and run it. With `dry_run`, only return the command
--- that would run. Returns nil when there is nothing to run.
---@param opts? {dry_run?: boolean}
---@return string?
function M.run(opts)
  local dry_run = opts and opts.dry_run
  local ft = vim.bo.filetype
  local runner = runners[ft]
  if not runner then
    if not dry_run then
      vim.notify("No runner for " .. (ft ~= "" and ft or "this buffer"), vim.log.levels.WARN)
    end
    return nil
  end
  local file = vim.api.nvim_buf_get_name(0)
  if file == "" then
    if not dry_run then
      vim.notify("Save the file before running it", vim.log.levels.WARN)
    end
    return nil
  end
  -- :update alone would skip a new file that was never written.
  -- Save before asking Cargo, so newly created targets appear in its metadata.
  if not dry_run and (vim.bo.modified or vim.fn.filereadable(file) == 0) then
    local ok, err = pcall(vim.cmd.write)
    if not ok then
      vim.notify("Not running: " .. err, vim.log.levels.ERROR)
      return nil
    end
  end
  local cmd, why, cwd = runner(file)
  if dry_run then
    return cmd
  end
  if not cmd then
    vim.notify(why, vim.log.levels.WARN)
    return nil
  end
  run_in_terminal(cmd, cwd or vim.fs.dirname(file))
  return cmd
end

function M.setup()
  vim.api.nvim_create_user_command("RunFile", function()
    M.run()
  end, { desc = "Save and run the current file" })
end

return M
