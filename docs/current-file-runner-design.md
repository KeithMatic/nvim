# Run the current editor file

The Runner saves the file in the current editor window and runs that file's runnable entry point in its reused bottom terminal. For Rust inside a Cargo project, it resolves the current source file to a Cargo binary or executable example, runs Clippy for that target, and then runs the same target. Standalone files run from their source folder; Cargo targets run from their package folder. This fixes the ambiguity produced by running `src/bin/a1.rs` in a project containing many binaries.

## Terms

These follow the glossary in `CONTEXT.md`.

- **Runner**: saves the current file and runs it in a reused bottom terminal. Avoid: Code runner, executor.
- **Current file**: the named buffer in the editor window where the Runner is invoked. Avoid: Project default.
- **Cargo target**: a runnable binary or executable example whose entry source file Cargo associates with the Current file. Avoid: Any Rust file.
- **Clippy**: the Rust linter the Runner uses to check the selected Cargo target before running it. Avoid: Clips.
- **Package folder**: the folder containing the selected Cargo target's package manifest, including for a workspace member. Avoid: Workspace root (when referring to an individual member).

## Why

The user asked to “review my code runner and make it run the current file that is currently open on the edit.” Pressing `<leader>cx` on `a1.rs` produced Cargo's error that it could not determine which binary to run. The screenshot showed a project with many binaries, including `a1` and `a2`. The old Runner found `Cargo.toml` but generated only `cargo run --manifest-path …`, discarding the current Rust file when choosing the program to execute.

The user also asked to ensure Rust uses “clips.” A follow-up question confirmed that this means running Clippy for the selected Cargo target before execution.

## Locked decisions

None. These are local, reversible Runner behavior choices; none met all three criteria of being hard to reverse, surprising without context, and a substantive trade-off.

## Routine choices

- **Q1 — Cargo execution:** select the Cargo binary or executable example corresponding to the current entry file. Use `rustc` only outside Cargo projects. This preserves package dependencies, edition, and build settings. Always compiling a Cargo file directly with `rustc` was rejected because it loses those settings. A module such as `src/utils.rs`, a library, a build script, or a test is not a runnable entry point for this command: explain that and ask the user to open a binary or example entry file, without guessing another target.
- **Q2 — Working directory:** run standalone files from their source folder and Cargo targets from their package folder. Keeping Neovim's working directory was rejected because it can differ from both locations and makes relative input paths depend on how the editor was opened. Apply this rule to every supported language and pass the directory to the terminal without changing the editor's directory.
- **Q3 — Clippy:** run `cargo clippy` with the selected target and manifest before `cargo run` with the same selection. Join them with `&&`, so a failed lint command prevents execution. Ordinary Clippy warnings retain Cargo's normal warning behavior; the Runner does not add `-D warnings`. The alternative that “clips” meant another tool was ruled out by the user's confirmation. Standalone Rust retains `rustc`; the confirmed Clippy choice applies to Cargo targets.
- Preserve the existing `<leader>cx` and `:RunFile` entry points, save-before-run behavior, reused bottom terminal, output retention, and focus in the editor.
- Save a new Rust entry file before resolving its target so Cargo can discover it. A dry run returns the generated command without saving or starting a terminal.
- Query `cargo metadata --no-deps --offline --format-version 1` and match the current file against target `src_path`. Use the returned target name and package manifest rather than inferring names from filenames or parsing TOML. This covers automatic binaries, `src/bin/name/main.rs`, explicitly named targets with custom source paths, executable examples, and workspace members. Limit metadata discovery to ten seconds and report discovery failures.
- Keep unsupported-file and unnamed-buffer feedback. A Cargo resolution failure must not silently fall back to another binary or to standalone compilation.

## Verified facts

- The original Rust branch in `lua/runner.lua` searched upward for a manifest and returned an unqualified Cargo run command. Other supported languages already used the current source path.
- A regression in `tests/runner_spec.lua`, with `src/bin/a1.rs` and `src/bin/a2.rs`, failed on the original implementation because its generated command lacked `--bin 'a1'`. The test command was `tests/run.sh tests/runner_spec.lua`.
- The user's activities manifest declares edition 2024 and multiple dependencies, so keeping Cargo's build context matters.
- Cargo's metadata describes target names, kinds, crate types, source entry paths, and package manifest paths. `--no-deps` avoids fetching dependencies. See the [Cargo metadata documentation](https://doc.rust-lang.org/cargo/commands/cargo-metadata.html).
- Snacks terminals accept an explicit working directory, allowing this change without changing Neovim's own directory.
- The test harness runs in the repository's `.tests/` sandbox and does not sync or clean the real plugin installation.

## Risks

- Cargo and its Clippy component must be installed for Cargo runs. A missing component or failed lint command is shown in the terminal and prevents execution. Dependency download/build failures remain Cargo's responsibility.
- Cargo source modules and library files cannot run independently through this command. An entry file still needs valid Rust program structure, including `fn main()` for binaries; target selection cannot repair source compilation errors.
- Programs that previously expected paths relative to Neovim's working directory will now resolve them relative to the selected source or package folder, as chosen in Q2.
- Target-specific required features retain Cargo's normal behavior. This design does not add a feature picker or invent feature flags.
- Metadata discovery is synchronous and bounded; a broken manifest or toolchain produces a resolution message instead of starting a program.

## Deferred

None. No interview question was deferred.

## Open threads

None. The meaning of “clips” was clarified as Clippy, and all three questions were answered before Finish.
