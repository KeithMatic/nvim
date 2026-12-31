local h = require("harness")

for _, ext in ipairs({ "csv", "tsv" }) do
  h.test(ext .. " preview keeps quoted fields together and preserves unsaved edits", function()
    h.open(ext)
    local source = vim.api.nvim_get_current_buf()
    local sep = ext == "csv" and "," or "\t"
    local lines = { "name" .. sep .. "note", "one" .. sep .. '"say ""hi""' .. sep .. "yes", 'again"' }
    vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
    vim.api.nvim_win_set_cursor(0, { 2, 1 })
    h.feed("\\tv", "mx")
    h.eq(false, vim.bo.modifiable, "read-only preview")
    local preview = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n")
    h.eq(true, preview:find('say "hi"' .. sep .. "yes↵again", 1, true) ~= nil, preview)
    h.feed("q", "mx")
    h.eq(source, vim.api.nvim_get_current_buf())
    h.eq({ 2, 1 }, vim.api.nvim_win_get_cursor(0))
    h.eq(lines, vim.api.nvim_buf_get_lines(0, 0, -1, false))
    h.eq(true, vim.bo.modified)
    h.eq({}, vim.fn.readfile(vim.api.nvim_buf_get_name(0)))
    vim.bo.modified = false
  end)
end

h.test("preview skips blank lines", function()
  h.open("csv")
  local source = vim.api.nvim_get_current_buf()
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { "a,b", "1,2", "", "3,4", "" })
  h.feed("\\tv", "mx")
  h.eq(true, vim.api.nvim_get_current_buf() ~= source, "preview opened")
  h.eq(true, table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n"):find("3") ~= nil, "row after the blank")
  h.feed("q", "mx")
  vim.bo.modified = false
end)

h.test("SQL is opt-in and a GROUP BY runs against the saved file", function()
  h.open("csv")
  local file = vim.api.nvim_buf_get_name(0)
  vim.fn.writefile({ "kind,price", "tea,2", "tea,5", "milk,1" }, file)
  vim.cmd.edit()
  h.eq(true, vim.bo.modifiable)
  h.eq(nil, package.loaded.csvsql)
  if not require("csvsql.duckdb").is_available() then
    return
  end
  h.feed("\\ts", "mx")
  h.eq("csvsql", vim.bo.filetype, vim.inspect(h.errors()))
  vim.cmd("CsvSql SELECT kind, sum(price) AS total FROM data GROUP BY kind")
  h.eq(
    true,
    vim.wait(5000, function()
      return vim.iter(vim.api.nvim_buf_get_lines(0, 0, -1, false)):any(function(line)
        return line:find("tea%s*│%s*7") ~= nil
      end)
    end),
    vim.inspect(vim.api.nvim_buf_get_lines(0, 0, -1, false))
  )
  h.eq(false, vim.bo.modifiable)
  vim.cmd.CsvSqlClose()
  h.eq(file, vim.api.nvim_buf_get_name(0))
end)

h.test("another CSV opens as raw text even after the SQL viewer has loaded", function()
  local file = vim.fn.tempname() .. " with spaces.csv"
  vim.fn.writefile({ "id,title", "1,hello" }, file)
  vim.cmd.edit(vim.fn.fnameescape(file))
  local source = vim.api.nvim_get_current_buf()
  h.eq(true, vim.bo.modifiable)
  if not require("csvsql.duckdb").is_available() then
    return
  end
  h.feed("\\ts", "mx")
  h.eq("csvsql", vim.bo.filetype, vim.inspect(h.errors()))
  vim.cmd.CsvSqlClose()
  h.eq(source, vim.api.nvim_get_current_buf())
  h.eq({}, h.errors())
end)
