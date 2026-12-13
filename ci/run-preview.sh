#!/usr/bin/env bash
# Build the current VoidGram Desktop and iOS changes on a separate GitHub
# branch. Both workflows keep their outputs in Actions, without a release.
set -euo pipefail
cd "$(dirname "$0")/.."
repo=neosay-dev/VoidGram
files=(
  desktop/FEATURES.md desktop/FEATURES.en.md
  desktop/patches/0001-voidgram.patch desktop/patches/0003-macos-mode.patch
  ci/run-preview.sh ci/required_port_sources.json ci/tests/test_chat_notice.py
  docs/FEATURES_1120_RU.md docs/releases/v27.8.9.md patches/voidgram-port.patch
)
git diff --check HEAD -- "${files[@]}"
git apply --numstat patches/voidgram-port.patch >/dev/null
python3 -m unittest discover -s ci/tests -p 'test_*.py'
if [[ ${1:-} == --check ]]; then exit 0; fi
if (( $# )); then echo "Usage: bash ci/run-preview.sh [--check]" >&2; exit 2; fi

case "$(git remote get-url --push origin)" in
  https://github.com/neosay-dev/VoidGram|https://github.com/neosay-dev/VoidGram.git|git@github.com:neosay-dev/VoidGram.git) ;;
  *) echo 'Unexpected push target for origin.' >&2; exit 1 ;;
esac
gh api "repos/$repo" --jq '.permissions.push' | grep -qx true
git fetch origin main
git merge-base --is-ancestor origin/main HEAD || {
  echo 'The local checkout is behind GitHub main. Update it before building.' >&2
  exit 1
}
for file in "${files[@]}"; do test -s "$file"; done
if ! git diff --quiet HEAD -- "${files[@]}" || [[ -n $(git ls-files --others --exclude-standard -- "${files[@]}") ]]; then
  identity=()
  if ! git var GIT_AUTHOR_IDENT >/dev/null 2>&1 || ! git var GIT_COMMITTER_IDENT >/dev/null 2>&1; then
    account=$(gh api user --jq '[.login, .id] | @tsv')
    read -r login uid <<< "$account"
    [[ $login =~ ^[a-zA-Z0-9-]+$ && $uid =~ ^[0-9]+$ ]] || {
      echo 'Could not determine the active GitHub account.' >&2
      exit 1
    }
    identity=(-c "user.name=$login" -c "user.email=$uid+$login@users.noreply.github.com")
  fi
  if [[ $(git branch --show-current) != build/voidgram-* ]]; then
    git switch -c "build/voidgram-$(date -u +%Y%m%d-%H%M%S)"
  fi
  git add -- "${files[@]}"
  git "${identity[@]}" commit --only -m "Desktop: matte macOS mode. iOS: remove legacy chat notice hooks" -- "${files[@]}"
fi
branch=$(git branch --show-current)
if [[ $branch != build/voidgram-* ]]; then
  branch="build/preview-$(git rev-parse --short=12 HEAD)"
fi
git push origin "HEAD:refs/heads/$branch"
gh workflow run desktop-linux.yml -R "$repo" --ref "$branch"
gh workflow run build.yml -R "$repo" --ref "$branch" -f configuration=release_arm64 -f native_build=true
printf 'https://github.com/%s/actions?query=branch%%3A%s\n' "$repo" "$branch"
