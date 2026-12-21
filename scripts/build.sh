#!/usr/bin/env bash
set -euo pipefail

REPO="ewhanhan/voyager-qmk"
WORKFLOW="Fetch and build layout"
REPO_DIR=$(git -C "$(dirname -- "${BASH_SOURCE[0]}")" rev-parse --show-toplevel)

# Act as the repo's owner, not gh's active account, unless GH_TOKEN is already set.
# A bare assignment (not `export GH_TOKEN=$(...)`) lets set -e stop the script if the lookup fails.
if [[ -z "${GH_TOKEN:-}" ]]; then
  GH_TOKEN=$(gh auth token -u "${REPO%%/*}")
  export GH_TOKEN
fi

# The workflow builds origin/main, so it would leave out local commits that aren't pushed.
git -C "$REPO_DIR" fetch --quiet origin main
if ! git -C "$REPO_DIR" merge-base --is-ancestor HEAD origin/main; then
  echo "Error: HEAD has commits that aren't on origin/main, and the workflow builds origin/main. Push them first." >&2
  exit 1
fi

echo "Triggering workflow..."
DISPATCH_OUTPUT=$(gh workflow run "$WORKFLOW" -R "$REPO")
if [[ ! "$DISPATCH_OUTPUT" =~ /actions/runs/([0-9]+) ]]; then
  echo "Error: the workflow was triggered, but GitHub returned no run URL. Find the run with: gh run list -R $REPO -w \"$WORKFLOW\"" >&2
  exit 1
fi
RUN_ID=${BASH_REMATCH[1]}

echo "Watching run $RUN_ID..."
gh run watch "$RUN_ID" -R "$REPO" --exit-status

echo "Pulling latest changes..."
git -C "$REPO_DIR" pull --ff-only

echo "Done."
