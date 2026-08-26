#!/usr/bin/env bash
# Print Claude usage limits (e.g. "5h:1% 7d:53% fable:50%") for the starship
# prompt and the Claude Code statusline.
#
# Reads a cache at ~/.cache/claude-usage.json and, when it is older than TTL,
# refreshes it in the background from the Claude OAuth usage API. The cache
# holds only usage percentages — never the token. "claude-usage.sh refresh"
# runs the fetch synchronously (used internally for the background refresh).
set -u

# 設定はすべて starship/config/claude-usage.conf にある。self-exec する
# refresh 経路 (下の setsid) でも必要なので、分岐より前で読み込む。
_conf="${CLAUDE_USAGE_CONF:-$HOME/.dotfiles/starship/config/claude-usage.conf}"
[ -r "$_conf" ] || exit 0
# shellcheck source=/dev/null
. "$_conf"

refresh() {
    command -v jq >/dev/null 2>&1 && command -v curl >/dev/null 2>&1 || return 0
    [ -r "$CREDS" ] || return 0

    # Serialize refreshes so concurrent prompts don't stampede the API.
    exec 9>"$CACHE.lock"
    flock -n 9 || return 0

    local tok tmp
    tok=$(jq -r '.claudeAiOauth.accessToken // empty' "$CREDS") || return 0
    [ -n "$tok" ] || return 0

    tmp=$(mktemp "$CACHE.XXXXXX") || return 0
    # The token is passed via a header file (process substitution), not argv,
    # so it never shows up in `ps`.
    if curl -sS --max-time 10 \
            -H @<(printf 'Authorization: Bearer %s\n' "$tok") \
            -H 'anthropic-beta: oauth-2025-04-20' \
            'https://api.anthropic.com/api/oauth/usage' 2>/dev/null |
        jq --arg now "$(date +%s)" '
            . as $root
            | . + {fetched_at: ($now | tonumber)}
            # limits[] に小数の utilization と残り% (utilization_r) を付加する。
            # weekly_scoped (Fable) は小数のソースがないため整数 percent で代用。
            | .limits |= map(
                ((if .kind == "session" then $root.five_hour.utilization
                  elif .kind == "weekly_all" then $root.seven_day.utilization
                  else null end) // .percent) as $u
                | . + {utilization: $u, utilization_r: (100 - $u),
                       percent_r: (100 - .percent)})
            ' >"$tmp" 2>/dev/null &&
        jq -e '.limits | type == "array"' "$tmp" >/dev/null 2>&1; then
        chmod 600 "$tmp" && mv -f "$tmp" "$CACHE"
    else
        # Keep the previous cache on any failure (network, expired token, ...).
        rm -f "$tmp"
    fi
}

if [ "${1:-}" = "refresh" ]; then
    refresh
    exit 0
fi

now=$(date +%s)
fetched=$(jq -r '.fetched_at // 0' "$CACHE" 2>/dev/null || echo 0)
if [ $((now - fetched)) -gt "$TTL" ]; then
    # Detach fully (own session, no inherited stdout) so starship's command
    # timeout doesn't wait on the refresh.
    setsid "$0" refresh >/dev/null 2>&1 </dev/null &
fi

[ -r "$CACHE" ] || exit 0
jq -r \
    --arg f5 "$FORMAT_5H" --arg f7 "$FORMAT_7D" --arg fs "$FORMAT_SCOPED" \
    --arg tf5 "$TIME_FMT_5H" --arg tf7 "$TIME_FMT_7D" \
    --arg sep "$SEP" --arg mark "$ACTIVE_MARK" --argjson now "$now" '
    def reset_epoch: .resets_at
        | if . == null then null
          else sub("\\.[0-9]+"; "") | sub("\\+00:00"; "Z") | fromdateiso8601 end;
    def countdown: (reset_epoch) as $r
        | if $r == null then ""
          else ($r - $now) as $s
          | if $s <= 0 then "0m"
            elif $s >= 86400 then "\($s / 86400 | floor)d\($s % 86400 / 3600 | floor)h"
            elif $s >= 3600 then "\($s / 3600 | floor)h\($s % 3600 / 60 | floor)m"
            else "\($s / 60 | floor)m" end
          end;
    def render($tpl; $tf): . as $l
        | $tpl
        | gsub("\\{pct\\}";    $l.percent | tostring)
        | gsub("\\{pct_r\\}";  $l.percent_r | tostring)
        | gsub("\\{util\\}";   $l.utilization | tostring)
        | gsub("\\{util_r\\}"; $l.utilization_r | tostring)
        | gsub("\\{reset\\}";  ($l | reset_epoch) as $r
                               | if $r == null then "" else $r | strflocaltime($tf) end)
        | gsub("\\{reset_r\\}"; $l | countdown)
        | gsub("\\{sev\\}";    $l.severity // "")
        | gsub("\\{active\\}"; if $l.is_active then $mark else "" end)
        | gsub("\\{model\\}";  ($l.scope.model.display_name // "model") | ascii_downcase);
    .limits
    | map(
        if .kind == "session" then render($f5; $tf5)
        elif .kind == "weekly_all" then render($f7; $tf7)
        elif .kind == "weekly_scoped" then render($fs; $tf7)
        else empty end)
    | map(select(. != ""))
    | join($sep)
    | if . == "" then "" else $icon + . end
' --arg icon "$ICON" "$CACHE" 2>/dev/null
