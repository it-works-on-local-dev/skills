# Branch and commit naming

Read this before naming a branch, writing a commit message or titling a PR: `/iwol:ship` reads it for its PRs and follow-up commits, and `/iwol:implement` and `/iwol:run-side-quest` for their branch names and commits.

The conditions below come from the repository's `.claude/iwol-config.md`: **`free`** and **`conventional commit`** are its `PR title format:`, **`squash`** and **`merge`** its `Merge method:`, and **with releases** means its Releases section isn't `none`. Skip a part whose condition doesn't hold. `main` means the base branch the config names.

| Category              | Branch prefix | Commit type | Covers                                          |
| --------------------- | ------------- | ----------- | ----------------------------------------------- |
| New feature           | `feat/`       | `feat:`     | New functionality or behavior                   |
| Bug fix               | `fix/`        | `fix:`      | Routine bug fixes                               |
| Urgent production fix | `hotfix/`     | `fix:`      | Critical fixes that need to ship fast           |
| Documentation         | `docs/`       | `docs:`     | README, docs, agent instructions, comment-only  |
| Refactor              | `refactor/`   | `refactor:` | Restructuring with no behavior change           |
| Tests                 | `test/`       | `test:`     | Test-only changes not tied to a feature/fix     |
| Everything else       | `chore/`      | `chore:`    | Deps, config, tooling, cleanup (the fallback)   |

- No other prefixes exist. Anything that doesn't clearly fit is `chore/` — don't ask.
- Branch names are `<prefix>/<short-kebab-description>`, e.g. `fix/transaction-filter-date-range`, `chore/bump-vite`.
- **Under `free`:** the commit type column doesn't apply. Write each commit's subject and the PR title as a plain, specific sentence, in the style `git log origin/main` shows.
- **Under `conventional commit`:**
  - Every commit's subject starts with its type from the table. No other types exist (there's no `hotfix:` type); anything that doesn't clearly fit is `chore:`.
  - The PR title is a conventional commit too. Give it the type of the PR's most significant change (`feat` over `fix` over the rest), whatever the branch prefix, and a `!` (e.g. `feat!:`) for a breaking change. **With releases**, the title becomes release-please's changelog entry for the PR, and a `chore:`, `docs:`, `refactor:` or `test:` title leaves the PR out of the changelog.
  - **Under `squash`**, the PR title is the only message that reaches `main`: the squash commit takes it as its subject (and, **with releases**, release-please's one changelog entry for the PR).
  - Keep `@word` out of PR titles. release-please links every `@word` in the title to that GitHub user's profile, so it becomes a bogus link in the changelog. Rephrase it, e.g. "Claude review".
  - Each commit's type fits that commit, not the branch: a `feat/` branch can hold a `test:` or `chore:` commit.
- End every commit with the `Co-Authored-By:` trailer for the model you're running as, per the session's attribution instructions (e.g. `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`).
- End every PR body with `🤖 Generated with [Claude Code](https://claude.com/claude-code)`.
