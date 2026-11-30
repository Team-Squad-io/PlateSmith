local _, PS = ...
local L = PS.L
local Secret = assert(PS.Secret, "PlateSmith Secret missing")
local Format = assert(PS.Format, "PlateSmith Format missing")

-- Threat text, its state colours and threat facts for plates and the threat windows. Readable
-- values are formatted in Lua; protected ones pass straight into Blizzard's
-- SetFormattedText / SetValue sinks without being compared or calculated.
local ThreatText = {}
PS.ThreatText = ThreatText

-- Whether you hold it (defined with the threat facts below).
local Holding

local function IsReadableNumber(value)
    return Secret.IsReadable(value) and type(value) == "number"
end

-- The gap is a kept target, hover, focus or group member's target read (the threat service's leadKept,
-- kept for the profile's threatKeptHold), not a live one: its text starts with "~" so it is never
-- shown as live, and it looks stale as threatKeptStyle says (dimmed, fading with age, or grey). The
-- percent on a mob you still hold after that hold (HoldPercent's last-seen figure) is marked the same way.
local KEPT_PREFIX = "~"
local function Kept(info)
    if type(info) ~= "table" then return false end
    if info.leadKept == true then return true end
    local _, lastSeen = ThreatText.HoldPercent(info)
    return lastSeen == true
end
ThreatText.Kept = Kept
ThreatText.KEPT_PREFIX = KEPT_PREFIX

local function Settings()
    local settings = type(PS.GetSettings) == "function" and PS.GetSettings() or nil
    return type(settings) == "table" and settings or nil
end
local KEPT_STYLES = { dim = true, fade = true, grey = true }
-- "Fade with age": from FADE_FROM to FADE_TO over the hold (FADE_UNTIL seconds while it is kept as
-- long as the mob lives). "Grey": this colour instead of the state's.
local FADE_FROM, FADE_TO, FADE_UNTIL = 0.85, 0.35, 30
local KEPT_GREY = { 0.62, 0.62, 0.62 }

function ThreatText.KeptStyle()
    local settings = Settings()
    local style = settings and settings.threatKeptStyle
    return KEPT_STYLES[style] and style or "dim"
end

function ThreatText.ShowKeptAge()
    local settings = Settings()
    return settings ~= nil and settings.threatKeptAge == true
end

-- Seconds since the kept gap was read (keptAt, a readable GetTime stamp), or nil.
local function KeptSeconds(info)
    if not Kept(info) or type(GetTime) ~= "function" then return nil end
    local at, now = info.keptAt, GetTime()
    if not IsReadableNumber(at) or not IsReadableNumber(now) then return nil end
    return math.max(0, now - at)
end

-- The kept gap's age in whole seconds, or nil when it is live or has no stamp.
function ThreatText.KeptAge(info)
    local seconds = KeptSeconds(info)
    return seconds and math.floor(seconds) or nil
end

-- The alpha a kept gap's text shows with: fading with age, dim (the threat windows pass theirs;
-- plates are not dimmed), else 1.
function ThreatText.KeptAlpha(info, dim)
    if not Kept(info) then return 1 end
    local style = ThreatText.KeptStyle()
    if style == "fade" then
        local service, span = PS.ThreatService, FADE_UNTIL
        if type(service) == "table" and type(service.KeptHold) == "function" then span = service.KeptHold() or FADE_UNTIL end
        local share = math.min(1, (KeptSeconds(info) or 0) / math.max(1, span))
        return FADE_FROM + (FADE_TO - FADE_FROM) * share
    end
    if style == "dim" and dim then return dim end
    return 1
end

-- Grey instead of the state colour: the kept gap's colour, or nil.
local function KeptGrey(info)
    if Kept(info) and ThreatText.KeptStyle() == "grey" then return KEPT_GREY end
    return nil
end

-- The text marked kept ("~"), with its age after it when the profile shows it ("~100%  +145  3s").
local function MarkKept(info, text)
    if text ~= "" and Kept(info) then
        local age = ThreatText.ShowKeptAge() and ThreatText.KeptAge(info)
        if age then return string.format("%s%s  %s", KEPT_PREFIX, text, string.format(L["%ds"], age)) end
        return KEPT_PREFIX .. text
    end
    return text
end

ThreatText.MarkKept = MarkKept

-- A sink format for a kept gap: "~" before it and, when shown, a trailing age slot (KeptAge).
local function KeptFormat(info, format)
    local age = ThreatText.ShowKeptAge() and ThreatText.KeptAge(info)
    if age then return KEPT_PREFIX .. format .. "  " .. L["%ds"], age end
    return KEPT_PREFIX .. format, nil
end

-- Readable percent and signed lead, or "" when neither is readable. signed: the percent with its sign.
function ThreatText.Readable(percent, lead, signed)
    return Format.Threat(percent, lead, signed) or ""
end

-- The percent shown on a mob you hold, as the profile's threatHoldPercent says (the game's own reads 100
-- whenever you are the target, whoever is close). ahead (the default): how far ahead of the next highest you
-- are, as a percentage of your threat, 100 less ThreatText.RunnerUpShare (83 when they have 17% of yours,
-- 100 alone, 20 or less losing, below 0 when they have more raw threat; maintainer, 2026-11-19: "100 - 17");
-- share: RunnerUpShare itself; signed: ahead, shown with its sign (+83%), and on a mob you do not hold your
-- percent less 100 (-20%: 20% short of pulling it; ReadablePercent). nil for game, when you do not hold it, or
-- when the numbers are hidden. Without a live or kept lead, the last one read while you still hold the same mob
-- (the threat service's heldLead; LastSeenShare), and true after it: the text marks it last-seen (Kept).
local HOLD_PERCENTS = { ahead = true, share = true, game = true, signed = true }
function ThreatText.HoldPercentMode()
    local settings = Settings()
    local mode = settings and settings.threatHoldPercent
    return HOLD_PERCENTS[mode] and mode or "ahead"
end

function ThreatText.HoldPercent(info)
    local mode = ThreatText.HoldPercentMode()
    if mode == "game" then return nil end
    local share, lastSeen = ThreatText.RunnerUpShare(info), nil
    if not share then
        share = ThreatText.LastSeenShare(info)
        if not share then return nil end
        lastSeen = true
    end
    return mode == "share" and share or 100 - share, lastSeen
end

-- The readable percent a threat text shows: HoldPercent while you hold the mob, else your percent (signed: less
-- 100 on a mob you do not hold). Returns it (nil when none) and whether it shows with its sign.
local function ReadablePercent(info)
    local signed = ThreatText.HoldPercentMode() == "signed"
    local held = ThreatText.HoldPercent(info)
    if held then return held, signed end
    if type(info.percent) == "number" then
        if signed and Holding(info) == false then return info.percent - 100, true end
        return info.percent, false
    end
    return nil, false
end

-- The percent a threat text or bar shows: HoldPercent, else the protected percent (for a sink only), else
-- ReadablePercent. Returns the value, whether there is one, and whether it shows with its sign (readable then).
function ThreatText.ShownPercent(info)
    if type(info) ~= "table" then return nil, false, false end
    local held = ThreatText.HoldPercent(info)
    if held then return held, true, ThreatText.HoldPercentMode() == "signed" end
    if info.hasOpaquePercent then return info.percentOpaque, true, false end
    local readable, signed = ReadablePercent(info)
    if readable then return readable, true, signed end
    return nil, false, false
end

-- Everything readable in a threat record, falling back to "YOU" while solo.
function ThreatText.Record(info)
    if type(info) ~= "table" then return "" end
    local percent, signed = ReadablePercent(info)
    local value = ThreatText.Readable(percent, info.lead, signed)
    if value ~= "" then return MarkKept(info, value) end
    local parts = {}
    if percent then parts[#parts + 1] = (signed and Format.SignedPercent or Format.Percent)(percent) end
    -- L: the lead percentage, T: raw threat.
    if type(info.leadPercent) == "number" then
        parts[#parts + 1] = string.format(L["L%s"], Format.Percent(info.leadPercent))
    end
    if type(info.rawThreat) == "number" then parts[#parts + 1] = string.format(L["T%s"], Format.Abbreviate(info.rawThreat)) end
    if #parts > 0 then return table.concat(parts, "  ") end
    if info.selfHolds then return L["YOU"] end
    return ""
end

-- Raw threat abbreviated for display (1.2k): Blizzard's abbreviation takes a protected value.
-- Returns the text or protected text, and whether there is one.
local function SinkRawThreat(info)
    local value
    if info.hasOpaqueRawThreat then
        value = info.rawThreatOpaque
    else
        value = info.rawThreat
        if value == nil then return nil, false end
    end
    local formatter = type(AbbreviateNumbers) == "function" and AbbreviateNumbers
        or type(AbbreviateLargeNumbers) == "function" and AbbreviateLargeNumbers or nil
    if formatter then
        local ok, abbreviated = pcall(formatter, value)
        if ok and Secret.IsSecret(abbreviated) then return abbreviated, true end
        if ok and Secret.IsReadable(abbreviated) and abbreviated ~= nil then return abbreviated, true end
    end
    if not info.hasOpaqueRawThreat and type(value) == "number" then return Format.Abbreviate(value), true end
    return nil, false
end

ThreatText.SinkRawThreat = SinkRawThreat

-- The signed gap the threat windows show (PS.Threat.GetGap) for unit (+125, -800): a plain
-- readable number, or nil when there is none.
function ThreatText.Gap(unit)
    local threat = PS.Threat
    if type(threat) ~= "table" or type(threat.GetGap) ~= "function" or type(unit) ~= "string" then return nil end
    local ok, gap = pcall(threat.GetGap, unit)
    if ok and Secret.IsReadable(gap) and type(gap) == "number" then return gap end
end

-- Formats by [percent][lead][raw]: lead 1 is the lead percentage (L), 2 the signed gap; T is raw
-- threat. Translated as whole format strings, so a locale can change the prefixes.
local SINK_FORMATS = {
    [true] = {
        [0] = { [true] = L["%.0f%%  T%s"], [false] = "%.0f%%" },
        [1] = { [true] = L["%.0f%%  L%.0f%%  T%s"], [false] = L["%.0f%%  L%.0f%%"] },
        [2] = { [true] = L["%.0f%%  %+.0f  T%s"], [false] = "%.0f%%  %+.0f" },
    },
    [false] = {
        [0] = { [true] = L["T%s"] },
        [1] = { [true] = L["L%.0f%%  T%s"], [false] = L["L%.0f%%"] },
        [2] = { [true] = L["%+.0f  T%s"], [false] = "%+.0f" },
    },
}

-- SetFormattedText with count values (possibly protected), then the age when there is one.
local function SinkCall(fontString, format, age, count, a, b, c)
    local set = fontString.SetFormattedText
    if count == 1 then
        if age then return pcall(set, fontString, format, a, age) end
        return pcall(set, fontString, format, a)
    elseif count == 2 then
        if age then return pcall(set, fontString, format, a, b, age) end
        return pcall(set, fontString, format, a, b)
    end
    if age then return pcall(set, fontString, format, a, b, c, age) end
    return pcall(set, fontString, format, a, b, c)
end

local function ApplySinkText(fontString, info, gap)
    -- ShownPercent returns opaque values without and/or: that would test a protected value's truthiness.
    local percent, hasPercent = ThreatText.ShownPercent(info)
    local lead = info.leadPercent
    local leadKind = 0
    if gap ~= nil then
        lead, leadKind = gap, 2
    elseif type(info.leadPercent) == "number" or info.hasOpaqueLeadPercent then
        if info.hasOpaqueLeadPercent then lead = info.leadPercentOpaque end
        leadKind = 1
    end
    local raw, hasRaw = SinkRawThreat(info)
    local format = SINK_FORMATS[hasPercent][leadKind][hasRaw]
    if not format then return false end
    local age
    if leadKind == 2 and Kept(info) then format, age = KeptFormat(info, format) end
    local ok
    if hasPercent and leadKind > 0 and hasRaw then
        ok = SinkCall(fontString, format, age, 3, percent, lead, raw)
    elseif hasPercent and leadKind > 0 then
        ok = SinkCall(fontString, format, age, 2, percent, lead)
    elseif hasPercent and hasRaw then
        ok = SinkCall(fontString, format, age, 2, percent, raw)
    elseif leadKind > 0 and hasRaw then
        ok = SinkCall(fontString, format, age, 2, lead, raw)
    elseif hasPercent then
        ok = SinkCall(fontString, format, age, 1, percent)
    elseif leadKind > 0 then
        ok = SinkCall(fontString, format, age, 1, lead)
    else
        ok = SinkCall(fontString, format, age, 1, raw)
    end
    return ok == true
end

-- The lead percentage and raw threat forms (L…%, T…), for the "detailed" threat text.
local function ApplyDetailed(fontString, info, gap)
    local percent, signed = ReadablePercent(info)
    local readable = ThreatText.Readable(percent, info.lead, signed)
    if readable ~= "" then
        fontString:SetText(MarkKept(info, readable))
        return "readable"
    end
    if type(fontString.SetFormattedText) == "function" and ApplySinkText(fontString, info, gap) then
        return (info.hasOpaquePercent or info.hasOpaqueLeadPercent or info.hasOpaqueRawThreat)
            and "direct-sink" or "fallback"
    end
    fontString:SetText(ThreatText.Record(info))
    return info.selfHolds and "hold" or "empty"
end

-- "% and gap" (and "% only" without the gap): your threat % and the signed gap the threat windows
-- show (+145, -230). The gap is only ever a readable number; a protected percent goes into the
-- format sink, and with no readable gap only the percent shows.
-- Settings › Experimental (Solo hover gap): the threat service's curve gap (raw x 1.1 evaluated by a
-- client curve, possibly protected) beside the percent, straight into the sink. False when there is
-- none or the client refuses it, and the caller shows what it would have.
-- gapOnly: the curve gap alone (Gap only), no percent needed.
local function ApplyCurveGap(fontString, info, gapOnly)
    if info.hasCurveLead ~= true or type(fontString.SetFormattedText) ~= "function" then return false end
    local shown
    if gapOnly then
        shown = pcall(fontString.SetFormattedText, fontString, "%+.0f", info.curveLeadOpaque)
    else
        local percent, hasPercent, signed = ThreatText.ShownPercent(info)
        if not hasPercent then return false end
        shown = pcall(fontString.SetFormattedText, fontString, signed and "%+.0f%%  %+.0f" or "%.0f%%  %+.0f", percent,
            info.curveLeadOpaque)
    end
    -- For /ps diagnose's experimental section (readable words and counts only).
    info.curveState = shown and "shown" or "display-refused"
    local stats = type(PS.ThreatService) == "table" and PS.ThreatService.curveStats
    if shown and type(stats) == "table" then stats.shown, stats.state = stats.shown + 1, "shown" end
    return shown
end

-- gapOnly ("Gap only"): the signed gap alone (+1.2k, -300); where the gap is unknown (the game keeps it private) it
-- shows what "% and gap" shows then: the percent, or YOU, or nothing.
local function ApplyPercentGap(fontString, info, gap, withGap, gapOnly)
    local lead
    if withGap then
        if IsReadableNumber(gap) then lead = gap elseif IsReadableNumber(info.lead) then lead = info.lead end
    end
    if withGap and (lead == nil or Kept(info)) and ApplyCurveGap(fontString, info, gapOnly) then return "curve-sink" end
    if gapOnly and lead ~= nil then
        fontString:SetText(MarkKept(info, Format.SignedLead(lead)))
        return "readable"
    end
    local percent, signed = ReadablePercent(info)
    if percent or (lead ~= nil and not info.hasOpaquePercent) then
        local text = Format.Threat(percent, lead, signed) or ""
        -- Kept: a kept gap, or the last-seen percent on a mob you still hold (HoldPercent).
        fontString:SetText(MarkKept(info, text))
        return "readable"
    end
    if info.hasOpaquePercent and type(fontString.SetFormattedText) == "function" then
        local ok
        if lead ~= nil then
            local format, age = "%.0f%%  %s", nil
            if Kept(info) then format, age = KeptFormat(info, format) end
            ok = SinkCall(fontString, format, age, 2, info.percentOpaque, Format.SignedLead(lead))
        else
            ok = pcall(fontString.SetFormattedText, fontString, "%.0f%%", info.percentOpaque)
        end
        if ok then return "direct-sink" end
    end
    fontString:SetText(info.selfHolds and L["YOU"] or "")
    return info.selfHolds and "hold" or "empty"
end

ThreatText.FORMATS = { gap = true, gapOnly = true, percent = true, detailed = true }

-- The threat text format the profile chose (Schema's threatTextFormat), "gap" by default.
function ThreatText.Format()
    local settings = type(PS.GetSettings) == "function" and PS.GetSettings() or nil
    local format = settings and settings.threatTextFormat
    return ThreatText.FORMATS[format] and format or "gap"
end

-- Returns how the text was produced: readable, direct-sink, fallback, hold, or empty. gap
-- (optional, from ThreatText.Gap) is the signed gap; format (optional) overrides the profile's.
-- Texts showing a kept gap whose look changes with its age (the age shown, or fading), refreshed
-- once a second by one ticker entry that sleeps while there are none. fontString.threatKeptRefresh
-- (a threat window's cell) redraws it; a plate's text is written again with its state colour.
local KEPT_TICKER = "threat.kept-age"
local keptWatch = setmetatable({}, { __mode = "k" })
local keptGaps = setmetatable({}, { __mode = "k" })
ThreatText._keptWatch = keptWatch

local function Watch(fontString, info, gap)
    if Kept(info) and (ThreatText.ShowKeptAge() or ThreatText.KeptStyle() == "fade") then
        if not keptWatch[fontString] and not PS.Ticker.IsEnabled(KEPT_TICKER) then PS.Ticker.SetEnabled(KEPT_TICKER, true) end
        keptWatch[fontString], keptGaps[fontString] = info, gap
    elseif keptWatch[fontString] then
        keptWatch[fontString], keptGaps[fontString] = nil, nil
    end
end

-- A text that no longer shows a threat record (cleared, or showing another unit's).
function ThreatText.Forget(fontString)
    if fontString and keptWatch[fontString] then keptWatch[fontString], keptGaps[fontString] = nil, nil end
end

function ThreatText.Apply(fontString, info, gap, format)
    if not fontString or type(info) ~= "table" then
        ThreatText.Forget(fontString)
        return "empty"
    end
    format = ThreatText.FORMATS[format] and format or ThreatText.Format()
    Watch(fontString, info, gap)
    if format == "detailed" then return ApplyDetailed(fontString, info, gap) end
    return ApplyPercentGap(fontString, info, gap, format == "gap" or format == "gapOnly", format == "gapOnly")
end

local function RefreshPlateKept(fontString, info, gap)
    ThreatText.Apply(fontString, info, gap)
    ThreatText.ApplyStateColour(fontString, info)
end

PS.Ticker.Register(KEPT_TICKER, 1, function()
    for fontString, info in pairs(keptWatch) do
        local visible = not fontString.IsVisible or fontString:IsVisible()
        if visible and Kept(info) then
            (fontString.threatKeptRefresh or RefreshPlateKept)(fontString, info, keptGaps[fontString])
        else
            keptWatch[fontString], keptGaps[fontString] = nil, nil
        end
    end
    if next(keptWatch) == nil then PS.Ticker.SetEnabled(KEPT_TICKER, false) end
end)
PS.Ticker.SetEnabled(KEPT_TICKER, false)

-- Threat facts, three-valued: true, false, or nil (unknown), from an engaged threat record (only
-- readable values are stored on it). Thresholds follow the threat windows' melee rule (a mob
-- changes target at 110% of its holder's threat): losing while someone else has 80% of your
-- threat or more (or more raw threat than you, status 2), pulling from 90% of the pull threshold
-- (or status 1). Rules read them (TemplateReaders) and the threat text is coloured by them.
-- LOSING_SHARE was 0.9 until 1.4.3: a lead of a tenth of your threat or less, which one big hit skipped, so the tank's
-- losing colour seldom showed (maintainer, 2026-11-17: "80% of my threat").
local LOSING_SHARE, PULLING_PERCENT = 0.8, 90
-- Whether the holder the threat service matched (targetUnit) is you: the roster's answer
-- (targetIsPlayer; in a raid your token is "raidN", so the token alone cannot say), else the
-- "player" token itself. nil without a matched holder, or when the client would not say.
local function HolderIsYou(info)
    if type(info.targetUnit) ~= "string" then return nil end
    local you = info.targetIsPlayer
    if you == true or you == false then return you end
    if info.targetUnit == "player" then return true end
    return nil
end
-- Whether you hold it: isTanking; without it the threat status (2 or 3 is tanking), else the
-- scaled percent (100 while you tank it, below 100 otherwise), else the mob's own target as the
-- threat service matched it to the group (HolderIsYou). Outdoors a mob you do
-- not target has protected threat but a readable target, which is what the threat text and windows
-- show for it (YOU, TANK). The record keeps only readable values (the threat service's kept read
-- included, for its hold), so nil means none of them is readable.
Holding = function(info)
    if info.playerThreatNoEntry == true then return false end
    local tanking = info.tanking
    if tanking == true or tanking == false then return tanking end
    local status, percent = info.status, info.percent
    if type(status) == "number" then return status >= 2 end
    if type(percent) == "number" then return percent >= 100 end
    return HolderIsYou(info)
end

-- While you hold the mob: the next highest's threat as a percentage of yours (0 alone on its table;
-- above 100 when someone has more raw threat but not the 110% to take it), from the tank lead, your
-- margin before they reach 110% of your threat (lead = raw x 1.1 - theirs). The threat text shows
-- it or 100 less it (HoldPercent) instead of the game's percent, which reads 100 whenever you are the
-- target, and LOSING is it reaching LOSING_SHARE. nil when you do not hold it or the numbers are hidden.
local function Share(raw, lead)
    if type(raw) ~= "number" or type(lead) ~= "number" or raw <= 0 then return nil end
    return math.max(0, (raw * 1.1 - lead) * 100 / raw)
end

function ThreatText.RunnerUpShare(info)
    if type(info) ~= "table" or info.leadKind ~= "tank" or Holding(info) ~= true then return nil end
    -- A kept lead goes with the raw threat read beside it (the service's keptRaw).
    local raw = info.rawThreat
    if info.leadKept == true then raw = info.keptRaw end
    return Share(raw, info.lead)
end

-- RunnerUpShare from the last lead read on this mob (the threat service's heldLead and heldRaw, kept while you
-- hold it), for the percent alone once the gap is gone: never live, so LOSING does not read it.
function ThreatText.LastSeenShare(info)
    if type(info) ~= "table" or info.lead ~= nil or info.heldSerial == nil or info.heldSerial ~= info.serial
        or Holding(info) ~= true then
        return nil
    end
    return Share(info.heldRaw, info.heldLead)
end

local THREAT_FACTS = {
    holding = Holding,
    -- Someone at LOSING_SHARE of your threat or more (RunnerUpShare; the 1e-9 absorbs float error
    -- at exactly the share).
    losing = function(info)
        local holding = Holding(info)
        if holding ~= true then return holding end
        if info.status == 2 then return true end
        local share = ThreatText.RunnerUpShare(info)
        if share then return share >= LOSING_SHARE * 100 - 1e-9 end
        if info.status == 3 then return false end
    end,
    pulling = function(info)
        local holding = Holding(info)
        if holding == true or info.playerThreatNoEntry == true then return false end
        if info.status == 1 then return true end
        if holding == nil then return nil end
        if type(info.percent) == "number" then return info.percent >= PULLING_PERCENT end
        if info.status == 0 then return false end
    end,
    other = function(info)
        local holding = Holding(info)
        if holding == true then return false end
        if holding == false and info.playerThreatNoEntry ~= true then return true end
        -- No threat of your own on it: held by someone else only if a group member holds it.
        if HolderIsYou(info) == false then return true end
        if holding == false then return false end
    end,
    -- Held by another tank in your group (the mob's target has the tank role).
    offtank = function(info)
        if Holding(info) == true then return false end
        if info.holdState == "TANK" and type(info.targetUnit) == "string" then
            local you = HolderIsYou(info)
            if you == nil then return nil end
            return not you
        end
        if info.holdState == "YOU" or info.holdState == "LOOSE" or info.holdState == "IDLE" then return false end
    end,
    -- The threat service's LOOSE (Service.lua's SetHolder and SetHold): held by someone who is not a tank (you too,
    -- in a group, as a damage dealer or healer), or by someone outside the group. The Tank window's LOOSE, rules'
    -- threat.loose and the Loose mark all read it here. UNKNOWN (the service could not say) is unknown, never loose.
    loose = function(info)
        local hold = info.holdState
        if hold == "LOOSE" then return true end
        if hold == "TANK" or hold == "YOU" or hold == "IDLE" then return false end
    end,
}
ThreatText.Facts = THREAT_FACTS

-- Standard and colour-blind palettes; the lead sign and "YOU" carry the same meaning as the colour.
local palettes = {
    standard = { hold = { 0.25, 1, 0.3 }, losing = { 1, 0.2, 0.15 }, warning = { 1, 0.62, 0.1 }, neutral = { 1, 0.9, 0.35 } },
    colourblind = { hold = { 0.35, 0.7, 1 }, losing = { 1, 0.5, 0.05 }, warning = { 1, 0.85, 0.2 }, neutral = { 0.9, 0.9, 0.9 } },
}

-- The colorblindMode CVar, read at most once per frame: every plate and window asks each tick.
local colourBlindCVar, colourBlindReadAt
local function CVarColourBlind()
    local now = type(GetTime) == "function" and GetTime() or nil
    if now == nil or now ~= colourBlindReadAt then
        local ok, mode = false, nil
        if type(GetCVar) == "function" then ok, mode = pcall(GetCVar, "colorblindMode") end
        colourBlindCVar = ok and Secret.IsReadable(mode) and tostring(mode) == "1"
        colourBlindReadAt = now
    end
    return colourBlindCVar
end

-- colourBlind forces the colour-blind palette (Studio's own option).
function ThreatText.Palette(colourBlind)
    if colourBlind then return palettes.colourblind end
    local settings = type(PS.GetSettings) == "function" and PS.GetSettings() or nil
    local choice = settings and settings.threatPalette or "auto"
    if choice == "auto" then choice = CVarColourBlind() and "colourblind" or "standard" end
    return palettes[choice] or palettes.standard
end

-- The threat text's colour by state, in the threat windows' palette (the colour-blind one with
-- that setting): you hold it (hold), you are losing it or close to pulling it (warning), someone
-- else holds it (losing). A state the client withholds changes nothing: neutral, never a guess.
local function StatePaletteColour(info, palette)
    if type(info) ~= "table" then return palette.neutral end
    local grey = KeptGrey(info)
    if grey then return grey end
    if THREAT_FACTS.losing(info) == true or THREAT_FACTS.pulling(info) == true then return palette.warning end
    if Holding(info) == true or info.selfHolds == true then return palette.hold end
    if THREAT_FACTS.other(info) == true then return palette.losing end
    return palette.neutral
end

function ThreatText.StateColour(info, colourBlind)
    local colour = StatePaletteColour(info, ThreatText.Palette(colourBlind))
    return colour[1], colour[2], colour[3]
end

-- One step of a colour fold inside the client (Secret.Pick): colour when the flag (possibly
-- protected) is true, else r, g, b (themselves possibly protected, from an earlier step). True and
-- the new r, g, b (for sinks only), or false when the client has no such sink.
local function FoldColour(flag, colour, r, g, b)
    return Secret.PickColour(flag, colour[1], colour[2], colour[3], r, g, b)
end
ThreatText.FoldColour = FoldColour

-- Whether only a protected "are you holding it" answer is known: the record keeps the client's
-- flag (tankingOpaque) for sinks while its readable tanking is unknown.
local function OnlyOpaqueHolding(info)
    return type(info) == "table" and info.hasOpaqueTanking == true and info.tanking == nil
        and info.playerThreatNoEntry ~= true
end

-- The plate's threat text colour (StateColour) set on region. When nothing readable says who holds
-- it, the group's protected "holding it" answers (the threat service's holdFlags; yours first when
-- holdFlagsHaveSelf) are folded in the client: yours gives the hold colour, anyone else's (or, with
-- yours, none) the colour for someone else holding it, none of others' neutral. A kept gap fading with age takes its
-- alpha in the colour, so a rule's or the plate's own alpha on the text is left alone.
function ThreatText.ApplyStateColour(region, info, colourBlind)
    local palette = ThreatText.Palette(colourBlind)
    local colour = StatePaletteColour(info, palette)
    local alpha = ThreatText.KeptAlpha(info)
    if alpha == 1 then alpha = nil end
    local count = type(info) == "table" and info.holdFlagCount or 0
    if colour == palette.neutral and type(count) == "number" and count > 0 then
        local flags, own = info.holdFlags, info.holdFlagsHaveSelf == true
        -- With your own answer, not holding it means someone else does (as Threat colours fold it).
        local base = own and palette.losing or colour
        local ok, r, g, b = true, base[1], base[2], base[3]
        for index = own and 2 or 1, count do
            ok, r, g, b = FoldColour(flags[index], palette.losing, r, g, b)
            if not ok then break end
        end
        if ok and own then ok, r, g, b = FoldColour(flags[1], palette.hold, r, g, b) end
        if ok and alpha and pcall(region.SetTextColor, region, r, g, b, alpha) then return end
        if ok and not alpha and pcall(region.SetTextColor, region, r, g, b) then return end
    end
    if alpha then
        region:SetTextColor(colour[1], colour[2], colour[3], alpha)
    else
        region:SetTextColor(colour[1], colour[2], colour[3])
    end
end

-- A threat window row's colour from readable facts (Threat/Meter.lua): you hold it but someone is
-- about to pull it (warning, as on plates), you hold it (hold), someone else is ahead of you
-- (losing), close to pulling it (warning). holding overrides the record's own answer.
local function RowPaletteColour(info, palette, holding)
    local grey = KeptGrey(info)
    if grey then return grey end
    if holding == nil then holding = info.tanking == true end
    if holding and THREAT_FACTS.losing(info) == true then return palette.warning end
    if holding or info.selfHolds == true then return palette.hold end
    if type(info.lead) == "number" and info.lead < 0 then return palette.losing end
    if type(info.percent) == "number" and info.percent >= 80 then return palette.warning end
    return palette.neutral
end

function ThreatText.Colour(info)
    local colour = RowPaletteColour(info, ThreatText.Palette())
    return colour[1], colour[2], colour[3]
end

-- A row's threat text coloured (Colour); with only a protected "are you holding it" answer, the
-- client's sink picks between the holding colour and the one it would have otherwise.
function ThreatText.ApplyColour(region, info)
    local palette = ThreatText.Palette()
    if OnlyOpaqueHolding(info) and not KeptGrey(info) then
        local otherwise = RowPaletteColour(info, palette, false)
        local ok, r, g, b = FoldColour(info.tankingOpaque, palette.hold, otherwise[1], otherwise[2], otherwise[3])
        if ok and pcall(region.SetTextColor, region, r, g, b) then return end
    end
    local colour = RowPaletteColour(info, palette)
    region:SetTextColor(colour[1], colour[2], colour[3])
end
