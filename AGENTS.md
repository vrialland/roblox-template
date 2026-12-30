# CLAUDE.md

This file provides guidance to AI coding agents when working with code in this repository.

## Project Overview

This is a Roblox game project using Luau, managed with Rojo for syncing code between the filesystem and Roblox Studio. The project follows the standard Roblox client-server-shared architecture with automated linting, type-checking, offline Lune unit tests, and Studio Jest-Lua integration tests.

## Development Environment Setup

Initial setup (after creating a repository from this template):

```bash
# 1. Replace {{owner}} and {{project}} placeholders
sh apply-template.sh

# 2. Optional: initialize Git LFS for binary assets (NOT pre-enabled in the template repo)
sh setup-lfs.sh

# 3. Install Rokit-managed CLI tools & Wally packages
rokit install
wally install
wally-package-types -s sourcemap.json Packages/

# 4. Install pre-commit hooks (prek)
prek install
```

## Key Commands

### Building & Live Sync

```bash
# Build the place file for Roblox Studio
rojo build -o "{{project}}.rbxlx"

# Start development server for live sync
rojo serve
```

### Quality & Testing

```bash
# Lint Luau code
selene src/

# Type-check Luau code (luau-lsp + Rojo sourcemap)
tools/scripts/luau-typecheck.sh

# Run offline Luau unit tests (Lune)
tools/scripts/run-unit-tests.sh

# Build Jest-Lua Studio integration tests (runs automatically if run-in-roblox is available)
tools/scripts/run-studio-tests.sh

# Run all pre-commit hooks manually across the repository
prek run --all-files
```

### Package Management

```bash
# Install dependencies (including DevPackages for Jest-Lua)
wally install

# Generate type definitions for packages
wally-package-types -s sourcemap.json Packages/
```

## Project Structure

- `src/client/` - Client-side scripts (UI, input, controllers; synced to `StarterPlayer.StarterPlayerScripts.Client`)
  - `src/client/UI/Theme.luau` - Palette, responsive `UIScale`, `ScrollingFrame` scroll-restore, and scrollbar-safe responsive grids
- `src/server/` - Server-side scripts (authoritative logic & persistence; synced to `ServerScriptService.Server`)
  - `src/server/PlayerDataService.luau` - DataStore persistence starter with session locking, retries, read-only load failure guard, receipt deduplication, and in-memory fallback
- `src/shared/` - Shared modules accessible by both client and server (synced to `ReplicatedStorage.Shared`)
  - `src/shared/Net/Remotes.luau` - Centralized typed `RemoteFunction` / `RemoteEvent` registry
  - `src/shared/Config/Strings.luau` - EN/FR localization helper with structured error results (`errKey` / `errArgs`)
- `tests/unit/` - Offline Luau unit tests run via Lune (`run.luau` + virtual DataModel `harness.luau`)
- `tests/integration/` - Roblox Studio integration specs run via Jest-Lua (mounted only by `test.project.json`)
- `tools/scripts/` - Shell helpers (`luau-typecheck.sh`, `run-unit-tests.sh`, `run-studio-tests.sh`)
- `Packages/` / `ServerPackages/` / `DevPackages/` - Wally-managed dependencies (`DevPackages/` is test-only)
- `default.project.json` - Production Rojo project configuration
- `test.project.json` - Test Rojo place configuration mounting `DevPackages/` and `tests/integration/`
- `.pre-commit-config.yaml` - `prek` pre-commit hook configuration

### Recommended Asset Pipeline & Git LFS

- Follow the asset flow: `art/` (source `.blend`/`.psd`/concepts, ignored by Rojo) -> `tools/` (export/automation scripts) -> `assets/` (Roblox-ready `.glb`/`.rbxm`/`.png`/audio exports) -> `src/` & `default.project.json`.
- **Git LFS is intentionally NOT initialized in this template repo** because GitHub repository templates do not support Git LFS. After creating a new repo from the template, run `sh setup-lfs.sh` to install LFS hooks and generate `.gitattributes` for images, audio (`.wav`, `.mp3`, `.ogg`, `.flac`, `.aiff`, `.m4a`), video (`.mp4`, `.mov`, `.webm`), 3D (`.blend`, `.fbx`, `.glb`, `.gltf`, `.obj`, `.dae`, `.stl`), and binary Roblox files (`.rbxl`, `.rbxm`).

## Git Conventions

- **Conventional Commits**: All commit messages MUST follow the [Conventional Commits](https://www.conventionalcommits.org/) specification (e.g. `feat:`, `fix:`, `chore:`, `docs:`, `refactor:`)
- **Language**: All commit messages, PR descriptions, code comments, and documentation MUST be written in English

## Coding Standards

- **Strict Typing**: All scripts under `src/` MUST use `--!strict` at the top of every file
- **Type Safety**: Keep `src/` clean under `tools/scripts/luau-typecheck.sh`
- **Code Style**: Use StyLua formatting (automatically applied on save)
- **Testing**: Add `tests/unit/*.spec.luau` (Lune) for pure/server logic and `tests/integration/*.spec.luau` (Jest-Lua) for Roblox-service flows
- **Localization**: Keep exact 1:1 key and `%s`/`%d` placeholder parity between `en` and `fr` tables in `src/shared/Config/Strings.luau` (enforced by `tests/unit/strings.spec.luau`). Return structured errors via `Strings.errorResult(key, ...)` from the server and display them via `Strings.resolveError(result)` on the client.

## Roblox Pitfalls & Engineering Notes

- **Interactive `BillboardGui` buttons**: A `TextButton` inside a `BillboardGui` receives **zero input** when parented in `Workspace`. Always parent interactive `BillboardGui` instances inside `PlayerGui` and set `Adornee = targetPart`.
- **`ContentProvider:PreloadAsync` & `SurfaceAppearance`**: `PreloadAsync` rejects plain MeshId strings (`"Asset type does not match requested type"`) and does **not** support `SurfaceAppearance`. Pass the `MeshPart` instance itself for geometry, and warm up compiled `SurfaceAppearance` PBR texture packs by briefly rendering templates inside a hidden `ViewportFrame`.
- **Translucent `SurfaceAppearance` rendering**: `SurfaceAppearance.AlphaMode.Transparency` requires `BasePart.Transparency >= 0.02` (not `0`) to render smooth alpha blending without dithering.
- **Mobile vs Desktop 3D world taps**: Use `UserInputService.TouchTapInWorld` (checking `processedByUI`) instead of `InputBegan` (`Enum.UserInputType.Touch`) for world clicks so camera drags and UI scrolls never trigger accidental taps.
- **`ScrollingFrame` + `AutomaticCanvasSize`**: Rebuilding children resets `CanvasPosition` on the next layout frame. Use `Theme.captureScrollRestore(scroll)` (waits 2 `RenderStepped` frames before restoring) and `Theme.resetScroll(scroll)` on open/tab switches. For responsive grids inside a `ScrollingFrame`, subtract `ScrollBarThickness` when `VerticalScrollBarInset ~= None` (`Theme.addResponsiveGrid`) because child scale sizing ignores the scrollbar inset.
- **`luau-lsp` solver flag**: Run `luau-lsp analyze` with `--flag:LuauSolverV2=false` (`tools/scripts/luau-typecheck.sh`) to match Roblox Studio's stable Luau solver.
- **DataStore & monetization safety**: Always use session locking and stay read-only when `GetAsync` fails or another live session owns the lock (never overwrite cloud data with defaults). Guard numeric inputs against `NaN`/`±inf`. For `MarketplaceService.ProcessReceipt`, deduplicate by `PurchaseId` (`hasProcessedReceipt` / `recordProcessedReceipt`) and roll back granted state on DataStore save failure.
- **Dev/Debug security**: Never authorize debug/cheat remotes when `game.CreatorId == 0` or in Group-owned games solely from `player.UserId == game.CreatorId`.

## Documentation Lookup

When you need documentation for any library or API (Roblox, Luau, Rojo, Wally, etc.), ALWAYS use the **Context7 MCP server** to fetch up-to-date docs and code examples before answering or writing code.

## Tools Configuration

- **Rojo**: Filesystem sync
- **Wally**: Package management
- **Rokit**: Toolchain manager (`rokit.toml`: `rojo`, `wally`, `wally-package-types`, `luau-lsp`, `lune`, `run-in-roblox`)
- **Selene**: Configured with Roblox standard library for linting
- **StyLua**: Default formatter for Luau files (configured in VS Code settings)
- **prek**: Pre-commit hook runner (`.pre-commit-config.yaml`)
