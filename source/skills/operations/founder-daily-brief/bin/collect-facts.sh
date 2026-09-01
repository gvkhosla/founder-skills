#!/usr/bin/env bash
# Deterministic facts for the Founder Daily Brief. It makes no model calls and
# never writes data; it prints Markdown to stdout for the skill to interpret.

set -uo pipefail

ROOTS=()
BRIEF_DIR="${FOUNDER_BRIEF_DIR:-$PWD/docs/founder-work/daily-briefs}"
STALE_DAYS=60
COLD_DAYS=14

usage() {
  cat <<'EOF'
Usage: collect-facts.sh [--projects DIR ...] [--brief-dir DIR]
                        [--stale-days N] [--cold-days N]

Defaults:
  --projects   current directory, ~/projects/github/gvkhosla
  --brief-dir  ./docs/founder-work/daily-briefs
  --stale-days 60
  --cold-days  14
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --projects)
      shift
      while [[ $# -gt 0 && "$1" != --* ]]; do
        ROOTS+=("$1")
        shift
      done
      ;;
    --brief-dir) BRIEF_DIR="$2"; shift 2 ;;
    --stale-days) STALE_DAYS="$2"; shift 2 ;;
    --cold-days) COLD_DAYS="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 1 ;;
  esac
done

if [[ ${#ROOTS[@]} -eq 0 ]]; then
  ROOTS=("$PWD" "$HOME/projects/github/gvkhosla")
fi

TODAY="$(date +%Y-%m-%d)"
TODAY_LONG="$(date +'%a %b %d %Y')"
NOW_EPOCH="$(date +%s)"
COLD_CUTOFF_EPOCH=$(( NOW_EPOCH - COLD_DAYS * 86400 ))
ERRORS=()

note_error() {
  ERRORS+=("$1")
}

find_git_dirs() {
  local root="$1"
  [[ -d "$root" ]] || return
  find "$root" -maxdepth 3 -type d -name .git 2>/dev/null | while IFS= read -r git_dir; do
    case "$git_dir" in
      */node_modules/*|*/Library/*|*/Downloads/*|*/Applications/*|*/Archive/*|*/_quarantine/*|*/conductor/workspaces/*|*/.*/*) ;;
      *) printf '%s\n' "$git_dir" ;;
    esac
  done
}

ALL_REPOS=()
while IFS= read -r git_dir; do
  repo_dir="${git_dir%/.git}"
  [[ "$repo_dir" == "$HOME" ]] && continue
  commit_at="$(git -C "$repo_dir" log -1 --all --pretty=format:'%ct' 2>/dev/null || true)"
  [[ -n "$commit_at" ]] && ALL_REPOS+=("$repo_dir")
done < <(
  for root in "${ROOTS[@]}"; do
    find_git_dirs "$root"
  done | sort -u
)

echo "# Facts — $TODAY_LONG"
echo
echo "_Scope: ${ROOTS[*]} | Repos scanned: ${#ALL_REPOS[@]} | Cold threshold: ${COLD_DAYS}d | Stale PR threshold: ${STALE_DAYS}d_"
echo

echo "## Previous daily brief"
echo
previous_brief=""
if [[ -d "$BRIEF_DIR" ]]; then
  previous_brief="$(find "$BRIEF_DIR" -maxdepth 1 -type f -name '*.md' ! -name "${TODAY}.md" 2>/dev/null | sort -r | head -1)"
fi
if [[ -n "$previous_brief" ]]; then
  echo "_Source: \`$previous_brief\`_"
  echo
  echo '```markdown'
  sed -n '1,240p' "$previous_brief"
  echo '```'
else
  echo "_No prior brief found in \`$BRIEF_DIR\`._"
fi
echo

echo "## Calendar (today)"
echo
if [[ "$(uname)" == "Darwin" ]]; then
  calendar_output="$(osascript <<'APPLESCRIPT' 2>&1
on run
  try
    set startDate to (current date)
    set hours of startDate to 0
    set minutes of startDate to 0
    set seconds of startDate to 0
    set endDate to startDate + (24 * hours)
    set output to ""
    tell application "Calendar"
      repeat with cal in calendars
        try
          set eventsToday to (every event of cal whose start date is greater than or equal to startDate and start date is less than endDate)
          repeat with eventToday in eventsToday
            set eventStart to start date of eventToday
            set eventEnd to end date of eventToday
            set eventHour to (hours of eventStart) as string
            set eventMinute to text -2 thru -1 of ("00" & ((minutes of eventStart) as string))
            set durationMinutes to (((eventEnd - eventStart) / 60) as integer) as string
            set output to output & "- " & eventHour & ":" & eventMinute & " (" & durationMinutes & "m)  " & (summary of eventToday) & "  [" & (name of cal) & "]" & linefeed
          end repeat
        end try
      end repeat
    end tell
    if output is "" then return "_No events today._"
    return output
  on error errorMessage
    return "_Calendar error: " & errorMessage & "_"
  end try
end run
APPLESCRIPT
)"
  if [[ "$calendar_output" == *"not authorized"* || "$calendar_output" == *"-1743"* ]]; then
    echo "_macOS Calendar access is not granted. Enable it in System Settings → Privacy → Automation → your terminal → Calendar._"
    note_error "calendar: permission denied"
  else
    echo "$calendar_output"
  fi
else
  echo "_Calendar collection is macOS-only._"
fi
echo

echo "## What you shipped (last 24h)"
echo
git_name="$(git config --global user.name 2>/dev/null || true)"
git_email="$(git config --global user.email 2>/dev/null || true)"
shipped=0
for repo in "${ALL_REPOS[@]}"; do
  commits="$(git -C "$repo" log --all --since='24 hours ago' --author="${git_email:-$git_name}" --pretty=format:'%h %s' 2>/dev/null | head -10)"
  if [[ -n "$commits" ]]; then
    echo "**$(basename "$repo")**"
    while IFS= read -r line; do echo "- $line"; done <<<"$commits"
    echo
    shipped=1
  fi
done
[[ "$shipped" -eq 0 ]] && echo "_No commits by you in the last 24 hours across ${#ALL_REPOS[@]} scanned repos._"
echo

echo "## GitHub"
echo
if ! command -v gh >/dev/null 2>&1; then
  echo "_GitHub CLI is not installed._"
  note_error "github: gh not installed"
elif ! gh auth status >/dev/null 2>&1; then
  echo "_GitHub CLI is not authenticated. Run: gh auth login_"
  note_error "github: not authenticated"
else
  echo "### Action-required notifications"
  notifications="$(gh api 'notifications?per_page=50' --jq '.[] | select(.reason as $reason | ["mention", "review_requested", "assign", "team_mention"] | index($reason)) | "- [\(.repository.full_name)] \(.subject.type): \(.subject.title) — \(.reason), updated \(.updated_at[:10])"' 2>/dev/null || true)"
  [[ -n "$notifications" ]] && echo "$notifications" || echo "_Nothing requires action._"
  echo

  echo "### Open PRs requesting your review"
  requested_reviews="$(gh search prs --review-requested '@me' --state open --limit 25 --json repository,title,url,updatedAt,author --template '{{range .}}- [{{.repository.nameWithOwner}}] {{.title}} by @{{.author.login}} — {{.url}} (updated {{timeago .updatedAt}}){{"\n"}}{{end}}' 2>/dev/null || true)"
  [[ -n "$requested_reviews" ]] && echo "$requested_reviews" || echo "_None._"
  echo

  stale_cutoff="$(date -v-"${STALE_DAYS}"d +%Y-%m-%d 2>/dev/null || date -d "${STALE_DAYS} days ago" +%Y-%m-%d)"
  echo "### Your active PRs"
  active_prs="$(gh search prs --author '@me' --state open --updated ">=${stale_cutoff}" --limit 25 --json repository,title,url,updatedAt,isDraft --template '{{range .}}- [{{.repository.nameWithOwner}}] {{.title}} — {{.url}} (updated {{timeago .updatedAt}}{{if .isDraft}}, draft{{end}}){{"\n"}}{{end}}' 2>/dev/null || true)"
  [[ -n "$active_prs" ]] && echo "$active_prs" || echo "_None._"
  echo

  echo "### Your stale PRs (ship or close)"
  stale_prs="$(gh search prs --author '@me' --state open --updated "<${stale_cutoff}" --limit 25 --json repository,title,url,updatedAt,isDraft --template '{{range .}}- [{{.repository.nameWithOwner}}] {{.title}} — {{.url}} (last updated {{timeago .updatedAt}}{{if .isDraft}}, draft{{end}}){{"\n"}}{{end}}' 2>/dev/null || true)"
  [[ -n "$stale_prs" ]] && echo "$stale_prs" || echo "_None._"
fi
echo

echo "## Local Git activity"
echo
echo "### Uncommitted work in your repos"
dirty_repos=()
for repo in "${ALL_REPOS[@]}"; do
  remote="$(git -C "$repo" config --get remote.origin.url 2>/dev/null | sed 's|.*github.com[:/]||; s|\.git$||')"
  [[ -n "$remote" && "$remote" != gvkhosla/* ]] && continue
  dirty_count="$(git -C "$repo" status --porcelain 2>/dev/null | wc -l | tr -d ' ')"
  if [[ "$dirty_count" != "0" ]]; then
    branch="$(git -C "$repo" branch --show-current 2>/dev/null || true)"
    [[ -z "$branch" ]] && branch="detached"
    echo "- **$(basename "$repo")** — $dirty_count changed file(s) on \`$branch\`"
    dirty_repos+=("$repo")
  fi
done
[[ ${#dirty_repos[@]} -eq 0 ]] && echo "_All scanned personal repos are clean._"
echo

echo "### Cold personal projects"
cold_projects=()
for repo in "${ALL_REPOS[@]}"; do
  last_commit="$(git -C "$repo" log -1 --all --pretty=format:'%ct' 2>/dev/null || true)"
  [[ -z "$last_commit" || "$last_commit" -ge "$COLD_CUTOFF_EPOCH" ]] && continue
  remote="$(git -C "$repo" config --get remote.origin.url 2>/dev/null | sed 's|.*github.com[:/]||; s|\.git$||')"
  [[ -n "$remote" && "$remote" != gvkhosla/* ]] && continue
  days_cold=$(( (NOW_EPOCH - last_commit) / 86400 ))
  cold_projects+=("$days_cold|$(basename "$repo")|${remote:-no remote}")
done
if [[ ${#cold_projects[@]} -eq 0 ]]; then
  echo "_None._"
else
  printf '%s\n' "${cold_projects[@]}" | sort -t'|' -k1 -nr | while IFS='|' read -r days name remote; do
    echo "- **$name** — ${days}d cold | $remote"
  done
fi
echo

echo "## Collection errors"
echo
if [[ ${#ERRORS[@]} -eq 0 ]]; then
  echo "_None._"
else
  for error in "${ERRORS[@]}"; do echo "- $error"; done
fi
