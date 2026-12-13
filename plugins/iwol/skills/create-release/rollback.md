# Rolling a release back

Read this only when the user asks to roll a release back. `/iwol:create-release` never rolls back on its own. `<deploy-workflow>` and "no separate deploy workflow" mean what they mean in `SKILL.md`, next to this file.

Read the config's **Rollback** pointer first: the rollback it documents is the procedure. It says which tags can be redeployed and any faster rollback the deploy host offers. If it says `none`, tell the user the repository documents no rollback, and don't improvise one.

**With no separate deploy workflow** (**Deploy workflow** is `none` or the release workflow itself), tell the user the repository has no deploy to redeploy or roll back. Follow the config's **Rollback** pointer only, and never dispatch any workflow, the release workflow included. The dispatch below applies only to a repository with a separate deploy workflow; the check after any rollback and the note on migrations apply to every repository.

Dispatching the deploy workflow with an older tag as the ref rebuilds and redeploys that release:

```
gh workflow run <deploy-workflow> --ref vA.B.C
```

Use it only when the documented rollback says a dispatch redeploys to production. The config doesn't record whether the deploy workflow can be dispatched (without a `workflow_dispatch` trigger the command fails) or where a dispatch deploys, and a dispatch that goes to preview or staging runs green while production keeps the bad build. If the documentation doesn't say, don't dispatch: follow what it does say, or ask the user.

A dispatch runs the workflow file stored at that tag, so an older tag whose copy of the workflow differs from the current one may not deploy to production the same way. Check the documented rollback for tags this doesn't work for, and use the host's own rollback for those. A host-level rollback that swaps traffic back to the previous production build, where the host has one, is the faster option, since it doesn't rebuild.

**After any rollback,** check the config's **Production version** URL the way the skill's step 6, *Verify production*, does, and confirm it reports `A.B.C`, the version rolled back to. Don't call the rollback done until it does; if it still shows another version after a few minutes, report that. With `Production version: none` there's no URL to check: report what the documented rollback says about confirming it instead.

**Neither a redeploy nor a host-level rollback reverses a database migration.** The older build runs against the newer schema, so a release that dropped, renamed or retyped something stays broken on rollback. Fix that forward with a new migration and a new release instead.
