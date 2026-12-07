#!/usr/bin/env zsh
set -euo pipefail

if (( $# != 1 )); then
  print -u2 "usage: ${0:t} <repo | owner/repo>"
  exit 64
fi

repo=$1
[[ $repo == */* ]] || repo="brzzdev/$repo"
ruleset="${0:A:h}/ruleset.json"

gh api --method PATCH "repos/$repo" --silent \
  -F allow_auto_merge=true \
  -F allow_merge_commit=false \
  -F allow_rebase_merge=false \
  -F allow_squash_merge=true \
  -F delete_branch_on_merge=true \
  -F has_discussions=false \
  -F has_issues=true \
  -F has_projects=false \
  -F has_wiki=false \
  -f squash_merge_commit_message=PR_BODY \
  -f squash_merge_commit_title=PR_TITLE

id=$(gh api --paginate "repos/$repo/rulesets?includes_parents=false" \
  --jq '.[] | select(.name == "Default") | .id')

if [[ -z $id ]]; then
  gh api --method POST "repos/$repo/rulesets" --input "$ruleset" --silent
  print "$repo: settings applied, Default ruleset created"
  exit
fi

# Status checks vary per repo, so an update keeps the ones already required.
existing=$(gh api "repos/$repo/rulesets/$id")
jq --argjson existing "$existing" \
  '.rules += [$existing.rules[] | select(.type == "required_status_checks")]' "$ruleset" \
  | gh api --method PUT "repos/$repo/rulesets/$id" --input - --silent
print "$repo: settings applied, Default ruleset updated"
