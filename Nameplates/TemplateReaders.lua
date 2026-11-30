-- Template tokens read live for a plate (Core/Template.lua), and the readers that cache them for
-- one plate update. Protected values are passed on as they are; the template only shows them, so
-- a reader never truth-tests or compares one (an explicit branch, or IsReadable first).
local _, PS = ...
local L = PS.L

PS._CreateTemplateReaders = function(context)
    local Secret = PS.Secret
    local IsReadable, IsSecret = Secret.IsReadable, Secret.IsSecret
    local UnitDisplayNameValue = context.UnitDisplayNameValue
    local FriendlyRelationship = context.FriendlyRelationship
    local MARKS = PS.ClassificationMarks
    local Resolve = PS.Template.Resolve
    local HOLD_WORDS = { TANK = L["TANK"], YOU = L["YOU"], LOOSE = L["LOOSE"] }
    local FACTIONS = { Alliance = "alliance", Horde = "horde", Neutral = "neutral" }
    local Readers = {}

    local function Call(api, ...)
        if type(api) ~= "function" then return nil end
        local ok, value = pcall(api, ...)
        if ok then return value end
    end

    -- A number a display sink can take: readable, or protected but still displayable.
    local function IsDisplayNumber(value)
        return IsSecret(value) or (IsReadable(value) and type(value) == "number")
    end
    Readers.IsDisplayNumber = IsDisplayNumber

    -- The client's percentage (a curve, so a protected value stays displayable), or one worked
    -- out from readable values.
    local function ReadPercent(api, unit, current, maximum, power)
        local curve = CurveConstants and CurveConstants.ScaleTo100
        if type(api) == "function" and curve then
            local ok, percent
            if power then
                ok, percent = pcall(api, unit, nil, true, curve)
            else
                ok, percent = pcall(api, unit, true, curve)
            end
            if ok and IsDisplayNumber(percent) then return percent end
        end
        if IsReadable(current) and IsReadable(maximum) and type(current) == "number"
            and type(maximum) == "number" and maximum > 0 then
            return current * 100 / maximum
        end
    end
    Readers.ReadPercent = ReadPercent

    -- A dead player: a corpse, or a released ghost, which the client still gives health (maintainer, 2026-11-20:
    -- "they are dead with 0 but the plates show health"). Its health reads 0, as the client's own frames show it:
    -- the health bar (Lifecycle's UpdateHealth), health parts (Values) and health tokens. Readable answers only;
    -- unknown is not dead.
    local function DeadPlayer(unit)
        return Secret.ReadBoolean(UnitIsDeadOrGhost, unit) == true and Secret.ReadBoolean(UnitIsPlayer, unit) == true
    end
    Readers.DeadPlayer = DeadPlayer

    local ReadClassification = PS.ClassificationMark.Read
    local function ReadReaction(unit)
        local reaction = Call(UnitReaction, unit, "player")
        if IsReadable(reaction) and type(reaction) == "number" then return reaction end
    end
    local function EngagedThreat(data)
        local info = data.threatInfo
        if info and info.engaged == true then return info end
    end

    -- Threat facts for rules, three-valued (ThreatText.Facts): out of combat they read false.
    local THREAT_FACTS = PS.ThreatText.Facts
    local function ThreatFacts(data)
        local info = EngagedThreat(data)
        if info then return info end
        if data.threatIdle == true then return false end
    end
    local function ThreatFact(name)
        local fact = THREAT_FACTS[name]
        return function(data)
            local info = ThreatFacts(data)
            if info == false then return false end
            if info then return fact(info) end
        end
    end

    -- reader(data, unit, read): read reads another token for the same plate and update.
    local TEMPLATE_READERS = {
        ["health"] = function(_, unit)
            if DeadPlayer(unit) then return 0 end
            return Call(UnitHealth, unit)
        end,
        ["health.max"] = function(_, unit) return Call(UnitHealthMax, unit) end,
        ["health.percent"] = function(_, unit, read)
            -- A dead player's client percent is its ghost's health: worked out from health (0) instead.
            return ReadPercent(not DeadPlayer(unit) and UnitHealthPercent or nil, unit, read("health"), read("health.max"),
                false)
        end,
        ["health.missing"] = function(_, _, read)
            local current, maximum = read("health"), read("health.max")
            if IsReadable(current) and IsReadable(maximum) and type(current) == "number" and type(maximum) == "number" then
                return maximum - current
            end
        end,
        ["power"] = function(data, unit)
            if not data.power:IsShown() then return nil end
            return Call(UnitPower, unit)
        end,
        ["power.max"] = function(data, unit)
            if not data.power:IsShown() then return nil end
            return Call(UnitPowerMax, unit)
        end,
        ["power.percent"] = function(data, unit, read)
            if not data.power:IsShown() then return nil end
            return ReadPercent(UnitPowerPercent, unit, read("power"), read("power.max"), true)
        end,
        ["threat.percent"] = function(data)
            local info = EngagedThreat(data)
            if not info then return nil end
            if info.hasOpaquePercent then return info.percentOpaque end
            return info.percent
        end,
        ["threat.lead"] = function(data)
            local info = EngagedThreat(data)
            local lead = info and info.lead
            if IsReadable(lead) and type(lead) == "number" then return lead end
        end,
        ["threat.raw"] = function(data)
            local info = EngagedThreat(data)
            if not info then return nil end
            if info.hasOpaqueRawThreat then return info.rawThreatOpaque end
            return info.rawThreat
        end,
        -- Your threat as a percentage of the next highest (holding) or of the holder's.
        ["threat.leadpercent"] = function(data)
            local info = EngagedThreat(data)
            if not info then return nil end
            if info.hasOpaqueLeadPercent then return info.leadPercentOpaque end
            return info.leadPercent
        end,
        ["level"] = function(_, unit) return Call(UnitLevel, unit) end,
        ["name"] = function(_, unit) return UnitDisplayNameValue(unit) end,
        ["target"] = function(data)
            local target = data.targetUnit
            if not target or not Secret.UnitExists(target) then return nil end
            return UnitDisplayNameValue(target)
        end,
        ["unit.tagged"] = function(_, unit) return Call(UnitIsTapDenied, unit) end,
        ["unit.elite"] = function(_, unit)
            local kind = ReadClassification(unit)
            if kind == nil then return nil end -- unreadable: unknown, not false
            return kind == "elite" or kind == "rareelite" or kind == "worldboss"
        end,
        ["unit.rare"] = function(_, unit)
            local kind = ReadClassification(unit)
            if kind == nil then return nil end
            return kind == "rare" or kind == "rareelite"
        end,
        ["unit.boss"] = function(_, unit)
            local kind = ReadClassification(unit)
            if kind == nil then return nil end
            return kind == "worldboss"
        end,
        ["cast.active"] = function(data) return data.casting == true end,
        ["you.combat"] = function() return Call(UnitAffectingCombat, "player") end,
        ["unit.target"] = function(_, unit) return Call(UnitIsUnit, unit, "target") end,
        ["unit.player"] = function(_, unit) return Call(UnitIsPlayer, unit) end,
        ["unit.incombat"] = function(_, unit) return Call(UnitAffectingCombat, unit) end,
        ["unit.focus"] = function(_, unit) return Call(UnitIsUnit, unit, "focus") end,
        -- The mark's letters after the level (the Elite / rare mark's Level suffix draws the same letters).
        ["level.smart"] = function(_, unit, read)
            local level = read("level")
            if not IsReadable(level) or type(level) ~= "number" then return level end
            return PS.ClassificationMark.SmartLevel(level, ReadClassification(unit))
        end,
        ["level.diff"] = function(_, _, read)
            local level, own = read("level"), Call(UnitLevel, "player")
            if IsReadable(level) and IsReadable(own) and type(level) == "number" and type(own) == "number" and level > 0 then
                return level - own
            end
        end,
        ["classification"] = function(_, unit)
            local mark = MARKS[ReadClassification(unit) or ""]
            return mark and mark.word
        end,
        ["guild"] = function(_, unit)
            local name = Call(GetGuildInfo, unit)
            if IsReadable(name) and type(name) == "string" and name ~= "" then return name end
        end,
        ["cast.name"] = function(data)
            if data.casting == true then return data.castSpell end
        end,
        ["threat.hold"] = function(data)
            local info = data.threatInfo
            local hold = info and info.holdState
            if IsReadable(hold) and type(hold) == "string" then return HOLD_WORDS[hold] end
        end,
        ["unit.hostile"] = function(_, unit)
            local reaction = ReadReaction(unit)
            if reaction == nil then return nil end
            return reaction <= 3
        end,
        ["unit.neutral"] = function(_, unit)
            local reaction = ReadReaction(unit)
            if reaction == nil then return nil end
            return reaction == 4
        end,
        ["cast.interruptible"] = function(data) return data.casting == true and data.castInterruptible == true end,
        -- Your interrupt is ready (false: on cooldown, or you have none); unknown while the client withholds it.
        ["cast.interruptready"] = function()
            local interrupt = PS.Interrupt
            if interrupt then return interrupt.Ready() end
        end,
        ["quest.drop"] = function(data) return data.questItemDrop == true end,
        ["pvp.flagged"] = function(_, unit) return Call(UnitIsPVP, unit) end,
        -- The unit is in a sanctuary; you are flagged for PvP yourself (unknown while the game withholds either).
        ["pvp.sanctuary"] = function(_, unit) return Call(UnitIsPVPSanctuary, unit) end,
        ["pvp.you"] = function() return Call(UnitIsPVP, "player") end,
        -- Free-for-all PvP, and the unit's faction as a word (PvPMark's readers, which the PvP mark reads too).
        ["pvp.ffa"] = function(_, unit) return PS.PvPMark.FreeForAll(unit) end,
        ["pvp.faction"] = function(_, unit)
            local faction = PS.PvPMark.Faction(unit)
            return faction and FACTIONS[faction]
        end,
        ["you.instance"] = function() return Call(IsInInstance) end,
        ["unit.ingroup"] = function(_, unit) return FriendlyRelationship(unit) == "group" end,
        ["unit.inguild"] = function(_, unit) return FriendlyRelationship(unit) == "guild" end,
        ["quest.needed"] = function(data) return data.questRelated == true end,
        ["unit.friendly"] = function(data) return data.friendly == true end,
        -- The player's effective role (assigned, the Tank role choice, or adaptive tank evidence).
        ["role.tank"] = function()
            local service = PS.ThreatService
            if not service or type(service.GetPlayerRole) ~= "function" then return nil end
            local role = service:GetPlayerRole()
            if IsReadable(role) and type(role) == "string" then return role == "TANK" end
        end,
        ["threat.holding"] = ThreatFact("holding"),
        ["threat.losing"] = ThreatFact("losing"),
        ["threat.pulling"] = ThreatFact("pulling"),
        ["threat.other"] = ThreatFact("other"),
        ["threat.offtank"] = ThreatFact("offtank"),
        ["threat.loose"] = ThreatFact("loose"),
        -- Whether you have a target at all; unknown while the client withholds it.
        ["you.hastarget"] = function() return Secret.ReadBoolean(UnitExists, "target") end,
        -- The range service's answer (Nameplates/Range.lua): nil while unknown or not checked. range.known is never
        -- unknown, so a hide rule on it fails closed for a marker (range.known = false or unit.inrange).
        ["unit.inrange"] = function(data) return data.inRange end,
        ["range.known"] = function(data) return data.inRange ~= nil end,
        ["range.band"] = function(data) return data.rangeBand end,
        ["range"] = function(data) return data.rangeText end,
        -- The game's readable yes for the target's or focus's plate (Nameplates/Behind.lua); false otherwise.
        ["unit.behind"] = function(data) return data.behind == true end,
        -- Group members targeting the unit, from readable answers (Nameplates/TargetedBy.lua); nil while none reads.
        ["targeted.count"] = function(data) return data.targetedCount end,
        -- The creature type's locale-safe word (Secret.CreatureType), nil while unknown; and the client's own name, as
        -- the game gives it (a protected one is only shown).
        ["unit.creature"] = function(_, unit) return (Secret.CreatureType(unit)) end,
        ["creature"] = function(_, unit) return Call(UnitCreatureType, unit) end,
        -- The quest objective's progress (Nameplates/QuestProgress.lua), from readable quest data only.
        ["quest.progress"] = function(data) return data.questProgressText end,
        ["quest.percent"] = function(data) return data.questProgressPercent end,
        -- Your combo points on this plate's unit while it is your target (Nameplates/ComboPoints.lua).
        ["combo"] = function(data)
            local combo = PS.ComboPoints
            if combo then return combo.Read(data) end
        end,
        -- What the game's cursor icon says the unit is for, and whether it says you cannot (Nameplates/ActionIcon.lua,
        -- on Objects and Friendly NPCs plates); whether it is within reach. nil while unknown.
        ["object.kind"] = function(data) return data.objectKind end,
        ["object.unable"] = function(data) return data.objectUnable end,
        ["interact.inrange"] = function(data) return data.interactInRange end,
        -- The ID from the game in the unit's readable GUID: an object's (GameObject), or a creature's (Creature, Vehicle).
        ["object.id"] = function(data) return Readers.EntryID(data, true) end,
        ["unit.id"] = function(data) return Readers.EntryID(data, false) end,
        -- Whether a quest provider (the PlateSmith_QuestieDB companion) lists the object in a quest; nil without one.
        ["object.quest"] = function(data)
            local id = Readers.EntryID(data, true)
            if id then return PS.QuestProgress.ObjectRelevance(id) end
        end,
        -- What the object needs and whether your skill reaches it (ObjectStatus.lua); nil while unknown.
        ["object.skill"] = function(data)
            local id = data.object and Readers.EntryID(data, true)
            if id then return PS.ObjectStatus.Level(id) end
        end,
        ["object.cangather"] = function(data)
            local id = data.object and Readers.EntryID(data, true)
            if id then return PS.ObjectStatus.CanGather(id) end
        end,
        -- Whether you can cultivate this herb now (Cultivation.lua, the Tauren racial): nil while unknown.
        ["object.cancultivate"] = function(data)
            if not data.object then return nil end
            local id = Readers.EntryID(data, true)
            return PS.ObjectStatus.CanCultivate(id, data.objectKind, id and data.entryGUID, data)
        end,
    }

    -- The entry ID in the plate unit's readable GUID, kept for that GUID (a GUID is never parsed twice in a row):
    -- an object's when object, else a creature's. nil for an unreadable GUID or another kind of unit.
    local CREATURES = { Creature = true, Vehicle = true }
    function Readers.EntryID(data, object)
        local guid = Secret.ReadGUID(data.unit)
        if not guid then return nil end
        if data.entryGUID ~= guid then
            data.entryGUID = guid
            data.entryKind, data.entryID = Secret.GUIDEntry(guid)
        end
        local kind = data.entryKind
        if object then return kind == "GameObject" and data.entryID or nil end
        return CREATURES[kind] and data.entryID or nil
    end

    -- What a plate's custom parts and rules read, by the kind of change that marks it (Lifecycle's
    -- MarkValues). A token with no event of its own (combat, level, a module's token) is volatile:
    -- whatever reads it follows every change, as it always has. friendly is fixed by the layout.
    local READ_KINDS = { "health", "power", "threat", "cast", "target", "targeted", "interrupt" }
    local TOKEN_KINDS = {
        ["health"] = "health", ["health.max"] = "health", ["health.percent"] = "health", ["health.missing"] = "health",
        ["power"] = "power", ["power.max"] = "power", ["power.percent"] = "power",
        ["threat.percent"] = "threat", ["threat.lead"] = "threat", ["threat.raw"] = "threat", ["threat.hold"] = "threat",
        ["threat.leadpercent"] = "threat",
        ["threat.holding"] = "threat", ["threat.losing"] = "threat",
        ["threat.pulling"] = "threat", ["threat.other"] = "threat", ["threat.offtank"] = "threat",
        ["threat.loose"] = "threat",
        ["cast.active"] = "cast", ["cast.name"] = "cast", ["cast.interruptible"] = "cast", ["cast.interruptready"] = "interrupt",
        ["target"] = "target", ["unit.target"] = "targeted", ["unit.friendly"] = false,
        -- Not in READ_KINDS: a volatile set does not start the range checks or follow quest progress.
        ["you.hastarget"] = "targeted", ["unit.inrange"] = "range", ["quest.progress"] = "quest", ["quest.percent"] = "quest",
        ["range.known"] = "range", ["range.band"] = "range", ["range"] = "range", ["unit.behind"] = "behind",
        -- Your own flag follows UNIT_FACTION and PLAYER_FLAGS_CHANGED for the player (Lifecycle's UnitKinds).
        ["pvp.you"] = "pvpYou",
        ["combo"] = "combo",
        -- The Targeted by pass marks "targetedCount" when its count changes.
        ["targeted.count"] = "targetedCount",
        -- The Action icon pass marks "object" when what it read changes; IDs are fixed for the unit (a new unit is
        -- laid out again); quest marks follow the quest log ("quest", Lifecycle's UpdateQuest).
        ["object.kind"] = "object", ["object.unable"] = "object", ["interact.inrange"] = "object",
        ["object.id"] = false, ["unit.id"] = false, ["object.quest"] = "quest",
        -- A unit's creature type is fixed for it.
        ["unit.creature"] = false, ["creature"] = false,
        -- Its combat follows UNIT_FLAGS (Lifecycle's changes.UnitFlags marks "combat").
        ["unit.incombat"] = "combat",
        -- A kept line, a skill change or Cultivation's marks "object" (ObjectStatus' Follow and FollowHerbs).
        ["object.skill"] = "object", ["object.cangather"] = "object", ["object.cancultivate"] = "object",
    }
    local SOURCE_KINDS = {
        healthCurrent = "health", healthValue = "health", healthPercent = "health",
        powerCurrent = "power", powerValue = "power", powerPercent = "power",
        threatPercent = "threat", leadPercent = "threat", rawThreat = "threat", differential = "threat",
    }
    local BAR_KINDS = { healthPercent = "health", powerPercent = "power", threatPercent = "threat" }

    local function AddToken(set, token)
        local kind = TOKEN_KINDS[token]
        if kind == nil then set.volatile = true elseif kind then set[kind] = true end
        -- Not a kind: marks that you.hastarget itself is read (reads.hasTarget), and that the range's band is (the range
        -- pass then asks every spell: Range.Measure).
        if token == "you.hastarget" then set.hastarget = true end
        if token == "range.band" or token == "range" then set.rangeBand = true end
    end
    local function AddCondition(set, node)
        if type(node) ~= "table" then return end
        if node.token then AddToken(set, node.token) end
        if node.both then AddCondition(set, node.both[1]) AddCondition(set, node.both[2]) end
        if node.either then AddCondition(set, node.either[1]) AddCondition(set, node.either[2]) end
        AddCondition(set, node.negate)
        AddCondition(set, node.truth)
        AddCondition(set, node.left)
        AddCondition(set, node.right)
    end
    local function AddNodes(set, nodes)
        if type(nodes) ~= "table" then return end
        for _, node in ipairs(nodes) do
            if node.token then AddToken(set, node.token) end
            if node.branches then
                for _, branch in ipairs(node.branches) do
                    AddCondition(set, branch.condition)
                    AddNodes(set, branch.nodes)
                end
                AddNodes(set, node.otherwise)
            end
        end
    end
    -- A volatile set reads every kind in READ_KINDS, and keeps the others it names.
    local function Merge(into, set)
        if set.volatile then
            into.volatile = true
            for _, kind in ipairs(READ_KINDS) do into[kind] = true end
        end
        for kind in pairs(set) do into[kind] = true end
    end

    local function BuildReads(profile, layout)
        local reads = { values = {}, rules = {}, slots = {} }
        local keys = PS.ProfileSchema.VALUE_SLOT_COUNT
        for index = 1, keys do
            local key = "value" .. index
            local slot = profile.valueSlots and profile.valueSlots[key]
            local position = layout and layout[key]
            if type(slot) == "table" and not (position and position.visible == false) then
                local set = {}
                -- A bar or icon from a module's source (Core/ModuleSources.lua) reads its token: volatile.
                local moduleToken = PS.ModuleSources.SlotToken(slot)
                if moduleToken then
                    AddToken(set, moduleToken)
                elseif slot.kind == "bar" then
                    if BAR_KINDS[slot.source] then set[BAR_KINDS[slot.source]] = true end
                elseif slot.kind == "icon" and slot.tint == "threat" then
                    -- An image tinted by threat (Values.lua's PaintTint).
                    set.threat = true
                elseif not slot.kind and slot.source == "template" and slot.template then
                    -- A template that does not compile shows nothing, whatever changes.
                    AddNodes(set, (PS.Template.Compile(slot.template)))
                    reads.slots[key] = set
                elseif not slot.kind and SOURCE_KINDS[slot.source] then
                    set[SOURCE_KINDS[slot.source]] = true
                end
                Merge(reads.values, set)
            end
        end
        for _, list in pairs(profile.rules or {}) do
            for _, rule in ipairs(list) do
                -- A rule turned off reads nothing.
                if rule.enabled ~= false then
                    local set = {}
                    if rule.set == "blend" then set.health = true end
                    if type(rule.when) == "string" and rule.when:find("%S") then
                        local tree = PS.Template.CompileCondition(rule.when)
                        AddCondition(set, tree)
                    end
                    Merge(reads.rules, set)
                    reads.anyRules = true
                end
            end
        end
        -- Whether "is there a target at all" can change what the plate shows; the targeted kind
        -- alone changes only on the old and the new target's plates (Lifecycle's RefreshTargetState).
        local values, rules = reads.values, reads.rules
        -- Threat colours go on in the rules pass (Lifecycle's ApplyRules), so it follows threat (this design's parts).
        local threatColours = PS.ThreatColours
        if threatColours and threatColours.Enabled(type(PS.GetSettings) == "function" and PS.GetSettings() or nil, profile) then
            rules.threat = true
        end
        reads.hasTarget = (values.hastarget or rules.hastarget or values.volatile or rules.volatile) == true
        return reads
    end

    -- Built once per profile, layout and settings revision (a slot or rule is edited in place, and
    -- every edit bumps the revision), so plates share it. Kept per layout, then per profile: profiles
    -- that share a layout (enemies and enemy players without layout changes of their own) each keep
    -- theirs.
    local weakKeys = { __mode = "k" }
    local readsCache = setmetatable({}, weakKeys)
    function Readers.PlateReads(profile, layout, revision)
        if type(profile) ~= "table" or type(layout) ~= "table" then return nil end
        local byProfile = readsCache[layout]
        if not byProfile then
            byProfile = setmetatable({}, weakKeys)
            readsCache[layout] = byProfile
        end
        local entry = byProfile[profile]
        if not (entry and entry.revision == revision) then
            entry = { revision = revision, reads = BuildReads(profile, layout) }
            byProfile[profile] = entry
        end
        return entry.reads
    end

    -- One reader per plate, made once. Its cache holds for one plate update (the values render
    -- and the rules share it); Begin starts a new one. Whether a token was read is kept apart from
    -- its value, so a protected value is never compared with nil.
    function Readers.Begin(data)
        local reader = data.templateReader
        if reader then reader.stale = true end
    end

    function Readers.Get(data)
        local reader = data.templateReader
        if not reader then
            local known, values = {}, {}
            local function Read(token)
                -- A module's reader may name a token by an alias or its former name (Template.Resolve).
                token = Resolve(token)
                if not known[token] then
                    known[token] = true
                    local read = TEMPLATE_READERS[token]
                    if read then
                        values[token] = read(data, data.unit, Read)
                    elseif PS.Template.ReadExtension then
                        -- A token or fact another addon registered (Template.RegisterToken).
                        values[token] = PS.Template.ReadExtension(token, data.unit, Read)
                    end
                end
                return values[token]
            end
            reader = { known = known, values = values, read = Read, stale = false }
            data.templateReader = reader
        elseif reader.stale then
            local known, values = reader.known, reader.values
            for token in pairs(known) do known[token], values[token] = nil, nil end
            reader.stale = false
        end
        return reader.read
    end

    return Readers
end
