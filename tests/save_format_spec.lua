local h = require("harness")

for _, method in ipairs({ "write", "jk" }) do
  for _, enabled in ipairs({ true, false }) do
    for _, scope in ipairs({ "global", "buffer" }) do
      h.test(("%s saves with %s format %s"):format(method, scope, tostring(enabled)), function()
        h.open("lua")
        local path = vim.api.nvim_buf_get_name(0)
        if scope == "global" then
          vim.g.autoformat = enabled
          vim.b.autoformat = nil
        else
          vim.g.autoformat = not enabled
          vim.b.autoformat = enabled
        end
        local input = "local x={1,2}"
        if method == "jk" then
          h.feed("i" .. input .. "jk", "xt")
        else
          vim.api.nvim_buf_set_lines(0, 0, -1, false, { input })
          vim.cmd.write()
        end
        h.eq({ enabled and "local x = { 1, 2 }" or input }, vim.fn.readfile(path), "disk contents")
        h.eq(false, vim.bo.modified, "saved buffer")
      end)
    end
  end
end
