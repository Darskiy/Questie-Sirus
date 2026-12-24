---@class SirusCollector
local SirusCollector = {}
QuestieCompat.SirusCollector = SirusCollector

---@type ZoneDB
local ZoneDB = QuestieLoader:ImportModule("ZoneDB")

local LibGeo = LibStub and LibStub("HereBeDragons-2.0", true)
local C_Map = QuestieCompat.C_Map

local function printMsg(msg)
    if Questie and Questie.Print then
        Questie:Print(msg)
    else
        print("|cFF00FF00[Questie-Sirus]|r " .. tostring(msg))
    end
end

local function colorize(text, colorKey)
    if Questie and Questie.Colorize and Questie.COLORS and Questie.COLORS[colorKey] then
        return Questie:Colorize(text, Questie.COLORS[colorKey])
    end
    return tostring(text)
end

local function getStorage()
    if not Questie or not Questie.db or not Questie.db.global then
        return nil
    end
    if not Questie.db.global.sirusTelemetry then
        Questie.db.global.sirusTelemetry = {
            enabled = true,
            npcs = {},
            quests = {},
        }
    end
    return Questie.db.global.sirusTelemetry
end

local function resolveAreaId(uiMapId)
    if not uiMapId or uiMapId <= 0 then
        return 0
    end
    if ZoneDB and ZoneDB.GetAreaIdByUiMapId then
        local ok, areaId = pcall(ZoneDB.GetAreaIdByUiMapId, ZoneDB, uiMapId)
        if ok and areaId and areaId > 0 then
            return areaId
        end
    end
    return uiMapId
end

local function getPlayerCoordinates()
    local x, y, uiMapId

    if LibGeo then
        x, y, uiMapId = LibGeo:GetPlayerZonePosition()
    end

    if (not x or not y) and C_Map and C_Map.GetBestMapForUnit then
        uiMapId = C_Map.GetBestMapForUnit("player")
        if uiMapId and C_Map.GetPlayerMapPosition then
            local pos = C_Map.GetPlayerMapPosition(uiMapId, "player")
            if pos and pos.x and pos.y and (pos.x > 0 or pos.y > 0) then
                x, y = pos.x, pos.y
            end
        end
    end

    if (not x or not y or (x <= 0 and y <= 0)) and GetPlayerMapPosition then
        local rawX, rawY = GetPlayerMapPosition("player")
        if rawX and rawY and (rawX > 0 or rawY > 0) then
            x, y = rawX, rawY
            if not uiMapId and GetCurrentMapAreaID then
                uiMapId = GetCurrentMapAreaID()
            end
        end
    end

    if x and y and (x > 0 or y > 0) then
        local areaId = resolveAreaId(uiMapId)
        local nx = math.floor(x * 10000 + 0.5) / 100
        local ny = math.floor(y * 10000 + 0.5) / 100
        return nx, ny, areaId
    end

    return nil, nil, resolveAreaId(uiMapId)
end

local function extractUnitNpcId(unitToken)
    local guid = UnitGUID(unitToken)
    if not guid then
        return nil, nil
    end

    local typeCode = tonumber(guid:sub(5, 5), 16)
    if not typeCode then
        return nil, nil
    end

    local entityType = typeCode % 8
    if entityType ~= 3 and entityType ~= 5 then
        return nil, nil
    end

    local npcId = tonumber(guid:sub(6, 12), 16)
    local name = UnitName(unitToken)
    return npcId, name
end

local function resolveCurrentQuestId(title)
    if title and QuestieCompat.GetQuestIDFromName then
        local ok, qid = pcall(QuestieCompat.GetQuestIDFromName, title)
        if ok and qid and qid > 0 then
            return qid
        end
    end
    local nativeGetQuestId = _G.GetQuestID
    if nativeGetQuestId then
        local ok, qid = pcall(nativeGetQuestId)
        if ok and qid and qid > 0 then
            return qid
        end
    end
    if QuestieCompat.GetQuestID then
        local ok, qid = pcall(QuestieCompat.GetQuestID)
        if ok and qid and qid > 0 then
            return qid
        end
    end
    return nil
end

function SirusCollector:RecordNPC(npcId, name, x, y, areaId)
    local store = getStorage()
    if not store or not store.enabled or not npcId or npcId <= 0 then
        return
    end

    local entry = store.npcs[npcId]
    if not entry then
        entry = {
            name = name or "",
            spawns = {},
        }
        store.npcs[npcId] = entry
    elseif name and name ~= "" and (not entry.name or entry.name == "") then
        entry.name = name
    end

    if x and y and areaId and areaId > 0 then
        local spawnList = entry.spawns[areaId]
        if not spawnList then
            spawnList = {}
            entry.spawns[areaId] = spawnList
        end

        for i = 1, #spawnList do
            local coord = spawnList[i]
            if math.abs(coord[1] - x) <= 0.5 and math.abs(coord[2] - y) <= 0.5 then
                coord[3] = (coord[3] or 1) + 1
                return
            end
        end

        spawnList[#spawnList + 1] = {x, y, 1}
    end
end

function SirusCollector:RecordQuest(questId, title, questgiverId, isTurnIn)
    local store = getStorage()
    if not store or not store.enabled or not questId or questId <= 0 then
        return
    end

    local entry = store.quests[questId]
    if not entry then
        entry = {
            title = title or "",
            startedBy = {},
            finishedBy = {},
        }
        store.quests[questId] = entry
    elseif title and title ~= "" and (not entry.title or entry.title == "") then
        entry.title = title
    end

    if questgiverId and questgiverId > 0 then
        if isTurnIn then
            entry.finishedBy[questgiverId] = true
        else
            entry.startedBy[questgiverId] = true
        end
    end
end

local function onTargetChanged()
    local npcId, name = extractUnitNpcId("target")
    if npcId then
        local x, y, areaId = getPlayerCoordinates()
        SirusCollector:RecordNPC(npcId, name, x, y, areaId)
    end
end

local function onGossipOrGreeting()
    local npcId, name = extractUnitNpcId("npc")
    if not npcId then
        npcId, name = extractUnitNpcId("target")
    end
    if npcId then
        local x, y, areaId = getPlayerCoordinates()
        SirusCollector:RecordNPC(npcId, name, x, y, areaId)
    end
end

local function onQuestDetail()
    local npcId = extractUnitNpcId("npc") or extractUnitNpcId("target")
    local title = GetTitleText and GetTitleText() or nil
    local questId = resolveCurrentQuestId(title)
    if questId then
        SirusCollector:RecordQuest(questId, title, npcId, false)
    end
end

local function onQuestAccepted(questIndex, questId)
    local npcId = extractUnitNpcId("npc") or extractUnitNpcId("target")
    local title
    if questIndex and GetQuestLogTitle then
        local logTitle, _, _, _, _, _, _, _, logQuestId = GetQuestLogTitle(questIndex)
        title = logTitle
        if (not questId or questId <= 0) and logQuestId and logQuestId > 0 then
            questId = logQuestId
        end
    end
    if (not questId or questId <= 0) and questIndex and QuestieCompat.GetQuestIDFromLogIndex then
        questId = QuestieCompat.GetQuestIDFromLogIndex(questIndex)
    end
    if questId and questId > 0 then
        SirusCollector:RecordQuest(questId, title, npcId, false)
    end
end

local function onQuestComplete()
    local npcId = extractUnitNpcId("npc") or extractUnitNpcId("target")
    local title = GetTitleText and GetTitleText() or nil
    local questId = resolveCurrentQuestId(title)
    if questId then
        SirusCollector:RecordQuest(questId, title, npcId, true)
    end
end

local frame = CreateFrame("Frame", "QuestieSirusCollectorFrame")
frame:RegisterEvent("PLAYER_TARGET_CHANGED")
frame:RegisterEvent("GOSSIP_SHOW")
frame:RegisterEvent("QUEST_GREETING")
frame:RegisterEvent("QUEST_DETAIL")
frame:RegisterEvent("QUEST_ACCEPTED")
frame:RegisterEvent("QUEST_PROGRESS")
frame:RegisterEvent("QUEST_COMPLETE")

frame:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_TARGET_CHANGED" then
        pcall(onTargetChanged)
    elseif event == "GOSSIP_SHOW" or event == "QUEST_GREETING" then
        pcall(onGossipOrGreeting)
    elseif event == "QUEST_DETAIL" then
        pcall(onQuestDetail)
    elseif event == "QUEST_ACCEPTED" then
        pcall(onQuestAccepted, ...)
    elseif event == "QUEST_PROGRESS" or event == "QUEST_COMPLETE" then
        pcall(onQuestComplete)
    end
end)

local function handleSlash(msg)
    local cmd = (msg or ""):lower():match("^%s*(%S+)")
    local store = getStorage()
    if not store then
        printMsg("Telemetry storage is not available yet.")
        return
    end

    if cmd == "toggle" then
        store.enabled = not store.enabled
        local state = store.enabled and colorize("ENABLED", "GREEN") or colorize("DISABLED", "RED")
        printMsg("Telemetry collector is now: " .. state)
    elseif cmd == "clear" then
        store.npcs = {}
        store.quests = {}
        printMsg("Telemetry database cleared.")
    elseif cmd == "recompile" then
        if Questie and Questie.db and Questie.db.global then
            Questie.db.global.dbIsCompiled = false
        end
        printMsg("Database cache marked dirty. Reloading UI to recompile...")
        ReloadUI()
    else
        local npcCount = 0
        local questCount = 0
        for _ in pairs(store.npcs) do npcCount = npcCount + 1 end
        for _ in pairs(store.quests) do questCount = questCount + 1 end
        local state = store.enabled and colorize("ENABLED", "GREEN") or colorize("DISABLED", "RED")
        printMsg("Telemetry collector status: " .. state)
        printMsg(string.format("  NPCs captured: %d | Quests captured: %d", npcCount, questCount))
        printMsg("  Sirus Data Revision: " .. tostring(QuestieCompat.sirusDataVersion or "unknown"))
        printMsg("  Commands: /qc toggle | /qc clear | /qc status | /qc recompile")
    end
end

_G["SLASH_QUESTIESIRUSCOLLECTOR1"] = "/qc"
_G["SLASH_QUESTIESIRUSCOLLECTOR2"] = "/siruscollector"
_G.SlashCmdList["QUESTIESIRUSCOLLECTOR"] = handleSlash
