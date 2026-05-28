#!/usr/bin/env bash
# common.sh — logging, retries, basic utilities.
# Sourced by scripts/sat. Do NOT enable `set -e` here; the caller decides.
# shellcheck shell=bash

[[ -n "${SAT_COMMON_LOADED:-}" ]] && return 0
readonly SAT_COMMON_LOADED=1

# ---------- Colors (only when stderr is a TTY) ----------
if [[ -t 2 ]]; then
  readonly SAT_RED=$'\033[31m'
  readonly SAT_YELLOW=$'\033[33m'
  readonly SAT_GREEN=$'\033[32m'
  readonly SAT_BLUE=$'\033[34m'
  readonly SAT_DIM=$'\033[2m'
  readonly SAT_RESET=$'\033[0m'
else
  readonly SAT_RED=''  SAT_YELLOW=''  SAT_GREEN=''  SAT_BLUE=''  SAT_DIM=''  SAT_RESET=''
fi

# ---------- Logging ----------
sat::log::_write() {
  local level=$1 color=$2 msg=$3
  printf '%s[%s]%s %s%-5s%s %s\n' \
    "$SAT_DIM" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$SAT_RESET" \
    "$color" "$level" "$SAT_RESET" \
    "$msg" >&2
}

sat::log::debug() {
  if [[ "${SAT_LOG_LEVEL:-info}" == "debug" ]]; then
    sat::log::_write DEBUG "$SAT_DIM" "$*"
  fi
}

sat::log::info()  { sat::log::_write INFO  "$SAT_BLUE"   "$*"; }
sat::log::warn()  { sat::log::_write WARN  "$SAT_YELLOW" "$*"; }
sat::log::error() { sat::log::_write ERROR "$SAT_RED"    "$*"; }
sat::log::ok()    { sat::log::_write OK    "$SAT_GREEN"  "$*"; }

sat::die() {
  sat::log::error "$*"
  exit 1
}

# ---------- Retry with exponential backoff ----------
# Usage: sat::retry <cmd> [args...]
# Tunable via SAT_RETRY_MAX (default 5) and SAT_RETRY_DELAY (default 2s, doubles).
sat::retry() {
  local max=${SAT_RETRY_MAX:-5}
  local delay=${SAT_RETRY_DELAY:-2}
  local attempt=1
  local rc=0
  while (( attempt <= max )); do
    if "$@"; then return 0; fi
    rc=$?
    if (( attempt == max )); then break; fi
    sat::log::warn "attempt ${attempt}/${max} failed (rc=${rc}); retrying in ${delay}s"
    sleep "$delay"
    delay=$(( delay * 2 ))
    attempt=$(( attempt + 1 ))
  done
  sat::log::error "all ${max} attempts failed"
  return "$rc"
}

# ---------- Require external commands ----------
sat::require() {
  local missing=()
  local c
  for c in "$@"; do
    command -v "$c" >/dev/null 2>&1 || missing+=("$c")
  done
  if (( ${#missing[@]} > 0 )); then
    sat::die "missing required commands: ${missing[*]}"
  fi
}

# ---------- Help ----------
sat::help() {
  cat <<'EOF'
sat — Satisfactory dedicated server CLI

Usage: sat <command> [args...]

Server lifecycle:
  install         Download / install the dedicated server (validates files)
  update          Update the dedicated server to the latest build
  validate        Re-validate game files via steamcmd
  run, start      Compile settings + start the dedicated server
  health          HTTPS API healthcheck against GAME_PORT

Steam:
  login           Interactive steamcmd login (only for non-anonymous accounts)

Settings:
  settings        Re-compile INI files from environment without starting

Operations:
  backup          Tar+gzip Satisfactory save data into BACKUP_DIR
  config          Print effective configuration
  shell           Drop into an interactive bash
  version         Print version
  help            Show this help

Environment:
  See config/server.example.env for the full list of variables.
EOF
}
