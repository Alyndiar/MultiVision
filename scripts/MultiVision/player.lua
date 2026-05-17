local async = require('openmw.async')
local core = require('openmw.core')
local input = require('openmw.input')
local postprocessing = require('openmw.postprocessing')
local self = require('openmw.self')
local storage = require('openmw.storage')
local types = require('openmw.types')
local ui = require('openmw.ui')
local vfs = require('openmw.vfs')
local iui = require('openmw.interfaces').UI

local constants = require('scripts.MultiVision.constants')
local detection = require('scripts.MultiVision.detection')

local L = core.l10n(constants.MOD_NAME)

local Actor = types.Actor
local Item = types.Item

local sections = {
    general = storage.playerSection(constants.SETTINGS_GROUP_KEY .. '_General'),
    methods = storage.playerSection(constants.SETTINGS_GROUP_KEY .. '_Methods'),
    hotkeys = storage.playerSection(constants.SETTINGS_GROUP_KEY .. '_Hotkeys'),
    spells = storage.playerSection(constants.SETTINGS_GROUP_KEY .. '_Spells'),
    rings = storage.playerSection(constants.SETTINGS_GROUP_KEY .. '_Rings'),
    tuning = storage.playerSection(constants.SETTINGS_GROUP_KEY .. '_VisionTuning'),
    detection = storage.playerSection(constants.SETTINGS_GROUP_KEY .. '_Detection'),
    detectionAdvanced = storage.playerSection(constants.SETTINGS_GROUP_KEY .. '_DetectionAdvanced'),
}

local shader = nil
local shaderPath = 'shaders/' .. constants.SHADER_NAME .. '.omwfx'

local state = {
    selectedModeIndex = 1,
    keyActive = false,
    ringRecordIds = {},
    masterRingRecordId = nil,
    processedActiveSpellIds = {},
    seenMasterActiveSpellIds = {},
    nextSyncTime = 0,
    nextRecordRequestTime = 0,
    configHash = '',
    appliedShaderMode = nil,
    lastDetectionDiagTime = -10,
}

local function getSetting(key, fallback)
    for _, section in pairs(sections) do
        local value = section:get(key)
        if value ~= nil then
            return value
        end
    end
    return fallback
end

local function isEnabled()
    return getSetting('modEnabled', constants.DEFAULTS.modEnabled)
end

local function debugEnabled()
    return getSetting('debugMessages', constants.DEFAULTS.debugMessages)
end

local function msg(text, force)
    if force or debugEnabled() then
        ui.showMessage(text)
    end
end

local function getSelectedMode()
    local mode = constants.MODES[state.selectedModeIndex]
    if mode == nil then
        state.selectedModeIndex = 1
        return constants.MODES[1]
    end
    return mode
end

local function getModeByEffect(effectId)
    for _, mode in ipairs(constants.MODES) do
        if mode.effectId == effectId then
            return mode
        end
    end
    return nil
end

local function getModeBySourceId(sourceId)
    if sourceId == nil then
        return nil
    end
    for _, mode in ipairs(constants.MODES) do
        if sourceId == mode.spellId or sourceId == mode.ringEnchantId then
            return mode
        end
    end
    return nil
end

local function isModeEnabledForCycle(mode)
    local spellEnabled = getSetting('spell_' .. mode.id .. '_enabled', true)
    local ringEnabled = getSetting('ring_' .. mode.id .. '_enabled', true)
    return spellEnabled or ringEnabled
end

local function isModeEnabledForHotkey(mode)
    if not getSetting('hotkeyMethodEnabled', constants.DEFAULTS.hotkeyMethodEnabled) then
        return false
    end
    return isModeEnabledForCycle(mode)
end

local function isModeEnabledForSpells(mode)
    if not getSetting('spellMethodEnabled', constants.DEFAULTS.spellMethodEnabled) then
        return false
    end
    return getSetting('spell_' .. mode.id .. '_enabled', true)
end

local function isModeEnabledForRings(mode)
    if not getSetting('ringMethodEnabled', constants.DEFAULTS.ringMethodEnabled) then
        return false
    end
    return getSetting('ring_' .. mode.id .. '_enabled', true)
end

local function findInventoryObjectByRecord(recordId)
    local inventory = Actor.inventory(self)
    for _, item in ipairs(inventory:getAll()) do
        if item.recordId == recordId then
            return item
        end
    end
    return nil
end

local function hasInventoryObject(recordId)
    if recordId == nil then
        return false
    end
    return findInventoryObjectByRecord(recordId) ~= nil
end

local function getMagickaCurrent()
    return Actor.stats.dynamic.magicka(self).current
end

local function setMagickaCurrent(value)
    local magicka = Actor.stats.dynamic.magicka(self)
    if value < 0 then
        value = 0
    end
    magicka.current = value
end

local function spendMagicka(amount)
    if amount <= 0 then
        return true
    end
    local current = getMagickaCurrent()
    if current < amount then
        return false
    end
    setMagickaCurrent(current - amount)
    return true
end

local function ensureShader()
    if shader ~= nil then
        return
    end
    if not vfs.fileExists(shaderPath) then
        msg('[MultiVision] Shader file missing: ' .. shaderPath, true)
        return
    end
    shader = postprocessing.load(constants.SHADER_NAME)
end

local function disableShader()
    if shader and shader:isEnabled() then
        shader:disable()
    end
    state.appliedShaderMode = nil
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

local function getModeTuningValue(mode, fieldKey)
    local defaultValue = mode.defaultTuning[fieldKey]
    local field = constants.TUNING_FIELDS[fieldKey]
    if defaultValue == nil or field == nil then
        return nil
    end

    local key = 'tune_' .. mode.id .. '_' .. fieldKey
    local value = getSetting(key, defaultValue)
    return clampNumber(value, field.min, field.max)
end

local function applyModeTuning(mode)
    if shader == nil then
        return
    end

    local function setFloat(uniform, value)
        if value ~= nil then
            shader:setFloat(uniform, value)
        end
    end

    setFloat('u_brightness', getModeTuningValue(mode, 'brightness'))
    setFloat('u_saturation', getModeTuningValue(mode, 'saturation'))
    setFloat('u_midtone', getModeTuningValue(mode, 'midtone'))
    setFloat('u_shadow', getModeTuningValue(mode, 'shadow'))
    setFloat('u_tintR', getModeTuningValue(mode, 'tintR'))
    setFloat('u_tintG', getModeTuningValue(mode, 'tintG'))
    setFloat('u_tintB', getModeTuningValue(mode, 'tintB'))
    setFloat('u_tintStrength', getModeTuningValue(mode, 'tintStrength'))
    setFloat('u_daylightFade', getModeTuningValue(mode, 'daylightFade'))
    setFloat('u_thermalGamma', getModeTuningValue(mode, 'thermalGamma'))
    setFloat('u_thermalIntensity', getModeTuningValue(mode, 'thermalIntensity'))
    setFloat('u_xrayEdgeScale', getModeTuningValue(mode, 'xrayEdgeScale'))
    setFloat('u_xrayArchitecture', getModeTuningValue(mode, 'xrayArchitecture'))
    setFloat('u_xrayGhost', getModeTuningValue(mode, 'xrayGhost'))
    setFloat('u_arcaneBlur', getModeTuningValue(mode, 'arcaneBlur'))
    setFloat('u_arcaneGlowThreshold', getModeTuningValue(mode, 'arcaneGlowThreshold'))
    setFloat('u_arcaneGlowStrength', getModeTuningValue(mode, 'arcaneGlowStrength'))
    setFloat('u_arcanePulseSpeed', getModeTuningValue(mode, 'arcanePulseSpeed'))
end

local function applyShaderMode(mode)
    ensureShader()
    if shader == nil then
        return
    end

    if mode == nil then
        disableShader()
        return
    end

    local modeIndex = constants.MODE_INDEX[mode.id]
    if modeIndex == nil then
        disableShader()
        return
    end

    if not shader:isEnabled() then
        shader:enable()
    end

    if state.appliedShaderMode ~= modeIndex then
        shader:setFloat('u_mode', modeIndex)
        state.appliedShaderMode = modeIndex
    end

    applyModeTuning(mode)
end

local function modeSpellKey(mode, suffix)
    return 'spell_' .. mode.id .. '_' .. suffix
end

local function modeRingKey(mode, suffix)
    return 'ring_' .. mode.id .. '_' .. suffix
end

local function resetModeTuningDefaults(mode)
    local modeTuningKeys = constants.MODE_TUNING_KEYS[mode.id] or {}
    for _, fieldKey in ipairs(modeTuningKeys) do
        local defaultValue = mode.defaultTuning[fieldKey]
        if defaultValue ~= nil then
            sections.tuning:set('tune_' .. mode.id .. '_' .. fieldKey, defaultValue)
        end
    end
    sections.tuning:set('tune_' .. mode.id .. '_reset', false)
    msg(L('TuneResetAppliedMessage', { mode = mode.label }), true)
end

local function applyRequestedTuningResets()
    local changed = false
    for _, mode in ipairs(constants.MODES) do
        if getSetting('tune_' .. mode.id .. '_reset', false) then
            resetModeTuningDefaults(mode)
            changed = true
        end
    end
    return changed
end

local function applyRequestedDetectionResets()
    local changed = false
    for _, mode in ipairs(constants.MODES) do
        local resetKey = 'det_' .. mode.id .. '_reset'
        if getSetting(resetKey, false) then
            local didReset = detection.resetModeDefaults(
                mode.id,
                getSetting,
                function(key, value)
                    sections.detection:set(key, value)
                end
            )
            if didReset then
                msg(L('DetectionResetAppliedMessage', { mode = mode.label }), true)
            end
            changed = true
        end
    end
    return changed
end

local function spellKnown(spellId)
    local spells = Actor.spells(self)
    return spells[spellId] ~= nil
end

local function grantSpell(spellId)
    if spellKnown(spellId) then
        return
    end
    Actor.spells(self):add(spellId)
end

local function setRingCharge(recordId, chargeValue)
    if recordId == nil then
        return
    end

    for _, item in ipairs(Actor.inventory(self):getAll()) do
        if item.recordId == recordId then
            local data = Item.itemData(item)
            if data.enchantmentCharge == nil or data.enchantmentCharge > chargeValue then
                data.enchantmentCharge = chargeValue
            end
        end
    end
end

local function giveItem(recordId, count)
    if recordId == nil then
        return
    end
    core.sendGlobalEvent('MV_GrantItemToPlayer', {
        player = self,
        recordId = recordId,
        count = count or 1,
    })
end

local function hasRingRecordData()
    return state.masterRingRecordId ~= nil and next(state.ringRecordIds) ~= nil
end

local function syncAccessAndOwnership()
    if not isEnabled() then
        return
    end

    if not hasRingRecordData() then
        return
    end

    for _, mode in ipairs(constants.MODES) do
        if isModeEnabledForSpells(mode) and getSetting(modeSpellKey(mode, 'grant'), false) then
            grantSpell(mode.spellId)
        end

        if isModeEnabledForRings(mode) then
            local ringRecordId = state.ringRecordIds[mode.id]
            if getSetting(modeRingKey(mode, 'grant'), false) and not hasInventoryObject(ringRecordId) then
                giveItem(ringRecordId, 1)
            end

            setRingCharge(ringRecordId, getSetting(modeRingKey(mode, 'charge'), mode.defaultRingCharge))
        end
    end

    if getSetting('ringMasterEnabled', constants.DEFAULTS.ringMasterEnabled)
        and getSetting('ringMethodEnabled', constants.DEFAULTS.ringMethodEnabled)
    then
        if getSetting('ringMasterGrant', constants.DEFAULTS.ringMasterGrant)
            and not hasInventoryObject(state.masterRingRecordId)
        then
            giveItem(state.masterRingRecordId, 1)
        end

        setRingCharge(state.masterRingRecordId, getSetting('ringMasterCharge', constants.MASTER_RING.defaultCharge))
    end
end

local function cycleMode(showMessage)
    local count = #constants.MODES
    local start = state.selectedModeIndex

    for step = 1, count do
        local nextIndex = ((start - 1 + step) % count) + 1
        local mode = constants.MODES[nextIndex]
        if isModeEnabledForCycle(mode) then
            state.selectedModeIndex = nextIndex
            if showMessage then
                msg(L('SelectedModeMessage', { mode = mode.label }), true)
            end
            return mode
        end
    end

    return getSelectedMode()
end

local function canUseHotkey()
    if not isEnabled() then
        return false
    end
    if not getSetting('hotkeyMethodEnabled', constants.DEFAULTS.hotkeyMethodEnabled) then
        return false
    end

    if core.isWorldPaused() then
        return false
    end

    if iui.getMode() ~= nil then
        return false
    end

    if getSetting('hotkeyActivateOnlyWhenWeaponDown', constants.DEFAULTS.hotkeyActivateOnlyWhenWeaponDown) then
        local stance = self.type.stance(self)
        if stance ~= self.type.STANCE.Nothing then
            return false
        end
    end

    return true
end

local function onActivateHotkey(pressed)
    if not pressed then
        return
    end

    if not canUseHotkey() then
        return
    end

    state.keyActive = not state.keyActive
    local selected = getSelectedMode()

    if state.keyActive then
        msg(L('HotkeyActivateMessage', { mode = selected.label }), true)
    else
        msg(L('HotkeyDeactivateMessage'), true)
    end
end

local function onCycleHotkey(pressed)
    if not pressed then
        return
    end

    if not isEnabled() or not getSetting('hotkeyMethodEnabled', constants.DEFAULTS.hotkeyMethodEnabled) then
        return
    end

    if core.isWorldPaused() or iui.getMode() ~= nil then
        return
    end

    local mode = cycleMode(true)
    if state.keyActive then
        applyShaderMode(mode)
    end
end

local function getConfigHash()
    local chunks = {
        tostring(getSetting('modEnabled', constants.DEFAULTS.modEnabled)),
        tostring(getSetting('spellMethodEnabled', constants.DEFAULTS.spellMethodEnabled)),
        tostring(getSetting('ringMethodEnabled', constants.DEFAULTS.ringMethodEnabled)),
        tostring(getSetting('hotkeyMethodEnabled', constants.DEFAULTS.hotkeyMethodEnabled)),
        tostring(state.selectedModeIndex),
        tostring(getSetting('det_enabled', constants.DETECTION_DEFAULTS.enabled)),
        tostring(getSetting('det_maxRange', constants.DETECTION_DEFAULTS.maxRange)),
        tostring(getSetting('det_maxMarkers', constants.DETECTION_DEFAULTS.maxMarkers)),
        tostring(getSetting('det_updateInterval', constants.DETECTION_DEFAULTS.updateInterval)),
        tostring(getSetting('det_includeLockedDoors', constants.DETECTION_DEFAULTS.includeLockedDoors)),
        tostring(getSetting('det_includeLockedContainers', constants.DETECTION_DEFAULTS.includeLockedContainers)),
        tostring(getSetting('det_includeKeys', constants.DETECTION_DEFAULTS.includeKeys)),
        tostring(getSetting('det_includeValuables', constants.DETECTION_DEFAULTS.includeValuables)),
        tostring(getSetting('det_treasureValueThreshold', constants.DETECTION_DEFAULTS.treasureValueThreshold)),
        tostring(getSetting('det_includeContainersWithDetectedContents', constants.DETECTION_DEFAULTS.includeContainersWithDetectedContents)),
        tostring(getSetting('det_includeFlamesInLife', constants.DETECTION_DEFAULTS.includeFlamesInLife)),
        tostring(getSetting('det_includeIngredientsInMagic', constants.DETECTION_DEFAULTS.includeIngredientsInMagic)),
        tostring(getSetting('det_includeActiveMagicActors', constants.DETECTION_DEFAULTS.includeActiveMagicActors)),
        tostring(getSetting('det_forwardOnly', constants.DETECTION_DEFAULTS.forwardOnly)),
        tostring(getSetting('det_forwardDotMin', constants.DETECTION_DEFAULTS.forwardDotMin)),
        tostring(getSetting('det_auraOverallAlpha', constants.DETECTION_DEFAULTS.auraOverallAlpha)),
        tostring(getSetting('det_auraRingEnabled', constants.DETECTION_DEFAULTS.auraRingEnabled)),
        tostring(getSetting('det_auraRingAlpha', constants.DETECTION_DEFAULTS.auraRingAlpha)),
        tostring(getSetting('det_auraRingScale', constants.DETECTION_DEFAULTS.auraRingScale)),
        tostring(getSetting('det_auraCoreAlpha', constants.DETECTION_DEFAULTS.auraCoreAlpha)),
        tostring(getSetting('det_auraCoreScale', constants.DETECTION_DEFAULTS.auraCoreScale)),
    }

    for _, mode in ipairs(constants.MODES) do
        chunks[#chunks + 1] = tostring(getSetting(modeSpellKey(mode, 'enabled'), true))
        chunks[#chunks + 1] = tostring(getSetting(modeSpellKey(mode, 'grant'), false))
        chunks[#chunks + 1] = tostring(getSetting(modeSpellKey(mode, 'purchaseEnabled'), true))
        chunks[#chunks + 1] = tostring(getSetting(modeSpellKey(mode, 'purchaseCost'), mode.defaultSpellPurchaseCost))
        chunks[#chunks + 1] = tostring(getSetting(modeSpellKey(mode, 'magickaCost'), mode.defaultSpellMagickaCost))
        chunks[#chunks + 1] = tostring(getSetting(modeRingKey(mode, 'enabled'), true))
        chunks[#chunks + 1] = tostring(getSetting(modeRingKey(mode, 'grant'), false))
        chunks[#chunks + 1] = tostring(getSetting(modeRingKey(mode, 'purchaseEnabled'), true))
        chunks[#chunks + 1] = tostring(getSetting(modeRingKey(mode, 'purchaseCost'), mode.defaultRingPurchaseCost))
        chunks[#chunks + 1] = tostring(getSetting(modeRingKey(mode, 'charge'), mode.defaultRingCharge))

        local modeTuningKeys = constants.MODE_TUNING_KEYS[mode.id] or {}
        for _, fieldKey in ipairs(modeTuningKeys) do
            chunks[#chunks + 1] = tostring(getModeTuningValue(mode, fieldKey))
        end

        local modeDetectionDefaults = constants.DETECTION_MODE_DEFAULTS[mode.id]
        if modeDetectionDefaults ~= nil then
            chunks[#chunks + 1] = tostring(getSetting('det_' .. mode.id .. '_enabled', modeDetectionDefaults.enabled))
            chunks[#chunks + 1] = tostring(getSetting('det_' .. mode.id .. '_detectLife', modeDetectionDefaults.detectLife))
            chunks[#chunks + 1] = tostring(getSetting('det_' .. mode.id .. '_detectTreasure', modeDetectionDefaults.detectTreasure))
            chunks[#chunks + 1] = tostring(getSetting('det_' .. mode.id .. '_detectMagic', modeDetectionDefaults.detectMagic))
            chunks[#chunks + 1] = tostring(getSetting('det_' .. mode.id .. '_showLabels', modeDetectionDefaults.showLabels))
            for _, fieldKey in ipairs(constants.DETECTION_MODE_FILTER_KEYS or {}) do
                if type(modeDetectionDefaults[fieldKey]) == 'boolean' then
                    chunks[#chunks + 1] = tostring(getSetting('det_' .. mode.id .. '_' .. fieldKey, modeDetectionDefaults[fieldKey]))
                end
            end
            for _, fieldKey in ipairs(constants.DETECTION_MODE_TUNING_KEYS) do
                chunks[#chunks + 1] = tostring(getSetting('det_' .. mode.id .. '_' .. fieldKey, modeDetectionDefaults[fieldKey]))
            end
        end
    end

    chunks[#chunks + 1] = tostring(getSetting('ringMasterEnabled', constants.DEFAULTS.ringMasterEnabled))
    chunks[#chunks + 1] = tostring(getSetting('ringMasterGrant', constants.DEFAULTS.ringMasterGrant))
    chunks[#chunks + 1] = tostring(getSetting('ringMasterPurchaseEnabled', constants.DEFAULTS.ringMasterPurchaseEnabled))
    chunks[#chunks + 1] = tostring(getSetting('ringMasterPurchaseCost', constants.DEFAULTS.ringMasterPurchaseCost))
    chunks[#chunks + 1] = tostring(getSetting('ringMasterCharge', constants.DEFAULTS.ringMasterCharge))

    return table.concat(chunks, '|')
end

local function buildSettingsPacket()
    local settings = {
        modEnabled = getSetting('modEnabled', constants.DEFAULTS.modEnabled),
        spellMethodEnabled = getSetting('spellMethodEnabled', constants.DEFAULTS.spellMethodEnabled),
        ringMethodEnabled = getSetting('ringMethodEnabled', constants.DEFAULTS.ringMethodEnabled),
        ringMasterEnabled = getSetting('ringMasterEnabled', constants.DEFAULTS.ringMasterEnabled),
        ringMasterPurchaseEnabled = getSetting('ringMasterPurchaseEnabled', constants.DEFAULTS.ringMasterPurchaseEnabled),
        ringMasterCharge = getSetting('ringMasterCharge', constants.DEFAULTS.ringMasterCharge),
        ringMasterPurchaseCost = getSetting('ringMasterPurchaseCost', constants.DEFAULTS.ringMasterPurchaseCost),
    }

    for _, mode in ipairs(constants.MODES) do
        settings[modeSpellKey(mode, 'enabled')] = getSetting(modeSpellKey(mode, 'enabled'), true)
        settings[modeSpellKey(mode, 'purchaseEnabled')] = getSetting(modeSpellKey(mode, 'purchaseEnabled'), true)
        settings[modeRingKey(mode, 'enabled')] = getSetting(modeRingKey(mode, 'enabled'), true)
        settings[modeRingKey(mode, 'purchaseEnabled')] = getSetting(modeRingKey(mode, 'purchaseEnabled'), true)
        settings[modeRingKey(mode, 'charge')] = getSetting(modeRingKey(mode, 'charge'), mode.defaultRingCharge)
        settings[modeRingKey(mode, 'purchaseCost')] = getSetting(modeRingKey(mode, 'purchaseCost'), mode.defaultRingPurchaseCost)
    end

    return settings
end

local function syncSettingsToGlobal()
    core.sendGlobalEvent('MV_SyncSettings', {
        settings = buildSettingsPacket(),
    })
end

local function requestRecordSync()
    core.sendGlobalEvent('MV_RequestRecords', {})
end

local function chargeConfiguredMagickaForSpell(mode, activeSpell)
    if activeSpell.item ~= nil then
        return
    end

    if activeSpell.id ~= mode.spellId then
        return
    end

    if state.processedActiveSpellIds[activeSpell.activeSpellId] then
        return
    end

    state.processedActiveSpellIds[activeSpell.activeSpellId] = true

    local configuredCost = getSetting(modeSpellKey(mode, 'magickaCost'), mode.defaultSpellMagickaCost)
    if configuredCost <= 0 then
        return
    end

    local charged = spendMagicka(configuredCost)
    if not charged then
        msg(L('LowMagickaWarning', { mode = mode.label, cost = configuredCost }), true)
    end
end

local function cleanupTrackedActiveSpells(activeSpells)
    local activeIds = {}
    for _, activeSpell in pairs(activeSpells) do
        activeIds[activeSpell.activeSpellId] = true
    end

    for trackedId, _ in pairs(state.processedActiveSpellIds) do
        if not activeIds[trackedId] then
            state.processedActiveSpellIds[trackedId] = nil
        end
    end

    for trackedId, _ in pairs(state.seenMasterActiveSpellIds) do
        if not activeIds[trackedId] then
            state.seenMasterActiveSpellIds[trackedId] = nil
        end
    end
end

local function resolveVisualModeFromActiveSpells()
    local activeSpells = Actor.activeSpells(self)
    local activeMode = nil

    for _, activeSpell in pairs(activeSpells) do
        local modeFromSource = getModeBySourceId(activeSpell.id)
        if modeFromSource ~= nil then
            chargeConfiguredMagickaForSpell(modeFromSource, activeSpell)
            if activeMode == nil then
                activeMode = modeFromSource
            end
        end

        for _, effect in ipairs(activeSpell.effects) do
            if effect.id == constants.MASTER_RING.effectId then
                if not state.seenMasterActiveSpellIds[activeSpell.activeSpellId] then
                    state.seenMasterActiveSpellIds[activeSpell.activeSpellId] = true
                    activeMode = cycleMode(false)
                    msg(L('MasterRingCycleMessage', { mode = activeMode.label }), true)
                end
            else
                local mode = getModeByEffect(effect.id)
                if mode then
                    chargeConfiguredMagickaForSpell(mode, activeSpell)
                    if activeMode == nil then
                        activeMode = mode
                    end
                end
            end
        end
    end

    cleanupTrackedActiveSpells(activeSpells)

    return activeMode
end

local function setDefaultBindings()
    local bindingSection = storage.playerSection('OMWInputBindings')

    bindingSection:set(constants.ACTION_KEYS.activateBindingDefault, {
        device = 'keyboard',
        key = constants.ACTION_KEYS.activate,
        button = input.KEY.N,
        type = 'action',
    })

    bindingSection:set(constants.ACTION_KEYS.cycleBindingDefault, {
        device = 'keyboard',
        key = constants.ACTION_KEYS.cycle,
        button = input.KEY.Period,
        type = 'action',
    })
end

local function updateVision()
    if not isEnabled() then
        state.keyActive = false
        disableShader()
        return nil
    end

    local activeMode = resolveVisualModeFromActiveSpells()
    if activeMode then
        applyShaderMode(activeMode)
        return activeMode
    end

    if state.keyActive then
        local selected = getSelectedMode()
        if isModeEnabledForHotkey(selected) then
            applyShaderMode(selected)
            return selected
        end
    end

    disableShader()
    return nil
end

local activateHandler = async:callback(onActivateHotkey)
local cycleHandler = async:callback(onCycleHotkey)

local function onSyncRecords(data)
    if not data then
        return
    end

    if data.ringRecordIds then
        state.ringRecordIds = data.ringRecordIds
    end
    if data.masterRingRecordId then
        state.masterRingRecordId = data.masterRingRecordId
    end

    syncAccessAndOwnership()
end

local function onInit()
    if detection.resetOverlay ~= nil then
        detection.resetOverlay()
    end

    ensureShader()
    setDefaultBindings()

    input.registerActionHandler(constants.ACTION_KEYS.activate, activateHandler)
    input.registerActionHandler(constants.ACTION_KEYS.cycle, cycleHandler)

    syncSettingsToGlobal()
    requestRecordSync()

    syncAccessAndOwnership()
    state.configHash = getConfigHash()

    msg(L('InitMessage'), true)
end

local function onLoad(data)
    if detection.resetOverlay ~= nil then
        detection.resetOverlay()
    end

    if data then
        state.selectedModeIndex = data.selectedModeIndex or state.selectedModeIndex
        state.keyActive = false
    end

    onInit()
end

local function onSave()
    return {
        selectedModeIndex = state.selectedModeIndex,
    }
end

local function onUpdate()
    local now = core.getSimulationTime()

    applyRequestedTuningResets()
    applyRequestedDetectionResets()
    local hash = getConfigHash()
    if hash ~= state.configHash then
        state.configHash = hash
        syncSettingsToGlobal()
        syncAccessAndOwnership()
    end

    if now >= state.nextRecordRequestTime and not hasRingRecordData() then
        requestRecordSync()
        state.nextRecordRequestTime = now + 2
    end

    if now >= state.nextSyncTime then
        syncAccessAndOwnership()
        state.nextSyncTime = now + 2
    end

    local activeMode = updateVision()
    local detectionAllowed = isEnabled() and not core.isWorldPaused()

    if debugEnabled() and (now - state.lastDetectionDiagTime) > 2.0 then
        state.lastDetectionDiagTime = now
        local uiMode = iui.getMode()
        print(string.format(
            '[MultiVision] diag enabled=%s activeMode=%s keyActive=%s paused=%s uiMode=%s detEnabled=%s',
            tostring(isEnabled()),
            tostring(activeMode and activeMode.id or 'nil'),
            tostring(state.keyActive),
            tostring(core.isWorldPaused()),
            tostring(uiMode),
            tostring(getSetting('det_enabled', constants.DETECTION_DEFAULTS.enabled))
        ))
    end

    detection.update(activeMode, getSetting, detectionAllowed, debugEnabled())
end

return {
    engineHandlers = {
        onInit = onInit,
        onLoad = onLoad,
        onSave = onSave,
        onUpdate = onUpdate,
    },
    eventHandlers = {
        MV_SyncRecords = onSyncRecords,
    },
}
