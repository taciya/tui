-- TUI Camping Macro
-- Builds one character-specific macro from profession skill levels.
-- Camping objects are crafted items; they are not learned player spellbook spells.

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
    [129] = { key = "firstaid", name = "急救" },
    [356] = { key = "fishing", name = "钓鱼" },
}

-- Candidate IDs are ordered from highest tier to lowest tier.
-- Camping objects are ITEMS, not player spellbook spells.
-- Each list is keyed by the minimum profession skill for that tier.
local CAMPING_ITEMS = {
    alchemy        = { [20] = 279956, [140] = 279970, [300] = 279990 },
    blacksmithing  = { [20] = 279944, [140] = 279988, [300] = 279955 },
    enchanting     = { [20] = 279976, [140] = 279985, [300] = 279987 },
    engineering    = { [20] = 279950, [140] = 279949, [300] = 279989 },
    herbalism      = { [20] = 279962, [140] = 279964, [300] = 279947 },
    leatherworking = { [20] = 279978, [140] = 279941, [300] = 279945 },
    mining         = { [20] = 279960, [140] = 279948, [300] = 279952 },
    skinning       = { [20] = 279979, [140] = 279969, [300] = 279938 },
    tailoring      = { [20] = true,   [140] = 279943, [300] = 279959 },
    firstaid       = { [20] = 279968, [140] = 279940, [300] = 279951 },
    fishing        = { [20] = 279967, [140] = 279965, [300] = 279966 },
}

local CAMPING_ITEM_NAMES = {
    [279956] = "Mana Well", [279970] = "Fermenter", [279990] = "Alchemy Laboratory",
    [279944] = "Sharpening Wheel", [279988] = "Anvil", [279955] = "Master Forge",
    [279976] = "Enchanted Lute", [279985] = "Arcane Salvager", [279987] = "Arcane Forge",
    [279950] = "Reagent Bot", [279949] = "Repair Bot", [279989] = "Anarchist's Workbench",
    [279962] = "Incense Candle", [279964] = "Greenhouse", [279947] = "Seed Hybridizer",
    [279978] = "Camp Tent", [279941] = "Tanning Rack", [279945] = "Sewing Machine",
    [279960] = "Lodestone", [279948] = "Rock Garden", [279952] = "Molten Foundry",
    [279979] = "Camp Chair", [279969] = "Field Guide", [279938] = "Trapper's Workbench",
    [279972] = "Faction Banner (Horde)", [279973] = "Faction Banner (Alliance)",
    [279943] = "Spinning Wheel", [279959] = "Loom",
    [279968] = "First Aid Kit", [279940] = "Toxin Study", [279951] = "Plague Doctor's Laboratory",
    [279967] = "Fish Bowl", [279965] = "Fishing Rack", [279966] = "Fishing Hut",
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

local function GetItemIcon(itemID)
    if C_Item and C_Item.GetItemIconByID then
        local icon = C_Item.GetItemIconByID(itemID)
        if icon then return icon end
    end
    if GetItemInfoInstant then
        local _, _, _, _, icon = GetItemInfoInstant(itemID)
        if icon then return icon end
    end
    return MACRO_ICON_FALLBACK
end

local function GetProfessionRecord(professionIndex)
    if not professionIndex or not GetProfessionInfo then return nil end
    local name, _, skillLevel, _, _, _, skillLine = GetProfessionInfo(professionIndex)
    local definition = PROFESSION_SKILL_LINES[tonumber(skillLine)]
    if not definition then return nil end
    return {
        key = definition.key,
        name = definition.name or name or definition.key,
        skillLevel = tonumber(skillLevel) or 0,
    }
end

local function GetProfessionData()
    local primary = {}
    local secondary = {}

    if not GetProfessions then return primary, secondary end
    local first, second, archaeology, fishing, cooking, firstAid = GetProfessions()

    local firstRecord = GetProfessionRecord(first)
    local secondRecord = GetProfessionRecord(second)
    if firstRecord then primary[1] = firstRecord end
    if secondRecord then primary[2] = secondRecord end

    -- Do not put optional nil results in an array and iterate with ipairs:
    -- Fishing is the fourth GetProfessions result and First Aid may be absent.
    local firstAidRecord = GetProfessionRecord(firstAid)
    if firstAidRecord then secondary[firstAidRecord.key] = firstAidRecord end

    local fishingRecord = GetProfessionRecord(fishing)
    if fishingRecord then secondary[fishingRecord.key] = fishingRecord end

    return primary, secondary
end

local function GetCampingItemID(key, skillLevel)
    local tiers = CAMPING_ITEMS[key]
    if not tiers then return nil end

    local selectedTier
    if skillLevel >= 300 then
        selectedTier = tiers[300]
    elseif skillLevel >= 140 then
        selectedTier = tiers[140]
    elseif skillLevel >= 20 then
        selectedTier = tiers[20]
    end

    if key == "tailoring" and selectedTier == true then
        local faction = UnitFactionGroup and UnitFactionGroup("player")
        if faction == "Horde" then return 279972 end
        if faction == "Alliance" then return 279973 end
        return nil
    end
    return selectedTier
end

local function BuildAssignments()
    local primary, secondary = GetProfessionData()
    local assignments = {}

    for slot = 1, 2 do
        local profession = primary[slot]
        if profession then
            local itemID = GetCampingItemID(profession.key, profession.skillLevel)
            if itemID then
                assignments[slot] = {
                    key = profession.key,
                    skillLevel = profession.skillLevel,
                    itemID = itemID,
                    itemName = CAMPING_ITEM_NAMES[itemID] or ("item:" .. itemID),
                }
            end
        end
    end

    local firstAid = secondary.firstaid
    if firstAid then
        local itemID = GetCampingItemID("firstaid", firstAid.skillLevel)
        if itemID then
            assignments[3] = { key = "firstaid", skillLevel = firstAid.skillLevel,
                itemID = itemID, itemName = CAMPING_ITEM_NAMES[itemID] or ("item:" .. itemID) }
        end
    end

    local fishing = secondary.fishing
    if fishing then
        local itemID = GetCampingItemID("fishing", fishing.skillLevel)
        if itemID then
            assignments[4] = { key = "fishing", skillLevel = fishing.skillLevel,
                itemID = itemID, itemName = CAMPING_ITEM_NAMES[itemID] or ("item:" .. itemID) }
        end
    end

    return assignments, primary, secondary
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

local function PrintScanDiagnostics(assignments, primary, secondary, body)
    for slot = 1, 2 do
        local profession = primary[slot]
        if profession then
            Print(MOD_LABELS[slot] .. "专业：" .. profession.key ..
                "，技能等级=" .. profession.skillLevel)
        else
            Print(MOD_LABELS[slot] .. "专业：未识别")
        end
    end

    local firstAid = secondary.firstaid
    Print("急救：" .. (firstAid and ("技能等级=" .. firstAid.skillLevel) or "未学习或客户端未返回"))
    local fishing = secondary.fishing
    Print("钓鱼：" .. (fishing and ("技能等级=" .. fishing.skillLevel) or "未学习或客户端未返回"))

    Print("宏物品分配：")
    for slot = 1, 4 do
        local assignment = assignments[slot]
        if assignment then
            Print(MOD_LABELS[slot] .. "：" .. assignment.itemName ..
                "，物品ID=" .. assignment.itemID ..
                "，专业等级=" .. assignment.skillLevel)
        else
            Print(MOD_LABELS[slot] .. "：无符合等级的露营物品")
        end
    end
    Print("宏命令预览（" .. (HasAssignments(assignments) and "已生成" or "没有可用露营物品") .. "）：")
    PrintMacroBody(body)
end

local function BuildMacroBody(assignments)
    local hasAssignments = HasAssignments(assignments)
    if not hasAssignments then
        return "#showtooltip\n/stopmacro"
    end

    local uses = {}
    for index = 1, 4 do
        local assignment = assignments[index]
        if assignment then
            local modifier = MODIFIERS[index]
            local condition = modifier == "" and "[nomod] " or "[mod:" .. modifier .. "] "
            uses[#uses + 1] = condition .. "item:" .. assignment.itemID
        end
    end

    -- /use accepts item IDs directly (item:ID); no inventory scan is required
    -- when building the macro. The item only needs to exist when the user presses it.
    local body = "#showtooltip\n/use " .. table.concat(uses, "; ")
    if string.len(body) > 255 then
        return nil, "宏内容超过客户端 255 字节限制"
    end
    return body
end

local MAX_ACCOUNT_MACROS = 120
local MAX_CHARACTER_MACROS = 18

local function GetMacroCounts()
    if type(GetNumMacros) ~= "function" then return 0, 0 end
    -- Counts are quantities, not the index boundary between macro types.
    local accountCount, characterCount = GetNumMacros()
    return tonumber(accountCount) or 0, tonumber(characterCount) or 0
end

local function FindCharacterMacro()
    if not GetMacroInfo then return nil end
    local _, characterCount = GetMacroCounts()

    -- Macro indices use fixed ranges: account 1-120, character 121-138.
    -- They do NOT start at (current account macro count + 1).
    local firstCharacterIndex = MAX_ACCOUNT_MACROS + 1
    local lastCharacterIndex = math.min(
        MAX_ACCOUNT_MACROS + characterCount,
        MAX_ACCOUNT_MACROS + MAX_CHARACTER_MACROS
    )
    for index = firstCharacterIndex, lastCharacterIndex do
        local name = GetMacroInfo(index)
        if name == MACRO_NAME then
            return index
        end
    end
    return nil
end

local function FindAccountMacro()
    if not GetMacroInfo then return nil end
    local accountCount = GetMacroCounts()
    for index = 1, accountCount do
        local name = GetMacroInfo(index)
        if name == MACRO_NAME then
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
        if assignments[slot] then icon = GetItemIcon(assignments[slot].itemID); break end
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

    -- CreateMacro returns the actual macro slot. Prefer validating that exact slot;
    -- this also avoids depending on the obsolete fourth GetMacroInfo return value.
    if type(result) == "number" then
        local createdName = GetMacroInfo(result)
        if createdName == MACRO_NAME then
            macroIndex = result
        end
    end
    if not macroIndex then macroIndex = FindCharacterMacro() end
    if not macroIndex then
        local accountCount, characterCount = GetMacroCounts()
        return false, "CreateMacro 已返回 " .. tostring(result) ..
            "，但宏列表未找到；账号宏=" .. accountCount .. "，角色宏=" .. characterCount
    end
    local _, _, savedBody = GetMacroInfo(macroIndex)
    if savedBody ~= body then return false, "宏已出现，但宏正文与预期不一致" end
    return true, "created"
end

local function RunScan(reason)
    if InCombatLockdown and InCombatLockdown() then
        return false, "combat"
    end

    local assignments, primary, secondary = BuildAssignments()
    local body, bodyError = BuildMacroBody(assignments)
    if not body then
        Print(bodyError)
        return false, bodyError
    end

    if reason == "manual" then
        Print("开始手动扫描；宏名=" .. MACRO_NAME .. "；角色=" .. (UnitName and UnitName("player") or "未知"))
        PrintScanDiagnostics(assignments, primary, secondary, body)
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
        Print("结果：没有检测到达到 20 级的露营专业，因此没有创建空宏。")
        return true, status
    end

    if not HasAssignments(assignments) then
        Print("结果：已清空本角色宏内容。")
        return true, status
    end

    local summary = {}
    for index = 1, 4 do
        local assignment = assignments[index]
        if assignment then summary[#summary + 1] = MOD_LABELS[index] .. "：" .. assignment.itemName .. "（物品ID " .. assignment.itemID .. "）" end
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
