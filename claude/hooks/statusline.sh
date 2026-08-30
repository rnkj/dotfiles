#!/bin/bash

# Colors
GREEN='\033[32m'
YELLOW='\033[33m'
RED='\033[31m'
RESET='\033[0m'

# Build a progress bar for a percentage (0-100).
# Usage: build_bar <percentage> [width]
build_bar() {
  local pct=${1:-0} width=${2:-10}
  local color filled empty fill='' pad=''

  # Accept floats such as "42.7" by truncating the fractional part
  pct=${pct%%.*}
  [ -z "$pct" ] && pct=0
  [ "$pct" -lt 0 ] && pct=0
  [ "$pct" -gt 100 ] && pct=100

  if [ "$pct" -ge 90 ]; then color="$RED"
  elif [ "$pct" -ge 70 ]; then color="$YELLOW"
  else color="$GREEN"; fi

  filled=$((pct * width / 100))
  empty=$((width - filled))

  # printf -v creates a run of spaces, then ${var// /█} replaces each space
  # with a block character.
  [ "$filled" -gt 0 ] && printf -v fill "%${filled}s"
  [ "$empty" -gt 0 ] && printf -v pad "%${empty}s"

  printf '%s' "${color}${fill// /█}${pad// /░}${RESET}"
}

# Format a rate limit reset timestamp (ISO 8601 or epoch seconds) as local time.
# Usage: format_reset <timestamp> <date format>
# format_reset() {
#   local ts=$1 fmt=$2
#   [ -z "$ts" ] && return
#   [[ "$ts" =~ ^[0-9]+$ ]] && ts="@$ts"
#   LC_TIME=C date -d "$ts" "+$fmt" 2>/dev/null
# }

# Read all of stdin into a variable
input=$(cat)

# Extract fields with jq, "// 0" provides fallback for null
MODEL=$(echo "$input" | jq -r '.model.display_name')
EFFORT=$(echo "$input" | jq -r '.effort.level')
DIR=$(echo "$input" | jq -r '.workspace.current_dir')
CONTEXT_USED=$(echo "$input" | jq -r '.context_window.used_percentage // 0' | cut -d. -f1)
# FIVE_H_USED=$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty')
# WEEK_USED=$(echo "$input" | jq -r '.rate_limits.seven_day.used_percentage // empty')
# FIVE_H_RESET=$(echo "$input" | jq -r '.rate_limits.five_hour.resets_at // empty')
# WEEK_RESET=$(echo "$input" | jq -r '.rate_limits.seven_day.resets_at // empty')

# Show git repository and branch with color-coded indicators for staged and modified files
if git rev-parse --git-dir > /dev/null 2>&1; then
  BRANCH=$(git branch --show-current 2>/dev/null)
  # Prefer the remote repository name, fall back to the working tree name
  REPO_URL=$(git remote get-url origin 2>/dev/null)
  if [ -z "$REPO_URL" ]; then
    REPO_URL=$(git remote 2>/dev/null | head -n 1)
    [ -n "$REPO_URL" ] && REPO_URL=$(git remote get-url "$REPO_URL" 2>/dev/null)
  fi
  if [ -n "$REPO_URL" ]; then
    REPO_NAME=${REPO_URL%/}       # drop a trailing slash
    REPO_NAME=${REPO_NAME##*[:/]} # keep the last path (or scp-style) segment
    REPO_NAME=${REPO_NAME%.git}
  else
    REPO_ROOT=$(git rev-parse --show-toplevel 2>/dev/null)
    REPO_NAME=${REPO_ROOT##*/}
  fi
  # Check staged and modified files
  STAGED=$(git diff --cached --numstat 2>/dev/null | wc -l | tr -d ' ')
  MODIFIED=$(git diff --numstat 2>/dev/null | wc -l | tr -d ' ')

  GIT_STATUS=""
  [ "$STAGED" -gt 0 ] && GIT_STATUS="${GREEN}+${STAGED}${RESET}"
  [ "$MODIFIED" -gt 0 ] && GIT_STATUS="${GIT_STATUS}${YELLOW}~${MODIFIED}${RESET}"

  GIT_DISPLAY=" | 🌿 ${REPO_NAME}:${BRANCH} $GIT_STATUS"
else
  GIT_DISPLAY=""
fi

# Progress bars for context window and subscription rate limit usage
CONTEXT_BAR=$(build_bar "$CONTEXT_USED")
# FIVE_H_BAR=""
# WEEK_BAR=""
# [ -n "$FIVE_H_USED" ] && FIVE_H_BAR=$(build_bar "$FIVE_H_USED")
# [ -n "$WEEK_USED" ] && WEEK_BAR=$(build_bar "$WEEK_USED")

# Reset times, e.g. "12:34 AM" for 5h and "12:34 AM, Wed" for weekly
# FIVE_H_RESET_AT=$(format_reset "$FIVE_H_RESET" '%-I:%M %p')
# WEEK_RESET_AT=$(format_reset "$WEEK_RESET" '%-I:%M %p, %a')


# Display status bar
echo -e "[${MODEL}:${EFFORT}] 📁 ${DIR##*/}${GIT_DISPLAY}"
echo -e "💬 ${CONTEXT_BAR} ${CONTEXT_USED}%"

# USAGE="${CONTEXT_BAR} ${CONTEXT_USED}%"
# [ -n "$FIVE_H_USED" ] && USAGE="${USAGE} | ${FIVE_H_BAR} ${FIVE_H_USED}%${FIVE_H_RESET_AT:+ (↻ $FIVE_H_RESET_AT)}"
# [ -n "$WEEK_USED" ] && USAGE="${USAGE} | ${WEEK_BAR} ${WEEK_USED}%${WEEK_RESET_AT:+ (↻ $WEEK_RESET_AT)}"
# echo -e "$USAGE"
