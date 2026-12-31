-- Use the standard CSV reader for whole records: the upstream line parser drops
-- escaped quotes and splits quoted newlines. Read the buffer, including edits.
local function preview()
  local ext = vim.fn.expand("%:e"):lower()
  if ext ~= "csv" and ext ~= "tsv" then
    return vim.notify("Open a CSV or TSV file first", vim.log.levels.WARN)
  end
  if vim.fn.executable("python3") == 0 then
    return vim.notify("Table preview requires Python 3", vim.log.levels.WARN)
  end
  local result = vim
    .system({
      "python3",
      "-I",
      "-c",
      [[
import csv, json, sys
records = csv.reader(sys.stdin, delimiter=sys.argv[1], strict=True)
reader = ([cell.replace("\n", "↵") for cell in row] for row in records if row)
headers = next(reader, [])
if not headers or len(set(headers)) != len(headers):
    sys.exit("Expected a header with unique column names")
rows = []
for number, row in enumerate(reader, 2):
    if len(row) != len(headers):
        sys.exit(f"Unexpected column count in record {number}")
    rows.append(dict(zip(headers, row)))
print(json.dumps([headers, rows]))
]],
      ext == "csv" and "," or "\t",
    }, {
      stdin = vim.api.nvim_buf_get_lines(0, 0, -1, false),
      text = true,
    })
    :wait(5000)
  if result.code ~= 0 then
    return vim.notify(result.stderr or "Table preview failed", vim.log.levels.WARN)
  end
  local headers, rows = unpack(vim.json.decode(result.stdout))
  if #rows == 0 then
    return vim.notify("No data rows", vim.log.levels.INFO)
  end
  local viewer = require("data-viewer.module")
  local lines = viewer.format_lines(headers, rows, viewer.get_max_width(headers, rows))
  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = "wipe"
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  vim.api.nvim_buf_create_user_command(buf, "DataViewerClose", "close", {})
  vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = buf, desc = "Close Table Preview" })
  -- Entering this float must not trigger BufLeave autosave of the source.
  local ignored = vim.o.eventignore
  vim.opt.eventignore:append("BufLeave")
  local ok, err = pcall(viewer.open_win, { buf })
  vim.o.eventignore = ignored
  if not ok then
    vim.api.nvim_buf_delete(buf, { force = true })
    error(err)
  end
end

return {
  {
    "VidocqH/data-viewer.nvim",
    cmd = "DataViewer",
    dependencies = { "nvim-lua/plenary.nvim" },
    config = function()
      vim.api.nvim_create_user_command("DataViewer", preview, { desc = "Preview Current Table" })
    end,
  },
  {
    "ga2631/csvsql.nvim",
    cmd = { "CsvSqlOpen", "CsvSql", "CsvSqlInstall", "CsvSqlEditor", "CsvSqlToggle", "CsvSqlSummarize" },
    opts = { auto_enable = false, live_watch = false, truncate = false },
  },
  {
    "Nexmean/caskey.nvim",
    opts = {
      mode = "n",
      ["<localleader>t"] = {
        when = { event = { "BufReadPost", "BufNewFile" }, pattern = { "*.csv", "*.tsv" } },
        v = { act = "<cmd>DataViewer<cr>", desc = "View Table" },
        s = { act = "<cmd>CsvSqlOpen %<cr>", desc = "Open SQL Table" },
      },
    },
  },
}
