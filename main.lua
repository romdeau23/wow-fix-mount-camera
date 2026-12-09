---@class Addon
local addon = select(2, ...)

---@type table
local scene
---@type table
local actor
---@type table<number, number|false> spellId => mount display ID or false (for cached failures/rejections)
local spellCache = {}
---@type number?
local loadedDisplayId

function addon.init()
    scene = CreateFrame('ModelScene', nil, UIParent)
    scene:Hide()
    actor = scene:CreateActor()

    scene:RegisterUnitEvent('UNIT_SPELLCAST_SENT', 'player')
    scene:SetScript('OnEvent', addon.onSpellcastSent)
end

---@param _frame table
---@param _event string
---@param _unit string
---@param target string?
---@param _castGuid string
---@param spellId number
function addon.onSpellcastSent(_frame, _event, _unit, target, _castGuid, spellId)
    if issecretvalue(spellId) then
        -- spell ID is secret - can't do anything
        return
    end

    ---@type number|false|nil
    local displayId = spellCache[spellId]

    if displayId == false then
        -- cached failure
        return
    end

    if displayId == nil then
        -- load and cache a display ID once
        if not issecretvalue(target) and target ~= nil then
            -- target is non-nil (mount casts seem to always use a nil target)
            -- mark as a non-mount spell right away
            spellCache[spellId] = false
            return
        end

        displayId = addon.getMountDisplayId(spellId)

        if displayId == nil then
            -- couldn't get a mount display ID for that spell
            -- mark it as a failed lookup and don't try again
            spellCache[spellId] = false
            return
        end

        spellCache[spellId] = displayId
    end

    -- a mount spell is about to be cast
    -- preload its display, if not loaded already (somehow this fixes the camera bug - don't ask me why)
    if displayId ~= loadedDisplayId then
        addon.loadMountDisplay(displayId)
    end
end


---@param spellId number
---@return number|nil
function addon.getMountDisplayId(spellId)
    local mountId = C_MountJournal.GetMountFromSpell(spellId)

    if mountId == nil or mountId == 0 then
        -- not a mount spell
        return nil
    end

    local displayId = C_MountJournal.GetMountInfoExtraByID(mountId)

    if not displayId then
        -- fallback if there is no main display ID for some reason
        local displayInfos = C_MountJournal.GetMountAllCreatureDisplayInfoByID(mountId)

        if displayInfos and displayInfos[1] then
            displayId = displayInfos[1].creatureDisplayID
        end
    end

    return displayId
end

function addon.loadMountDisplay(displayId)
    actor:ClearModel()
    loadedDisplayId = nil

    if actor:SetModelByCreatureDisplayID(displayId, false) then
        loadedDisplayId = displayId
    end
end

addon.init()
