local M = {}

M.MOD_NAME = 'MultiVision'
M.PAGE_KEY = 'MultiVisionPage'
M.SETTINGS_GROUP_KEY = 'SettingsMultiVision'

M.SHADER_NAME = 'multivision'

M.MODES = {
    {
        id = 'night',
        label = 'Night Vision',
        spellId = 'mv_spell_night',
        ringEnchantId = 'mv_ench_ring_night',
        effectId = 'mv_effect_night',
        defaultSpellMagickaCost = 12,
        defaultSpellPurchaseCost = 140,
        defaultSpellDuration = 45,
        defaultRingPurchaseCost = 340,
        defaultRingCharge = 80,
        defaultTuning = {
            brightness = 1.0,
            saturation = 0.25,
            midtone = 0.78,
            shadow = 2.4,
            tintR = 0.42,
            tintG = 1.05,
            tintB = 0.34,
            tintStrength = 0.55,
            daylightFade = 0.35,
        },
    },
    {
        id = 'cat',
        label = "Cat's Eye Vision",
        spellId = 'mv_spell_cat',
        ringEnchantId = 'mv_ench_ring_cat',
        effectId = 'mv_effect_cat',
        defaultSpellMagickaCost = 14,
        defaultSpellPurchaseCost = 170,
        defaultSpellDuration = 40,
        defaultRingPurchaseCost = 380,
        defaultRingCharge = 75,
        defaultTuning = {
            brightness = 1.0,
            saturation = 0.55,
            midtone = 0.78,
            shadow = 2.4,
            tintR = 1.0,
            tintG = 1.0,
            tintB = 1.0,
            tintStrength = 0.0,
            daylightFade = 0.35,
        },
    },
    {
        id = 'thermal',
        label = 'Thermal Vision',
        spellId = 'mv_spell_thermal',
        ringEnchantId = 'mv_ench_ring_thermal',
        effectId = 'mv_effect_thermal',
        defaultSpellMagickaCost = 18,
        defaultSpellPurchaseCost = 220,
        defaultSpellDuration = 35,
        defaultRingPurchaseCost = 480,
        defaultRingCharge = 60,
        defaultTuning = {
            brightness = 1.0,
            saturation = 1.0,
            thermalGamma = 0.7,
            thermalIntensity = 1.0,
        },
    },
    {
        id = 'xray',
        label = 'X-Ray Vision',
        spellId = 'mv_spell_xray',
        ringEnchantId = 'mv_ench_ring_xray',
        effectId = 'mv_effect_xray',
        defaultSpellMagickaCost = 26,
        defaultSpellPurchaseCost = 380,
        defaultSpellDuration = 22,
        defaultRingPurchaseCost = 640,
        defaultRingCharge = 45,
        defaultTuning = {
            brightness = 1.0,
            saturation = 1.0,
            tintR = 1.0,
            tintG = 1.0,
            tintB = 1.0,
            xrayArchitecture = 0.35,
            xrayEdgeScale = 1.9,
            xrayGhost = 0.22,
        },
    },
    {
        id = 'arcane',
        label = 'Arcane Vision',
        spellId = 'mv_spell_arcane',
        ringEnchantId = 'mv_ench_ring_arcane',
        effectId = 'mv_effect_arcane',
        defaultSpellMagickaCost = 20,
        defaultSpellPurchaseCost = 300,
        defaultSpellDuration = 30,
        defaultRingPurchaseCost = 560,
        defaultRingCharge = 50,
        defaultTuning = {
            brightness = 1.0,
            saturation = 1.0,
            tintR = 1.0,
            tintG = 1.0,
            tintB = 1.0,
            arcaneBlur = 1.0,
            arcaneGlowThreshold = 0.55,
            arcaneGlowStrength = 1.0,
            arcanePulseSpeed = 2.2,
        },
    },
}

M.MASTER_RING = {
    enchantId = 'mv_ench_ring_master',
    effectId = 'mv_effect_master',
    defaultPurchaseCost = 1200,
    defaultCharge = 120,
}

M.TUNING_FIELDS = {
    brightness = { suffix = 'Brightness', min = 0.2, max = 3.0 },
    saturation = { suffix = 'Saturation', min = 0.0, max = 2.0 },
    midtone = { suffix = 'Midtone', min = 0.4, max = 1.6 },
    shadow = { suffix = 'Shadow', min = 1.0, max = 4.0 },
    tintR = { suffix = 'TintR', min = 0.0, max = 2.0 },
    tintG = { suffix = 'TintG', min = 0.0, max = 2.0 },
    tintB = { suffix = 'TintB', min = 0.0, max = 2.0 },
    tintStrength = { suffix = 'TintStrength', min = 0.0, max = 1.0 },
    daylightFade = { suffix = 'DaylightFade', min = 0.0, max = 1.0 },
    thermalGamma = { suffix = 'ThermalGamma', min = 0.2, max = 2.0 },
    thermalIntensity = { suffix = 'ThermalIntensity', min = 0.0, max = 2.0 },
    xrayEdgeScale = { suffix = 'XrayEdgeScale', min = 0.0, max = 4.0 },
    xrayArchitecture = { suffix = 'XrayArchitecture', min = 0.0, max = 2.0 },
    xrayGhost = { suffix = 'XrayGhost', min = 0.0, max = 1.0 },
    arcaneBlur = { suffix = 'ArcaneBlur', min = 0.0, max = 3.0 },
    arcaneGlowThreshold = { suffix = 'ArcaneGlowThreshold', min = 0.0, max = 1.0 },
    arcaneGlowStrength = { suffix = 'ArcaneGlowStrength', min = 0.0, max = 3.0 },
    arcanePulseSpeed = { suffix = 'ArcanePulseSpeed', min = 0.0, max = 8.0 },
}

M.MODE_TUNING_KEYS = {
    night = {
        'brightness',
        'saturation',
        'midtone',
        'shadow',
        'tintR',
        'tintG',
        'tintB',
        'tintStrength',
        'daylightFade',
    },
    cat = {
        'brightness',
        'saturation',
        'midtone',
        'shadow',
        'tintR',
        'tintG',
        'tintB',
        'tintStrength',
        'daylightFade',
    },
    thermal = {
        'brightness',
        'saturation',
        'thermalGamma',
        'thermalIntensity',
    },
    xray = {
        'brightness',
        'saturation',
        'tintR',
        'tintG',
        'tintB',
        'xrayArchitecture',
        'xrayEdgeScale',
        'xrayGhost',
    },
    arcane = {
        'brightness',
        'saturation',
        'tintR',
        'tintG',
        'tintB',
        'arcaneBlur',
        'arcaneGlowThreshold',
        'arcaneGlowStrength',
        'arcanePulseSpeed',
    },
}

M.DEFAULTS = {
    modEnabled = true,
    spellMethodEnabled = true,
    ringMethodEnabled = true,
    hotkeyMethodEnabled = true,
    hotkeyActivateOnlyWhenWeaponDown = true,
    ringMasterEnabled = true,
    ringMasterGrant = false,
    ringMasterPurchaseEnabled = true,
    ringMasterPurchaseCost = M.MASTER_RING.defaultPurchaseCost,
    ringMasterCharge = M.MASTER_RING.defaultCharge,
    debugMessages = true,
}

M.DISTRIBUTION_DEFAULTS = {
    merchantSpellChance = {
        night = 12,
        cat = 11,
        thermal = 9,
        xray = 5,
        arcane = 7,
    },
    merchantRingChance = {
        night = 7,
        cat = 6,
        thermal = 5,
        xray = 3,
        arcane = 4,
    },
    lootRingChance = {
        night = 4,
        cat = 4,
        thermal = 3,
        xray = 2,
        arcane = 2,
    },
    lootLoreChance = 8,
    lootMinLevel = {
        night = 6,
        cat = 8,
        thermal = 10,
        xray = 16,
        arcane = 12,
    },
}

M.MASTER_PLACEMENT = {
    preferredCellNames = {
        'Tel Fyr, Hall of Fyr',
        'Tel Fyr, Onyx Hall',
        'Tel Fyr, Corprusarium',
    },
}

M.ACTION_KEYS = {
    activate = 'mv_activate_action',
    cycle = 'mv_cycle_action',
    activateBindingDefault = 'mv_activate_default',
    cycleBindingDefault = 'mv_cycle_default',
}

M.RING_RECORD_TEMPLATE = 'common_ring_01'
M.RING_RECORD_NAME_PREFIX = 'mv_ring_record_'
M.LORE_BOOK_PREFIX = 'mv_lore_'

M.MODE_INDEX = {
    night = 1,
    cat = 2,
    thermal = 3,
    xray = 4,
    arcane = 5,
}

return M
