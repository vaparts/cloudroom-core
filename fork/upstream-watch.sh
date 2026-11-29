#!/usr/bin/env bash
# Cheap upstream check for the Cloudroom fork, run by a Cloudroom script loop.
# Prints nothing when there is nothing new. Otherwise starts one sync thread
# that follows FORK.md and asks the user before merging.
set -euo pipefail

REPO=vaparts/cloudroom-core
SYNC=~/projects/cloudroom-core-sync
STATE=~/.local/state/cloudroom-upstream-watch
PROJECT=${ROOM_PROJECT_ID:-proj_yu69x6i2pq}
ENVIRONMENT=env_k882n6jve7
mkdir -p "$STATE"

# One decision at a time: while a sync PR is open, its thread waits for the user.
open=$(gh pr list -R "$REPO" --state open --search "head:sync/" --json url -q '.[].url')
[ -z "$open" ] || exit 0

git -C "$SYNC" fetch -q --multiple origin upstream
pending=$(git -C "$SYNC" log --oneline --first-parent origin/main..upstream/main)
[ -n "$pending" ] || exit 0

skills_up=$(gh api repos/davidondrej/skills/commits/main -q .sha)
skills_seen=$(cat "$STATE/skills" 2>/dev/null || true)

key=$(git -C "$SYNC" rev-parse upstream/main)
[ "$key" != "$(cat "$STATE/last" 2>/dev/null || true)" ] || exit 0

pending="Pending upstream snapshots:
$pending
skills: davidondrej/skills main ${skills_up}, last triaged ${skills_seen:-never}"

prompt="Upstream sync for the Cloudroom fork. Follow FORK.md exactly:
git -C ~/projects/cloudroom-core show origin/main:FORK.md

$pending

Do the triage and the sync PR as FORK.md says (section \"Upstream sync\"),
then stop and ask the user, in Russian, in a few lines: what changed that
matters to us, the check results, and your recommendation (merge or not, and
why). Wait for the answer. On a clear yes, do \"Merge and rebuild\" from
FORK.md. On no, close nothing and say what would change your mind.
Never merge without that yes. Write issues and PRs in English.
When done, record ${skills_up} in ${STATE}/skills."

"${ROOM_CLI:-room-cli}" thread spawn --project "$PROJECT" --environment "$ENVIRONMENT" \
  --provider claude-code --model claude-sonnet-5-5 --reasoning-level medium \
  --permission-mode auto --title "Upstream sync $(date +%F)" --prompt "$prompt" >/dev/null
echo "$key" > "$STATE/last"
echo "$pending"
