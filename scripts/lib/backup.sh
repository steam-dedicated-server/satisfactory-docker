#!/usr/bin/env bash
# backup.sh — save-data backup.
# shellcheck shell=bash

[[ -n "${SAT_BACKUP_LOADED:-}" ]] && return 0
readonly SAT_BACKUP_LOADED=1

# Satisfactory writes saves to $HOME/.config/Epic/FactoryGame/Saved.
# With HOME=/mnt/steam (set in the Dockerfile) that resolves to
#   /mnt/steam/.config/Epic/FactoryGame/Saved/SaveGames
# We back up the whole `Saved` directory so blueprints, server settings,
# and screenshots travel along with the world saves.
sat::backup::_save_root() {
  printf '%s/.config/Epic/FactoryGame/Saved' "$HOME"
}

sat::backup::create() {
  local src
  src=$(sat::backup::_save_root)
  local dest="${BACKUP_DIR:-${HOME}/backups}"

  if [[ ! -d "$src" ]]; then
    sat::die "save directory not found: $src"
  fi

  install -d -m 0755 "$dest"
  local ts
  ts=$(date -u +%Y%m%dT%H%M%SZ)
  local archive="$dest/satisfactory-saved-${ts}.tar.gz"

  sat::log::info "backing up ${src} → ${archive}"
  tar -C "$(dirname "$src")" -czf "$archive" "$(basename "$src")"
  local size
  size=$(stat -c%s "$archive" 2>/dev/null || echo "?")
  sat::log::ok "backup complete: $archive (${size} bytes)"
}
