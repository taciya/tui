-- SavedVariables defaults. Never replace existing saved data during reload/login.
TUI_DB = TUI_DB or {}
TUI_Rubbish = TUI_Rubbish or {}
TUI_IgnoreList = TUI_IgnoreList or ","
TUI_SpellInfo = TUI_SpellInfo or {}
TUI_ItemDB = TUI_ItemDB or {}
TUI_DropDownDB = TUI_DropDownDB or {}
TUI_Mail_List = TUI_Mail_List or {}

-- Static, version-controlled addon data. These tables are populated by Lua files
-- listed in TUI.toc and must never be used for per-character SavedVariables.
TUI_STATIC_DB = TUI_STATIC_DB or {}
TUI_STATIC_DB.Items = TUI_STATIC_DB.Items or {}
TUI_STATIC_DB.Spells = TUI_STATIC_DB.Spells or {}
TUI_STATIC_DB.Professions = TUI_STATIC_DB.Professions or {}
TUI_STATIC_DB.Macros = TUI_STATIC_DB.Macros or {}
TUI_STATIC_DB.Buffs = TUI_STATIC_DB.Buffs or {}
TUI_STATIC_DB.Other = TUI_STATIC_DB.Other or {}
