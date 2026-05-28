#!/usr/bin/env bash
# settings.sh — generate Satisfactory INI config files from env vars.
#
# Satisfactory reads five INI files under FactoryGame/Saved/Config/LinuxServer/.
# We render them from templates in config/templates/ using `envsubst`.
# Templates and key list derived from indifferentbroccoli/satisfactory-server-docker
# (GPL-3.0) — see README "Credits" for attribution.
# shellcheck shell=bash

[[ -n "${SAT_SETTINGS_LOADED:-}" ]] && return 0
readonly SAT_SETTINGS_LOADED=1

sat::settings::_config_dir() {
  printf '%s/FactoryGame/Saved/Config/LinuxServer' "$INSTALL_DIR"
}

sat::settings::_templates_dir() {
  printf '%s/templates' "$SAT_CONFIG_DIR"
}

# Render one template into the LinuxServer config dir using envsubst.
sat::settings::_render() {
  local name=$1
  local templates dest
  templates=$(sat::settings::_templates_dir)
  dest="$(sat::settings::_config_dir)/${name}"

  install -d -m 0755 "$(dirname "$dest")"
  envsubst < "${templates}/${name}.template" > "$dest"
  sat::log::info "rendered ${dest}"
}

# Defaults for every variable the templates reference. Setting them here
# (instead of just baking into defaults.env) means rendering still works
# when only a subset of the env is supplied — useful when settings.sh
# runs against a thin per-server override file.
sat::settings::_apply_defaults() {
  # Engine.ini
  export CONFIGURED_INTERNET_SPEED=${CONFIGURED_INTERNET_SPEED:-104857600}
  export CONFIGURED_LAN_SPEED=${CONFIGURED_LAN_SPEED:-104857600}
  export MAX_CLIENT_RATE=${MAX_CLIENT_RATE:-104857600}
  export MAX_INTERNET_CLIENT_RATE=${MAX_INTERNET_CLIENT_RATE:-104857600}

  # Game.ini
  export TOTAL_NET_BANDWIDTH=${TOTAL_NET_BANDWIDTH:-104857600}
  export MAX_DYNAMIC_BANDWIDTH=${MAX_DYNAMIC_BANDWIDTH:-104857600}
  export MIN_DYNAMIC_BANDWIDTH=${MIN_DYNAMIC_BANDWIDTH:-104857600}
  export MAX_POSITION_ERROR_SQUARED=${MAX_POSITION_ERROR_SQUARED:-"32.00f"}
  export MOVE_REP_SIZE=${MOVE_REP_SIZE:-"512.0f"}
  export CLIENT_ADJUST_UPDATE_COST=${CLIENT_ADJUST_UPDATE_COST:-"512.0f"}
  export MOVEMENT_TIME_DISCREPANCY_DETECTION=${MOVEMENT_TIME_DISCREPANCY_DETECTION:-false}
  export MOVEMENT_TIME_DISCREPANCY_RESOLUTION=${MOVEMENT_TIME_DISCREPANCY_RESOLUTION:-false}
  export MOVEMENT_TIME_DISCREPANCY_FORCE_CORRECTIONS_DURING_RESOLUTION=${MOVEMENT_TIME_DISCREPANCY_FORCE_CORRECTIONS_DURING_RESOLUTION:-false}
  export MAX_CLIENT_UPDATE_INTERVAL=${MAX_CLIENT_UPDATE_INTERVAL:-"2.20f"}
  export MAX_MOVE_DELTA_TIME=${MAX_MOVE_DELTA_TIME:-"0.700f"}
  export MAX_CLIENT_SMOOTHING_DELTA_TIME=${MAX_CLIENT_SMOOTHING_DELTA_TIME:-"2.20f"}
  export MAX_CLIENT_FORCED_UPDATE_DURATION=${MAX_CLIENT_FORCED_UPDATE_DURATION:-"1.0f"}
  export CLIENT_NET_SEND_MOVE_DELTA_TIME=${CLIENT_NET_SEND_MOVE_DELTA_TIME:-"0.0332"}
  export CLIENT_NET_SEND_MOVE_DELTA_TIME_STATIONARY=${CLIENT_NET_SEND_MOVE_DELTA_TIME_STATIONARY:-"0.0664"}
  export CLIENT_NET_SEND_MOVE_THROTTLE_OVER_PLAYER_COUNT=${CLIENT_NET_SEND_MOVE_THROTTLE_OVER_PLAYER_COUNT:-99}
  export SERVER_FORCED_UPDATE_HITCH_THRESHOLD=${SERVER_FORCED_UPDATE_HITCH_THRESHOLD:-"2.800f"}
  export CONNECTION_TIMEOUT=${CONNECTION_TIMEOUT:-300.0}
  export INITIAL_CONNECT_TIMEOUT=${INITIAL_CONNECT_TIMEOUT:-300.0}
  export MAX_PLAYERS=${MAX_PLAYERS:-4}

  # GameUserSettings.ini
  export INT_VALUES=${INT_VALUES:-"()"}
  export FLOAT_VALUES=${FLOAT_VALUES:-"((\"FG.AutosaveInterval\", 300))"}
  export PRIMARY_LANGUAGE=${PRIMARY_LANGUAGE:-""}
  export CURRENT_FG_GAME_USER_SETTINGS_VERSION=${CURRENT_FG_GAME_USER_SETTINGS_VERSION:-0}
  export PREFERRED_ONLINE_INTEGRATION_MODE=${PREFERRED_ONLINE_INTEGRATION_MODE:-"Undefined"}
  export USE_VSYNC=${USE_VSYNC:-False}
  export USE_DYNAMIC_RESOLUTION=${USE_DYNAMIC_RESOLUTION:-False}
  export RESOLUTION_SIZE_X=${RESOLUTION_SIZE_X:-1280}
  export RESOLUTION_SIZE_Y=${RESOLUTION_SIZE_Y:-720}
  export LAST_USER_CONFIRMED_RESOLUTION_SIZE_X=${LAST_USER_CONFIRMED_RESOLUTION_SIZE_X:-1280}
  export LAST_USER_CONFIRMED_RESOLUTION_SIZE_Y=${LAST_USER_CONFIRMED_RESOLUTION_SIZE_Y:-720}
  export WINDOW_POS_X=${WINDOW_POS_X:-"-1"}
  export WINDOW_POS_Y=${WINDOW_POS_Y:-"-1"}
  export FULLSCREEN_MODE=${FULLSCREEN_MODE:-1}
  export LAST_CONFIRMED_FULLSCREEN_MODE=${LAST_CONFIRMED_FULLSCREEN_MODE:-1}
  export PREFERRED_FULLSCREEN_MODE=${PREFERRED_FULLSCREEN_MODE:-1}
  export VERSION=${VERSION:-5}
  export AUDIO_QUALITY_LEVEL=${AUDIO_QUALITY_LEVEL:-0}
  export LAST_CONFIRMED_AUDIO_QUALITY_LEVEL=${LAST_CONFIRMED_AUDIO_QUALITY_LEVEL:-0}
  export FRAME_RATE_LIMIT=${FRAME_RATE_LIMIT:-0.000000}
  export DESIRED_SCREEN_WIDTH=${DESIRED_SCREEN_WIDTH:-1280}
  export DESIRED_SCREEN_HEIGHT=${DESIRED_SCREEN_HEIGHT:-720}
  export LAST_USER_CONFIRMED_DESIRED_SCREEN_WIDTH=${LAST_USER_CONFIRMED_DESIRED_SCREEN_WIDTH:-1280}
  export LAST_USER_CONFIRMED_DESIRED_SCREEN_HEIGHT=${LAST_USER_CONFIRMED_DESIRED_SCREEN_HEIGHT:-720}
  export LAST_RECOMMENDED_SCREEN_WIDTH=${LAST_RECOMMENDED_SCREEN_WIDTH:-"-1.000000"}
  export LAST_RECOMMENDED_SCREEN_HEIGHT=${LAST_RECOMMENDED_SCREEN_HEIGHT:-"-1.000000"}
  export LAST_CPU_BENCHMARK_RESULT=${LAST_CPU_BENCHMARK_RESULT:-"-1.000000"}
  export LAST_GPU_BENCHMARK_RESULT=${LAST_GPU_BENCHMARK_RESULT:-"-1.000000"}
  export LAST_GPU_BENCHMARK_MULTIPLIER=${LAST_GPU_BENCHMARK_MULTIPLIER:-1.000000}
  export USE_HDR_DISPLAY_OUTPUT=${USE_HDR_DISPLAY_OUTPUT:-False}
  export HDR_DISPLAY_OUTPUT_NITS=${HDR_DISPLAY_OUTPUT_NITS:-1000}
  export RESOLUTION_QUALITY=${RESOLUTION_QUALITY:-100.000000}
  export VIEW_DISTANCE_QUALITY=${VIEW_DISTANCE_QUALITY:-3}
  export ANTI_ALIASING_QUALITY=${ANTI_ALIASING_QUALITY:-3}
  export SHADOW_QUALITY=${SHADOW_QUALITY:-3}
  export GLOBAL_ILLUMINATION_QUALITY=${GLOBAL_ILLUMINATION_QUALITY:-3}
  export REFLECTION_QUALITY=${REFLECTION_QUALITY:-3}
  export POST_PROCESS_QUALITY=${POST_PROCESS_QUALITY:-3}
  export TEXTURE_QUALITY=${TEXTURE_QUALITY:-3}
  export EFFECTS_QUALITY=${EFFECTS_QUALITY:-3}
  export FOLIAGE_QUALITY=${FOLIAGE_QUALITY:-3}
  export SHADING_QUALITY=${SHADING_QUALITY:-3}
  export USE_DESIRED_SCREEN_HEIGHT=${USE_DESIRED_SCREEN_HEIGHT:-False}

  # ServerSettings.ini
  export AUTO_PAUSE=${AUTO_PAUSE:-True}
  export AUTO_SAVE_ON_DISCONNECT=${AUTO_SAVE_ON_DISCONNECT:-True}
}

# Update only the MaxPlayers entry in Game.ini in-place, idempotently.
# Runs after compile (or instead of compile when GENERATE_SETTINGS=false),
# so MAX_PLAYERS is always honored even if the operator has hand-edited
# other Game.ini keys.
sat::settings::update_max_players() {
  local config_file
  config_file="$(sat::settings::_config_dir)/Game.ini"
  local max=${MAX_PLAYERS:-8}

  if [[ ! -f "$config_file" ]]; then
    sat::log::warn "Game.ini not found at $config_file — skipping MaxPlayers update"
    return 0
  fi

  if grep -q "^MaxPlayers=" "$config_file"; then
    sed -i "s/^MaxPlayers=.*/MaxPlayers=${max}/" "$config_file"
  elif grep -q "^\[/Script/Engine.GameSession\]" "$config_file"; then
    sed -i "/^\[\/Script\/Engine.GameSession\]/a MaxPlayers=${max}" "$config_file"
  else
    cat >> "$config_file" <<EOF

[/Script/Engine.GameSession]
MaxPlayers=${max}
EOF
  fi
  sat::log::info "MaxPlayers=${max} in $config_file"
}

# Public: compile all INI files (when GENERATE_SETTINGS=true).
sat::settings::compile() {
  sat::config::require INSTALL_DIR
  sat::require envsubst

  if [[ "${GENERATE_SETTINGS:-true}" != "true" ]]; then
    sat::log::warn "GENERATE_SETTINGS=${GENERATE_SETTINGS:-(unset)} — keeping existing INI files"
    sat::settings::update_max_players
    return 0
  fi

  sat::settings::_apply_defaults
  sat::settings::_render Engine.ini
  sat::settings::_render Game.ini
  sat::settings::_render GameUserSettings.ini
  sat::settings::_render Scalability.ini
  sat::settings::_render ServerSettings.ini
  sat::settings::update_max_players
  sat::log::ok "settings compiled into $(sat::settings::_config_dir)"
}
