# Agent skills

Reusable [Agent Skills](https://agentskills.io/specification). Each top-level
skill directory has a `SKILL.md` and any resources it references. Supporting
files travel with the skill; personal settings and installer scripts live in
[dotfiles](https://github.com/dungsnowaxe/dotfiles), not here.

Clone independently to browse or edit. For global installation alongside the
dotfiles, use the [skills sync instructions](https://github.com/dungsnowaxe/dotfiles#skills).
For a project using Vercel Skills CLI, add only the skills it needs:

```sh
npx skills@1.9.0 add dungsnowaxe/skills --skill commit-and-pr
```

Commit the project's `skills-lock.json` and use `npx skills@1.9.0 install --frozen-lockfile`
on fresh project checkouts. Don't commit installed copies.

Review changes and referenced assets before merging to `main`. Global consumers
fast-forward when ready; project consumers update their lockfile explicitly.
Use a Git tag or commit ID when you need to refer to a particular release.
