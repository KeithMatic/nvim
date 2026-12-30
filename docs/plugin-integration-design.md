# Neovim plugin integration

Trial four new plugins for reference search, Brewfile management, CSV/TSV inspection and editing feedback. Keep Conform and audit the keymap layout before remapping existing actions. Include the two previously deferred plugins for opt-in SQL and buffer-local key groups.

## Terms

These follow the glossary in `CONTEXT.md`.

- **Cheat sheet**: the existing README-based float opened from the Dashboard. Avoid: bundled references.
- **Bundled references**: searchable general Vim, regex, character and plugin reference material. Avoid: personal cheat sheet.
- **Table preview**: an opt-in tabular view of a CSV or TSV file. Avoid: database client.
- **Editing feedback**: short theme-aware highlights showing the affected text after editing operations. Avoid: persistent decoration.

## Why

The user wants to review seven candidate plugins and integrate the ones that improve the config. They want keymaps that are easier to remember, shorter and more precisely grouped. They also want formatting when saving normally and through `jk`.

## Locked decisions

### Keymap redesign

Audit the current actions, including LazyVim defaults and custom mappings, and propose a shorter, consistent set of groups before changing existing bindings. Identify duplicates, conflicting meanings, awkward prefixes and related actions. Preserve familiar editing behavior where possible. Update Which-key descriptions, README tables and tests with any approved changes.

Rejected: merely changing descriptions leaves the underlying recall problem. Trialing caskey as part of the redesign adds a mapping framework before establishing whether it solves a concrete problem. Migrating all mappings has a larger compatibility and documentation cost. Use caskey for the new buffer-local groups only.

## Routine choices

- Add [cheatsheet.nvim](https://github.com/doctorfree/cheatsheet.nvim) for bundled references while keeping the existing README float and Dashboard entry. Expose its command and one unused Search-group mapping. Check Telescope dependencies and existing live keybindings.
- Add [data-viewer.nvim](https://github.com/VidocqH/data-viewer.nvim) as an opt-in table preview for CSV and TSV. Raw editing remains the default. Verify opening and closing the preview preserves the source and editing state. Use existing Plenary dependency.
- Add [brewfile.nvim](https://github.com/piersolenski/brewfile.nvim) for explicit package actions scoped to Brewfile buffers. Verify install, upgrade and uninstall targets against mocked Homebrew commands. No automatic package changes.
- Add [undo-glow.nvim](https://github.com/y3owk1n/undo-glow.nvim) for undo, redo, yank and paste. Use short theme-aware highlights. Preserve native editing behavior including counts, registers, dot repeat, existing redo mapping and yank feedback semantics.
- Keep [conform.nvim](https://github.com/stevearc/conform.nvim) through LazyVim and the existing language configuration. Verify formatting reaches disk on normal writes and explicit `jk` saves. Ordinary writes and autosaves honor global and buffer-local formatting preferences. The follow-up decision makes lowercase `jk` an explicit format and save, even with formatting disabled or a snippet active. Fix the shared write path if a regression is reproduced.
- Keep native mapping APIs and existing LazyVim plugin `keys` specifications pending the keymap audit.

## Verified facts

- `lua/cheat_sheet.lua`, `lua/dashboard.lua` and `lua/config/keymaps.lua` already expose the README-based cheat sheet, with tests in `tests/cheat_sheet_spec.lua`.
- `lua/plugins/languages.lua` already configures Conform; language integration tests cover formatting across supported filetypes.
- `lua/config/keymaps.lua` maps lowercase `jk` to request formatting on leaving Insert mode. Native Insert mappings use the 300 ms mapping timeout and avoid a stale first key carrying into another edit. Escape uses ordinary autosave; `jj` is not mapped. `lua/plugins/editing.lua` handles command-line cancellation.
- `lua/persistent_toggles.lua` restores LazyVim formatting preferences globally and per buffer.
- Upstream cheatsheet documentation describes a Telescope reference picker. Data Viewer documents CSV, TSV and optional SQLite support. Brewfile documents explicit Homebrew package commands. Undo Glow describes operation-specific animations. Caskey provides declarative nested key mapping tables and Which-key integration.
- `csvsql.nvim` was unavailable through direct web retrieval. The [mirrored documentation](https://neovimcraft.com/plugin/ga2631/csvsql.nvim/) describes DuckDB-powered read-only CSV/TSV viewing, SQL querying and live reload. Its example installs DuckDB and automatically intercepts CSV/TSV opening.

## Risks

- Brewfile actions can modify system packages. Test using a fake executable and keep actions explicit.
- CSV preview must preserve source contents, including quoted fields and delimiters. Test representative files.
- Editing feedback can interfere with mapping count, register, undo or repeat behavior. Run focused tests and check highlight cleanup across themes.
- Telescope increases the picker dependency footprint. Load references only when needed.
- Plugins can introduce mapping conflicts and theme backgrounds. Verify against the existing config, update the README, and use isolated tests under `tests/run.sh`. Preserve the user's existing lockfile modifications.
- Verify actual save formatting in a supported filetype with Conform ready, both with formatting enabled and disabled. Do not assume autosave produces formatted disk contents solely from its implementation.

## Follow-up implementation

The follow-up request includes all five deferred plugins. The December findings below describe the upstream versions before these adaptations.

- Data Viewer supplies the table layout and float. Python 3's standard CSV reader handles complete records from memory. Opening the preview skips BufLeave autosave and closing it wipes only the scratch buffer.
- csvsql opens on request with automatic rendering and file watching off. DuckDB CLI was verified in the isolated test environment using a grouped query. Installation in a regular session is explicit.
- Caskey groups the new local-leader keys for related table and Brewfile operations. File patterns restrict where the groups appear. The existing layout stays native, pending approval of the proposals below.
- Brewfile supplies the declaration parser. Buffer-local commands validate formula and cask names, pass a separate argument vector to Homebrew and confirm uninstall. The integration removes upstream global commands and disables automatic dumps.
- Undo Glow draws the change marks after counted native undo and redo. Yank and put use native operator events with theme-linked groups, retaining Yanky's register, history and repeat behavior. Older Neovim builds use Yanky's put feedback.

## December implementation review

- Bundled references are implemented on `<leader>s?` and `:Cheatsheet`. The dependencies load on demand, and Snacks remains the default picker. The README float opens from the Dashboard; `<leader>sK` was retired.
- Autosave reproduced a formatting failure on `jk`: the non-nested InsertLeave autocmd suppressed LazyVim's BufWritePre hook. The shared autosave autocmds now allow nested write hooks. The follow-up tests distinguish explicit `jk` from ordinary autosave and check the contents on disk.
- Data Viewer (`40ddf37`) parses a quoted comma correctly but strips escaped double quotes (`"say ""hi"""` becomes `say hi`) and reads multiline quoted fields as separate rows. Its preview can misrepresent CSV and TSV data. Opening and closing both previews preserved the source contents, cursor position and modified flag. Use a record-aware reader for preview.
- Brewfile (`7eaef5d`) constructs shell commands by interpolating package names using Lua `%q`. A package name containing `$(...)` reaches the shell inside double quotes, which permit command substitution. Its default automatic dump also rewrites the Brewfile. Use direct arguments and buffer-local actions. A fake `brew` executable received the expected install, upgrade and uninstall arguments for a cask. No real package operation was run.
- Undo Glow (`1445644`): the upstream undo mapping invokes `:undo` without the supplied count. With three distinct undo entries, `2u` removes one entry rather than two. The upstream integration example replaces existing Yanky mappings and would need regression tests for those mappings. Keep native counts and the Yanky mappings.

## Keymap audit and proposal

The live normal-mode leader inventory was collected in the test sandbox after opening a Lua file. The existing leader groups already have familiar mnemonic roots. Start with these consolidations and retain the root/cwd case convention. Confirm each removal before editing maps.

| Area | Existing overlap or recall problem | Proposed keys |
| --- | --- | --- |
| File search | `<leader><Space>` and `ff` find root files | Keep `<leader><Space>` for fast access and `ff`/`fF` for the root/cwd pair. |
| Buffers | `,`, `fb`, `fB`, `bb`, and backtick distribute buffer actions | Keep `,` for the open buffer picker and backtick for switching. Move the all-buffers picker to `bB`; retire `fb`/`fB` and `bb`. |
| Explorer | `e`/`E` duplicate `fe`/`fE`; `o` reveals the current file | Keep `e`/`E` and `o`; bind `e`/`E` directly to their actions before retiring `fe`/`fE`, since they currently remap through those longer keys. |
| Code navigation | `ko` opens Lspsaga outline, `cs` opens Aerial, `kr` opens Lspsaga rename, `cr` opens inc-rename after LSP attaches, and `kb` toggles breadcrumbs | Superseded: Lspsaga is removed. `cr` stays inc-rename, `cs` stays Aerial, and breadcrumb visibility moved to `uB`. `co` is already Organize Imports and `cR` is Rename File or Rust-specific. The empty `<leader>k` navigation group is dropped. |
| Motion and visibility | `uZ` and `wm` both zoom. `un` hides Snacks notifications while `snd` dismisses Noice messages. | Keep `wm`; retire `uZ`. Keep both dismissal actions unless their behavior is deliberately consolidated. |
| Diagnostics | `sd`/`sD`, `xx`/`xX`, and `cd` overlap in topic but have different interfaces | Keep Search for pickers, Diagnostics for persistent lists, and Code for the current line. |
| Search and references | `sk`, `sh`, and `s?` all provide discovery | Keep them adjacent in Search. `?` continues to show buffer key hints. |
| Terminals | `ft`/`fT` describe location well, but are hidden in Files | Keep `<C-/>` for the Terminal manager and the existing location pair. |
| GitHub | `g` has Git and GitHub pickers; `G` has review and thread operations | Keep the two groups; third-level keys in `G` remain appropriate for review actions. |

Next step: review the proposed removals and the breadcrumb toggle location. Inventory filetype-specific mappings before changing any affected group.
