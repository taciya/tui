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

    -- Current WoW: Infinite exposes class spell tabs through
    -- GetNumSpellBookSkillLines(). Profession tabs are outside that range and
    -- their tab indices are returned separately by GetProfessions().
    if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines
        and C_SpellBook.GetSpellBookSkillLineInfo and C_SpellBook.GetSpellBookItemInfo
        and Enum and Enum.SpellBookSpellBank then
        local tabs = {}
        local seenTabs = {}

        local function AddTab(tabIndex)
            tabIndex = tonumber(tabIndex)
            if tabIndex and tabIndex > 0 and not seenTabs[tabIndex] then
                seenTabs[tabIndex] = true
                tabs[#tabs + 1] = tabIndex
            end
        end

        local lineCount = C_SpellBook.GetNumSpellBookSkillLines() or 0
        for lineIndex = 1, lineCount do
            AddTab(lineIndex)
        end

        -- GetProfessions can return up to six profession tab indices:
        -- primary professions plus archaeology, fishing, cooking and first aid.
        if GetProfessions then
            local profession1, profession2, archaeology, fishing, cooking, firstAid = GetProfessions()
            AddTab(profession1)
            AddTab(profession2)
            AddTab(archaeology)
            AddTab(fishing)
            AddTab(cooking)
            AddTab(firstAid)
        end

        for _, tabIndex in ipairs(tabs) do
            local lineInfo = C_SpellBook.GetSpellBookSkillLineInfo(tabIndex)
            if lineInfo then
                local offset = tonumber(lineInfo.itemIndexOffset) or 0
                local itemCount = tonumber(lineInfo.numSpellBookItems) or 0
                for index = offset + 1, offset + itemCount do
                    local itemInfo = C_SpellBook.GetSpellBookItemInfo(
                        index, Enum.SpellBookSpellBank.Player)
                    if itemInfo then
                        local itemType = itemInfo.itemType
                        local spellType = Enum.SpellBookItemType
                        local isSpell = not spellType
                            or itemType == spellType.Spell
                            or itemType == spellType.FutureSpell
                        local spellID = tonumber(itemInfo.spellID or itemInfo.actionID)
                        if isSpell and spellID then
                            known[spellID] = true
                        end
                    end
                end
            end
        end
    end

    -- Legacy spellbook API fallback for older/custom client builds.
    if GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemInfo then
        local tabCount = GetNumSpellTabs() or 0
        local bookType = BOOKTYPE_SPELL or "spell"
        for tab = 1, tabCount do
            local _, _, offset, numSpells = GetSpellTabInfo(tab)
            offset = tonumber(offset) or 0
            numSpells = tonumber(numSpells) or 0
            for index = offset + 1, offset + numSpells do
                local spellType, spellID = GetSpellBookItemInfo(index, bookType)
                if (spellType == "SPELL" or spellType == "FUTURESPELL") and tonumber(spellID) then
                    known[tonumber(spellID)] = true
                end
            end
        end
    end

    -- Check known-spell predicates as a final fallback for abilities that are
    -- not represented by a visible spellbook entry.
    for _, spellList in pairs(CAMPING_SPELLS) do
        for _, spellID in ipairs(spellList) do
            if not known[spellID] then
                local isKnown = false
                if C_SpellBook and C_SpellBook.IsSpellKnown
                    and Enum and Enum.SpellBookSpellBank then
                    local ok, result = pcall(C_SpellBook.IsSpellKnown,
                        spellID, Enum.SpellBookSpellBank.Player)
                    isKnown = ok and result and true or false
                end
                if not isKnown and IsPlayerSpell then
                    local ok, result = pcall(IsPlayerSpell, spellID)
                    isKnown = ok and result and true or false
                end
                if not isKnown and IsSpellKnown then
                    local ok, result = pcall(IsSpellKnown, spellID)
                    isKnown = ok and result and true or false
                end
                if isKnown then known[spellID] = true end
            end
        end
    end

    return known
end

local function GetPrimaryProfessionKeys(known)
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
        known = known or GetKnownSpellIDs()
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
    local professionKeys = GetPrimaryProfessionKeys(known)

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
    return assignments, known, professionKeys
end

local function HasAssignments(assignments)
    for slot = 1, 4 do
        if assignments[slot] then return true end
    end
    return false
end

local function PrintMacroBody(body)
    Print("宏正文开始 >>>")
    for line in string.gmatch(body or "", "[^\n]+") do
        Print(line)
    end
    Print("<<< 宏正文结束")
end

local function PrintScanDiagnostics(assignments, known, professionKeys, body)
    local professionNames = {}
    for slot = 1, 2 do
        local key = professionKeys[slot]
        if key then professionNames[#professionNames + 1] = MOD_LABELS[slot] .. "=" .. key end
    end
    Print("专业识别：" .. (#professionNames > 0 and table.concat(professionNames, "；") or "未识别（继续按露营法术 ID 检测）"))

    local allKeys = { "alchemy", "blacksmithing", "enchanting", "engineering", "herbalism",
        "leatherworking", "mining", "skinning", "tailoring", "firstaid", "fishing" }
    for _, key in ipairs(allKeys) do
        local foundID
        for _, spellID in ipairs(CAMPING_SPELLS[key]) do
            if known[spellID] then foundID = spellID; break end
        end
        if foundID then
            local spellName = GetSpellName(foundID)
            Print(key .. "：检测到 ID " .. foundID .. (spellName and ("，名称=" .. spellName) or "，无法解析法术名称"))
        else
            Print(key .. "：未检测到候选法术 ID")
        end
    end
    Print("宏命令预览（" .. (HasAssignments(assignments) and "已生成" or "没有识别到技能") .. "）：")
    PrintMacroBody(body)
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

local function ApplyMacro(assignments, body)
    if InCombatLockdown and InCombatLockdown() then
        return false, "combat"
    end
    if type(CreateMacro) ~= "function" then
        return false, "当前客户端没有 CreateMacro API"
    end

    local macroIndex = FindCharacterMacro()
    local hasAssignments = HasAssignments(assignments)
    if not hasAssignments and not macroIndex then return true, "none" end

    local icon = MACRO_ICON_FALLBACK
    for slot = 1, 4 do
        if assignments[slot] then icon = GetSpellIcon(assignments[slot].spellID); break end
    end

    if macroIndex then
        local _, _, oldBody = GetMacroInfo(macroIndex)
        if oldBody == body then return true, "unchanged" end
        if type(EditMacro) ~= "function" then
            return false, "当前客户端没有 EditMacro API"
        end
        local callOK, result = pcall(EditMacro, macroIndex, MACRO_NAME, icon, body, true)
        if not callOK then return false, "EditMacro 调用报错：" .. tostring(result) end
        local _, _, savedBody = GetMacroInfo(macroIndex)
        if savedBody ~= body then return false, "EditMacro 已调用，但宏正文与预期不一致" end
        return true, "updated"
    end

    -- Do not overwrite an account-wide macro with the same name.
    if FindAccountMacro() then
        return false, "发现同名账号宏；为避免覆盖，请先将账号宏改名"
    end

    local callOK, result = pcall(CreateMacro, MACRO_NAME, icon, body, true)
    if not callOK then return false, "CreateMacro 调用报错：" .. tostring(result) end
    macroIndex = FindCharacterMacro()
    if not macroIndex then
        return false, "CreateMacro 已调用但没有找到新建的角色专属宏（返回值：" .. tostring(result) .. "）"
    end
    local _, _, savedBody = GetMacroInfo(macroIndex)
    if savedBody ~= body then return false, "宏已出现，但宏正文与预期不一致" end
    return true, "created"
end

local function RunScan(reason)
    if InCombatLockdown and InCombatLockdown() then
        return false, "combat"
    end

    local assignments, known, professionKeys = BuildAssignments()
    local body, bodyError = BuildMacroBody(assignments)
    if not body then
        Print(bodyError)
        return false, bodyError
    end

    if reason == "manual" then
        Print("开始手动扫描；宏名=" .. MACRO_NAME .. "；角色=" .. (UnitName and UnitName("player") or "未知"))
        PrintScanDiagnostics(assignments, known, professionKeys, body)
    end

    local ok, status = ApplyMacro(assignments, body)
    if not ok then
        if status ~= "combat" then Print("宏处理失败：" .. status) end
        return false, status
    end

    if status == "unchanged" then
        if reason == "manual" then Print("结果：宏已存在且正文一致，无需更新。") end
        return true, status
    elseif status == "none" then
        Print("结果：未识别到任何露营技能，因此没有创建空宏。")
        return true, status
    end

    if not HasAssignments(assignments) then
        Print("结果：已清空本角色宏内容。")
        return true, status
    end

    local summary = {}
    for index = 1, 4 do
        local assignment = assignments[index]
        if assignment then summary[#summary + 1] = MOD_LABELS[index] .. "：" .. assignment.spellName end
    end
    Print("结果：已" .. (status == "created" and "创建" or "更新") ..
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
            local callOK, ok, status = pcall(RunScan, self.scanReason)
            if not callOK then
                Print("扫描过程发生 Lua 错误：" .. tostring(ok))
                self.scanPending = false
            elseif not ok and status == "combat" then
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
