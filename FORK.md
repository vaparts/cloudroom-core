# Fork notes

This is a fork of [davidondrej/cloudroom](https://github.com/davidondrej/cloudroom),
one repo for the app (`gui/`), the core (`core/`) and skills (`skills/`).
It tracks upstream and adds what we need on top.

Upstream moved the app here from `davidondrej/cloudroom-gui` (archived since
GUI v128) and kept its history, so our GUI work was merged in from
[vaparts/cloudroom-gui](https://github.com/vaparts/cloudroom-gui), which is no
longer synced. [davidondrej/skills](https://github.com/davidondrej/skills) is
still a separate repo; we only triage it (our
[vaparts/skills](https://github.com/vaparts/skills) is a plain mirror).

## Rules

- Our changes are additive: new plugins, new files and new modules. Edit an
  upstream file only when there is no other way, and record it below.
- `main` changes only through pull requests. A person approves each merge:
  the sync agent merges only after an explicit yes in its thread.

## Upstream files we changed

| File | Change | On conflict |
|---|---|---|
| `gui/turbo.json` | `bb-plugin-provider-agy#typecheck` entry | take upstream, re-add the entry |
| `gui/pnpm-lock.yaml` | `plugins/provider-agy` importer block | take upstream, then from `gui/` run `npx -y pnpm@<packageManager version from gui/package.json> install --lockfile-only`; keep only the `plugins/provider-agy` importer in the diff, then check with `pnpm install --frozen-lockfile` |

Our plugin follows upstream package conventions, which change now and then
(v162 switched `typecheck` to `bun check`, v164 dropped the `typescript-7`
alias). On each sync, compare `gui/plugins/provider-agy/package.json` with a
sibling such as `gui/plugins/provider-pi/package.json`.

## Upstream sync

A script loop runs `fork/upstream-watch.sh` every two hours. It costs no
tokens: it fetches, and prints nothing unless upstream has new snapshots and
no sync PR is open. Then it starts one sync thread with the pending list.
That thread triages, opens the sync PR, asks the user, and on a yes merges
and rebuilds. Skills are triaged along with each run.

Upstream publishes squashed snapshots ("Publish GUI vN and core 0.1.N"),
often daily, plus separate README commits. A snapshot is the unit of review.
Release notes per GUI version are in `gui/CHANGELOG.md`. Release tags are
offset from the snapshot commits, so do not use tags to tell what is synced.

Pending snapshots are `git log --oneline --first-parent origin/main..upstream/main`
after `git fetch upstream`.

The main clone is `~/projects/cloudroom-core`, with an `upstream` remote.
The installed provider-agy plugin is built from it, so the sync never
switches branches there. It works in the worktree
`~/projects/cloudroom-core-sync` (`git worktree add --detach
~/projects/cloudroom-core-sync origin/main` from the main clone, once),
starting each run with
`git fetch --multiple origin upstream && git switch --detach origin/main`.

### 1. Triage

For every pending snapshot, read its `gui/CHANGELOG.md` entry and the diff
(`git diff --stat`, then the parts that matter). Sort each change into one
bucket:

- **Affects us**: plugin SDK, provider bridge protocol, `room-cli`, host
  daemon protocol, `plugins/` conventions, or any file in the table above.
- **Useful**: local features and fixes we want.
- **Upstream cloud**: the author's hosted service, website and cloud
  sandboxes. Call out separately any new data flow to the author's servers,
  including telemetry (`gui/apps/server/src/services/system/telemetry.ts`).
- **Noise**: everything else.

For skills, list added or changed skills in `skills/` (the skills every
Cloudroom agent ships with) and in davidondrej/skills (read through `gh api`),
and say which could be useful to us.

Open one issue per sync run in vaparts/cloudroom-gui (issues are off in this
repo), titled `Upstream triage YYYY-MM-DD`,
labelled `upstream-triage`: one section per area (gui, core, skills), one
line per change, the snapshot commit for each, and the sync PR below.

### 2. Sync

Branch `sync/<YYYY-MM-DD>` from `main`, merge `upstream/main`, resolve
conflicts with the table above, run the checks, push, and open a PR into
`main` that links the triage issue. Never merge it.

Upstream CI has two jobs, `core` and `app`
(`gh api repos/davidondrej/cloudroom/commits/<sha>/check-runs`). Skip a
snapshot whose `core` job failed; sync up to the newest green one and say so
in the issue. If `app` failed, read the failing step before you call it a
code failure, and say what it was.

Checks:

- gui, from `gui/`: `pnpm install --frozen-lockfile`, then
  `pnpm exec turbo run typecheck test --filter=bb-plugin-provider-agy`
  (`bun` must be on `PATH`).
- core: we carry no changes under `core/`. If
  `git diff --quiet upstream/main HEAD -- core` holds and the `core` job is
  green on that commit, that job is the check: it runs the same commands on
  the same tree. Otherwise, from `core/`: `cargo fmt --check`,
  `cargo clippy --locked --all-targets -- -D warnings`, then
  `umask 022; TMPDIR=/var/tmp cargo test --locked --all-targets`.

If a check fails, open the PR anyway as a draft, with the failure in the
description.

If a sync PR is already open, merge the newer snapshots into its branch
instead of opening another one.

### 3. Ask

Tell the user in a few lines what matters, the check results, and a
recommendation. Then wait. Merge nothing without an explicit yes.

### 4. Merge and rebuild

On a yes:

1. Fetch upstream again. If newer snapshots arrived, merge them into the sync
   branch and rerun the checks; if they matter, report and ask again.
2. Merge the sync PR with
   `gh api -X PUT repos/vaparts/cloudroom-core/pulls/<n>/merge -f merge_method=merge`
   and close the triage issue.
3. In `~/projects/cloudroom-core`: if it is not on `main` or has uncommitted
   changes, stop and report. Otherwise `git pull --ff-only`.
4. Rebuild the plugin only if the merged range touches
   `gui/packages/plugin-sdk`, `gui/packages/provider-bridge-protocol`,
   `gui/plugins/provider-agy` or `gui/pnpm-lock.yaml`. From `gui/`:
   `pnpm install --frozen-lockfile`,
   `pnpm exec turbo run build:runtime --filter=@get-bb/plugin-sdk`, then in
   `plugins/provider-agy`: `room-cli plugin build && room-cli plugin reload provider-agy`.
   Confirm with `room-cli plugin list` that it is running.
5. Report in one line and archive the thread.
