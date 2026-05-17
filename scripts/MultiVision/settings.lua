local core = require('openmw.core')
local input = require('openmw.input')
local I = require('openmw.interfaces')

local constants = require('scripts.MultiVision.constants')

local L = core.l10n(constants.MOD_NAME)

input.registerAction({
    key = constants.ACTION_KEYS.activate,
    type = input.ACTION_TYPE.Boolean,
    l10n = constants.MOD_NAME,
    name = 'ActivateActionName',
    description = 'ActivateActionDescription',
    defaultValue = false,
})

input.registerAction({
    key = constants.ACTION_KEYS.cycle,
    type = input.ACTION_TYPE.Boolean,
    l10n = constants.MOD_NAME,
    name = 'CycleActionName',
    description = 'CycleActionDescription',
    defaultValue = false,
})

I.Settings.registerPage({
    key = constants.PAGE_KEYS.modes,
    l10n = constants.MOD_NAME,
    name = 'SettingsPageModesName',
    description = 'SettingsPageModesDescription',
})

I.Settings.registerPage({
    key = constants.PAGE_KEYS.detections,
    l10n = constants.MOD_NAME,
    name = 'SettingsPageDetectionsName',
    description = 'SettingsPageDetectionsDescription',
})

I.Settings.registerPage({
    key = constants.PAGE_KEYS.advanced,
    l10n = constants.MOD_NAME,
    name = 'SettingsPageAdvancedName',
    description = 'SettingsPageAdvancedDescription',
})

local function numberSetting(key, name, description, defaultValue, minValue, maxValue)
    return {
        key = key,
        renderer = 'number',
        name = name,
        description = description,
        default = defaultValue,
        argument = {
            min = minValue,
            max = maxValue,
        },
    }
end

local function checkboxSetting(key, name, description, defaultValue)
    return {
        key = key,
        renderer = 'checkbox',
        name = name,
        description = description,
        default = defaultValue,
    }
end

local generalSettings = {
    checkboxSetting('modEnabled', 'ModEnabledName', 'ModEnabledDescription', constants.DEFAULTS.modEnabled),
    checkboxSetting('debugMessages', 'DebugName', 'DebugDescription', constants.DEFAULTS.debugMessages),
}

local methodSettings = {
    checkboxSetting('spellMethodEnabled', 'SpellMethodName', 'SpellMethodDescription', constants.DEFAULTS.spellMethodEnabled),
    checkboxSetting('ringMethodEnabled', 'RingMethodName', 'RingMethodDescription', constants.DEFAULTS.ringMethodEnabled),
    checkboxSetting('hotkeyMethodEnabled', 'HotkeyMethodName', 'HotkeyMethodDescription', constants.DEFAULTS.hotkeyMethodEnabled),
    checkboxSetting('hotkeyActivateOnlyWhenWeaponDown', 'HotkeySafetyName', 'HotkeySafetyDescription', constants.DEFAULTS.hotkeyActivateOnlyWhenWeaponDown),
}

local hotkeySettings = {
    {
        key = 'activateKeyBinding',
        renderer = 'inputBinding',
        name = L('ActivateBindingName'),
        description = L('ActivateBindingDescription'),
        default = constants.ACTION_KEYS.activateBindingDefault,
        argument = {
            key = constants.ACTION_KEYS.activate,
            type = 'action',
        },
    },
    {
        key = 'cycleKeyBinding',
        renderer = 'inputBinding',
        name = L('CycleBindingName'),
        description = L('CycleBindingDescription'),
        default = constants.ACTION_KEYS.cycleBindingDefault,
        argument = {
            key = constants.ACTION_KEYS.cycle,
            type = 'action',
        },
    },
}

local spellSettings = {}
local ringSettings = {}
local tuningSettings = {}
local detectionSettings = {
    checkboxSetting('det_enabled', 'Detection Overlay Enabled', 'Enable through-wall detection overlays on HUD.', constants.DETECTION_DEFAULTS.enabled),
    checkboxSetting('det_showLines', 'Show Detection Lines', 'Draw dotted tracking lines from screen center to detected targets.', constants.DETECTION_DEFAULTS.showLines),
    checkboxSetting('det_lineForLife', 'Lines For Life Targets', 'Allow lines for life detections.', constants.DETECTION_DEFAULTS.lineForLife),
    checkboxSetting('det_lineForTreasure', 'Lines For Treasure Targets', 'Allow lines for treasure detections.', constants.DETECTION_DEFAULTS.lineForTreasure),
    checkboxSetting('det_lineForMagic', 'Lines For Magic Targets', 'Allow lines for magic detections.', constants.DETECTION_DEFAULTS.lineForMagic),
    checkboxSetting('det_includeLivingActors', 'Detect Living Actors', 'Include living NPCs and creatures in life detection.', constants.DETECTION_DEFAULTS.includeLivingActors),
    checkboxSetting('det_includeLockedDoors', 'Detect Locked Doors', 'Treat locked doors as treasure targets.', constants.DETECTION_DEFAULTS.includeLockedDoors),
    checkboxSetting('det_includeLockedContainers', 'Detect Locked Containers', 'Treat locked containers as treasure targets.', constants.DETECTION_DEFAULTS.includeLockedContainers),
    checkboxSetting('det_includeKeys', 'Detect Keys', 'Treat keys as treasure targets.', constants.DETECTION_DEFAULTS.includeKeys),
    checkboxSetting('det_includeValuables', 'Detect Valuable Items', 'Treat expensive loose items as treasure targets.', constants.DETECTION_DEFAULTS.includeValuables),
    checkboxSetting('det_includeContainersWithDetectedContents', 'Detect Containers With Matching Contents', 'Highlight containers if they contain detected treasure/magic.', constants.DETECTION_DEFAULTS.includeContainersWithDetectedContents),
    checkboxSetting('det_includeTreasureContentsInContainers', 'Detect Treasure In Containers', 'When container-content detection is enabled, include treasure matches.', constants.DETECTION_DEFAULTS.includeTreasureContentsInContainers),
    checkboxSetting('det_includeFlamesInLife', 'Life Detection Includes Flames', 'Include light/flame-like objects in life/thermal detection.', constants.DETECTION_DEFAULTS.includeFlamesInLife),
    checkboxSetting('det_includeIngredientsInMagic', 'Magic Detection Includes Ingredients', 'Treat ingredients as magical targets.', constants.DETECTION_DEFAULTS.includeIngredientsInMagic),
    checkboxSetting('det_includeEnchantedObjects', 'Magic Detection Includes Enchanted Objects', 'Treat enchanted items/objects as magical targets.', constants.DETECTION_DEFAULTS.includeEnchantedObjects),
    checkboxSetting('det_includeMagicContentsInContainers', 'Detect Magic In Containers', 'When container-content detection is enabled, include magical matches.', constants.DETECTION_DEFAULTS.includeMagicContentsInContainers),
    checkboxSetting('det_includeActiveMagicActors', 'Magic Detection Includes Active Spellcasters', 'Highlight actors currently under active magic effects.', constants.DETECTION_DEFAULTS.includeActiveMagicActors),
    checkboxSetting('det_forwardOnly', 'Forward Hemisphere Only', 'Ignore targets behind the camera.', constants.DETECTION_DEFAULTS.forwardOnly),
    checkboxSetting('det_edgeIndicatorsEnabled', 'Edge Indicators', 'Show edge-aligned indicators for targets outside the visible cone/screen.', constants.DETECTION_DEFAULTS.edgeIndicatorsEnabled),
    checkboxSetting('det_edgeIndicatorsForOffscreen', 'Edge Indicators For Offscreen Targets', 'Show edge indicators when targets are in front but outside the screen bounds.', constants.DETECTION_DEFAULTS.edgeIndicatorsForOffscreen),
    checkboxSetting('det_edgeIndicatorsForBehind', 'Edge Indicators For Behind Targets', 'Show edge indicators when targets are behind your camera.', constants.DETECTION_DEFAULTS.edgeIndicatorsForBehind),
}

local detectionAdvancedLineSettings = {
    numberSetting('det_lineDotCount', 'Line Dot Count', 'How many dots compose each detection line.', constants.DETECTION_DEFAULTS.lineDotCount, 2, 24),
    numberSetting('det_lineTextSize', 'Line Dot Size', 'Text size for detection line dots.', constants.DETECTION_DEFAULTS.lineTextSize, 6, 28),
    numberSetting('det_lineAlpha', 'Line Alpha', 'Base opacity multiplier for detection lines.', constants.DETECTION_DEFAULTS.lineAlpha, 0.05, 1.0),
    numberSetting('det_lineLifeColorR', 'Line Color Life R', 'Red channel for life detection lines.', constants.DETECTION_DEFAULTS.lineLifeColorR, 0.0, 1.0),
    numberSetting('det_lineLifeColorG', 'Line Color Life G', 'Green channel for life detection lines.', constants.DETECTION_DEFAULTS.lineLifeColorG, 0.0, 1.0),
    numberSetting('det_lineLifeColorB', 'Line Color Life B', 'Blue channel for life detection lines.', constants.DETECTION_DEFAULTS.lineLifeColorB, 0.0, 1.0),
    numberSetting('det_lineTreasureColorR', 'Line Color Treasure R', 'Red channel for treasure detection lines.', constants.DETECTION_DEFAULTS.lineTreasureColorR, 0.0, 1.0),
    numberSetting('det_lineTreasureColorG', 'Line Color Treasure G', 'Green channel for treasure detection lines.', constants.DETECTION_DEFAULTS.lineTreasureColorG, 0.0, 1.0),
    numberSetting('det_lineTreasureColorB', 'Line Color Treasure B', 'Blue channel for treasure detection lines.', constants.DETECTION_DEFAULTS.lineTreasureColorB, 0.0, 1.0),
    numberSetting('det_lineMagicColorR', 'Line Color Magic R', 'Red channel for magic detection lines.', constants.DETECTION_DEFAULTS.lineMagicColorR, 0.0, 1.0),
    numberSetting('det_lineMagicColorG', 'Line Color Magic G', 'Green channel for magic detection lines.', constants.DETECTION_DEFAULTS.lineMagicColorG, 0.0, 1.0),
    numberSetting('det_lineMagicColorB', 'Line Color Magic B', 'Blue channel for magic detection lines.', constants.DETECTION_DEFAULTS.lineMagicColorB, 0.0, 1.0),
}

local detectionAdvancedRangeSettings = {
    numberSetting('det_maxRange', 'Detection Max Range', 'Maximum detection range (world units).', constants.DETECTION_DEFAULTS.maxRange, 200, 8000),
    numberSetting('det_maxMarkers', 'Detection Max Markers', 'Maximum number of overlay markers drawn at once.', constants.DETECTION_DEFAULTS.maxMarkers, 1, 120),
    numberSetting('det_updateInterval', 'Detection Update Interval (s)', 'How often detection targets are rescanned.', constants.DETECTION_DEFAULTS.updateInterval, 0.05, 1.0),
    numberSetting('det_treasureValueThreshold', 'Treasure Value Threshold', 'Minimum item value considered treasure.', constants.DETECTION_DEFAULTS.treasureValueThreshold, 1, 10000),
    numberSetting('det_forwardDotMin', 'Forward Dot Min', 'Directional threshold for forward-only filtering. 0 = strict hemisphere, negative = allow more peripheral/behind.', constants.DETECTION_DEFAULTS.forwardDotMin, -0.5, 0.5),
}

local detectionAdvancedAuraSettings = {
    numberSetting('det_auraOverallAlpha', 'Aura Overall Alpha', 'Global alpha multiplier for blob auras.', constants.DETECTION_DEFAULTS.auraOverallAlpha, 0.0, 2.0),
    checkboxSetting('det_auraRingEnabled', 'Aura Ring Enabled', 'Enable/disable the outer ring glow layer. Disable to keep only center glow.', constants.DETECTION_DEFAULTS.auraRingEnabled),
    numberSetting('det_auraRingAlpha', 'Aura Ring Alpha', 'Ring intensity multiplier (falloff peak strength).', constants.DETECTION_DEFAULTS.auraRingAlpha, 0.0, 2.0),
    numberSetting('det_auraRingScale', 'Aura Ring Scale', 'Ring radius scale relative to projected bounding box.', constants.DETECTION_DEFAULTS.auraRingScale, 0.4, 2.0),
    numberSetting('det_auraCoreAlpha', 'Aura Core Alpha', 'Core fill intensity (lower = stronger center falloff).', constants.DETECTION_DEFAULTS.auraCoreAlpha, 0.0, 1.5),
    numberSetting('det_auraCoreScale', 'Aura Core Scale', 'Core fill size relative to projected bounding box.', constants.DETECTION_DEFAULTS.auraCoreScale, 0.2, 1.2),
    numberSetting('det_auraFalloff', 'Aura Falloff', '0 = soft glow, 1 = ring emphasis.', constants.DETECTION_DEFAULTS.auraFalloff, 0.0, 1.0),
    checkboxSetting('det_disableMaxSizeClamp', 'Disable Aura Max Size Clamp', 'Allow aura size to continue growing with projected bounding box at close range.', constants.DETECTION_DEFAULTS.disableMaxSizeClamp),
}

local detectionAdvancedEdgeSettings = {
    numberSetting('det_edgeInset', 'Edge Indicator Inset', 'Distance in pixels from screen border for edge indicators.', constants.DETECTION_DEFAULTS.edgeInset, 4, 140),
    numberSetting('det_edgeMarkerMaxSize', 'Edge Marker Max Size', 'Maximum pixel diameter for edge indicators to prevent border distortion.', constants.DETECTION_DEFAULTS.edgeMarkerMaxSize, 16, 240),
}

local detectionAdvancedModeSettings = {}

local modeFilterPresentation = {
    { key = 'lifeIncludeNpcs', label = 'Life: NPCs', description = 'Detect NPC actors.' },
    { key = 'lifeIncludeCreatures', label = 'Life: Creatures', description = 'Detect creature actors.' },
    { key = 'lifeIncludeDaedra', label = 'Life: Daedra', description = 'Detect daedric creatures.' },
    { key = 'lifeIncludeUndead', label = 'Life: Undead', description = 'Detect undead creatures.' },
    { key = 'lifeIncludeHumanoids', label = 'Life: Humanoids', description = 'Detect humanoid creatures.' },
    { key = 'lifeIncludeBeasts', label = 'Life: Beasts/Animals', description = 'Detect beast/animal creatures.' },
    { key = 'lifeIncludeEnemies', label = 'Life: Enemies', description = 'Detect hostile/combat actors.' },
    { key = 'lifeIncludeFlames', label = 'Life: Flames', description = 'Detect flame/light sources in life mode.' },
    { key = 'treasureIncludeLockedDoors', label = 'Treasure: Locked Doors', description = 'Detect locked doors.' },
    { key = 'treasureIncludeLockedContainers', label = 'Treasure: Locked Containers', description = 'Detect locked containers.' },
    { key = 'treasureIncludeKeys', label = 'Treasure: Keys', description = 'Detect key items.' },
    { key = 'treasureIncludeValuables', label = 'Treasure: Valuables', description = 'Detect valuable loose items.' },
    { key = 'treasureIncludeContainerMatches', label = 'Treasure: Container Matches', description = 'Allow treasure container-content checks.' },
    { key = 'treasureIncludeContents', label = 'Treasure: Contents', description = 'Include treasure items found inside containers.' },
    { key = 'magicIncludeActiveActors', label = 'Magic: Active Effects', description = 'Detect actors with active magical effects.' },
    { key = 'magicIncludeIngredients', label = 'Magic: Ingredients', description = 'Detect ingredients as magical objects.' },
    { key = 'magicIncludeEnchantedObjects', label = 'Magic: Enchanted Objects', description = 'Detect enchanted objects/items.' },
    { key = 'magicIncludeContainerMatches', label = 'Magic: Container Matches', description = 'Allow magic container-content checks.' },
    { key = 'magicIncludeContents', label = 'Magic: Contents', description = 'Include magical items found inside containers.' },
}

for _, mode in ipairs(constants.MODES) do
    local modeUpper = mode.id:gsub('^%l', string.upper)

    spellSettings[#spellSettings + 1] = checkboxSetting('spell_' .. mode.id .. '_enabled', 'SpellEnabled_' .. modeUpper, 'SpellEnabledDesc_' .. modeUpper, true)
    spellSettings[#spellSettings + 1] = checkboxSetting('spell_' .. mode.id .. '_grant', 'SpellGrant_' .. modeUpper, 'SpellGrantDesc_' .. modeUpper, false)
    spellSettings[#spellSettings + 1] = checkboxSetting('spell_' .. mode.id .. '_purchaseEnabled', 'SpellBuy_' .. modeUpper, 'SpellBuyDesc_' .. modeUpper, true)
    spellSettings[#spellSettings + 1] = numberSetting('spell_' .. mode.id .. '_purchaseCost', 'SpellPrice_' .. modeUpper, 'SpellPriceDesc_' .. modeUpper, mode.defaultSpellPurchaseCost, 0, 100000)
    spellSettings[#spellSettings + 1] = numberSetting('spell_' .. mode.id .. '_magickaCost', 'SpellMagicka_' .. modeUpper, 'SpellMagickaDesc_' .. modeUpper, mode.defaultSpellMagickaCost, 0, 1000)
    spellSettings[#spellSettings + 1] = numberSetting('spell_' .. mode.id .. '_duration', 'SpellDuration_' .. modeUpper, 'SpellDurationDesc_' .. modeUpper, mode.defaultSpellDuration, 1, 600)

    ringSettings[#ringSettings + 1] = checkboxSetting('ring_' .. mode.id .. '_enabled', 'RingEnabled_' .. modeUpper, 'RingEnabledDesc_' .. modeUpper, true)
    ringSettings[#ringSettings + 1] = checkboxSetting('ring_' .. mode.id .. '_grant', 'RingGrant_' .. modeUpper, 'RingGrantDesc_' .. modeUpper, false)
    ringSettings[#ringSettings + 1] = checkboxSetting('ring_' .. mode.id .. '_purchaseEnabled', 'RingBuy_' .. modeUpper, 'RingBuyDesc_' .. modeUpper, true)
    ringSettings[#ringSettings + 1] = numberSetting('ring_' .. mode.id .. '_purchaseCost', 'RingPrice_' .. modeUpper, 'RingPriceDesc_' .. modeUpper, mode.defaultRingPurchaseCost, 0, 100000)
    ringSettings[#ringSettings + 1] = numberSetting('ring_' .. mode.id .. '_charge', 'RingCharge_' .. modeUpper, 'RingChargeDesc_' .. modeUpper, mode.defaultRingCharge, 0, 10000)

    local modeTuningKeys = constants.MODE_TUNING_KEYS[mode.id] or {}
    for _, fieldKey in ipairs(modeTuningKeys) do
        local field = constants.TUNING_FIELDS[fieldKey]
        if field ~= nil and mode.defaultTuning[fieldKey] ~= nil then
            tuningSettings[#tuningSettings + 1] = numberSetting(
                'tune_' .. mode.id .. '_' .. fieldKey,
                'Tune' .. field.suffix .. '_' .. modeUpper,
                'Tune' .. field.suffix .. 'Desc_' .. modeUpper,
                mode.defaultTuning[fieldKey],
                field.min,
                field.max
            )
        end
    end

    tuningSettings[#tuningSettings + 1] = checkboxSetting(
        'tune_' .. mode.id .. '_reset',
        'TuneReset_' .. modeUpper,
        'TuneResetDesc_' .. modeUpper,
        false
    )

    local modeDetDefaults = constants.DETECTION_MODE_DEFAULTS[mode.id]
    if modeDetDefaults then
        detectionSettings[#detectionSettings + 1] = checkboxSetting('det_' .. mode.id .. '_enabled', mode.label .. ' Detection Enabled', 'Enable detection overlay for this vision mode.', modeDetDefaults.enabled)
        detectionSettings[#detectionSettings + 1] = checkboxSetting('det_' .. mode.id .. '_detectLife', mode.label .. ' Detect Life', 'Enable life targets for this vision mode.', modeDetDefaults.detectLife)
        detectionSettings[#detectionSettings + 1] = checkboxSetting('det_' .. mode.id .. '_detectTreasure', mode.label .. ' Detect Treasure', 'Enable treasure targets for this vision mode.', modeDetDefaults.detectTreasure)
        detectionSettings[#detectionSettings + 1] = checkboxSetting('det_' .. mode.id .. '_detectMagic', mode.label .. ' Detect Magic', 'Enable magic targets for this vision mode.', modeDetDefaults.detectMagic)
        detectionSettings[#detectionSettings + 1] = checkboxSetting('det_' .. mode.id .. '_showLabels', mode.label .. ' Show Labels', 'Show short type labels on overlay markers.', modeDetDefaults.showLabels)

        for _, fieldKey in ipairs(constants.DETECTION_MODE_TUNING_KEYS) do
            local field = constants.DETECTION_TUNING_FIELDS[fieldKey]
            local defaultValue = modeDetDefaults[fieldKey]
            if field and defaultValue ~= nil then
                detectionAdvancedModeSettings[#detectionAdvancedModeSettings + 1] = numberSetting(
                    'det_' .. mode.id .. '_' .. fieldKey,
                    mode.label .. ' Overlay ' .. field.suffix,
                    'Adjust ' .. field.suffix .. ' for ' .. mode.label .. '.',
                    defaultValue,
                    field.min,
                    field.max
                )
            end
        end

        for _, spec in ipairs(modeFilterPresentation) do
            local defaultValue = modeDetDefaults[spec.key]
            if type(defaultValue) == 'boolean' then
                detectionAdvancedModeSettings[#detectionAdvancedModeSettings + 1] = checkboxSetting(
                    'det_' .. mode.id .. '_' .. spec.key,
                    mode.label .. ' ' .. spec.label,
                    spec.description,
                    defaultValue
                )
            end
        end

        detectionAdvancedModeSettings[#detectionAdvancedModeSettings + 1] = checkboxSetting(
            'det_' .. mode.id .. '_reset',
            'Reset ' .. mode.label .. ' Overlay Defaults',
            'Reset all detection overlay settings for this mode now.',
            false
        )
    end
end

ringSettings[#ringSettings + 1] = checkboxSetting('ringMasterEnabled', 'MasterRingEnabledName', 'MasterRingEnabledDescription', constants.DEFAULTS.ringMasterEnabled)
ringSettings[#ringSettings + 1] = checkboxSetting('ringMasterGrant', 'MasterRingGrantName', 'MasterRingGrantDescription', constants.DEFAULTS.ringMasterGrant)
ringSettings[#ringSettings + 1] = checkboxSetting('ringMasterPurchaseEnabled', 'MasterRingBuyName', 'MasterRingBuyDescription', constants.DEFAULTS.ringMasterPurchaseEnabled)
ringSettings[#ringSettings + 1] = numberSetting('ringMasterPurchaseCost', 'MasterRingPriceName', 'MasterRingPriceDescription', constants.DEFAULTS.ringMasterPurchaseCost, 0, 100000)
ringSettings[#ringSettings + 1] = numberSetting('ringMasterCharge', 'MasterRingChargeName', 'MasterRingChargeDescription', constants.DEFAULTS.ringMasterCharge, 0, 10000)

I.Settings.registerGroup({
    key = constants.SETTINGS_GROUP_KEY .. '_General',
    page = constants.PAGE_KEYS.modes,
    l10n = constants.MOD_NAME,
    name = 'GeneralGroupName',
    description = 'GeneralGroupDescription',
    permanentStorage = true,
    settings = generalSettings,
})

I.Settings.registerGroup({
    key = constants.SETTINGS_GROUP_KEY .. '_Methods',
    page = constants.PAGE_KEYS.modes,
    l10n = constants.MOD_NAME,
    name = 'MethodsGroupName',
    description = 'MethodsGroupDescription',
    permanentStorage = true,
    settings = methodSettings,
})

I.Settings.registerGroup({
    key = constants.SETTINGS_GROUP_KEY .. '_Hotkeys',
    page = constants.PAGE_KEYS.modes,
    l10n = constants.MOD_NAME,
    name = 'HotkeysGroupName',
    description = 'HotkeysGroupDescription',
    permanentStorage = true,
    settings = hotkeySettings,
})

I.Settings.registerGroup({
    key = constants.SETTINGS_GROUP_KEY .. '_Spells',
    page = constants.PAGE_KEYS.modes,
    l10n = constants.MOD_NAME,
    name = 'SpellsGroupName',
    description = 'SpellsGroupDescription',
    permanentStorage = true,
    settings = spellSettings,
})

I.Settings.registerGroup({
    key = constants.SETTINGS_GROUP_KEY .. '_Rings',
    page = constants.PAGE_KEYS.modes,
    l10n = constants.MOD_NAME,
    name = 'RingsGroupName',
    description = 'RingsGroupDescription',
    permanentStorage = true,
    settings = ringSettings,
})

I.Settings.registerGroup({
    key = constants.SETTINGS_GROUP_KEY .. '_VisionTuning',
    page = constants.PAGE_KEYS.advanced,
    l10n = constants.MOD_NAME,
    name = 'VisionTuningGroupName',
    description = 'VisionTuningGroupDescription',
    permanentStorage = true,
    settings = tuningSettings,
})

I.Settings.registerGroup({
    key = constants.SETTINGS_GROUP_KEY .. '_Detection',
    page = constants.PAGE_KEYS.detections,
    l10n = constants.MOD_NAME,
    name = 'DetectionGroupName',
    description = 'DetectionGroupDescription',
    permanentStorage = true,
    settings = detectionSettings,
})

I.Settings.registerGroup({
    key = constants.SETTINGS_GROUP_KEY .. '_DetectionAdvanced_Lines',
    page = constants.PAGE_KEYS.advanced,
    l10n = constants.MOD_NAME,
    name = 'Detection Advanced - Lines',
    description = 'Line color and dot rendering controls.',
    permanentStorage = true,
    settings = detectionAdvancedLineSettings,
})

I.Settings.registerGroup({
    key = constants.SETTINGS_GROUP_KEY .. '_DetectionAdvanced_Range',
    page = constants.PAGE_KEYS.advanced,
    l10n = constants.MOD_NAME,
    name = 'Detection Advanced - Range',
    description = 'Scan interval, range, and directional thresholds.',
    permanentStorage = true,
    settings = detectionAdvancedRangeSettings,
})

I.Settings.registerGroup({
    key = constants.SETTINGS_GROUP_KEY .. '_DetectionAdvanced_Aura',
    page = constants.PAGE_KEYS.advanced,
    l10n = constants.MOD_NAME,
    name = 'Detection Advanced - Aura',
    description = 'Aura profile, softness, and size behavior.',
    permanentStorage = true,
    settings = detectionAdvancedAuraSettings,
})

I.Settings.registerGroup({
    key = constants.SETTINGS_GROUP_KEY .. '_DetectionAdvanced_Edge',
    page = constants.PAGE_KEYS.advanced,
    l10n = constants.MOD_NAME,
    name = 'Detection Advanced - Edge',
    description = 'Screen-border indicator placement and scale.',
    permanentStorage = true,
    settings = detectionAdvancedEdgeSettings,
})

I.Settings.registerGroup({
    key = constants.SETTINGS_GROUP_KEY .. '_DetectionAdvanced_Mode',
    page = constants.PAGE_KEYS.advanced,
    l10n = constants.MOD_NAME,
    name = 'Detection Advanced - Per Mode',
    description = 'Per-vision detection tuning and per-mode reset.',
    permanentStorage = true,
    settings = detectionAdvancedModeSettings,
})

return {}
