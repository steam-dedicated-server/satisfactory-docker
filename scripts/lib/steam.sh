#!/usr/bin/env bash
# steam.sh — steamcmd wrappers.
# shellcheck shell=bash

[[ -n "${SAT_STEAM_LOADED:-}" ]] && return 0
readonly SAT_STEAM_LOADED=1

# Resolve steamcmd binary: prefer pre-installed image binary, fall back to PATH.
sat::steam::cmd() {
  local bin="${STEAMCMD_BIN:-/home/steam/steamcmd/steamcmd.sh}"
  if [[ ! -x "$bin" ]]; then
    bin=$(command -v steamcmd || true)
    [[ -z "$bin" ]] && sat::die "steamcmd not found (set STEAMCMD_BIN or install steamcmd)"
  fi
  "$bin" "$@"
}

# Internal: app_update, optionally appending the `validate` token.
#
# Satisfactory uses a single Steam app id (1690800) for both the SteamCMD
# download and the runtime — no `steam_appid.txt` rewrite is needed.
# The branch is selected via `-beta <branch>`:
#   - public        → stable release
#   - experimental  → experimental branch
sat::steam::_app_update() {
  local mode=${1:-}
  local -a extra=()
  if [[ "$mode" == "validate" ]]; then
    extra+=(validate)
  fi

  sat::config::require INSTALL_DIR STEAM_APP_ID STEAM_USER BRANCH
  install -d -m 0755 "$INSTALL_DIR"

  sat::log::info "steamcmd app_update ${STEAM_APP_ID} -beta ${BRANCH} (user=${STEAM_USER}) → ${INSTALL_DIR}"
  # Flags:
  #   +@ShutdownOnFailedCommand 1 — exit non-zero on first failed step
  #     (otherwise steamcmd may swallow errors and return 0).
  #   +@NoPromptForPassword 1     — fail fast on bad creds instead of
  #     blocking on an interactive prompt.
  #   +app_license_request        — pre-warm the anonymous license
  #     cache; avoids transient "Missing configuration" on first run.
  sat::retry sat::steam::cmd \
    +@ShutdownOnFailedCommand 1 \
    +@NoPromptForPassword 1 \
    +force_install_dir "$INSTALL_DIR" \
    +login "$STEAM_USER" \
    +app_license_request "$STEAM_APP_ID" \
    +app_update "$STEAM_APP_ID" -beta "$BRANCH" "${extra[@]}" \
    +quit

  sat::log::ok "steamcmd app_update finished"
}

sat::steam::install()  { sat::steam::_app_update validate; }
sat::steam::update()   { sat::steam::_app_update; }
sat::steam::validate() { sat::steam::_app_update validate; }

sat::steam::login() {
  sat::config::require STEAM_USER
  if [[ "$STEAM_USER" == "anonymous" ]]; then
    sat::log::info "STEAM_USER=anonymous — login not required"
    return 0
  fi
  sat::log::info "interactive steamcmd login as ${STEAM_USER}"
  sat::steam::cmd +login "$STEAM_USER" +quit
}
