# satisfactory-docker

Satisfactory dedicated server on Ubuntu Linux / Docker — Compose + Kubernetes ready.

> **Status:** scaffolding in progress. Full quick-start, configuration table, and deployment guides land in a later phase. Track progress in [`.claude/blueprint/checklist-new-game.md`](.claude/blueprint/checklist-new-game.md).

## What this is

A reusable Docker image for hosting a [Satisfactory](https://www.satisfactorygame.com/) dedicated server, built on the patterns documented in [`.claude/blueprint/README.md`](.claude/blueprint/README.md):

- One image, three deploy targets: bare Docker, Compose, Kubernetes
- Container = the binary: game files, steamcmd state, saves, backups on one volume
- A single CLI inside the image: `sat install / update / run / backup / health / shell`
- Fail loudly: `+@ShutdownOnFailedCommand 1`, `set -o pipefail`, healthchecks, proper exit codes

## Credits

This project derives game-server knowledge (app IDs, INI keys, server bring-up sequence, settings compilation) from [`indifferentbroccoli/satisfactory-server-docker`](https://github.com/indifferentbroccoli/satisfactory-server-docker), licensed under GPL-3.0. The container layout, CLI shape, and deployment patterns follow the blueprint extracted from [`steam-dedicated-server/last-oasis-docker`](https://github.com/steam-dedicated-server/last-oasis-docker).

## License

GPL-3.0 — see [`LICENSE`](LICENSE).
