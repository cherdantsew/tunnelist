# Tunnelist macOS App Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a local macOS app for configuring SSH servers, grouping tunnels, connecting/disconnecting SSH local port forwards, and opening local tunnel URLs in the browser.

**Architecture:** Start with a native SwiftUI macOS executable package. Keep models/persistence, SSH process control, and UI views separated so the tunnel manager can be tested without the interface. Use system `ssh` as the tunnel engine instead of embedding an SSH implementation.

**Tech Stack:** Swift 6.2, SwiftUI, AppKit, Foundation `Process`, JSON config in Application Support, macOS menu bar via `MenuBarExtra`.

---

### Task 1: Project Scaffold

**Files:**
- Create: `Package.swift`
- Create: `Sources/Tunnelist/TunnelistApp.swift`
- Create: `Sources/Tunnelist/Models.swift`
- Create: `Sources/Tunnelist/PersistenceStore.swift`
- Create: `Sources/Tunnelist/TunnelManager.swift`
- Create: `Sources/Tunnelist/Views.swift`

- [ ] Initialize Swift package structure.
- [ ] Add macOS platform target and executable target.
- [ ] Build with `swift build`.

### Task 2: Domain Model And Persistence

**Files:**
- Modify: `Sources/Tunnelist/Models.swift`
- Modify: `Sources/Tunnelist/PersistenceStore.swift`

- [ ] Define `Server`, `Tunnel`, `TunnelFolder`, `TunnelConfig`, `AppSettings`, and runtime `TunnelStatus`.
- [ ] Persist config as JSON under `~/Library/Application Support/tunnelist/config.json`.
- [ ] Seed an empty config with sensible defaults.
- [ ] Add sample data only as an explicit UI action, not as persisted default data.

### Task 3: SSH Tunnel Manager

**Files:**
- Modify: `Sources/Tunnelist/TunnelManager.swift`

- [ ] Build system `ssh` arguments using `-N`, `-L`, `-i`, `-p`, `ExitOnForwardFailure=yes`, and keepalive options.
- [ ] Start one `Process` per connected tunnel.
- [ ] Track `Connected`, `Connecting`, `Disconnected`, and `Failed` states.
- [ ] Capture stderr/stdout into a per-tunnel log buffer.
- [ ] Stop process on disconnect and on app termination.

### Task 4: Main Window UI

**Files:**
- Modify: `Sources/Tunnelist/TunnelistApp.swift`
- Modify: `Sources/Tunnelist/Views.swift`

- [ ] Implement sidebar sections: `All Tunnels`, `Favorites`, `Ungrouped`, `Servers`, `Folders`, `Settings`.
- [ ] Implement contextual bulk buttons: `Connect all tunnels`, `Connect on server`, `Connect in folder`.
- [ ] Implement tunnel rows with server badge, status badge, globe/open button, and connection toggle.
- [ ] Implement server, tunnel, folder, settings forms.
- [ ] Open tunnel URL through `NSWorkspace.shared.open`.

### Task 5: Menu Bar UI

**Files:**
- Modify: `Sources/Tunnelist/TunnelistApp.swift`
- Modify: `Sources/Tunnelist/Views.swift`

- [ ] Add `MenuBarExtra` with compact tunnel list.
- [ ] Include `Open`, toggle, `Connect all`, `Disconnect all`, `Open window`, `Preferences`, and `Quit`.
- [ ] Respect settings for showing/hiding Dock icon as far as practical in a SwiftPM executable.

### Task 6: Verification

**Commands:**
- `swift build`
- `swift run Tunnelist`

- [ ] Confirm package compiles.
- [ ] Confirm app launches.
- [ ] Confirm config file is created.
- [ ] Confirm SSH command construction is visible in logs on failure.
- [ ] Confirm browser open action uses the configured localhost URL.
