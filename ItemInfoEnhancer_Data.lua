-- Backward-compatible bridge for the legacy ItemInfoEnhancer data API.
-- Canonical, version-controlled data lives in DB/Items/Cooking.lua.

TUI_ITEM_INFO_DATA = TUI_ITEM_INFO_DATA or {}
TUI_ITEM_INFO_DATA.Cooking = TUI_STATIC_DB and TUI_STATIC_DB.Items and TUI_STATIC_DB.Items.Cooking or nil
