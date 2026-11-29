# TUI Static Database

This directory contains version-controlled, shipped addon data. Any Lua file
added under this directory must be listed explicitly in `TUI.toc`; WoW addon
loading does not provide portable directory auto-discovery.

## Data ownership

- `DB/**`: static data shipped with TUI. Update it through Git and review it
  together with code changes in the same pull request.
- WoW `SavedVariables`: player preferences, per-character equipment sets,
  contact lists, and runtime state. These remain local to the game client and
  must not be replaced by static DB initialization.
- Runtime caches: regenerate when needed; do not commit them unless they are
  intentionally curated static data.

## Namespace

Static data is exposed through `TUI_STATIC_DB`, initialized by
`Core/Database.lua`. `DB/Manifest.lua` declares the static DB schema and data
versions. Current namespaces are:

- `Items`
- `Spells`
- `Professions`
- `Macros`
- `Buffs`
- `Other`

Cooking recipe data is stored in `DB/Items/Cooking.lua`. The existing
`TUI_ITEM_INFO_DATA.Cooking` table remains available through
`ItemInfoEnhancer_Data.lua` as a compatibility bridge; consumers do not need to
change in this migration.

Example:

```lua
TUI_STATIC_DB.Items.Cooking = {
    -- curated recipe records
}
```

Do not migrate an existing data source until all consumers and compatibility
requirements have been identified. Migration should preserve the existing API
or provide a compatibility alias in the same change.
