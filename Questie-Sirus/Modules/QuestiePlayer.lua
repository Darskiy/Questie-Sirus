---@class QuestiePlayer
---@field numberOfGroupMembers number ---The number of players currently in the group
local QuestiePlayer = QuestieLoader:CreateModule("QuestiePlayer");
local _QuestiePlayer = QuestiePlayer.private
-------------------------
--Import modules.
-------------------------
---@type ZoneDB
local ZoneDB = QuestieLoader:ImportModule("ZoneDB")
---@type QuestieDB
local QuestieDB = QuestieLoader:ImportModule("QuestieDB")
---@type l10n
local l10n = QuestieLoader:ImportModule("l10n")

--- COMPATIBILITY ---
local C_Map = QuestieCompat.C_Map
local UnitRace = QuestieCompat.UnitRace
local UnitClass = QuestieCompat.UnitClass
local UnitInParty = QuestieCompat.UnitInParty
local IsInGroup = QuestieCompat.IsInGroup
local GetHomePartyInfo = QuestieCompat.GetHomePartyInfo
local GetClassColor = QuestieCompat.GetClassColor
local LE_PARTY_CATEGORY_INSTANCE = QuestieCompat.LE_PARTY_CATEGORY_INSTANCE

QuestiePlayer.currentQuestlog = {} --Gets populated by QuestieQuest:GetAllQuestIds(), this is either an object to the quest in question, or the ID if the object doesn't exist.
_QuestiePlayer.playerLevel = -1
local playerRaceId = -1
local playerRaceFlag = 255 -- dummy default value to always return race not matching, corrected in init
local playerRaceFlagX2 = 1 -- dummy default value to always return race not matching, corrected in init
local playerClassName = ""
local playerClassFlag = 255 -- dummy default value to always return class not matching, corrected in init
local playerClassFlagX2 = 1 -- dummy default value to always return class not matching, corrected in init

-- Optimizations
local math_max = math.max;
local bitband = bit.band;

QuestiePlayer.numberOfGroupMembers = 0

local function getPlayerRaceFlag()
    local _, raceFile, raceId = UnitRace("player")

    if Questie.db and Questie.db.char and Questie.db.char.custom_race_override then
        local mappedRace = Questie.db.char.mapped_race
        if mappedRace and mappedRace > 0 and mappedRace <= 32 then
            playerRaceId = mappedRace
            return 2 ^ (playerRaceId - 1)
        end
    end

    if raceId and raceId > 0 and raceId <= 32 then
        playerRaceId = raceId
        return 2 ^ (playerRaceId - 1)
    end

    if raceFile and QuestieCompat.ChrRaces and QuestieCompat.ChrRaces[raceFile] then
        playerRaceId = QuestieCompat.ChrRaces[raceFile]
        return 2 ^ (playerRaceId - 1)
    end

    -- Sirus custom allied races fallback based on faction (preserve neutral/unknown without forcing Orc)
    QuestiePlayer.faction = QuestiePlayer.faction or UnitFactionGroup("player")
    if QuestiePlayer.faction == "Alliance" then
        playerRaceId = 1 -- Human (Alliance)
    elseif QuestiePlayer.faction == "Horde" then
        playerRaceId = 2 -- Orc (Horde)
    else
        playerRaceId = 0
        return 0
    end
    return 2 ^ (playerRaceId - 1)
end

--- Re-evaluates player faction and race bitmask (e.g. on UNIT_FACTION or option override change).
---@return boolean changed True if faction or race flag changed
function QuestiePlayer:RefreshRaceAndFaction()
    local prevFaction = QuestiePlayer.faction
    local prevRaceFlag = playerRaceFlag

    QuestiePlayer.faction = UnitFactionGroup("player")
    playerRaceFlag = getPlayerRaceFlag()
    playerRaceFlagX2 = 2 * playerRaceFlag

    if QuestieDB and QuestieDB.ResetRaceCache then
        QuestieDB.ResetRaceCache()
    end

    return (QuestiePlayer.faction ~= prevFaction) or (playerRaceFlag ~= prevRaceFlag)
end

function QuestiePlayer:Initialize()
    _QuestiePlayer.playerLevel = UnitLevel("player")
    QuestiePlayer.faction = UnitFactionGroup("player")

    playerRaceFlag = getPlayerRaceFlag()
    playerRaceFlagX2 = 2 * playerRaceFlag

    playerClassName = select(1, UnitClass("player"))
    local classId = select(3, UnitClass("player")) or 1
    playerClassFlag = 2 ^ (classId - 1)
    playerClassFlagX2 = 2 * playerClassFlag
end

--Always compare to the UnitLevel parameter, returning the highest.
---@param level Level
function QuestiePlayer:SetPlayerLevel(level)
    local localLevel = UnitLevel("player");
    _QuestiePlayer.playerLevel = math_max(localLevel, level);
end

-- Gets the highest playerlevel available, most of the time playerLevel should be the most correct one
-- doing UnitLevel for completeness.
---@return Level
function QuestiePlayer.GetPlayerLevel()
    local level = UnitLevel("player");
    return math_max(_QuestiePlayer.playerLevel, level);
end

-- Find out if the player is at max level for the active expansion
---@return boolean isMaxLevel
function QuestiePlayer.IsMaxLevel()
    local level = QuestiePlayer.GetPlayerLevel()
    return (Questie.IsWotlk and level == 80) or (Questie.IsTBC and level == 70) or (Questie.IsClassic and level == 60)
end

---@return number
function QuestiePlayer:GetRaceId()
    return playerRaceId
end

---@return string
function QuestiePlayer:GetLocalizedClassName()
    return playerClassName
end

function QuestiePlayer:GetGroupType()
    if(UnitInRaid("player")) then
        return "raid";
    elseif(IsInGroup(LE_PARTY_CATEGORY_INSTANCE)) then
        return "instance";
    elseif(UnitInParty("player")) then
        return "party";
    else
        return nil;
    end
end

---@return boolean
function QuestiePlayer.HasRequiredRace(requiredRaces)
    if Questie.db and Questie.db.char and Questie.db.char.sirus_ignore_race_filter then
        return true
    end
    if (not requiredRaces) or (requiredRaces == 0) then
        return true
    end

    -- Support generic faction quests (ALL_HORDE = 690 or 178, ALL_ALLIANCE = 1101 or 77),
    -- Sirus extended faction masks (which include neutral-DBC choice races like Dracthyr/Skyborne),
    -- and Sirus Renegade-only quests.
    QuestiePlayer.faction = QuestiePlayer.faction or UnitFactionGroup("player")
    if requiredRaces == 1073741824 then
        return QuestiePlayer.faction == "Renegade"
    end
    local isGenericHorde = (requiredRaces == 690 or requiredRaces == 178)
    local isGenericAlliance = (requiredRaces == 1101 or requiredRaces == 77)
    local isFactionHorde = isGenericHorde or (bitband(requiredRaces, 690) == 690 and bitband(requiredRaces, 1101) == 0)
    local isFactionAlliance = isGenericAlliance or (bitband(requiredRaces, 1101) == 1101 and bitband(requiredRaces, 690) == 0)

    if QuestiePlayer.faction == "Renegade" then
        local mode = (Questie.db and Questie.db.char and Questie.db.char.sirus_renegade_quest_visibility) or "all"
        if mode == "all" and (isFactionHorde or isFactionAlliance) then
            return true
        elseif mode == "horde" and isFactionHorde then
            return true
        elseif mode == "alliance" and isFactionAlliance then
            return true
        end
    else
        if isFactionHorde then
            if QuestiePlayer.faction ~= "Horde" then
                return false
            end
            if isGenericHorde or playerRaceId == 27 or playerRaceId == 28 or playerRaceId == 13 then
                return true
            end
        elseif isFactionAlliance then
            if QuestiePlayer.faction ~= "Alliance" then
                return false
            end
            if isGenericAlliance or playerRaceId == 27 or playerRaceId == 28 or playerRaceId == 13 then
                return true
            end
        end
    end

    -- test a bit flag: (value % (2*flag) >= flag)
    if playerRaceFlag and playerRaceFlag > 0 and playerRaceFlagX2 then
        return ((requiredRaces % playerRaceFlagX2) >= playerRaceFlag)
    end
    return false
end

---@return boolean
function QuestiePlayer.HasRequiredClass(requiredClasses)
    -- test a bit flag: (value % (2*flag) >= flag)
    return (not requiredClasses) or (requiredClasses == 0) or ((requiredClasses % playerClassFlagX2) >= playerClassFlag)
end

function QuestiePlayer:GetCurrentZoneId()
    local uiMapId = C_Map.GetBestMapForUnit("player")
    if uiMapId then
        return ZoneDB:GetAreaIdByUiMapId(uiMapId)
    end

    return ZoneDB.instanceIdToUiMapId[select(8, GetInstanceInfo())]
end

---@return number
function QuestiePlayer:GetCurrentContinentId()
    local currentZoneId = QuestiePlayer:GetCurrentZoneId()
    if (not currentZoneId) or currentZoneId == 0 then
        return 1 -- Default to Eastern Kingdom
    end

    local currentContinentId = 1 -- Default to Eastern Kingdom
    for cId, cont in pairs(l10n.zoneLookup) do
        for id, _ in pairs(cont) do
            if id == currentZoneId then
                currentContinentId = cId
            end
        end
    end

    return currentContinentId
end

function QuestiePlayer:GetPartyMembers()
    local partyMembers = GetHomePartyInfo()
    if partyMembers then
        local party = {}
        for _, v in pairs(partyMembers) do
            local member = {}
            member.Name = v;
            local class, _, _ = UnitClass(v)
            member.Class = class
            member.Level = UnitLevel(v);
            table.insert(party, member);
        end
        return party
    end
    return nil
end

function QuestiePlayer:GetPartyMemberByName(playerName)
    if(UnitInParty("player") or UnitInRaid("player")) then
        local player = {}
        for index=1, 40 do
            local name = UnitName("party"..index);
            local _, classFilename = UnitClass("party"..index);
            if name == playerName then
                player.name = playerName;
                player.class = classFilename;
                local rPerc, gPerc, bPerc, argbHex = GetClassColor(classFilename)
                player.r = rPerc;
                player.g = gPerc;
                player.b = bPerc;
                player.colorHex = argbHex;
                return player;
            end
            if(index > 6 and not UnitInRaid("player")) then
                break;
            end
        end
    end
    return nil;
end

function QuestiePlayer:GetPartyMemberList()
    local members = {}
    if(UnitInParty("player") or UnitInRaid("player")) then
        for index=1, 40 do
            local name = UnitName("party"..index)
            if name then
                members[name] = true
            end
            if(index > 6 and not UnitInRaid("player")) then
                break
            end
        end
    end
    return members
end

return QuestiePlayer
