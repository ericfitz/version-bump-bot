#!/usr/bin/env bash
# Create or rotate the deploy key version-bump-bot pushes with.
#   scripts/set-deploy-key.sh OWNER/REPO
# The private half goes straight into the repo's VERSION_BUMP_DEPLOY_KEY Actions
# secret and is deleted locally. A rerun replaces the key: the new one is in
# place before the old ones are removed, so an interrupted run leaves at most an
# extra key, which the next run removes.
set -euo pipefail

TITLE="version-bump-bot"
REPO="${1:-}"
if [[ ! "$REPO" =~ ^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$ ]]; then
  echo "usage: $0 OWNER/REPO" >&2
  exit 2
fi
for tool in gh ssh-keygen; do
  command -v "$tool" >/dev/null || { echo "$tool is required" >&2; exit 1; }
done
gh auth status >/dev/null 2>&1 || { echo "gh is not signed in: run gh auth login" >&2; exit 1; }

DIR="$(mktemp -d)"
trap 'rm -rf "$DIR"' EXIT
umask 077
OLD="$(gh api "repos/$REPO/keys" --paginate --jq ".[] | select(.title == \"$TITLE\") | .id")"
ssh-keygen -q -t ed25519 -N '' -C "$TITLE $REPO" -f "$DIR/key"
gh repo deploy-key add "$DIR/key.pub" -R "$REPO" --title "$TITLE" --allow-write
gh secret set VERSION_BUMP_DEPLOY_KEY -R "$REPO" < "$DIR/key"
for id in $OLD; do
  gh repo deploy-key delete "$id" -R "$REPO"
done
echo "Deploy key and secret are set on $REPO."
echo "Next, in a checkout of $REPO: version-bump doctor (it prints the ruleset command if one is needed)."
