# Migrating from `.claude/beads-config.md`

Read this from Step 1 whenever `.claude/beads-config.md` exists. It covers a migration, where only that old file exists, and a repository that has both it and `.claude/iwol-config.md`.

- **Only `.claude/beads-config.md` exists:** this is a migration. Step 3 starts from the old file: keep every value in it that still holds, fill in the sections and lines it lacks, and reword nothing else. Its Review section and an old CI wait loop follow the same rules as on a re-check: Step 4's, and Step 3's `Waiting for CI`. Its old **Merging** line becomes **Merge method** and **Auto-merge**; drop any old text that limits the skills to one merge method. Step 5 shows the rename and the new content, and on the user's yes renames the file first, with `git mv .claude/beads-config.md .claude/iwol-config.md` (a plain rename if git doesn't track it), so its history follows, then writes the new content.
- **Both exist:** tell the user. Re-check `.claude/iwol-config.md`, take nothing from the old file without asking, and suggest they delete it.
