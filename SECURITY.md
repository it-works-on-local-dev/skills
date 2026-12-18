# Security policy

## Reporting a vulnerability

Please don't open a public issue for a security problem. Report it privately through
GitHub's **Security → Report a vulnerability** form on this repository, with the steps to
reproduce it, the iwol version you saw it on, and the commit or the date you installed or
last updated it: an install made between releases can hold commits newer than its version.

You can expect a first reply within a week. Fixes ship in a new release; marketplace installs
pick it up on their next update.

## Scope

iwol runs inside Claude Code as a plugin: its skills and scripts run `git`, `gh` and `bd` on
your computer with your own GitHub login, its skills and worker agents read and write files in
your repository, and its pull request skills push branches, open pull requests, post and
resolve review comments, and merge when you say so or the repository's config allows it. It
registers no hooks and stores no credentials; its scripts reach the network only through `git`
and `gh`, and `/iwol:create-release` also reads the production version URL a repository's
config names. Reports about the plugin, the marketplace manifest, or this repository's GitHub
workflows are in scope. Report the shared review workflow on
`it-works-on-local-dev/code-review`, and Claude Code itself to Anthropic.
