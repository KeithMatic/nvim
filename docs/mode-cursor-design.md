# Mode cursor: a cursor that follows the theme and the mode

The text cursor takes the current mode's Mode colour, as the line number and the statusline's mode
icon do: in every Vim mode and every window, with today's shapes. modes.nvim already colours it in
some modes, so the work is to fill the gaps (Normal, the command line, Terminal, Replace, and windows
that don't show a file) and to fix a fault that gives the Mix the plugin's stock colours instead of
the theme's. Nothing here is built yet.

## Terms

These follow the glossary in `CONTEXT.md`.

- **Mode colours**: the theme's colours for normal, insert, visual, command, delete and copy.
  _Avoid_: modes palette
- **Mode cursor**: the text cursor, drawn in the current mode's Mode colour. _Avoid_: Cursor line,
  Cursor trail, Smoothcursor
- **Mix**: the Curated theme with the editor's UI from one theme and the code's colours from another;
  at the time of writing tokyonight-moon and onedark. _Avoid_: converge (its plugin)
- **Layer**: one-key actions laid over the usual keys until it's left. _Avoid_: mode

## Why

In the owner's words: "I want to make my cursor match my colourscheme and just like the changes with
the line numbers and mode, the cursor should change too."

## Target

Colours are the Mode colours `lua/theme.lua` computes for the theme. The examples are
tokyonight-moon's, which the Mix takes its Mode colours from.

| Mode | Mode colour | Example | Shape (unchanged) | Sent today on the Mix |
| --- | --- | --- | --- | --- |
| Normal | normal | `#82aaff` | block | `#c8d3f5`, the theme's cursor colour |
| Insert | insert | `#c3e88d` | thin bar | `#78ccc5`, stock |
| Visual, Select | visual | `#c099ff` | block | `#9745be`, stock (Visual) |
| `d` or `c` waiting for a motion | delete | `#ff757f` | underline | `#c75c6a`, stock |
| `y` waiting for a motion | copy | the theme's | underline | `#f5c359`, stock |
| Replace | delete | `#ff757f` | underline | `#245361`, stock |
| Command line | command | `#ffc777` | block | `#c8d3f5` |
| Terminal | insert | `#c3e88d` | as today | the Normal cursor's colour |

## Locked decisions

None. No decision here is hard to reverse, so all six are routine choices.

## Routine choices

- **Normal takes the normal Mode colour** (Q1), matching the line number and mode icon. Rejected: the
  theme's own cursor colour, which would disagree with them. Cost: blue stands out less from blue
  code than near-white does.
- **The command line, Terminal and Replace get a colour too** (Q2): command, insert and delete, the
  same choices the statusline's mode icon makes. Rejected: leaving out Terminal, or all three.
- **The line number's colours on the Mix are fixed with the cursor's** (Q3), at their shared cause, so
  the cursor, line number and cursor line all follow the theme. Rejected: correcting the cursor only,
  which would put a green cursor beside a teal line number.
- **The Mode cursor applies in every window** (Q4): files, the picker's search box, the Explorer, help
  and terminals. The Dashboard still hides its cursor. Rejected: file windows only.
- **Shapes stay as they are** (Q5). Rejected: a block in every mode, which loses the shape's own hint
  of the mode; and thicker bars, which a terminal can't be asked for.
- **A Layer doesn't change the cursor** (Q6): it stays in the Normal colour, like the line number. The
  statusline's mode icon already shows the Layer. Rejected: taking the Layer's colour.

## Verified facts

Found by running this config in the test sandbox and recording what Neovim sends the terminal
(`OSC 12` sets the cursor's colour).

- modes.nvim's `set_cursor` is on by default, and this config doesn't turn it off. It appends
  `a:Cursor` to `'guicursor'` and links `Cursor` to a group per mode, and Neovim then sends the new
  colour. So colouring the cursor by mode already works from end to end.
- On the Mix, with the owner's saved theme, `ModesInsert` ends as `#c3e88d`, but
  `ModesInsertCursor` and `ModesInsertCursorLineNr` stay at the stock `#78ccc5`, both at startup and
  after the theme is applied again.
- modes.nvim defines those groups with `:highlight default`, which never replaces a group that is
  already set.
- On nord, the Normal cursor is `#524f67`, modes.nvim's fallback: nord's `Cursor` is reversed video
  with no background for the plugin to read.
- `#245361` for Replace is stock on every theme: `lua/theme.lua` sets no `ModesReplace`.
- modes.nvim has no colour for the command line or Terminal mode.

Read from the code, not run:

- The stock colours most likely survive because converge.nvim's stored copy of a theme includes
  modes.nvim's groups and puts them back when the Mix is applied. The groups already hold stock
  colours when the Mix's `ColorScheme` event fires, which fits. Confirm this before fixing it.
- modes.nvim ignores windows that don't show a listed file, and removes `a:Cursor` on `WinLeave`.
  There the cursor should fall back to the terminal's own (WezTerm's tokyonight_moon: `#c8d3f5`).

## Building it

- Fix the stale groups first. It's a fault of its own, and it decides whether modes.nvim can be relied
  on for the modes it does cover. Test that on the Mix every `Modes*Cursor` and `Modes*CursorLineNr`
  group matches `theme.mode_color()`, after startup and after changing theme twice.
- Then one place should own the cursor's colour. Since every window is included and modes.nvim skips
  many, the simplest is a small module that sets it on `ModeChanged`, with modes.nvim's `set_cursor`
  off, so the two don't compete. It needs the same mode-to-colour choice as `lua/statusline.lua`
  (`modes` and `operator_colours`): share that rather than copy it.
- Keep `'guicursor'`'s shapes, and add only the highlight group.
- `lua/dashboard.lua` saves, replaces and restores `'guicursor'` to hide the cursor. The Mode cursor
  must not bring it back while the Dashboard is current.
- On the Mix, `theme.owner()` should report `Cursor` as set by the Mode cursor, so an override of it in
  `lua/config/themes.lua` gets the usual startup warning.
- Update the README's Mode colours entry and `CONTEXT.md` in the same change.

## Risks

- **Line number colours change on the Mix.** That is intended, but it will be noticeable.
- **Programs inside a terminal may set their own cursor colour**, and could compete with the Terminal
  mode colour.
- **Redraws.** This config removed a forced redraw on `<Esc>` to stay responsive; setting a highlight on
  every mode change must not bring that cost back. `tests/responsiveness_spec.lua` guards it.
- **Cursor left behind.** Neovim can leave the terminal with the last cursor colour
  (neovim#21018), which `lua/dashboard.lua` already works around. Check the colour after quitting.
- **Headless tests see groups, not the terminal.** Check the codes really sent in each mode through a
  pseudo-terminal at least once.

## Deferred

Nothing.

## Open threads

None.
