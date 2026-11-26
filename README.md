# MOBA Offline 5v5 (Clean-Room Prototype)

Clean-room offline 5v5 MOBA experiment built with **Go + SQLite (local server)** and **Godot 4 (`gl_compatibility` / GLES3)** targeting Linux desktop and physical Android devices via ADB.

## Architecture

| Component | Path | Responsibility |
| --- | --- | --- |
| **Shared Catalog** | `shared/data/` | Data-driven definitions for 5 Hero archetypes, 15 Skins, 18 Items, 6 Emblems, 6 Battle Spells |
| **Go Local Server** | `server/` | HTTP JSON API (`127.0.0.1:8080`) + pure-Go SQLite (`modernc.org/sqlite`) for profile, currencies, owned heroes/skins, preparations, and match history |
| **Godot 4 Client** | `client/` | Mobile Legends-style 3D Lobby, Shop, Heroes/Skins, Preparation (Builds/Emblem/Spell), 5v5 Draft, 3D 3-Lane Arena vs AI, Post-Match |
| **Scripts** | `scripts/` | `sync_data.sh`, `start_server.sh`, `deploy_android.sh`, `backup_gdrive.sh` |

## Dual-Mode Offline Persistence

- **Connected to Laptop (`LOCAL GO`)**: Godot syncs with `http://127.0.0.1:8080` (via local loopback on Linux or `adb reverse tcp:8080 tcp:8080` over USB on Android).
- **Standalone Unplugged (`STANDALONE OFFLINE`)**: When no Go server is reachable, the client runs 100% locally using bundled `res://data/*.json` and `user://offline_save.json`.

## Running Locally on Arch Linux

1. **Install Godot 4** (if not installed yet):
   ```bash
   sudo pacman -S godot
   ```
2. **Start the Go Local Server**:
   ```bash
   ./scripts/start_server.sh
   ```
3. **Run the Godot Client on Desktop** (optional quick check):
   ```bash
   godot --path ./client
   ```

## Deploying & Testing on Physical Android Phone (No Emulator)

1. Open Godot Editor once and install **Android Export Templates** (`Editor -> Manage Export Templates -> Download and Install`).
2. In `Editor -> Editor Settings -> Export -> Android`, set:
   - **Java SDK Path**: `/usr/lib/jvm/java-17-openjdk`
   - **Android SDK Path**: `~/Android/Sdk`
3. Connect your Android phone via USB with **USB Debugging** enabled.
4. Run:
   ```bash
   ./scripts/deploy_android.sh
   ```
5. To play with Go SQLite sync over USB, keep `./scripts/start_server.sh` running on your laptop (`deploy_android.sh` runs `adb reverse tcp:8080 tcp:8080` automatically). Unplugging the phone switches seamlessly to `STANDALONE OFFLINE`.
