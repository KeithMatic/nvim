return {
  {
    "doctorfree/cheatsheet.nvim",
    cmd = { "Cheatsheet", "CheatsheetEdit" },
    keys = { { "<leader>s?", "<cmd>Cheatsheet<cr>", desc = "Search Bundled References" } },
    dependencies = {
      "nvim-telescope/telescope.nvim",
      "nvim-lua/plenary.nvim",
      "nvim-lua/popup.nvim",
    },
    opts = {},
  },
}
