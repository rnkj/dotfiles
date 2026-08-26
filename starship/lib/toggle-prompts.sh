#!/usr/bin/env bash
# Toggle how much information the starship prompt shows, with a single key.
#
# starship reads $STARSHIP_CONFIG on every render, so switching prompts is just
# a matter of pointing that variable at a different file. The two files are
# generated from one base config (starship.toml, which intentionally has no
# top-level `format` key) by prepending the `format` string for each state, so
# per-module settings stay in a single place.
#
# What each state shows is defined in starship/config/toggle.conf, which is
# required: without it the toggle disables itself and starship falls back to
# its own default prompt. Sourced from bashrc, after `starship init bash`.

case $- in *i*) ;; *) return 0 ;; esac
command -v starship >/dev/null 2>&1 || return 0

_starship_toggle_conf="${STARSHIP_TOGGLE_CONF:-$HOME/.dotfiles/starship/config/toggle.conf}"
[ -r "$_starship_toggle_conf" ] || return 0

# Every setting lives in the conf file; nothing is duplicated here.
# shellcheck source=/dev/null
. "$_starship_toggle_conf"
[ -r "${STARSHIP_TOGGLE_BASE:-}" ] || return 0

_starship_toggle_dir="${XDG_CACHE_HOME:-$HOME/.cache}/starship-toggle"
_starship_toggle_state="$_starship_toggle_dir/state"

# Point $STARSHIP_CONFIG at the config for state $1, generating it when the
# base config or the conf file is newer than the cached copy.
_starship_toggle_apply() {
    local state=$1 fmt file
    [ "$state" = 0 ] || [ "$state" = 1 ] || state=$STARSHIP_TOGGLE_DEFAULT
    eval "fmt=\$STARSHIP_TOGGLE_FORMAT_$state"
    file="$_starship_toggle_dir/$state.toml"

    mkdir -p "$_starship_toggle_dir" || return 0
    if [ ! -s "$file" ] ||
       [ "$STARSHIP_TOGGLE_BASE" -nt "$file" ] ||
       [ "$_starship_toggle_conf" -nt "$file" ]; then
        { printf "format = '%s'\n" "$fmt"; cat "$STARSHIP_TOGGLE_BASE"; } > "$file" || return 0
    fi

    export STARSHIP_CONFIG="$file"
    STARSHIP_TOGGLE=$state
    printf '%s\n' "$state" > "$_starship_toggle_state" 2>/dev/null
}

# Flip the state. Called through a readline macro (see the bind below): setting
# PS1 from a `bind -x` handler would not repaint the prompt already on screen,
# so the toggle is run as a real command and the accepted line is erased again.
_starship_toggle() {
    if [ "${STARSHIP_TOGGLE:-$STARSHIP_TOGGLE_DEFAULT}" = 1 ]; then
        _starship_toggle_apply 0
    else
        _starship_toggle_apply 1
    fi
    printf '\033[1A\033[2K\r'
}

_starship_toggle_apply "$(cat "$_starship_toggle_state" 2>/dev/null || printf '%s' "$STARSHIP_TOGGLE_DEFAULT")"

# Leading space keeps the call out of the history; \C-a\C-k saves whatever is
# being typed into the kill-ring and \C-y restores it on the new prompt.
HISTCONTROL="ignorespace:${HISTCONTROL:-}"
bind "\"$STARSHIP_TOGGLE_KEY\": \"\C-a\C-k _starship_toggle\C-m\C-y\""
