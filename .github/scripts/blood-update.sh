#!/usr/bin/env bash
# Bump the Blood toolchain and official packages, then open a renovate-style pull request.
set -euo pipefail

repo_root=$(cd "$(dirname "$0")/../.." && pwd)
cd "$repo_root"

: "${GH_TOKEN:?GH_TOKEN is required}"
: "${GITHUB_REPOSITORY:?GITHUB_REPOSITORY is required}"

target=${TARGET_VERSION:-}
if [ -z "$target" ]; then
    target=$(gh api repos/anomalyco/blood/releases/latest --jq .tag_name)
fi
target=${target#v}
if ! printf '%s\n' "$target" | grep -qE '^[0-9]+\.[0-9]+\.[0-9]+$'; then
    echo "Invalid Blood version: $target" >&2
    exit 1
fi

mapfile -t pins < <(grep -hoE 'refs/tags/v[0-9]+\.[0-9]+\.[0-9]+' package.lock video/package.lock | sed 's|.*/v||' | sort -u)
if [ "${#pins[@]}" -ne 1 ]; then
    echo "Expected one Blood version in the lockfiles, found: ${pins[*]:-none}" >&2
    exit 1
fi
current=${pins[0]}

if [ "$(printf '%s\n%s\n' "$current" "$target" | sort -V | tail -n 1)" = "$current" ]; then
    echo "Blood is already at $current (target $target)"
    exit 0
fi
echo "Updating Blood $current -> $target"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

gh release download "v$target" --repo anomalyco/blood \
    --pattern "blood-$target-linux-x86_64.tar.gz" \
    --pattern SHA256SUMS.txt --dir "$tmp"
(cd "$tmp" && grep -E "  blood-$target-linux-x86_64\.tar\.gz$" SHA256SUMS.txt | sha256sum -c -)
mkdir -p "$tmp/blood"
tar -xzf "$tmp/blood-$target-linux-x86_64.tar.gz" -C "$tmp/blood"
blood="$tmp/blood/blood"
[ -x "$blood" ] || { echo "Blood binary not found in the release archive" >&2; exit 1; }

tag_ref="refs/tags/v$target"
action_sha=$(git ls-remote https://github.com/anomalyco/blood.git "$tag_ref" "$tag_ref^{}" | awk '/\^\{\}$/ {print $1; exit}')
if [ -z "$action_sha" ]; then
    action_sha=$(git ls-remote https://github.com/anomalyco/blood.git "$tag_ref" | awk '{print $1; exit}')
fi
[ -n "$action_sha" ] || { echo "No commit found for tag v$target" >&2; exit 1; }

old_action_sha=$(git grep -hoE 'setup-blood@[0-9a-f]{40}' -- .github/workflows | head -n 1 | cut -d@ -f2 || true)
arm_old=$(grep -oE '[0-9a-f]{64}  blood\.tar\.gz' .github/workflows/release.yml | awk '{print $1}' | head -n 1 || true)
arm_new=$(awk -v asset="blood-$target-linux-arm64.tar.gz" '$2 == asset {print $1}' "$tmp/SHA256SUMS.txt")
[ -n "$arm_new" ] || { echo "No arm64 checksum for v$target" >&2; exit 1; }

while IFS= read -r file; do
    case "$file" in package.lock|video/package.lock) continue ;; esac
    sed -i "s/$current/$target/g" "$file"
done < <(git grep -l -e "$current" -- . || true)

if [ -n "$old_action_sha" ]; then
    while IFS= read -r file; do
        sed -i "s/$old_action_sha/$action_sha/g" "$file"
    done < <(git grep -l -e "$old_action_sha" -- .github/workflows || true)
fi

if [ -n "$arm_old" ]; then
    while IFS= read -r file; do
        sed -i "s/$arm_old/$arm_new/g" "$file"
    done < <(git grep -l -e "$arm_old" -- .github/workflows || true)
fi

for manifest in package.blood video/package.blood; do
    if grep -q 'toolchain:' "$manifest"; then
        sed -i -E "s/(toolchain:[[:space:]]*)\"[^\"]*\"/\1\"$target\"/" "$manifest"
    else
        awk -v v="$target" '{ print } /^[[:space:]]*entry:/ { print "    toolchain: \"" v "\"" }' "$manifest" > "$manifest.tmp"
        mv "$manifest.tmp" "$manifest"
    fi
done

"$blood" pkg update
(cd video && "$blood" pkg update)

checks=failed
if "$blood" pkg fetch && "$blood" check && "$blood" test && "$blood" build pearl.main -o "$tmp/pearl" &&
   (cd video && "$blood" pkg fetch && "$blood" check && "$blood" test); then
    checks=passed
fi

if [ "${DRY_RUN:-0}" = 1 ]; then
    echo "Dry run: checks $checks"
    git --no-pager diff --stat
    exit 0
fi

branch="renovate/anomalyco-blood-v$target"
git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
git checkout -B "$branch"
git add -u
git commit -m "chore(deps): update blood to v$target"
git push --force origin "HEAD:refs/heads/$branch"

if [ "$checks" = passed ]; then
    check_note="passed: `blood check`, `blood test`, `blood build pearl.main`, video `blood check` and `blood test`"
else
    check_note="failed; see the workflow log"
fi
body=$(cat <<EOF
Updates Blood from $current to $target.

Release notes: https://github.com/anomalyco/blood/releases/tag/v$target

Workflow checks: $check_note.
EOF
)
number=$(gh pr list --repo "$GITHUB_REPOSITORY" --head "$branch" --json number --jq '.[0].number // empty')
if [ -n "$number" ]; then
    gh pr edit "$number" --repo "$GITHUB_REPOSITORY" --title "chore(deps): update blood to v$target" --body "$body"
else
    gh pr create --repo "$GITHUB_REPOSITORY" --base main --head "$branch" --title "chore(deps): update blood to v$target" --body "$body"
fi

[ "$checks" = passed ] || exit 1
