-- ============================================
-- PREFERENCES: edit here and save (WezTerm reloads automatically)
-- ============================================
return {
  -- Font family (list installed ones with: fc-list : family | sort -u)
  -- Font and size picked with Ctrl+Shift+F win over these two.
  font = 'Hack Nerd Font Mono',

  -- Font size
  size = 15,

  -- Font weight: 100 to 900
  --   400 = regular · 600 = semi-bold · 700 = bold · 900 = black
  --   Note: Hack only ships 400 and 700; other values use the closest one.
  weight_normal = 600, -- regular text
  weight_bold = 900,   -- text that programs request as bold

  -- Footer rules match SSH aliases (Lua patterns, first match wins).
  footer_environments = {
    { '^prod[.-]', 'PROD' },
    { '^staging[.-]', 'STG' },
    { '^dev[.-]', 'DEV' },
  },
  -- Opt in per alias with an existing OpenSSH ControlMaster socket.
  footer_sockets = {
    -- ['prod-web'] = os.getenv('HOME') .. '/.ssh/cm-prod-web',
  },
  footer_git = true,
  footer_temperature = true,
  footer_context = true,

  -- Line spacing (1.0 = default)
  line_height = 1.0,
}
