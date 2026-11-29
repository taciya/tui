-- TUI static database manifest.
-- Loaded after Core/Database.lua and before feature modules.
-- Static DB content is version-controlled; never store player settings here.

TUI_STATIC_DB = TUI_STATIC_DB or {}
TUI_STATIC_DB.Meta = {
    schemaVersion = 1,
    dataVersion = 2,
}

TUI_STATIC_DB.Items = TUI_STATIC_DB.Items or {}
TUI_STATIC_DB.Spells = TUI_STATIC_DB.Spells or {}
TUI_STATIC_DB.Professions = TUI_STATIC_DB.Professions or {}
TUI_STATIC_DB.Macros = TUI_STATIC_DB.Macros or {}
TUI_STATIC_DB.Buffs = TUI_STATIC_DB.Buffs or {}
TUI_STATIC_DB.Other = TUI_STATIC_DB.Other or {}
