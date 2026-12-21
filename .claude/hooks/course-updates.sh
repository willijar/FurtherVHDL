#!/bin/sh
# SPDX-FileCopyrightText: 2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
# SPDX-License-Identifier: GPL-3.0-or-later
# Checks whether the public course repository has releases that this copy has not pulled yet (Linux/macOS;
# Windows uses course-updates.ps1).
#   sh .claude/hooks/course-updates.sh        tells the student (task check-updates)
#   sh .claude/hooks/course-updates.sh hook   tells the tutor (SessionStart hook); silent if up to date or offline
# The course's main branch is fetched into refs/remotes/course/main, the ref that "git remote add course" would use.
# Nothing else in the repository is changed.
repo=https://github.com/willijar/FurtherVHDL.git
ref=refs/remotes/course/main
mode=$1
say() { [ "$mode" = hook ] || printf '%s\n' "$@"; }

[ -n "$CLAUDE_PROJECT_DIR" ] && cd "$CLAUDE_PROJECT_DIR"
git rev-parse --verify -q HEAD >/dev/null 2>&1 || {
  say "This folder is not a git repository with commits yet, so there is nothing to compare with the course."
  exit 0
}
GIT_TERMINAL_PROMPT=0 git -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=15 \
  fetch -q --no-tags "$repo" "+refs/heads/main:$ref" >/dev/null 2>&1 || {
  say "Could not reach the course repository ($repo). Check your internet connection and try again."
  exit 0
}

# After the first pull the copy shares history with the course. Before it, the copy made with "Use this template"
# is a single commit with the same files as the release it was made from: find that release by its tree.
if git merge-base HEAD "$ref" >/dev/null 2>&1; then
  related=yes
  range="HEAD..$ref"
else
  related=no
  root=$(git rev-list --max-parents=0 HEAD | tail -n 1)
  tree=$(git rev-parse "$root^{tree}")
  start=$(git log --format='%H %T' "$ref" | awk -v t="$tree" '$2 == t { print $1; exit }')
  if [ -n "$start" ]; then range="$start..$ref"; else range=$ref; fi
fi
count=$(git rev-list --count "$range")
latest=$(git log -1 --format=%s "$ref")
if [ "$count" -eq 0 ]; then
  say "Your copy is up to date with the course (latest release: $latest)."
  exit 0
fi
notes=$(git log -n 10 --format='  - %s' "$range")
[ "$count" -gt 10 ] && notes="$notes
  - ... and $((count - 10)) earlier"
first=""
[ "$related" = no ] && first=" --allow-unrelated-histories"
add=""
git remote get-url course >/dev/null 2>&1 || add="git remote add course $repo
"

if [ "$mode" = hook ]; then
  addhint=""
  [ -n "$add" ] && addhint="\"git remote add course $repo\" (the first time only), then "
  cat <<EOF
Course update check (SessionStart hook): the public course repository has $count release(s) that the student's copy
does not have yet, newest first:
$notes
In your first reply, mention this once and briefly. Judge from these notes how much it matters: fixes to testbenches,
data, scripts or the Taskfile are worth pulling before the student goes on; captions, the tutor's video index and
workbook wording can wait. Point them to "Getting course updates" in README.md: commit their own work first, then
run $addhint"git pull --no-rebase$first course main".
Don't raise it again this session unless the student asks. Don't run the pull yourself unless they ask you to.
EOF
else
  cat <<EOF
The course has $count update(s) that your copy does not have yet, newest first:
$notes
To get them, commit your own work first, then run:
${add}git pull --no-rebase$first course main
"Getting course updates" in README.md explains what to do if git reports a conflict.
EOF
fi
exit 0
