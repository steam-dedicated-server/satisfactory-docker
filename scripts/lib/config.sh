#!/usr/bin/env bash
# config.sh — env loading and validation.
# shellcheck shell=bash

[[ -n "${SAT_CONFIG_LOADED:-}" ]] && return 0
readonly SAT_CONFIG_LOADED=1

# Load defaults first, then optional user override file.
# Order of precedence (lowest → highest):
#   1. defaults.env
#   2. $SAT_CONFIG_FILE or config/server.env
#   3. existing environment (already exported by caller)
sat::config::load() {
  local defaults="${SAT_CONFIG_DIR}/defaults.env"
  local custom="${SAT_CONFIG_FILE:-${SAT_CONFIG_DIR}/server.env}"

  if [[ -f "$defaults" ]]; then
    set -o allexport
    # shellcheck source=/dev/null
    . "$defaults"
    set +o allexport
  fi

  if [[ -f "$custom" ]]; then
    sat::log::info "loading config: $custom"
    set -o allexport
    # shellcheck source=/dev/null
    . "$custom"
    set +o allexport
  fi
}

# Fail fast if any of the named variables is empty.
sat::config::require() {
  local missing=()
  local var
  for var in "$@"; do
    if [[ -z "${!var:-}" ]]; then
      missing+=("$var")
    fi
  done
  if (( ${#missing[@]} > 0 )); then
    sat::die "missing required config: ${missing[*]} (see config/server.example.env)"
  fi
}

sat::config::print() {
  cat <<EOF
[config]
  INSTALL_DIR        = ${INSTALL_DIR:-(unset)}
  STEAM_USER         = ${STEAM_USER:-(unset)}
  STEAM_APP_ID       = ${STEAM_APP_ID:-(unset)}
  BRANCH             = ${BRANCH:-(unset)}
  GAME_PORT          = ${GAME_PORT:-(unset)}
  RELIABLE_PORT      = ${RELIABLE_PORT:-(unset)}
  SERVER_IP          = ${SERVER_IP:-(unset)}
  MAX_PLAYERS        = ${MAX_PLAYERS:-(unset)}
  GENERATE_SETTINGS  = ${GENERATE_SETTINGS:-(unset)}
  BACKUP_DIR         = ${BACKUP_DIR:-(unset)}
EOF
}
