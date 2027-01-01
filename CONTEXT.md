# Neovim config

A personal LazyVim-based editor: LazyVim's defaults and extras, plus a transparent,
theme-driven look and a handful of VS Code habits carried over.

## Language

### Look

**Curated themes**:
The dark themes the theme picker offers: some built in, any others added by naming their plugin
(every dark theme it ships), and the **Mix**; the last one applied is restored at startup.
_Avoid_: Colorschemes (for the curated list), theme list

**Transparency**:
Panel and float backgrounds cleared so the terminal's glass shows through, whatever the theme, a
float's **Frame** included; also the **In-text blocks**, which keep only their colour.
_Avoid_: Glass, no-background

**Frame**:
A float's border, title, footer and prompt, with the prompt's icon (noice's cmdline icon): what
surrounds a float's text, shown in its colour only, even when a theme or plugin links it to a group
with a background.
_Avoid_: chrome, decoration, border items

**Float sweep**:
The test that opens every float the config shows after a fresh start, on every **Curated theme**,
and checks nothing it draws has a background but the accents that keep one (the selected item, the
cursor, search matches, scrollbar thumbs, confirm buttons, progress bars, the picker's window labels).
_Avoid_: float audit, popup test

**In-text blocks**:
Highlights drawn inside the text as a solid block: diagnostics at the end of a line, inlay hints, and
Markdown heading bars, inline code and code blocks.
_Avoid_: Chips (those are accents that keep their background)

**Baseline**:
What **Transparency** leaves solid on tokyonight-moon: the accents (folds, the colour column, the
quickfix line, the wildmenu, the completion scrollbar, float shadows), which every theme keeps solid too.
_Avoid_: Reference theme, default look

**Flash**:
A redraw showing a theme's solid background before **Transparency** clears it: at startup, or on a
switch or preview to the theme.
_Avoid_: flicker; not flash.nvim's jumps (Flash, the plugin, not this)

**Theme read**:
converge applying a theme for a moment to record its colours, for the **Mix** or to leave the light
**Added themes** out of the **Curated themes**. Nothing is saved or restyled meanwhile, and the
read that leaves out the light themes draws nothing.
_Avoid_: capture, probe

**Late plugin**:
A plugin loaded after the startup theme (lualine and noice at VeryLazy, the notifier on the first
notification, blink while Neovim is idle just after startup), which defines its highlights then and is restyled as it
loads, so a fresh start looks as applying the theme does.
_Avoid_: lazy plugin, deferred plugin

**Theme family**:
Curated themes that share one setup and one set of options this config knows: tokyonight (night,
storm, moon) and catppuccin (frappe, macchiato, mocha). Other Curated themes belong to no family.
_Avoid_: Colorscheme family, theme pack

**Mix**:
A Curated theme made from two others: the editor's UI from one, the code's colours from another, as
the config names them. Offered in the theme picker beside the rest.
_Avoid_: Converge (the plugin, not the concept), blend, hybrid, recipe (converge's word for its
settings, fine in code about them)

**Override**:
A single highlight group of the **Mix** taken from another theme or given its own colours, as the
config names it. What this config's own look sets (the **Tint**, **Transparency**, the **Mode
colours**, ...) wins over it.
_Avoid_: Tweak, customisation

**Added theme**:
A Curated theme from a plugin named in the config rather than built in; only the dark themes it
ships count.
_Avoid_: Extra theme (Extra italics are something else), installed theme

**Syntax type**:
A kind of code text the editor colours on its own: comments, keywords, strings, function names,
parameters, ...
_Avoid_: Token, scope, capture (fine in code comments about highlight names)

**Theme italics**:
Which **Syntax types** are drawn in italics, chosen in one picker with two sections: the options the
current **Theme family** offers, chosen separately for each family, then the **Extra italics**. The
line diagnostics and **Breadcrumbs** are italic whatever the theme, and aren't among them.
_Avoid_: Font style, italic toggles

**Extra italics**:
**Syntax types** this config makes italic after any theme loads (parameters, built-ins, decorators,
...), chosen once and shared by every theme. One the current **Theme family** already offers is
hidden, and left to the theme.
_Avoid_: Custom italics, italic overrides

**Tint**:
The colour faded over the theme's background that marks "where am I" lines: the cursor line, the explorer's line and the selected menu item.
_Avoid_: Cursorline colour, highlight

**Cursor line**:
The line under the cursor in a file's window, marked by the **Tint**; hidden while typing, and
switched off and on as a Toggle. Hidden, it leaves only its **Mode-coloured line number**. Menus
and panels keep their own selected line either way.
_Avoid_: Cursorline (the option), current-line highlight

**Mode colours**:
The theme's colours for normal, insert, visual, command, delete and copy, shared by the **Cursor
line** (which is hidden in insert), the **Mode-coloured line number** and the statusline's mode icon
(which shows a **Layer**'s icon and colour instead while one is active in Normal mode).

**Mode cursor**:
The text cursor, drawn in the current mode's **Mode colour** in every window, with its shape left
as it is; a **Layer** doesn't change it. Designed, not built yet (docs/mode-cursor-design.md).
_Avoid_: Cursor line, Cursor trail, Smoothcursor

**Mode-coloured line number**:
The cursor's line number, drawn in the current mode's **Mode colour**, whether or not the **Cursor
line** shows; on its own it has no **Tint** behind it.
_Avoid_: Modicator (the plugin that inspired it), CursorLineNr

**Line numbers**:
The numbers down the left of a file's window, absolute or relative; shown only in windows holding a
file, never on the **Dashboard**, terminals, help, the **Explorer** or other panels. Switching them off
and on, from anywhere, sets the choice for files and is remembered across sessions. Beside them, no
git or diagnostic icons unless switched on.
_Avoid_: Gutter, number column

**Icon set**:
The single collection of glyphs every part of the editor draws from: kinds, diagnostics, gutter signs, file statuses, and extra UI and misc glyphs.
_Avoid_: Icons file, symbols

**Reference highlights**:
Underlines on occurrences of the word under the cursor. Off at startup, toggled with `<leader>ux`. Press `gr` to list references.
_Avoid_: Links, word highlights, LSP references

**Rainbow brackets**:
Bracket pairs coloured by how deeply they nest, cycling the theme's yellow, purple and blue; `( )`,
`[ ]`, `{ }`, and `< >` only where they really are brackets (templates, generics, tags), never
`<<`, a comparison, or an `#include`'s angle brackets. Always on.
_Avoid_: Bracket pair colourisation, rainbow-delimiters (the plugin, not the concept)

**Block guide**:
The single dotted line drawn down the block the cursor is in (its bracket lines included), in a faint
shade of that block's **Rainbow brackets**, and animated in from the cursor except while typing. A block is
any indented body, braces or not; outer blocks show no guide. Only in code, never in prose or tool panels.
_Avoid_: Indent guides, scope

**Cursor trail**:
The animated trail the cursor leaves as it moves; off in Neovide, which animates its own cursor.

### Navigation

**Explorer**:
The file tree, under a single centred Files tab, shown in the Explorer position; its Git view opens on its own (<leader>ge).
_Avoid_: File tree, sidebar, neo-tree (the plugin, not the concept)

**Explorer position**:
Where the Explorer appears: floating in the centre (the default), or docked left or right.

**Buffer sticks**:
The column of short marks at the right edge, one per open file, marking the current, the alternate
and the unsaved ones in the theme's colours; the only open-files indicator, with no tabs along the top.
Terminals, help and other non-file buffers get no stick.
_Avoid_: Bufferline, tabs

**Buffer list**:
The **Buffer sticks** expanded into names with short labels; typing a label jumps to that file or
closes it, and the file under the selection is previewed in the current window as you move.
_Avoid_: Buffer picker (that's the fuzzy picker), jump list

**Column order**:
The order of the **Buffer sticks**, which previous/next file steps through: **Pinned** files first,
then the rest, newly opened files at the end; files can be moved up and down it. Kept with the session.

**Pinned**:
A file held at the top of the **Column order** and skipped by every bulk close (others, left, right,
unpinned). Closing it by choice closes it and drops the pin. No mark of its own.
_Avoid_: Sticky, locked

**Breadcrumbs**:
The path to the symbol under the cursor, in italics at the top of the window, and echoed in the
statusline in comment colour.
_Avoid_: Winbar, symbol path

**Dashboard**:
The start screen shown when Neovim opens with no file.
_Avoid_: Start page, splash

**Motion hints**:
The keys that reach each spot on the cursor line (w, b, e, ^, $, ...), drawn beneath it; hidden until toggled, for practising motions.
_Avoid_: Precognition (the plugin, not the concept)

**Habit tips**:
The better command for something just done the long way (`cw` after `dw` then `i`), shown in a small
float once the editor goes idle, with the Tip guide, Progress and Stats panels behind them. Motion hints
show the options before a move; Habit tips point at a habit after it. On unless quietened, which
silences the tips but keeps counting; never while a **Layer** is active.
_Avoid_: Suggestions (that's completion), hints (those are **Motion hints**), tobira (the plugin, not the concept)

**Animations**:
The editor's motion effects: the **Cursor trail**, smooth scrolling and window resizing, switched
off and on together and remembered across sessions; off until turned on, and left to the GUI in Neovide.
_Avoid_: Mini Animate (the plugin, not the concept)

**Cursor trail**:
The path the cursor is drawn along when it jumps to a far spot; one of the **Animations**. A
one-line step isn't a jump.
_Avoid_: Smoothcursor, smear

### Editing

**Autosave**:
Saving unsaved edits automatically when leaving Insert mode, switching files or losing focus. The file type's **Formatter list** runs when the format-on-save preference is on, in the background, so leaving Insert mode never waits. Git's commit message and rebase list are left out, so quitting without saving still cancels them.

**Format and save**:
An explicit request to run the file type's **Formatter list** over the entire file and save it, even when **Autosave** would skip formatting or the file has no new edits.

**Formatter list**:
The formatters a file type may run, in order, when a file of that type is saved: command-line tools, or one named language server. Nothing outside the list formats that file, by either **Autosave** or **Format and save**, and a file type with no list is saved unformatted.
_Avoid_: formatter chain, none-ls sources

**Completion menu**:
The active completion engine's list of suggestions while typing in Insert mode. Blink and nvim-cmp share the **Snippet toggle**.
_Avoid_: popup, autocomplete box, pum

**Menu keys**:
The Ctrl-h/j/k/l keys that drive an open **Completion menu** (dismiss, next, previous, accept) and move the cursor when none is open.

**Snippet suggestion**:
An entry in the **Completion menu** that inserts a template with jump points, shown with the Snippet icon; it comes from friendly-snippets or from a language server.
_Avoid_: snippet completion, template, abbreviation

**Snippet toggle**:
The saved switch that hides or shows **Snippet suggestions**: `<leader>uk`, or Ctrl-q while the **Completion menu** is open.
_Avoid_: snippet mode, snippets on/off

**Runner**:
Saves the current file and runs it in a reused bottom terminal.
_Avoid_: Code runner, executor

**Current file**:
The named buffer in the editor window where the **Runner** is invoked.
_Avoid_: Project default

**Cargo target**:
A runnable binary or executable example whose entry source file Cargo associates with the **Current file**.
_Avoid_: Any Rust file

**Clippy**:
The Rust linter: its warnings show in a Rust file after each save, and the **Runner** uses it to check the selected **Cargo target** before running it. A linter, so never part of a **Formatter list**.
_Avoid_: Clips

**Package folder**:
The folder containing the selected **Cargo target**'s package manifest, including for a workspace member.
_Avoid_: Workspace root (when referring to an individual member)

**Smart semicolon**:
A `;` typed mid-line lands at the end of the code, before any trailing comment; typing it again straight away puts it back where the cursor was.

**Tabout**:
Tab moves the cursor past the closer under it: a closing bracket (`)`, `]`, `}`, `>`), a quote, or one of `;` `:` `,` `.` `=` `-`.

**Layer**:
A named set of one-key actions laid over the usual keys until it's left (<esc> or q), when the
keys it covered come back exactly as they were; ? shows its keys, the statusline's mode icon becomes
its icon, and switching to another file leaves it. One at a time, and never remembered across sessions.
_Avoid_: Hydra, submode, mode (Vim's modes are something else)

**Git layer**:
The **Layer** for reviewing hunks (<leader>gH): it starts on the first hunk and shows the git signs
until it's left, whatever they're switched to otherwise.
_Avoid_: Hunk mode, review mode

### Tools

**Cheat sheet**:
The existing README-based float opened from the Dashboard.
_Avoid_: Bundled references

**Bundled references**:
Searchable general Vim, regex, character and plugin reference material.
_Avoid_: Personal cheat sheet

**Table preview**:
An opt-in tabular view of a CSV or TSV file.
_Avoid_: Database client

**Editing feedback**:
Short theme-aware highlights showing the affected text after editing operations.
_Avoid_: Persistent decoration

**Database client**:
The one database UI: connections, the Database drawer, and results that page, edit and export. SQL table and column completion in `.sql` files doesn't depend on it.
_Avoid_: DBUI, sqmeow, dadbod (the plugins, not the concept)

**Database drawer**:
The Database client's tree of connections and their schemas, docked on the left; opening it from the Database client's keys puts the cursor in it, and one key (<leader>0) jumps to it and back.
_Avoid_: sqmeow drawer, database explorer, Explorer (that's the file tree)

**Markdown preview**:
The current Markdown buffer rendered in a browser tab, updated as you type and scrolled with the cursor; one tab, which the newest Neovim to start it takes over.
_Avoid_: live preview, mdkite, markdown-preview (the plugins, not the concept)

**Live server**:
A local server for a file or folder (HTML, CSS, JS) that reloads the browser on save; started only on request.
_Avoid_: dev server, kitehost, live-server (the plugins, not the concept)

**Browser group**:
The <leader>v keys that show things in the browser: the **Markdown preview** and the **Live server**.
_Avoid_: kitehost keys, <leader>l (that's Lazy)

**Terminal manager**:
The one home for interactive shells: a float on <C-/> of named terminals beside the **Terminal list**,
looking like every other float. Its keys only ever **Hide** it. The **Runner** keeps its own bottom
terminal.
_Avoid_: floaterm (the plugin, not the concept), terminal pane

**Terminal list**:
The sidebar inside the **Terminal manager** listing each terminal by name: a adds one, e renames,
d deletes, a number switches.
_Avoid_: tabs, drawer

**Hide**:
Closing the **Terminal manager**'s windows while every terminal keeps running, to show again as it was.
_Avoid_: close (volt's close forgets the terminals), minimise

### Keys

**Ported key**:
A key brought over from the old AstroNvim `mappings.lua` into `lua/config/keymaps.lua`.
_Avoid_: new key, Astro key

**Clash**:
Two definitions of the same key in the same mode, where the one set later silently shadows the other.
_Avoid_: conflict, collision

**Prefix delay**:
The `timeoutlen` pause a key gains when it becomes the start of a longer mapping (`Y` waits once `YY` exists).
_Avoid_: lag, timeout
