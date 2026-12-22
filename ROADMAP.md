# Project roadmap

## Direction agreed on 2026-12-22

Keep using upstream WezTerm and add features gradually through Lua configuration
and Bash helpers. Choose one improvement at a time based on daily use. The ideas
below are candidates, with no fixed schedule. Native development is deferred.

## Improvements within the current configuration

- **Tabs and panes.** Start with duplicate tab in F2 and a toggle to maximize a
  split. Other candidates include searching tabs by host, IP or directory,
  returning to the last active tab, moving a tab to another window, and resetting
  its options. Bulk close actions should preserve locked tabs.
- **Recovery.** Reopen recently closed tabs with their layouts, directories and
  SSH targets. Pick a free shortcut because Ctrl+Shift+T already selects themes.
  Add rotating snapshots, recovery from invalid JSON and session migrations.
- **SSH picker.** Add favorites, recent hosts, groups and indicators for open
  connections. Offer switching to an existing tab, connecting to several hosts
  and optional automatic reconnect with backoff and cancellation.
- **Environments and safeguards.** Extend footer environment rules to tab colors
  and optional automatic locking. Keep manual colors authoritative. Explore
  multiline paste confirmation, warnings for risky commands and protection
  against accidental mouse closes.
- **Workspaces.** Save named sessions and reusable split layouts. Explore tmux
  for remote process continuity since restoring a layout only reconnects SSH.
- **Footer.** Verify optional Linux metrics on a real ControlMaster connection.
  Check Python, Docker and Kubernetes detection in daily use. Keep remote
  collection opt-in and preserve core fields on narrow windows.
- **Maintenance.** Add configuration smoke tests, diagnostics and update
  rollback. Keep user-facing options in lua/custom/preferences.lua.

## Measure before changing the architecture

Compare 1, 10, 20 and 50 tabs under equivalent workloads. Record CPU, memory,
helper process counts and responsiveness for local and SSH tabs, both active
and idle. Try slower background polling and shared caches first.

If repeated collection remains expensive, evaluate a single Rust helper that
shares system and SSH metrics with footer clients over a Unix socket. Compare
it against the same baseline before taking on a new build dependency.

## When to revisit native development

Revisit a small WezTerm fork if a high-priority feature requires changing the
GUI. A native footer could remove the one-row pane and its special handling
for focus, resizing and session restore. A persistent SSH sidebar could offer
host groups, context menus and drag-and-drop.

Prototype one feature and weigh the benefit against upstream merges, builds
and releases. Consider independent distribution later. Building a terminal
from scratch would also require maintaining rendering, Unicode, PTYs and
terminal protocol compatibility.
