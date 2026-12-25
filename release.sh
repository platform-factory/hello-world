#!/usr/bin/env bash
# Choose the image an environment runs by writing its tag into k8s/<environment>.
#   bash release.sh dev TAG       used by the publish workflow after each merge
#   bash release.sh staging       copy the tag now in dev
#   bash release.sh prod          copy the tag now in staging
# Pass a tag to staging or prod to release or roll back to that exact build.
# This only edits the file. Commit it and open a pull request.
set -euo pipefail
cd "$(dirname "$0")"

environment=${1:-}
tag=${2:-}
current_tag() { sed -nE 's/^ *newTag: *//p' "k8s/$1/kustomization.yaml"; }

case "$environment" in
  dev) ;;
  staging) tag=${tag:-$(current_tag dev)} ;;
  prod) tag=${tag:-$(current_tag staging)} ;;
  *) echo "Usage: release.sh dev TAG | staging [TAG] | prod [TAG]" >&2; exit 2 ;;
esac
if [[ ! "$tag" =~ ^[0-9a-f]{12}-[0-9]{8}T[0-9]{6}Z$ ]]; then
  echo "Expected a tag like a1b2c3d4e5f6-20260101T090000Z, got '$tag'" >&2
  exit 1
fi

file="k8s/$environment/kustomization.yaml"
sed -i.bak -E "s/^( *newTag: ).*/\1$tag/" "$file"
rm "$file.bak"
if [[ "$(current_tag "$environment")" != "$tag" ]]; then
  echo "$file must contain exactly one newTag line" >&2
  exit 1
fi
echo "$environment -> $tag"
