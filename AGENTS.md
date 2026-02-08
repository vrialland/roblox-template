# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

This is a Roblox game project using Luau, managed with Rojo for syncing code between the filesystem and Roblox Studio. The project follows the standard Roblox architecture with client, server, and shared code.

## Development Environment Setup

Initial setup (only needed once):

```bash
rokit init
rokit add rojo
rojo init
rokit add wally
rokit add wally-package-types
wally init
wally install
wally-package-types -s sourcemap.json Packages/
```

## Key Commands

### Building

```bash
# Build the place file for Roblox Studio
rojo build -o "{{project}}.rbxlx"

# Start development server for live sync
rojo serve
```

### Package Management

```bash
# Install dependencies
wally install

# Generate type definitions for packages
wally-package-types -s sourcemap.json Packages/
```

## Project Structure

- `src/client/` - Client-side scripts (runs on each player)
- `src/server/` - Server-side scripts (runs on the server)
- `src/shared/` - Shared modules accessible by both client and server
- `Packages/` - Wally-managed dependencies
- `ServerPackages/` - Server-only dependencies
- `default.project.json` - Rojo project configuration defining how files map to Roblox instances

## Code Architecture

The project uses the standard Roblox client-server architecture:

- **Client scripts** (`src/client/`) execute on each player's device and handle UI, input, and client-side game logic
- **Server scripts** (`src/server/`) execute on the game server and handle authoritative game logic, data persistence, and remote events
- **Shared modules** (`src/shared/`) contain utility functions and data structures used by both client and server

The Rojo configuration maps:

- Client code to `StarterPlayer.StarterPlayerScripts.Client`
- Server code to `ServerScriptService.Server`
- Shared code to `ReplicatedStorage.Shared`
- Dependencies to `ReplicatedStorage.Packages` and `ServerScriptService.ServerPackages`

## Git Conventions

- **Conventional Commits**: All commit messages MUST follow the [Conventional Commits](https://www.conventionalcommits.org/) specification (e.g. `feat:`, `fix:`, `chore:`, `docs:`, `refactor:`)
- **Language**: All commit messages, PR descriptions, code comments, and documentation MUST be written in English

## Coding Standards

- **Strict Typing**: All scripts MUST use `--!strict` at the top of every file
- **Type Safety**: Leverage Luau's type system for better code reliability
- **Code Style**: Use StyLua formatting (automatically applied on save)

## Documentation Lookup

When you need documentation for any library or API (Roblox, Luau, Rojo, Wally, etc.), ALWAYS use the **Context7 MCP server** to fetch up-to-date docs and code examples before answering or writing code.

## Tools Configuration

- **Rojo**: Version 7.6.1 for filesystem sync
- **Wally**: Version 0.3.2 for package management
- **Selene**: Configured with Roblox standard library for linting
- **StyLua**: Default formatter for Luau files (configured in VS Code settings)
