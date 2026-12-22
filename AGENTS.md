# AGENTS.md

Personal WezTerm config (Linux): SSH picker with reconnect, session restore, colored tabs,
theme/font pickers and a stats footer. Lua for WezTerm, bash for the helper scripts.

## Layout
- `wezterm.lua`: entry point; `lua/core/init.lua` lists the modules and loads them in order.
- `lua/core/`: base settings. `lua/plugins/`: features. `lua/custom/preferences.lua`: user tweaks.
- `scripts/`: footers, SSH reconnect, font download, update. `fonts/`: bundled Hack.
- `setup.sh`: installs WezTerm and syncs this repo to `~/.config/wezterm` (the copy in use).
- State lives outside the repo, in `~/.local/share/wezterm/` (theme, font, session, install).

## Conventions
- A module returns `M` with `M.apply(config)` and is listed in `lua/core/init.lua`.
- Plugins append to `config.keys` and register their own events; never replace the table.
- Runtime state that must survive a reload goes in `wezterm.GLOBAL`; files are written to
  `.tmp` and renamed.
- Header comment in every file; comments explain why. Code, UI text and docs in English
  (`setup.sh` is in Portuguese). Two-space indent in Lua.
- A new or changed shortcut also goes in `lua/plugins/help.lua` and `SHORTCUTS.md`.

## Testing
There is no test suite.
1. `wezterm --config-file "$PWD/wezterm.lua" show-keys | grep -c EmitEvent` must print more
   than 0. On a Lua error WezTerm silently falls back to the defaults and still exits 0.
   Don't rely on `luac -p`: Lua 5.5 rejects code that WezTerm accepts.
2. `bash -n` on each changed script.
3. `./setup.sh --no-pull` applies the working tree to the live config, which reloads itself.
   Then check the change in the window; errors show in the debug overlay (`Ctrl+Shift+L`).

## Do not
- Edit `~/.config/wezterm` directly: the next sync overwrites it.
- Treat the footer as a normal pane: it is a 1-row split, so code that walks panes must skip it
  with `ssh.is_footer(pane)`.
- Change the footer state file format in only one place: `ssh_info.lua` writes it and
  `ssh-footer.sh` / `local-footer.sh` read it.
- Edit or delete the state files or `fonts/`, or commit/push, unless asked.
