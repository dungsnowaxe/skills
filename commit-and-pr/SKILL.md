---
name: commit-and-pr
description: Check repository commitlint rules and write conforming messages and PR titles. Use only when creating a Git commit or opening a pull request, including a draft PR.
---

# Commit and open a pull request

## Find the repository's rules first

1. Find the Git root. Look there and where the hook or CI runs for `.commitlintrc*`, `commitlint.config.*`, and a `commitlint` field in `package.json` or `package.yaml`. Check package scripts, the `commit-msg` hook or hook manager, and CI for custom config paths, working directories, and the input each check validates. Confirm an actual configuration or lint invocation if you find a commitlint dependency.
2. Follow the effective config, including inherited rules, local overrides, and any custom parser. Use the repo's installed tooling to resolve and validate the proposed message when available. Keep hooks enabled. If a config exists but cannot be resolved, follow the rules you can verify and report what remains unverified.
3. When opening a PR, follow its template and any explicit title or squash-message rules. Identify whether the check validates individual commits, a commit range, the PR title, or the generated squash message.

## Fallback when the repository has no commitlint setup

- Keep each commit focused on one related change. Write commit headers and PR titles as `type(scope)!: summary`, with scope and `!` optional. Use `feat` for user-facing features and `fix` for bug fixes. Choose `docs`, `style`, `refactor`, `test`, `chore`, `build`, or `perf` as appropriate for other changes.
- Start the summary with a lowercase imperative verb, omit trailing punctuation, and aim for a full header or title of 50 characters or fewer. Add a commit body when the change or its motivation needs context. Separate the header, body, and any footers with blank lines and wrap commit body prose at 72 characters.
- Mark breaking changes with `!` before the colon or a `BREAKING CHANGE: <description>` footer. Explain the impact and any required migration in the commit body or PR description. Add issue references as footers when relevant.
- Keep the PR focused. Explain what changed, why it matters, and how it was verified. Honor the repo's PR template and put the issue link where the repo expects it.
- In the handoff to the user, recommend setting up `@commitlint/config-conventional` with these type, case, punctuation, and length conventions, using a `commit-msg` hook and CI. Recommend a PR-title check when titles become squash commit headers. Set it up only when separately requested. [Local setup guide](https://commitlint.js.org/guides/local-setup.html) · [CI guide](https://commitlint.js.org/guides/ci-setup.html)

[Conventional Commits 1.0.0](https://www.conventionalcommits.org/en/v1.0.0/#summary) · [Git Commit Best Practices](https://gist.github.com/Aditi3/a7a1ddd1ecef73dab548f7955210cfff)
