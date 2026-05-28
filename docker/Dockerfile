# syntax=docker/dockerfile:1.7
# ============================================================
#  Satisfactory dedicated server image
#  - Multi-stage: pull steamcmd in a downloader stage so the
#    runtime layer cache stays stable across script changes.
#  - tini as PID 1 for clean signal forwarding (no zombies).
#  - HTTPS API healthcheck (Satisfactory's /api/v1 HealthCheck).
#  - INI generation via envsubst over templates in config/templates.
# ============================================================

# ---------- Stage 1: steamcmd downloader ----------
FROM ubuntu:24.04 AS steamcmd

# `pipefail` so a mid-download curl failure fails the whole pipeline
# (otherwise tar may exit 0 on a truncated archive).
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt,sharing=locked \
    apt-get update && \
    apt-get install -y --no-install-recommends \
      ca-certificates curl

WORKDIR /opt/steamcmd
RUN curl -fsSL "https://steamcdn-a.akamaihd.net/client/installer/steamcmd_linux.tar.gz" \
    | tar -xz


# ---------- Stage 2: runtime ----------
FROM ubuntu:24.04 AS runtime

ARG STEAM_UID=1000
ARG STEAM_GID=1001

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    IN_DOCKER=1 \
    HOME=/mnt/steam \
    PATH=/opt/satisfactory/scripts:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

# Runtime deps:
#   lib32gcc-s1 / lib32stdc++6 — steamcmd is a 32-bit binary
#   python3-minimal            — healthcheck.py (HTTPS POST, pure stdlib)
#   gettext-base               — envsubst for INI template generation
#   tini                       — PID 1 signal forwarding + zombie reaping
#   ca-certificates            — TLS for steamcmd, self-cert API still
#                                needs the system trust bundle to be valid
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt,sharing=locked \
    apt-get update && \
    apt-get install -y --no-install-recommends \
      ca-certificates \
      gettext-base \
      lib32gcc-s1 \
      lib32stdc++6 \
      python3-minimal \
      tini && \
    rm -rf /var/lib/apt/lists/*

# Ubuntu 24.04 ships a default `ubuntu` user at UID/GID 1000.
# Reclaim that UID for `steam` so volumes built on earlier
# base images keep matching ownership.
RUN if id ubuntu >/dev/null 2>&1; then userdel --remove ubuntu; fi && \
    if getent group ubuntu >/dev/null;   then groupdel ubuntu;   fi && \
    groupadd --system --gid "${STEAM_GID}" steam && \
    useradd  --system --uid "${STEAM_UID}" --gid steam \
             --home-dir /mnt/steam --shell /usr/sbin/nologin \
             steam

# Persistent data volume — holds steamcmd state, the game install,
# and Satisfactory's save data (HOME=/mnt/steam → saves land under
# /mnt/steam/.config/Epic/FactoryGame/Saved/SaveGames). One volume
# means one backup target.
RUN install -d -o steam -g steam -m 0755 /mnt/steam
VOLUME ["/mnt/steam"]

# steamcmd lives in the image (NOT in /mnt/steam) so volume mounts
# don't shadow it.
COPY --from=steamcmd --chown=steam:steam /opt/steamcmd /home/steam/steamcmd

# App files — order matters for layer caching:
#   1. healthcheck (rarely changes)
#   2. config defaults + INI templates
#   3. libraries
#   4. main CLI (changes most often)
WORKDIR /opt/satisfactory
COPY --chown=steam:steam --chmod=0755 docker/healthcheck.py ./healthcheck.py
COPY --chown=steam:steam config/                            ./config/
COPY --chown=steam:steam scripts/lib/                       ./scripts/lib/
COPY --chown=steam:steam --chmod=0755 scripts/sat           ./scripts/sat

USER steam

# Pre-warm steamcmd: downloads its own bootstrap files now so the
# first runtime `install` only pays for the Satisfactory app_update.
RUN /home/steam/steamcmd/steamcmd.sh +quit || true

# Satisfactory ports (Update 8+):
#   7777/udp + 7777/tcp — game traffic and HTTPS management API
#   7778/tcp            — reliable messaging channel
EXPOSE 7777/udp 7777/tcp 7778/tcp

HEALTHCHECK --interval=30s --timeout=10s --start-period=300s --retries=3 \
  CMD python3 /opt/satisfactory/healthcheck.py || exit 1

ENTRYPOINT ["/usr/bin/tini", "--", "/opt/satisfactory/scripts/sat"]
CMD ["help"]
