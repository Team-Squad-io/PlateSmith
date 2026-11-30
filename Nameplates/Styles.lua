-- Part styles and layering on owned plates: fonts, text boxes, bar borders, rule and blend
-- colours, the cast bar's own colour, and each part's frame level from the layout's drawing order.
local _, PS = ...
local S = assert(PS.ProfileSchema, "PlateSmith ProfileSchema missing")

-- Blend by health (a rule's set = "blend"; Schema turns an older style gradient into one): a colour between
-- stops { at = 0..100, colour = { r, g, b } }, sorted by at, by a readable health %. Below the
-- first stop is its colour, above the last the last's. Returns r, g, b, or nothing for a
-- protected or missing percentage or no stops (the part keeps its own colour). Studio's preview
-- uses the same blend.
local Blend = {}
PS.StyleBlend = Blend
local IsReadable = PS.Secret.IsReadable

local function IsStop(stop)
    if type(stop) ~= "table" then return false end
    local colour = stop.colour
    return type(stop.at) == "number" and type(colour) == "table" and type(colour.r) == "number"
        and type(colour.g) == "number" and type(colour.b) == "number"
end

function Blend.Colour(stops, percent)
    if type(stops) ~= "table" or not IsReadable(percent) or type(percent) ~= "number" then return nil end
    local count = #stops
    if count == 0 then return nil end
    for index = 1, count do
        if not IsStop(stops[index]) then return nil end
    end
    local first = stops[1]
    if percent <= first.at then return first.colour.r, first.colour.g, first.colour.b end
    for index = 2, count do
        local low, high = stops[index - 1], stops[index]
        if percent <= high.at then
            local span = high.at - low.at
            local along = span > 0 and (percent - low.at) / span or 1
            local from, to = low.colour, high.colour
            return from.r + (to.r - from.r) * along, from.g + (to.g - from.g) * along, from.b + (to.b - from.b) * along
        end
    end
    local last = stops[count].colour
    return last.r, last.g, last.b
end

-- Which of a part's rules apply, for the plates (Lifecycle's ApplyPartRules) and Studio's preview (Test values,
-- "Preview as if every condition is true") alike, so the two never disagree. In list order, of the rules that hold:
-- the last that sets colour (a colour, or a blend by health) sets it, the last opacity rule the opacity, and any
-- hide rule hides. A rule turned off never applies; an empty or blank condition always holds; forced makes every
-- condition that compiles hold. read(token) gives the facts. No tables are made: this runs in a plate's flush.
local Rules = {}
PS.StyleRules = Rules

function Rules.Holds(when, read, forced)
    if when == nil or (type(when) == "string" and not when:find("%S")) then return true end
    local tree = PS.Template.CompileCondition(when)
    if tree == nil then return false end
    return forced == true or PS.Template.Test(tree, read)
end

-- colourRule (nil: none), alpha (nil: none), hide (true or nil), after: the index after colourRule (1 with none),
-- where colour rules a fold may still pick from begin (Lifecycle).
function Rules.Resolve(list, read, forced)
    local colourRule, alpha, hide, after = nil, nil, nil, 1
    for index, rule in ipairs(list) do
        if rule.enabled ~= false and Rules.Holds(rule.when, read, forced) then
            local set = rule.set
            if set == "colour" or set == "blend" then colourRule, after = rule, index + 1
            elseif set == "alpha" then alpha = rule.alpha
            elseif set == "hide" then hide = true end
        end
    end
    return colourRule, alpha, hide, after
end

-- A colour rule's r, g, b: its colour, or its blend at read's health %; nothing for a protected or missing %.
-- A Class colour rule (colourSource "class") asks class(owner) for the unit's class colour: r, g, b and whether
-- they were picked inside the client (folded: possibly protected, for a setter only); nothing without one. A Set
-- difficulty colour rule (colourSource "difficulty") takes the game's colour for read's level (PlateColours'
-- LevelDifficulty); nothing for a level that is not readable, so the part keeps its own colour.
function Rules.Colour(rule, read, class, owner)
    if rule.set == "colour" then
        if rule.colourSource == "class" then
            if class then return class(owner) end
            return nil
        end
        if rule.colourSource == "difficulty" then return PS.PlateColours.LevelDifficultyChannels(read("level")) end
        local colour = rule.colour
        if type(colour) == "table" then return colour.r, colour.g, colour.b end
        return nil
    end
    return Blend.Colour(rule.stops, read("health.percent"))
end

-- A text's box drawn rounded (style boxShape): Blizzard's own nameplate level box, nine-sliced by the
-- client to the box's size, on a texture over frame made the first time it is wanted. Rounded returns
-- true while it shows, false when it is not wanted or the client lacks the atlas (the caller then draws
-- the square box). Studio's preview uses it too.
local StyleBox = { ROUNDED_ATLAS = "ui-hud-nameplates-levelindicator" }
PS.StyleBox = StyleBox

function StyleBox.Rounded(frame, wanted)
    local art = frame.plateSmithRounded
    if not wanted then
        if art then art:Hide() end
        return false
    end
    if art == nil then
        local texture = frame:CreateTexture(nil, "BACKGROUND")
        texture:SetAllPoints(frame)
        local ok, result = false, nil
        if texture.SetAtlas then ok, result = pcall(texture.SetAtlas, texture, StyleBox.ROUNDED_ATLAS) end
        art = (ok and result ~= false) and texture or false
        if not art then texture:Hide() end
        frame.plateSmithRounded = art
    end
    if not art then return false end
    art:Show()
    return true
end

-- A readable positive number from a region's getter, else nil.
local function Measure(region, method)
    local value = region and PS.Secret.ReadNumber(region, method)
    if type(value) == "number" and value > 0 then return value end
    return nil
end

-- A text's line height in box's units: its font's size times its text scale (never its string, whose size
-- the client may keep secret), or nil.
local function LineHeight(text, box)
    if not (text and text.GetFont) then return nil end
    local ok, _, size = pcall(text.GetFont, text)
    if not (ok and PS.Secret.IsReadable(size) and type(size) == "number" and size > 0) then return nil end
    local textScale = Measure(text, "GetTextScale") or 1
    -- A text without its own effective scale: its frame's times its own scale.
    local from = Measure(text, "GetEffectiveScale")
    if not from then
        local frame = text.GetParent and text:GetParent()
        from = frame and Measure(frame, "GetEffectiveScale")
        from = from and from * (Measure(text, "GetScale") or 1)
    end
    local to = Measure(box, "GetEffectiveScale")
    if not (from and to) then return nil end
    return size * textScale * from / to
end

-- A boxed level keeps a two-digit width, so "9" sits in as wide a box as "60": text (the level's FontString) is
-- given the width "00" takes in its own font, centred, while content (what was written to it) is readable and at
-- most two characters; longer, protected or unknown content, or no box (boxed false), keeps its own width. The
-- width is measured on a hidden ruler of our own text, never on the level's string.
local ruler
function StyleBox.MinWidth(text, content, boxed)
    if not (text and text.SetWidth and text.GetFont) then return end
    text.plateSmithMinContent = content
    local width
    if boxed and PS.Secret.IsReadable(content) and (type(content) == "string" or type(content) == "number") then
        local plain = tostring(content):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        if #plain <= 2 and not plain:find("|", 1, true) then
            local ok, font, size, flags = pcall(text.GetFont, text)
            if ok and PS.Secret.IsReadable(font) and PS.Secret.IsReadable(size) and font and type(size) == "number" then
                ruler = ruler or (type(CreateFrame) == "function" and CreateFrame("Frame"):CreateFontString(nil, "OVERLAY"))
                if ruler and pcall(ruler.SetFont, ruler, font, size, flags) then
                    ruler:Hide()
                    ruler:SetText("00")
                    local measured = Measure(ruler, "GetStringWidth")
                    width = measured and math.ceil(measured) or nil
                end
            end
        end
    end
    if text.plateSmithMinWidth == width then return end
    text.plateSmithMinWidth = width
    text:SetWidth(width or 0)
    if width and text.SetJustifyH then text:SetJustifyH("CENTER") end
end

-- Places a text's box (the plates' and Studio's preview): Padding round the text; with boxHeight "parent", as tall
-- as parent (the part the text is pinned to) drawn with a border of parentBorder px round it (a bar's style border), but
-- never shorter than the text's line and Padding, centred on the text with Padding at its sides. Where a size cannot
-- be read the box keeps the padded text's.
function StyleBox.Place(box, text, style, parent, parentBorder)
    local padding = style.padding or S.STYLE_DEFAULTS.padding
    box:ClearAllPoints()
    local height = style.boxHeight == "parent" and parent and Measure(parent, "GetHeight")
    local parentScale, boxScale = Measure(parent, "GetEffectiveScale"), Measure(box, "GetEffectiveScale")
    local line = height and LineHeight(text, box)
    if height and parentScale and boxScale and line then
        height = math.max((height + 2 * (parentBorder or 0)) * parentScale / boxScale, line + 2 * padding)
        box:SetPoint("LEFT", text, "LEFT", -padding, 0)
        box:SetPoint("RIGHT", text, "RIGHT", padding, 0)
        box:SetHeight(height)
        return
    end
    box:SetPoint("TOPLEFT", text, "TOPLEFT", -padding, padding)
    box:SetPoint("BOTTOMRIGHT", text, "BOTTOMRIGHT", padding, -padding)
end

PS._CreatePlateStyles = function(context)
    local ApplyNameplateFont = context.ApplyNameplateFont
    local Styles = {}

    local EMPTY = {}
    local BAR_BACKGROUND = S.STYLE_DEFAULTS.background
    local DEFAULT_BOX_FILL = S.STYLE_DEFAULTS.boxColour
    local DEFAULT_BOX_EDGE = S.STYLE_DEFAULTS.boxBorder
    local DEFAULT_BAR_EDGE = { r = 0, g = 0, b = 0, a = 1 }

    -- Custom part keys (value1..valueN), in order and as a set, so hot paths never match patterns.
    local VALUE_KEYS, IS_VALUE_KEY = {}, {}
    for index = 1, S.VALUE_SLOT_COUNT do
        VALUE_KEYS[index] = "value" .. index
        IS_VALUE_KEY[VALUE_KEYS[index]] = true
    end
    Styles.VALUE_KEYS, Styles.IS_VALUE_KEY, Styles.EMPTY = VALUE_KEYS, IS_VALUE_KEY, EMPTY

    local function PartStyle(data, key)
        local styles = data.profile and data.profile.styles
        return styles and styles[key]
    end

    -- The layout's drawing order (Schema's DrawOrder), once per layout table.
    local drawOrderCache = setmetatable({}, { __mode = "k" })
    local function DrawOrder(layout)
        local order = drawOrderCache[layout]
        if not order then
            local rank, count = S.DrawOrder(layout)
            order = { rank = rank, count = count }
            drawOrderCache[layout] = order
        end
        return order
    end

    -- A part's frame level over the plate: the front of the drawing order is highest. A value set
    -- to Behind sits under the plate's bars.
    local function LayerLevel(data, key)
        local order = DrawOrder(data.layout)
        local base = data.overlay:GetFrameLevel()
        local slot = IS_VALUE_KEY[key] and data.profile.valueSlots[key]
        if slot and slot.layer ~= "front" then return math.max(0, base - 1) end
        local rank = order.rank[key] or order.count
        local level = base + 1 + order.count - rank
        -- One level kept free just above the health bar for its incoming heals (HealPrediction.Level): every part in
        -- front of it sits one higher.
        local health = order.rank.health
        if health and rank < health then level = level + 1 end
        -- Combo points on the health bar's bottom edge straddle it and what is stacked under it (the
        -- cast bar while casting): they draw in front of both bars, so a cast never covers them.
        if key == "combo" and S.ComboOnBarEdge(data.profile, data.layout) then
            level = math.max(level, LayerLevel(data, "health") + 1, LayerLevel(data, "cast") + 1)
        end
        return level
    end
    Styles.LayerLevel = LayerLevel

    function Styles.ApplyDrawOrder(data)
        for key, frame in pairs(data.layerFrames or EMPTY) do
            frame:SetFrameLevel(LayerLevel(data, key == "questLoot" and "quest" or key))
        end
        for key, holder in pairs(data.valueHolders or EMPTY) do holder:SetFrameLevel(LayerLevel(data, key)) end
        -- Incoming heals in the level kept free above the health bar (HealPrediction.Level).
        if data.heals then PS.HealPrediction.Level(data.heals, LayerLevel(data, "health")) end
        -- The threat windows' spotlight (border and arrows) stays above every part.
        if data.beacon then
            data.beacon:SetFrameLevel(data.overlay:GetFrameLevel() + 3 + DrawOrder(data.layout).count)
        end
        -- The target's soft glow stays under every part (TargetGlow.lua).
        if data.targetSoftGlow then PS.TargetGlow.Under(data.targetSoftGlow, data.overlay) end
    end

    -- The target glow puts a text's own shadow back when it ends (targetShadowDefaults), so a
    -- styled shadow becomes that text's own; clearing the style returns the shadow it was made with.
    local function StyledShadow(data, style, region)
        if not region.SetShadowColor or not region.SetShadowOffset then return end
        local defaults = data.targetShadowDefaults or {}
        data.targetShadowDefaults = defaults
        data.plainShadows = data.plainShadows or {}
        local plain = data.plainShadows[region]
        if style and style.shadow ~= nil then
            if not plain then
                plain = defaults[region]
                if not plain and region.GetShadowColor and region.GetShadowOffset then
                    local red, green, blue, alpha = region:GetShadowColor()
                    local x, y = region:GetShadowOffset()
                    plain = { red, green, blue, alpha, x, y }
                end
                data.plainShadows[region] = plain
            end
            local shadow = { 0, 0, 0, style.shadow and 1 or 0, 1, -1 }
            region:SetShadowColor(shadow[1], shadow[2], shadow[3], shadow[4])
            region:SetShadowOffset(shadow[5], shadow[6])
            defaults[region] = shadow
        elseif plain then
            region:SetShadowColor(plain[1], plain[2], plain[3], plain[4])
            region:SetShadowOffset(plain[5], plain[6])
            defaults[region] = plain
            data.plainShadows[region] = nil
        end
    end

    -- A text part's font: the plates' font and size, then the style's font, outline and shadow.
    function Styles.StyledFont(data, key, region, size)
        if not region then return end
        local style = PartStyle(data, key)
        ApplyNameplateFont(region, size, style)
        StyledShadow(data, style, region)
    end

    -- The box's fill and 1 px edges as plain textures (PS.EdgeFrame), not a backdrop: it is anchored
    -- to its text, whose width the client keeps secret in instances, and a backdrop works out its
    -- texture coordinates from its size (Blizzard's Backdrop errors on a secret width).
    local function BoxFrame(parent)
        local box = PS.EdgeFrame(parent, 1)
        box.fill = box:CreateTexture(nil, "BACKGROUND")
        box.fill:SetAllPoints(box)
        box.edges = box.plateSmithEdges
        return box
    end

    -- Whether a boxed text is empty, from what PlateSmith wrote to it (never GetText, which may be
    -- protected): true for nothing or blank readable text or a blank format; false for other readable
    -- text; nil when unknown (protected text, formatted values), which keeps the box.
    local function NoteText(region, text)
        if not IsReadable(text) then
            region.plateSmithEmpty = nil
        elseif text == nil or (type(text) == "string" and text:match("^%s*$")) then
            region.plateSmithEmpty = true
        else
            region.plateSmithEmpty = false
        end
    end

    -- A box shows while its text shows and is not known to be empty.
    local function SyncBox(region)
        local box = region.plateSmithBox
        if box and box.plateSmithStyled then box:SetShown(region:IsShown() and region.plateSmithEmpty ~= true) end
    end
    local function TextWritten(region, text)
        NoteText(region, text)
        SyncBox(region)
    end
    local function FormatWritten(region, format)
        if IsReadable(format) and type(format) == "string" and format:match("^%s*$") then
            region.plateSmithEmpty = true
        else
            region.plateSmithEmpty = nil
        end
        SyncBox(region)
    end
    -- The box follows each write, show and hide of its text as it happens, not only the plate's
    -- visibility pass (SyncStyleBoxes). Hooked once per text, the first time it gets a box.
    local function FollowText(region)
        if region.plateSmithBoxHooked or type(hooksecurefunc) ~= "function" then return end
        region.plateSmithBoxHooked = true
        hooksecurefunc(region, "SetText", TextWritten)
        hooksecurefunc(region, "SetFormattedText", FormatWritten)
        hooksecurefunc(region, "Show", SyncBox)
        hooksecurefunc(region, "Hide", SyncBox)
        hooksecurefunc(region, "SetShown", SyncBox)
    end

    -- A box behind a text part (the "level box"): fill, border and padding around the text. It
    -- follows the text's size and, through SyncStyleBoxes and FollowText, its shown state and opacity.
    function Styles.StyledBox(data, key, region)
        local style = PartStyle(data, key)
        data.styleBoxes = data.styleBoxes or {}
        local box = data.styleBoxes[key]
        local previous = box and box.plateSmithText
        if not (style and style.box and region) then
            if key == "level" and region then StyleBox.MinWidth(region, region.plateSmithMinContent, false) end
            if box then box:Hide() end
            if previous then previous.plateSmithBox, box.plateSmithText = nil, nil end
            return
        end
        if not box then
            box = BoxFrame(data.overlay)
            data.styleBoxes[key] = box
        end
        if previous ~= region then
            if previous then previous.plateSmithBox = nil end
            box.plateSmithText, region.plateSmithBox = region, box
            FollowText(region)
        end
        -- Matching its parent's height: the part the text is pinned to, with the border its style draws (StyledBar).
        local parent, parentBorder
        if style.boxHeight == "parent" and data.layout then
            local parentKey = S.PinTarget(data.layout, key)
            if parentKey then
                parent = IS_VALUE_KEY[parentKey] and data.values and data.values[parentKey] or data[parentKey]
                local parentStyle = type(parent) == "table" and parent.SetStatusBarTexture and PartStyle(data, parentKey)
                parentBorder = parentStyle and parentStyle.border
            end
        end
        StyleBox.Place(box, region, style, type(parent) == "table" and parent or nil, parentBorder)
        if key == "level" then StyleBox.MinWidth(region, region.plateSmithMinContent, true) end
        local rounded = StyleBox.Rounded(box, style.boxShape == "rounded")
        box.fill:SetShown(not rounded)
        for _, line in ipairs(box.edges) do line:SetShown(not rounded) end
        if not rounded then
            local fill = style.boxColour or DEFAULT_BOX_FILL
            box.fill:SetColorTexture(fill.r, fill.g, fill.b, fill.a or 1)
            local edge = style.boxBorder or DEFAULT_BOX_EDGE
            for _, line in ipairs(box.edges) do line:SetColorTexture(edge.r, edge.g, edge.b, edge.a or 1) end
        end
        box.plateSmithStyled = true
    end

    -- A bar's texture, background and border (an outer frame, so the target edge stays its own).
    function Styles.StyledBar(data, key, bar, baseTexture)
        local style = PartStyle(data, key) or EMPTY
        PS.Media.SetStatusBar(bar, style.texture or baseTexture)
        local background = bar.plateSmithBackground
        if background then
            local colour = style.background
            if colour then
                background:SetColorTexture(colour.r, colour.g, colour.b, colour.a or 1)
            else
                background:SetColorTexture(BAR_BACKGROUND.r, BAR_BACKGROUND.g, BAR_BACKGROUND.b, BAR_BACKGROUND.a)
            end
        end
        data.styleBorders = data.styleBorders or {}
        local frame = data.styleBorders[key]
        local size = style.border or 0
        if size <= 0 then
            if frame then frame:Hide() end
            return
        end
        if not frame then
            frame = PS.EdgeFrame(bar, size)
            frame:SetFrameLevel(bar:GetFrameLevel() + 3)
            data.styleBorders[key] = frame
        end
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", bar, "TOPLEFT", -size, size)
        frame:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", size, -size)
        if frame.plateSmithEdgeSize ~= size then frame:SetEdgeSize(size) end
        local colour = style.borderColour or DEFAULT_BAR_EDGE
        frame:SetBackdropBorderColor(colour.r, colour.g, colour.b, colour.a or 1)
        frame:Show()
    end

    -- Text boxes follow their text: shown with it while it is not known to be empty, at its opacity,
    -- just under its layer. A custom part that is now a bar, box or icon has no text, so no box.
    function Styles.SyncStyleBoxes(data)
        local boxes = data.styleBoxes
        if not boxes then return end
        local slots = data.profile and data.profile.valueSlots
        local overlayShown = data.overlay:IsShown()
        for key, box in pairs(boxes) do
            local slot = IS_VALUE_KEY[key] and slots and slots[key]
            local style = PartStyle(data, key)
            if box.plateSmithStyled and not (slot and slot.kind) and style and style.box then
                local region = data[key]
                if slot then region = data.valueTexts and data.valueTexts[key] or data.values[key] end
                local shown = region and region.IsShown and region:IsShown() and overlayShown
                    and region.plateSmithEmpty ~= true
                box:SetShown(shown and true or false)
                if shown and region.GetAlpha then box:SetAlpha(region:GetAlpha() or 1) end
                if data.layout and data.layout[key] then box:SetFrameLevel(math.max(0, LayerLevel(data, key) - 1)) end
            else
                box:Hide()
            end
        end
    end

    Styles.BlendColour = Blend.Colour

    -- A folded colour (FoldedRuleColour) keeps no channels, so it is never near a readable one.
    local function Near(r, g, b, colour)
        return colour ~= nil and colour.folded ~= true and math.abs(r - colour[1]) < 0.003
            and math.abs(g - colour[2]) < 0.003 and math.abs(b - colour[3]) < 0.003
    end

    -- The region's colour getter and setter, and its colour now (readable or not).
    local function ColourAccess(region)
        local bar = region.SetStatusBarColor ~= nil
        local text = not bar and region.SetTextColor ~= nil
        local get = bar and region.GetStatusBarColor or text and region.GetTextColor or region.GetVertexColor
        local set = bar and region.SetStatusBarColor or text and region.SetTextColor or region.SetVertexColor
        if not get or not set then return nil end
        local ok, cr, cg, cb = pcall(get, region)
        local readable = ok and IsReadable(cr) and IsReadable(cg) and IsReadable(cb) and type(cr) == "number"
            and type(cg) == "number" and type(cb) == "number"
        return set, readable, cr, cg, cb
    end

    -- Before a rule's colour goes on: the part's own colour to go back to, taken when it is readable
    -- and not the one a rule applied (the part set its own since), else the one OwnColour wrote.
    local function KeepBase(region, readable, cr, cg, cb, applied)
        local own = region.plateSmithOwnColour
        if readable and not Near(cr, cg, cb, applied) then
            local base = region.plateSmithBaseColour or region.plateSmithBaseSpare or {}
            base[1], base[2], base[3] = cr, cg, cb
            region.plateSmithBaseColour = base
        elseif own and not applied then
            -- A protected own colour cannot be read back: the one OwnColour wrote is kept.
            local base = region.plateSmithBaseColour or region.plateSmithBaseSpare or {}
            base[1], base[2], base[3] = own[1], own[2], own[3]
            region.plateSmithBaseColour = base
        end
    end

    local function Applied(region)
        local applied = region.plateSmithRuleColour
        if not applied then
            applied = region.plateSmithRuleSpare or {}
            region.plateSmithRuleColour = applied
        end
        return applied
    end

    -- A rule's colour over a part (r nil: no rule colour). The part's own colour is kept to go
    -- back to: taken before the first override, and again whenever the part set its own colour
    -- since (it is not the one the rule applied). region.plateSmithRuleColour is the applied
    -- colour while a rule holds and nil otherwise; its tables are reused.
    function Styles.RuleColour(region, r, g, b)
        local set, readable, cr, cg, cb = ColourAccess(region)
        if not set then return end
        local applied = region.plateSmithRuleColour
        local own = region.plateSmithOwnColour
        if r then
            KeepBase(region, readable, cr, cg, cb, applied)
            if not (readable and math.abs(cr - r) < 0.003 and math.abs(cg - g) < 0.003 and math.abs(cb - b) < 0.003) then
                set(region, r, g, b)
            end
            applied = Applied(region)
            applied[1], applied[2], applied[3], applied.folded = r, g, b, nil
        elseif applied then
            local base = region.plateSmithBaseColour
            -- With an own colour (OwnColour), only the rule has written the region since, so it
            -- goes back even when the colour cannot be read; likewise a folded colour that still
            -- reads back protected (a readable one is the part's own, set since).
            if base and (own or (applied.folded and not readable) or (readable and Near(cr, cg, cb, applied))) then
                pcall(set, region, base[1], base[2], base[3])
            end
            region.plateSmithRuleColour, region.plateSmithRuleSpare = nil, applied
            region.plateSmithBaseColour, region.plateSmithBaseSpare = nil, base or region.plateSmithBaseSpare
        end
    end

    -- The part has just painted its own colour (UpdateIdentity's name and bar): while a rule's colour is held, that is the
    -- colour to go back to, even when it matches the rule's. Otherwise RuleColour took a matching own colour for the
    -- rule's and put back the one kept before: on a reused plate another unit's (maintainer 2026-11-27: friendly
    -- players' names green when the plate had been a friendly NPC's, the NPC's green kept under the look's white
    -- NPC-name rule and put back over the player's white name). A protected own colour cannot be kept, so the held
    -- rule is forgotten and nothing is put back over it.
    function Styles.OwnPainted(region)
        if not region.plateSmithRuleColour then return end
        local set, readable, cr, cg, cb = ColourAccess(region)
        if set and readable then
            local base = region.plateSmithBaseColour or region.plateSmithBaseSpare or {}
            base[1], base[2], base[3] = cr, cg, cb
            region.plateSmithBaseColour = base
        else
            region.plateSmithRuleColour, region.plateSmithRuleSpare = nil, region.plateSmithRuleColour
            region.plateSmithBaseColour, region.plateSmithBaseSpare = nil,
                region.plateSmithBaseColour or region.plateSmithBaseSpare
        end
    end

    -- A rule's colour picked inside the client (ThreatColours.PickByHolder): r, g, b may be
    -- protected, so they only reach the setter, and the applied colour is marked folded instead of
    -- kept. The colour to go back to is kept as RuleColour keeps it. False when the setter refused.
    function Styles.FoldedRuleColour(region, r, g, b)
        local set, readable, cr, cg, cb = ColourAccess(region)
        if not set then return false end
        KeepBase(region, readable, cr, cg, cb, region.plateSmithRuleColour)
        if not pcall(set, region, r, g, b) then return false end
        local applied = Applied(region)
        applied[1], applied[2], applied[3], applied.folded = nil, nil, nil, true
        return true
    end

    -- A rule's colour as ApplyPartRules resolved it: folded (picked inside the client, possibly
    -- protected) through FoldedRuleColour, the part's own if the setter refuses it; else RuleColour
    -- (r nil: none).
    function Styles.ApplyRuleColour(region, folded, r, g, b)
        if not folded then
            Styles.RuleColour(region, r, g, b)
        elseif not Styles.FoldedRuleColour(region, r, g, b) then
            Styles.RuleColour(region)
        end
    end

    -- The colour a threat rule is folded over (ThreatColours.FoldRules): the resolved one (folded,
    -- or readable r), else the one RuleColour would go back to now, as KeepBase picks it. True and
    -- r, g, b (possibly protected, for a fold or a setter only); false when nothing says what it is.
    function Styles.ColourUnderRule(region, folded, r, g, b)
        if folded or r ~= nil then return true, r, g, b end
        local set, readable, cr, cg, cb = ColourAccess(region)
        if not set then return false end
        local applied = region.plateSmithRuleColour
        if readable and not Near(cr, cg, cb, applied) then return true, cr, cg, cb end
        local base = applied and region.plateSmithBaseColour
        if base then return true, base[1], base[2], base[3] end
        local own = region.plateSmithOwnColour
        if own then return true, own[1], own[2], own[3] end
        return false
    end

    -- A part's own colour that may be protected (the cast bar's Colour by interrupt, an image's tint): written at
    -- once, or, while a rule's colour holds, kept as the colour to go back to. RuleColour never
    -- reads it back, so a protected colour is only ever passed to the setter (a bar's, else a texture's).
    function Styles.OwnColour(region, r, g, b)
        local own = region.plateSmithOwnColour or {}
        own[1], own[2], own[3] = r, g, b
        region.plateSmithOwnColour = own
        if region.plateSmithRuleColour then
            local base = region.plateSmithBaseColour or region.plateSmithBaseSpare or {}
            base[1], base[2], base[3] = r, g, b
            region.plateSmithBaseColour = base
        else
            pcall(region.SetStatusBarColor or region.SetVertexColor, region, r, g, b)
        end
    end

    -- A casting bar's colour: Colour by interrupt (Interrupt.CastColour), or the bar's own colour
    -- again once that no longer applies.
    function Styles.CastColour(data)
        local profile, interrupt = data.profile or EMPTY, PS.Interrupt
        local ok, r, g, b
        if data.casting and profile.castInterruptColours == true and interrupt then
            ok, r, g, b = interrupt.CastColour(profile.castColours, data.castNotInterruptible)
        end
        if not ok then
            if not data.castColoured then return end
            local own = S.CAST_COLOUR
            r, g, b = own.r, own.g, own.b
        end
        data.castColoured = ok or nil
        Styles.OwnColour(data.cast, r, g, b)
    end

    return Styles
end
