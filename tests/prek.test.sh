#!/usr/bin/env bash
set -euo pipefail

# Exercise both entry points in an isolated repository.
repo_dir="$(cd "$(dirname "$0")/.." && pwd)"
prek="$(nix build --no-link --print-out-paths "$repo_dir#prek")/bin/prek"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export BETTERLEAKS_CONFIG="$tmp/rules.toml"
cat > "$BETTERLEAKS_CONFIG" <<'EOF'
[[rules]]
id = "fixture"
description = "Synthetic test marker"
regex = "PREK_FIXTURE_[0-9]{10}"
EOF

git init -q "$tmp/repo"
cd "$tmp/repo"
git config user.name Test
git config user.email test@example.invalid
git config commit.gpgSign false
printf '%s\n' PREK_FIXTURE_1234567890 > '-tracked marker.txt'
printf '%s\n' '<<<<<<< HEAD' > conflict.txt
dd if=/dev/zero of=large.bin bs=1024 count=501 2>/dev/null
printf 'true\n' > example.nix
mkdir -p .github/workflows
cat > .github/workflows/test.yml <<'EOF'
name: Test
on: push
permissions: {}
jobs:
  test:
    runs-on: ubuntu-24.04
    steps:
      - run: echo ok
EOF
git add .
git commit -qm fixtures

expect_finding() {
  local file="$1"
  shift
  if "$@" > "$tmp/log" 2>&1 || ! grep -Fq -- "$file" "$tmp/log"; then
    cat "$tmp/log" >&2
    echo "Expected $* to flag $file" >&2
    exit 1
  fi
}

# No staged files and no merge in progress.
expect_finding '-tracked marker.txt' "$prek" betterleaks
expect_finding conflict.txt "$prek" check-merge-conflicts
expect_finding large.bin "$prek" check-added-large-files

# Install the real commit hook in the fixture. Keep the test independent
# of the online Semgrep registry.
nix develop "$repo_dir" -c true
test -x .git/hooks/pre-commit
export PREK_SKIP=semgrep

# Existing violations and an unstaged hunk must not block a clean commit.
printf 'clean\n' > partial.txt
git add partial.txt
printf '%s\n' PREK_FIXTURE_1234567890 >> partial.txt
git commit -qm 'Commit only the clean hunk'
test "$(git show HEAD:partial.txt)" = clean
expect_finding partial.txt "$prek" betterleaks

# A clean working copy must not hide a violation in the index.
git add partial.txt
printf 'clean\n' > partial.txt
expect_finding partial.txt git commit -qm 'Reject a staged finding'
git restore --staged partial.txt

# Leave the same violations untracked and fix the working copies only.
for file in '-tracked marker.txt' conflict.txt large.bin; do
  mv -- "$file" "untracked-$file"
  printf 'clean\n' > "$file"
done
printf 'invalid: [\n' > .github/workflows/untracked.yml
"$prek" betterleaks check-merge-conflicts check-added-large-files detect-private-keys nixfmt zizmor
