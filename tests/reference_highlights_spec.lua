local h = require("harness")

local references = {
  "LspReferenceText",
  "LspReferenceRead",
  "LspReferenceWrite",
  "IlluminatedWordText",
  "IlluminatedWordRead",
  "IlluminatedWordWrite",
}

local function check_references()
  for _, name in ipairs(references) do
    h.eq({}, vim.api.nvim_get_hl(0, { name = name, link = false }), name)
  end
end

--- The underline each reference group has, keyed by group.
local function underlines()
  local found = {}
  for _, name in ipairs(references) do
    found[name] = vim.api.nvim_get_hl(0, { name = name, link = false }).underline == true
  end
  return found
end

--- Every reference group mapped to `value`.
local function all(value)
  local expected = {}
  for _, name in ipairs(references) do
    expected[name] = value
  end
  return expected
end

-- These two run first, while no file has been opened and Illuminate isn't loaded:
-- the Dashboard state, where <leader>ux used to be missing.
h.test("<leader>ux is mapped before any file opens", function()
  h.eq(nil, package.loaded.illuminate, "Illuminate not loaded yet")
  h.eq("Toggle Reference Highlights", vim.fn.maparg(vim.g.mapleader .. "ux", "n", false, true).desc, "<leader>ux")
end)

h.test("references shown before Illuminate loads stay underlined once it does, and hide again", function()
  h.feed(vim.g.mapleader .. "ux", "mx")
  h.eq(all(true), underlines(), "after <leader>ux on the Dashboard")
  h.open("lua")
  h.eq(true, package.loaded.illuminate ~= nil, "Illuminate loaded")
  -- The illuminate extra maps its own toggle on <leader>ux; lazy.nvim's LazyLoad,
  -- which maps this one back over it, comes on the next tick.
  h.eq(
    true,
    vim.wait(2000, function()
      return vim.fn.maparg(vim.g.mapleader .. "ux", "n", false, true).desc == "Toggle Reference Highlights"
    end),
    "<leader>ux after Illuminate loads: " .. tostring(vim.fn.maparg(vim.g.mapleader .. "ux", "n", false, true).desc)
  )
  h.eq(all(true), underlines(), "after Illuminate loads")
  h.feed(vim.g.mapleader .. "ux", "mx")
  check_references()
end)

h.test("opening a file keeps Illuminate's underline defaults off", function()
  h.open("lua")
  h.eq(true, package.loaded.illuminate ~= nil, "Illuminate loaded")
  check_references()
end)

h.test("<leader>ux shows references across theme changes and hides them again", function()
  h.eq(
    true,
    vim.wait(2000, function()
      return vim.fn.maparg(vim.g.mapleader .. "ux", "n", false, true).desc == "Toggle Reference Highlights"
    end),
    "reference toggle ready"
  )
  h.feed(vim.g.mapleader .. "ux", "mx")
  h.apply_theme("tokyonight-moon")
  for _, name in ipairs(references) do
    h.eq(true, vim.api.nvim_get_hl(0, { name = name, link = false }).underline, name)
  end
  h.feed(vim.g.mapleader .. "ux", "mx")
  check_references()
end)

for _, theme in ipairs(require("curated_themes").built_in) do
  h.test(theme .. ": references leave the text unstyled", function()
    h.apply_theme(theme)
    check_references()
  end)
end
