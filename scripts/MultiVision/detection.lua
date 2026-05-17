local camera = require('openmw.camera')
local core = require('openmw.core')
local nearby = require('openmw.nearby')
local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local util = require('openmw.util')
local okAuxUi, auxUi = pcall(require, 'openmw_aux.ui')

local constants = require('scripts.MultiVision.constants')

local Actor = types.Actor
local Container = types.Container
local Creature = types.Creature
local Door = types.Door
local Item = types.Item
local Ingredient = types.Ingredient
local Light = types.Light
local Lockable = types.Lockable
local NPC = types.NPC
local Player = types.Player

local M = {}

local POOL_LIMIT = 120
local LINE_DOT_POOL_LIMIT = 720
local OVERLAY_LAYER_NAME = 'MultiVisionOverlay'

local state = {
    root = nil,
    markers = {},
    labels = {},
    auras = {},
    lineDots = {},
    lastScanTime = -1,
    cachedTargets = {},
    containerCache = {},
    textureCache = {},
    lastDebugTime = -10,
    overlayLayer = 'HUD',
}

local AURA_TEXTURE = 'textures\\multivision\\mv_aura_blob.png'
local AURA_CORE_TEXTURE = 'textures\\multivision\\mv_aura_core_soft.png'

local function getTexture(path)
    local tex = state.textureCache[path]
    if tex == nil then
        local ok = false
        ok, tex = pcall(ui.texture, { path = path })
        if not ok or tex == nil then
            ok, tex = pcall(ui.texture, { path = 'icons\\k\\tx_scroll_open_01.dds' })
        end
        if not ok or tex == nil then
            tex = ui.texture({ path = 'black' })
        end
        state.textureCache[path] = tex
    end
    return tex
end

local function clampNumber(value, minValue, maxValue)
    if type(value) ~= 'number' then
        value = minValue
    end
    if value < minValue then
        return minValue
    end
    if value > maxValue then
        return maxValue
    end
    return value
end

local function lerp(a, b, t)
    if t < 0 then
        t = 0
    elseif t > 1 then
        t = 1
    end
    return a + (b - a) * t
end

local function safeRecord(object)
    if object == nil or object.type == nil or object.type.record == nil then
        return nil
    end

    local ok, record = pcall(function()
        return object.type.record(object)
    end)
    if ok then
        return record
    end
    return nil
end

local function safeBoundingBox(object)
    local ok, box = pcall(function()
        return object:getBoundingBox()
    end)
    if ok then
        return box
    end
    return nil
end

local function getCenterAndHalfSize(object)
    local box = safeBoundingBox(object)
    if box ~= nil and box.center ~= nil and box.halfSize ~= nil then
        return box.center, box.halfSize
    end

    local fallbackCenter = object.position
    if fallbackCenter == nil then
        fallbackCenter = self.position
    end
    return fallbackCenter, util.vector3(18, 18, 36)
end

local function getTargetWorldAnchor(object)
    local anchor = object.position
    if anchor == nil then
        local center, _ = getCenterAndHalfSize(object)
        return center
    end

    if types.Actor.objectIsInstance(object) then
        return anchor + util.vector3(0, 0, 72)
    end

    return anchor
end

local function getUiScale()
    local hudLayerIndex = ui.layers.indexOf('HUD')
    if hudLayerIndex ~= nil and ui.layers[hudLayerIndex] ~= nil then
        local hudLayer = ui.layers[hudLayerIndex]
        if hudLayer.size ~= nil and type(hudLayer.size.x) == 'number' and hudLayer.size.x > 0 then
            local screen = ui.screenSize()
            if type(screen.x) == 'number' and screen.x > 0 then
                return screen.x / hudLayer.size.x
            end
        end
    end

    if okAuxUi and auxUi ~= nil and type(auxUi.getUiScale) == 'function' then
        local okScale, scale = pcall(auxUi.getUiScale)
        if okScale and type(scale) == 'number' and scale > 0 then
            return scale
        end
    end

    return 1
end

local function createOverlay()
    if state.root ~= nil then
        return
    end

    local overlayLayer = 'HUD'
    local existing = ui.layers.indexOf(OVERLAY_LAYER_NAME)
    if existing == nil then
        local okInsert = pcall(function()
            ui.layers.insertAfter('HUD', OVERLAY_LAYER_NAME, { interactive = false })
        end)
        if not okInsert then
            pcall(function()
                ui.layers.insertBefore('Windows', OVERLAY_LAYER_NAME, { interactive = false })
            end)
        end
    end
    if ui.layers.indexOf(OVERLAY_LAYER_NAME) ~= nil then
        overlayLayer = OVERLAY_LAYER_NAME
    end
    state.overlayLayer = overlayLayer

    for i = 1, POOL_LIMIT do
        local marker = ui.create({
            layer = overlayLayer,
            type = ui.TYPE.Image,
            props = {
                resource = getTexture(AURA_TEXTURE),
                color = util.color.rgba(1, 1, 1, 1),
                alpha = 0,
                anchor = util.vector2(0.5, 0.5),
                relativePosition = util.vector2(0, 0),
                position = util.vector2(0, 0),
                size = util.vector2(10, 10),
            },
        })
        local label = ui.create({
            layer = overlayLayer,
            type = ui.TYPE.Text,
            props = {
                text = '',
                textSize = 10,
                textShadow = true,
                textColor = util.color.rgba(1, 1, 1, 1),
                alpha = 0,
                anchor = util.vector2(0.5, 0),
                relativePosition = util.vector2(0, 0),
                position = util.vector2(0, 0),
            },
        })
        local aura = ui.create({
            layer = overlayLayer,
            type = ui.TYPE.Image,
            props = {
                resource = getTexture(AURA_CORE_TEXTURE),
                color = util.color.rgba(1, 1, 1, 1),
                alpha = 0,
                anchor = util.vector2(0.5, 0.5),
                relativePosition = util.vector2(0, 0),
                position = util.vector2(0, 0),
                size = util.vector2(10, 10),
            },
        })

        state.markers[i] = marker
        state.labels[i] = label
        state.auras[i] = aura
    end

    for i = 1, LINE_DOT_POOL_LIMIT do
        local lineDot = ui.create({
            layer = overlayLayer,
            type = ui.TYPE.Text,
            props = {
                text = '.',
                textSize = 11,
                textColor = util.color.rgba(1, 1, 1, 1),
                textShadow = false,
                alpha = 0,
                anchor = util.vector2(0.5, 0.5),
                relativePosition = util.vector2(0, 0),
                position = util.vector2(0, 0),
            },
        })
        state.lineDots[i] = lineDot
    end

    state.root = true
end

local function hideAllMarkers()
    if state.root == nil then
        return
    end

    for i = 1, POOL_LIMIT do
        local marker = state.markers[i]
        local label = state.labels[i]
        local aura = state.auras[i]
        marker.layout.props.alpha = 0
        aura.layout.props.alpha = 0
        label.layout.props.alpha = 0
        marker.layout.props.position = util.vector2(-9999, -9999)
        aura.layout.props.position = util.vector2(-9999, -9999)
        label.layout.props.position = util.vector2(-9999, -9999)
    end
    for i = 1, LINE_DOT_POOL_LIMIT do
        local lineDot = state.lineDots[i]
        lineDot.layout.props.alpha = 0
        lineDot.layout.props.position = util.vector2(-9999, -9999)
    end
    for i = 1, POOL_LIMIT do
        state.markers[i]:update()
        state.auras[i]:update()
        state.labels[i]:update()
    end
    for i = 1, LINE_DOT_POOL_LIMIT do
        state.lineDots[i]:update()
    end
end

function M.resetOverlay()
    for i = 1, POOL_LIMIT do
        local marker = state.markers[i]
        if marker ~= nil and marker.destroy ~= nil then
            pcall(function() marker:destroy() end)
        end

        local label = state.labels[i]
        if label ~= nil and label.destroy ~= nil then
            pcall(function() label:destroy() end)
        end

        local aura = state.auras[i]
        if aura ~= nil and aura.destroy ~= nil then
            pcall(function() aura:destroy() end)
        end
    end

    for i = 1, LINE_DOT_POOL_LIMIT do
        local lineDot = state.lineDots[i]
        if lineDot ~= nil and lineDot.destroy ~= nil then
            pcall(function() lineDot:destroy() end)
        end
    end

    state.root = nil
    state.markers = {}
    state.labels = {}
    state.auras = {}
    state.lineDots = {}
end

local function isKeyObject(object)
    if types.Key and types.Key.objectIsInstance and types.Key.objectIsInstance(object) then
        return true
    end
    local recordId = string.lower(object.recordId or '')
    return recordId:find('key', 1, true) ~= nil
end

local function hasMagicEnchantment(object)
    local record = safeRecord(object)
    if record == nil then
        return false
    end
    return type(record.enchant) == 'string' and record.enchant ~= ''
end

local function hasActiveMagic(actor)
    local activeSpells = Actor.activeSpells(actor)
    for _, _ in pairs(activeSpells) do
        return true
    end
    return false
end

local function isFlameLike(object)
    if Light and Light.objectIsInstance and Light.objectIsInstance(object) then
        return true
    end
    local recordId = string.lower(object.recordId or '')
    return recordId:find('torch', 1, true) ~= nil
        or recordId:find('flame', 1, true) ~= nil
        or recordId:find('fire', 1, true) ~= nil
        or recordId:find('candle', 1, true) ~= nil
        or recordId:find('lantern', 1, true) ~= nil
end

local function isValuableItem(object, threshold)
    if not Item.objectIsInstance(object) then
        return false
    end
    local record = safeRecord(object)
    return record ~= nil and type(record.value) == 'number' and record.value >= threshold
end

local function getCreatureTypeConstants()
    if Creature == nil then
        return nil
    end
    if type(Creature.TYPE) == 'table' then
        return Creature.TYPE
    end
    if type(Creature.CreatureTYPE) == 'table' then
        return Creature.CreatureTYPE
    end
    return nil
end

local function getCreatureFamilyFlags(object)
    local flags = {
        creature = false,
        daedra = false,
        undead = false,
        humanoid = false,
        beast = false,
    }

    if Creature == nil or not Creature.objectIsInstance(object) then
        return flags
    end

    flags.creature = true
    local record = safeRecord(object)
    local ctype = record and record.type or nil
    local creatureType = getCreatureTypeConstants()
    if creatureType ~= nil then
        if ctype == creatureType.Daedra then
            flags.daedra = true
        elseif ctype == creatureType.Undead then
            flags.undead = true
        elseif ctype == creatureType.Humanoid then
            flags.humanoid = true
        elseif ctype == creatureType.Creatures then
            flags.beast = true
        end
    end

    local rid = string.lower(object.recordId or '')
    if (not flags.daedra) and rid:find('daedra', 1, true) ~= nil then
        flags.daedra = true
    end
    if (not flags.undead)
        and (
            rid:find('undead', 1, true) ~= nil
            or rid:find('skeleton', 1, true) ~= nil
            or rid:find('zombie', 1, true) ~= nil
            or rid:find('bonelord', 1, true) ~= nil
            or rid:find('bonewalker', 1, true) ~= nil
            or rid:find('ghost', 1, true) ~= nil
            or rid:find('wraith', 1, true) ~= nil
        )
    then
        flags.undead = true
    end
    if (not flags.humanoid)
        and (
            rid:find('humanoid', 1, true) ~= nil
            or rid:find('dremora', 1, true) ~= nil
            or rid:find('golden saint', 1, true) ~= nil
        )
    then
        flags.humanoid = true
    end

    if not flags.daedra and not flags.undead and not flags.humanoid then
        flags.beast = true
    end

    return flags
end

local function isHostileActor(object)
    local okStance, stance = pcall(function()
        return Actor.stance(object)
    end)
    if okStance and Actor.STANCE ~= nil and stance == Actor.STANCE.Combat then
        return true
    end

    if NPC ~= nil and NPC.objectIsInstance(object) then
        local okDisp, disposition = pcall(function()
            return NPC.getDisposition(object, self)
        end)
        if okDisp and type(disposition) == 'number' and disposition < 40 then
            return true
        end
    end

    local record = safeRecord(object)
    if record ~= nil and type(record.aiFight) == 'number' and record.aiFight >= 70 then
        return true
    end

    return false
end

local function testContainerContents(container, now, cacheSeconds, predicate)
    local cacheId = container.id
    if cacheId ~= nil then
        local cached = state.containerCache[cacheId]
        if cached and (now - cached.time) <= cacheSeconds then
            return cached.value
        end
    end

    local inventory = Container.content(container)
    if not inventory:isResolved() then
        inventory:resolve()
    end

    local matched = false
    for _, item in ipairs(inventory:getAll()) do
        if predicate(item) then
            matched = true
            break
        end
    end

    if cacheId ~= nil then
        state.containerCache[cacheId] = {
            time = now,
            value = matched,
        }
    end

    return matched
end

local function isTreasureTarget(object, globalConfig, modeConfig, now)
    local allowLockedDoors = globalConfig.includeLockedDoors and modeConfig.treasureIncludeLockedDoors
    local allowLockedContainers = globalConfig.includeLockedContainers and modeConfig.treasureIncludeLockedContainers
    local allowKeys = globalConfig.includeKeys and modeConfig.treasureIncludeKeys
    local allowValuables = globalConfig.includeValuables and modeConfig.treasureIncludeValuables
    local allowContainerMatches = globalConfig.includeContainersWithDetectedContents and modeConfig.treasureIncludeContainerMatches
    local allowContainerTreasureContents = globalConfig.includeTreasureContentsInContainers and modeConfig.treasureIncludeContents

    if allowLockedDoors and Door.objectIsInstance(object) and Lockable.isLocked(object) then
        return true
    end

    if Container.objectIsInstance(object) then
        if allowLockedContainers and Lockable.isLocked(object) then
            return true
        end
        if allowContainerMatches and allowContainerTreasureContents then
            return testContainerContents(object, now, 2.5, function(item)
                if allowKeys and isKeyObject(item) then
                    return true
                end
                if allowValuables and isValuableItem(item, globalConfig.treasureValueThreshold) then
                    return true
                end
                return false
            end)
        end
    end

    if allowKeys and isKeyObject(object) then
        return true
    end

    if allowValuables and isValuableItem(object, globalConfig.treasureValueThreshold) then
        return true
    end

    return false
end

local function isMagicTarget(object, globalConfig, modeConfig, now)
    local allowActiveActors = globalConfig.includeActiveMagicActors and modeConfig.magicIncludeActiveActors
    local allowIngredients = globalConfig.includeIngredientsInMagic and modeConfig.magicIncludeIngredients
    local allowEnchanted = globalConfig.includeEnchantedObjects and modeConfig.magicIncludeEnchantedObjects
    local allowContainerMatches = globalConfig.includeContainersWithDetectedContents and modeConfig.magicIncludeContainerMatches
    local allowMagicContents = globalConfig.includeMagicContentsInContainers and modeConfig.magicIncludeContents

    if types.Actor.objectIsInstance(object) and not Player.objectIsInstance(object) and allowActiveActors then
        return hasActiveMagic(object)
    end

    if allowIngredients and Ingredient and Ingredient.objectIsInstance and Ingredient.objectIsInstance(object) then
        return true
    end

    if allowEnchanted and hasMagicEnchantment(object) then
        return true
    end

    if Container.objectIsInstance(object) and allowContainerMatches and allowMagicContents then
        return testContainerContents(object, now, 2.5, function(item)
            if allowIngredients and Ingredient and Ingredient.objectIsInstance and Ingredient.objectIsInstance(item) then
                return true
            end
            return allowEnchanted and hasMagicEnchantment(item)
        end)
    end

    return false
end

local function isLifeTarget(object, globalConfig, modeConfig)
    if globalConfig.includeLivingActors and types.Actor.objectIsInstance(object) and not Player.objectIsInstance(object) then
        if Actor.isDead(object) then
            return false
        end

        local matched = false

        if NPC ~= nil and NPC.objectIsInstance(object) and modeConfig.lifeIncludeNpcs then
            matched = true
        end

        local creatureFlags = getCreatureFamilyFlags(object)
        if modeConfig.lifeIncludeCreatures and creatureFlags.creature then
            matched = true
        end
        if modeConfig.lifeIncludeDaedra and creatureFlags.daedra then
            matched = true
        end
        if modeConfig.lifeIncludeUndead and creatureFlags.undead then
            matched = true
        end
        if modeConfig.lifeIncludeHumanoids and creatureFlags.humanoid then
            matched = true
        end
        if modeConfig.lifeIncludeBeasts and creatureFlags.beast then
            matched = true
        end
        if modeConfig.lifeIncludeEnemies and isHostileActor(object) then
            matched = true
        end

        if matched then
            return true
        end
    end

    if globalConfig.includeFlamesInLife and modeConfig.lifeIncludeFlames then
        return isFlameLike(object)
    end

    return false
end

local function buildModeConfig(mode, getSetting)
    local defaults = constants.DETECTION_MODE_DEFAULTS[mode.id]
    local config = {
        enabled = getSetting('det_' .. mode.id .. '_enabled', defaults.enabled),
        detectLife = getSetting('det_' .. mode.id .. '_detectLife', defaults.detectLife),
        detectTreasure = getSetting('det_' .. mode.id .. '_detectTreasure', defaults.detectTreasure),
        detectMagic = getSetting('det_' .. mode.id .. '_detectMagic', defaults.detectMagic),
        showLabels = getSetting('det_' .. mode.id .. '_showLabels', defaults.showLabels),
    }

    for _, key in ipairs(constants.DETECTION_MODE_TUNING_KEYS) do
        local field = constants.DETECTION_TUNING_FIELDS[key]
        config[key] = clampNumber(getSetting('det_' .. mode.id .. '_' .. key, defaults[key]), field.min, field.max)
    end

    for _, key in ipairs(constants.DETECTION_MODE_FILTER_KEYS or {}) do
        if type(defaults[key]) == 'boolean' then
            config[key] = getSetting('det_' .. mode.id .. '_' .. key, defaults[key])
        end
    end

    if config.maxSize < config.minSize then
        config.maxSize = config.minSize
    end

    return config
end

local function buildGlobalConfig(getSetting)
    return {
        enabled = getSetting('det_enabled', constants.DETECTION_DEFAULTS.enabled),
        showLines = getSetting('det_showLines', constants.DETECTION_DEFAULTS.showLines),
        lineForLife = getSetting('det_lineForLife', constants.DETECTION_DEFAULTS.lineForLife),
        lineForTreasure = getSetting('det_lineForTreasure', constants.DETECTION_DEFAULTS.lineForTreasure),
        lineForMagic = getSetting('det_lineForMagic', constants.DETECTION_DEFAULTS.lineForMagic),
        lineDotCount = math.floor(clampNumber(getSetting('det_lineDotCount', constants.DETECTION_DEFAULTS.lineDotCount), 2, 24)),
        lineTextSize = math.floor(clampNumber(getSetting('det_lineTextSize', constants.DETECTION_DEFAULTS.lineTextSize), 6, 28)),
        lineAlpha = clampNumber(getSetting('det_lineAlpha', constants.DETECTION_DEFAULTS.lineAlpha), 0.05, 1.0),
        lineLifeColorR = clampNumber(getSetting('det_lineLifeColorR', constants.DETECTION_DEFAULTS.lineLifeColorR), 0.0, 1.0),
        lineLifeColorG = clampNumber(getSetting('det_lineLifeColorG', constants.DETECTION_DEFAULTS.lineLifeColorG), 0.0, 1.0),
        lineLifeColorB = clampNumber(getSetting('det_lineLifeColorB', constants.DETECTION_DEFAULTS.lineLifeColorB), 0.0, 1.0),
        lineTreasureColorR = clampNumber(getSetting('det_lineTreasureColorR', constants.DETECTION_DEFAULTS.lineTreasureColorR), 0.0, 1.0),
        lineTreasureColorG = clampNumber(getSetting('det_lineTreasureColorG', constants.DETECTION_DEFAULTS.lineTreasureColorG), 0.0, 1.0),
        lineTreasureColorB = clampNumber(getSetting('det_lineTreasureColorB', constants.DETECTION_DEFAULTS.lineTreasureColorB), 0.0, 1.0),
        lineMagicColorR = clampNumber(getSetting('det_lineMagicColorR', constants.DETECTION_DEFAULTS.lineMagicColorR), 0.0, 1.0),
        lineMagicColorG = clampNumber(getSetting('det_lineMagicColorG', constants.DETECTION_DEFAULTS.lineMagicColorG), 0.0, 1.0),
        lineMagicColorB = clampNumber(getSetting('det_lineMagicColorB', constants.DETECTION_DEFAULTS.lineMagicColorB), 0.0, 1.0),
        maxRange = clampNumber(getSetting('det_maxRange', constants.DETECTION_DEFAULTS.maxRange), 200, 8000),
        maxMarkers = math.floor(clampNumber(getSetting('det_maxMarkers', constants.DETECTION_DEFAULTS.maxMarkers), 1, POOL_LIMIT)),
        updateInterval = clampNumber(getSetting('det_updateInterval', constants.DETECTION_DEFAULTS.updateInterval), 0.05, 1.0),
        includeLivingActors = getSetting('det_includeLivingActors', constants.DETECTION_DEFAULTS.includeLivingActors),
        includeLockedDoors = getSetting('det_includeLockedDoors', constants.DETECTION_DEFAULTS.includeLockedDoors),
        includeLockedContainers = getSetting('det_includeLockedContainers', constants.DETECTION_DEFAULTS.includeLockedContainers),
        includeKeys = getSetting('det_includeKeys', constants.DETECTION_DEFAULTS.includeKeys),
        includeValuables = getSetting('det_includeValuables', constants.DETECTION_DEFAULTS.includeValuables),
        treasureValueThreshold = clampNumber(getSetting('det_treasureValueThreshold', constants.DETECTION_DEFAULTS.treasureValueThreshold), 1, 10000),
        includeContainersWithDetectedContents = getSetting('det_includeContainersWithDetectedContents', constants.DETECTION_DEFAULTS.includeContainersWithDetectedContents),
        includeTreasureContentsInContainers = getSetting('det_includeTreasureContentsInContainers', constants.DETECTION_DEFAULTS.includeTreasureContentsInContainers),
        includeFlamesInLife = getSetting('det_includeFlamesInLife', constants.DETECTION_DEFAULTS.includeFlamesInLife),
        includeIngredientsInMagic = getSetting('det_includeIngredientsInMagic', constants.DETECTION_DEFAULTS.includeIngredientsInMagic),
        includeEnchantedObjects = getSetting('det_includeEnchantedObjects', constants.DETECTION_DEFAULTS.includeEnchantedObjects),
        includeMagicContentsInContainers = getSetting('det_includeMagicContentsInContainers', constants.DETECTION_DEFAULTS.includeMagicContentsInContainers),
        includeActiveMagicActors = getSetting('det_includeActiveMagicActors', constants.DETECTION_DEFAULTS.includeActiveMagicActors),
        forwardOnly = getSetting('det_forwardOnly', constants.DETECTION_DEFAULTS.forwardOnly),
        forwardDotMin = clampNumber(getSetting('det_forwardDotMin', constants.DETECTION_DEFAULTS.forwardDotMin), -0.5, 0.5),
        auraOverallAlpha = clampNumber(getSetting('det_auraOverallAlpha', constants.DETECTION_DEFAULTS.auraOverallAlpha), 0.0, 2.0),
        auraRingEnabled = getSetting('det_auraRingEnabled', constants.DETECTION_DEFAULTS.auraRingEnabled),
        auraRingAlpha = clampNumber(getSetting('det_auraRingAlpha', constants.DETECTION_DEFAULTS.auraRingAlpha), 0.0, 2.0),
        auraRingScale = clampNumber(getSetting('det_auraRingScale', constants.DETECTION_DEFAULTS.auraRingScale), 0.4, 2.0),
        auraCoreAlpha = clampNumber(getSetting('det_auraCoreAlpha', constants.DETECTION_DEFAULTS.auraCoreAlpha), 0.0, 1.5),
        auraCoreScale = clampNumber(getSetting('det_auraCoreScale', constants.DETECTION_DEFAULTS.auraCoreScale), 0.2, 1.2),
        auraFalloff = clampNumber(getSetting('det_auraFalloff', constants.DETECTION_DEFAULTS.auraFalloff), 0.0, 1.0),
        disableMaxSizeClamp = getSetting('det_disableMaxSizeClamp', constants.DETECTION_DEFAULTS.disableMaxSizeClamp),
        edgeIndicatorsEnabled = getSetting('det_edgeIndicatorsEnabled', constants.DETECTION_DEFAULTS.edgeIndicatorsEnabled),
        edgeIndicatorsForOffscreen = getSetting('det_edgeIndicatorsForOffscreen', constants.DETECTION_DEFAULTS.edgeIndicatorsForOffscreen),
        edgeIndicatorsForBehind = getSetting('det_edgeIndicatorsForBehind', constants.DETECTION_DEFAULTS.edgeIndicatorsForBehind),
        edgeInset = clampNumber(getSetting('det_edgeInset', constants.DETECTION_DEFAULTS.edgeInset), 4, 140),
        edgeMarkerMaxSize = clampNumber(getSetting('det_edgeMarkerMaxSize', constants.DETECTION_DEFAULTS.edgeMarkerMaxSize), 16, 240),
    }
end

local function addObjectToSet(set, object)
    if object ~= nil and object ~= self then
        set[object] = true
    end
end

local function gatherCandidateObjects(modeConfig, globalConfig)
    local set = {}

    if modeConfig.detectLife then
        for _, actor in pairs(nearby.actors or {}) do
            addObjectToSet(set, actor)
        end
        if globalConfig.includeFlamesInLife then
            for _, item in pairs(nearby.items or {}) do
                addObjectToSet(set, item)
            end
            for _, activator in pairs(nearby.activators or {}) do
                addObjectToSet(set, activator)
            end
        end
    end

    if modeConfig.detectTreasure then
        for _, door in pairs(nearby.doors or {}) do
            addObjectToSet(set, door)
        end
        for _, container in pairs(nearby.containers or {}) do
            addObjectToSet(set, container)
        end
        for _, item in pairs(nearby.items or {}) do
            addObjectToSet(set, item)
        end
    end

    if modeConfig.detectMagic then
        for _, actor in pairs(nearby.actors or {}) do
            addObjectToSet(set, actor)
        end
        for _, container in pairs(nearby.containers or {}) do
            addObjectToSet(set, container)
        end
        for _, item in pairs(nearby.items or {}) do
            addObjectToSet(set, item)
        end
    end

    return set
end

local function computeOverlaySize(center, halfSize, distance, modeConfig, globalConfig)
    local uiScale = getUiScale()
    local screenCenter = camera.worldToViewportVector(center)
    local rightProbe = camera.worldToViewportVector(center + util.vector3(halfSize.x, 0, 0))
    local upProbe = camera.worldToViewportVector(center + util.vector3(0, 0, halfSize.z))
    screenCenter = util.vector3(screenCenter.x / uiScale, screenCenter.y / uiScale, screenCenter.z)
    rightProbe = util.vector3(rightProbe.x / uiScale, rightProbe.y / uiScale, rightProbe.z)
    upProbe = util.vector3(upProbe.x / uiScale, upProbe.y / uiScale, upProbe.z)

    local width = math.abs(rightProbe.x - screenCenter.x) * 2
    local height = math.abs(upProbe.y - screenCenter.y) * 2
    local baseSize = math.max(width, height)

    if baseSize < 2 then
        local radius = halfSize:length()
        baseSize = (radius / math.max(distance, 1)) * 520
        width = baseSize
        height = baseSize
    end

    local scale = modeConfig.sizeScale * modeConfig.padding
    local minDim = modeConfig.minSize
    local scaledWidth = math.max(width * scale, minDim)
    local scaledHeight = math.max(height * scale, minDim)
    if not globalConfig.disableMaxSizeClamp then
        local maxDim = modeConfig.maxSize
        scaledWidth = math.min(scaledWidth, maxDim)
        scaledHeight = math.min(scaledHeight, maxDim)
    end
    local scaledMax = math.max(scaledWidth, scaledHeight)
    return scaledWidth, scaledHeight, scaledMax, screenCenter
end

local function computeEdgePosition(screenScaled, inset, dirX, dirY)
    local cx = screenScaled.x * 0.5
    local cy = screenScaled.y * 0.5
    local halfW = math.max(1, cx - inset)
    local halfH = math.max(1, cy - inset)

    local dx = dirX
    local dy = dirY
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 0.001 then
        dx = 0
        dy = 1
        len = 1
    end
    dx = dx / len
    dy = dy / len

    local tx = math.abs(dx) > 0.0001 and (halfW / math.abs(dx)) or 1e9
    local ty = math.abs(dy) > 0.0001 and (halfH / math.abs(dy)) or 1e9
    local t = math.min(tx, ty)
    local x = cx + dx * t
    local y = cy + dy * t

    x = clampNumber(x, inset, screenScaled.x - inset)
    y = clampNumber(y, inset, screenScaled.y - inset)
    return x, y
end

local function computeEdgeMarkerSize(modeConfig, globalConfig)
    local size = modeConfig.minSize
    size = clampNumber(size, 2, globalConfig.edgeMarkerMaxSize)
    return size
end

local function computeEdgeInset(modeConfig, globalConfig)
    local markerSize = computeEdgeMarkerSize(modeConfig, globalConfig)
    local minInsetToKeepVisible = markerSize * 0.5
    return math.max(globalConfig.edgeInset, minInsetToKeepVisible)
end

local function computeOnscreenClampedDimensions(width, height, projected, screenScaled, modeConfig)
    local minSize = modeConfig.minSize
    local distToVerticalEdge = math.min(projected.x, screenScaled.x - projected.x)
    local distToHorizontalEdge = math.min(projected.y, screenScaled.y - projected.y)

    local function clampAxis(originalDim, distToEdge)
        if distToEdge <= minSize then
            return minSize
        end

        local maxDimByBorder = distToEdge * 2.0
        local clamped = math.min(originalDim, maxDimByBorder)
        if clamped < minSize then
            clamped = minSize
        end
        return clamped
    end

    local clampedWidth = clampAxis(width, distToVerticalEdge)
    local clampedHeight = clampAxis(height, distToHorizontalEdge)
    local wasClamped = (clampedWidth + 0.01 < width) or (clampedHeight + 0.01 < height)
    return clampedWidth, clampedHeight, wasClamped
end

-- Compute category matches once per object.
local function classifyTargetMatch(object, modeConfig, globalConfig, now)
    local lifeMatch = modeConfig.detectLife and isLifeTarget(object, globalConfig, modeConfig) or false
    local treasureMatch = modeConfig.detectTreasure and isTreasureTarget(object, globalConfig, modeConfig, now) or false
    local magicMatch = modeConfig.detectMagic and isMagicTarget(object, globalConfig, modeConfig, now) or false

    if not lifeMatch and not treasureMatch and not magicMatch then
        return nil
    end

    local label = ''
    if lifeMatch then
        label = label .. 'L'
    end
    if treasureMatch then
        label = label .. 'T'
    end
    if magicMatch then
        label = label .. 'M'
    end

    return {
        label = label,
        life = lifeMatch,
        treasure = treasureMatch,
        magic = magicMatch,
    }
end

local function makeTargetEntry(object, x, y, width, height, alpha, match, distance, edge)
    return {
        object = object,
        x = x,
        y = y,
        size = math.max(width, height),
        width = width,
        height = height,
        alpha = alpha,
        label = match.label,
        life = match.life,
        treasure = match.treasure,
        magic = match.magic,
        distance = distance,
        edge = edge,
    }
end

-- Convert any out-of-view direction into a border position.
local function projectToEdge(projected, screenScaled, modeConfig, globalConfig, toAnchor, cameraRight, cameraUp, cameraRightLen, cameraUpLen, invertDir)
    local dirX = projected.x - screenScaled.x * 0.5
    local dirY = projected.y - screenScaled.y * 0.5
    if invertDir then
        dirX = -dirX
        dirY = -dirY
    end

    if math.abs(dirX) < 0.001 and math.abs(dirY) < 0.001 and cameraRightLen > 0.001 and cameraUpLen > 0.001 then
        dirX = toAnchor:dot(cameraRight) / cameraRightLen
        dirY = toAnchor:dot(cameraUp) / cameraUpLen
    end

    local edgeInset = computeEdgeInset(modeConfig, globalConfig)
    local edgeX, edgeY = computeEdgePosition(screenScaled, edgeInset, dirX, dirY)
    local edgeSize = computeEdgeMarkerSize(modeConfig, globalConfig)
    return edgeX, edgeY, edgeSize
end

local function collectTargets(modeConfig, globalConfig)
    local now = core.getSimulationTime()
    if (now - state.lastScanTime) < globalConfig.updateInterval then
        return state.cachedTargets
    end
    state.lastScanTime = now

    -- Drop stale container cache entries.
    for cacheId, entry in pairs(state.containerCache) do
        if entry == nil or (now - entry.time) > 60 then
            state.containerCache[cacheId] = nil
        end
    end

    local uiScale = getUiScale()
    local screen = ui.screenSize()
    local screenScaled = util.vector2(screen.x / uiScale, screen.y / uiScale)
    local cameraPos = camera.getPosition()
    local cameraForward = camera.viewportToWorldVector(util.vector2(0.5, 0.5))
    local cameraRight = camera.viewportToWorldVector(util.vector2(1.0, 0.5)) - cameraForward
    local cameraUp = camera.viewportToWorldVector(util.vector2(0.5, 1.0)) - cameraForward
    local cameraForwardLen = cameraForward:length()
    local cameraRightLen = cameraRight:length()
    local cameraUpLen = cameraUp:length()
    local result = {}
    local candidates = gatherCandidateObjects(modeConfig, globalConfig)

    for object, _ in pairs(candidates) do
        local _, halfSize = getCenterAndHalfSize(object)
        local anchor = getTargetWorldAnchor(object)
        local toAnchor = anchor - cameraPos
        local toAnchorLen = toAnchor:length()
        local behindDot = 1
        if toAnchorLen > 0.001 and cameraForwardLen > 0.001 then
            behindDot = cameraForward:dot(toAnchor) / (cameraForwardLen * toAnchorLen)
        end
        local isBehindCamera = behindDot < 0.0
        local skipCandidate = globalConfig.forwardOnly and behindDot < globalConfig.forwardDotMin

        local distance = (anchor - self.position):length()
        if distance <= globalConfig.maxRange then
            local match = classifyTargetMatch(object, modeConfig, globalConfig, now)
            if match ~= nil then
                local alpha = lerp(modeConfig.alphaNear, modeConfig.alphaFar, distance / globalConfig.maxRange)
                local width, height, _, projected = computeOverlaySize(anchor, halfSize, distance, modeConfig, globalConfig)
                local centerInsideScreen =
                    projected.z > 0
                    and projected.x >= 0 and projected.x <= screenScaled.x
                    and projected.y >= 0 and projected.y <= screenScaled.y

                -- Force skipped/behind/offscreen targets to border indicators.
                if skipCandidate or isBehindCamera then
                    local edgeX, edgeY, edgeSize = projectToEdge(
                        projected, screenScaled, modeConfig, globalConfig, toAnchor, cameraRight, cameraUp, cameraRightLen, cameraUpLen, true
                    )
                    result[#result + 1] = makeTargetEntry(object, edgeX, edgeY, edgeSize, edgeSize, alpha, match, distance, true)
                elseif centerInsideScreen then
                    local clampedWidth, clampedHeight, wasClamped = computeOnscreenClampedDimensions(width, height, projected, screenScaled, modeConfig)
                    result[#result + 1] = makeTargetEntry(object, projected.x, projected.y, clampedWidth, clampedHeight, alpha, match, distance, wasClamped)
                else
                    local edgeX, edgeY, edgeSize = projectToEdge(
                        projected, screenScaled, modeConfig, globalConfig, toAnchor, cameraRight, cameraUp, cameraRightLen, cameraUpLen, projected.z <= 0
                    )
                    result[#result + 1] = makeTargetEntry(object, edgeX, edgeY, edgeSize, edgeSize, alpha, match, distance, true)
                end
            end
        end
    end

    table.sort(result, function(a, b)
        return a.distance < b.distance
    end)

    state.cachedTargets = result
    return result
end

function M.resetModeDefaults(modeId, getSetting, setSetting)
    local defaults = constants.DETECTION_MODE_DEFAULTS[modeId]
    if defaults == nil then
        return false
    end

    local changed = false
    for key, value in pairs(defaults) do
        if type(value) == 'boolean' then
            local settingKey = 'det_' .. modeId .. '_' .. key
            if getSetting(settingKey, value) ~= value then
                setSetting(settingKey, value)
                changed = true
            end
        end
    end

    for _, fieldKey in ipairs(constants.DETECTION_MODE_TUNING_KEYS) do
        local settingKey = 'det_' .. modeId .. '_' .. fieldKey
        local value = defaults[fieldKey]
        if value ~= nil and getSetting(settingKey, value) ~= value then
            setSetting(settingKey, value)
            changed = true
        end
    end

    setSetting('det_' .. modeId .. '_reset', false)
    return changed
end

local function buildLineColor(target, globalConfig)
    local r = 0
    local g = 0
    local b = 0
    local count = 0

    if target.life and globalConfig.lineForLife then
        r = r + globalConfig.lineLifeColorR
        g = g + globalConfig.lineLifeColorG
        b = b + globalConfig.lineLifeColorB
        count = count + 1
    end

    if target.treasure and globalConfig.lineForTreasure then
        r = r + globalConfig.lineTreasureColorR
        g = g + globalConfig.lineTreasureColorG
        b = b + globalConfig.lineTreasureColorB
        count = count + 1
    end

    if target.magic and globalConfig.lineForMagic then
        r = r + globalConfig.lineMagicColorR
        g = g + globalConfig.lineMagicColorG
        b = b + globalConfig.lineMagicColorB
        count = count + 1
    end

    if count == 0 then
        return nil
    end

    return util.color.rgba(r / count, g / count, b / count, 1)
end

local function drawLines(targets, drawCount, globalConfig)
    if not globalConfig.showLines then
        return 0
    end

    local uiScale = getUiScale()
    local screen = ui.screenSize()
    local center = util.vector2((screen.x / uiScale) * 0.5, (screen.y / uiScale) * 0.5)
    local used = 0

    for i = 1, drawCount do
        local target = targets[i]
        local color = buildLineColor(target, globalConfig)
        if color ~= nil then
            local toTarget = util.vector2(target.x - center.x, target.y - center.y)
            local length = toTarget:length()
            if length > 4 then
                local dotCount = globalConfig.lineDotCount
                for step = 1, dotCount do
                    if used >= LINE_DOT_POOL_LIMIT then
                        return used
                    end
                    local t = step / (dotCount + 1)
                    local dot = state.lineDots[used + 1]
                    dot.layout.props.text = '.'
                    dot.layout.props.textSize = globalConfig.lineTextSize
                    dot.layout.props.textColor = color
                    dot.layout.props.alpha = clampNumber(target.alpha * globalConfig.lineAlpha, 0, 1)
                    dot.layout.props.position = util.vector2(center.x + toTarget.x * t, center.y + toTarget.y * t)
                    used = used + 1
                end
            end
        end
    end

    return used
end

function M.update(activeMode, getSetting, modEnabled, debugLogs)
    createOverlay()

    if not modEnabled or activeMode == nil then
        hideAllMarkers()
        return
    end

    local globalConfig = buildGlobalConfig(getSetting)
    if not globalConfig.enabled then
        hideAllMarkers()
        return
    end

    local modeConfig = buildModeConfig(activeMode, getSetting)
    if not modeConfig.enabled then
        hideAllMarkers()
        return
    end

    if not modeConfig.detectLife and not modeConfig.detectTreasure and not modeConfig.detectMagic then
        hideAllMarkers()
        return
    end

    local targets = collectTargets(modeConfig, globalConfig)
    local drawCount = math.min(#targets, globalConfig.maxMarkers, POOL_LIMIT)
    local usedLineDots = drawLines(targets, drawCount, globalConfig)

    local now = core.getSimulationTime()
    if debugLogs and (now - state.lastDebugTime > 2.0) then
        state.lastDebugTime = now
        local sample = targets[1]
        local sampleText = 'none'
        local uiScale = getUiScale()
        local hudLayerSize = 'unknown'
        local hudLayerIndex = ui.layers.indexOf('HUD')
        if hudLayerIndex ~= nil and ui.layers[hudLayerIndex] ~= nil and ui.layers[hudLayerIndex].size ~= nil then
            local size = ui.layers[hudLayerIndex].size
            hudLayerSize = string.format('%.1fx%.1f', size.x or -1, size.y or -1)
        end
        if sample ~= nil then
            sampleText = string.format('x=%.1f y=%.1f w=%.1f h=%.1f size=%.1f alpha=%.2f label=%s',
                sample.x, sample.y, sample.width or -1, sample.height or -1, sample.size, sample.alpha, sample.label)
        end
        local debugMsg = string.format('[MultiVision] Detection mode=%s targets=%d draw=%d lines=%d backend=%s layer=%s',
            tostring(activeMode.id), #targets, drawCount, usedLineDots,
            'Internal',
            tostring(state.overlayLayer))
        print(debugMsg)
        print('[MultiVision] Detection sample ' .. sampleText)
        print(string.format('[MultiVision] Detection uiScale=%.3f hudLayerSize=%s', uiScale, hudLayerSize))
    end
    local color = util.color.rgba(modeConfig.colorR, modeConfig.colorG, modeConfig.colorB, 1)
    local falloff = globalConfig.auraFalloff
    local ringWeight = lerp(0.15, 1.0, falloff)
    local coreWeight = lerp(1.35, 0.35, falloff)
    local ringAlphaMul = 0
    if globalConfig.auraRingEnabled then
        ringAlphaMul = globalConfig.auraOverallAlpha * globalConfig.auraRingAlpha * ringWeight
    end
    local coreAlphaMul = globalConfig.auraOverallAlpha * globalConfig.auraCoreAlpha * coreWeight

    for i = 1, drawCount do
        local marker = state.markers[i]
        local label = state.labels[i]
        local aura = state.auras[i]
        local target = targets[i]
        local ringW = (target.width or target.size) * globalConfig.auraRingScale
        local ringH = (target.height or target.size) * globalConfig.auraRingScale
        local coreW = (target.width or target.size) * globalConfig.auraCoreScale
        local coreH = (target.height or target.size) * globalConfig.auraCoreScale

        marker.layout.props.resource = getTexture(AURA_TEXTURE)
        marker.layout.props.color = color
        marker.layout.props.alpha = clampNumber(target.alpha * ringAlphaMul, 0, 1)
        marker.layout.props.position = util.vector2(target.x, target.y)
        marker.layout.props.size = util.vector2(ringW, ringH)

        aura.layout.props.resource = getTexture(AURA_CORE_TEXTURE)
        aura.layout.props.color = color
        aura.layout.props.alpha = clampNumber(target.alpha * coreAlphaMul, 0, 1)
        aura.layout.props.position = util.vector2(target.x, target.y)
        aura.layout.props.size = util.vector2(coreW, coreH)

        if modeConfig.showLabels and target.label ~= '' then
            label.layout.props.text = target.label
            label.layout.props.alpha = clampNumber(target.alpha * 0.9, 0, 1)
            label.layout.props.position = util.vector2(target.x, target.y + (target.height or target.size) * 0.55)
            label.layout.props.textColor = color
        else
            label.layout.props.alpha = 0
            label.layout.props.position = util.vector2(-9999, -9999)
        end
    end

    for i = drawCount + 1, POOL_LIMIT do
        local marker = state.markers[i]
        local label = state.labels[i]
        local aura = state.auras[i]
        marker.layout.props.alpha = 0
        aura.layout.props.alpha = 0
        label.layout.props.alpha = 0
        marker.layout.props.position = util.vector2(-9999, -9999)
        aura.layout.props.position = util.vector2(-9999, -9999)
        label.layout.props.position = util.vector2(-9999, -9999)
    end

    for i = usedLineDots + 1, LINE_DOT_POOL_LIMIT do
        local lineDot = state.lineDots[i]
        lineDot.layout.props.alpha = 0
        lineDot.layout.props.position = util.vector2(-9999, -9999)
    end

    for i = 1, POOL_LIMIT do
        state.markers[i]:update()
        state.auras[i]:update()
        state.labels[i]:update()
    end
    for i = 1, LINE_DOT_POOL_LIMIT do
        state.lineDots[i]:update()
    end
end

return M
