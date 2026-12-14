#!/usr/bin/env bash
# Claude Code hook for Workbuttons (Linux, macOS, WSL). https://workbuttons.de/claude-code
#   workbuttons.sh start   – UserPromptSubmit: start this session's project (or switch to it)
#   workbuttons.sh stop    – SessionEnd: stop, but only if this session's project is still running
#
# Project: first line of a .workbuttons file in the working directory or a parent directory;
#          otherwise the name of the repository folder (or the working directory). Unknown projects are never created.
# Configuration: environment variables WORKBUTTONS_API_KEY and optionally WORKBUTTONS_URL (default https://workbuttons.de),
#                the plugin option api_key, or the file ~/.workbuttons.conf with these lines (KEY=VALUE).
# On Windows without jq the script hands over to workbuttons.ps1 in the same folder.
# Requires: curl, jq.
#
# No output on stdout on success (it would end up in Claude's context). The hook never blocks Claude Code.

set -u
ACTION="${1:-}"
INPUT="$(cat)"

warn() { echo "Workbuttons: $*" >&2; }

# Windows (Git Bash, e.g. when installed as a Claude Code plugin) without jq: hand over to the PowerShell version
case "$(uname -s 2>/dev/null)" in
  MINGW*|MSYS*|CYGWIN*)
    PS1_FILE="$(dirname "$0")/workbuttons.ps1"
    if ! command -v jq >/dev/null && [ -f "$PS1_FILE" ] && command -v powershell.exe >/dev/null; then
      printf '%s' "$INPUT" | powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$(cygpath -w "$PS1_FILE")" "${ACTION:-}"
      exit 0
    fi ;;
esac

if ! command -v curl >/dev/null || ! command -v jq >/dev/null; then
  warn "curl and jq are required (e.g. sudo apt install curl jq)."
  exit 0
fi
case "$ACTION" in start|stop) ;; *) warn "Usage: workbuttons.sh start|stop"; exit 0 ;; esac

# API key from the plugin settings (Claude Code plugin option api_key), unless set in the environment
: "${WORKBUTTONS_API_KEY:=${CLAUDE_PLUGIN_OPTION_API_KEY:-}}"

# Read the config file, never execute it
CONF="$HOME/.workbuttons.conf"
if [ -f "$CONF" ]; then
  while IFS='=' read -r key value; do
    value="${value%\"}"; value="${value#\"}"
    case "$key" in
      WORKBUTTONS_URL) : "${WORKBUTTONS_URL:=$value}" ;;
      WORKBUTTONS_API_KEY) : "${WORKBUTTONS_API_KEY:=$value}" ;;
    esac
  done < <(tr -d '\r' < "$CONF" | grep -E '^(WORKBUTTONS_URL|WORKBUTTONS_API_KEY)=')
fi
: "${WORKBUTTONS_URL:=https://workbuttons.de}"
if [ -z "${WORKBUTTONS_API_KEY:-}" ]; then
  warn "API key missing. Plugin: run /plugin configure workbuttons@workbuttons. Otherwise set WORKBUTTONS_API_KEY (environment or ~/.workbuttons.conf)."
  exit 0
fi

CWD="$(jq -r '.cwd // empty' <<<"$INPUT" 2>/dev/null)"
SESSION="$(jq -r '.session_id // empty' <<<"$INPUT" 2>/dev/null)"
[ -n "$CWD" ] || CWD="$PWD"

project_name() {
  local dir="$1" repo=""
  while :; do
    if [ -f "$dir/.workbuttons" ]; then
      head -n 1 "$dir/.workbuttons" | tr -d '\r' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//'
      return
    fi
    if [ -z "$repo" ] && [ -e "$dir/.git" ]; then
      repo="$dir"
    fi
    [ "$dir" = "/" ] && break
    dir="$(dirname "$dir")"
  done
  basename "${repo:-$1}"
}
PROJECT="$(project_name "$CWD")"
[ -n "$PROJECT" ] || exit 0

RESPONSE="$(curl -sS --max-time 5 -w $'\n%{http_code}' \
  -H "X-API-Key: $WORKBUTTONS_API_KEY" \
  --data-urlencode "action=$ACTION" --data-urlencode "project=$PROJECT" \
  "${WORKBUTTONS_URL%/}/api.php" 2>&1)" || { warn "Server not reachable: ${RESPONSE%$'\n'*}"; exit 0; }
CODE="${RESPONSE##*$'\n'}"
BODY="${RESPONSE%$'\n'*}"
[ "$CODE" = "200" ] && exit 0

MESSAGE="$(jq -r '.error // empty' <<<"$BODY" 2>/dev/null)"
MESSAGE="${MESSAGE:-HTTP $CODE}"
if [ "$ACTION" = "start" ]; then
  # Notify the user once per session, not on every prompt
  MARK="${TMPDIR:-/tmp}/workbuttons-${SESSION:-unknown}.warned"
  if [ ! -e "$MARK" ]; then
    : > "$MARK"
    jq -nc --arg m "Workbuttons: $MESSAGE No time tracking for this session." '{systemMessage: $m}'
  fi
else
  warn "$MESSAGE"
fi
exit 0
