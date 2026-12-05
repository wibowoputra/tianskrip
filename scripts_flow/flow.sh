#!/usr/bin/env bash
set -euo pipefail

# ============================================================
# TEAM FLOW V2
#
# Philosophy:
#
#   START
#     ↓
#   WORK + COMMIT
#     ↓
#   SYNC
#     ↓
#   VALIDATE
#     ↓
#   PUBLISH
#     ↓
#   INTEGRATE
#     ↓
#   GITLAB MERGE REQUEST / POLICY
#
# Core rule:
#
#   Validate → Explain → Confirm → Execute → Verify → Next
#
# Shared branches (main/develop) are NEVER merged/pushed by
# "integrate". GitLab remains the integration authority.
# ============================================================


# ============================================================
# CONFIGURATION
# ============================================================

MAIN_BRANCH="${FLOW_MAIN_BRANCH:-main}"
RELEASE_MONTH_BRANCH="${FLOW_RELEASE_MONTH_BRANCH:-release-202612}"
INTEGRATION_BRANCH="${FLOW_INTEGRATION_BRANCH:-develop}"
REMOTE="${FLOW_REMOTE:-origin}"

# Set FLOW_AUTO_OPEN_MR=false if browser auto-open is unwanted.
AUTO_OPEN_MR="${FLOW_AUTO_OPEN_MR:-true}"

JIRA_BASE_URL="${FLOW_JIRA_BASE_URL:-}"
JIRA_PROJECT_KEY="${FLOW_JIRA_PROJECT_KEY:-}"
JIRA_USER="${FLOW_JIRA_USER:-}"
JIRA_TOKEN="${FLOW_JIRA_TOKEN:-}"
JIRA_RELEASE_PREFIX="${FLOW_JIRA_RELEASE_PREFIX:-}"  # ← ADD THIS
JIRA_RELEASE_FORMAT="${FLOW_JIRA_RELEASE_FORMAT:-prefix_id_date_version}"  # ← ADD THIS
# ============================================================
# OUTPUT
# ============================================================

info() {
  printf '\n[%s] %s\n' "$1" "$2"
}

success() {
  printf '\n✓ %s\n' "$*"
}

warn() {
  printf '\nWARNING: %s\n' "$*" >&2
}

die() {
  printf '\nERROR: %s\n' "$*" >&2
  exit 1
}

separator() {
  printf '%s\n' "============================================================"
}

header() {
  printf '\n' >&2
  separator
  printf '  %s\n' "$1"
  separator
}

next_step() {
  printf '\nNext recommended action:\n  %s\n\n' "$1"
}


# ============================================================
# BASIC GIT HELPERS
# ============================================================

require_repo() {
  git rev-parse --git-dir >/dev/null 2>&1 ||
    die "Run this command inside a Git repository."
}

require_clean() {
  git diff --quiet &&
  git diff --cached --quiet ||
    die "Working tree is not clean. Commit or stash changes first."
}

current_branch() {
  git branch --show-current
}

fetch() {
  info "FETCH" "Refreshing $REMOTE branch state"
  git fetch "$REMOTE" --prune
}

exists_remote() {
  git show-ref --verify --quiet "refs/remotes/$REMOTE/$1"
}

require_remote_branch() {
  local branch="$1"

  git ls-remote \
    --exit-code \
    --heads \
    "$REMOTE" \
    "$branch" >/dev/null 2>&1 ||
    die "$REMOTE/$branch does not exist. Publish the branch first."
}

exists_local() {
  git show-ref --verify --quiet "refs/heads/$1"
}

checkout_remote_branch() {
  local branch="$1"

  if exists_local "$branch"; then
    git switch "$branch"
  elif exists_remote "$branch"; then
    git switch --track "$REMOTE/$branch"
  else
    die "Branch $branch does not exist."
  fi
}

require_branch_type() {
  local expected="$1"
  local branch

  branch="$(current_branch)"

  [[ "$branch" == "$expected"/* ]] ||
    die "Command must run from $expected/* (current: $branch)"
}

remote_url() {
  git remote get-url "$REMOTE"
}

# ============================================================
# VERSION
# ============================================================

validate_semver() {
  local version="$1"
  [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
}


latest_production_version() {
  local latest

  latest="$(
    git ls-remote --tags "$REMOTE" 'refs/tags/v*' |
      awk '{print $2}' |
      sed 's#refs/tags/##' |
      grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' |
      sed 's/^v//' |
      sort -V |
      tail -1
  )"

  [[ -n "$latest" ]] ||
    die "No stable production SemVer tag found on $REMOTE."

  printf '%s' "$latest"
}


bump_version() {
  local version="$1"
  local type="$2"

  validate_semver "$version" ||
    die "Invalid semantic version: $version"

  local major minor patch
  IFS='.' read -r major minor patch <<< "$version"

  case "$type" in
    major)
      printf '%d.0.0' "$((major + 1))"
      ;;
    minor)
      printf '%d.%d.0' "$major" "$((minor + 1))"
      ;;
    patch)
      printf '%d.%d.%d' "$major" "$minor" "$((patch + 1))"
      ;;
    *)
      die "Unknown version bump: $type"
      ;;
  esac
}


resolve_release_version() {
  local requested="$1"

  case "$requested" in
    major|minor|patch)
      local current
      current="$(latest_production_version)"
      bump_version "$current" "$requested"
      ;;

    *)
      validate_semver "$requested" ||
        die "Version must be major, minor, patch, or X.Y.Z."

      printf '%s' "$requested"
      ;;
  esac
}


version_cmd() {
  fetch >/dev/null

  local current
  current="$(latest_production_version)"

  header "VERSION STATUS"

  printf '\nCurrent production\n'
  printf '  v%s\n' "$current"

  printf '\nNext semantic versions\n'
  printf '  patch  → %s\n' "$(bump_version "$current" patch)"
  printf '  minor  → %s\n' "$(bump_version "$current" minor)"
  printf '  major  → %s\n' "$(bump_version "$current" major)"

  printf '\n' >&2
}


# ============================================================
# CONFIRMATION
# ============================================================

confirm_yes_no() {
  local message="${1:-Continue?}"
  local answer

  printf '\n%s [y/N]: ' "$message"
  read -r answer

  case "$answer" in
    y|Y|yes|YES|Yes)
      return 0
      ;;
    *)
      printf '\nCancelled. No action was performed.\n'
      return 1
      ;;
  esac
}

confirm_exact() {
  local expected="$1"
  local message="$2"
  local answer

  printf '\n%s\n' "$message"
  printf 'Type "%s" to continue: ' "$expected"

  read -r answer

  if [[ "$answer" != "$expected" ]]; then
    printf '\nConfirmation does not match.\n'
    printf 'Operation cancelled.\n'
    return 1
  fi
}

# ============================================================
# REMOTE / PUBLISH HELPERS
# ============================================================

branch_is_published() {
  local branch="$1"

  exists_remote "$branch"
}

branch_ahead_of_remote() {
  local branch="$1"

  if ! exists_remote "$branch"; then
    return 0
  fi

  [[ "$(git rev-list --count "$REMOTE/$branch..$branch")" -gt 0 ]]
}

branch_behind_remote() {
  local branch="$1"

  if ! exists_remote "$branch"; then
    return 1
  fi

  [[ "$(git rev-list --count "$branch..$REMOTE/$branch")" -gt 0 ]]
}


# ============================================================
# ANCESTRY / CONTAMINATION GUARDS
# ============================================================

#
# Feature policy:
#
#   feature/* starts from main.
#
# We explicitly detect merge commits inside the feature whose
# non-first-parent history comes from develop but not main.
#
# NOTE:
# Git cannot perfectly identify provenance after arbitrary
# cherry-pick/rebase operations because commit identities change.
# This guard is primarily designed to prevent accidental:
#
#   git merge develop
#
# into feature branches.
#

#detect_feature_develop_merge() {
#  local branch="$1"
#  local merge_commit
#  local parents
#  local parent
#  local first_parent
#  local found=0
#
#  while read -r merge_commit; do
#    [[ -n "$merge_commit" ]] || continue
#
#    parents="$(git show -s --format='%P' "$merge_commit")"
#
#    first_parent=""
#    for parent in $parents; do
#
#      if [[ -z "$first_parent" ]]; then
#        first_parent="$parent"
#        continue
#      fi
#
#      if git merge-base --is-ancestor \
#          "$parent" "$REMOTE/$INTEGRATION_BRANCH" 2>/dev/null &&
#         ! git merge-base --is-ancestor \
#          "$parent" "$REMOTE/$MAIN_BRANCH" 2>/dev/null; then
#
#        if [[ "$found" -eq 0 ]]; then
#          printf '\nForbidden integration history detected:\n'
#        fi
#
#        printf '  %s  %s\n' \
#          "$merge_commit" \
#          "$(git show -s --format='%s' "$merge_commit")"
#
#        found=1
#      fi
#    done
#
#  done < <(
#    git rev-list \
#      --merges \
#      "$branch" \
#      --not "$REMOTE/$MAIN_BRANCH"
#  )
#
#  [[ "$found" -eq 0 ]]
#}
detect_feature_develop_merge() {

  local branch="$1"
  local base="$2"
  local matches

  matches="$(
    git log \
      --first-parent \
      --merges \
      --format='%H  %s' \
      "$REMOTE/$base..$branch" |
      grep -Ei \
      "origin/${INTEGRATION_BRANCH}|Merge branch '${INTEGRATION_BRANCH}'" ||
      true
  )"

  if [[ -n "$matches" ]]; then

    printf '\nForbidden integration history detected:\n'
    printf '%s\n' "$matches"

    return 1
  fi

  return 0
}

# ============================================================
# MERGE SIMULATION
#
# Uses a temporary Git worktree.
# Current developer branch is NEVER modified.
# ============================================================

SIMULATION_CONFLICT_FILES=""

simulate_merge() {
  local source="$1"
  local target="$2"

  local tmp_dir
  local result=0

  SIMULATION_CONFLICT_FILES=""

  tmp_dir="$(mktemp -d "${TMPDIR:-/tmp}/team-flow.XXXXXX")"

  cleanup_simulation() {
    git worktree remove --force "$tmp_dir" >/dev/null 2>&1 || true
    rm -rf "$tmp_dir" >/dev/null 2>&1 || true
  }

  trap cleanup_simulation RETURN

  git worktree add \
    --detach \
    "$tmp_dir" \
    "$target" \
    >/dev/null 2>&1 ||
    die "Unable to create temporary validation worktree."

  (
    cd "$tmp_dir"

    if git merge \
      --no-commit \
      --no-ff \
      "$source" \
      >/dev/null 2>&1; then

      git merge --abort >/dev/null 2>&1 || true
      exit 0
    fi

    git diff \
      --name-only \
      --diff-filter=U \
      > .flow-conflicts || true

    git merge --abort >/dev/null 2>&1 || true
    exit 1

  ) || result=$?

  if [[ -f "$tmp_dir/.flow-conflicts" ]]; then
    SIMULATION_CONFLICT_FILES="$(cat "$tmp_dir/.flow-conflicts")"
  fi

  cleanup_simulation
  trap - RETURN

  return "$result"
}


# ============================================================
# CONFLICT ASSISTANT
# ============================================================

create_resolution_branch() {
  local source="$1"
  local target="$2"

  local safe_source
  local safe_target
  local resolution
  local counter=1

  safe_source="${source//\//-}"
  safe_target="${target//\//-}"

  while true; do
    resolution="resolution/${safe_source}-${safe_target}-$(printf '%03d' "$counter")"

    if ! exists_local "$resolution" &&
       ! exists_remote "$resolution"; then
      break
    fi

    counter=$((counter + 1))
  done

  header "CONFLICT RESOLUTION WORKSPACE"

  printf '\nSource:\n  %s\n' "$source"
  printf '\nTarget:\n  %s\n' "$target"
  printf '\nResolution branch:\n  %s\n' "$resolution"

  printf '\nThe original source branch will NOT be modified.\n'

  confirm_yes_no "Create resolution branch?" || return 1

  #
  # Resolution branch starts from target.
  #
  git switch --detach "$REMOTE/$target"
  git switch -c "$resolution"

  set +e
  git merge \
    --no-ff \
    "$REMOTE/$source" \
    -m "resolution: $source into $target"
  local merge_result=$?
  set -e

  if [[ "$merge_result" -ne 0 ]]; then
    printf '\nResolution workspace created with conflicts.\n\n'
    printf 'Resolve the files, then:\n\n'
    printf '  git add <resolved-files>\n'
    printf '  git commit\n\n'
    printf 'After resolution:\n\n'
    printf '  ./scripts/flow.sh resolution validate\n'
    printf '  ./scripts/flow.sh resolution publish\n\n'
    return 0
  fi

  success "Resolution branch created without remaining conflicts."
}

conflict_assistant() {
  local source="$1"
  local target="$2"
  local selection

  header "INTEGRATION CONFLICT DETECTED"

  printf '\nSource:\n  %s\n' "$source"
  printf '\nTarget:\n  %s\n' "$target"

  printf '\nConflicting files:\n'

  if [[ -n "$SIMULATION_CONFLICT_FILES" ]]; then
    while read -r file; do
      [[ -n "$file" ]] && printf '  ✗ %s\n' "$file"
    done <<< "$SIMULATION_CONFLICT_FILES"
  else
    printf '  Conflict details unavailable.\n'
  fi

  printf '\nNo existing branch has been modified.\n'

  printf '\nHow do you want to continue?\n\n'
  printf '  [1] Create conflict-resolution branch\n'
  printf '  [2] Show conflict details\n'
  printf '  [3] Handle manually\n'
  printf '  [4] Cancel\n\n'

  printf 'Select [1-4]: '
  read -r selection

  case "$selection" in

    1)
      create_resolution_branch "$source" "$target"
      ;;

    2)
      printf '\nConflicting files:\n\n'

      if [[ -n "$SIMULATION_CONFLICT_FILES" ]]; then
        printf '%s\n' "$SIMULATION_CONFLICT_FILES"
      else
        printf 'Conflict details unavailable.\n'
      fi

      printf '\nNo changes were made.\n'
      ;;

    3)
      printf '\nNo changes were made.\n'
      printf '\nResolve manually and run validation again.\n'
      ;;

    *)
      printf '\nCancelled.\n'
      ;;
  esac
}


# ============================================================
# VALIDATORS
# ============================================================

validate_feature_from() {
  local branch="$1"
  local base="$2"
  local target="$3"

  [[ "$branch" == feature/* ]] ||
    die "Feature validation requires feature/* (current: $branch)"

  require_clean
  fetch
  require_remote_branch "$branch"

  header "FEATURE VALIDATION"

  printf '\nFeature:\n  %s\n' "$branch"
  printf '\nBaseline:\n  %s/%s\n' "$REMOTE" "$base"
  printf '\nIntegration target:\n  %s/%s\n\n' "$REMOTE" "$target"

  printf 'Repository checks\n'
  printf '  ✓ Working tree clean\n'
  printf '  ✓ Branch naming valid\n'
  printf '  ✓ Remote references refreshed\n'

  if ! git merge-base --is-ancestor \
      "$REMOTE/$base" \
      "$branch"; then

    warn "Feature is not synchronized with latest $base."
    printf '  ✗ Latest %s is not contained in feature history\n' "$base"
    return 1
  fi

  printf '  ✓ Latest %s baseline included\n' "$base"

  printf '\nHistory checks\n'

  if ! detect_feature_develop_merge "$branch" "$base"; then
    printf '\n  ✗ develop history contamination detected\n'
    printf '\nPolicy:\n'
    printf '  feature/* must NOT merge %s.\n' "$INTEGRATION_BRANCH"
    printf '\nValidation FAILED.\n'
    return 1
  fi

  printf '  ✓ No forbidden %s merge detected\n' "$INTEGRATION_BRANCH"

  printf '\nIntegration simulation\n'

  if simulate_merge "$branch" "$REMOTE/$target"; then
    printf '  ✓ %s → %s is mechanically compatible\n' \
      "$branch" "$target"
  else
    printf '  ✗ Merge conflict detected\n'
    conflict_assistant "$branch" "$target"
    return 1
  fi

  printf '\nRESULT\n'
  printf '  READY FOR PUBLISH / INTEGRATION\n'

  return 0
}

validate_feature() {
  local branch="${1:-$(current_branch)}"

  validate_feature_from "$branch" "$MAIN_BRANCH" "$INTEGRATION_BRANCH"
}

validate_release_month_feature() {
  local branch="${1:-$(current_branch)}"

  validate_feature_from "$branch" "$RELEASE_MONTH_BRANCH" "$RELEASE_MONTH_BRANCH"
}


validate_release() {
  local branch="${1:-$(current_branch)}"

  [[ "$branch" == release/* ]] ||
    die "Release validation requires release/* (current: $branch)"

  require_clean
  fetch

  header "RELEASE VALIDATION"

  printf '\nRelease:\n  %s\n' "$branch"
  printf '\nBaseline / target:\n  %s/%s\n\n' "$REMOTE" "$MAIN_BRANCH"

  printf 'Repository checks\n'
  printf '  ✓ Working tree clean\n'
  printf '  ✓ Branch naming valid\n'
  printf '  ✓ Remote references refreshed\n'

  if ! git merge-base --is-ancestor \
      "$REMOTE/$MAIN_BRANCH" \
      "$branch"; then

    printf '  ✗ Latest %s is not included\n' "$MAIN_BRANCH"
    printf '\nRun:\n'
    printf '  ./scripts/flow.sh release sync\n'
    return 1
  fi

  printf '  ✓ Latest %s included\n' "$MAIN_BRANCH"

  printf '\nIntegration simulation\n'

  if simulate_merge "$branch" "$REMOTE/$MAIN_BRANCH"; then
    printf '  ✓ %s → %s is mechanically compatible\n' \
      "$branch" "$MAIN_BRANCH"
  else
    printf '  ✗ Merge conflict detected\n'
    conflict_assistant "$branch" "$MAIN_BRANCH"
    return 1
  fi

  printf '\nRESULT\n'
  printf '  RELEASE CANDIDATE VALID\n'

  return 0
}


validate_hotfix() {
  local branch="${1:-$(current_branch)}"

  [[ "$branch" == hotfix/* ]] ||
    die "Hotfix validation requires hotfix/* (current: $branch)"

  require_clean
  fetch

  header "HOTFIX VALIDATION"

  printf '\nHotfix:\n  %s\n' "$branch"
  printf '\nProduction baseline:\n  %s/%s\n\n' "$REMOTE" "$MAIN_BRANCH"

  if ! git merge-base --is-ancestor \
      "$REMOTE/$MAIN_BRANCH" \
      "$branch"; then

    printf '  ✗ Latest production baseline not included\n'
    printf '\nRun:\n'
    printf '  ./scripts/flow.sh hotfix sync\n'
    return 1
  fi

  printf '  ✓ Latest production baseline included\n'

  if simulate_merge "$branch" "$REMOTE/$MAIN_BRANCH"; then
    printf '  ✓ No integration conflict with %s\n' "$MAIN_BRANCH"
  else
    printf '  ✗ Merge conflict detected\n'
    conflict_assistant "$branch" "$MAIN_BRANCH"
    return 1
  fi

  printf '\nRESULT\n'
  printf '  HOTFIX VALID\n'
}

# ============================================================
# BRANCH QUICK NAVIGATION
# ============================================================

list_recent_branches() {
  local type="$1"
  local limit="${2:-5}"

  fetch >/dev/null 2>&1 || true

  git for-each-ref \
    --sort=-committerdate \
    --format='%(refname:lstrip=3)' \
    "refs/remotes/$REMOTE/$type/*" |
    head -n "$limit"
}

branch_list() {
  local type="$1"

  header "LATEST ${type^^} BRANCHES"

  local count=1

  while IFS= read -r branch; do
    [[ -n "$branch" ]] || continue

    printf '  [%d] %s\n' "$count" "$branch"

    count=$((count + 1))
  done < <(list_recent_branches "$type")

  printf '\n' >&2
}

branch_switch() {
  local type="$1"

  require_clean

  local current
  current="$(current_branch)"

  local branches=()

  while IFS= read -r branch; do

    [[ -n "$branch" ]] || continue

    [[ "$branch" == "$current" ]] && continue

    branches+=("$branch")

  done < <(list_recent_branches "$type")

  [[ ${#branches[@]} -gt 0 ]] ||
    die "No $type branches found."

  header "SWITCH ${type^^}"

  printf '\nCurrent:\n'
  printf '  %s\n\n' "$current"

  local i=1

  for branch in "${branches[@]}"; do
    printf '  [%d] %s\n' "$i" "$branch"
    i=$((i + 1))
  done

  printf '\nSelect %s [1-%d]: ' \
    "$type" \
    "${#branches[@]}"

  local selection
  read -r selection

  [[ "$selection" =~ ^[0-9]+$ ]] ||
    die "Invalid selection."

  (( selection >= 1 &&
     selection <= ${#branches[@]} )) ||
    die "Selection out of range."

  local target="${branches[$((selection - 1))]}"

  printf '\nTarget:\n'
  printf '  %s\n' "$target"

  confirm_yes_no "Switch branch?" || return 0

  checkout_remote_branch "$target"

  success "Now on $target"
}


# ============================================================
# FEATURE
# ============================================================
feature_list() {
  branch_list feature
}

feature_switch() {
  branch_switch feature
}
feature_start_from() {
  local name="$1"
  local base="$2"
  local next="$3"

  [[ -n "$name" ]] ||
    die "Usage: flow feature start <name>"

  require_clean
  fetch

  local branch="feature/$name"

  exists_local "$branch" &&
    die "$branch already exists locally."

  exists_remote "$branch" &&
    die "$branch already exists remotely."

  header "START FEATURE"

  printf '\nFeature:\n  %s\n' "$branch"
  printf '\nBase:\n  %s/%s\n' "$REMOTE" "$base"

  confirm_yes_no "Create feature branch?" || return 0

  checkout_remote_branch "$base"
  git pull --ff-only "$REMOTE" "$base"

  git switch -c "$branch"

  success "Feature ready: $branch"
  next_step "Code + commit, then: ./scripts/flow.sh $next"
}

feature_start() {
  feature_start_from "${1:-}" "$MAIN_BRANCH" "feature sync"
}

feature_sync_from() {
  local base="$1"
  local next="$2"

  require_clean
  require_branch_type "feature"

  local branch
  branch="$(current_branch)"

  fetch

  header "FEATURE SYNC"

  printf '\nFeature:\n  %s\n' "$branch"
  printf '\nBaseline:\n  %s/%s\n' "$REMOTE" "$base"
  printf '\nStrategy:\n  rebase\n'

  confirm_yes_no "Synchronize feature with latest $base?" ||
    return 0

  git rebase "$REMOTE/$base"

  success "Feature synchronized."
  next_step "./scripts/flow.sh $next"
}

feature_sync() {
  feature_sync_from "$MAIN_BRANCH" "feature validate"
}

feature_release_month_start() {
  feature_start_from "${1:-}" "$RELEASE_MONTH_BRANCH" "feature_release_month sync"
}

feature_release_month_sync() {
  feature_sync_from "$RELEASE_MONTH_BRANCH" "feature validate"
}


feature_publish() {
  require_clean
  require_branch_type "feature"

  local branch
  branch="$(current_branch)"

  #
  # Mandatory internal validation.
  #
  validate_feature "$branch" || die "Feature validation failed."

  header "FEATURE PUBLISH"

  printf '\nFeature:\n  %s\n' "$branch"
  printf '\nRemote:\n  %s\n' "$REMOTE"

  if exists_remote "$branch"; then
    printf '\nMode:\n  --force-with-lease\n'
  else
    printf '\nMode:\n  new remote branch\n'
  fi

  confirm_yes_no "Publish feature?" || return 0

  if exists_remote "$branch"; then
    git push --force-with-lease "$REMOTE" "$branch"
  else
    git push -u "$REMOTE" "$branch"
  fi

  success "Published $branch"
  next_step "./scripts/flow.sh feature integrate"
}

feature_release_month_validate() {
  require_clean
  require_branch_type "feature"

  validate_release_month_feature "$(current_branch)"
}

feature_release_month_publish() {
  require_clean
  require_branch_type "feature"

  local branch
  branch="$(current_branch)"

  validate_release_month_feature "$branch" ||
    die "Feature validation failed."

  header "FEATURE_RELEASE_MONTH PUBLISH"

  printf '\nFeature:\n  %s\n' "$branch"
  printf '\nRemote:\n  %s\n' "$REMOTE"

  if exists_remote "$branch"; then
    printf '\nMode:\n  --force-with-lease\n'
  else
    printf '\nMode:\n  new remote branch\n'
  fi

  confirm_yes_no "Publish feature?" || return 0

  if exists_remote "$branch"; then
    git push --force-with-lease "$REMOTE" "$branch"
  else
    git push -u "$REMOTE" "$branch"
  fi

  success "Published $branch"
  next_step "./scripts/flow.sh feature_release_month integrate"
}

feature_integrate() {
  require_clean
  require_branch_type "feature"

  local branch
  branch="$(current_branch)"

  validate_feature "$branch" ||
    die "Feature validation failed."

  branch_is_published "$branch" ||
    die "$branch is not published. Run feature publish first."

  branch_ahead_of_remote "$branch" &&
    die "Local branch contains unpublished commits. Run feature publish first."

  header "FEATURE INTEGRATION REQUEST"

  printf '\nSource:\n  %s\n' "$branch"
  printf '\nTarget:\n  %s\n' "$INTEGRATION_BRANCH"

  printf '\nAction:\n'
  printf '  CREATE MERGE REQUEST\n'

  printf '\nImportant:\n'
  printf '  This command will NOT merge into %s.\n' "$INTEGRATION_BRANCH"
  printf '  GitLab remains the integration authority.\n'
  printf '  Source branch should NOT be deleted after merge.\n'

  confirm_yes_no "Continue to Merge Request?" || return 0

  open_merge_request "$branch" "$INTEGRATION_BRANCH"

  success "Feature is ready for GitLab integration."
}

feature_release_month_integrate() {
  require_clean
  require_branch_type "feature"

  local branch
  branch="$(current_branch)"

  validate_release_month_feature "$branch" ||
    die "Feature validation failed."

  branch_is_published "$branch" ||
    die "$branch is not published. Run feature_release_month publish first."

  branch_ahead_of_remote "$branch" &&
    die "Local branch contains unpublished commits. Run feature_release_month publish first."

  header "FEATURE_RELEASE_MONTH INTEGRATION REQUEST"

  printf '\nSource:\n  %s\n' "$branch"
  printf '\nTarget:\n  %s\n' "$INTEGRATION_BRANCH"

  printf '\nAction:\n'
  printf '  CREATE MERGE REQUEST\n'

  printf '\nImportant:\n'
  printf '  This command will NOT merge into %s.\n' "$INTEGRATION_BRANCH"
  printf '  GitLab remains the integration authority.\n'
  printf '  Source branch should NOT be deleted after merge.\n'

  confirm_yes_no "Continue to Merge Request?" || return 0

  open_merge_request "$branch" "$INTEGRATION_BRANCH"

  success "Feature is ready for GitLab integration."
}

feature_release_month_mr() {
  require_branch_type "feature"

  local branch
  branch="$(current_branch)"

  branch_is_published "$branch" ||
    die "$branch is not published. Run feature_release_month publish first."

  header "FEATURE_RELEASE_MONTH MERGE REQUEST"

  printf '\nSource:\n  %s\n' "$branch"
  printf '\nTarget:\n  %s\n' "$RELEASE_MONTH_BRANCH"

  confirm_yes_no "Open Merge Request?" || return 0

  open_merge_request "$branch" "$RELEASE_MONTH_BRANCH"

  success "Merge request prepared: $branch → $RELEASE_MONTH_BRANCH"
}


# ============================================================
# RELEASE
# ============================================================

release_start() {
  local requested="${1:-}"

  [[ -n "$requested" ]] ||
    die "Usage: flow release start <major|minor|patch|version>"

  require_clean
  fetch

  local version
  version="$(resolve_release_version "$requested")"

  local branch="release/$version"

  exists_local "$branch" &&
    die "$branch already exists locally."

  exists_remote "$branch" &&
    die "$branch already exists remotely."

  header "START RELEASE"

  printf '\nRelease:\n  %s\n' "$branch"
  printf '\nBase:\n  %s/%s\n' "$REMOTE" "$MAIN_BRANCH"

  printf '\nPolicy:\n'
  printf '  Only explicitly selected features enter this release.\n'

  if [[ "$requested" =~ ^(major|minor|patch)$ ]]; then
    printf '\nVersion strategy:\n'
    printf '  %s\n' "$requested"

    printf '\nCurrent production:\n'
    printf '  v%s\n' "$(latest_production_version)"

    printf '\nResolved version:\n'
    printf '  %s\n' "$version"
  else
    printf '\nVersion strategy:\n'
    printf '  explicit\n'
  fi

  confirm_yes_no "Create release branch?" || return 0

  checkout_remote_branch "$MAIN_BRANCH"
  git pull --ff-only "$REMOTE" "$MAIN_BRANCH"

  git switch -c "$branch"

  success "Release ready locally: $branch"
  next_step "./scripts/flow.sh release add <feature-name>"
}


release_add() {
  local change="${1:-}"

  [[ -n "$change" ]] ||
    die "Usage: flow release add <feature|hotfix-name>"

  require_clean
  require_branch_type "release"

  local release
  release="$(current_branch)"

  case "$change" in
    feature/*|hotfix/*)
      ;;
    *)
      change="feature/$change"
      ;;
  esac

  fetch
  require_remote_branch "$change"

  local change_type="FEATURE"
  [[ "$change" == hotfix/* ]] &&
    change_type="HOTFIX"

  header "RELEASE ADD"

  printf '\nRelease:\n  %s\n' "$release"
  printf '\nChange:\n  %s\n' "$change"
  printf '\nType:\n  %s\n' "$change_type"

  printf '\nImpact:\n'
  printf '  This change WILL BE INCLUDED in the release candidate.\n'
  printf '  Changes not explicitly added remain excluded.\n'

  confirm_yes_no "Add this change to $release?" || return 0

  if ! git merge \
      --no-ff \
      "$REMOTE/$change" \
      -m "release: include $change"; then

    warn "Conflict occurred while adding $change."

    printf '\nResolve manually or abort with:\n'
    printf '  git merge --abort\n\n'

    exit 1
  fi

  success "Added $change to $release"
  next_step "./scripts/flow.sh release validate"
}


release_remove() {
  local feature="${1:-}"

  [[ -n "$feature" ]] ||
    die "Usage: flow release remove <feature-name>"

  require_clean
  require_branch_type "release"

  local release
  release="$(current_branch)"

  [[ "$feature" == feature/* ]] ||
    feature="feature/$feature"

  header "RELEASE REMOVE"

  printf '\nRelease:\n  %s\n' "$release"
  printf '\nFeature:\n  %s\n' "$feature"

  warn "Automatic feature removal can be ambiguous after conflict resolutions or dependent merges."

  printf '\nV2 intentionally does NOT rewrite release history automatically.\n'
  printf 'Use git revert on the relevant release merge commit consciously.\n\n'

  printf 'Candidate merge commits:\n\n'

  git log \
    --oneline \
    --merges \
    --grep="release: include $feature" \
    "$REMOTE/$MAIN_BRANCH..$release" ||
    true

  printf '\nNo changes were made.\n'
}


release_sync() {
  require_clean
  require_branch_type "release"

  local release
  release="$(current_branch)"

  fetch

  header "RELEASE SYNC"

  printf '\nRelease:\n  %s\n' "$release"
  printf '\nBaseline:\n  %s/%s\n' "$REMOTE" "$MAIN_BRANCH"

  printf '\nStrategy:\n'
  printf '  merge\n'

  printf '\nReason:\n'
  printf '  release/* is shared history and must not be rebased.\n'

  confirm_yes_no "Merge latest $MAIN_BRANCH into $release?" ||
    return 0

  git merge \
    "$REMOTE/$MAIN_BRANCH" \
    -m "release: sync $MAIN_BRANCH"

  success "Release synchronized."

  warn "Release candidate changed. Staging/regression validation must run again."

  next_step "./scripts/flow.sh release validate"
}


release_publish() {
  require_clean
  require_branch_type "release"

  local release
  release="$(current_branch)"

  validate_release "$release" ||
    die "Release validation failed."

  header "RELEASE PUBLISH"

  printf '\nRelease:\n  %s\n' "$release"
  printf '\nRemote:\n  %s\n' "$REMOTE"

  printf '\nImpact:\n'
  printf '  The release candidate will be published to GitLab.\n'
  printf '  Release CI/CD may start after this push.\n'

  confirm_yes_no "Publish release candidate?" || return 0

  if exists_remote "$release"; then
    git push "$REMOTE" "$release"
  else
    git push -u "$REMOTE" "$release"
  fi

  success "Release candidate published."
  next_step "Wait for release pipeline → deploy staging → complete QA/business validation"
}


release_integrate() {
  require_clean
  require_branch_type "release"

  local release
  release="$(current_branch)"
  local version="${release#release/}"

  validate_release "$release" ||
    die "Release validation failed."

  branch_is_published "$release" ||
    die "$release is not published. Run release publish first."

  branch_ahead_of_remote "$release" &&
    die "Release contains unpublished commits. Run release publish first."

  header "RELEASE INTEGRATION REQUEST"

  printf '\nRelease:\n  %s\n' "$release"
  printf '\nVersion:\n  %s\n' "$version"
  printf '\nTarget:\n  %s\n' "$MAIN_BRANCH"

  printf '\nExpected validation before continuing:\n'
  printf '  ✓ CI pipeline passed\n'
  printf '  ✓ Artifact published\n'
  printf '  ✓ Staging deployment completed\n'
  printf '  ✓ QA / business validation completed\n'

  printf '\nAction:\n'
  printf '  CREATE MERGE REQUEST\n'
  printf '  %s → %s\n' "$release" "$MAIN_BRANCH"

  printf '\nThis command does NOT merge main and does NOT create a tag.\n'
  printf 'GitLab policy remains authoritative.\n'

  confirm_exact \
    "$version" \
    "This release is requesting production integration." ||
    return 0

  open_merge_request "$release" "$MAIN_BRANCH"

  success "Release integration request prepared."

  printf '\nAfter GitLab MR is approved and merged,\n'
  printf 'the official version tag/release should be created by the release CI process.\n'
}
release_promote() {
  require_clean

  local version="${1:-}"
  local release_branch

  [[ -n "$version" ]] ||
    die "Usage: flow release promote <version>"

  release_branch="release/$version"

  fetch

  header "RELEASE PROMOTION"

  printf '\nRelease:\n  %s\n' "$release_branch"
  printf '\nProduction baseline:\n  %s/%s\n' "$REMOTE" "$MAIN_BRANCH"

  # ----------------------------------------------------------
  # 1. Release branch must still exist remotely
  # ----------------------------------------------------------

  exists_remote "$release_branch" ||
    die "$REMOTE/$release_branch does not exist."

  printf '\nVerification\n'
  printf '  ✓ Release branch exists remotely\n'

  # ----------------------------------------------------------
  # 2. Release must already be contained in main
  # ----------------------------------------------------------

  if ! git merge-base --is-ancestor \
      "$REMOTE/$release_branch" \
      "$REMOTE/$MAIN_BRANCH"; then

    printf '  ✗ Release is NOT contained in %s\n' "$MAIN_BRANCH"

    die "Release must be merged into $MAIN_BRANCH before production promotion."
  fi

  printf '  ✓ Release is contained in %s\n' "$MAIN_BRANCH"

  # ----------------------------------------------------------
  # 3. Determine the exact merge commit on main
  #
  # We tag origin/main, NOT local HEAD.
  # ----------------------------------------------------------

  local main_commit
  main_commit="$(git rev-parse "$REMOTE/$MAIN_BRANCH")"

  printf '  ✓ Production commit resolved\n'

  printf '\nProduction commit:\n'
  printf '  %s\n' "$main_commit"

  # ----------------------------------------------------------
  # 4. Tag must not already exist
  # ----------------------------------------------------------

  local tag="v$version"

  if git rev-parse "$tag" >/dev/null 2>&1 ||
     git ls-remote --exit-code \
       --tags "$REMOTE" "refs/tags/$tag" \
       >/dev/null 2>&1; then

    die "Tag $tag already exists."
  fi

  printf '  ✓ Tag %s does not exist\n' "$tag"

  # ----------------------------------------------------------
  # 5. Explain impact
  # ----------------------------------------------------------

  printf '\nAction:\n'
  printf '  CREATE PRODUCTION TAG\n'
  printf '  %s\n' "$tag"

  printf '\nTag target:\n'
  printf '  %s/%s\n' "$REMOTE" "$MAIN_BRANCH"
  printf '  %s\n' "$main_commit"

  printf '\nImpact:\n'
  printf '  Pushing this tag may trigger the production pipeline.\n'
  printf '  Production CI/CD must promote the SAME artifact that\n'
  printf '  was validated from %s.\n' "$release_branch"

  # ----------------------------------------------------------
  # 6. Strong confirmation
  # ----------------------------------------------------------

  confirm_exact \
    "$tag" \
    "This operation creates the official production release identity." ||
    return 0

  # ----------------------------------------------------------
  # 7. Create tag explicitly on remote main commit
  # ----------------------------------------------------------

  git tag \
    -a "$tag" \
    "$main_commit" \
    -m "Release $version"

  # ----------------------------------------------------------
  # 8. Push ONLY the tag
  # ----------------------------------------------------------

  git push "$REMOTE" "$tag"

  success "Production tag created: $tag"

  printf '\nProduction release triggered.\n'
  printf '\nExpected next pipeline:\n\n'
  printf '  TAG %s\n' "$tag"
  printf '      │\n'
  printf '      ├── verify release artifact\n'
  printf '      ├── create GitLab Release\n'
  printf '      └── deploy-production [MANUAL]\n\n'
}

release_redeploy() {
  require_clean

  local version="${1:-}"

  [[ -n "$version" ]] ||
    die "Usage: flow release redeploy <version>"

  fetch

  local tag="v$version"

  header "PRODUCTION REDEPLOY"

  printf '\nRelease:\n'
  printf '  %s\n' "$version"

  printf '\nExisting production tag:\n'
  printf '  %s\n' "$tag"

  # ----------------------------------------------------------
  # Existing official production identity must exist
  # ----------------------------------------------------------

  if ! git ls-remote --exit-code \
      --tags "$REMOTE" "refs/tags/$tag" \
      >/dev/null 2>&1; then

    die "Production tag $tag does not exist on $REMOTE."
  fi

  printf '  ✓ Tag exists remotely\n'

  # ----------------------------------------------------------
  # Recovery always uses latest production CI definition
  # ----------------------------------------------------------

  printf '\nRecovery baseline:\n'
  printf '  %s/%s\n' "$REMOTE" "$MAIN_BRANCH"

  # ----------------------------------------------------------
  # Explain artifact identity
  # ----------------------------------------------------------

  printf '\nArtifact:\n'
  printf '  %s / %s\n' "evcs" "$version"

  printf '\nOperation:\n'
  printf '  REDEPLOY EXISTING PRODUCTION ARTIFACT\n'

  printf '\nThis operation WILL NOT:\n'
  printf '  - rebuild the application\n'
  printf '  - modify %s\n' "$tag"
  printf '  - create a new production tag\n'
  printf '  - create another GitLab Release\n'

  printf '\nThis operation WILL:\n'
  printf '  - run recovery CI from latest %s\n' "$MAIN_BRANCH"
  printf '  - download the existing Package Registry artifact\n'
  printf '  - verify its SHA-256 checksum\n'
  printf '  - expose redeploy-production as a MANUAL job\n'

  printf '\nReason:\n'
  printf '  CI / infrastructure / deployment recovery only.\n'

  # ----------------------------------------------------------
  # Strong production confirmation
  # ----------------------------------------------------------

  confirm_exact \
    "$tag" \
    "This operation requests redeployment of an existing production artifact." ||
    return 0

  # ----------------------------------------------------------
  # GitLab remains deployment authority
  # ----------------------------------------------------------

  open_run_pipeline \
    "$MAIN_BRANCH" \
    "REDEPLOY_VERSION" \
    "$version"

  success "Production redeploy request prepared."

  printf '\nIn GitLab:\n\n'
  printf '  1. Confirm branch is %s\n' "$MAIN_BRANCH"
  printf '  2. Add variable:\n'
  printf '       REDEPLOY_VERSION=%s\n' "$version"
  printf '  3. Run pipeline\n'
  printf '  4. Wait for verify-redeploy-package to PASS\n'
  printf '  5. Review build-info.txt\n'
  printf '  6. Trigger redeploy-production manually\n\n'
}

# ============================================================
# HOTFIX
# ============================================================
hotfix_list() {
  branch_list hotfix
}

hotfix_switch() {
  branch_switch hotfix
}
hotfix_start() {
  local name="${1:-}"

  [[ -n "$name" ]] ||
    die "Usage: flow hotfix start <name>"

  require_clean
  fetch

  local branch="hotfix/$name"

  exists_local "$branch" &&
    die "$branch already exists locally."

  exists_remote "$branch" &&
    die "$branch already exists remotely."

  header "START HOTFIX"

  printf '\nHotfix:\n  %s\n' "$branch"
  printf '\nProduction base:\n  %s/%s\n' "$REMOTE" "$MAIN_BRANCH"

  confirm_yes_no "Create hotfix branch?" || return 0

  checkout_remote_branch "$MAIN_BRANCH"
  git pull --ff-only "$REMOTE" "$MAIN_BRANCH"

  git switch -c "$branch"

  success "Hotfix ready: $branch"
  next_step "Code + commit, then: ./scripts/flow.sh hotfix sync"
}


hotfix_sync() {
  require_clean
  require_branch_type "hotfix"

  local branch
  branch="$(current_branch)"

  fetch

  header "HOTFIX SYNC"

  printf '\nHotfix:\n  %s\n' "$branch"
  printf '\nProduction baseline:\n  %s/%s\n' "$REMOTE" "$MAIN_BRANCH"

  confirm_yes_no "Rebase hotfix onto latest production baseline?" ||
    return 0

  git rebase "$REMOTE/$MAIN_BRANCH"

  success "Hotfix synchronized."
  next_step "./scripts/flow.sh hotfix validate"
}


hotfix_publish() {
  require_clean
  require_branch_type "hotfix"

  local branch
  branch="$(current_branch)"

  validate_hotfix "$branch" ||
    die "Hotfix validation failed."

  header "HOTFIX PUBLISH"

  printf '\nHotfix:\n  %s\n' "$branch"
  printf '\nRemote:\n  %s\n' "$REMOTE"

  confirm_yes_no "Publish hotfix?" || return 0

  if exists_remote "$branch"; then
    git push --force-with-lease "$REMOTE" "$branch"
  else
    git push -u "$REMOTE" "$branch"
  fi

  success "Hotfix published."
  next_step "./scripts/flow.sh hotfix integrate"
}


hotfix_integrate() {
  require_clean
  require_branch_type "hotfix"

  local branch
  branch="$(current_branch)"
  local name="${branch#hotfix/}"

  validate_hotfix "$branch" ||
    die "Hotfix validation failed."

  branch_is_published "$branch" ||
    die "Hotfix is not published."

  branch_ahead_of_remote "$branch" &&
    die "Hotfix contains unpublished commits."

  header "HOTFIX INTEGRATION REQUEST"

  printf '\nHotfix:\n  %s\n' "$branch"
  printf '\nTarget:\n  %s\n' "$MAIN_BRANCH"

  printf '\nAction:\n'
  printf '  CREATE MERGE REQUEST\n'

  confirm_exact \
    "$name" \
    "This operation requests production integration." ||
    return 0

  open_merge_request "$branch" "$MAIN_BRANCH"

  success "Hotfix integration request prepared."

  printf '\nAfter merge:\n'
  printf '  synchronize active releases\n'
  printf '  synchronize active features where appropriate\n'
}
hotfix_sync_back() {
  require_clean
  require_branch_type "hotfix"

  local branch
  branch="$(current_branch)"

  fetch

  branch_is_published "$branch" ||
    die "Hotfix is not published."

  branch_ahead_of_remote "$branch" &&
    die "Hotfix contains unpublished commits."

  local hotfix_commit
  hotfix_commit="$(git rev-parse "$REMOTE/$branch")"

  if ! git merge-base --is-ancestor \
      "$hotfix_commit" \
      "$REMOTE/$MAIN_BRANCH"; then
    die "Hotfix must be merged into $MAIN_BRANCH before sync-back."
  fi

  local name="${branch#hotfix/}"
  local sync_branch="hotfix-sync/$name"

  if exists_remote "$sync_branch"; then
    die "$REMOTE/$sync_branch already exists."
  fi

  header "HOTFIX SYNC-BACK"

  printf '\nHotfix:\n  %s\n' "$branch"
  printf '\nTarget:\n  %s\n' "$INTEGRATION_BRANCH"

  printf '\nAction:\n'
  printf '  CREATE SYNC-BACK BRANCH FROM %s\n' "$INTEGRATION_BRANCH"
  printf '  MERGE HOTFIX INTO SYNC-BACK BRANCH\n'
  printf '  CONFLICT → CREATE RESOLUTION BRANCH\n'
  printf '  CLEAN → CREATE MR → %s\n' "$INTEGRATION_BRANCH"

  confirm_yes_no \
    "Synchronize this hotfix back to $INTEGRATION_BRANCH?" ||
    return 0

  checkout_remote_branch "$INTEGRATION_BRANCH"
  git pull --ff-only "$REMOTE" "$INTEGRATION_BRANCH"

  git switch -c "$sync_branch"

  set +e
  git merge \
    --no-ff \
    "$REMOTE/$branch" \
    -m "sync-back: $branch into $INTEGRATION_BRANCH"
  local merge_result=$?
  set -e

  if [[ "$merge_result" -ne 0 ]]; then
    printf '\n' >&2
    printf 'Hotfix sync-back conflict detected.\n'
    printf '\n' >&2

    git merge --abort

    git switch "$INTEGRATION_BRANCH"

    git branch -D "$sync_branch" 2>/dev/null || true

    create_resolution_branch \
      "$branch" \
      "$INTEGRATION_BRANCH"

    return 0
  fi

  require_clean

  git push -u "$REMOTE" "$sync_branch"

  success "Hotfix sync-back branch published."

  open_merge_request \
    "$sync_branch" \
    "$INTEGRATION_BRANCH"

  success "Hotfix sync-back MR prepared."
}

hotfix_staging() {
  require_clean
  require_branch_type "hotfix"

  local requested="${1:-}"
  local version
  local branch

  if [[ -z "$requested" ]]; then
    local current
    current="$(latest_production_version)"
    version="$(bump_version "$current" patch)"
  else
    validate_semver "$requested" ||
      die "Hotfix version must use X.Y.Z."

    version="$requested"
  fi

  branch="$(current_branch)"

  fetch

  validate_hotfix "$branch" ||
    die "Hotfix validation failed."

  branch_is_published "$branch" ||
    die "Hotfix is not published."

  branch_ahead_of_remote "$branch" &&
    die "Hotfix contains unpublished commits."

  local tag="v$version"

  if git ls-remote --exit-code \
      --tags "$REMOTE" "refs/tags/$tag" \
      >/dev/null 2>&1; then
    die "Tag $tag already exists."
  fi

  header "HOTFIX STAGING"

  if [[ -z "$requested" ]]; then
    printf '\nVersion strategy:\n'
    printf '  automatic patch\n'

    printf '\nCurrent production:\n'
    printf '  v%s\n' "$(latest_production_version)"
  else
    printf '\nVersion strategy:\n'
    printf '  explicit\n'
  fi
  printf '\nHotfix:\n'
  printf '  %s\n' "$branch"

  printf '\nCandidate version:\n'
  printf '  %s\n' "$version"

  printf '\nSource commit:\n'
  printf '  %s\n' "$(git rev-parse "$REMOTE/$branch")"

  printf '\nArtifact:\n'
  printf '  evcs / %s\n' "$version"

  printf '\nPipeline:\n'
  printf '  selected-test\n'
  printf '      ↓\n'
  printf '  build-war\n'
  printf '      ↓\n'
  printf '  publish-package\n'
  printf '      ↓\n'
  printf '  deploy-staging [MANUAL]\n'

  printf '\nNo production tag will be created.\n'

  confirm_exact \
    "$version" \
    "Prepare this hotfix candidate for staging validation." ||
    return 0

  open_run_pipeline \
    "$branch" \
    "HOTFIX_VERSION" \
    "$version"

  success "Hotfix staging pipeline prepared."

  printf '\nGitLab pipeline configuration:\n\n'
  printf '  Branch:\n'
  printf '    %s\n\n' "$branch"
  printf '  Variable:\n'
  printf '    HOTFIX_VERSION=%s\n\n' "$version"

  printf 'After pipeline starts:\n'
  printf '  1. selected-test must PASS\n'
  printf '  2. build-war must PASS\n'
  printf '  3. publish-package must PASS\n'
  printf '  4. trigger deploy-staging manually\n'
  printf '  5. complete QA / business validation\n\n'

  next_step "./scripts/flow.sh hotfix integrate"
}

hotfix_promote() {
  require_clean

  local version="${1:-}"
  local branch="${2:-}"

  [[ -n "$version" ]] ||
    die "Usage: flow hotfix promote <version> [hotfix-name]"

  fetch

  if [[ -z "$branch" ]]; then
    branch="$(current_branch)"
  fi

  [[ "$branch" == hotfix/* ]] ||
    branch="hotfix/$branch"

  exists_remote "$branch" ||
    die "$REMOTE/$branch does not exist."

  local hotfix_commit
  hotfix_commit="$(git rev-parse "$REMOTE/$branch")"

  # Hotfix must already have passed GitLab policy and reached main.
  if ! git merge-base --is-ancestor \
      "$hotfix_commit" \
      "$REMOTE/$MAIN_BRANCH"; then
    die "Hotfix must be merged into $MAIN_BRANCH before promotion."
  fi

  local tag="v$version"

  if git rev-parse "$tag" >/dev/null 2>&1 ||
     git ls-remote --exit-code \
       --tags "$REMOTE" "refs/tags/$tag" \
       >/dev/null 2>&1; then
    die "Tag $tag already exists."
  fi

  header "HOTFIX PROMOTION"

  printf '\nHotfix:\n'
  printf '  %s\n' "$branch"

  printf '\nApproved artifact:\n'
  printf '  %s / %s\n' "evcs" "$version"

  printf '\nHotfix source commit:\n'
  printf '  %s\n' "$hotfix_commit"

  printf '\nProduction tag:\n'
  printf '  %s\n' "$tag"

  printf '\nVerification:\n'
  printf '  ✓ Hotfix branch exists remotely\n'
  printf '  ✓ Hotfix commit is contained in %s\n' "$MAIN_BRANCH"
  printf '  ✓ Production tag does not exist\n'

  printf '\nIMPORTANT:\n'
  printf '  Production CI must download the SAME artifact\n'
  printf '  validated from the hotfix staging pipeline.\n'

  confirm_exact \
    "$tag" \
    "This operation creates the official hotfix production identity." ||
    return 0

  git tag \
    -a "$tag" \
    "$hotfix_commit" \
    -m "Hotfix $version"

  git push "$REMOTE" "$tag"

  success "Production hotfix tag created: $tag"

  printf '\nExpected production pipeline:\n\n'
  printf '  %s\n' "$tag"
  printf '      │\n'
  printf '      ├── verify-release-package\n'
  printf '      ├── create-gitlab-release\n'
  printf '      └── deploy-production [MANUAL]\n\n'
}
# ============================================================
# RESOLUTION FLOW
# ============================================================

resolution_validate() {
  require_clean
  require_branch_type "resolution"

  local branch
  branch="$(current_branch)"

  fetch

  header "RESOLUTION VALIDATION"

  printf '\nResolution branch:\n  %s\n' "$branch"

  if git ls-files -u | grep -q .; then
    die "Unresolved merge conflicts remain."
  fi

  printf '\n  ✓ Working tree clean\n'
  printf '  ✓ No unresolved merge conflicts\n'

  success "Resolution workspace valid."
}


resolution_publish() {
  require_clean
  require_branch_type "resolution"

  local branch
  branch="$(current_branch)"

  resolution_validate

  header "RESOLUTION PUBLISH"

  printf '\nBranch:\n  %s\n' "$branch"
  printf '\nTarget:\n  %s\n' "$INTEGRATION_BRANCH"

  confirm_yes_no \
    "Publish resolution and prepare MR to $INTEGRATION_BRANCH?" ||
    return 0

  if exists_remote "$branch"; then
    git push "$REMOTE" "$branch"
  else
    git push -u "$REMOTE" "$branch"
  fi

  success "Resolution branch published."

  open_merge_request \
    "$branch" \
    "$INTEGRATION_BRANCH"

  success "Resolution MR prepared: $branch → $INTEGRATION_BRANCH"

  next_step "Review and merge the GitLab MR."
}


# ============================================================
# MERGE REQUEST NAVIGATION
# ============================================================

urlencode() {
  local value="$1"

  value="${value//%/%25}"
  value="${value// /%20}"
  value="${value//\//%2F}"

  printf '%s' "$value"
}

gitlab_project_url() {
  local url
  url="$(remote_url)"

  # SSH:
  # git@gitlab.example.com:group/project.git
  if [[ "$url" =~ ^git@([^:]+):(.+)\.git$ ]]; then
    printf 'https://%s/%s' \
      "${BASH_REMATCH[1]}" \
      "${BASH_REMATCH[2]}"
    return
  fi

  # HTTPS:
  url="${url%.git}"

  # Remove credentials from HTTPS URL if present.
  url="$(printf '%s' "$url" | sed -E 's#https://[^/@]+@#https://#')"

  printf '%s' "$url"
}

open_merge_request() {
  local source="$1"
  local target="$2"

  local project_url
  local source_encoded
  local target_encoded
  local mr_url

  project_url="$(gitlab_project_url)"
  source_encoded="$(urlencode "$source")"
  target_encoded="$(urlencode "$target")"

  mr_url="${project_url}/-/merge_requests/new?merge_request%5Bsource_branch%5D=${source_encoded}&merge_request%5Btarget_branch%5D=${target_encoded}"

  printf '\nGitLab Merge Request:\n\n'
  printf '  %s\n\n' "$mr_url"

  if [[ "$AUTO_OPEN_MR" != "true" ]]; then
    return 0
  fi

  if command -v open >/dev/null 2>&1; then
    open "$mr_url" >/dev/null 2>&1 || true

  elif command -v xdg-open >/dev/null 2>&1; then
    xdg-open "$mr_url" >/dev/null 2>&1 || true
  fi
}

open_run_pipeline() {
  local ref="$1"
  local variable_name="$2"
  local variable_value="$3"

  local project_url
  local ref_encoded
  local pipeline_url

  project_url="$(gitlab_project_url)"
  ref_encoded="$(urlencode "$ref")"

  pipeline_url="${project_url}/-/pipelines/new?ref=${ref_encoded}"

  printf '\nGitLab Run Pipeline:\n\n'
  printf '  %s\n\n' "$pipeline_url"

  printf 'Pipeline configuration:\n\n'
  printf '  Branch:\n'
  printf '    %s\n\n' "$ref"

  printf '  Variable:\n'
  printf '    %s=%s\n\n' "$variable_name" "$variable_value"

  if [[ "$AUTO_OPEN_MR" != "true" ]]; then
    return 0
  fi

  if command -v open >/dev/null 2>&1; then
    open "$pipeline_url" >/dev/null 2>&1 || true
  elif command -v xdg-open >/dev/null 2>&1; then
    xdg-open "$pipeline_url" >/dev/null 2>&1 || true
  fi
}


# ============================================================
# STATUS
# ============================================================

status_cmd() {
  fetch >/dev/null

  local branch
  branch="$(current_branch)"

  header "TEAM FLOW STATUS"

  printf '\nCurrent branch\n  %s\n' "$branch"
  printf '\nProduction baseline\n  %s\n' "$MAIN_BRANCH"
  printf '\nIntegration target\n  %s\n' "$INTEGRATION_BRANCH"
  printf '\nRemote\n  %s\n' "$REMOTE"

  printf '\nWorking tree\n'

  if git diff --quiet && git diff --cached --quiet; then
    printf '  ✓ clean\n'
  else
    printf '  ⚠ uncommitted changes\n'
  fi

  printf '\nFlow\n'

  case "$branch" in
    feature/*)
      printf '  FEATURE\n'
      printf '\nRecommended lifecycle\n'
      printf '  sync → validate → publish → integrate\n'
      ;;

    release/*)
      printf '  RELEASE\n'
      printf '\nRecommended lifecycle\n'
      printf '  add → sync → validate → publish → staging → integrate\n'
      ;;

    hotfix/*)
      printf '  HOTFIX\n'
      printf '\nRecommended lifecycle\n'
      printf '  sync → validate → publish → integrate\n'
      ;;

    resolution/*)
      printf '  RESOLUTION\n'
      printf '\nRecommended lifecycle\n'
      printf '  resolve → commit → validate → publish → MR\n'
      ;;

    "$MAIN_BRANCH")
      printf '  PRODUCTION BASELINE\n'
      ;;

    "$INTEGRATION_BRANCH")
      printf '  INTEGRATION BRANCH\n'
      ;;

    *)
      printf '  UNKNOWN / UNMANAGED\n'
      ;;
  esac

  printf '\nActive releases\n'

  local releases
  releases="$(
    git for-each-ref \
      --format='%(refname:short)' \
      "refs/remotes/$REMOTE/release/*"
  )"

  if [[ -n "$releases" ]]; then
    printf '%s\n' "$releases" | sed 's/^/  /'
  else
    printf '  none\n'
  fi

  printf '\n' >&2
}

# ============================================================
# RELEASE NOTES
# ============================================================

release_notes() {
  local version="${1:-}"

  [[ -n "$version" ]] ||
    die "Usage: flow release notes <version>"

  version="${version#v}"

  validate_semver "$version" ||
    die "Invalid release version: $version"

  local tag="v$version"

  fetch >&2

  git rev-parse "$tag^{commit}" >/dev/null 2>&1 ||
    die "Tag $tag does not exist."

  # ----------------------------------------------------------
  # Previous release
  # ----------------------------------------------------------

  local previous_tag

  previous_tag="$(
    git describe \
      --tags \
      --abbrev=0 \
      "${tag}^" 2>/dev/null || true
  )"

  # ----------------------------------------------------------
  # Determine release type
  # ----------------------------------------------------------

  local release_type="RELEASE"
  local release_branch=""

  # Check whether this tag belongs to a hotfix branch.
  #
  # Hotfix promotion creates the tag directly on the hotfix
  # commit, so there is no release/* branch involved.
  #
  local hotfix_branch=""

  while IFS= read -r branch; do

    [[ -n "$branch" ]] || continue

    if git merge-base --is-ancestor \
        "$tag" \
        "$REMOTE/$branch" 2>/dev/null; then

      hotfix_branch="$branch"
      break

    fi

  done < <(
    git for-each-ref \
      --format='%(refname:strip=3)' \
      "refs/remotes/$REMOTE/hotfix/*"
  )

  if [[ -n "$hotfix_branch" ]]; then
    release_type="HOTFIX"
  else

    # Normal release branch detection
    while IFS= read -r branch; do

      [[ -n "$branch" ]] || continue

      if git merge-base --is-ancestor \
          "$tag" \
          "$REMOTE/$branch" 2>/dev/null; then

        release_branch="$branch"
        break

      fi

    done < <(
      git for-each-ref \
        --format='%(refname:strip=3)' \
        "refs/remotes/$REMOTE/release/*"
    )

  fi

  # ----------------------------------------------------------
  # Header
  # ----------------------------------------------------------

  header "RELEASE NOTES" >&2

  printf '\nRelease:\n  %s\n' "$tag"

  if [[ -n "$previous_tag" ]]; then
    printf '\nPrevious release:\n  %s\n' "$previous_tag"
  else
    printf '\nPrevious release:\n  none\n'
  fi

  printf '\nRelease type:\n  %s\n' "$release_type"

  # ----------------------------------------------------------
  # Commit range
  # ----------------------------------------------------------

  local range

  if [[ -n "$previous_tag" ]]; then
    range="$previous_tag..$tag"
  else
    range="$tag"
  fi

  local features=()
  local hotfixes=()

  # ----------------------------------------------------------
  # Normal release markers
  #
  # Example:
  #   release: include feature/IDDEVOPS-1234-new-feature
  #   release: include hotfix/IDDEVOPS-5678-fix-payment
  # ----------------------------------------------------------

  while IFS= read -r subject; do

    [[ "$subject" =~ ^release:\ include\ (.+)$ ]] ||
      continue

    local branch="${BASH_REMATCH[1]}"
    local type=""
    local name=""
    local ticket=""
    local title=""

    case "$branch" in

      feature/*)
        type="FEATURE"
        name="${branch#feature/}"
        ;;

      hotfix/*)
        type="HOTFIX"
        name="${branch#hotfix/}"
        ;;

      *)
        continue
        ;;

    esac

    ticket="$(printf '%s' "$name" | cut -d'-' -f1-2)"

    title="$(
      printf '%s' "$name" |
      cut -d'-' -f3- |
      tr '-' ' '
    )"

    [[ -n "$title" ]] || title="$name"

    case "$type" in

      FEATURE)
        features+=("- **${ticket}** — ${title}")
        ;;

      HOTFIX)
        hotfixes+=("- **${ticket}** — ${title}")
        ;;

    esac

  done < <(
    git log \
      --format='%s' \
      "$range"
  )

  # ----------------------------------------------------------
  # Hotfix fallback
  #
  # Hotfix does not create:
  #
  #   release: include hotfix/...
  #
  # Therefore detect the actual hotfix branch and add it
  # directly to the notes.
  # ----------------------------------------------------------

  if [[ "$release_type" == "HOTFIX" &&
        -n "$hotfix_branch" ]]; then

    local hotfix_name
    local ticket
    local title

    hotfix_name="${hotfix_branch#hotfix/}"

    ticket="$(
      printf '%s' "$hotfix_name" |
      cut -d'-' -f1-2
    )"

    title="$(
      printf '%s' "$hotfix_name" |
      cut -d'-' -f3- |
      tr '-' ' '
    )"

    [[ -n "$title" ]] || title="$hotfix_name"

    hotfixes+=("- **${ticket}** — ${title}")

  fi

  # ----------------------------------------------------------
  # Features
  # ----------------------------------------------------------

  printf '\n## Features\n\n'

  if (( ${#features[@]} > 0 )); then

    printf '%s\n' "${features[@]}"

  else

    printf '%s\n' '- None'

  fi

  # ----------------------------------------------------------
  # Hotfixes
  # ----------------------------------------------------------

  printf '\n## Hotfixes\n\n'

  if (( ${#hotfixes[@]} > 0 )); then

    printf '%s\n' "${hotfixes[@]}"

  else

    printf '%s\n' '- None'

  fi

  # ----------------------------------------------------------
  # Release information
  # ----------------------------------------------------------

  printf '\n## Release Information\n\n'

  printf '%s\n' "- **Tag:** $tag"

  if [[ "$release_type" == "HOTFIX" ]]; then

    printf '%s\n' "- **Hotfix branch:** $hotfix_branch"

  elif [[ -n "$release_branch" ]]; then

    printf '%s\n' "- **Release branch:** $release_branch"

  else

    printf '%s\n' "- **Release branch:** release/$version"

  fi

  printf '%s\n' '- **Artifact:** Package Registry'
  printf '%s\n' '- **Validation:** staging'
  printf '%s\n' '- **Promotion:** without rebuilding'
}


# ============================================================
# JIRA
# ============================================================
# ============================================================
# JIRA RELEASE NAME FORMATTER
# ============================================================
jira_slugify() {

  local value="$1"

  printf '%s' "$value" |
    tr '[:upper:]' '[:lower:]' |
    sed 's/[^a-z0-9]/-/g' |
    sed 's/--*/-/g' |
    sed 's/^-//g' |
    sed 's/-$//g'
}
jira_my_tasks() {

  jira_require_config

  header "MY JIRA TASKS"

  jira_api GET \
    "/rest/api/2/search?jql=assignee=currentUser()%20AND%20statusCategory!=Done%20ORDER%20BY%20updated%20DESC&fields=summary,status,issuetype" |
    jq -r '
      .issues[] |
      [
        .key,
        .fields.issuetype.name,
        .fields.status.name,
        .fields.summary
      ] | @tsv
    ' |
  while IFS=$'\t' read -r key type status summary; do

    printf '%-15s %-12s %-20s %s\n' \
      "$key" \
      "[$type]" \
      "[$status]" \
      "$summary"

  done
}
jira_select_issue() {

  jira_require_config

  local response

  response="$(
    jira_api GET \
      "/rest/api/2/search?jql=assignee=currentUser()%20AND%20statusCategory!=Done%20ORDER%20BY%20updated%20DESC&fields=summary"
  )"

  local issues=()

  while IFS=$'\t' read -r key summary; do

    issues+=("${key}|${summary}")

  done < <(
    echo "$response" | jq -r '
      .issues[] |
      [.key,.fields.summary] |
      @tsv
    '
  )

  [[ ${#issues[@]} -gt 0 ]] ||
    die "No Jira tasks assigned."

  printf '\n' >&2

  local i=1

  for item in "${issues[@]}"; do

    printf '[%d] %s\n' \
      "$i" \
      "${item//|/ - }" >&2

    i=$((i + 1))

  done

  printf '\nSelect issue: ' >&2

  local selected
  read -r selected

  [[ "$selected" =~ ^[0-9]+$ ]] ||
    die "Invalid selection."

  printf '%s' "${issues[$((selected - 1))]}"
}
jira_feature_start() {

  local selected
  selected="$(jira_select_issue)"

  local issue
  local summary

  issue="${selected%%|*}"
  summary="${selected#*|}"

  local slug
  slug="$(jira_slugify "$summary")"

  feature_start "${issue}-${slug}"
}
jira_hotfix_start() {

  local selected
  selected="$(jira_select_issue)"

  local issue
  local summary

  issue="${selected%%|*}"
  summary="${selected#*|}"

  local slug
  slug="$(jira_slugify "$summary")"

  hotfix_start "${issue}-${slug}"
}
jira_comment_current() {

  local message="${1:-}"

  [[ -n "$message" ]] ||
    die "Usage: flow jira comment-current <message>"

  local issue

  issue="$(
    jira_extract_issue "$(current_branch)"
  )"

  [[ -n "$issue" ]] ||
    die "No Jira issue found in current branch."

  jira_add_comment \
    "$issue" \
    "$message"

  success "Comment added to $issue"
}
jira_format_release_version() {
  local version="$1"
  local prefix="${JIRA_RELEASE_PREFIX:-EVCS}"
  local id="${JIRA_RELEASE_ID:-ID}"
  local format="${JIRA_RELEASE_FORMAT:-prefix_id_date_version}"

  # Remove 'v' prefix jika ada
  version="${version#v}"

  # Validate semver
  validate_semver "$version" ||
    die "Invalid semantic version: $version"

  # Get current date in YYYYMMDD format
  local date_stamp
  date_stamp="$(date +%Y%m%d)"

  # Build release version berdasarkan format
  local formatted_version

  case "$format" in

    # Format: EVCS_ID_20250116_1.2.3
    prefix_id_date_version)
      formatted_version="${prefix}_${id}_${date_stamp}_${version}"
      ;;

    # Format: EVCS_20250116_1.2.3
    prefix_date_version)
      formatted_version="${prefix}_${date_stamp}_${version}"
      ;;

    # Format: EVCS_1.2.3_20250116
    prefix_version_date)
      formatted_version="${prefix}_${version}_${date_stamp}"
      ;;

    # Format: 1.2.3_20250116
    version_date)
      formatted_version="${version}_${date_stamp}"
      ;;

    # Format: 1.2.3 (no format)
    version_only)
      formatted_version="${version}"
      ;;

    *)
      die "Unknown JIRA_RELEASE_FORMAT: $format"
      ;;
  esac

  printf '%s' "$formatted_version"
}

jira_require_config() {

  [[ -n "$JIRA_BASE_URL" ]] ||
    die "FLOW_JIRA_BASE_URL is not configured."

  [[ -n "$JIRA_PROJECT_KEY" ]] ||
    die "FLOW_JIRA_PROJECT_KEY is not configured."

  [[ -n "$JIRA_USER" ]] ||
    die "FLOW_JIRA_USER is not configured."

  [[ -n "$JIRA_TOKEN" ]] ||
    die "FLOW_JIRA_TOKEN is not configured."
}

jira_api() {

  local method="$1"
  local url="$2"
  shift 2

  curl \
    --fail \
    --silent \
    --show-error \
    --request "$method" \
    --header "Authorization: Bearer $JIRA_TOKEN" \
    --header "Accept: application/json" \
    --header "Content-Type: application/json" \
    "$@" \
    "$JIRA_BASE_URL$url"
}
#  jira_api() {
#
#  local method="$1"
#  local url="$2"
#  shift 2
#
#  curl \
#    --fail \
#    --silent \
#    --show-error \
#    --request "$method" \
#    --user "$JIRA_USER:$JIRA_TOKEN" \
#    --header "Accept: application/json" \
#    --header "Content-Type: application/json" \
#    "$@" \
#    "$JIRA_BASE_URL$url"
#}
jira_extract_issue() {

  local value="$1"

  printf '%s' "$value" |
    grep -oE 'IDDEVOPS-[0-9]+' |
    head -1
}
jira_get_issue_status() {

  local issue="${1:-}"

  jira_require_config

  # ----------------------------------------------------------
  # Resolve issue from current branch when not provided
  # ----------------------------------------------------------

  if [[ -z "$issue" ]]; then

    local current_branch

    current_branch="$(git branch --show-current)"

    [[ -n "$current_branch" ]] ||
      die "Unable to determine current branch."

    issue="$(jira_extract_issue "$current_branch")"

    [[ -n "$issue" ]] ||
      die "No Jira issue found in current branch: $current_branch"

  else

    issue="$(jira_extract_issue "$issue")"

    [[ -n "$issue" ]] ||
      die "Invalid Jira issue: $issue"

  fi

  echo "===== JIRA ISSUE STATUS ====="

  printf 'Issue : %s\n' "$issue"

  jira_api GET \
    "/rest/api/2/issue/$issue?fields=summary,status,fixVersions"
}
jira_add_comment() {

  local issue="$1"
  local message="$2"

  [[ -n "$issue" ]] ||
    die "Jira issue is required."

  [[ -n "$message" ]] ||
    die "Jira comment message is required."

  jira_api POST \
    "/rest/api/2/issue/$issue/comment" \
    --data "$(jq -n \
      --arg body "$message" \
      '{body: $body}')"
}
jira_comment_published() {

  local issue="$1"
  local branch="$2"
  local commit="$3"

  jira_add_comment \
    "$issue" \
    "🚀 Feature Published

Branch: $branch
Commit: $commit
Status: Ready for integration"
}
jira_comment_test() {

  local issue="${1:-}"
  local message="${2:-}"

  [[ -n "$issue" ]] ||
    die "Usage: flow jira comment-test <issue> [message]"

  if [[ -z "$message" ]]; then

    message="🧪 Jira Integration Test

This comment was generated by Team Flow.

Issue: $issue
Time: $(date -u +%Y-%m-%dT%H:%M:%SZ)
Status: TEST"

  fi

  header "JIRA COMMENT TEST"

  printf '\nIssue:\n  %s\n' "$issue"

  printf '\nMessage:\n\n%s\n' "$message"

  printf '\nJira connectivity is not required for simulation.\n'
  printf 'No request will be sent to Jira.\n'
}

jira_find_version() {
  local version="$1"
  local formatted_version
  local response
  local http_code

  formatted_version="$(jira_format_release_version "$version")"

  printf '\nDEBUG: Checking version: %s\n' "$formatted_version" >&2

  # Call API dan capture response + http code
  response="$(
    jira_api GET \
      "/rest/api/2/project/$JIRA_PROJECT_KEY/versions" 2>&1
  )"

  local result=$?

  # Debug output
  printf 'DEBUG: API Response length: %d bytes\n' "${#response}" >&2
  printf 'DEBUG: First 200 chars: %s\n' "${response:0:200}" >&2

  if [[ $result -ne 0 ]]; then
    printf 'DEBUG: API call failed with code %d\n' "$result" >&2
    printf 'DEBUG: Response: %s\n' "$response" >&2
    return 1
  fi

  # Check if version exists
  if [[ "$response" == *"$formatted_version"* ]]; then
    printf 'DEBUG: Version FOUND in response\n' >&2
    return 0
  else
    printf 'DEBUG: Version NOT found in response\n' >&2
    return 1
  fi
}


jira_create_version() {
  local version="$1"
  local formatted_version
  local description
  local start_date
  local release_date
  local released

  formatted_version="$(jira_format_release_version "$version")"

  # Get dates
  start_date="$(date +%Y-%m-%d)"
  release_date="$(date +%Y-%m-%d)"

  # Description dari env variable (di-set di jira_release)
  description="${RELEASE_NOTES_DESCRIPTION:-Release $formatted_version}"

  # Released status
  released="${JIRA_RELEASE_STATUS:-true}"

  # Display status
  local status_text="unreleased"
  [[ "$released" == "true" ]] && status_text="released"

  echo "===== CREATE JIRA VERSION ====="

  printf 'Project          : %s\n' "$JIRA_PROJECT_KEY"
  printf 'Git Tag          : %s\n' "$tag"
  printf 'Jira Release     : %s\n' "$formatted_version"
  printf 'Start Date       : %s\n' "$start_date"
  printf 'Release Date     : %s\n' "$release_date"
  printf 'Status           : %s\n' "$status_text"
  printf 'Description      : %s\n' "$description"
  printf '\n' >&2
payload="{
  \"project\": \"$JIRA_PROJECT_KEY\",
  \"name\": \"$formatted_version\",
  \"description\": \"$description\",
  \"startDate\": \"$start_date\",
  \"releaseDate\": \"$release_date\",
  \"released\": $released
}"

echo "$payload"
  jira_api POST \
    "/rest/api/2/version" \
    --data "{
             \"project\": \"$JIRA_PROJECT_KEY\",
             \"name\": \"$formatted_version\",
             \"description\": \"$description\",
             \"startDate\": \"$start_date\",
             \"releaseDate\": \"$release_date\",
             \"released\": $released
           }"
}



jira_extract_issues() {

  local notes_file="$1"

  [[ -f "$notes_file" ]] ||
    die "Release notes file not found: $notes_file"

  grep -oE '\*\*[A-Z][A-Z0-9]+-[0-9]+\*\*' "$notes_file" |
    sed 's/\*\*//g' |
    sort -u
}


jira_update_issue_fix_version() {

  local issue="$1"
  local version="$2"

  echo "===== UPDATE JIRA ISSUE ====="

  printf 'Issue   : %s\n' "$issue"
  printf 'Version : %s\n' "$version"

  jira_api PUT \
    "/rest/api/2/issue/$issue" \
    --data "{
      \"update\": {
        \"fixVersions\": [
          {
            \"add\": {
              \"name\": \"$version\"
            }
          }
        ]
      }
    }"

}

jira_release() {

  local version="${1:-}"

  [[ -n "$version" ]] ||
    die "Usage: flow jira release <version>"

  version="${version#v}"

  validate_semver "$version" ||
    die "Invalid release version: $version"

  jira_require_config

  local tag="v$version"
  local notes_file
  local issues=()
  local issue
  local existing_version

  fetch

  # ----------------------------------------------------------
  # Validate production tag
  # ----------------------------------------------------------

  git rev-parse "$tag^{commit}" >/dev/null 2>&1 ||
    die "Tag $tag does not exist."

  # ----------------------------------------------------------
  # Generate release notes
  # ----------------------------------------------------------

  notes_file="$(mktemp "${TMPDIR:-/tmp}/team-flow-jira-notes.XXXXXX.md")"

  cleanup_jira_notes() {
    rm -f "$notes_file"
  }

  trap cleanup_jira_notes RETURN

  release_notes "$version" > "$notes_file"

  # ----------------------------------------------------------
  # Extract description dari Git tag message
  # ----------------------------------------------------------

  local release_description
#  release_description="$(git show -s --format='%B' "$tag" 2>/dev/null | head -1)"


release_description="$(
  cat "$notes_file" |
  iconv -f UTF-8 -t ASCII//TRANSLIT
)"
``
release_description="$(
  cat "$notes_file" |
  sed -n '/^Release:/,$p' |
  tr '\n' ' ' |
  iconv -f UTF-8 -t ASCII//TRANSLIT
)"

  # Fallback ke default jika tag message kosong
  if [[ -z "$release_description" ]]; then
    release_description="Release $formatted_version"
  fi
  export RELEASE_NOTES_DESCRIPTION="$release_description"

  # ----------------------------------------------------------
  # Extract Jira issues
  # ----------------------------------------------------------

  while IFS= read -r issue; do
    [[ -n "$issue" ]] || continue
    issues+=("$issue")
  done < <(
    jira_extract_issues "$notes_file"
  )

  # ----------------------------------------------------------
  # Preview
  # ----------------------------------------------------------

  header "JIRA RELEASE"

  local formatted_version
  formatted_version="$(jira_format_release_version "$version")"

  printf '\nGit Tag:\n'
  printf '  v%s\n' "$version"

  printf '\nJira Release Version:\n'
  printf '  %s\n' "$formatted_version"

  printf '\nJira Project:\n'
  printf '  %s\n' "$JIRA_PROJECT_KEY"

  printf '\nIssues:\n'

  if (( ${#issues[@]} > 0 )); then

    for issue in "${issues[@]}"; do
      printf '  - %s\n' "$issue"
    done

  else

    printf '  - None\n'

  fi

  printf '\nAction:\n'
  printf '  Create/update Jira Version: %s\n' "$version"
  printf '  Update Fix Version for: %d issue(s)\n' "${#issues[@]}"

  # ----------------------------------------------------------
  # Confirmation
  # ----------------------------------------------------------

  confirm_exact \
    "$version" \
    "This operation will update Jira for production release $version." ||
    return 0

  # ----------------------------------------------------------
  # Find existing Jira version
  # ----------------------------------------------------------

  echo
  echo "===== CHECK JIRA VERSION ====="

  # jira_find_version return 0 = found, return 1 = not found
  if jira_find_version "$version" > /dev/null 2>&1; then
    # Version sudah ada
    printf 'Jira Version already exists: %s\n' "$formatted_version"
  else
    # Version belum ada, create
    printf 'Version not found, creating new version...\n'
    jira_create_version "$version"
    if [[ $? -eq 0 ]]; then
      success "Jira Version created: $formatted_version"
    else
      warn "Failed to create version"
    fi
  fi

  # ----------------------------------------------------------
  # Update Fix Version (selalu jalan)
  # ----------------------------------------------------------

  if (( ${#issues[@]} > 0 )); then

    printf '\n===== UPDATE ISSUE FIX VERSIONS =====\n\n'

    for issue in "${issues[@]}"; do

      jira_update_issue_fix_version \
        "$issue" \
        "$formatted_version"

      success "$issue → Fix Version $formatted_version"

    done

  else

    warn "No Jira issue found in release notes."

  fi

  # ----------------------------------------------------------
  # Result
  # ----------------------------------------------------------

  success "Jira release synchronization completed."

  printf '\nJira release:\n'
  printf '  %s\n' "$formatted_version"

  printf '\nIssues synchronized:\n'
  printf '  %d\n' "${#issues[@]}"

  printf '\nRelease notes source:\n'
  printf '  %s\n' "$tag"

}


# ============================================================
# USAGE / COMMAND REFERENCE
# ============================================================

usage() {
  cat <<'TXT'

============================================================
  TEAM FLOW V2
  Git Workflow & Release Management
============================================================

WORKFLOW PRINCIPLE:

  Validate → Explain → Confirm → Execute → Verify → Next

  START → WORK → SYNC → VALIDATE → PUBLISH → INTEGRATE

  GitLab remains the authority for Merge Requests,
  integration approval, CI/CD and production deployment.


============================================================
  1. FEATURE MANAGEMENT
============================================================

  flow feature start <name>

    Create a new feature branch from latest main.

    Example:
      flow feature start IDDEVOPS-1234-new-feature

  flow feature list

    List the latest remote feature branches.

  flow feature switch

    Interactively select and switch to a remote feature branch.

  flow feature sync

    Rebase current feature branch onto latest main.

    Requirement:
      - Must run from feature/*.
      - Working tree must be clean.

  flow feature validate

    Validate feature branch before publishing.

    Checks:
      - Working tree is clean.
      - Branch naming is valid.
      - Latest main is included.
      - No forbidden develop merge detected.
      - Merge compatibility with develop.

  flow feature publish

    Validate and publish feature branch to GitLab.

    Existing remote branch:
      Uses --force-with-lease.

    New branch:
      Pushes and sets upstream.

  flow feature_release_month start <name>

    Create a new feature branch from release-202612 (FLOW_RELEASE_MONTH_BRANCH).

    Example:
      flow feature_release_month start IDDEVOPS-1234-new-feature

  flow feature_release_month sync

    Rebase current feature branch onto release-202612.
    Must run from feature/*. Working tree must be clean.

  flow feature integrate

    Prepare a Merge Request:

      feature/* → develop

    Does NOT merge directly into develop.
    GitLab remains the integration authority.


============================================================
  2. RELEASE MANAGEMENT
============================================================

  RELEASE LIFECYCLE:

    start → add → sync → validate → publish
      → staging / QA → integrate → promote

  flow release start <major|minor|patch|version>

    Create a release branch from latest main.

    Version can be:
      major
      minor
      patch
      Explicit version (X.Y.Z)

    Examples:
      flow release start patch
      flow release start minor
      flow release start 1.5.0

    Only explicitly selected features are included.

  flow release add <feature-name|hotfix-name>

    Merge a published feature or hotfix branch
    into the current release branch.

    Examples:
      flow release add IDDEVOPS-1234-new-feature
      flow release add hotfix/IDDEVOPS-5678-fix-payment

  flow release remove <feature-name>

    Inspect candidate merge commits for a feature.

    Does NOT automatically rewrite release history.

    Use git revert consciously when removal is required.

  flow release sync

    Merge latest main into current release branch.

    Uses merge, NOT rebase.
    Release history is preserved.

    Staging / regression validation must be repeated
    after synchronization.

  flow release validate

    Validate release candidate.

    Checks:
      - Working tree is clean.
      - Branch naming is valid.
      - Latest main is included.
      - Merge compatibility with main.

  flow release publish

    Validate and publish release branch to GitLab.

    Release CI/CD may start after publishing.

    Next:
      - Wait for pipeline.
      - Deploy to staging.
      - Complete QA / business validation.

  flow release integrate

    Prepare a Merge Request:

      release/* → main

    Requires:
      - Release branch published.
      - No unpublished commits.
      - Release validation passed.

    Does NOT merge main directly.
    Does NOT create a production tag.

  flow release promote <version>

    Create the official production tag.

    Requirements:
      - Release branch exists remotely.
      - Release is already merged into main.
      - Production tag does not already exist.

    Creates and pushes:
      v<version>

    Pushing the tag may trigger production CI/CD.

    Production CI must promote the same artifact
    that was validated from the release pipeline.

  flow release notes <version>

    Generate release notes from Git history.

    Includes:
      - Features
      - Hotfixes
      - Previous release
      - Release type
      - Release information

    Example:
      flow release notes 1.5.0


============================================================
  3. PRODUCTION DEPLOYMENT & RECOVERY
============================================================

  flow release redeploy <version>

    Prepare a recovery pipeline to deploy an existing
    production release artifact.

    Does NOT:
      - Rebuild the application.
      - Modify or recreate the production tag.
      - Create another GitLab Release.

    Does:
      - Use the latest main branch CI definition.
      - Download the existing artifact from Package Registry.
      - Verify SHA-256 checksum.
      - Expose redeploy-production as a manual GitLab job.

    Example:
      flow release redeploy 1.4.0

    GitLab execution:
      1. Select main as pipeline branch.
      2. Set REDEPLOY_VERSION=<version>.
      3. Run pipeline.
      4. Wait for verify-redeploy-package to pass.
      5. Review build-info.txt.
      6. Trigger redeploy-production manually.

    Use cases:
      - Reinstall an existing production version.
      - Recover from deployment or infrastructure issues.
      - Deploy a previously published version.

  GITLAB PRODUCTION JOBS:

    deploy-production

      Deploy the artifact associated with a production tag.
      Manual execution.

    rollback-production

      Restore the previous production backup.
      Does NOT select an arbitrary historical version.
      Manual execution.

    redeploy-production

      Deploy the historical artifact specified through
      REDEPLOY_VERSION after package verification.
      Manual execution.


============================================================
  4. HOTFIX MANAGEMENT
============================================================

  HOTFIX LIFECYCLE:

    start → work → sync → validate → publish
      → staging → integrate → promote → sync-back

  flow hotfix start <name>

    Create a hotfix branch from latest production main.

    Example:
      flow hotfix start IDDEVOPS-5678-payment-fix

  flow hotfix list

    List the latest remote hotfix branches.

  flow hotfix switch

    Interactively select and switch to a remote hotfix branch.

  flow hotfix sync

    Rebase current hotfix branch onto latest main.

  flow hotfix validate

    Validate hotfix branch.

    Checks:
      - Working tree is clean.
      - Latest production baseline is included.
      - Merge compatibility with main.

  flow hotfix publish

    Validate and publish hotfix branch to GitLab.

  flow hotfix staging [version]

    Prepare a hotfix staging pipeline.

    Version:
      - Explicit X.Y.Z version.
      - If omitted, automatically increments patch version.

    Pipeline:
      selected-test
        → build-war
        → publish-package
        → deploy-staging [MANUAL]

    Uses HOTFIX_VERSION pipeline variable.

    Does NOT create a production tag.

  flow hotfix integrate

    Prepare a Merge Request:

      hotfix/* → main

    Does NOT merge directly into main.

  flow hotfix promote <version> [hotfix-name]

    Create official production tag for an approved hotfix.

    Requirements:
      - Hotfix branch exists remotely.
      - Hotfix commit is already contained in main.
      - Production tag does not already exist.

    Uses the approved hotfix artifact.
    Does NOT rebuild the application.

  flow hotfix sync-back

    Synchronize an integrated hotfix back to develop.

    Creates a sync-back branch:

      hotfix-sync/<hotfix-name>

    Attempts to merge hotfix into develop.

    If conflicts occur:
      Creates a conflict-resolution workspace.

    If successful:
      Publishes sync-back branch and prepares MR.


============================================================
  5. CONFLICT RESOLUTION
============================================================

  flow resolution validate

    Validate the current resolution branch.

    Checks:
      - Branch naming.
      - Working tree is clean.
      - No unresolved merge conflicts remain.

  flow resolution publish

    Validate and publish resolution branch.

    Automatically prepares a Merge Request to develop.

    Does NOT merge directly into develop.


============================================================
  6. JIRA INTEGRATION
============================================================

  flow jira my
  flow jira tasks

    List Jira issues assigned to the current user
    that are not in the Done status category.

    Both commands are aliases.

  flow jira feature

    Interactively select an assigned Jira issue
    and create a feature branch using its issue key
    and summary.

  flow jira hotfix

    Interactively select an assigned Jira issue
    and create a hotfix branch using its issue key
    and summary.

  flow jira status [issue]

    Retrieve Jira issue details.

    If issue is omitted:
      Extract issue key from current branch.

    Example:
      flow jira status IDDEVOPS-1234
      flow jira status

  flow jira comment-current <message>

    Add a comment to the Jira issue detected
    from the current branch.

    Example:
      flow jira comment-current "Implementation completed"

  flow jira comment <issue> <message>

    Add a comment to a specified Jira issue.

    Example:
      flow jira comment IDDEVOPS-1234 "Ready for QA"

  flow jira comment-test <issue> [message]

    Preview a test Jira comment.

    Simulation only.
    Does NOT send a request to Jira.

  flow jira release <version>

    Synchronize production release information with Jira.

    Actions:
      - Validate production tag.
      - Generate release notes.
      - Extract Jira issue keys.
      - Find or create Jira release version.
      - Update Fix Version for extracted issues.

    Requires Jira configuration.

    Example:
      flow jira release 1.5.0


============================================================
  7. REPOSITORY & VERSION
============================================================

  flow status

    Display repository status.

    Includes:
      - Current branch.
      - Production baseline.
      - Integration target.
      - Remote configuration.
      - Working tree status.
      - Recommended lifecycle.
      - Active release branches.

  flow version

    Display current production version.

    Also calculates the next:
      - Patch version.
      - Minor version.
      - Major version.


============================================================
  8. CONFIGURATION
============================================================

  Git configuration:

    FLOW_MAIN_BRANCH=main
    FLOW_INTEGRATION_BRANCH=develop
    FLOW_REMOTE=origin
    FLOW_AUTO_OPEN_MR=true

  Jira configuration:

    FLOW_JIRA_BASE_URL
    FLOW_JIRA_PROJECT_KEY
    FLOW_JIRA_USER
    FLOW_JIRA_TOKEN

    FLOW_JIRA_RELEASE_PREFIX
    FLOW_JIRA_RELEASE_FORMAT

    Optional release formatting variables:

      JIRA_RELEASE_ID
      JIRA_RELEASE_STATUS

  FLOW_AUTO_OPEN_MR:

    true:
      Automatically open GitLab Merge Request /
      Run Pipeline page.

    false:
      Print URL without opening browser.


============================================================
  IMPORTANT WORKFLOW RULES
============================================================

  1. Feature branches start from main.
  2. Feature branches must not merge develop.
  3. Release branches are synchronized using merge.
  4. Feature branches are synchronized using rebase.
  5. Hotfix branches start from production main.
  6. Integrate commands prepare Merge Requests only.
  7. Shared branches are controlled by GitLab.
  8. Production deployment requires GitLab CI/CD.
  9. Production artifact identity must be preserved.
 10. Validate before publishing or integrating.

============================================================
  TEAM FLOW V2
============================================================

TXT
}




# ============================================================
# COMMAND ROUTER
# ============================================================

require_repo

case "${1:-}" in

  feature)
    case "${2:-}" in
      start)
        feature_start "${3:-}"
        ;;
      list)
        feature_list
        ;;
      switch)
        feature_switch
        ;;
      sync)
        feature_sync
        ;;
      validate)
        validate_feature
        ;;
      publish)
        feature_publish
        ;;
      integrate)
        feature_integrate
        ;;
      *)
        usage
        exit 1
        ;;
    esac
    ;;

  feature_release_month)
    case "${2:-}" in
      start)
        feature_release_month_start "${3:-}"
        ;;
      sync)
        feature_release_month_sync
        ;;
      validate)
        feature_release_month_validate
        ;;
      publish)
        feature_release_month_publish
        ;;
      integrate)
        feature_release_month_integrate
        ;;
      mr)
        feature_release_month_mr
        ;;
      *)
        usage
        exit 1
        ;;
    esac
    ;;


  release)
    case "${2:-}" in
      start)
        release_start "${3:-}"
        ;;
      add)
        release_add "${3:-}"
        ;;
      remove)
        release_remove "${3:-}"
        ;;
      sync)
        release_sync
        ;;
      validate)
        validate_release
        ;;
      publish)
        release_publish
        ;;
      integrate)
        release_integrate
        ;;
      promote)
        release_promote "${3:-}"
        ;;
      redeploy)
        release_redeploy "${3:-}"
        ;;
      notes)
        release_notes "${3:-}"
        ;;
      *)
        usage
        exit 1
        ;;
    esac
    ;;


  hotfix)
    case "${2:-}" in
      start)
        hotfix_start "${3:-}"
        ;;
      list)
        hotfix_list
        ;;
      switch)
        hotfix_switch
        ;;
      sync)
        hotfix_sync
        ;;
      validate)
        validate_hotfix
        ;;
      publish)
        hotfix_publish
        ;;
      integrate)
        hotfix_integrate
        ;;
      sync-back)
        hotfix_sync_back
        ;;
      staging)
        hotfix_staging "${3:-}"
        ;;
      promote)
        hotfix_promote "${3:-}" "${4:-}"
        ;;
      *)
        usage
        exit 1
        ;;
    esac
    ;;

  jira)
    case "${2:-}" in

      my|tasks)
        jira_my_tasks
        ;;

      feature)
        jira_feature_start
        ;;

      hotfix)
        jira_hotfix_start
        ;;

      comment-current)
        jira_comment_current "${3:-}"
        ;;

      release)
        jira_release "${3:-}"
        ;;

      comment-test)
        jira_comment_test "${3:-}" "${4:-}"
        ;;

      comment)
        jira_add_comment "${3:-}" "${4:-}"
        ;;

      status)
        jira_get_issue_status "${3:-}"
        ;;

      *)
        usage
        exit 1
        ;;

    esac
    ;;

  resolution)
    case "${2:-}" in
      validate)
        resolution_validate
        ;;
      publish)
        resolution_publish
        ;;
      *)
        usage
        exit 1
        ;;
    esac
    ;;


  status)
    status_cmd
    ;;

  version)
    version_cmd
    ;;


  -h|--help|help|"")
    usage
    ;;


  *)
    usage
    exit 1
    ;;

esac