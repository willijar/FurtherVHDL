# SPDX-FileCopyrightText: 2026 Dr. John A.R. Williams <j.a.r.williams@jarw.org.uk>
# SPDX-License-Identifier: GPL-3.0-or-later
# Checks whether the public course repository has releases that this copy has not pulled yet (Windows;
# Linux and macOS use course-updates.sh).
#   course-updates.ps1        tells the student (task check-updates)
#   course-updates.ps1 hook   tells the tutor (SessionStart hook); silent if up to date or offline
# The course's main branch is fetched into refs/remotes/course/main, the ref that "git remote add course" would use.
# Nothing else in the repository is changed.
param([string]$Mode = '')
$ErrorActionPreference = 'SilentlyContinue'
$repo = 'https://github.com/willijar/FurtherVHDL.git'
$ref = 'refs/remotes/course/main'
$hook = ($Mode -eq 'hook')
function Say([string]$text) { if (-not $hook) { Write-Output $text } }

if ($env:CLAUDE_PROJECT_DIR) { Set-Location $env:CLAUDE_PROJECT_DIR }
git rev-parse --verify -q HEAD *> $null
if ($LASTEXITCODE -ne 0) {
  Say 'This folder is not a git repository with commits yet, so there is nothing to compare with the course.'
  exit 0
}
$env:GIT_TERMINAL_PROMPT = '0'
git -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=15 fetch -q --no-tags $repo "+refs/heads/main:$ref" *> $null
if ($LASTEXITCODE -ne 0) {
  Say "Could not reach the course repository ($repo). Check your internet connection and try again."
  exit 0
}

# After the first pull the copy shares history with the course. Before it, the copy made with "Use this template"
# is a single commit with the same files as the release it was made from: find that release by its tree.
git merge-base HEAD $ref *> $null
$related = ($LASTEXITCODE -eq 0)
if ($related) {
  $range = "HEAD..$ref"
} else {
  $root = @(git rev-list --max-parents=0 HEAD)[-1]
  $tree = git rev-parse "$root^{tree}"
  $start = @(git log --format='%H %T' $ref | Where-Object { ($_ -split ' ')[1] -eq $tree })[0]
  if ($start) { $range = ($start -split ' ')[0] + "..$ref" } else { $range = $ref }
}
$count = [int](git rev-list --count $range)
$latest = git log -1 --format=%s $ref
if ($count -eq 0) {
  Say "Your copy is up to date with the course (latest release: $latest)."
  exit 0
}
$notes = @(git log -n 10 --format='  - %s' $range)
if ($count -gt 10) { $notes += "  - ... and $($count - 10) earlier" }
$notes = $notes -join "`n"
$first = if ($related) { '' } else { ' --allow-unrelated-histories' }
git remote get-url course *> $null
$needRemote = ($LASTEXITCODE -ne 0)

if ($hook) {
  $addhint = if ($needRemote) { "`"git remote add course $repo`" (the first time only), then " } else { '' }
  Write-Output @"
Course update check (SessionStart hook): the public course repository has $count release(s) that the student's copy
does not have yet, newest first:
$notes
In your first reply, mention this once and briefly. Judge from these notes how much it matters: fixes to testbenches,
data, scripts or the Taskfile are worth pulling before the student goes on; captions, the tutor's video index and
workbook wording can wait. Point them to "Getting course updates" in README.md: commit their own work first, then
run $addhint"git pull --no-rebase$first course main".
Don't raise it again this session unless the student asks. Don't run the pull yourself unless they ask you to.
"@
} else {
  $add = if ($needRemote) { "git remote add course $repo`n" } else { '' }
  Write-Output @"
The course has $count update(s) that your copy does not have yet, newest first:
$notes
To get them, commit your own work first, then run:
${add}git pull --no-rebase$first course main
"Getting course updates" in README.md explains what to do if git reports a conflict.
"@
}
exit 0
