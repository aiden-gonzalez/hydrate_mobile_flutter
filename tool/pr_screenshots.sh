#!/usr/bin/env bash
# Posts before/after screenshots of a pull request's screens as a comment on it, for reviewing
# visual changes without a device: tool/pr_screenshots.sh <PR number>
#
# Renders the screens in test/render_screens_test.dart on the PR's base branch ("before") and its
# head branch ("after"), and posts the ones that changed or are new. Both sides use the PR's own
# screen list and fake data when that compiles against the base branch's code, so differences come
# from the app; otherwise the base branch uses its own. Images are pushed to the pr-screenshots
# branch (separate from the code), and the comment is updated in place when run again.
#
# Needs gh (signed in), and flutter on PATH or in ~/development/flutter.
set -euo pipefail

pr="${1:?Usage: tool/pr_screenshots.sh <PR number>}"
repo_root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$repo_root"

if ! command -v flutter >/dev/null; then
  export PATH="$HOME/development/flutter/bin:$PATH"
fi

repo="$(gh repo view --json nameWithOwner -q .nameWithOwner)"
base_ref="$(gh pr view "$pr" --json baseRefName -q .baseRefName)"
head_ref="$(gh pr view "$pr" --json headRefName -q .headRefName)"
git fetch -q origin "$base_ref" "$head_ref"
base_sha="$(git rev-parse "origin/$base_ref")"
head_sha="$(git rev-parse "origin/$head_ref")"
echo "PR #$pr: $base_ref (${base_sha:0:7}) -> $head_ref (${head_sha:0:7})"

work="$(mktemp -d)"
cleanup() {
  for tree in "$work"/base "$work"/head "$work"/shots; do
    [ -d "$tree" ] && git worktree remove --force "$tree" >/dev/null 2>&1 || true
  done
  git branch -D pr-screenshots-new >/dev/null 2>&1 || true
  rm -rf "$work"
}
trap cleanup EXIT

# Renders the checkout in $1 into $2. Prints nothing and leaves $2 empty if the render test doesn't
# compile or isn't there.
render() {
  local tree="$1" out="$2"
  mkdir -p "$out"
  [ -f "$tree/test/render_screens_test.dart" ] || return 0
  (
    cd "$tree"
    # .env is gitignored but bundled as an asset
    [ -f .env ] || cp .env.example .env
    flutter pub get >/dev/null
    flutter test test/render_screens_test.dart --update-goldens --dart-define=RENDER_OUT="$out" >"$out.log" 2>&1 || true
  )
}

git worktree add -q --detach "$work/head" "$head_sha"
git worktree add -q --detach "$work/base" "$base_sha"

echo "Rendering after ($head_ref)..."
render "$work/head" "$work/after"

echo "Rendering before ($base_ref) with this PR's screen list..."
rm -rf "$work/base/test"
cp -r "$work/head/test" "$work/base/test"
render "$work/base" "$work/before"
if [ -z "$(ls "$work/before")" ]; then
  echo "This PR's screen list doesn't compile against $base_ref, using $base_ref's own..."
  rm -rf "$work/base/test" "$work/before"
  git -C "$work/base" checkout -q "$base_sha" -- test
  render "$work/base" "$work/before"
fi

# Sort the phone-size renders into changed, new and unchanged (small-phone renders are linked)
changed=() new=() unchanged=()
for after in "$work"/after/*_phone.png; do
  [ -e "$after" ] || continue
  name="$(basename "$after" _phone.png)"
  before="$work/before/${name}_phone.png"
  if [ ! -e "$before" ]; then
    new+=("$name")
  elif cmp -s "$before" "$after"; then
    unchanged+=("$name")
  else
    changed+=("$name")
  fi
done
echo "Changed: ${changed[*]:-none}. New: ${new[*]:-none}. Unchanged: ${unchanged[*]:-none}."

# Push the renders of changed and new screens to the pr-screenshots branch
if git fetch -q origin pr-screenshots 2>/dev/null; then
  git worktree add -q --detach "$work/shots" FETCH_HEAD
else
  git worktree add -q --detach "$work/shots" "$head_sha"
  git -C "$work/shots" checkout -q --orphan pr-screenshots-new
  git -C "$work/shots" rm -rqf .
  cat > "$work/shots/README.md" <<'EOF'
Screenshots for pull request reviews, posted by tool/pr_screenshots.sh. Not part of the app's code.
EOF
fi
dir="$work/shots/pr-$pr"
rm -rf "$dir"
for name in "${changed[@]}" "${new[@]}"; do
  for size in phone small; do
    for side in before after; do
      src="$work/$side/${name}_$size.png"
      if [ -e "$src" ]; then
        mkdir -p "$dir/$side"
        cp "$src" "$dir/$side/"
      fi
    done
  done
done
git -C "$work/shots" add -A
if git -C "$work/shots" diff --cached --quiet; then
  echo "Screenshots unchanged since the last run"
else
  git -C "$work/shots" commit -qm "Screenshots for #$pr at ${head_sha:0:7}"
  git -C "$work/shots" push -q origin HEAD:refs/heads/pr-screenshots
fi
shots_sha="$(git -C "$work/shots" rev-parse HEAD)"

# Image links pinned to the commit, so a re-run never shows a cached older image
url() { echo "https://raw.githubusercontent.com/$repo/$shots_sha/pr-$pr/$1/${2}_$3.png"; }
img() { echo "<img src=\"$(url "$1" "$2" phone)\" width=\"260\">"; }
small_links() {
  local links=""
  for side in before after; do
    if [ -e "$dir/$side/${1}_small.png" ]; then
      links="${links:+$links · }[$side]($(url "$side" "$1" small))"
    fi
  done
  echo "$links"
}

body="$work/comment.md"
{
  echo "<!-- pr-screenshots -->"
  echo "### Screenshots"
  echo
  echo "Rendered by \`tool/pr_screenshots.sh\` with fake backend data, at phone size (411×891). Before is \`$base_ref\`, after is this PR (${head_sha:0:7})."
  if [ ${#changed[@]} -gt 0 ]; then
    echo
    echo "#### Changed"
    echo
    echo "| Screen | Before | After |"
    echo "|---|---|---|"
    for name in "${changed[@]}"; do
      echo "| \`$name\`<br>small: $(small_links "$name") | $(img before "$name") | $(img after "$name") |"
    done
  fi
  if [ ${#new[@]} -gt 0 ]; then
    echo
    echo "#### New"
    echo
    echo "| Screen | After |"
    echo "|---|---|"
    for name in "${new[@]}"; do
      echo "| \`$name\`<br>small: $(small_links "$name") | $(img after "$name") |"
    done
  fi
  if [ ${#changed[@]} -eq 0 ] && [ ${#new[@]} -eq 0 ]; then
    echo
    echo "No visual changes in the rendered screens."
  fi
  if [ ${#unchanged[@]} -gt 0 ]; then
    echo
    echo "Unchanged: $(printf '`%s` ' "${unchanged[@]}")"
  fi
} > "$body"

# Update this tool's earlier comment on the PR if there is one, otherwise add one
comment_id="$(gh api "repos/$repo/issues/$pr/comments" --paginate \
  -q '[.[] | select(.body | startswith("<!-- pr-screenshots -->"))][0].id // empty')"
if [ -n "$comment_id" ]; then
  gh api -X PATCH "repos/$repo/issues/comments/$comment_id" -F body=@"$body" -q .html_url
else
  gh api -X POST "repos/$repo/issues/$pr/comments" -F body=@"$body" -q .html_url
fi
