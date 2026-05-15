local types = require('openmw.types')
local world = require('openmw.world')

local constants = require('scripts.MultiVision.constants')

local Actor = types.Actor
local Book = types.Book
local Clothing = types.Clothing
local Container = types.Container
local Item = types.Item
local NPC = types.NPC

local saveData = {
    ringRecordIds = {},
    masterRingRecordId = nil,
    settings = nil,
    processedActors = {},
    processedContainers = {},
    masterRingPlaced = false,
    masterRingContainerId = nil,
}

local function ensureStateTables()
    saveData.ringRecordIds = saveData.ringRecordIds or {}
    saveData.processedActors = saveData.processedActors or {}
    saveData.processedContainers = saveData.processedContainers or {}
end

local function sanitizeState()
    ensureStateTables()
    for modeId, recordId in pairs(saveData.ringRecordIds) do
        if type(modeId) ~= 'string' or type(recordId) ~= 'string' or recordId == '' then
            saveData.ringRecordIds[modeId] = nil
        end
    end
    if type(saveData.masterRingRecordId) ~= 'string' then
        saveData.masterRingRecordId = nil
    end
end

local function cloneDefaults()
    local out = {
        modEnabled = constants.DEFAULTS.modEnabled,
        spellMethodEnabled = constants.DEFAULTS.spellMethodEnabled,
        ringMethodEnabled = constants.DEFAULTS.ringMethodEnabled,
        ringMasterEnabled = constants.DEFAULTS.ringMasterEnabled,
        ringMasterPurchaseEnabled = constants.DEFAULTS.ringMasterPurchaseEnabled,
    }

    for _, mode in ipairs(constants.MODES) do
        out['spell_' .. mode.id .. '_enabled'] = true
        out['spell_' .. mode.id .. '_purchaseEnabled'] = true
        out['ring_' .. mode.id .. '_enabled'] = true
        out['ring_' .. mode.id .. '_purchaseEnabled'] = true
        out['ring_' .. mode.id .. '_charge'] = mode.defaultRingCharge
    end

    return out
end

local function getSettings()
    if saveData.settings == nil then
        saveData.settings = cloneDefaults()
    end
    return saveData.settings
end

local function getSettingBool(settings, key, fallback)
    local value = settings[key]
    if value == nil then
        return fallback
    end
    return value
end

local function getSettingNumber(settings, key, fallback)
    local value = settings[key]
    if type(value) ~= 'number' then
        return fallback
    end
    return value
end

local function hashString(str)
    local hash = 0
    for i = 1, #str do
        hash = (hash * 31 + string.byte(str, i)) % 2147483647
    end
    return hash
end

local function rollPercent(seedString, percent)
    if percent <= 0 then
        return false
    end
    if percent >= 100 then
        return true
    end
    return (hashString(seedString) % 100) < percent
end

local function ensureRingRecords()
    ensureStateTables()
    if saveData.ringRecordIds == nil then
        saveData.ringRecordIds = {}
    end

    local settings = getSettings()
    local template = Clothing.records[constants.RING_RECORD_TEMPLATE] or Clothing.records['expensive_ring_01']
    if template == nil then
        error('MultiVision: no ring template record found')
    end

    for _, mode in ipairs(constants.MODES) do
        if saveData.ringRecordIds[mode.id] == nil then
            local value = getSettingNumber(settings, 'ring_' .. mode.id .. '_purchaseCost', mode.defaultRingPurchaseCost)
            local draft = Clothing.createRecordDraft({
                template = template,
                name = 'MultiVision Ring - ' .. mode.label,
                enchant = mode.ringEnchantId,
                value = value,
            })
            local record = world.createRecord(draft)
            saveData.ringRecordIds[mode.id] = record.id
        end
    end

    if saveData.masterRingRecordId == nil then
        local value = getSettingNumber(settings, 'ringMasterPurchaseCost', constants.MASTER_RING.defaultPurchaseCost)
        local draft = Clothing.createRecordDraft({
            template = template,
            name = 'MultiVision Ring - Master',
            enchant = constants.MASTER_RING.enchantId,
            value = value,
        })
        local record = world.createRecord(draft)
        saveData.masterRingRecordId = record.id
    end
end

local function broadcastRecordState()
    ensureRingRecords()
    for _, player in ipairs(world.players) do
        player:sendEvent('MV_SyncRecords', {
            ringRecordIds = saveData.ringRecordIds,
            masterRingRecordId = saveData.masterRingRecordId,
        })
    end
end

local function hasSpell(actor, spellId)
    return Actor.spells(actor)[spellId] ~= nil
end

local function actorLevel()
    local player = world.players[1]
    if player == nil then
        return 1
    end
    return Actor.stats.level(player).current
end

local function modeSpellEnabled(settings, mode)
    return getSettingBool(settings, 'spellMethodEnabled', constants.DEFAULTS.spellMethodEnabled)
        and getSettingBool(settings, 'spell_' .. mode.id .. '_enabled', true)
        and getSettingBool(settings, 'spell_' .. mode.id .. '_purchaseEnabled', false)
end

local function modeRingEnabled(settings, mode)
    return getSettingBool(settings, 'ringMethodEnabled', constants.DEFAULTS.ringMethodEnabled)
        and getSettingBool(settings, 'ring_' .. mode.id .. '_enabled', true)
        and getSettingBool(settings, 'ring_' .. mode.id .. '_purchaseEnabled', false)
end

local function setRingChargeForNewItem(item, chargeValue)
    if chargeValue == nil then
        return
    end
    local data = Item.itemData(item)
    data.enchantmentCharge = chargeValue
end

local function addRingToInventory(inventory, recordId, chargeValue)
    if recordId == nil then
        return
    end
    local item = world.createObject(recordId, 1)
    setRingChargeForNewItem(item, chargeValue)
    item:moveInto(inventory)
end

local function processMerchant(actor)
    if actor.type ~= NPC then
        return
    end

    ensureRingRecords()

    local settings = getSettings()
    if not getSettingBool(settings, 'modEnabled', constants.DEFAULTS.modEnabled) then
        return
    end

    local data = saveData.processedActors[actor.id]
    if data == nil then
        data = {
            spells = {},
            rings = {},
        }
        saveData.processedActors[actor.id] = data
    end

    local services = actor.type.record(actor).servicesOffered or {}
    local level = actorLevel()

    for _, mode in ipairs(constants.MODES) do
        local minLevel = constants.DISTRIBUTION_DEFAULTS.lootMinLevel[mode.id] or 1

        if services.Spells and modeSpellEnabled(settings, mode) and level >= minLevel and not data.spells[mode.id] then
            local chance = constants.DISTRIBUTION_DEFAULTS.merchantSpellChance[mode.id] or 0
            local seed = actor.recordId .. ':mv:spell:' .. mode.id
            if rollPercent(seed, chance) then
                if not hasSpell(actor, mode.spellId) then
                    Actor.spells(actor):add(mode.spellId)
                end
            end
            data.spells[mode.id] = true
        end

        if (services.Barter or services.MagicItems)
            and modeRingEnabled(settings, mode)
            and level >= minLevel
            and not data.rings[mode.id]
        then
            local chance = constants.DISTRIBUTION_DEFAULTS.merchantRingChance[mode.id] or 0
            local seed = actor.recordId .. ':mv:ring:' .. mode.id
            if rollPercent(seed, chance) then
                local inventory = Actor.inventory(actor)
                local recordId = saveData.ringRecordIds[mode.id]
                if inventory:countOf(recordId) == 0 then
                    local charge = getSettingNumber(settings, 'ring_' .. mode.id .. '_charge', mode.defaultRingCharge)
                    addRingToInventory(inventory, recordId, charge)
                end
            end
            data.rings[mode.id] = true
        end
    end
end

local function isPreferredMasterCell(cellName)
    for _, preferred in ipairs(constants.MASTER_PLACEMENT.preferredCellNames) do
        if cellName == preferred then
            return true
        end
    end
    return false
end

local function tryPlaceMasterRing(container)
    if saveData.masterRingPlaced then
        return
    end

    local settings = getSettings()
    if not getSettingBool(settings, 'modEnabled', constants.DEFAULTS.modEnabled)
        or not getSettingBool(settings, 'ringMethodEnabled', constants.DEFAULTS.ringMethodEnabled)
        or not getSettingBool(settings, 'ringMasterEnabled', constants.DEFAULTS.ringMasterEnabled)
        or not getSettingBool(settings, 'ringMasterPurchaseEnabled', constants.DEFAULTS.ringMasterPurchaseEnabled)
    then
        return
    end

    if container.cell == nil or not isPreferredMasterCell(container.cell.name) then
        return
    end

    ensureRingRecords()

    local inventory = Container.content(container)
    if not inventory:isResolved() then
        inventory:resolve()
    end

    if inventory:countOf(saveData.masterRingRecordId) > 0 then
        saveData.masterRingPlaced = true
        saveData.masterRingContainerId = container.id
        return
    end

    local item = world.createObject(saveData.masterRingRecordId, 1)
    setRingChargeForNewItem(item, getSettingNumber(settings, 'ringMasterCharge', constants.MASTER_RING.defaultCharge))
    item:moveInto(inventory)

    if Book.records['mv_lore_codex_fragment_2'] then
        local clue = world.createObject('mv_lore_codex_fragment_2', 1)
        clue:moveInto(inventory)
    end

    saveData.masterRingPlaced = true
    saveData.masterRingContainerId = container.id
end

local function trySeedContainerLoot(container)
    if saveData.processedContainers[container.id] then
        return
    end
    saveData.processedContainers[container.id] = true

    local settings = getSettings()
    if not getSettingBool(settings, 'modEnabled', constants.DEFAULTS.modEnabled) then
        return
    end

    ensureRingRecords()

    local inventory = Container.content(container)
    if not inventory:isResolved() then
        inventory:resolve()
    end

    local level = actorLevel()

    for _, mode in ipairs(constants.MODES) do
        if modeRingEnabled(settings, mode) and level >= (constants.DISTRIBUTION_DEFAULTS.lootMinLevel[mode.id] or 1) then
            local chance = constants.DISTRIBUTION_DEFAULTS.lootRingChance[mode.id] or 0
            local seed = container.recordId .. ':' .. container.id .. ':mv:loot:' .. mode.id
            local recordId = saveData.ringRecordIds[mode.id]
            if recordId and rollPercent(seed, chance) and inventory:countOf(recordId) == 0 then
                local charge = getSettingNumber(settings, 'ring_' .. mode.id .. '_charge', mode.defaultRingCharge)
                local ring = world.createObject(recordId, 1)
                setRingChargeForNewItem(ring, charge)
                ring:moveInto(inventory)
            end
        end
    end

    if rollPercent(container.id .. ':mv:lore', constants.DISTRIBUTION_DEFAULTS.lootLoreChance) then
        local bookId = (hashString(container.id .. ':mv:lorepick') % 2 == 0) and 'mv_lore_codex_fragment_1' or 'mv_lore_codex_fragment_2'
        if Book.records[bookId] and inventory:countOf(bookId) == 0 then
            world.createObject(bookId, 1):moveInto(inventory)
        end
    end
end

local function onGrantItemToPlayer(data)
    if not data or not data.player or not data.recordId then
        return
    end
    local count = data.count or 1
    local item = world.createObject(data.recordId, count)
    item:moveInto(Actor.inventory(data.player))
end

local function onSettingsSync(data)
    if data and data.settings then
        saveData.settings = data.settings
    end
    broadcastRecordState()
end

local function onRequestRecords()
    broadcastRecordState()
end

local function onActorActive(actor)
    processMerchant(actor)
end

local function onObjectActive(object)
    if Container.objectIsInstance(object) then
        tryPlaceMasterRing(object)
        trySeedContainerLoot(object)
    end
end

local function onPlayerAdded()
    broadcastRecordState()
end

local function onInit()
    sanitizeState()
    ensureRingRecords()
    broadcastRecordState()
end

local function onLoad(data)
    if data then
        saveData = data
    end
    sanitizeState()
    ensureRingRecords()
    broadcastRecordState()
end

local function onSave()
    return saveData
end

return {
    engineHandlers = {
        onInit = onInit,
        onLoad = onLoad,
        onSave = onSave,
        onActorActive = onActorActive,
        onObjectActive = onObjectActive,
        onPlayerAdded = onPlayerAdded,
    },
    eventHandlers = {
        MV_SyncSettings = onSettingsSync,
        MV_RequestRecords = onRequestRecords,
        MV_GrantItemToPlayer = onGrantItemToPlayer,
    },
}
