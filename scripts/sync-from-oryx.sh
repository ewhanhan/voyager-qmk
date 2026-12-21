#!/usr/bin/env bash
# Start the "Fetch and build layout" workflow when the Oryx layout's latest
# compiled export differs from the oryx branch, then wait for that run so a
# failed merge or build fails this script too.
#
# Usage: scripts/sync-from-oryx.sh [--dry-run] LAYOUT_ID LAYOUT_GEOMETRY
#
# GH_REPO (owner/repo) names the repository. Without --dry-run, GH_TOKEN must be
# allowed to start and watch workflow runs. --dry-run only reports a difference.
set -euo pipefail
# Keep set -e on inside $(...) too, so a failing command in a function whose
# output is captured stops the script instead of passing on empty output.
shopt -s inherit_errexit

readonly SYNC_WORKFLOW="fetch-and-build-layout.yml"
readonly ORYX_URL="https://oryx.zsa.io"
WORK_DIR=""

cleanup() {
  if [[ -n $WORK_DIR ]]; then
    rm -rf -- "$WORK_DIR"
  fi
}
trap cleanup EXIT

usage() {
  printf 'Usage: %s [--dry-run] LAYOUT_ID LAYOUT_GEOMETRY\n' "${0##*/}" >&2
  exit 2
}

# Print the hash of the layout's latest compiled revision.
latest_revision() {
  local layout_id=$1 geometry=$2
  local query response
  query=$(jq -n --arg id "$layout_id" --arg geo "$geometry" '{
    query: "query($id: String!, $geo: String) { layout(hashId: $id, geometry: $geo, revisionId: \"latest\") { revision { hashId } } }",
    variables: {id: $id, geo: $geo}
  }')
  response=$(curl -fsS --retry 3 "$ORYX_URL/graphql" -H 'Content-Type: application/json' --data "$query")
  if ! jq -er '.data.layout.revision.hashId' <<<"$response"; then
    printf 'Oryx has no revision for layout %s on %s. Check the ID and that the layout is public.\n' "$layout_id" "$geometry" >&2
    return 1
  fi
}

# Unpack a revision's source the same way fetch-and-build-layout.yml does.
unpack_source() {
  local revision=$1 dest=$2
  curl -fsSL --retry 3 "$ORYX_URL/source/$revision" -o "$WORK_DIR/source.zip"
  unzip -qoj "$WORK_DIR/source.zip" '*_source/*' -d "$dest"
}

# Start the sync for this layout and print the new run's ID.
start_sync() {
  local layout_id=$1 geometry=$2
  local url
  url=$(gh workflow run "$SYNC_WORKFLOW" -f layout_id="$layout_id" -f layout_geometry="$geometry")
  if [[ ! $url =~ /actions/runs/([0-9]+) ]]; then
    printf 'Started the sync, but GitHub returned no run URL. Find it with: gh run list -w %s\n' "$SYNC_WORKFLOW" >&2
    return 1
  fi
  printf '%s\n' "${BASH_REMATCH[1]}"
}

main() {
  local dry_run=false
  if [[ ${1:-} == --dry-run ]]; then
    dry_run=true
    shift
  fi
  if (($# != 2)); then
    usage
  fi
  local layout_id=$1 geometry=$2
  if [[ ! $layout_id =~ ^[A-Za-z0-9]+$ ]]; then
    printf 'Invalid layout ID: %s\n' "$layout_id" >&2
    exit 2
  fi
  : "${GH_REPO:?Set GH_REPO to the repository as owner/repo}"

  WORK_DIR=$(mktemp -d)
  git clone --quiet --depth 1 --branch oryx "${GITHUB_SERVER_URL:-https://github.com}/$GH_REPO.git" "$WORK_DIR/repo"

  local revision changes
  revision=$(latest_revision "$layout_id" "$geometry")
  unpack_source "$revision" "$WORK_DIR/repo/$layout_id"
  changes=$(git -C "$WORK_DIR/repo" status --porcelain)
  if [[ -z $changes ]]; then
    printf 'No layout change: the oryx branch already has Oryx revision %s\n' "$revision"
    return 0
  fi
  printf 'Oryx revision %s differs from the oryx branch:\n%s\n' "$revision" "$changes"
  if [[ $dry_run == true ]]; then
    return 0
  fi

  local run_id
  run_id=$(start_sync "$layout_id" "$geometry")
  printf 'Watching run %s\n' "$run_id"
  gh run watch "$run_id" --exit-status --interval 30
}

main "$@"
