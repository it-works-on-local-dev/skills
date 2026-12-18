# Cleaning up what `bd init` writes

Read this from Step 1 when check-env.sh's `bd init` lines name any of bd's content, or from Step 5 when they do on its second look. It says how to find bd's content, what the cleanup proposes, and how Step 5 shows, saves and reports it. Its section *Pinning Dolt auto-push off* is read on its own when check-env.sh's `bd auto-push off` line fails or reads `unknown`.

## Finding bd's content

`bd init` writes its own agent instructions, which repeat the Beads guidance up to four times and clash with the iwol skills: they make `bd` the tracker for every task and say not to use TodoWrite, TaskCreate or `MEMORY.md` files, where the iwol skills use beads only for waves. It also adds Codex and Cursor files, and git hooks. Find its content by the markers and wording below, never by a file's name alone, and treat everything else in these files as the repository's own, to keep as it is:

- **`AGENTS.md`:** bd's leading `# Agent Instructions` section, which says the project uses **bd** and to run `bd prime`, followed by an architecture blockquote and its `## Quick Reference` and `## Non-Interactive Shell Commands` sections; the block from `<!-- BEGIN BEADS INTEGRATION` to `<!-- END BEADS INTEGRATION -->`; and the block from `<!-- BEGIN BEADS CODEX SETUP` to `<!-- END BEADS CODEX SETUP -->`. The cleanup replaces all of bd's parts with the *Beads section* below, keeping the repository's own sections, and its own text under the `# Agent Instructions` heading, where they are. When nothing of the repository's own is left, the file is a `# Agent Instructions` heading over the section.
- **`CLAUDE.md`:** a `# Project Instructions for AI Agents` heading over the same `BEADS INTEGRATION` block, with `Build & Test`, `Architecture Overview` and `Conventions & Patterns` placeholders that still hold only bd's placeholder text. When that's all the file holds, the cleanup removes it. When it also has the repository's own content, remove only the block, and bd's placeholders that are still empty.
- **`.agents/skills/beads/SKILL.md`, `.agents/skills/beads/agents/openai.yaml`, `.codex/config.toml`, `.codex/hooks.json`, `.cursor/hooks.json` and `.cursor/rules/beads.mdc`:** bd's Beads skill, rules and hooks for Codex and Cursor. Remove each one that holds only bd's content: a skill or rule about `bd` alone, a hooks file whose only hooks run `bd`, a `config.toml` with only what bd set. One that also holds the repository's own settings stays; list bd's entries in it in the report for the user to remove.
- **`.claude/settings.json`:** a hook entry whose command runs `bd prime`, such as `bd prime --hook-json`, under `hooks.SessionStart`. The cleanup removes that entry, then the `SessionStart` list and the `hooks` key if they're left empty, and keeps every other key, hook and plugin entry as it is. Fold it into the settings change Step 1's *Plugin settings* item proposes, so Step 5 shows one file.
- **`.beads/hooks/` and `core.hooksPath`:** bd's git hook shims `post-checkout`, `post-merge`, `pre-commit`, `pre-push` and `prepare-commit-msg`, each running `bd hooks run <hook>` between `# --- BEGIN BEADS INTEGRATION` and `# --- END BEADS INTEGRATION` markers, and the `core.hooksPath` that `bd init` points at that folder, as an absolute path into the main checkout. No repository keeps them, because the setting sits in the `.git/config` that the main checkout and every worktree share, and the JSONL export the pre-commit hook writes is git-ignored in every repository anyway. The cleanup removes the hook files that hold only bd's shim, with `git rm -r -- .beads/hooks` when that's every file in the folder, and unsets each `core.hooksPath` that check-env.sh's `bd init` lines name: `git config --unset core.hooksPath` for the shared `.git/config`, and `git config --file <path> --unset core.hooksPath` for a checkout's own `config.worktree`, where a worktree can hold a copy of its own. When you show it, say plainly that the shared `.git/config` belongs to every worktree of the repository, so unsetting it stops bd's hooks in all of them at once. check-env.sh names a hook file, or a `core.hooksPath` pointing at the folder, as bd's only while a hook there carries bd's `BEGIN BEADS INTEGRATION` marker. A tracked hook deleted from the working tree but not staged, as `bd hooks uninstall` leaves it, is judged by its committed copy, and `git rm` stages its removal. A `core.hooksPath` pointing at a `.beads/hooks` that is missing or empty is bd's leftover too: it runs no hook, and keeps git from running any in `.git/hooks/`. When the folder has hook files and none carries the marker, as after an earlier cleanup kept the setting and removed only bd's section, the folder and the `core.hooksPath` pointing at it are the repository's own: leave them, and propose nothing. A hook file with lines of the repository's own stays, whether it also has bd's section or, listed on check-env.sh's `beads hooks` line, no bd markers at all, and it changes the proposal: `core.hooksPath` is the only reason git runs anything in `.beads/hooks/`, so unsetting it stops those lines too, in every checkout that reads that config. Don't unset it as a matter of course then. Show which files keep the repository's own lines, say plainly that unsetting stops them, and ask the user to choose: keep the setting, removing only bd's files and bd's marked section from each mixed file, or unset it anyway. A `core.hooksPath` that points at any other folder, which check-env.sh lists on its own `core.hooksPath` line, is the user's own: leave the setting and that folder alone. Don't use `bd hooks uninstall` for any of this: it deletes bd's shims with a plain delete from whatever folder `core.hooksPath` names, a folder of the user's own included, where the cleanup should leave that folder alone and remove tracked files with `git rm`.
- **`.gitignore`:** bd's `# Beads / Dolt files (added by bd init)` block is useful. Keep it, and propose nothing about it.

An `AGENTS.md` that already has a `## Beads` section, from an earlier cleanup, keeps it where it is: the cleanup removes bd's parts around it without adding a second one, and proposes only where the section differs in substance from the one below, as on any re-check. That's the usual case on a fresh clone of a repository already set up, where `bd init` runs again because the database isn't committed and adds its blocks back.

## Showing, saving and reporting it

Step 5 shows `AGENTS.md` as it would read, the block removed from a `CLAUDE.md` that keeps the repository's own content, and each file that goes, naming what bd wrote in it and how it's removed.

On the user's yes, remove a file git tracks, unchanged since the last commit (`git ls-files --error-unmatch -- <path>` succeeds and `git status --short -- <path>` prints nothing), with `git rm`, never a plain delete, so it can be restored until the removal is committed. A tracked file already deleted from the working tree but not staged (`git status --short -- <path>` prints ` D`), such as a hook `bd hooks uninstall` removed, is one git can restore too: stage its removal with plain `git rm -- <path>`, and give `git restore --staged --worktree -- <path>` as the way back. Git can't restore any other file bd wrote, such as one `bd init` just wrote and nobody has committed, one only staged, or one git ignores (`git status` prints nothing for an ignored file either, which is why the tracked check comes first): `git rm` fails on a file not in the index and needs `-f` for a staged one. For each of those, show what's in it, say git can't restore it, and on that yes delete it (`git rm -f -- <path>` when it's in the index, otherwise a plain `rm -- <path>`).

Unset a `core.hooksPath` only on the same yes, and give the command that puts it back (`git config core.hooksPath <the old value>`, with the same `--file` for a `config.worktree`), since git keeps no copy of a config value.

In the report, say what was replaced, removed or left as it was, and list bd's entries left in a file that also holds the repository's own settings. For the git hooks, say whether the hook files were removed and each `core.hooksPath` unset or left as it was, which the user chose when a kept file has the repository's own lines, and name any `core.hooksPath` of the user's own that was left alone.

## Pinning Dolt auto-push off

Every repository pins `dolt.auto-push: false` in `.beads/config.yaml`, so that a future `bd` default can't start pushing the issue database to the git remote after writes. check-env.sh's `bd auto-push off` line says what the file has. The change touches only the lines below, never the rest of the file: don't reformat it, reorder it or rewrite it through a YAML library.

- **No `dolt:` mapping:** append this block at the end of the file, at the left margin, so that it's a top-level mapping whether the file writes its sync remote flat (`sync.remote: "…"`) or as a nested `sync:` mapping, and never lands inside `sync:` or any other mapping. When the file doesn't end in a newline, which check-env.sh says and is common after a flat `sync.remote:` line, add one first, so the block starts on a line of its own:

  ```yaml
  dolt:
      auto-push: false
  ```

- **A `dolt:` mapping without `auto-push`:** add `auto-push: false` as one more line in it, indented like its other keys.
- **`auto-push` set to anything but `false`**, in a `dolt:` mapping or as a flat `dolt.auto-push:` key: change that value to `false`, and keep the rest of the line.
- **`unknown`**, for an inline `dolt:` value: show the line, and propose the change to it by hand.

Step 5 shows the lines added or changed as a diff, and saves them on the user's yes. In the report, say whether auto-push was off already, pinned off now, or left as it was.

## Beads section

The section the cleanup puts in `AGENTS.md` in place of bd's parts, where bd's first part stood, word for word, unless the file already has a `## Beads` section (above):

```markdown
## Beads

Plans become beads (work items in the `bd` CLI) and run on parallel sub-agents through the iwol plugin's skills, which read this repo's settings from [.claude/iwol-config.md](.claude/iwol-config.md).

- Create, run, and wrap up beads only through `/iwol:beads-decompose-plan`, `/iwol:beads-implement`, `/iwol:beads-summarize-and-test`, and `/iwol:beads-ship`, or run one bead on its own with `/iwol:run-side-quest`. Don't use `bd` as a general task tracker, or `bd remember` in place of auto-memory.
- Run `bd init` only in a checkout that has no Beads database, then run `/iwol:setup` to clean up what it writes: its own agent instructions in this file, `CLAUDE.md` and `.claude/settings.json`, and Codex and Cursor files. Don't `bd dolt push` unless asked, since it publishes the issue history to the git remote.
- Never stage `.beads/issues.jsonl`, Beads' passive export.
```
