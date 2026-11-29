-- TUI Camping Macro
-- Builds one character-specific macro from the camping spells learned by this character.
-- Spell IDs are based on the community-published WoW: Infinite camping data and must
-- be treated as client-build data; unknown/new IDs are intentionally ignored.

local MODULE = "CampingMacro"
local MACRO_NAME = "TUI露营"
local MACRO_ICON_FALLBACK = 134400

local PROFESSION_SKILL_LINES = {
    [171] = { key = "alchemy", name = "炼金" },
    [164] = { key = "blacksmithing", name = "锻造" },
    [333] = { key = "enchanting", name = "附魔" },
    [202] = { key = "engineering", name = "工程" },
    [182] = { key = "herbalism", name = "草药" },
    [165] = { key = "leatherworking", name = "制皮" },
    [186] = { key = "mining", name = "采矿" },
    [393] = { key = "skinning", name = "剥皮" },
    [197] = { key = "tailoring", name = "裁缝" },
}

-- Candidate IDs are ordered from highest tier to lowest tier.
local CAMPING_SPELLS = {
    alchemy       = { 279990, 279970, 279956 },
    blacksmithing = { 279955, 279988, 279944 },
    enchanting    = { 279987, 279985, 279976 },
    engineering   = { 279989, 279949, 279950 },
    herbalism     = { 279947, 279964, 279962 },
    leatherworking= { 279945, 279941, 279978 },
    mining        = { 279952, 279948, 279960 },
    skinning      = { 279938, 279969, 279979 },
    tailoring     = { 279959, 279943, 279972, 279973 },
    firstaid      = { 279951, 279940, 279968 },
    fishing       = { 279966, 279965, 279967 },
}

local CATEGORY_ORDER = {
    "alchemy", "blacksmithing", "enchanting", "engineering", "herbalism",
    "leatherworking", "mining", "skinning", "tailoring",
}

local MODIFIERS = { "", "alt", "ctrl", "shift" }
local MOD_LABELS = { "默认", "Alt", "Ctrl", "Shift" }

local function Print(message)
    if TUI and TUI.Print then
        TUI:Print("[露营宏] " .. tostring(message))
    elseif DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage("|cff33ccffTUI|r: [露营宏] " .. tostring(message))
    end
end

local function GetSpellName(spellID)
    if TUI_Compat and TUI_Compat.GetSpellNameByID then
        local name = TUI_Compat.GetSpellNameByID(spellID)
        if name and name ~= "" then return name end
    end
    if GetSpellInfo then
        local name = GetSpellInfo(spellID)
        if name and name ~= "" then return name end
    end
    return nil
end

local function GetSpellIcon(spellID)
    if TUI_Compat and TUI_Compat.GetSpellTextureByID then
        local icon = TUI_Compat.GetSpellTextureByID(spellID)
        if icon then return icon end
    end
    if GetSpellTexture then
        local icon = GetSpellTexture(spellID)
        if icon then return icon end
    end
    return MACRO_ICON_FALLBACK
end

local function GetKnownSpellIDs()
    local known = {}

    -- The spellbook is the most reliable source for the spell IDs actually learned.
    if GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemInfo then
        local tabCount = GetNumSpellTabs() or 0
        local bookType = BOOKTYPE_SPELL or "spell"
        for tab = 1, tabCount do
            local _, _, offset, numSpells = GetSpellTabInfo(tab)
            offset = tonumber(offset) or 0
            numSpells = tonumber(numSpells) or 0
            for index = offset + 1, offset + numSpells do
                local spellType, spellID = GetSpellBookItemInfo(index, bookType)
                if spellType == "SPELL" and tonumber(spellID) then
                    known[tonumber(spellID)] = true
                end
            end
        end
    end

    -- API fallback for clients/builds whose spellbook item info omits spell IDs.
    for _, spellList in pairs(CAMPING_SPELLS) do
        for _, spellID in ipairs(spellList) do
            if not known[spellID] then
                local isKnown = false
                if IsPlayerSpell then
                    isKnown = IsPlayerSpell(spellID) and true or false
                elseif IsSpellKnown then
                    isKnown = IsSpellKnown(spellID) and true or false
                end
                if isKnown then known[spellID] = true end
            end
        end
    end

    return known
end

local function GetPrimaryProfessionKeys()
    local result = {}
    local seen = {}
    local hasPrimaryProfession = false

    if GetProfessions and GetProfessionInfo then
        local first, second = GetProfessions()
        local slots = { [1] = first, [2] = second }
        for slot = 1, 2 do
            local professionIndex = slots[slot]
            if professionIndex then
                local _, _, _, _, _, _, skillLine = GetProfessionInfo(professionIndex)
                local profession = PROFESSION_SKILL_LINES[tonumber(skillLine)]
                if profession and not seen[profession.key] then
                    result[slot] = profession.key
                    seen[profession.key] = true
                    hasPrimaryProfession = true
                end
            end
        end
    end

    -- Older/custom client fallback: infer only from camping spells known by this character.
    if not hasPrimaryProfession then
        local known = GetKnownSpellIDs()
        for _, key in ipairs(CATEGORY_ORDER) do
            for _, spellID in ipairs(CAMPING_SPELLS[key]) do
                if known[spellID] then
                    result[#result + 1] = key
                    break
                end
            end
            if #result >= 2 then break end
        end
    end

    return result
end

local function FindKnownCampingSpell(key, known)
    local spellList = CAMPING_SPELLS[key]
    if not spellList then return nil end

    -- Prefer the highest-tier facility learned for this profession.
    for _, spellID in ipairs(spellList) do
        if known[spellID] then
            local spellName = GetSpellName(spellID)
            if spellName then
                return spellID, spellName
            end
        end
    end
    return nil
end

local function BuildAssignments()
    local known = GetKnownSpellIDs()
    local assignments = {}
    local professionKeys = GetPrimaryProfessionKeys()

    -- Fixed slots: primary profession 1, primary profession 2, First Aid, Fishing.
    -- Missing skills leave their modifier slot unused.
    for slot = 1, 2 do
        local key = professionKeys[slot]
        if key then
            local spellID, spellName = FindKnownCampingSpell(key, known)
            if spellID then
                assignments[slot] = { key = key, spellID = spellID, spellName = spellName }
            end
        end
    end

    local spellID, spellName = FindKnownCampingSpell("firstaid", known)
    if spellID then assignments[3] = { key = "firstaid", spellID = spellID, spellName = spellName } end
    spellID, spellName = FindKnownCampingSpell("fishing", known)
    if spellID then assignments[4] = { key = "fishing", spellID = spellID, spellName = spellName } end
    return assignments
end

local function BuildMacroBody(assignments)
    local hasAssignments = false
    for slot = 1, 4 do
        if assignments[slot] then hasAssignments = true; break end
    end
    if not hasAssignments then
        return "#showtooltip\n/stopmacro"
    end

    local casts = {}
    for index = 1, 4 do
        local assignment = assignments[index]
        if assignment then
            local modifier = MODIFIERS[index]
            local condition = modifier == "" and "[nomod] " or "[mod:" .. modifier .. "] "
            casts[#casts + 1] = condition .. assignment.spellName
        end
    end
    -- Keep the macro body within the classic client macro text limit.
    local body = "#showtooltip\n/cast " .. table.concat(casts, "; ")
    if string.len(body) > 255 then
        return nil, "宏内容超过客户端 255 字节限制"
    end
    return body
end

local function FindCharacterMacro()
    if not GetNumMacros or not GetMacroInfo then return nil end
    local count = GetNumMacros() or 0
    for index = 1, count do
        local name, _, _, isLocal = GetMacroInfo(index)
        if name == MACRO_NAME and isLocal then
            return index
        end
    end
    return nil
end

local function FindAccountMacro()
    if not GetNumMacros or not GetMacroInfo then return nil end
    local count = GetNumMacros() or 0
    for index = 1, count do
        local name, _, _, isLocal = GetMacroInfo(index)
        if name == MACRO_NAME and not isLocal then
            return index
        end
    end
    return nil
end

local function ApplyMacro(assignments)
    if InCombatLockdown and InCombatLockdown() then
        return false, "combat"
    end
    if type(CreateMacro) ~= "function" or type(EditMacro) ~= "function" then
        return false, "当前客户端没有可用的宏创建 API"
    end

    local body, bodyError = BuildMacroBody(assignments)
    if not body then return false, bodyError end

    local macroIndex = FindCharacterMacro()
    local hasAssignments = false
    for slot = 1, 4 do
        if assignments[slot] then hasAssignments = true; break end
    end
    if not hasAssignments and not macroIndex then return true, "none" end

    local icon = MACRO_ICON_FALLBACK
    for slot = 1, 4 do
        if assignments[slot] then icon = GetSpellIcon(assignments[slot].spellID); break end
    end

    if macroIndex then
        local _, _, oldBody = GetMacroInfo(macroIndex)
        if oldBody == body then return true, "unchanged" end
        EditMacro(macroIndex, MACRO_NAME, icon, body, true)
        return true, "updated"
    end

    -- Do not overwrite an account-wide macro with the same name.
    if FindAccountMacro() then
        return false, "发现同名账号宏；为避免覆盖，请先将账号宏改名"
    end

    CreateMacro(MACRO_NAME, icon, body, true)
    return true, "created"
end

local function RunScan(reason)
    if InCombatLockdown and InCombatLockdown() then
        return false, "combat"
    end

    local assignments = BuildAssignments()
    local ok, status = ApplyMacro(assignments)
    if not ok then
        if status ~= "combat" then Print(status) end
        return false, status
    end

    if status == "unchanged" or status == "none" then return true, status end

    local hasAssignments = false
    for slot = 1, 4 do
        if assignments[slot] then hasAssignments = true; break end
    end
    if not hasAssignments then
        Print("未检测到已学习的露营技能，已清空本角色宏内容。")
        return true, status
    end

    local summary = {}
    for index = 1, 4 do
        local assignment = assignments[index]
        if assignment then summary[#summary + 1] = MOD_LABELS[index] .. "：" .. assignment.spellName end
    end
    Print("已" .. (status == "created" and "创建" or "更新") ..
        "角色专属宏「" .. MACRO_NAME .. "」；" .. table.concat(summary, " / "))
    return true, status
end

local function Initialize()
    local frame = CreateFrame("Frame")
    local scanQueued = false

    local function QueueScan(reason)
        frame.scanReason = reason
        scanQueued = true
        frame:SetScript("OnUpdate", function(self)
            self:SetScript("OnUpdate", nil)
            if not scanQueued then return end
            scanQueued = false
            local ok, status = RunScan(self.scanReason)
            if not ok and status == "combat" then
                self.scanPending = true
            else
                self.scanPending = false
            end
        end)
    end

    frame:RegisterEvent("PLAYER_ENTERING_WORLD")
    frame:RegisterEvent("SPELLS_CHANGED")
    frame:RegisterEvent("SKILL_LINES_CHANGED")
    frame:RegisterEvent("PLAYER_REGEN_ENABLED")
    frame:SetScript("OnEvent", function(self, event)
        if event == "PLAYER_REGEN_ENABLED" then
            if self.scanPending then QueueScan("combat-end") end
        else
            QueueScan(event)
        end
    end)

    SLASH_TUICAMPINGMACRO1 = "/tuicamp"
    SlashCmdList = SlashCmdList or {}
    SlashCmdList.TUICAMPINGMACRO = function()
        QueueScan("manual")
    end

    -- TUI's bootstrap initializes modules during PLAYER_LOGIN.
    QueueScan("login")
end

if TUI and TUI.RegisterModule then
    TUI:RegisterModule(MODULE, Initialize)
else
    local loader = CreateFrame("Frame")
    loader:RegisterEvent("PLAYER_LOGIN")
    loader:SetScript("OnEvent", function(self)
        Initialize()
        self:UnregisterEvent("PLAYER_LOGIN")
    end)
end
