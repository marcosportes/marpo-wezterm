-- ============================================
-- TABS: name, color, pin and lock (Tabby style)
-- ============================================
-- F2 opens the tab options; Shift+F2 goes straight to the color.
--   pinned: the tab stays in the first positions, after the ones pinned before
--   locked: the shortcuts that would close the tab show a warning instead
-- Color, pin and lock are kept in wezterm.GLOBAL (survives config reloads) and
-- are saved in the session by session.lua.
local wezterm = require 'wezterm'
local act = wezterm.action
local themes = require 'core.themes'
local notify = require 'plugins.notify'
local spinner = require 'plugins.spinner'

local M = {}

M.colors = {
  { name = 'Red',          hex = '#ea6962' },
  { name = 'Orange',       hex = '#e78a4e' },
  { name = 'Yellow',       hex = '#d8a657' },
  { name = 'Green',        hex = '#a9b665' },
  { name = 'Dark green',   hex = '#6f8352' },
  { name = 'Aqua',         hex = '#89b482' },
  { name = 'Blue',         hex = '#7daea3' },
  { name = 'Dark blue',    hex = '#45707a' },
  { name = 'Purple',       hex = '#b16286' },
  { name = 'Pink',         hex = '#d3869b' },
  { name = 'Brown',        hex = '#a0785a' },
  { name = 'Gray',         hex = '#928374' },
}

-- Fixed tab width in columns (~ the size of Tabby's tabs).
-- When there are too many tabs to fit, they shrink to fill the bar exactly.
M.tab_width = 24

-- config.tab_max_width. WezTerm caps every tab at (free columns / tabs), which
-- leaves the remainder plus one column per tab empty after the + button. To
-- avoid that, the first (measuring) pass, called with this value as max_width,
-- reports widths that fit under the cap, so WezTerm caps tabs at this huge value
-- instead; the second (drawing) pass then spreads the bar's columns over the tabs.
local MAX_WIDTH = 1000
local NEW_TAB_WIDTH = 3 -- ' + ' of the retro tab bar

-- Columns of the tab bar (the window width in cells), or nil if unknown.
-- GUI window methods can't be called from format-tab-title, so the width is
-- measured in update-status/window-resized and kept in wezterm.GLOBAL.
local function cols_key(window_id) return 'tabbar_cols_' .. tostring(window_id) end

local function bar_columns(window_id)
  return wezterm.GLOBAL[cols_key(window_id)]
end

local nudge = false

local function measure_bar(window)
  local ok, cols = pcall(function()
    local d = window:active_pane():get_dimensions()
    local cell = d.pixel_width / d.cols
    return math.floor(window:get_dimensions().pixel_width / cell + 0.01)
  end)
  if not ok or not cols then return end
  local k = cols_key(window:window_id())
  if wezterm.GLOBAL[k] ~= cols then
    wezterm.GLOBAL[k] = cols
    -- the tab bar is rebuilt when the right status changes
    -- (alternate between two invisible values, as in plugins/spinner.lua)
    nudge = not nudge
    window:set_right_status(nudge and wezterm.format { 'ResetAttributes' } or '')
  end
end

local function width_for(tab, tabs, max_width)
  local cols = bar_columns(tab.window_id)
  if not cols then return math.min(M.tab_width, max_width) end
  local n = #tabs
  local total = cols - NEW_TAB_WIDTH
  if max_width == MAX_WIDTH then
    -- measuring pass: stay within WezTerm's free columns
    return math.max(1, math.min(M.tab_width, (total - (n - 1)) // n))
  end
  if n * M.tab_width <= total then return M.tab_width end
  local w = total // n
  if tab.tab_index < total % n then w = w + 1 end
  return math.max(1, w)
end

local function key(tab_id) return 'tabcolor_' .. tostring(tab_id) end

function M.get_color(tab_id)
  local c = wezterm.GLOBAL[key(tab_id)]
  if c == nil or c == '' then return nil end
  return c
end

function M.set_color(tab_id, hex)
  wezterm.GLOBAL[key(tab_id)] = hex or ''
end

-- ---------- Pin and lock ----------

M.pin_icon = '󰐃'
M.lock_icon = '󰌾'

local function pin_key(tab_id) return 'tabpin_' .. tostring(tab_id) end
local function lock_key(tab_id) return 'tablock_' .. tostring(tab_id) end

function M.is_pinned(tab_id) return wezterm.GLOBAL[pin_key(tab_id)] == true end
function M.is_locked(tab_id) return wezterm.GLOBAL[lock_key(tab_id)] == true end

-- Only sets the flag; the session restore opens the tabs already in order
function M.set_pinned(tab_id, on) wezterm.GLOBAL[pin_key(tab_id)] = on and true or false end
function M.set_locked(tab_id, on) wezterm.GLOBAL[lock_key(tab_id)] = on and true or false end

-- Pins or unpins and moves the tab to the border between the two groups:
-- last of the pinned ones, or first of the others
local function toggle_pin(window, pane, tab)
  local id = tab:tab_id()
  local others = 0
  for _, t in ipairs(window:mux_window():tabs()) do
    if t:tab_id() ~= id and M.is_pinned(t:tab_id()) then others = others + 1 end
  end
  M.set_pinned(id, not M.is_pinned(id))
  tab:activate() -- MoveTab acts on the active tab
  window:perform_action(act.MoveTab(others), pane)
end

-- Moves the tab one position without mixing pinned and unpinned tabs
function M.move_action(delta)
  return wezterm.action_callback(function(window, pane)
    local infos = window:mux_window():tabs_with_info()
    local from, any_pinned
    for i, info in ipairs(infos) do
      if info.is_active then from = i end
      if M.is_pinned(info.tab:tab_id()) then any_pinned = true end
    end
    if any_pinned and from then
      local to = infos[from + delta]
      if not to or M.is_pinned(to.tab:tab_id()) ~= M.is_pinned(infos[from].tab:tab_id()) then return end
    end
    window:perform_action(act.MoveTabRelative(delta), pane)
  end)
end

-- True (and warns) when the active tab is locked. Asked by the shortcuts that
-- close tabs (core/keymaps.lua).
function M.refuse_close(window)
  if not M.is_locked(window:active_tab():tab_id()) then return false end
  window:toast_notification('WezTerm',
    M.lock_icon .. ' This tab is locked. Press F2 (tab options) to unlock it.', nil, 4000)
  return true
end

-- ---------- Tab rendering ----------

local function tab_title(tab)
  local title = tab.tab_title
  if not title or title == '' then title = tab.active_pane.title end
  return title
end

function M.format_tab_title(tab, tabs, _, _, hover, max_width)
  local bar = themes.bar()
  local color = M.get_color(tab.tab_id)
  local width = width_for(tab, tabs, max_width)
  local inner = math.max(1, width - 3) -- left + right padding + color stripe
  local text = (tab.tab_index + 1) .. ': ' .. tab_title(tab)
  if M.is_locked(tab.tab_id) then text = M.lock_icon .. ' ' .. text end
  if M.is_pinned(tab.tab_id) then text = M.pin_icon .. ' ' .. text end
  -- bell rung while the tab was in the background (plugins/notify.lua)
  if tab.is_active then
    notify.clear_bell(tab.tab_id)
  elseif notify.has_bell(tab.tab_id) then
    text = '󰂞 ' .. text
  end
  -- something running in the tab (plugins/spinner.lua)
  local spin = spinner.icon(tab.tab_id)
  if spin then text = spin .. ' ' .. text end
  text = wezterm.truncate_right(text, inner)
  text = text .. string.rep(' ', inner - wezterm.column_width(text))

  if tab.is_active then
    return {
      { Background = { Color = color or bar.active_bg } },
      { Foreground = { Color = bar.active_fg } },
      { Attribute = { Intensity = 'Bold' } },
      { Text = ' ' .. text .. '  ' },
    }
  end

  local bg = hover and bar.hover_bg or bar.inactive_bg
  if color then
    -- colored inactive tab: stripe + text in the chosen color
    return {
      { Background = { Color = bg } },
      { Foreground = { Color = color } },
      { Text = '▌' .. text .. '  ' },
    }
  end
  return {
    { Background = { Color = bg } },
    { Foreground = { Color = hover and bar.hover_fg or bar.inactive_fg } },
    { Text = ' ' .. text .. '  ' },
  }
end

-- ---------- Color picker ----------

-- `done(window, pane)`, if given, runs after a choice or Esc
local function color_picker(window, pane, tab, done)
  local current = M.get_color(tab:tab_id())
  local choices = {
    { id = 'none', label = '     No color' .. (current == nil and '  ✓' or '') },
  }
  for _, c in ipairs(M.colors) do
    table.insert(choices, {
      id = c.hex,
      label = wezterm.format {
        { Foreground = { Color = c.hex } },
        { Text = '████ ' },
        'ResetAttributes',
        { Text = c.name .. (current == c.hex and '  ✓' or '') },
      },
    })
  end

  window:perform_action(act.InputSelector {
    title = 'Tab color',
    description = 'Key/↑↓ + Enter selects · Esc keeps the current color',
    choices = choices,
    action = wezterm.action_callback(function(w, p, id)
      if id then M.set_color(tab:tab_id(), id ~= 'none' and id or nil) end
      if done then done(w, p) end
    end),
  }, pane)
end

-- ---------- Tab options ----------

local function rename_prompt(window, pane, tab, done)
  window:perform_action(act.PromptInputLine {
    description = 'Tab name (empty = automatic) · Esc cancels',
    initial_value = tab:get_title(),
    action = wezterm.action_callback(function(w, p, line)
      if line ~= nil then tab:set_title(line) end
      done(w, p)
    end),
  }, pane)
end

-- Comes back after each choice, so several options can be changed in a row
local function options_menu(window, pane, tab)
  local id = tab:tab_id()
  local function reopen(w, p) options_menu(w, p, tab) end
  window:perform_action(act.InputSelector {
    title = 'Tab options',
    description = 'Tab options · Key/↑↓ + Enter selects · Esc closes',
    choices = {
      { id = 'rename', label = '󰏫  Rename' },
      { id = 'color', label = '󰏘  Color' },
      { id = 'pin', label = M.pin_icon .. '  ' .. (M.is_pinned(id) and 'Unpin  ✓ pinned' or 'Pin to the first positions') },
      { id = 'lock', label = M.lock_icon .. '  ' .. (M.is_locked(id) and 'Unlock  ✓ locked' or 'Lock (cannot be closed)') },
    },
    action = wezterm.action_callback(function(w, p, choice)
      if choice == 'rename' then
        rename_prompt(w, p, tab, reopen)
      elseif choice == 'color' then
        color_picker(w, p, tab, reopen)
      elseif choice == 'pin' then
        toggle_pin(w, p, tab)
        reopen(w, p)
      elseif choice == 'lock' then
        M.set_locked(id, not M.is_locked(id))
        reopen(w, p)
      end
    end),
  }, pane)
end

-- F2: name, color, pin and lock
function M.options_action()
  return wezterm.action_callback(function(window, pane)
    options_menu(window, pane, window:active_tab())
  end)
end

-- Shift+F2: color only
function M.color_action()
  return wezterm.action_callback(function(window, pane)
    color_picker(window, pane, window:active_tab())
  end)
end

function M.apply(config)
  wezterm.on('format-tab-title', M.format_tab_title)
  config.tab_max_width = MAX_WIDTH
  wezterm.on('update-status', measure_bar)
  wezterm.on('window-resized', measure_bar)
  config.keys = config.keys or {}
  table.insert(config.keys, { key = 'F2', mods = 'NONE', action = M.options_action() })
  table.insert(config.keys, { key = 'F2', mods = 'SHIFT', action = M.color_action() })
end

return M
