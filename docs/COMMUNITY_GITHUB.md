# Duels Reimagined — Community and GitHub

GitHub Issues is the credit source. Link CurseForge reports there. For Discord reports, ask the reporter to file an issue or agree how they want to be credited. Never copy a private conversation or assume a Discord name matches a GitHub account.

## What the Community page shows

Four equally important categories, designed for the Duels Reimagined UI:

- **Contributors** — people whose GitHub pull requests were merged. Count only merged PRs, never open, draft, rejected or bot PRs.
- **Bug Hunters** — people whose **closed bug issues** carry both `bug` and the maintainer-applied `verified-fix` labels. A completed issue without verified-fix is **not** a credited fix. Exclude duplicates, invalid, stale, needs-info and not-planned issues.
- **Community Ideas** — people whose ideas actually shipped, listed manually in `community/credits.json` with their issue or PR reference. A submitted idea alone never counts.
- **Special Thanks** — carefully curated names in `community/credits.json`.

Zero names is a valid state. No placeholder names, sample statistics, simulated people or invented proof of code contributions are shipped. The file `addon/DuelsReimagined/Community/Credits.lua` is generated before packaging; the game does not make web requests.

## GitHub issue forms

The forms in `.github/ISSUE_TEMPLATE/` are available on **main**:

- [Report a bug](https://github.com/HandiMain/wow-duels-reimagined/issues/new?template=bug-report.yml)
- [Suggest an idea](https://github.com/HandiMain/wow-duels-reimagined/issues/new?template=feature-request.yml)

**Current state:** Both approved issue-form templates are present on the default branch (`main`), so the GitHub links can resolve to our custom questions. Their presence was verified against the branch's tree; browser form behavior still needs separate verification. Never tell players that a report is filed merely because they copied a link. WoW addons cannot send GitHub Issues or open external URLs on their own: the Community UI presents a **selectable link to copy with Ctrl+C**; the player submits in a browser while logged in.

## Verified bug workflow

1. Player submits a `bug` issue using the form.
2. Maintainer reproduces and resolves it. Close the issue as **Completed**, not as Duplicate/Not planned.
3. Only when the relevant fix is actually verified and shipped, apply label **`verified-fix`**. Create that label in the repository's GitHub **Issues → Labels** menu if it does not already exist.
4. The credits generator will then count that issue for its original reporter. Do **not** label an open issue as verified credit, and do not count a suggestion as a bug.
5. To omit an identity (including by request), add it to `exclude`. `aliases` overrides the public display text, and `special_thanks`/`ideas` stay human-curated.

## Generator and automation

`python3 -m unittest discover -s tools/community -p 'test_*.py' -v`

`GITHUB_TOKEN=<read-only GitHub token> python3 tools/community/generate_credits.py`

The generator uses Python's standard library and the GitHub REST API. It fetches all pages of issues/PRs, validates and filters them, resolves aliases/exclusions, and writes reproducible Lua. If GitHub fails or pagination becomes incomplete it **fails without replacing the previously generated file**. This is a build-time operation; the in-game addon has no token, Internet API or community SavedVariables.

After the local workflow is promoted with the addon source, relevant main pushes, issue changes, merged pull requests, manual runs and the weekly schedule build against main. The old workflow wrote to develop. The new one uses read-only permissions. It verifies the original tree and any changed candidate and skips stale candidates if main advances. Only a successful candidate produces a credits.patch artifact in the verification report. The live addon never fetches it.

Before tagging an update, review the newest successful run against the current main commit. Review public names, labels and counts. Check the patch with git apply --check and apply it only to the matching Credits.lua. If the file or credits config diverges, regenerate from GitHub instead. Regenerate BuildIdentity from the actual release files and repeat verification before promoting to main. An unchanged snapshot needs no patch. No automatic rewards, publication or pushes.
