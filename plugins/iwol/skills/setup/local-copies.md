# Local copies of what the plugin ships

Read this from Step 1 when check-env.sh lists anything in `.claude/skills/` or `.claude/agents/`. It says which of those are copies of what the plugin ships, and how to report them.

The plugin ships its skills and agents, so they don't belong in the repository. Find the copies, delete nothing, and list them in the report:

- in `.claude/skills/`: `beads-decompose-plan`, `beads-implement`, `beads-summarize-and-test`, `beads-ship`, `grill-me`, `digest-plan`, `summarize-and-test`, `ship` and `create-release`, each only if this session offers the plugin's own `iwol:<name>` (otherwise say the plugin doesn't ship it yet, and it stays), and `ship` only when its `SKILL.md` is iwol's PR skill, opening PRs by `.claude/iwol-config.md` (any other `ship` is the repository's own skill: report it as a name clash with `/iwol:ship`, with no command to delete it); `run-side-quest` and `beads-run`, whenever the session offers the plugin's other skills, since they ship in the same plugin but stay out of the list (Step 1's plugin check says why); and, each flagged as replaced, `beads-setup`, which `/iwol:setup` replaces, `beads-pr`, which `/iwol:beads-ship` replaces, `beads-summary-and-test`, which `/iwol:beads-summarize-and-test` replaces, `plan-digest`, which `/iwol:digest-plan` replaces, `summary-and-test`, which `/iwol:summarize-and-test` replaces, `side-quest`, which `/iwol:run-side-quest` replaces, and `create-pr`, which `/iwol:ship` replaces;
- in `.claude/agents/`: bead workers under any naming, such as `bead-opus-xhigh.md` or `bead-worker-high.md`. That's every `bead-*.md`, and any other agent whose description says beads-implement dispatches beads to it.

In the report, list the local copies to delete, with the commands (`git rm -r .claude/skills/<name>`, `git rm .claude/agents/<file>`), and say that anything pointing at them, such as instructions or tests that read `.claude/skills/` or `.claude/agents/`, needs updating too.
