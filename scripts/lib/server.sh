#!/usr/bin/env bash
# server.sh — dedicated server lifecycle.
# shellcheck shell=bash

[[ -n "${SAT_SERVER_LOADED:-}" ]] && return 0
readonly SAT_SERVER_LOADED=1

# FactoryServer.sh is a wrapper that exec's FactoryServer-Linux-Shipping
# with the right LD_LIBRARY_PATH set. Using the wrapper means we don't
# duplicate that logic here.
sat::server::_binary() {
  printf '%s/FactoryServer.sh' "$INSTALL_DIR"
}

sat::server::_assert_installed() {
  local bin
  bin=$(sat::server::_binary)
  if [[ ! -x "$bin" ]]; then
    sat::die "server binary not found at $bin — run 'sat install' first"
  fi
}

# UE5 dedicated servers built with the Steam SDK dlopen steamclient.so
# from $HOME/.steam/sdk{32,64}/. steamcmd drops the runtime under
# different paths depending on version, so search known locations and
# symlink the first hit.
sat::server::_link_steamclient() {
  local arch link target candidate
  for arch in 32 64; do
    link="$HOME/.steam/sdk${arch}/steamclient.so"
    [[ -e "$link" ]] && continue

    target=""
    for candidate in \
      "$HOME/.steam/steamcmd/linux${arch}/steamclient.so" \
      "$HOME/Steam/steamcmd/linux${arch}/steamclient.so" \
      "$HOME/.steam/steam/linux${arch}/steamclient.so" \
      "$HOME/.steam/Steam/linux${arch}/steamclient.so" \
      "/home/steam/steamcmd/linux${arch}/steamclient.so"; do
      if [[ -e "$candidate" ]]; then
        target="$candidate"
        break
      fi
    done

    if [[ -z "$target" ]]; then
      sat::log::warn "steamclient.so for linux${arch} not found in any expected path"
      continue
    fi

    mkdir -p "$(dirname "$link")"
    ln -sfT "$target" "$link"
    sat::log::info "linked $link → $target"
  done
}

# Sanity-check the host has enough memory for a UE5 server.
# Soft-warns rather than aborting, so K8s scheduling decisions stay in
# the operator's hands.
sat::server::_memory_check() {
  local need=${SAT_MIN_MEMORY_GB:-12}
  local avail_gb
  if ! avail_gb=$(awk '/MemAvailable/ {printf("%d", $2 / 1024 / 1024)}' /proc/meminfo 2>/dev/null); then
    return 0
  fi
  if (( avail_gb < need )); then
    sat::log::warn "only ${avail_gb} GB MemAvailable — Satisfactory recommends ${need} GB+"
  fi
}

sat::server::run() {
  sat::config::require INSTALL_DIR GAME_PORT RELIABLE_PORT SERVER_IP

  sat::server::_assert_installed
  sat::config::print
  sat::server::_memory_check

  # Compile INI files from env (no-op when GENERATE_SETTINGS=false,
  # except for MaxPlayers which is always applied).
  sat::settings::compile

  sat::server::_link_steamclient

  # Help libraries that dlopen by name (not absolute path) find
  # steamclient.so.
  export LD_LIBRARY_PATH="$HOME/.steam/sdk64:$HOME/.steam/sdk32${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"

  # Headroom for FDs (Steam SDK + many concurrent player connections).
  ulimit -n 65536 2>/dev/null || true

  # Bias the scheduler toward the game thread. Soft-fail: a negative
  # nice value needs CAP_SYS_NICE — without it renice is a no-op and
  # FactoryServer runs at default priority. In k8s, grant via:
  #   capabilities: { add: ["SYS_NICE"] }
  renice -n -5 $$ >/dev/null 2>&1 || true

  local bin
  bin=$(sat::server::_binary)

  # Built-in flags (matches the upstream indifferentbroccoli reference):
  #   -Port=                            — game UDP port
  #   -ReliablePort=                    — reliable messaging TCP port
  #   -ExternalReliablePort=            — reliable port advertised to
  #                                       clients (= ReliablePort behind
  #                                       a plain NAT)
  #   -ini:Engine:[HTTPServer.Listeners]:DefaultBindAddress=any
  #                                     — HTTPS management API listens
  #                                       on every interface
  local -a args=(
    "-Port=${GAME_PORT}"
    "-ReliablePort=${RELIABLE_PORT}"
    "-ExternalReliablePort=${RELIABLE_PORT}"
    "-multihome=${SERVER_IP}"
    "-ini:Engine:[HTTPServer.Listeners]:DefaultBindAddress=any"
  )

  # Append extra UE CLI flags verbatim (word-split intentional)
  if [[ -n "${SERVER_OPTIONS:-}" ]]; then
    # shellcheck disable=SC2206
    args+=(${SERVER_OPTIONS})
  fi

  sat::log::info "starting dedicated server on ${SERVER_IP}:${GAME_PORT} (reliable ${RELIABLE_PORT}, branch ${BRANCH:-public})"
  # exec → become PID 1's child of tini; signals forward cleanly.
  exec "$bin" "${args[@]}"
}
