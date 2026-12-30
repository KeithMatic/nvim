local h = require("harness")

h.test("the README cheat sheet has no duplicate global mapping", function()
  h.eq("", vim.fn.maparg(vim.g.mapleader .. "sK", "n"), "removed global mapping")
end)
