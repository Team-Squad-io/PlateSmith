-- Where each part is drawn on an owned plate: part regions, measured sizes, layout transforms,
-- anchors, stacks, and hiding what sits under a hidden parent.
local _, PS = ...
local S = assert(PS.ProfileSchema, "PlateSmith ProfileSchema missing")

PS._CreatePlatePlacement = function(context)
    local IsReadable, ReadNumber = PS.Secret.IsReadable, PS.Secret.ReadNumber
    local Styles, MarkVisibility, Counters = context.Styles, context.MarkVisibility, context.Counters
    local GetSettings = context.GetSettings
    local VALUE_SLOT_COUNT = S.VALUE_SLOT_COUNT
    local VALUE_KEYS, IS_VALUE_KEY, EMPTY = Styles.VALUE_KEYS, Styles.IS_VALUE_KEY, Styles.EMPTY
    local UpdateValueAnchors
    -- A part's region on this plate (a value's text or graphic, or the part itself). Classification
    -- in icon style draws its icon, not its hidden text.
    local function PartRegion(data, key)
        if type(key) ~= "string" then return nil end
        if IS_VALUE_KEY[key] then return data.values and data.values[key] end
        if key == "classification" and data.classificationIcon and data.classificationIcon:IsShown() then
            return data.classificationIcon
        end
        local region = data[key]
        return type(region) == "table" and region.SetPoint and region or nil
    end

    -- Every region a part's rules and hiding apply to: classification's text and icon both, so a
    -- switch of style keeps the rule's look, and the quest mark with its progress text.
    local function PartRegions(data, key)
        if key == "classification" then return data.classification, data.classificationIcon end
        if key == "quest" then return data.quest, data.questProgressLabel end
        return PartRegion(data, key), nil
    end

    local function IsText(region)
        if type(region.GetObjectType) == "function" then
            local ok, kind = pcall(region.GetObjectType, region)
            return ok and kind == "FontString"
        end
        return (ReadNumber(region, "GetStringWidth") or 0) > 0
    end

    -- A text's drawn width: the rendered string, not its frame.
    local function TextWidth(region)
        return ReadNumber(region, "GetStringWidth")
    end

    -- A text's line: its font's size, else its string's or frame's height.
    local function TextHeight(region)
        if region.GetFont then
            local ok, _, size = pcall(region.GetFont, region)
            if ok and IsReadable(size) and type(size) == "number" then return size end
        end
        return ReadNumber(region, "GetStringHeight") or ReadNumber(region, "GetHeight")
    end

    -- A region's size without failing: the client can refuse to measure a restricted nameplate's
    -- regions. Text is its rendered string with its font's height; an icon or bar its own size.
    local function SafeSize(region, data)
        local width, height
        if IsText(region) then
            width = TextWidth(region)
            height = TextHeight(region)
        else
            width, height = ReadNumber(region, "GetWidth"), ReadNumber(region, "GetHeight")
            if not width or width <= 0 then width = ReadNumber(region, "GetStringWidth") or width end
            if not height or height <= 0 then height = ReadNumber(region, "GetStringHeight") or height end
        end
        -- Refused (in combat): the last size it was measured at, so stacks and pins hold still.
        local known = region.plateSmithSize
        if not width or not height then
            if known then return known[1], known[2] end
            return nil
        end
        if known then
            known[1], known[2] = width, height
        else
            region.plateSmithSize = { width, height }
            if data then
                data.sizedRegions = data.sizedRegions or {}
                data.sizedRegions[region] = true
            end
        end
        return width, height
    end

    -- SafeSize, or for a text showing a protected value (a threat %, a restricted plate's name),
    -- whose width cannot be read, its line's height alone: nil, height. Up or down stacks and the
    -- spotlight's height need no more.
    local function LineSize(region, data)
        local width, height = SafeSize(region, data)
        if width then return width, height end
        if IsText(region) then
            height = TextHeight(region)
            if height then return nil, height end
        end
        return nil
    end

    -- Where each layout entry is drawn (Schema's LayoutTransforms). Without stacks the result is
    -- worked out once per layout table and shared by every plate; with stacks it uses this plate's
    -- part sizes (a bar's height, a text's line), worked out when the plate is laid out. The text
    -- widths it used are kept, so a text that changes width places what is pinned to it again.
    local transformCache = setmetatable({}, { __mode = "k" })
    local stackedLayouts = setmetatable({}, { __mode = "k" })
    local function HasStacks(layout)
        local known = stackedLayouts[layout]
        if known == nil then
            known = false
            -- Stacks and Dynamic parts both need this plate's sizes.
            for _, position in pairs(layout) do
                if type(position) == "table" and (position.stack or position.attach) then known = true break end
            end
            stackedLayouts[layout] = known
        end
        return known
    end

    -- Combo points may sit on the health bar instead of their placed spot (their style's pipAnchor):
    -- the anchor (ComboPoints.BAR_ANCHORS), or nil. With the bar turned off they keep their place.
    local function ComboOnBar(data, key)
        if key ~= "combo" then return nil end
        local styles = data.profile and data.profile.styles
        local anchor = styles and styles.combo and PS.ComboPoints.BAR_ANCHORS[styles.combo.pipAnchor]
        if anchor and not S.TurnedOff(data.layout.health) then return anchor end
        return nil
    end

    local function MeasurePart(data, key)
        local region = PartRegion(data, key)
        if not region or not region.GetHeight then return nil end
        -- A protected text has no width: its line still takes its room in an up or down stack.
        local width, height = LineSize(region, data)
        if not height then return nil end
        if width and IsText(region) then data.measuredWidths[key] = width end
        -- Only what the plate shows right now takes space: a hidden power bar, an idle cast bar or
        -- a missing guild line closes up (it is still placed). Combo points on the health bar are not
        -- in their stack's flow, so they take none either.
        local hidden = (region.IsShown and not region:IsShown() or ComboOnBar(data, key)) and true or nil
        -- An aura row stacks as its whole grid (every line it can fill).
        local aura = (key == "buffs" or key == "debuffs") and data.profile.auraLayouts
            and data.profile.auraLayouts[key]
        if aura then
            local gridWidth, gridHeight, offset = S.AuraGridBox(aura)
            return gridWidth, gridHeight, hidden, 0, offset
        end
        return width, height, hidden
    end

    local function RegionHidden(region)
        return (region.IsShown ~= nil and not region:IsShown()) or region.plateSmithRuleHidden == true
    end

    local function PartHidden(data, key)
        local region = PartRegion(data, key)
        if region == nil then return false end
        local hidden = RegionHidden(region)
        -- One quest marker, two looks: the mark hides while the loot bag shows in its place.
        if hidden and key == "quest" and region.plateSmithRuleHidden ~= true and data.questLoot then
            hidden = RegionHidden(data.questLoot)
        end
        return hidden
    end

    -- Why a part is hidden decides what happens to what is pinned to it. A bar or an aura row the
    -- plate hides (an idle cast bar, no power, no auras), a custom part, and any part a rule hides
    -- or fades out take their children with them. A mark or text with nothing to show (no
    -- classification, no quest, no guild) is absent: what is pinned to it takes its place, as when
    -- the player turns a part off (Schema's PinTarget).
    local CONTAINERS = { health = true, power = true, cast = true, buffs = true, debuffs = true }
    local function RuleHidden(region)
        return region.plateSmithRuleHidden == true or region.plateSmithRuleAlpha == 0
    end
    -- The Backdrop is placed after the parts it wraps (its own pass), so it is hidden while they are laid out: what is
    -- pinned to it (the Action icon) stays pinned to it.
    local function Absent(data, key)
        if CONTAINERS[key] or IS_VALUE_KEY[key] or key == "backdrop" then return false end
        local region = PartRegion(data, key)
        if not region or RuleHidden(region) then return false end
        return PartHidden(data, key)
    end

    local function Transforms(layout, data)
        if data and HasStacks(layout) then
            if data.layoutTransformsFor ~= layout or not data.layoutTransforms then
                local measured = data.measuredWidths or {}
                data.measuredWidths = measured
                for key in pairs(measured) do measured[key] = nil end
                data.measure = data.measure or function(key) return MeasurePart(data, key) end
                data.absent = data.absent or function(key) return Absent(data, key) end
                -- The plate's own working tables, reused by every relayout (transformScratch).
                data.transformScratch = data.transformScratch or {}
                data.layoutTransforms = S.LayoutTransforms(layout, data.measure, data.absent, data.transformScratch)
                data.layoutTransformsFor = layout
            end
            return data.layoutTransforms
        end
        local transforms = transformCache[layout]
        if not transforms then
            transforms = S.LayoutTransforms(layout)
            transformCache[layout] = transforms
        end
        return transforms
    end

    -- The texts whose width places a part at a worked-out spot, once per layout table. A pinned
    -- part is anchored to its parent's edge live, so it follows a width by itself; only a part
    -- placed at its transform (not pinned) under a pinned part, or in a sideways stack, moves with
    -- a width. The default layouts have none, so a new name costs no measuring.
    local HORIZONTAL = { left = true, right = true }
    local sensitiveCache = setmetatable({}, { __mode = "k" })
    local function WidthSensitive(layout)
        local keys = sensitiveCache[layout]
        if keys then return keys end
        keys = {}
        for key, position in pairs(layout) do
            -- The loot bag is anchored to the quest mark's centre live (ApplyComponentLayout).
            if type(position) == "table" and not S.IsGroupKey(key) and key ~= "questLoot" then
                local placed = not S.ATTACH_EDGES[position.attach]
                local pinnedAbove = false
                local node = key
                for _ = 0, S.MAX_DEPTH do
                    local entry = type(node) == "string" and layout[node]
                    if type(entry) ~= "table" then break end
                    local parentKey = entry.parent
                    local parent = type(parentKey) == "string" and layout[parentKey]
                    if type(parent) == "table" and HORIZONTAL[parent.stack] then
                        for other, sibling in pairs(layout) do
                            if type(sibling) == "table" and sibling.parent == parentKey then keys[other] = true end
                        end
                    end
                    if placed and node ~= key and S.ATTACH_EDGES[entry.attach] then pinnedAbove = true end
                    if pinnedAbove then keys[node] = true end
                    node = parentKey
                end
            end
        end
        sensitiveCache[layout] = keys
        return keys
    end

    -- Whether a text the transforms measured, and whose width places a part, is now drawn at
    -- another width (half a pixel or more).
    local function MeasuresChanged(data)
        local sensitive = WidthSensitive(data.layout)
        if not next(sensitive) then return false end
        for key, width in pairs(data.measuredWidths or EMPTY) do
            if sensitive[key] then
                local region = PartRegion(data, key)
                local now = region and TextWidth(region)
                if now and math.abs(now - width) >= 0.5 then return true end
            end
        end
        return false
    end

    -- A custom part riding a bar's fill (S.FILL): the bar it meets now, as its key and region: target (the part it is
    -- pinned to), or, while that bar is not shown and the entry says next, the next bar that shows (S.FILL.NEXT); nil
    -- while none does (it stays on its own bar and hides with it).
    local FILL = S.FILL
    local function FillBar(data, key, target)
        local bar = PartRegion(data, target)
        if data.layout[key].fill ~= "next" or not bar or bar:IsShown() then return target, bar end
        for _, other in ipairs(FILL.NEXT[target] or FILL.OTHER_NEXT) do
            local region = PartRegion(data, other)
            if region and region:IsShown() and not S.TurnedOff(data.layout[other]) then return other, region end
        end
        return nil
    end

    -- Anchors region to the fill texture of the bar key rides (FillBar): the client moves it with the value, so no
    -- value or width is read. A channel's bar fills from the right (data.castChannel, which PlateSmith sets itself).
    local function PlaceOnFill(region, data, key, target, x, y)
        local barKey, bar = FillBar(data, key, target)
        local ok, fill = false, nil
        if bar and bar.GetStatusBarTexture then ok, fill = pcall(bar.GetStatusBarTexture, bar) end
        if not (ok and fill) then return false end
        local reverse = barKey == "cast" and data.castChannel == true
        if barKey == "cast" then data.castFillReverse = reverse end
        local point, relative = FILL.Points(data.layout[key].attach, reverse)
        return pcall(region.SetPoint, region, point, fill, relative, x, y)
    end

    -- Places region at key's drawn centre and scale. Offsets are in the region's own scaled units.
    -- A Dynamic part is pinned to its parent part's edge with a real anchor, so it follows that
    -- part live (a name's width as the text changes); to the part it takes the place of while its
    -- parent is turned off or absent. A custom part riding a bar's fill meets its fill (PlaceOnFill).
    -- Returns the point it pinned region by (point, relative, relativePoint, x, y) when pinned to a part's edge; nothing
    -- otherwise (centred, or riding a fill). The text stop (StopText) starts from it: a text's own GetPoint is refused
    -- while its text is secret, so it is never read back.
    local function PlaceRegion(region, layout, key, data)
        local transform = Transforms(layout, data)[key]
        if not transform then return end
        local scale = transform.scale > 0 and transform.scale or 1
        local position = layout[key]
        local edge = position and S.ATTACH_EDGES[position.attach]
        local target = edge and data and S.PinTarget(layout, key, data.absent)
        local parentRegion = target and PartRegion(data, target)
        if parentRegion then
            local parentTransform = Transforms(layout, data)[position.parent]
            local parentScale = parentTransform and parentTransform.scale or 1
            local x, y = (position.x or 0) * parentScale / scale, (position.y or 0) * parentScale / scale
            -- ApplyComponentLayout lets every part go first, so the parent cannot still hang off this
            -- part from another layout; should the client refuse anyway, the part keeps its place.
            if position.fill and PlaceOnFill(region, data, key, target, x, y) then
                if region.SetScale then region:SetScale(scale) end
                return
            end
            if pcall(region.SetPoint, region, edge[3], parentRegion, edge[4], x, y) then
                if region.SetScale then region:SetScale(scale) end
                return edge[3], parentRegion, edge[4], x, y
            end
            region:ClearAllPoints()
        end
        region:SetPoint("CENTER", region.plateSmithOverlay or region:GetParent(), "CENTER", transform.x / scale, transform.y / scale)
        if region.SetScale then region:SetScale(scale) end
    end

    -- The Elite / rare mark's Classic dragon (data.markStyle "dragon", data.markDragon its scale: Lifecycle's
    -- ApplyAppearance), over where its layout (Schema's MARK.Layout) pinned them: the level centred a curl past the
    -- health bar's right end, so a boss's skull or a short level sits as a long one does, and the dragon's curl on
    -- the level. Studio's preview places them alike (Options:PositionEditorComponent).
    local function PlaceDragon(data, region, key)
        local scale = data.markStyle == "dragon" and data.markDragon
        if not scale then return end
        local D = PS.ClassificationMark.DRAGON
        if key == "level" then
            region:ClearAllPoints()
            if not pcall(region.SetPoint, region, "CENTER", data.health, "RIGHT", D.GAP + D.CURL_X * scale, 0) then
                PlaceRegion(region, data.layout, key, data)
            end
        elseif key == "classification" and region == data.classificationIcon then
            region:ClearAllPoints()
            if not pcall(region.SetPoint, region, "TOPLEFT", data.level, "CENTER", -D.CURL_X * scale, D.CURL_Y * scale) then
                PlaceRegion(region, data.layout, key, data)
            end
        end
    end

    -- An image or box sized to the part it is anchored to (its slot's fit, S.IMAGE): its corners on that part's,
    -- outset px past them (offset by its own x and y), so it follows the part's size without measuring it. False when
    -- it is not fitted, sits on a group or the plate, or the client refuses.
    local FITTED_KINDS = { icon = true, box = true }
    local function PlaceFitted(data, region, key)
        local slot, position = data.profile.valueSlots[key], data.layout[key]
        local parentKey = position.parent
        if not (slot.fit and FITTED_KINDS[slot.kind] and parentKey and not S.IsGroupKey(parentKey)) then return false end
        local parent = PartRegion(data, parentKey)
        if not parent then return false end
        local transforms = Transforms(data.layout, data)
        local own, above = transforms[key], transforms[parentKey]
        local scale = own and own.scale > 0 and own.scale or 1
        local factor = (above and above.scale or 1) / scale
        local x, y, outset = (position.x or 0) * factor, (position.y or 0) * factor, (slot.outset or 0) * factor
        if pcall(region.SetPoint, region, "TOPLEFT", parent, "TOPLEFT", x - outset, y + outset)
            and pcall(region.SetPoint, region, "BOTTOMRIGHT", parent, "BOTTOMRIGHT", x + outset, y - outset) then
            if region.SetScale then region:SetScale(scale) end
            return true
        end
        region:ClearAllPoints()
        return false
    end

    -- Text kept inside the part it is stuck in (Schema's TextStop): cut short with "..." at the part's far end or at the
    -- part next along it. data.textStops: region -> its record { region, key, limit, grows, first (its own point),
    -- fallback }. The limit is an empty frame of PlateSmith's own spanning the room the text has (from where it starts
    -- to where it stops, TEXT_STOP_GAP short, level with it), placed by anchors alone, so nothing is measured to place
    -- it. A readable text is then measured against the limit and given its width only while it is longer, so a short
    -- one keeps its own width (and what is pinned to its end meets its words); a text whose width, or the room, cannot
    -- be read (a protected name, a refused measure) is anchored to the limit instead (fallback), cut there whatever its
    -- length. A stopped text, and what it stops at, fits again whenever its text changes (a SetText hook, made once per
    -- region: StopHook).
    local STOP_JUSTIFY = { right = "LEFT", left = "RIGHT", both = "CENTER" }
    local STOP_FIRST = { right = "LEFT", left = "RIGHT" }
    -- A point kept as { point, relative, relativePoint, x, y }, set again.
    local function SetKeptPoint(region, kept)
        return pcall(region.SetPoint, region, kept[1], kept[2], kept[3], kept[4], kept[5])
    end

    local function FitStop(record)
        local region, limit = record.region, record.limit
        local room = ReadNumber(limit, "GetWidth")
        -- Its whole width: unbounded where the client says it, else measured on its own point at no set width (off
        -- the limit, should it be anchored there).
        local full = ReadNumber(region, "GetUnboundedStringWidth")
        if not full then
            if record.fallback then
                record.fallback = nil
                region:ClearAllPoints()
                SetKeptPoint(region, record.first)
            end
            region:SetWidth(0)
            full = ReadNumber(region, "GetStringWidth")
        end
        if full and room and room > 0 then
            if record.fallback then
                record.fallback = nil
                region:ClearAllPoints()
                SetKeptPoint(region, record.first)
            end
            region:SetWidth(full > room and math.max(1, room) or 0)
            return
        end
        if record.fallback then return end
        region:SetWidth(0)
        record.fallback = true
        if record.grows == "both" then
            local edge = record.first[1]
            region:ClearAllPoints()
            if not (pcall(region.SetPoint, region, edge .. "LEFT", limit, edge .. "LEFT", 0, 0)
                and pcall(region.SetPoint, region, edge .. "RIGHT", limit, edge .. "RIGHT", 0, 0)) then
                region:ClearAllPoints()
                SetKeptPoint(region, record.first)
            end
        else
            local point = record.grows == "right" and "RIGHT" or "LEFT"
            pcall(region.SetPoint, region, point, limit, point, 0, 0)
        end
    end

    local function FitStops(data)
        for _, record in pairs(data.textStops) do FitStop(record) end
    end

    local function StopHook(data, region)
        if region.plateSmithStopHook or type(hooksecurefunc) ~= "function" or type(region.SetText) ~= "function" then return end
        region.plateSmithStopHook = true
        hooksecurefunc(region, "SetText", function()
            if data.textStops and next(data.textStops) then FitStops(data) end
        end)
    end

    -- The limit's two sides, level with the text's own point (first: the point PlaceRegion gave it, on its parent's
    -- edge), in the text's units (the limit takes its scale). False when the text is not where TextStop says.
    local function PlaceLimit(data, limit, first, key, parentKey, stop, target, grows, stopY)
        local point, relative, relativePoint, x, y = first[1], first[2], first[3], first[4], first[5]
        if type(x) ~= "number" or type(y) ~= "number" then return false end
        local gap = S.TEXT_STOP_GAP
        if grows == "both" then
            if (point ~= "BOTTOM" or relativePoint ~= "TOP") and (point ~= "TOP" or relativePoint ~= "BOTTOM") then return false end
            local reach = math.abs(x)
            return pcall(limit.SetPoint, limit, point .. "LEFT", relative, relativePoint .. "LEFT", gap + x + reach, y)
                and pcall(limit.SetPoint, limit, point .. "RIGHT", relative, relativePoint .. "RIGHT", x - reach - gap, y)
        end
        if point ~= STOP_FIRST[grows] then return false end
        local transforms = Transforms(data.layout, data)
        local own, above = transforms[key], transforms[parentKey]
        local scale = own and own.scale > 0 and own.scale or 1
        local lift = y - (stopY or 0) * (above and above.scale or 1) / scale
        local far = grows == "right" and "RIGHT" or "LEFT"
        local edge = stop == parentKey and far or (grows == "right" and "LEFT" or "RIGHT")
        return pcall(limit.SetPoint, limit, point, relative, relativePoint, x, y)
            and pcall(limit.SetPoint, limit, far, target, edge, grows == "right" and -gap or gap, lift)
    end

    local function StopText(data, region, key, point, relative, relativePoint, x, y)
        local stops, layout = data.textStops, data.layout
        local record = stops and stops[region]
        local stop, grows, stopY
        if IsText(region) then stop, grows, stopY = S.TextStop(layout, key, data.profile, data.absent) end
        local parentKey = stop and layout[key].parent
        local target = stop and PartRegion(data, stop)
        if stop and not target then stop, target, stopY = parentKey, PartRegion(data, parentKey), 0 end
        if target and target ~= region then
            if point then
                local first = { point, relative, relativePoint, x, y }
                local limit = record and record.limit
                if not limit then
                    limit = CreateFrame("Frame", nil, data.overlay)
                    if limit.EnableMouse then limit:EnableMouse(false) end
                end
                limit:ClearAllPoints()
                limit:SetHeight(1)
                if limit.SetScale then limit:SetScale(region.GetScale and region:GetScale() or 1) end
                if PlaceLimit(data, limit, first, key, parentKey, stop, target, grows, stopY) then
                    record = record or { region = region, limit = limit }
                    record.key, record.grows, record.first, record.fallback = key, grows, first, nil
                    data.textStops = stops or {}
                    data.textStops[region] = record
                    if region.SetJustifyH then region:SetJustifyH(STOP_JUSTIFY[grows]) end
                    if region.SetWordWrap then region:SetWordWrap(false) end
                    StopHook(data, region)
                    if target.SetText then StopHook(data, target) end
                    FitStop(record)
                    return
                end
                limit:ClearAllPoints()
                if record then record.limit = limit end
            end
        end
        if record then
            stops[region] = nil
            record.limit:ClearAllPoints()
            region:SetWidth(0)
            if region.SetJustifyH then region:SetJustifyH("CENTER") end
        end
    end

    -- Combo points on the health bar (ComboOnBar) are anchored there at their placed scale.
    local function AnchorPart(data, region, key)
        if not data.layout[key] then return end
        region:ClearAllPoints()
        region.plateSmithOverlay = data.overlay
        if IS_VALUE_KEY[key] and PlaceFitted(data, region, key) then return end
        local onBar = ComboOnBar(data, key)
        if onBar then
            local transform = Transforms(data.layout, data)[key]
            local scale = transform and transform.scale > 0 and transform.scale or 1
            -- A layout pinning the bar to the combo points makes the client refuse: they keep their place.
            if pcall(region.SetPoint, region, onBar[1], data.health, onBar[2], 0, onBar[3] / scale) then
                if region.SetScale then region:SetScale(scale) end
                return
            end
            region:ClearAllPoints()
        end
        local point, relative, relativePoint, x, y = PlaceRegion(region, data.layout, key, data)
        PlaceDragon(data, region, key)
        StopText(data, region, key, point, relative, relativePoint, x, y)
    end

    -- Hide with the parent: a part under another part (not a group) is hidden while that part is
    -- hidden by a rule or is a bar or aura row the plate hid (HiddenUnder); a turned-off or absent
    -- parent leaves it shown. Each part keeps deciding its own shown state; this only fades what
    -- sits under a hidden parent, so it comes back with its parent without being asked again. Per
    -- layout table: the children ({ key, parent }) and parentOf (each part's part parent).
    local partChildren = setmetatable({}, { __mode = "k" })
    local function PartChildren(layout)
        local list = partChildren[layout]
        if not list then
            list = { parentOf = {} }
            for key, position in pairs(layout) do
                local parent = type(position) == "table" and position.parent
                if parent and layout[parent] and not S.IsGroupKey(parent) then
                    list[#list + 1] = { key = key, parent = parent, value = IS_VALUE_KEY[key] == true,
                        next = position.fill == "next" }
                    list.parentOf[key] = parent
                end
            end
            partChildren[layout] = list
        end
        return list
    end

    -- Scratch for one ApplyParentVisibility call: key -> whether what sits under key hides with it
    -- (key, or a part it sits under, is hidden by a rule, or is a bar or aura row the plate hid).
    -- A turned-off or absent part passes the question up to its own parent.
    local hiddenScratch = {}
    local function HiddenUnder(data, layout, parentOf, key, depth)
        local known = hiddenScratch[key]
        if known ~= nil then return known end
        local result
        local region = PartRegion(data, key)
        if not S.TurnedOff(layout[key]) and region and RuleHidden(region) then
            result = true
        -- The Backdrop is placed after this pass (its own, in the visibility flush), so its shown state here says
        -- nothing yet: what is pinned to it (the Action icon) asks the box's own parent instead.
        elseif key ~= "backdrop" and not S.TurnedOff(layout[key]) and not Absent(data, key) and PartHidden(data, key) then
            result = true
        else
            local parent = parentOf[key]
            result = parent ~= nil and depth < S.MAX_DEPTH and HiddenUnder(data, layout, parentOf, parent, depth + 1) or false
        end
        hiddenScratch[key] = result
        return result
    end

    -- A region's alpha: 0 while faded under a hidden parent, else its rule's opacity times its own (an image's or
    -- box's Opacity: plateSmithOwnAlpha). Set only when it changes (region.plateSmithParentFaded records the fade),
    -- so a flush with nothing to hide writes no alphas.
    local function RegionAlpha(region)
        if region.plateSmithParentFaded then return 0 end
        return (region.plateSmithRuleAlpha or 1) * (region.plateSmithOwnAlpha or 1)
    end

    local function Unfade(region)
        region.plateSmithParentFaded = nil
        if region.SetAlpha then region:SetAlpha(RegionAlpha(region)) end
    end

    local function SetParentFaded(region, faded, into)
        if not (region and region.SetAlpha) then return end
        if faded then
            if not region.plateSmithParentFaded then
                region.plateSmithParentFaded = true
                region:SetAlpha(0)
            end
            into[region] = true
        elseif region.plateSmithParentFaded then
            Unfade(region)
        end
    end

    -- Gives every region this plate faded under a hidden parent its own alpha back.
    local function RestoreParentFaded(data)
        local faded = data.parentFaded
        if not faded then return end
        for region in pairs(faded) do
            Unfade(region)
            faded[region] = nil
        end
        data.parentFaded, data.parentFadedSpare = nil, faded
    end

    local function ApplyParentVisibility(data)
        local layout = data.layout
        if not layout then return end
        Counters.parentVisibility = Counters.parentVisibility + 1
        Styles.SyncStyleBoxes(data)
        local children = PartChildren(layout)
        local previous = data.parentFaded
        if #children == 0 then
            RestoreParentFaded(data)
            return
        end
        -- The regions faded this time go into the plate's spare table; the two swap each call.
        local faded = data.parentFadedSpare or {}
        data.parentFadedSpare = nil
        for key in pairs(hiddenScratch) do hiddenScratch[key] = nil end
        -- A custom part not made on this plate (most of the 24 slots, all on a names-only plate)
        -- has nothing to fade, so its parent is not asked.
        local values = data.values or EMPTY
        for index = 1, #children do
            local entry = children[index]
            local first, second
            if entry.value then first = values[entry.key] else first, second = PartRegions(data, entry.key) end
            if first or second then
                -- A part riding the next bar's fill while its own is not shown hides with that bar instead.
                local parent = entry.parent
                if entry.next then parent = FillBar(data, entry.key, S.PinTarget(layout, entry.key, data.absent) or parent) or parent end
                local under = HiddenUnder(data, layout, children.parentOf, parent, 0)
                SetParentFaded(first, under, faded)
                SetParentFaded(second, under, faded)
            end
        end
        -- Faded before but not now (moved to another parent, or another layout): its own alpha back.
        if previous then
            for region in pairs(previous) do
                if not faded[region] and region.plateSmithParentFaded then Unfade(region) end
                previous[region] = nil
            end
        end
        if next(faded) then
            data.parentFaded, data.parentFadedSpare = faded, previous
        else
            data.parentFaded, data.parentFadedSpare = nil, faded
        end
    end

    -- Values are placed like every other part (a value on a bar is that bar's child); a bar that
    -- hides takes its values with it (ApplyParentVisibility).
    -- data.fillRiders: a custom part rides a bar's fill (a channel's reversed fill places it again: Lifecycle).
    UpdateValueAnchors = function(data)
        if data.valueAnchorsDirty then
            local riders = false
            for index = 1, VALUE_SLOT_COUNT do
                local key = VALUE_KEYS[index]
                local region = data.values[key]
                if region then
                    AnchorPart(data, region, key)
                    riders = riders or (data.layout[key] ~= nil and data.layout[key].fill ~= nil)
                end
            end
            data.valueAnchorsDirty, data.fillRiders = false, riders or nil
            -- What a text stops at may have moved: every stopped text fits again (StopText).
            if data.textStops and next(data.textStops) then FitStops(data) end
        end
        MarkVisibility(data)
    end

    -- The cast icon, square, level with the bar beside it, inside its left end (inside: the bar's height, over
    -- its fill), or hidden; and which texts show. beside: the bar is too slim to hold it (a names-only bar with
    -- its text under it), so inside draws as left. Returns whether it sits inside.
    local function CastIcon(data, size, beside)
        local profile, cast, icon = data.profile, data.cast, data.castIcon
        local inside = profile.castIcon == "inside" and not beside
        icon:SetSize(size, size)
        icon:ClearAllPoints()
        if profile.castIcon == "right" then
            icon:SetPoint("LEFT", cast, "RIGHT", 2, 0)
        elseif inside then
            icon:SetPoint("LEFT", cast, "LEFT", 0, 0)
        else
            icon:SetPoint("RIGHT", cast, "LEFT", -2, 0)
        end
        if profile.castIcon == "off" then icon:Hide() end
        return inside
    end
    local function CastTextShown(data)
        local profile, name = data.profile, data.castName
        if name.SetWordWrap then name:SetWordWrap(false) end
        name:SetShown(profile.castName ~= false)
        data.castTimeWanted = profile.castTime ~= false
        if not data.castTimeWanted then data.castTime:Hide() end
    end

    -- The cast bar's icon (square, the bar's height, beside it or inside its left end), time (inside the right
    -- end) and name: with the time shown the name runs from the left end (past an icon inside) to the time and is
    -- cut short before it. Both the layout's bar (Lifecycle's CastGeometry) and the names-only one (NameCast)
    -- draw this way.
    local function CastLayout(data, height, fontSize)
        local profile, cast, time, name = data.profile, data.cast, data.castTime, data.castName
        local inside = CastIcon(data, height)
        -- The spell's name and time in the cast part's Display choices (font, size, outline, shadow).
        Styles.StyledFont(data, "cast", time, fontSize)
        Styles.StyledFont(data, "cast", name, fontSize)
        time:ClearAllPoints()
        time:SetPoint("RIGHT", cast, "RIGHT", -3, 0)
        time:SetJustifyH("RIGHT")
        name:ClearAllPoints()
        if inside then name:SetPoint("LEFT", data.castIcon, "RIGHT", 3, 0) else name:SetPoint("LEFT", cast, "LEFT", 3, 0) end
        if profile.castTime ~= false then
            name:SetPoint("RIGHT", time, "LEFT", -2, 0)
            name:SetJustifyH("LEFT")
        else
            name:SetPoint("RIGHT", cast, "RIGHT", -3, 0)
            name:SetJustifyH("CENTER")
        end
        CastTextShown(data)
    end

    -- A cast on a names-only plate (settings namesOnlyCastFriendly, namesOnlyCastEnemy): the plate's own
    -- cast bar drawn small, a fixed width (never measured: a restricted plate's regions can refuse) under
    -- the name or the guild line pinned below it. namesOnlyCastText: "under", a slim bar with the
    -- spell's name and time small under it, cut at the bar's width; "inside", a small bar laid out as
    -- the layout's (CastLayout), its height fitting the cast part's text (Auto Font size: height - 2).
    -- data.nameCast: the bar is drawn this way; Lifecycle's rounds.SetNameCast switches it back.
    local UNDER_HEIGHT, UNDER_ICON, UNDER_FONT = 6, 12, 8
    local INSIDE_HEIGHT, INSIDE_MAX_HEIGHT, NAME_CAST_GAP = 10, 18, 2
    local NameCast = {}

    -- Whether this plate shows its cast that way: owned, never a restricted friendly plate, and a
    -- names-only friendly plate, or an enemy plate whose layout hides both its health and cast bars.
    -- A design for this place may turn it off (castOnNames = false, the Cities & inns Light starter).
    function NameCast.Wanted(data)
        if not data.own or data.restrictedFriendly then return false end
        if data.profile and data.profile.castOnNames == false then return false end
        local settings = GetSettings()
        if data.namesOnly then return settings.namesOnlyCastFriendly == true end
        if data.friendly ~= false or settings.namesOnlyCastEnemy ~= true then return false end
        local layout = data.layout
        return layout ~= nil and S.TurnedOff(layout.health) and S.TurnedOff(layout.cast)
    end

    -- The inside bar's height for the text it holds: 10, or the drawn Font size plus 2, at most 18.
    function NameCast.InsideHeight(data)
        local styles = data.profile and data.profile.styles
        local points = S.StyledFontSize(INSIDE_HEIGHT - 2, styles and styles.cast)
        local drawn = S.ScaledFontSize(points, GetSettings().textScale)
        return math.min(INSIDE_MAX_HEIGHT, math.max(INSIDE_HEIGHT, math.floor(drawn + 2.5)))
    end

    function NameCast.Place(data)
        local cast, guild = data.cast, data.layout and data.layout.guild
        local above = data.name
        if type(guild) == "table" and guild.parent == "name" and not S.TurnedOff(guild) and data.guild:IsShown() then
            above = data.guild
        end
        cast:ClearAllPoints()
        if cast.SetScale then cast:SetScale(1) end
        -- A layout could pin the name under the cast bar; the client refuses the loop, so the bar
        -- then sits under the plate's centre.
        if not pcall(cast.SetPoint, cast, "TOP", above, "BOTTOM", 0, -NAME_CAST_GAP) then
            cast:ClearAllPoints()
            cast:SetPoint("TOP", data.overlay, "CENTER", 0, -NAME_CAST_GAP)
        end
    end

    -- Under the bar: the icon level with the bar beside it, the time under its right end and the
    -- name from its left end to the time (centred across it with no time), cut short at the bar.
    local function UnderLayout(data, width)
        local profile, cast, time, name = data.profile, data.cast, data.castTime, data.castName
        cast:SetSize(width, UNDER_HEIGHT)
        CastIcon(data, UNDER_ICON, true)
        -- In the cast part's Display choices, as on the full bar.
        Styles.StyledFont(data, "cast", time, UNDER_FONT)
        Styles.StyledFont(data, "cast", name, UNDER_FONT)
        time:ClearAllPoints()
        time:SetPoint("TOPRIGHT", cast, "BOTTOMRIGHT", 0, -1)
        time:SetJustifyH("RIGHT")
        name:ClearAllPoints()
        name:SetPoint("TOPLEFT", cast, "BOTTOMLEFT", 0, -1)
        if profile.castTime ~= false then
            name:SetPoint("TOPRIGHT", time, "TOPLEFT", -2, 0)
            name:SetJustifyH("LEFT")
        else
            name:SetPoint("TOPRIGHT", cast, "BOTTOMRIGHT", 0, -1)
            name:SetJustifyH("CENTER")
        end
        CastTextShown(data)
    end

    function NameCast.Apply(data)
        data.nameCast = true
        local settings = GetSettings()
        local width = settings.namesOnlyCastWidth or 90
        if settings.namesOnlyCastText == "inside" then
            local height = NameCast.InsideHeight(data)
            data.cast:SetSize(width, height)
            CastLayout(data, height, INSIDE_HEIGHT - 2)
        else
            UnderLayout(data, width)
        end
        NameCast.Place(data)
    end

    local LAYOUT_PARTS = { "health", "power", "name", "level", "guild", "targetName", "cast", "threat", "tagged", "quest" }
    local LATE_LAYOUT_PARTS = { "raidIcon", "relationshipIcon", "pvpIcon", "classification", "buffs", "debuffs" }

    local function ApplyComponentLayout(data)
        Counters.componentLayout = Counters.componentLayout + 1
        -- Every part is placed where the layout's hierarchy draws it, from the plate's centre.
        data.layoutTransforms = nil -- sizes may have changed with the profile
        -- Hiding under a parent is worked out again for this layout (the flush's visibility pass).
        RestoreParentFaded(data)
        -- Every part lets go before any is placed: parts pin to each other, and a layout that pins
        -- them the other way round from the last one (a profile switch: name on level, then level
        -- on name) would otherwise anchor a part to one still anchored to it, which the client refuses.
        for _, key in ipairs(LAYOUT_PARTS) do data[key]:ClearAllPoints() end
        for _, key in ipairs(LATE_LAYOUT_PARTS) do data[key]:ClearAllPoints() end
        -- Combo points are made only on a plate that shows them (ComboPoints.lua).
        if data.combo then data.combo:ClearAllPoints() end
        if data.targetedBy then data.targetedBy:ClearAllPoints() end
        if data.actionIcon then data.actionIcon:ClearAllPoints() end
        if data.statusText then data.statusText:ClearAllPoints() end
        if data.looseMark then data.looseMark:ClearAllPoints() end
        if data.range then data.range:ClearAllPoints() end
        if data.behindYou then data.behindYou:ClearAllPoints() end
        if data.classIcon then data.classIcon:ClearAllPoints() end
        -- The Backdrop (Backdrop.lua) wraps parts placed here: let go and hidden until the visibility pass fits it again.
        if data.backdrop then
            data.backdrop:ClearAllPoints()
            data.backdrop:Hide()
            PS.Backdrop.Unfit(data.backdrop)
        end
        for index = 1, VALUE_SLOT_COUNT do
            local region = data.values[VALUE_KEYS[index]]
            if region then region:ClearAllPoints() end
        end
        if data.classificationIcon then data.classificationIcon:ClearAllPoints() end
        for _, key in ipairs(LAYOUT_PARTS) do AnchorPart(data, data[key], key) end
        if data.nameCast then NameCast.Place(data) end
        -- The loot bag takes the quest mark's place and scale.
        data.questLoot:ClearAllPoints()
        data.questLoot:SetPoint("CENTER", data.quest, "CENTER", 0, 0)
        if data.questLoot.SetScale then
            local quest = Transforms(data.layout, data).quest
            data.questLoot:SetScale(quest and quest.scale or 1)
        end
        data.valueAnchorsDirty = true
        UpdateValueAnchors(data)
        for _, key in ipairs(LATE_LAYOUT_PARTS) do AnchorPart(data, data[key], key) end
        if data.combo then AnchorPart(data, data.combo, "combo") end
        if data.targetedBy then AnchorPart(data, data.targetedBy, "targetedBy") end
        -- The Action icon is made only on a plate that reads it (ActionIcon.lua); a layout without the entry has none.
        if data.actionIcon and data.layout.actionIcon then AnchorPart(data, data.actionIcon, "actionIcon") end
        -- Likewise the Status text (ObjectStatus.lua), on an Objects plate that shows it.
        if data.statusText and data.layout.statusText then AnchorPart(data, data.statusText, "statusText") end
        -- The Loose mark is made only on a plate that shows it (LooseMark.lua); only Enemies layouts have the entry.
        if data.looseMark and data.layout.looseMark then AnchorPart(data, data.looseMark, "looseMark") end
        -- So are the Range and Behind you parts (Range.lua, Behind.lua).
        if data.range and data.layout.range then AnchorPart(data, data.range, "range") end
        if data.behindYou and data.layout.behindYou then AnchorPart(data, data.behindYou, "behindYou") end
        -- And the Class icon (Identity.lua's ClassMark); only Enemies' and Players' layouts have the entry.
        if data.classIcon and data.layout.classIcon then AnchorPart(data, data.classIcon, "classIcon") end
        -- The classification's icon is placed like its text, not centred on it: an empty text is
        -- 0 px wide, so an icon on its centre would sit half over the bar it is pinned to.
        if data.classificationIcon then AnchorPart(data, data.classificationIcon, "classification") end
        if data.textStops and next(data.textStops) then FitStops(data) end
        Styles.ApplyDrawOrder(data)
        MarkVisibility(data)
    end

    -- The stacked parts, sorted, once per layout table.
    local stackKeysCache = setmetatable({}, { __mode = "k" })
    local function StackKeys(layout)
        local keys = stackKeysCache[layout]
        if not keys then
            keys = {}
            for key, position in pairs(layout) do
                local parent = type(position) == "table" and position.parent and layout[position.parent]
                if parent and parent.stack and not position.free and position.visible ~= false and not position.removed then
                    keys[#keys + 1] = key
                end
            end
            table.sort(keys)
            -- keys.pinParents: parts a pinned part may meet (its parent and on up); while one is
            -- absent the pinned part meets the next, so their shown state places parts too. A
            -- turned-off pinned part with nothing under it is drawn nowhere, so it adds none.
            local pinParents, seen, hasChildren = {}, {}, {}
            for _, position in pairs(layout) do
                if type(position) == "table" and type(position.parent) == "string" then hasChildren[position.parent] = true end
            end
            for key, position in pairs(layout) do
                local parent = type(position) == "table" and S.ATTACH_EDGES[position.attach]
                    and (hasChildren[key] or not S.TurnedOff(position)) and position.parent
                for _ = 1, S.MAX_DEPTH do
                    if type(parent) ~= "string" or S.IsGroupKey(parent) or type(layout[parent]) ~= "table" then break end
                    if not seen[parent] and not CONTAINERS[parent] and not IS_VALUE_KEY[parent] then
                        seen[parent] = true
                        pinParents[#pinParents + 1] = parent
                    end
                    parent = layout[parent].parent
                end
            end
            table.sort(pinParents)
            keys.pinParents = pinParents
            -- keys.fillBars: the bars a part rides the fill of, ready to ride the next (S.FILL): their shown state
            -- decides which bar it meets.
            local fillBars = {}
            for _, position in pairs(layout) do
                if type(position) == "table" and position.fill == "next" and type(position.parent) == "string" then
                    fillBars[#fillBars + 1] = position.parent
                end
            end
            table.sort(fillBars)
            keys.fillBars = fillBars
            stackKeysCache[layout] = keys
        end
        return keys
    end

    -- Records the stacked parts' shown state on the plate. True when it changed since the last
    -- record (or the layout did): the plate's parts are then placed again.
    local function StackStateChanged(data)
        local layout = data.layout
        local keys = StackKeys(layout)
        local states = data.stackStates
        if not states then
            states = {}
            data.stackStates = states
        end
        local changed = data.stackStatesFor ~= layout
        for index = 1, #keys do
            local region = PartRegion(data, keys[index])
            local state = 0
            if region and region.IsShown then state = region:IsShown() and 2 or 1 end
            if states[index] ~= state then
                states[index] = state
                changed = true
            end
        end
        local pinParents, count = keys.pinParents, #keys
        for index = 1, #pinParents do
            local state = Absent(data, pinParents[index]) and 1 or 2
            if states[count + index] ~= state then
                states[count + index] = state
                changed = true
            end
        end
        count = count + #pinParents
        local fillBars = keys.fillBars
        for index = 1, #fillBars do
            local region = PartRegion(data, fillBars[index])
            local state = region and region.IsShown and region:IsShown() and 2 or 1
            if states[count + index] ~= state then
                states[count + index] = state
                changed = true
            end
        end
        for index = count + #fillBars + 1, #states do states[index] = nil end
        data.stackStatesFor = layout
        return changed
    end

    -- Stacks close up or open when one of their parts shows or hides, and a part pinned to a text
    -- follows that text's width.
    local function ReflowStacks(data, measure)
        if not (data.layout and data.own and data.overlay and HasStacks(data.layout)) then return end
        local changed = StackStateChanged(data)
        if changed or (measure and MeasuresChanged(data)) then ApplyComponentLayout(data) end
    end

    return {
        PartRegions = PartRegions, SafeSize = SafeSize, LineSize = LineSize, AnchorPart = AnchorPart,
        HasStacks = HasStacks, Transforms = Transforms, RestoreParentFaded = RestoreParentFaded, RegionAlpha = RegionAlpha,
        ApplyParentVisibility = ApplyParentVisibility, UpdateValueAnchors = UpdateValueAnchors,
        ApplyComponentLayout = ApplyComponentLayout, StackStateChanged = StackStateChanged, ReflowStacks = ReflowStacks,
        NameCast = NameCast, CastLayout = CastLayout,
    }
end