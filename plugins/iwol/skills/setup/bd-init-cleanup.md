# Cleaning up what `bd init` writes

Read this from Step 1 when check-env.sh's `bd init` lines name any of bd's content, or from Step 5 when they do on its second look. It says how to find bd's content, what the cleanup proposes, and how Step 5 shows, saves and reports it.

## Finding bd's content

`bd init` writes its own agent instructions, which repeat the Beads guidance up to four times and clash with the iwol skills: they make `bd` the tracker for every task and say not to use TodoWrite, TaskCreate or `MEMORY.md` files, where the iwol skills use beads only for waves. It also adds Codex and Cursor files. Find its content by the markers and wording below, never by a file's name alone, and treat everything else in these files as the repository's own, to keep as it is:

- **`AGENTS.md`:** bd's leading `# Agent Instructions` section, which says the project uses **bd** and to run `bd prime`, followed by an architecture blockquote and its `## Quick Reference` and `## Non-Interactive Shell Commands` sections; the block from `<!-- BEGIN BEADS INTEGRATION` to `<!-- END BEADS INTEGRATION -->`; and the block from `<!-- BEGIN BEADS CODEX SETUP` to `<!-- END BEADS CODEX SETUP -->`. The cleanup replaces all of bd's parts with the *Beads section* below, keeping the repository's own sections, and its own text under the `# Agent Instructions` heading, where they are. When nothing of the repository's own is left, the file is a `# Agent Instructions` heading over the section.
- **`CLAUDE.md`:** a `# Project Instructions for AI Agents` heading over the same `BEADS INTEGRATION` block, with `Build & Test`, `Architecture Overview` and `Conventions & Patterns` placeholders that still hold only bd's placeholder text. When that's all the file holds, the cleanup removes it. When it also has the repository's own content, remove only the block, and bd's placeholders that are still empty.
- **`.agents/skills/beads/SKILL.md`, `.agents/skills/beads/agents/openai.yaml`, `.codex/config.toml`, `.codex/hooks.json`, `.cursor/hooks.json` and `.cursor/rules/beads.mdc`:** bd's Beads skill, rules and hooks for Codex and Cursor. Remove each one that holds only bd's content: a skill or rule about `bd` alone, a hooks file whose only hooks run `bd`, a `config.toml` with only what bd set. One that also holds the repository's own settings stays; list bd's entries in it in the report for the user to remove.
- **`.claude/settings.json`:** a hook entry whose command runs `bd prime`, such as `bd prime --hook-json`, under `hooks.SessionStart`. The cleanup removes that entry, then the `SessionStart` list and the `hooks` key if they're left empty, and keeps every other key, hook and plugin entry as it is. Fold it into the settings change Step 1's *Plugin settings* item proposes, so Step 5 shows one file.
- **`.gitignore`:** bd's `# Beads / Dolt files (added by bd init)` block is useful. Keep it, and propose nothing about it.

An `AGENTS.md` that already has a `## Beads` section, from an earlier cleanup, keeps it where it is: the cleanup removes bd's parts around it without adding a second one, and proposes only where the section differs in substance from the one below, as on any re-check. That's the usual case on a fresh clone of a repository already set up, where `bd init` runs again because the database isn't committed and adds its blocks back.

## Showing, saving and reporting it

Step 5 shows `AGENTS.md` as it would read, the block removed from a `CLAUDE.md` that keeps the repository's own content, and each file that goes, naming what bd wrote in it and how it's removed.

On the user's yes, remove a file git tracks, unchanged since the last commit (`git ls-files --error-unmatch -- <path>` succeeds and `git status --short -- <path>` prints nothing), with `git rm`, never a plain delete, so it can be restored until the removal is committed. Git can't restore any other file bd wrote, such as one `bd init` just wrote and nobody has committed, one only staged, or one git ignores (`git status` prints nothing for an ignored file either, which is why the tracked check comes first): `git rm` fails on a file not in the index and needs `-f` for a staged one. For each of those, show what's in it, say git can't restore it, and on that yes delete it (`git rm -f -- <path>` when it's in the index, otherwise a plain `rm -- <path>`).

In the report, say what was replaced, removed or left as it was, and list bd's entries left in a file that also holds the repository's own settings.

## Beads section

The section the cleanup puts in `AGENTS.md` in place of bd's parts, where bd's first part stood, word for word, unless the file already has a `## Beads` section (above):

```markdown
## Beads

Plans become beads (work items in the `bd` CLI) and run on parallel sub-agents through the iwol plugin's skills, which read this repo's settings from [.claude/iwol-config.md](.claude/iwol-config.md).

- Create, run, and wrap up beads only through `/iwol:beads-decompose-plan`, `/iwol:beads-implement`, `/iwol:beads-summarize-and-test`, and `/iwol:beads-ship`, or run one bead on its own with `/iwol:run-side-quest`. Don't use `bd` as a general task tracker, or `bd remember` in place of auto-memory.
- Run `bd init` only in a checkout that has no Beads database, then run `/iwol:setup` to clean up what it writes: its own agent instructions in this file, `CLAUDE.md` and `.claude/settings.json`, and Codex and Cursor files. Don't `bd dolt push` unless asked, since it publishes the issue history to the git remote.
- Never stage `.beads/issues.jsonl`, Beads' passive export.
```
