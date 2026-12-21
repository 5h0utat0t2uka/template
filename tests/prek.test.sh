#!/usr/bin/env bash
set -euo pipefail

# Exercise the packaged command in an isolated repository without fetching
# Semgrep registry rules or requiring a project runtime lock.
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
git -c user.name=Test -c user.email=test@example.invalid -c commit.gpgSign=false commit -qm fixtures

expect_finding() {
  local hook="$1" file="$2"
  if "$prek" "$hook" > "$tmp/log" 2>&1 || ! grep -Fq -- "$file" "$tmp/log"; then
    cat "$tmp/log" >&2
    echo "Expected $hook to flag $file" >&2
    exit 1
  fi
}

# No staged files and no merge in progress.
expect_finding betterleaks '-tracked marker.txt'
expect_finding check-merge-conflicts conflict.txt
expect_finding check-added-large-files large.bin

# Leave the same violations untracked and fix the working copies only.
for file in '-tracked marker.txt' conflict.txt large.bin; do
  mv -- "$file" "untracked-$file"
  printf 'clean\n' > "$file"
done
printf 'invalid: [\n' > .github/workflows/untracked.yml
"$prek" betterleaks check-merge-conflicts check-added-large-files detect-private-keys nixfmt zizmor
