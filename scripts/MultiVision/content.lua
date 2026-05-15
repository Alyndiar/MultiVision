local content = require('openmw.content')

local function firstExistingEffectId(candidates, fallback)
    for _, effectId in ipairs(candidates) do
        if content.magicEffects.records[effectId] then
            return effectId
        end
    end
    return fallback
end

local function effect(id, templateId, name, baseCost)
    content.magicEffects.records[id] = {
        template = content.magicEffects.records[templateId],
        name = name,
        baseCost = baseCost,
    }
end

local function spell(id, name, effectId, duration)
    if content.spells.records[id] then
        return
    end
    content.spells.records[id] = {
        name = name,
        type = content.spells.TYPE.Spell,
        cost = 1,
        isAutocalc = false,
        effects = {
            {
                id = effectId,
                range = content.RANGE.Self,
                area = 0,
                duration = duration,
                magnitudeMin = 1,
                magnitudeMax = 1,
            },
        },
    }
end

local function enchant(id, effectId, duration)
    if content.enchantments.records[id] then
        return
    end
    content.enchantments.records[id] = {
        type = content.enchantments.TYPE.CastOnUse,
        charge = 200,
        cost = 1,
        isAutocalc = false,
        effects = {
            {
                id = effectId,
                range = content.RANGE.Self,
                area = 0,
                duration = duration,
                magnitudeMin = 1,
                magnitudeMax = 1,
            },
        },
    }
end

local function loreBook(id, name, text)
    if content.books.records[id] then
        return
    end
    content.books.records[id] = {
        name = name,
        model = 'meshes\\m\\text_note_01.nif',
        icon = 'icons\\k\\tx_scroll_open_01.dds',
        weight = 0.2,
        value = 40,
        isScroll = false,
        text = text,
    }
end

effect('mv_effect_night', 'nighteye', 'Night Vision', 1)
effect('mv_effect_cat', 'nighteye', "Cat's Eye Vision", 1)
effect(
    'mv_effect_thermal',
    firstExistingEffectId({ 'detect_life', 'detect_creature', 'detect_animal' }, 'detect_animal'),
    'Thermal Vision',
    1
)
effect('mv_effect_xray', 'detect_key', 'X-Ray Vision', 1)
effect('mv_effect_arcane', 'detect_enchantment', 'Arcane Vision', 1)
effect('mv_effect_master', 'detect_creature', 'Master Vision Shift', 1)

spell('mv_spell_night', 'MultiVision: Night', 'mv_effect_night', 45)
spell('mv_spell_cat', "MultiVision: Cat's Eye", 'mv_effect_cat', 40)
spell('mv_spell_thermal', 'MultiVision: Thermal', 'mv_effect_thermal', 35)
spell('mv_spell_xray', 'MultiVision: X-Ray', 'mv_effect_xray', 22)
spell('mv_spell_arcane', 'MultiVision: Arcane', 'mv_effect_arcane', 30)

enchant('mv_ench_ring_night', 'mv_effect_night', 45)
enchant('mv_ench_ring_cat', 'mv_effect_cat', 40)
enchant('mv_ench_ring_thermal', 'mv_effect_thermal', 35)
enchant('mv_ench_ring_xray', 'mv_effect_xray', 22)
enchant('mv_ench_ring_arcane', 'mv_effect_arcane', 30)
enchant('mv_ench_ring_master', 'mv_effect_master', 1)

loreBook(
    'mv_lore_codex_fragment_1',
    'Codex de la Vision, Fragment I',
    [[
Un regard n'est jamais neutre.
La nuit t'ouvre un seuil, la chaleur un second.
Mais le troisieme regard, celui qui dissout la pierre en lignes,
consume la volonte des faibles.
]]
)

loreBook(
    'mv_lore_codex_fragment_2',
    'Codex de la Vision, Fragment II',
    [[
Ceux qui cherchent l'anneau-maitre doivent suivre la tour du savant
qui refuse les dogmes des Maisons.
Dans sa salle haute, un coffre ferme garde la clef du quatrieme regard.
]]
)
