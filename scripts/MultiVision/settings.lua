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
    key = constants.PAGE_KEY,
    l10n = constants.MOD_NAME,
    name = 'SettingsPageName',
    description = 'SettingsPageDescription',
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
end

ringSettings[#ringSettings + 1] = checkboxSetting('ringMasterEnabled', 'MasterRingEnabledName', 'MasterRingEnabledDescription', constants.DEFAULTS.ringMasterEnabled)
ringSettings[#ringSettings + 1] = checkboxSetting('ringMasterGrant', 'MasterRingGrantName', 'MasterRingGrantDescription', constants.DEFAULTS.ringMasterGrant)
ringSettings[#ringSettings + 1] = checkboxSetting('ringMasterPurchaseEnabled', 'MasterRingBuyName', 'MasterRingBuyDescription', constants.DEFAULTS.ringMasterPurchaseEnabled)
ringSettings[#ringSettings + 1] = numberSetting('ringMasterPurchaseCost', 'MasterRingPriceName', 'MasterRingPriceDescription', constants.DEFAULTS.ringMasterPurchaseCost, 0, 100000)
ringSettings[#ringSettings + 1] = numberSetting('ringMasterCharge', 'MasterRingChargeName', 'MasterRingChargeDescription', constants.DEFAULTS.ringMasterCharge, 0, 10000)

I.Settings.registerGroup({
    key = constants.SETTINGS_GROUP_KEY .. '_General',
    page = constants.PAGE_KEY,
    l10n = constants.MOD_NAME,
    name = 'GeneralGroupName',
    description = 'GeneralGroupDescription',
    permanentStorage = true,
    settings = generalSettings,
})

I.Settings.registerGroup({
    key = constants.SETTINGS_GROUP_KEY .. '_Methods',
    page = constants.PAGE_KEY,
    l10n = constants.MOD_NAME,
    name = 'MethodsGroupName',
    description = 'MethodsGroupDescription',
    permanentStorage = true,
    settings = methodSettings,
})

I.Settings.registerGroup({
    key = constants.SETTINGS_GROUP_KEY .. '_Hotkeys',
    page = constants.PAGE_KEY,
    l10n = constants.MOD_NAME,
    name = 'HotkeysGroupName',
    description = 'HotkeysGroupDescription',
    permanentStorage = true,
    settings = hotkeySettings,
})

I.Settings.registerGroup({
    key = constants.SETTINGS_GROUP_KEY .. '_Spells',
    page = constants.PAGE_KEY,
    l10n = constants.MOD_NAME,
    name = 'SpellsGroupName',
    description = 'SpellsGroupDescription',
    permanentStorage = true,
    settings = spellSettings,
})

I.Settings.registerGroup({
    key = constants.SETTINGS_GROUP_KEY .. '_Rings',
    page = constants.PAGE_KEY,
    l10n = constants.MOD_NAME,
    name = 'RingsGroupName',
    description = 'RingsGroupDescription',
    permanentStorage = true,
    settings = ringSettings,
})

I.Settings.registerGroup({
    key = constants.SETTINGS_GROUP_KEY .. '_VisionTuning',
    page = constants.PAGE_KEY,
    l10n = constants.MOD_NAME,
    name = 'VisionTuningGroupName',
    description = 'VisionTuningGroupDescription',
    permanentStorage = true,
    settings = tuningSettings,
})

return {}
