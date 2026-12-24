local function run(action)
  if vim.fn.expand("%:t") ~= "Brewfile" or vim.bo.buftype ~= "" then
    return
  end
  local package = require("brewfile.util").extract_package(vim.api.nvim_get_current_line())
  if
    not package
    or (package.type ~= "brew" and package.type ~= "cask")
    or not package.name:match("^[%w][%w_@+./-]*$")
  then
    return vim.notify("Select a formula or cask declaration", vim.log.levels.WARN)
  end
  if action == "uninstall" and vim.fn.confirm("Uninstall " .. package.name .. "?", "&Yes\n&No", 2) ~= 1 then
    return
  end
  if vim.fn.executable("brew") == 0 then
    return vim.notify("Homebrew is missing from PATH", vim.log.levels.WARN)
  end
  local args = { "brew", action }
  if package.type == "cask" then
    table.insert(args, "--cask")
  end
  table.insert(args, package.name)
  vim.system(args, { text = true }, function(result)
    vim.schedule(function()
      if result.code == 0 then
        vim.notify(table.concat(args, " ") .. " completed")
      else
        vim.notify(result.stderr or "Homebrew failed", vim.log.levels.ERROR)
      end
    end)
  end)
end

return {
  {
    "piersolenski/brewfile.nvim",
    lazy = true,
    init = function()
      vim.api.nvim_create_autocmd({ "BufReadPost", "BufNewFile" }, {
        pattern = "Brewfile",
        callback = function(ev)
          local keys = {}
          for key, action in pairs({ i = "Install", u = "Upgrade", d = "Uninstall" }) do
            local cmd = "Brewfile" .. action
            vim.api.nvim_buf_create_user_command(ev.buf, cmd, function()
              run(action:lower())
            end, { desc = action .. " Homebrew Package" })
            keys[key] = { act = "<cmd>" .. cmd .. "<cr>", desc = action .. " Homebrew Package" }
          end
          require("caskey").setup({ mode = "n", buffer = ev.buf, ["<localleader>b"] = keys })
        end,
      })
    end,
    config = function()
      -- Use the package parser only. Upstream global commands interpolate shell strings.
      for _, name in ipairs({ "Install", "Upgrade", "Uninstall", "ForceUninstall", "OpenHomepage", "Info", "Dump" }) do
        vim.api.nvim_del_user_command("Brewfile" .. name)
      end
      require("brewfile").setup({ dump_on_change = false })
    end,
  },
}
