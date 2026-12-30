# {{project}}

Starter Roblox game template built with [Rojo](https://github.com/rojo-rbx/rojo), strict Luau, offline Lune unit tests, and Studio Jest-Lua integration tests.

## Create a project from this template

1. Create a new repository from this template on GitHub and clone it.
2. Replace `{{owner}}` and `{{project}}` placeholders:

```bash
sh apply-template.sh
```

3. *(Optional)* Configure Git LFS for binary assets (images, audio, video including `.mp4`, 3D models, `.rbxl`/`.rbxm`):

```bash
sh setup-lfs.sh
```

> Git LFS is intentionally **not** pre-initialized inside the template repository because GitHub repository templates do not support Git LFS.

4. Install toolchain, packages, and pre-commit hooks:

```bash
rokit install
wally install
wally-package-types -s sourcemap.json Packages/
prek install
```

## Project Layout

```text
src/
├── shared/
│   ├── Config/Strings.luau   # EN/FR localization + structured error helpers
│   ├── Net/Remotes.luau      # Centralized typed RemoteFunction/RemoteEvent registry
│   └── Hello.luau
├── server/
│   ├── PlayerDataService.luau # DataStore starter (session lock, retries, read-only guard, receipt dedup)
│   └── init.server.luau
└── client/
    ├── UI/Theme.luau         # Responsive UIScale, scroll-restore, scrollbar-safe responsive grids
    └── init.client.luau
tests/
├── unit/                     # Offline Lune tests (run.luau + virtual DataModel harness.luau)
└── integration/              # Studio Jest-Lua specs (mounted via test.project.json)
tools/scripts/                # luau-typecheck.sh, run-unit-tests.sh, run-studio-tests.sh
```

## Key Commands

```bash
# Build the place file for Roblox Studio
rojo build -o "{{project}}.rbxlx"

# Start live sync server
rojo serve

# Lint, type-check, and run tests
selene src/
tools/scripts/luau-typecheck.sh
tools/scripts/run-unit-tests.sh
tools/scripts/run-studio-tests.sh

# Run all pre-commit hooks
prek run --all-files
```

## VS Code `settings.json`

```json
{
  "[lua]": {
    "editor.defaultFormatter": "JohnnyMorganz.stylua",
    "editor.formatOnSave": true
  },
  "[luau]": {
    "editor.defaultFormatter": "JohnnyMorganz.stylua",
    "editor.formatOnSave": true
  },
  "workbench.editor.customLabels.patterns": {
    "**/init.lua": "${dirname} (${filename}.${extname})",
    "**/init.luau": "${dirname} (${filename}.${extname})"
  }
}
```

## AI Agent Skills

This template ships with a Roblox game development skill for AI coding agents (Claude Code, Gemini, etc.), providing helper scripts, templates, and reference resources. See [AGENTS.md](AGENTS.md) for architecture rules, tooling commands, and Roblox engineering pitfalls.

Source: [greedychipmunk/agent-skills](https://github.com/greedychipmunk/agent-skills/tree/main/roblox-game-developer)
