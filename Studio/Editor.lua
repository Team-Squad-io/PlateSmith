local _, PS = ...
local L = PS.L

local Options = assert(PS.Options, "PlateSmith EditorComponents missing")
local catalog = assert(Options.editorCatalog)
local Schema = assert(PS.ProfileSchema, "PlateSmith ProfileSchema missing")
local editorDefaults = catalog.editorDefaults
local editorOrder = catalog.editorOrder
local editorLabels = catalog.editorLabels
local editorDefinitions = catalog.editorDefinitions
local VALUE_SLOT_COUNT = catalog.VALUE_SLOT_COUNT
local editorProfiles = {
    -- With Type › Totems open (typeSampleNames): a totem, an enemy shaman's or your group's; its icon from its name as
    -- the plates find it, else its Data/Totems.lua key's spell (sampleTotem). With Type › Pets open: a pet, an enemy
    -- hunter's wolf or your group's imp; its icon its family's (samplePetFamily: the client's family ID).
    { key = "enemy", label = L["Enemies"], sampleName = L["Training Raider"],
        typeSampleNames = { totem = L["Searing Totem"], pet = L["Wolf"] }, sampleTotem = "Searing", samplePetFamily = 1 },
    { key = "friendlyPlayer", label = L["Players"], sampleName = L["Your Character"] },
    { key = "friendlyNPC", label = L["Friendly NPCs"], sampleName = L["Innkeeper Allison"],
        typeSampleNames = { totem = L["Mana Spring Totem"], pet = L["Imp"] }, sampleTotem = "Mana Spring",
        samplePetFamily = 23 },
    { key = "enemyPlayer", label = L["Enemy players"], sampleName = L["Arena Challenger"] },
    -- Objects: a book on the ground; with Test values' Quest unit, a quest object (questSampleName).
    { key = "object", label = L["Objects"], sampleName = L["Arathor and the Troll Wars"],
        questSampleName = L["Shipment of Iron"],
        -- With a Type open (Designs' object types): an object of that type (quest objects: questSampleName).
        typeSampleNames = { herb = L["Peacebloom"], ore = L["Tin Vein"], loot = L["Battered Chest"],
            corpse = L["Elder Gray Bear"],
            book = L["Arathor and the Troll Wars"], service = L["Mailbox"], other = L["Campfire"] } },
}
-- A totem icon part's picture in the preview (Totems.SampleIcon): the open tab's sample totem.
PS.Totems.SampleSource = function()
    for _, definition in ipairs(editorProfiles) do
        if definition.key == Options.editorProfile and definition.sampleTotem then
            return { name = definition.typeSampleNames.totem, key = definition.sampleTotem }
        end
    end
    return nil
end
-- A pet icon part's picture in the preview (Pets.SampleIcon): the open tab's sample pet.
PS.Pets.SampleSource = function()
    for _, definition in ipairs(editorProfiles) do
        if definition.key == Options.editorProfile and definition.samplePetFamily then
            return { family = definition.samplePetFamily }
        end
    end
    return nil
end
-- The inspector's controls for each part (Inspector's contexts); parts with none of their own
-- (shown, hidden and moved from the tree and the preview) use "other".
local editorContextForKey = {
    name = "name", level = "level", guild = "guild", targetName = "targetName",
    health = "health", power = "power", cast = "cast", quest = "quest", questLoot = "questLoot",
    raidIcon = "raidIcon", relationshipIcon = "relationshipIcon", pvpIcon = "pvpIcon", classification = "classification",
    buffs = "buffs", debuffs = "debuffs", threat = "threat", combo = "combo", targetedBy = "targetedBy", tagged = "tagged",
    actionIcon = "actionIcon", statusText = "statusText", looseMark = "looseMark", backdrop = "backdrop", range = "range",
    behindYou = "behindYou", classIcon = "classIcon",
}
for index = 1, VALUE_SLOT_COUNT do editorContextForKey["value" .. index] = "value" end
-- Settings search finds a part's Display rows through it (Search.lua).
Options.editorContextForKey = editorContextForKey

-- The inspector context for a part now: Blizzard's own name has its font rows only.
function Options:EditorPartContext(key)
    if key == "name" and self:IsEditorBlizzardNames() then return "blizzardName" end
    return editorContextForKey[key]
end
local editorDescriptions = {
    name = L["The unit's name."],
    level = L["The unit's level. By default it is pinned left of the name."],
    guild = L["A friendly player's guild, when the client supplies it."],
    targetName = L["Who this unit is targeting, when the client allows it."],
    health = L["The unit's health bar."],
    power = L["The unit's power (mana, rage, energy). Hidden on units without power."],
    cast = L["The unit's current cast, with its spell icon, name and time left."],
    threat = L["Your threat % and lead on this unit, when the client allows it."],
    tagged = L["Appears when another player or group has tagged this mob."],
    quest = L["Marks a unit that is part of an active quest. When it drops a quest item, a loot bag shows here instead."],
    questLoot = L["Shows instead of the quest mark when the unit can drop a quest item."],
    raidIcon = L["Shows the assigned Blizzard raid target icon."],
    relationshipIcon = L["Marks current group or guild members outdoors."],
    pvpIcon = L["Marks a PvP-flagged friendly player outdoors."],
    classIcon = L["The player's class, as its emblem. Players only: never on an NPC's plate."],
    classification = L["Shows elite, rare, rare elite, or world-boss status."],
    buffs = L["Buffs on this unit."],
    debuffs = L["Debuffs on this unit."],
    combo = L["Your combo points on your target's plate, in any form; an empty row only while you can build them."],
    targetedBy = L["Which group members target this enemy: a class-coloured badge each, where the game says."],
    actionIcon = L["The game's own icon for what you can do here: gather, mine, open, read, talk, train."],
    looseMark = L["Shows while the mob is loose: attacking someone who is not a tank, as the Tank window's LOOSE."],
    range = L["Whether your spells reach the unit: a dot, the distance or both, out of range by default. Hidden while the "
        .. "range is unknown."],
    behindYou = L["Shows on your target's plate while the game says it is behind the camera: an arrow or the words."],
    statusText = L["What the object needs and your skill, such as Mining 65 in your skill's colour, once you have hovered one like it."],
    backdrop = L["A box behind the parts you choose, like the game's tooltip: it fits round them as they show, or has a size of "
        .. "its own."],
}
for index = 1, VALUE_SLOT_COUNT do
    editorDescriptions["value" .. index] = L["A custom part: choose what it shows, then anchor and place it."]
end
local editorBlueprint = assert(Options.editorBlueprint, "PlateSmith EditorBlueprint missing")
local CopyEditorLayout = editorBlueprint.CopyLayout
-- What Studio edits: a plate type (editorProfile) and which of its designs (editorDesign: "world" or
-- a context, Core/Designs.lua), remembered per plate type for the session.
Options.editorProfile = "enemy"
Options.editorDesign = "world"
Options.editorDesignByType = {}
-- 100% is the plate's size in game. The preview zooms from 100% to 300%; it opens fitted, as
-- large as shows the whole plate up to PREVIEW_FIT_ZOOM.
local PREVIEW_ZOOM_MIN, PREVIEW_ZOOM_MAX, PREVIEW_ZOOM_DEFAULT = 1, 3, 1
local PREVIEW_FIT_ZOOM = 2
Options.editorPreviewZoom = PREVIEW_ZOOM_DEFAULT
Options.editorPreviewFit = true
Options.editorSnap = true

-- Friendly plates keep two layouts outdoors: names only and full plate (positions differ; styles
-- and rules are shared). Studio edits the one the plates use (the plate type's Show as) unless the
-- preview's switch picks the other (editorFriendlyView, for this session; a new Show as clears it).
-- A friendly plate type's Show as (Schema's FRIENDLY.Mode; default: the open tab's): names, full or off.
function Options:EditorShowAs(plateType)
    local settings = type(PS.GetSettings) == "function" and PS.GetSettings() or nil
    return Schema.FRIENDLY.Mode(settings, plateType or self.editorProfile)
end

function Options:EditorLiveFriendlyView()
    -- A totem or a pet shown as its name or icon draws over the layer's plate layout, whatever Show as says
    -- (Lifecycle's ApplyLayout), so its icon parts can draw.
    local display = self:EditorDisplayChoice()
    if display and display ~= "hidden" then return "full" end
    return self:EditorShowAs() == "names" and "names" or "full"
end

-- With Type › Totems or Type › Pets open on the Enemies or Friendly NPCs, that type's Display (Schema's TOTEMS or
-- PETS), else nil.
function Options:EditorDisplay()
    local display = Schema.TYPE_DISPLAYS[self:EditorObjectType() or ""]
    return display and display.PLATES[self.editorProfile] and display or nil
end
-- With Type › Totems or Type › Pets open, its Display as the plates read it (the type's Choice): nil for Plate.
function Options:EditorDisplayChoice()
    local display = self:EditorDisplay()
    return display and display.Choice(self:EditorProfileSettings()) or nil
end

-- Plate settings › Friendly plates › Show as for the open tab: the preview's Editing switch and its
-- remembered view (zoom and pan, per layout) follow the new choice at once.
function Options:SetEditorShowAs(mode)
    if not PS.SetFriendlyMode(self.editorProfile, mode) then return false end
    self.editorFriendlyView = nil
    return self:SetEditorProfile(self.editorProfile)
end

function Options:EditorFriendlyView()
    return self.editorFriendlyView or self:EditorLiveFriendlyView()
end

function Options:SetEditorFriendlyView(view)
    if view ~= "names" and view ~= "full" then return false end
    self.editorFriendlyView = view ~= self:EditorLiveFriendlyView() and view or nil
    return self:SetEditorProfile(self.editorProfile)
end

-- Enemies or Enemy players (whose layer sits on the Enemies' designs): hostile plates, one full layout.
function Options:IsEditorEnemy()
    return self.editorProfile == "enemy" or self.editorProfile == "enemyPlayer"
end

-- Objects (books, chests): one names-only layout, the name and the quest mark.
function Options:IsEditorObject()
    return self.editorProfile == "object"
end

function Options:CurrentEditorVariant()
    if self:IsEditorEnemy() or self:IsEditorObject() then return "full" end
    if self.editorDesign == "dungeon" then return "dungeon" end
    return self:EditorFriendlyView()
end

-- The edit target every PS.Set* and PS.Get* call in Studio passes (Core/Settings.lua): the plate
-- type for its World design, else "<type>@<design>"; on a tab with types (Objects; Enemies and Friendly NPCs:
-- Totems, Pets) with a Type chosen (EditorObjectType, Core/Designs.lua's types), that type's layer over the design:
-- "/<type>" after it.
function Options:EditorTarget()
    local design, target = self.editorDesign, self.editorProfile
    if design and design ~= "world" then target = target .. "@" .. design end
    local objectType = self:EditorObjectType()
    if objectType then target = target .. "/" .. objectType end
    return target
end

-- The open tab's open type (nil: its design itself, All objects or All NPCs), each tab its own (editorTypes).
function Options:EditorObjectType()
    local open = self.editorTypes and self.editorTypes[self.editorProfile]
    return open ~= nil and PS.Designs.IsType(self.editorProfile, open) and open or nil
end

-- The open type is the open tab's Totems (Type › Totems on the Enemies and Friendly NPCs); Pets: EditorObjectType.
function Options:IsEditorTotem()
    return self:EditorObjectType() == "totem"
end

-- The profile the preview draws (the edited design's); the import preview's plates draw their own.
function Options:EditorProfileSettings()
    return type(PS.GetPlateProfileSettings) == "function" and PS.GetPlateProfileSettings(self:EditorTarget()) or nil
end

-- Who draws the plates (Lifecycle's OwnsAppearance); the stored values stay auto, own and overlay.
local modeChoices = {
    { value = "auto", label = L["Automatic"],
        help = L["PlateSmith draws the plates, unless another nameplate addon does; then it adds its extras to those."] },
    { value = "own", label = L["PlateSmith"],
        help = L["PlateSmith always draws its own plates, even beside another nameplate addon."] },
    { value = "overlay", label = L["Blizzard, with PlateSmith extras"],
        help = L["Blizzard draws its own plates; PlateSmith adds its extras to them (Extras on Blizzard's plates) and "
            .. "still draws objects. Beside another addon's plates, its quest markers and threat text."] },
}

local friendlyChoices = {
    { value = "names", label = L["Names only"] },
    { value = "full", label = L["Full plates"] },
    { value = "off", label = L["Blizzard plates"] },
}

-- The Elite / rare mark's styles (Schema's classificationStyle; Nameplates/Identity.lua's ClassificationMark).
local classificationStyleChoices = {
    { value = "icon", label = L["Blizzard icons"],
        help = L["Blizzard's small winged icon beside the bar: gold elite, silver rare, a skull for a boss."] },
    { value = "dragon", label = L["Classic dragon"],
        help = L["The classic gold or silver dragon round the level, which moves to the bar's right end; a boss's skull."] },
    { value = "beforeName", label = L["Before the name"],
        help = L["The small winged icon right before the name, at its height, with the level before it."] },
    { value = "suffix", label = L["Level suffix"],
        help = L["No icon: the level reads 60+ (gold), 60R (silver), 60R+, or ?? in red for a boss."] },
    { value = "frame", label = L["Bar frame"],
        help = L["No icon: a thin gold or silver frame round the health bar, two for a rare elite, dark red for a boss."] },
    { value = "words", label = L["Words"], help = L["Elite, Rare, Rare elite or Boss beside the bar."] },
    { value = "letters", label = L["Letters"], help = L["+, R, R+ or BOSS beside the bar."] },
}
-- The mark's icon size (classificationIconSize), for the styles that draw Blizzard's icon.
local classificationIconSizeChoices = {
    { value = "auto", label = L["Auto"], help = L["18 px beside the bar; the name's text height before the name."] },
    { value = "standard", label = L["18 px"], help = L["Blizzard's own size, at the plate's scale."] },
    { value = "text", label = L["Text height"], help = L["As tall as the name's text."] },
}
-- Where a flagged ally's PvP colour goes (friendlyPvpColourOn; PvPMark.ColourOnBar).
local friendlyPvpPlaceChoices = {
    { value = "auto", label = L["Automatic"], help = L["The health bar; the name instead where the bar has a colour of "
        .. "its own (Custom, its class colour or a colour rule that always applies) or the plate shows no bar."] },
    { value = "bar", label = L["Health bar"], help = L["Always the health bar, over its class or Custom colour; the name "
        .. "on names-only plates."] },
    { value = "name", label = L["Name"], help = L["Always the name; the bar keeps its own colour."] },
    { value = "both", label = L["Both"], help = L["The health bar and the name."] },
}
local friendlyPvpChoices = {
    { value = "off", label = L["Off"] },
    { value = "colour", label = L["Colour"] },
    { value = "icon", label = L["Faction icon"] },
    { value = "both", label = L["Colour and icon"] },
}

-- Selected target: Edge (Gold edge until 1.4.0) stands for both stored styles, "border" (steady) and "halo"
-- (pulsing); the Target section's Pulse slowly box picks between them (Inspector).
local targetHighlightChoices = {
    { value = "off", label = L["Off"], help = L["No highlight: no glow and no target edge."] },
    { value = "border", label = L["Edge"],
        help = L["Light on the selected plate's text and bar edges, gold or in its Edge colour, steady or pulsing."] },
    { value = "glow", label = L["Soft glow behind"],
        help = L["A soft cloud of light behind the selected plate, under its bars and text, in a colour you choose."] },
}
local targetGlowColourChoices = {
    { value = "custom", label = L["Custom"], help = L["The colour picked beside it."] },
    { value = "class", label = L["Class"], help = L["A player's class colour; anything else its reaction colour."] },
    { value = "reaction", label = L["Reaction"],
        help = L["Red for hostile, orange for unfriendly, yellow for neutral, green for friendly."] },
    { value = "threat", label = L["Threat"],
        help = L["Threat: your threat colour on this target while you're in combat with it; your custom colour otherwise."] },
}
-- The soft glow's wrap (targetGlowWrap) and the parts Fit to parts may wrap (targetGlowParts; Schema's GLOW_PARTS).
local targetGlowWrapChoices = {
    { value = "parts", label = L["Fit to parts"],
        help = L["Follows the parts picked below as they show and hide; Width and Height add room around them."] },
    { value = "fixed", label = L["Fixed size"], help = L["A box of Width by Height, centred on the health bar."] },
}
local targetGlowPartChoices = {
    { value = "name", label = L["Name"] },
    { value = "health", label = L["Health bar"] },
    { value = "power", label = L["Power bar"] },
    { value = "cast", label = L["Cast bar"] },
}

local namesOnlyCastTextChoices = {
    { value = "under", label = L["Under the bar"],
        help = L["A slim bar with the spell's name and time small under it, cut short at the bar's width."] },
    { value = "inside", label = L["Inside the bar"],
        help = L["A small cast bar like the full plate's: the spell's name on the left and the time on the right, inside it."] },
}

local auraSourceChoices = {
    { value = "mine", label = L["Only mine (pet included)"] },
    { value = "all", label = L["Everyone's"] },
}

local function AddLabel(parent, text, x, y, template)
    return PS.UI.Controls.Label(parent, text, x, y, template)
end

local function WidgetName(key, suffix)
    local safeKey = key:gsub("[^%w_]", "_")
    return "PlateSmith" .. safeKey:sub(1, 1):upper() .. safeKey:sub(2) .. suffix
end

function Options:GetEditorLayout()
    return CopyEditorLayout(self.editorLayout)
end

function Options:ApplyEditorLayout(layout)
    PS.SetLayout(layout, self:EditorTarget(), self:CurrentEditorVariant())
    self:ReloadEditorLayout()
end

local ROW_HEIGHT, HEADER_HEIGHT, GROUP_GAP = 29, 30, 8

-- Folded groups show only their header bar; they stay folded for the session.
function Options:ToggleEditorGroup(groupKey)
    self.editorFoldedGroups = self.editorFoldedGroups or {}
    self.editorFoldedGroups[groupKey] = not self.editorFoldedGroups[groupKey] or nil
    self:RefreshEditorComponentList(PS.GetSettings())
end

-- A component's name in Studio: a custom value's own name when it has one.
function Options:EditorComponentLabel(key)
    if key == "name" and self:IsEditorBlizzardNames() then return L["Name (drawn by Blizzard)"] end
    -- Friendly NPCs' guild line is their title (PlateIdentity.NpcTitle).
    if key == "guild" and self.editorProfile == "friendlyNPC" then return L["Title"] end
    local position = type(key) == "string" and not key:match("^group%.%d+$") and self.editorLayout and self.editorLayout[key]
    if position and position.name and not key:match("^value%d+$") then return position.name end
    if type(key) == "string" and key:match("^value%d+$") then
        local profile = PS.GetPlateProfileSettings(self:EditorTarget())
        local slot = profile and profile.valueSlots and profile.valueSlots[key]
        if slot and slot.name then return slot.name end
    end
    return editorLabels[key] or key
end

-- Studio's confirm window: text, the action's button label, and what it does. One window,
-- reused; Escape or Cancel leaves everything as it was. PlateSmith's own window, not a
-- StaticPopup (that taints Blizzard's secure popup state).
function Options:ConfirmStudioAction(text, actionLabel, onConfirm)
    local dialog = self.editorConfirmDialog
    if not dialog then
        local Window = PS.UI.Window
        local chrome = self.studioChrome
        dialog = Window.Create("PlateSmithStudioConfirmDialog", {
            width = 420, height = 150, closeButton = false, closeOnEscape = true, movable = false,
            border = Window.colours.studio,
        })
        chrome.DressStudioDialog(dialog)
        dialog.text = chrome.DialogText(dialog, 26)
        -- The action (red: it changes things) and Cancel (dark).
        dialog.remove = chrome.CreateStudioButton(dialog, L["Remove"], 150, 32, "action")
        dialog.remove:SetScript("OnClick", function()
            dialog:Hide()
            if dialog.onConfirm then dialog.onConfirm() end
        end)
        dialog.remove:SetPoint("BOTTOM", dialog, "BOTTOM", -84, 22)
        dialog.cancel = chrome.CreateStudioButton(dialog, L["Cancel"], 150, 32)
        dialog.cancel:SetScript("OnClick", function() dialog:Hide() end)
        dialog.cancel:SetPoint("BOTTOM", dialog, "BOTTOM", 84, 22)
        self.editorConfirmDialog = dialog
    end
    dialog.onConfirm = onConfirm
    dialog.text:SetText(text)
    dialog.remove.label:SetText(actionLabel)
    dialog:Show()
    return dialog
end

-- Studio's name window (new, duplicate or rename a profile): a question, an edit box with its
-- current text highlighted, OK and Cancel. onAccept(text) returns ok, reason; a refusal shows
-- its reason and keeps the window open. PlateSmith's own window, not a StaticPopup.
function Options:PromptStudioName(text, initial, onAccept)
    local dialog = self.editorNameDialog
    if not dialog then
        local Window = PS.UI.Window
        local chrome = self.studioChrome
        dialog = Window.Create("PlateSmithStudioNameDialog", {
            width = 420, height = 190, closeButton = false, closeOnEscape = true, movable = false,
            border = Window.colours.studio,
        })
        chrome.DressStudioDialog(dialog)
        dialog.text = chrome.DialogText(dialog, 24)
        local edit = PS.UI.Controls.EditBox(dialog, { height = 32, fontSize = 15, insets = { 10, 10 },
            maxLetters = PS.Profiles.MAX_NAME_LENGTH, fill = { 0.02, 0.02, 0.03, 1 }, rule = { 0.89, 0.75, 0.13, 0.8 } })
        edit:SetPoint("TOPLEFT", dialog, "TOPLEFT", 40, -56)
        edit:SetPoint("TOPRIGHT", dialog, "TOPRIGHT", -40, -56)
        dialog.edit = edit
        dialog.error = dialog:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        dialog.error:SetFont(chrome.FONT, 13)
        dialog.error:SetTextColor(1, 0.45, 0.4)
        dialog.error:SetPoint("TOP", edit, "BOTTOM", 0, -8)
        local function Accept()
            local ok, reason = true, nil
            if dialog.onAccept then ok, reason = dialog.onAccept(edit:GetText()) end
            if ok then
                edit:ClearFocus()
                dialog:Hide()
            else
                -- Settings' refusals are English keys; Studio's own are already translated.
                dialog.error:SetText(reason and L[tostring(reason)] or L["That name cannot be used."])
            end
        end
        dialog.ok = chrome.CreateStudioButton(dialog, L["OK"], 150, 32, "primary")
        dialog.ok:SetScript("OnClick", Accept)
        dialog.ok:SetPoint("BOTTOM", dialog, "BOTTOM", -84, 22)
        dialog.cancel = chrome.CreateStudioButton(dialog, L["Cancel"], 150, 32)
        dialog.cancel:SetScript("OnClick", function() edit:ClearFocus() dialog:Hide() end)
        dialog.cancel:SetPoint("BOTTOM", dialog, "BOTTOM", 84, 22)
        edit:SetScript("OnEnterPressed", Accept)
        edit:SetScript("OnEscapePressed", function() edit:ClearFocus() dialog:Hide() end)
        self.editorNameDialog = dialog
    end
    dialog.onAccept = onAccept
    dialog.text:SetText(text)
    dialog.error:SetText("")
    dialog.edit:SetText(initial or "")
    dialog:Show()
    dialog.edit:SetFocus()
    if dialog.edit.HighlightText then dialog.edit:HighlightText() end
    return dialog
end

function Options:ConfirmRemoveValueSlot(key)
    return self:ConfirmStudioAction(string.format(L["Remove %s from this plate?"], self:EditorComponentLabel(key)),
        L["Remove"], function() self:RemoveValueSlot(key) end)
end

-- Selects a custom value and puts the cursor in its name, all of it highlighted to type over.
function Options:BeginEditorRename(key)
    if type(key) ~= "string" or not key:match("^value%d+$") then return false end
    if self.selectedComponent ~= key then self:SelectEditorComponent(key) end
    local edit = self.editorComponentNameEdit
    if not edit then return false end
    edit:SetFocus()
    if edit.HighlightText then edit:HighlightText() end
    return true
end

-- Rename in the tree, on the row itself (right-click > Rename, or double-click a group or
-- part): an edit box over the row's label, its name highlighted to type over. Enter or
-- clicking away keeps it, Escape cancels, blank goes back to the default name.
function Options:BeginEditorTreeRename(key)
    if type(key) ~= "string" or not (self.editorLayout and self.editorLayout[key]) then return false end
    local isGroup = key:match("^group%.%d+$")
    local row = isGroup and self.editorCustomGroupHeaders and self.editorCustomGroupHeaders[key]
        or self.editorComponentButtons and self.editorComponentButtons[key]
    if not (row and row.label) then return false end
    -- The row being named is the selected one.
    if isGroup and self.editorSelectedGroup ~= key then self:SelectEditorGroup(key)
    elseif not isGroup and self.selectedComponent ~= key then self:SelectEditorComponent(key) end
    local edit = self.editorTreeRenameEdit
    if not edit then
        edit = PS.UI.Controls.EditBox(row, { fontSize = 15, colour = { 1, 0.86, 0.3 }, insets = { 4, 4 },
            maxLetters = Schema.VALUE_NAME_LENGTH, fill = { 0.03, 0.03, 0.04, 0.95 }, rule = { 0.89, 0.75, 0.13, 0.9 } })
        local function Finish(instance, keep)
            if not instance.renaming then return end
            local renamingKey, label = instance.renaming, instance.renamingLabel
            instance.renaming = nil
            instance:ClearFocus()
            instance:Hide()
            if label then label:Show() end
            if not keep then return end
            local text = instance:GetText()
            -- Each path refreshes the tree and the inspector.
            if renamingKey:match("^group%.%d+$") then
                self:RenameEditorGroup(renamingKey, text)
            elseif renamingKey:match("^value%d+$") then
                PS.SetPlateValueSlot(self:EditorTarget(), renamingKey, "name", text)
                self:RefreshEditorAppearance(PS.GetSettings())
            else
                -- A built-in part's own name in the tree (blank: its standard name).
                PS.RenameComponent(renamingKey, text, self:EditorTarget(), self:CurrentEditorVariant())
                self:ReloadEditorLayout()
            end
        end
        edit:SetScript("OnEnterPressed", function(instance) Finish(instance, true) end)
        edit:SetScript("OnEscapePressed", function(instance) Finish(instance, false) end)
        edit:SetScript("OnEditFocusLost", function(instance) Finish(instance, true) end)
        edit.Finish = Finish
        self.editorTreeRenameEdit = edit
    end
    if edit.renaming then edit.Finish(edit, true) end
    edit:SetParent(row)
    edit:SetFrameLevel(row:GetFrameLevel() + 5)
    edit:ClearAllPoints()
    edit:SetPoint("LEFT", row.label, "LEFT", -4, 0)
    edit:SetPoint("RIGHT", row, "RIGHT", -28, 0)
    edit:SetHeight(24)
    local position = self.editorLayout and self.editorLayout[key]
    edit:SetText(isGroup and (position and position.name or row.label:GetText() or "") or self:EditorComponentLabel(key))
    edit.renaming, edit.renamingLabel = key, row.label
    row.label:Hide()
    edit:Show()
    edit:SetFocus()
    if edit.HighlightText then edit:HighlightText() end
    return true
end

function Options:RemoveValueSlot(key)
    if type(key) ~= "string" or not key:match("^value%d+$") then return false end
    -- Everything goes (settings, style, rules): the next part added here starts fresh.
    if not PS.ResetValueSlot(self:EditorTarget(), key) then return false end
    self:RefreshEditorAppearance(PS.GetSettings())
    if self.selectedComponent == key then self:SelectEditorComponent("health") end
    return true
end

-- The tree: groups and parts as one hierarchy, children indented under their parent.
local TREE_INDENT = 26

-- Not while the Enemy players gate hides the tree (DesignRow.lua): taking it down refreshes it.
function Options:RefreshEditorComponentList(settings, revealKey)
    local content = self.editorListContent
    if not content or self.editorPlayersGated then return end
    local layout = self.editorLayout or {}
    self.editorCustomGroupHeaders = self.editorCustomGroupHeaders or {}
    for key in pairs(layout) do
        if key:match("^group%.%d+$") and not self.editorCustomGroupHeaders[key] and self.CreateEditorGroupHeader then
            self.editorCustomGroupHeaders[key] = self:CreateEditorGroupHeader(content, key)
        end
    end
    for _, header in pairs(self.editorCustomGroupHeaders) do header:Hide() end
    for _, button in pairs(self.editorComponentButtons or {}) do button:Hide() end
    -- The tree's working tables (its index, counts, rows' lists and records) are its own, filled again on each
    -- refresh: read them, never keep one.
    local work = self.editorTreeWork
    if not work then
        work = { tops = {}, rows = {}, headers = {}, records = {}, children = {}, roots = {}, index = {},
            counts = { all = {}, used = {}, shown = {} } }
        self.editorTreeWork = work
    end
    -- Who sits under whom, and each group's parts (all, and shown), worked out once.
    local tree = self:EditorTreeIndex(settings, work.index)
    local counts = self:EditorTreeCounts(settings, work.counts)
    -- The search field narrows the tree to parts whose name contains its text, with their parents.
    local query = self.editorSearchText and self.editorSearchText:lower() or ""
    local matched
    if query ~= "" then
        matched = {}
        for key in pairs(layout) do
            if not key:match("^group%.%d+$") and self:IsEditorComponentRelevant(key, settings)
                and self:EditorComponentLabel(key):lower():find(query, 1, true) then
                local current, depth = key, 0
                while current and depth <= Schema.MAX_DEPTH do
                    matched[current] = true
                    current, depth = layout[current] and layout[current].parent, depth + 1
                end
            end
        end
    end
    local width, y, revealTop, tops, rows = content:GetWidth(), 0, nil, work.tops, work.rows
    local headers, records = work.headers, work.records
    for index = #tops, 1, -1 do tops[index] = nil end
    for index = #rows, 1, -1 do rows[index] = nil end
    for index = #headers, 1, -1 do headers[index] = nil end
    -- A row's record: { frame, top, height, key, partKey, parentKey, depth, isGroup }.
    local function Row(frame, top, height, key, partKey, parentKey, depth, isGroup)
        local record = records[#rows + 1] or {}
        records[#rows + 1] = record
        record.frame, record.top, record.height, record.key, record.partKey = frame, top, height, key, partKey
        record.parentKey, record.depth, record.isGroup = parentKey, depth, isGroup
        rows[#rows + 1] = record
    end
    -- Blizzard's own friendly plate (dungeons): its name is the one part; nothing can be added,
    -- grouped, hidden or placed.
    local native = self:IsEditorBlizzardNames(settings)
    if self.editorAddButton then PS.SaveBar.SetAvailable(self.editorAddButton, not native) end
    -- The Plate row: the whole plate's size and scale.
    local plateRow = self.editorPlateRow
    if plateRow then
        plateRow:ClearAllPoints()
        plateRow:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
        plateRow:SetWidth(width)
        plateRow:SetSelected(self.editorInspectingPlate)
        plateRow:SetShown(query == "" and not native)
        if query == "" and not native then
            tops[#tops + 1] = 0
            Row(plateRow, 0, HEADER_HEIGHT - 2)
            y = HEADER_HEIGHT + 2
        end
    end

    local function Visible(key)
        if matched then return matched[key] end
        if key:match("^group%.%d+$") then
            -- A group whose parts this plate type does not use is hidden; an empty one shows.
            return #self:EditorTreeChildren(key, settings, tree) > 0 or counts.all[key] == nil
        end
        return true
    end

    local function Node(key, parentKey, depth, last)
        local isGroup = key:match("^group%.%d+$") ~= nil
        local indent = depth * TREE_INDENT
        -- One list per depth: a node's list is read again after its children (one deeper) are laid out.
        local children = work.children[depth] or {}
        work.children[depth] = children
        for index = #children, 1, -1 do children[index] = nil end
        for _, child in ipairs(self:EditorTreeChildren(key, settings, tree)) do
            if Visible(child) then children[#children + 1] = child end
        end
        local folded = self.editorFoldedGroups and self.editorFoldedGroups[key] and query == ""
        if isGroup then
            local header = self.editorCustomGroupHeaders[key]
            if not header then return end
            headers[#headers + 1] = header
            header:SetSelected(self.editorSelectedGroup == key)
            header:ClearAllPoints()
            header:SetPoint("TOPLEFT", content, "TOPLEFT", indent, -y)
            header:SetWidth(width - indent)
            header.label:SetText(self:EditorNodeLabel(key))
            header:Show()
            tops[#tops + 1] = y
            Row(header, y, HEADER_HEIGHT - 4, key, nil, parentKey, depth, true)
            -- Three states: all shown, none shown, or mixed (the eye's half-lit look).
            local total, shown = counts.used[key] or 0, counts.shown[key] or 0
            local tick = header.visibility
            tick.mixed = shown > 0 and shown < total
            tick:SetChecked(shown > 0 and not tick.mixed)
            header.folded = folded and true or false
            if header.SetFolded then header:SetFolded(header.folded) end
            y = y + HEADER_HEIGHT
        else
            -- Made here the first time the tree shows it (Frame.lua).
            local button = self.editorComponentButtons[key]
            if not button then return end
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", content, "TOPLEFT", indent, -y)
            button:SetWidth(width - indent)
            button.label:SetText(self:EditorComponentLabel(key))
            -- Without its eye (Blizzard's own name), the label takes the eye's place.
            button.label:SetPoint("LEFT", button, "LEFT", native and 35 or 70, 0)
            tops[#tops + 1] = y
            Row(button, y, ROW_HEIGHT - 1, key, key, parentKey, depth)
            -- The connector from the parent's eye: none at the top level; it stops at the last child.
            if button.connectors then
                local bright = self:StudioAccess().highContrast
                for _, line in ipairs(button.connectors) do
                    line:SetShown(depth > 0)
                    line:SetColorTexture(bright and 0.95 or 0.72, bright and 0.85 or 0.58, bright and 0.6 or 0.36, bright and 1 or 0.9)
                end
                button.connectors[1]:SetHeight(last and 15 or ROW_HEIGHT)
            end
            if button.visibility then
                button.visibility:SetChecked(self:IsEditorPartShown(key, settings))
                button.visibility:SetShown(not native)
            end
            -- A part with children folds like a group.
            if button.fold then
                button.fold:SetShown(#children > 0)
                button.fold:SetFolded(folded and true or false)
            end
            button:Show()
            if key == revealKey then revealTop = y end
            y = y + ROW_HEIGHT
        end
        local top = tops[#tops]
        if folded then
            if revealKey and self:IsEditorUnder(revealKey, key) then revealTop = y - (isGroup and HEADER_HEIGHT or ROW_HEIGHT) end
            return
        end
        for index, child in ipairs(children) do Node(child, key, depth + 1, index == #children) end
        -- A part with children, not its parent's last: its line down to the next sibling runs past
        -- its children's rows, so the parent's line has no break.
        if not isGroup and #children > 0 and not last and depth > 0 then
            local button = rawget(self.editorComponentButtons, key)
            if button and button.connectors then button.connectors[1]:SetHeight(y - top) end
        end
        if isGroup then y = y + GROUP_GAP end
    end
    local roots = work.roots
    for index = #roots, 1, -1 do roots[index] = nil end
    for _, key in ipairs(self:EditorTreeChildren(nil, settings, tree)) do
        if Visible(key) then roots[#roots + 1] = key end
    end
    for index, key in ipairs(roots) do Node(key, nil, 0, index == #roots) end
    -- No gap after the last group: the list ends at its last row.
    if #roots > 0 and roots[#roots]:match("^group%.%d+$") then y = y - GROUP_GAP end
    content:SetHeight(math.max(1, y))
    self.editorTreeHeaders = headers

    local scroll = self.editorListScroll
    local viewHeight = scroll:GetHeight()
    if scroll.GetVerticalScroll and scroll.SetVerticalScroll then
        local offset = math.min(scroll:GetVerticalScroll() or 0, math.max(0, y - viewHeight))
        if revealTop then
            if revealTop < offset then offset = revealTop
            elseif revealTop + ROW_HEIGHT > offset + viewHeight then offset = revealTop + ROW_HEIGHT - viewHeight end
        end
        scroll:SetVerticalScroll(math.max(0, offset))
    end
    self.editorListRows = rows
    if self.editorListScrollBar then
        self.editorListScrollBar.snapTops = tops
        self.editorListScrollBar.onScrolled = function(offset) self:FadeEditorListOverflow(offset) end
        self.editorListScrollBar:Sync()
    end
    self:FadeEditorListOverflow(scroll.GetVerticalScroll and scroll:GetVerticalScroll() or 0)
    self:ApplyEditorListInk()
    -- What the open design changes from World, in the tree and the inspector (Marks.lua).
    if self.RefreshEditorMarks then self:RefreshEditorMarks() end
end

-- Rows the list's bottom edge would cut through are hidden (and unclickable) until scrolled to,
-- so the list only ever shows whole rows.
function Options:FadeEditorListOverflow(offset)
    local scroll = self.editorListScroll
    if not scroll or not self.editorListRows then return end
    local bottom = (offset or 0) + scroll:GetHeight()
    for _, row in ipairs(self.editorListRows) do
        local whole = row.top + row.height <= bottom + 0.5
        row.frame:SetAlpha(whole and 1 or 0)
        if row.frame.EnableMouse then row.frame:EnableMouse(whole) end
    end
end

-- The tree's labels: light on its dark panel, the selected part in gold (white and yellow in
-- high contrast).
function Options:ApplyEditorListInk()
    local highContrast = self:StudioAccess().highContrast
    for key, button in pairs(self.editorComponentButtons or {}) do
        local selected = key == self.selectedComponent
        if highContrast then
            button.label:SetTextColor(1, selected and 0.86 or 1, selected and 0.2 or 1)
        else
            button.label:SetTextColor(selected and 1 or 0.93, selected and 0.82 or 0.87, selected and 0.12 or 0.73)
        end
        button.label:SetShadowColor(0, 0, 0, 1)
    end
end

-- Whether the tree's eye shows key as shown: the eye alone decides (Settings' Show on plates
-- boxes only set the eyes).
function Options:IsEditorPartShown(key)
    local position = self.editorLayout and self.editorLayout[key]
    return position ~= nil and position.visible ~= false
end

local function WritePartVisibility(self, key, visible)
    PS.SetComponentVisibility(key, visible, self:EditorTarget(), self:CurrentEditorVariant())
end

-- After an eye: every control refreshes, so a Show on plates box shows the eyes' new state, and
-- the layout, preview and tree follow.
-- The selection box follows: it goes when the selected part is hidden and comes back when it shows.
local function AfterPartVisibility(self)
    self:Refresh(true)
    self:UpdateEditorSelectionHandles()
end

function Options:SetEditorGroupVisibility(groupKey, visible)
    for _, key in ipairs(editorOrder) do
        if self:IsEditorUnder(key, groupKey) and self:IsEditorComponentRelevant(key) then
            WritePartVisibility(self, key, visible)
        end
    end
    AfterPartVisibility(self)
end

-- Whether this plate type can take another value, and the free slot it would use; then how many are free.
-- A slot free in every design of the plate type (Settings' FreeValueSlot), so a part added in one
-- design never lands on a slot another design uses.
function Options:EditorFreeValueSlot()
    if self:IsEditorObject() then return nil, "plate" end
    if not self:IsEditorEnemy() and self.editorDesign ~= "dungeon"
        and self:EditorFriendlyView() ~= "full" then return nil, "plate" end
    if type(PS.FreeValueSlot) ~= "function" then return nil, "plate" end
    local key, count = PS.FreeValueSlot(self:EditorTarget())
    if key then return key, count end
    return nil, "full"
end

-- Adds a value showing source (default Health %), inside the selected group if there is one.
function Options:AddValueSlot(source, kind)
    local key = self:EditorFreeValueSlot()
    if not key then return false end
    PS.SetPlateValueSlot(self:EditorTarget(), key, "kind", kind)
    if not PS.SetPlateValueSlot(self:EditorTarget(), key, "source", source or "healthPercent") then return false end
    if self.editorSelectedGroup then
        PS.SetComponentParent(key, self.editorSelectedGroup, nil, self:EditorTarget(), self:CurrentEditorVariant())
    end
    self:ReloadEditorLayout()
    self:SelectEditorComponent(key)
    return true
end

-- A copy of a value in a free slot: its settings, a little below it, under the same parent.
function Options:DuplicateEditorValue(key)
    local copy = self:EditorFreeValueSlot()
    local profile = PS.GetPlateProfileSettings(self:EditorTarget())
    local slot = profile and profile.valueSlots and profile.valueSlots[key]
    local position = self.editorLayout and self.editorLayout[key]
    if not copy or not slot or not position then return false end
    PS.ResetValueSlot(self:EditorTarget(), copy)
    -- One write, one refresh: every field is checked before any is stored.
    local fields = {}
    for _, field in ipairs({ "kind", "source", "anchor", "layer", "whenMissing", "fontSize", "template", "width",
        "height", "icon", "colour" }) do
        if slot[field] ~= nil then fields[field] = slot[field] end
    end
    for _, field in ipairs(Schema.IMAGE.FIELDS) do
        if slot[field] ~= nil then fields[field] = slot[field] end
    end
    PS.SetPlateValueSlotFields(self:EditorTarget(), copy, fields)
    -- Its style and rules come along: a duplicate looks and behaves the same.
    local style = profile.styles and profile.styles[key]
    if style then PS.ApplyStylePreset(self:EditorTarget(), copy, { style = style }) end
    local rules = profile.rules and profile.rules[key]
    if rules then PS.SetPartRules(self:EditorTarget(), copy, rules) end
    local variant = self:CurrentEditorVariant()
    PS.SetComponentParent(copy, position.parent, nil, self:EditorTarget(), variant)
    PS.SetComponentPosition(copy, position.x, position.y - 12, self:EditorTarget(), variant)
    PS.SetComponentScale(copy, position.scale or 1, self:EditorTarget(), variant)
    self:ReloadEditorLayout()
    self:SelectEditorComponent(copy)
    return copy
end

-- Puts a deleted part back (inside the selected group if there is one) and selects it.
function Options:AddEditorComponent(key)
    if not PS.RestoreComponent(key, self.editorSelectedGroup, self:EditorTarget(), self:CurrentEditorVariant()) then
        return false
    end
    self.editorSelectedGroup = nil
    self:ReloadEditorLayout()
    self:SelectEditorComponent(key)
    return true
end

-- Settings › Optional parts' Add, for a part off the plate everywhere: Studio on plateType's World design, the part put
-- back there by + Add's route and selected.
function Options:RestoreOptionalPart(key, plateType)
    if not self:OpenEditorDesign(plateType, "world") then return false end
    -- World itself, not a Type's layer left open on that tab (Type › Totems would take the part instead).
    if self:EditorObjectType() and not self:SetEditorObjectType(nil) then return false end
    self:SetEditorInspectorPage("components")
    self.editorSelectedGroup = nil
    return self:AddEditorComponent(key)
end

function Options:RemoveEditorComponent(key)
    if not PS.RemoveComponent(key, self:EditorTarget(), self:CurrentEditorVariant()) then return false end
    if self.selectedComponent == key then self.selectedComponent = nil end
    self:ReloadEditorLayout()
    self:SelectEditorPlate()
    return true
end

function Options:ResetEditorNode(key)
    if not PS.ResetComponent(key, self:EditorTarget(), self:CurrentEditorVariant()) then return false end
    self:ReloadEditorLayout()
    self:RefreshEditorInspectorContext()
    self:UpdateEditorSelectionHandles()
    return true
end

-- Delete, by kind: a group (its contents move up), a value (its slot is freed), a built-in part
-- (it can be added back from + Add). Each asks first.
function Options:DeleteEditorNode(key)
    if key:match("^group%.%d+$") then return self:ConfirmDeleteEditorGroup(key) end
    if key:match("^value%d+$") then return self:ConfirmRemoveValueSlot(key) end
    return self:ConfirmStudioAction(string.format(L["Delete %s? Add it back any time from + Add."],
        self:EditorComponentLabel(key)), L["Delete"], function() self:RemoveEditorComponent(key) end)
end

-- The + Add menu: { text, func, disabled, children } entries. Parts by type; one that is on the
-- plate (or not used by this plate type) is listed but off, with the reason.
local ADD_MENU = {
    { label = L["Text"], keys = { "name", "level", "guild", "threat", "tagged", "targetName", "statusText", "range" },
        tip = L["Built-in text parts: the name, level, threat and the like."] },
    { label = L["Bars"], keys = { "health", "power", "cast" }, tip = L["The health, power and cast bars."] },
    { label = L["Icons"], keys = { "quest", "questLoot", "raidIcon", "relationshipIcon", "pvpIcon", "classification", "combo",
        "targetedBy", "actionIcon", "looseMark", "behindYou", "classIcon" }, tip = L["Built-in marks and icons."] },
    { label = L["Auras"], keys = { "buffs", "debuffs" }, tip = L["The rows of buff and debuff icons."] },
    { label = L["Boxes"], keys = { "backdrop" }, tip = L["The box behind an object's parts."] },
}
-- Settings search lists a deleted part under its category here.
Options.editorAddMenu = ADD_MENU
-- Each entry's tooltip line: what it adds. Parts other addons register say so.
ADD_MENU.TIPS = {
    name = L["The unit's name."], level = L["The unit's level."],
    guild = L["A player's guild name; on Friendly NPCs, their title (such as <Innkeeper>)."],
    threat = L["Your threat on the unit, as text."], tagged = L["A word while another player or group has tagged the mob."],
    targetName = L["The name of whoever the unit targets."], statusText = L["What an object needs, and your skill."],
    range = L["Whether the unit is in your range, as a dot or the distance; on Objects, whether you can reach it."],
    health = L["The health bar."], power = L["The power bar: mana, rage or energy."], cast = L["The cast bar."],
    quest = L["A mark on units and objects your quests need."],
    questLoot = L["The bag that shows in the quest mark's place while a unit drops a quest item."],
    raidIcon = L["The raid target mark: skull, cross, star..."],
    relationshipIcon = L["An icon over group members, guild members and friends."], pvpIcon = L["The PvP flag."],
    classification = L["The elite or rare mark."], combo = L["Your combo points, on your target's plate."],
    targetedBy = L["Which of your group target the unit."],
    actionIcon = L["The game's icon for what you can do with it: loot, talk, gather..."],
    looseMark = L["A mark while the mob is loose, for tanks."],
    behindYou = L["Marks your target's plate while the game says it is behind you."],
    classIcon = L["The player's class emblem, on players' plates."],
    buffs = L["The unit's buffs."], debuffs = L["The unit's debuffs."], backdrop = L["A box behind the plate's parts."],
}
-- New in 1.4.0 and 1.4.1: a tag after the entry's name.
ADD_MENU.NEW = { range = true, behindYou = true, classIcon = true }

function Options:EditorAddMenuEntries()
    local newTag = L["New"]
    local entries = { { text = L["Group"], func = function() self:AddEditorGroup() end,
        tooltip = L["An empty group, to hold parts that move and stack together."] } }
    local listed = {}
    -- An entry that cannot be added is greyed, its name as it is; why is the last line of its tooltip.
    local function Off(entry, why)
        local tip = entry.tooltip
        local text = type(tip) == "table" and tip.text or tip
        entry.disabled = true
        entry.tooltip = { title = type(tip) == "table" and tip.title or entry.text,
            text = text and (text .. "\n" .. why) or why }
        return entry
    end
    local function PartEntry(key)
        listed[key] = true
        local position = self.editorLayout and self.editorLayout[key]
        local label = self:EditorComponentLabel(key)
        local entry = { text = label, func = function() self:AddEditorComponent(key) end,
            tooltip = ADD_MENU.TIPS[key] or L["A part another addon added."], tag = ADD_MENU.NEW[key] and newTag or nil }
        if not self:IsEditorComponentRelevant(key, nil, true) then
            entry.notUsed = true
            Off(entry, L["Not used here."])
        elseif not (position and position.removed) then
            Off(entry, L["Already on the plate."])
        end
        return entry
    end
    -- A category with nothing to add is greyed too; its tooltip says why.
    local function Category(label, children, tooltip)
        local used, unused, open = false, false, false
        for _, child in ipairs(children) do
            if child.notUsed then unused = true else used = true end
            open = open or not child.disabled
        end
        local entry = { text = label, children = children, tooltip = tooltip }
        if open then return entry end
        return Off(entry, not used and L["Not used here."] or unused and L["Nothing here to add."]
            or L["All of these are already on the plate."])
    end
    for _, category in ipairs(ADD_MENU) do
        local children = {}
        for _, key in ipairs(category.keys) do children[#children + 1] = PartEntry(key) end
        entries[#entries + 1] = Category(category.label, children, category.tip)
    end
    -- Parts other addons registered.
    local others = {}
    for _, key in ipairs(editorOrder) do
        if not listed[key] and not key:match("^value%d+$") then others[#others + 1] = PartEntry(key) end
    end
    if #others > 0 then
        entries[#entries + 1] = Category(L["Other"], others, L["Parts other addons added."])
    end
    local free, reason = self:EditorFreeValueSlot()
    -- Under Type › Totems, what a totem never fills (power, threat) is greyed.
    local totem = self:IsEditorTotem()
    local function TotemOff(entry, source)
        if totem and Options.editorNeverOnTotemSource[source] then Off(entry, L["Not used here."]) end
        return entry
    end
    local values = {}
    for _, choice in ipairs(catalog.valueSourceChoices or {}) do
        values[#values + 1] = TotemOff({ text = choice.label, disabled = not free,
            tooltip = choice.preview and string.format(L["A text part showing %s, such as %s."], choice.label, choice.preview)
                or string.format(L["A text part showing %s."], choice.label),
            func = function() self:AddValueSlot(choice.value) end }, choice.value)
    end
    local why = reason == "full" and L["All custom parts are in use."] or L["Not on this plate type."]
    local custom = { text = L["Custom part"], children = values,
        tooltip = L["A text part of your own, showing the value you pick."] }
    entries[#entries + 1] = free and custom or Off(custom, why)
    -- Shapes: a bar filled by a percentage, a box, an image (custom parts that are not text). An image is a part of
    -- kind icon, as it was saved when it was called Icon.
    local shapes = {
        { text = L["Bar (health %)"], func = function() self:AddValueSlot("healthPercent", "bar") end,
            tooltip = L["A bar of your own, filled by the unit's health %."] },
        { text = L["Bar (power %)"], func = function() self:AddValueSlot("powerPercent", "bar") end,
            tooltip = L["A bar of your own, filled by the unit's power %."] },
        { text = L["Bar (threat %)"], func = function() self:AddValueSlot("threatPercent", "bar") end,
            tooltip = L["A bar of your own, filled by your threat %."] },
        { text = L["Box"], func = function() self:AddValueSlot("static", "box") end,
            tooltip = L["A box of your own, a fill and an edge, to sit behind or around parts."] },
        { text = L["Image"], func = function() self:AddValueSlot("static", "icon") end, tag = newTag,
            tooltip = { title = L["Image"], text = L["A picture: one of PlateSmith's, a game atlas, shared media or your own "
                .. "files (Settings › My media). Pin it to a bar's fill to ride the value."] } },
    }
    -- Type › Totems open: the totem's own icon, an image pinned over the name (ProfilePresets.TOTEM_ICON); Type › Pets:
    -- the pet's family icon (PET_ICON).
    if self:IsEditorTotem() then
        shapes[#shapes + 1] = { text = L["Totem icon"], func = function() self:AddEditorDecorations(PS.ProfilePresets.TOTEM_ICON) end,
            tag = newTag, tooltip = { title = L["Totem icon"], text = L["Each totem's own spell icon, an image you move, size "
                .. "and pin like any part. Display › Icon shows only it."] } }
    elseif self:EditorObjectType() == "pet" then
        shapes[#shapes + 1] = { text = L["Pet icon"], func = function() self:AddEditorDecorations(PS.ProfilePresets.PET_ICON) end,
            tag = newTag, tooltip = { title = L["Pet icon"], text = L["Each pet's family icon (a wolf's, an imp's), an image "
                .. "you move, size and pin like any part. Display › Icon shows only it."] } }
    end
    for _, shape in ipairs(shapes) do shape.disabled = not free end
    TotemOff(shapes[2], "powerPercent")
    TotemOff(shapes[3], "threatPercent")
    local shape = { text = L["Shape"], children = shapes, tooltip = L["A bar, a box or an image of your own."] }
    entries[#entries + 1] = free and shape or Off(shape, why)
    -- Decoration sets (ProfilePresets.DECORATIONS): several parts in one step, applied by value.
    local _, count = self:EditorFreeValueSlot()
    if not free then count = 0 end
    local sets = {}
    for _, set in ipairs(PS.ProfilePresets.DECORATIONS) do
        local room = count >= #set.parts
        local id = set.id
        local entry = { text = set.name, tooltip = { title = set.name, text = set.help or L["Several parts in one step."] },
            func = function() self:AddEditorDecorations(id) end }
        sets[#sets + 1] = room and entry or Off(entry, string.format(L["Needs %d free custom parts."], #set.parts))
    end
    local decorations = { text = L["Decoration set"], children = sets, tag = newTag,
        tooltip = L["A ready-made group of parts in one step, as ordinary parts you can change."] }
    entries[#entries + 1] = free and decorations or Off(decorations, why)
    return entries
end

-- + Add › Decoration set: the set's parts in free slots (Settings' AddDecorations), on the layout Studio edits; the
-- first is selected. A refusal (too few free parts) is said in chat.
function Options:AddEditorDecorations(id)
    local keys, reason = PS.AddDecorations(self:EditorTarget(), self:CurrentEditorVariant(), id)
    if not keys then
        if reason then PS.Chat.Print(reason) end
        return false
    end
    self:ReloadEditorLayout()
    self:SelectEditorComponent(keys[1])
    return keys
end

-- Plate settings › Totems (or Pets) › Display › Icon, or Icon and name, on a layer without the type's icon part (its
-- IconKeys): one added (ProfilePresets.DISPLAY_ICONS: Totem icon, Pet icon) on the plate layout it draws over, so the
-- choice shows something. true with one there; false when none could be added (too few free parts: said in chat).
function Options:EnsureEditorDisplayIcon()
    local display = self:EditorDisplay()
    if not display then return false end
    if display.IconKeys(self:EditorProfileSettings()) then return true end
    local keys, reason = PS.AddDecorations(self:EditorTarget(), "full", PS.ProfilePresets.DISPLAY_ICONS[display.TYPE])
    if not keys then
        if reason then PS.Chat.Print(reason) end
        return false
    end
    self:ReloadEditorLayout()
    return true
end

-- Placement: a custom part pinned to a bar's top, bottom or right edge rides that bar's fill (Settings'
-- SetComponentFill): mode hide or next (If not shown), nil to meet the bar's edge again.
function Options:SetEditorFill(key, mode)
    if not PS.SetComponentFill(key, mode, self:EditorTarget(), self:CurrentEditorVariant()) then return false end
    self:ReloadEditorLayout()
    self:RefreshEditorInspectorContext()
    self:UpdateEditorSelectionHandles()
    return true
end

-- Whether key is the first part its parent's stack lays out (it holds the stack's place).
function Options:IsEditorStackFirst(key)
    local layout = self.editorLayout or {}
    local position = layout[key]
    if not position or not position.parent then return false end
    for _, sibling in ipairs(self:EditorTreeChildren(position.parent)) do
        if self:IsEditorStacked(sibling) then return sibling == key end
    end
    return false
end

-- Stacks a node's children (down, up, right, left; nil: free).
function Options:SetEditorStack(key, stack, gap)
    if not PS.SetComponentStack(key, stack, gap, self:EditorTarget(), self:CurrentEditorVariant()) then return false end
    self:ReloadEditorLayout()
    self:RefreshEditorInspectorContext()
    self:UpdateEditorSelectionHandles()
    return true
end

-- Layers: Bring to front / Send to back set a layer past every other part's; Reset returns to
-- the tree's order.
function Options:SetEditorLayer(key, layer)
    if not PS.SetComponentLayer(key, layer, self:EditorTarget(), self:CurrentEditorVariant()) then return false end
    self:ReloadEditorLayout()
    self:RefreshEditorComponentLayers()
    return true
end

function Options:EditorLayerExtreme(front, except)
    local extreme = 0
    for key, position in pairs(self.editorLayout or {}) do
        local layer = key ~= except and type(position) == "table" and tonumber(position.layer)
        if layer then extreme = front and math.max(extreme, layer) or math.min(extreme, layer) end
    end
    return extreme
end

function Options:ReturnEditorComponentToStack(key)
    if not PS.SetComponentFree(key, false, self:EditorTarget(), self:CurrentEditorVariant()) then return false end
    self:ReloadEditorLayout()
    self:UpdateEditorSelectionHandles()
    return true
end

-- A tree row's menu: Rename (groups, values), Duplicate (values), Return to stack, Reset, Delete.
function Options:EditorContextMenuEntries(key)
    local entries = {}
    local position = self.editorLayout and self.editorLayout[key]
    local parent = position and position.parent and self.editorLayout[position.parent]
    if position and position.free and parent and parent.stack then
        entries[#entries + 1] = { text = L["Return to stack"], func = function() self:ReturnEditorComponentToStack(key) end }
    end
    -- Everything can be renamed: groups and values by their own name, built-in parts by a name
    -- shown in Studio's tree (blank goes back to the standard one).
    entries[#entries + 1] = { text = L["Rename"], func = function() self:BeginEditorTreeRename(key) end }
    if key:match("^value%d+$") then
        entries[#entries + 1] = { text = L["Duplicate"], disabled = not self:EditorFreeValueSlot(),
            func = function() self:DuplicateEditorValue(key) end }
    end
    entries[#entries + 1] = { text = L["Bring to front"], func = function()
        self:SetEditorLayer(key, math.min(10, self:EditorLayerExtreme(true, key) + 1))
    end }
    entries[#entries + 1] = { text = L["Send to back"], func = function()
        self:SetEditorLayer(key, math.max(-10, self:EditorLayerExtreme(false, key) - 1))
    end }
    if position and position.layer then
        entries[#entries + 1] = { text = L["Layer from the tree"], func = function() self:SetEditorLayer(key, nil) end }
    end
    entries[#entries + 1] = { text = L["Reset position and size"], func = function() self:ResetEditorNode(key) end }
    entries[#entries + 1] = { text = L["Delete"], func = function() self:DeleteEditorNode(key) end }
    return entries
end

-- Shows entries in PlateSmith's own menu under anchor (entries with children open a submenu),
-- so Studio's menus never touch Blizzard's shared dropdown state.
function Options:ShowEditorMenu(entries, anchor)
    self.editorMenuEntries = entries
    return PS.UI.Menu.Open(anchor, entries)
end

function Options:OpenEditorAddMenu(anchor) self:ShowEditorMenu(self:EditorAddMenuEntries(), anchor) end
function Options:OpenEditorContextMenu(key, anchor)
    if self:IsEditorBlizzardNames() then return end
    self:ShowEditorMenu(self:EditorContextMenuEntries(key), anchor)
end

-- Not while the Enemy players gate hides the inspector (DesignRow.lua): taking it down refreshes it.
-- Whether key is an image (a custom part of kind icon) in the design Studio edits.
function Options:IsEditorImage(key)
    local profile = type(key) == "string" and key:match("^value%d+$") and self:EditorProfileSettings()
    local slot = profile and profile.valueSlots and profile.valueSlots[key]
    return slot ~= nil and slot.kind == "icon"
end

function Options:RefreshEditorInspectorContext()
    if self.editorPlayersGated then return end
    local key = self.selectedComponent
    local plate = self.editorInspectingPlate and not key
    local groupKey = not key and self.editorSelectedGroup
    local group = groupKey and self.editorLayout and self.editorLayout[groupKey]
    if groupKey and not group then self.editorSelectedGroup = nil end
    if self.editorComponentTitle then
        self.editorComponentTitle:SetText(group and (group.name or L["Group"]) or plate and L["Plate settings"]
            or key and self:EditorComponentLabel(key) or L["Select a part"])
    end
    local nameEdit = self.editorComponentNameEdit
    if nameEdit then
        local renamable = key and key:match("^value%d+$") and true or false
        nameEdit.studioEditing = false
        nameEdit:ClearFocus()
        nameEdit:SetText(renamable and self:EditorComponentLabel(key) or "")
        nameEdit:SetShown(renamable)
        if self.editorComponentTitle then self.editorComponentTitle:SetShown(not renamable) end
    end
    local selectedContext = group and "group" or plate and "plate" or key and (self:EditorPartContext(key) or "other")
    local native = selectedContext == "blizzardName"
    if self.editorComponentDescription then
        local friendly = self.editorProfile == "friendlyPlayer" or self.editorProfile == "friendlyNPC"
        self.editorComponentDescription:SetText(group and L["A group of parts."]
            or plate and self:IsEditorObject() and L["A look's Objects style and the way to the object settings, then "
                .. "the whole plate: its scale and a quick layout, for this design."]
            or plate and friendly and L["How and where these plates show, then the whole plate: its scale, a quick layout "
                .. "and how your target is highlighted, for this plate type and design."]
            or plate and L["The whole plate: its scale, a quick layout and how your target is highlighted, for this "
                .. "plate type and design."]
            or native and L["Blizzard draws friendly plates in dungeons and raids. It allows names only, class "
                .. "colours and the name's font; the font changes Blizzard's shared nameplate fonts (all text on "
                .. "Blizzard's plates)."]
            or key and (self:IsEditorImage(key) and L["An image: one of PlateSmith's pictures, a game atlas, shared "
                .. "media or your own file, placed on a part or riding a bar's fill."]
                or editorDescriptions[key] or L["A part of the plate."]) or "")
    end
    local movable = key and not native and self:IsEditorComponentRelevant(key)
        and editorDefinitions[key] and editorDefinitions[key].movable ~= false and not self:IsEditorPlacedByStyle(key)
    -- What the inspector shows (Inspector's sections read it as they lay out): one table, filled again.
    local selection = rawget(self, "editorInspectorSelection") or {}
    selection.key, selection.group, selection.plate = key, group and groupKey or nil, plate
    selection.context, selection.movable = selectedContext, movable and true or false
    self.editorInspectorSelection = selection
    -- A part's own rows are built the first time it is selected.
    if self.BuildEditorContext then self:BuildEditorContext(selectedContext) end
    if group and self.groupControlsRefresh then self.groupControlsRefresh() end
    for contextKey, frame in pairs(self.editorContextFrames or {}) do
        frame:SetShown(contextKey == selectedContext)
    end
    -- The selected context's rows, if a refresh passed them by while another was selected.
    if self.editorStaleControls then self:RefreshEditorStaleControls() end
    if self.editorSurnameControl then
        self.editorSurnameControl:SetShown(key == "name" and self.editorProfile == "friendlyPlayer")
    end
    if self.editorCoordinateX and self.editorCoordinateY then
        local position = key and self.editorLayout and self.editorLayout[key]
        self.editorCoordinateX:SetText(position and tostring(position.x) or "")
        self.editorCoordinateY:SetText(position and tostring(position.y) or "")
    end
    if self.editorComponentScaleSlider then self.editorComponentScaleSlider:Refresh() end
    if self.editorPlacementRefresh then self.editorPlacementRefresh() end
    if self.editorMoveControls then
        self.editorMoveControls:SetShown(movable and self.editorInspectorPage == "components" and true or false)
    end
    if self.valueControlsRefresh then self.valueControlsRefresh() end
    if self.RefreshEditorMarks then self:RefreshEditorMarks() end
    if self.LayoutEditorInspector then self:LayoutEditorInspector() end
end

-- A ghost of a part that takes no room in its stack: an idle sample (the cast bar while Test values'
-- casting is off, a combo row its Show row hides), or a part turned off under a stacking group that
-- lies over a part on the stage (the hidden power bar under the cast bar; a faint sample, such as the
-- threat text out of combat, counts, a ghost does not; edges within 2 px do not). Its stack gives its place to what
-- follows, so drawn faintly it would lie under or over a live part: it draws as a thin dashed outline
-- only, behind the live parts. The part stays where it is (invisible) for pressing, selecting and its
-- selection box. A turned-off part clear of the drawn ones keeps its faint look.
function Options:IsEditorStackGhost(key)
    local component = self.editorComponents and self.editorComponents[key]
    if not (component and component:IsShown()) or component.previewNative then return false end
    if component.previewIdle then return true end
    local layout = self.editorLayout or {}
    local position = layout[key]
    local parent = position and position.parent and layout[position.parent]
    if not (position ~= nil and Schema.TurnedOff(position) and not position.free and type(parent) == "table"
        and parent.stack ~= nil) then
        return false
    end
    local x, y = self:EditorDrawnCentre(key)
    if not (x and y) then return false end
    local scale = self:EditorDrawnScale(key)
    local halfW, halfH = (component:GetWidth() or 0) * scale / 2, (component:GetHeight() or 0) * scale / 2
    local SLACK = 2
    for other, part in pairs(self.editorComponents) do
        if other ~= key and part:IsShown() and not part.previewIdle then
            local ox, oy, ow, oh = self:EditorComponentBounds(other)
            if ox and math.abs(ox - x) < ow + halfW - SLACK and math.abs(oy - y) < oh + halfH - SLACK then return true end
        end
    end
    return false
end

-- Four edges of 5 px dashes 3 px apart tiled along them (Media/StudioB/ghost-dash-*.png, 8 px a period).
-- Quiet at rest (grey, faint), lit when pointed at or selected. The strength is the outline frame's alpha:
-- the edges' vertex colour stays opaque. An edge leaves out what lies under a drawn part (by `margin`), so
-- no dash crosses a live bar or text; a leftover shorter than `minimum` is dropped.
local GHOST = { period = 8, margin = 1, minimum = 4,
    rest = { 0.6, 0.6, 0.6 }, lit = { 0.88, 0.84, 0.72 },
    alpha = { rest = 0.28, hover = 0.65, selected = 0.75 },
    h = "Interface\\AddOns\\PlateSmith\\Media\\StudioB\\ghost-dash-h.png",
    v = "Interface\\AddOns\\PlateSmith\\Media\\StudioB\\ghost-dash-v.png" }
Options.EDITOR_GHOST = GHOST

-- A pair from a kept list (list[index], made the first time), set to a, b: the ghost outlines' working
-- lists are kept between refreshes, so a refresh makes no tables for them.
local function Pair(list, index, a, b)
    local pair = list[index]
    if not pair then
        pair = {}
        list[index] = pair
    end
    pair[1], pair[2] = a, b
    return pair
end
local function ByStart(left, right) return left[1] < right[1] end

-- The stretches of from..to that no cover ({ a, b }, in any order, may overlap) reaches, each at least
-- minimum long, in order: { { start, stop }, ... }. into: { stretches = list, sorted = list } kept by the
-- caller, filled again (the result is into.stretches); without it every table is new.
function Options.EditorGhostStretches(from, to, covers, minimum, into)
    local sorted, stretches = into and into.sorted or {}, into and into.stretches or {}
    local count, found = 0, 0
    for _, cover in ipairs(covers or {}) do
        local a, b = math.min(cover[1], cover[2]), math.max(cover[1], cover[2])
        if b > from and a < to then
            count = count + 1
            Pair(sorted, count, a, b)
        end
    end
    for index = #sorted, count + 1, -1 do sorted[index] = nil end
    table.sort(sorted, ByStart)
    local cursor = from
    minimum = minimum or 0
    for _, cover in ipairs(sorted) do
        if cover[1] > cursor and cover[1] - cursor >= minimum then
            found = found + 1
            Pair(stretches, found, cursor, cover[1])
        end
        cursor = math.max(cursor, cover[2])
    end
    if cursor < to and to - cursor >= minimum then
        found = found + 1
        Pair(stretches, found, cursor, to)
    end
    for index = #stretches, found + 1, -1 do stretches[index] = nil end
    return stretches
end

-- The boxes ({ left, right, bottom, top }, stage units) of the parts drawn on the stage other than key:
-- what key's dashed outline must not cross. into: a list kept by the caller, filled again (else a new one).
function Options:EditorGhostCovers(key, into)
    local covers, count = into or {}, 0
    for other, part in pairs(self.editorComponents or {}) do
        if other ~= key and part:IsShown() and self:IsEditorPartDrawn(other) then
            local x, y, halfWidth, halfHeight = self:EditorComponentBounds(other)
            if x then
                count = count + 1
                local cover = covers[count] or {}
                covers[count] = cover
                cover[1], cover[2], cover[3], cover[4] = x - halfWidth, x + halfWidth, y - halfHeight, y + halfHeight
            end
        end
    end
    for index = #covers, count + 1, -1 do covers[index] = nil end
    return covers
end

-- side: { anchor point, horizontal }; pieces are made as an edge is first cut into more stretches.
local GHOST_SIDES = { top = { "TOPLEFT", true }, bottom = { "BOTTOMLEFT", true },
    left = { "TOPLEFT", false }, right = { "TOPRIGHT", false } }
local function GhostPiece(outline, side, index)
    local pieces = outline.pieces[side]
    local piece = pieces[index]
    if not piece then
        piece = outline:CreateTexture(nil, "ARTWORK")
        piece:SetTexture(GHOST_SIDES[side][2] and GHOST.h or GHOST.v, "REPEAT", "REPEAT")
        pieces[index] = piece
    end
    return piece
end

-- The dashed outline round key's component, its size in its parent's units (the component's drawn scale),
-- each edge cut round the covers. Piece 1 of each side is outline.edges[side].
local function GhostOutline(self, key, component, level)
    local outline = component.ghostOutline
    if not outline then
        outline = CreateFrame("Frame", nil, component:GetParent())
        -- Presses go through to the part (it stays where it is for selecting and dragging).
        outline:EnableMouse(false)
        outline.pieces, outline.edges = {}, {}
        for side in pairs(GHOST_SIDES) do
            outline.pieces[side] = {}
            outline.edges[side] = GhostPiece(outline, side, 1)
        end
        component.ghostOutline = outline
    end
    local scale = component.GetScale and component:GetScale() or 1
    local width = math.max(2, (component:GetWidth() or 0) * scale)
    local height = math.max(2, (component:GetHeight() or 0) * scale)
    outline:ClearAllPoints()
    outline:SetPoint("TOPLEFT", component, "TOPLEFT", 0, 0)
    outline:SetSize(width, height)
    outline:SetFrameLevel(level)
    local x, y = self:EditorDrawnCentre(key)
    local left, top = x - width / 2, y + height / 2
    -- The working lists are the outline's, kept between refreshes.
    local work = outline.work
    if not work then
        work = { covers = {} }
        for side in pairs(GHOST_SIDES) do work[side] = { cut = {}, sorted = {}, stretches = {} } end
        outline.work = work
    end
    local covers = self:EditorGhostCovers(key, work.covers)
    local margin = GHOST.margin
    for side, spec in pairs(GHOST_SIDES) do
        local point, horizontal = spec[1], spec[2]
        -- Where the edge's line lies across it, and what each cover hides along it (from its start).
        local across = side == "top" and top or side == "bottom" and top - height or side == "left" and left
            or left + width
        local own = work[side]
        local along, cut, count = horizontal and width or height, own.cut, 0
        for _, cover in ipairs(covers) do
            local low, high = horizontal and cover[3] or cover[1], horizontal and cover[4] or cover[2]
            if across >= low - margin and across <= high + margin then
                count = count + 1
                if horizontal then
                    Pair(cut, count, cover[1] - margin - left, cover[2] + margin - left)
                else
                    Pair(cut, count, top - cover[4] - margin, top - cover[3] + margin)
                end
            end
        end
        for index = #cut, count + 1, -1 do cut[index] = nil end
        local stretches = Options.EditorGhostStretches(0, along, cut, GHOST.minimum, own)
        for index, stretch in ipairs(stretches) do
            local piece = GhostPiece(outline, side, index)
            local length = stretch[2] - stretch[1]
            piece:ClearAllPoints()
            -- Each piece's texture starts where its stretch does, so the dashes keep one rhythm round the cut.
            if horizontal then
                piece:SetPoint(point, outline, point, stretch[1], 0)
                piece:SetSize(length, 1)
                piece:SetTexCoord(stretch[1] / GHOST.period, stretch[2] / GHOST.period, 0, 1)
            else
                piece:SetPoint(point, outline, point, 0, -stretch[1])
                piece:SetSize(1, length)
                piece:SetTexCoord(0, 1, stretch[1] / GHOST.period, stretch[2] / GHOST.period)
            end
            piece:Show()
        end
        local pieces = outline.pieces[side]
        for index = #stretches + 1, #pieces do pieces[index]:Hide() end
    end
    outline:Show()
    return outline
end

-- A ghost outline's look: rest, pointed at (component.ghostHover) or selected.
function Options:PaintEditorGhost(key)
    local component = self.editorComponents and self.editorComponents[key]
    local outline = component and component.ghostOutline
    if not outline then return false end
    local state = self.selectedComponent == key and "selected" or component.ghostHover and "hover" or "rest"
    local colour = state == "rest" and GHOST.rest or GHOST.lit
    for _, pieces in pairs(outline.pieces) do
        for _, piece in ipairs(pieces) do piece:SetVertexColor(colour[1], colour[2], colour[3], 1) end
    end
    outline:SetAlpha(GHOST.alpha[state])
    outline.ghostState = state
    return true
end

function Options:RefreshEditorComponentLayers()
    if not self.editorPreviewStage or not self.editorComponents then return end
    local profile = self:EditorProfileSettings()
    -- The same drawing order as the plates (Schema's DrawOrder); the selection outline and its
    -- handles draw above it all.
    local base = self.editorPreviewStage:GetFrameLevel()
    -- Worked out into the view's own tables (a refresh asks three times).
    local into = rawget(self, "editorDrawOrderInto") or {}
    self.editorDrawOrderInto = into
    local rank, count = Schema.DrawOrder(self:EditorDrawnLayout(), into)
    -- One level kept free above the health bar for its incoming heals, as on the plates (Styles.LayerLevel).
    local function Level(key)
        local own = rank[key] or count
        return 2 + count - own + ((rank.health and own < rank.health) and 1 or 0)
    end
    -- Combo points on the health bar's edge draw in front of both bars, as on the plates (Styles.LayerLevel).
    local onEdge = self.editorComponents.health and Schema.ComboOnBarEdge(profile, self.editorLayout)
    for key, component in pairs(self.editorComponents) do
        local slot = key:match("^value%d+$") and profile and profile.valueSlots[key] or nil
        -- The Backdrop sits under every part, as on the plates (Backdrop.lua).
        local level = (slot and slot.layer ~= "front" or key == "backdrop") and 1 or Level(key)
        if key == "combo" and onEdge then level = math.max(level, Level("health") + 1, Level("cast") + 1) end
        -- A faint ghost (turned off, hidden by a rule, an unlit sample) sits under every drawn
        -- part, so a press over a drawn part never picks the ghost.
        if component:IsShown() and not self:IsEditorPartDrawn(key) then level = 0 end
        -- A ghost that takes no room in its stack: only its dashed outline shows, behind every part
        -- (its alpha before is kept, for when it is a part again without a refresh in between).
        if self:IsEditorStackGhost(key) then
            if not component.ghostApplied then component.ghostAlpha, component.ghostApplied = component:GetAlpha(), true end
            component:SetAlpha(0)
            level = 0
            GhostOutline(self, key, component, base)
            self:PaintEditorGhost(key)
        else
            if component.ghostApplied then
                component:SetAlpha(component.ghostAlpha or 1)
                component.ghostApplied, component.ghostAlpha = nil, nil
            end
            if component.ghostOutline then component.ghostOutline:Hide() end
        end
        component:SetFrameLevel(base + level)
    end
end

-- The tree's Plate row: the inspector shows the plate's own size and scale.
function Options:SelectEditorPlate()
    -- One selection at a time: a selected group lets go (its heading and outline).
    self.editorSelectedGroup = nil
    self:SelectEditorComponent(nil, true)
    return true
end

-- Selects a part (nil: none; plate: the Plate row instead). Clears a selected group unless key
-- is nil.
function Options:SelectEditorComponent(key, plate)
    -- An open colour picker belongs to the part it was opened for: close it before the selection
    -- changes, so it cannot write to the next part.
    -- Blizzard's own friendly plate has one part, always selected.
    if self:IsEditorBlizzardNames() then
        key, plate = "name", nil
        self.editorSelectedGroup = nil
    end
    if key ~= self.selectedComponent and ColorPickerFrame and ColorPickerFrame.IsShown and ColorPickerFrame:IsShown() then
        ColorPickerFrame:Hide()
    end
    local wasPlate = self.editorInspectingPlate
    self.editorInspectingPlate = plate and key == nil or false
    if key ~= nil then self.editorSelectedGroup = nil end
    if key and not self:IsEditorComponentRelevant(key) then
        key = self:IsEditorComponentRelevant("name") and "name" or nil
    end
    if key and not editorDefinitions[key] then return end
    local changed = self.selectedComponent ~= key
    self.selectedComponent = key
    -- The Plate row shows the target highlight whatever Test values say (Preview's RefreshTargetHighlightPreview).
    if wasPlate ~= self.editorInspectingPlate and self.RefreshTargetHighlightPreview then
        self:RefreshTargetHighlightPreview(PS.GetSettings())
    end
    -- The tree rebuild also sets the rows' eyes and labels.
    self:RefreshEditorComponentList(PS.GetSettings(), key)
    if changed and self.editorComponentScroll then self.editorComponentScroll:SetVerticalScroll(0) end
    -- The selection outline is the handles' box (tight to a text part's string); the part's own
    -- frame border stays off, or a text wider than its frame shows a second box through it.
    for _, component in pairs(self.editorComponents or {}) do
        if component.SetBackdropBorderColor then component:SetBackdropBorderColor(1, 0.72, 0.12, 0) end
    end
    for componentKey, button in pairs(self.editorComponentButtons or {}) do
        if button.selection then button.selection:SetShown(componentKey == key) end
    end
    self:RefreshEditorComponentLayers()
    self:UpdateEditorSelectionHandles()
    -- Either refreshes the inspector once.
    if key and self.editorWorkspacePage ~= "settings" and self.editorInspectorPage ~= "components" then
        self:SetEditorInspectorPage("components")
    else
        self:RefreshEditorInspectorContext()
    end
end

-- A press on a part in the preview selects it, unless it belongs to the selected group: then
-- the group stays selected, so dragging moves the whole group.
function Options:PressEditorComponent(key)
    local group = self.editorSelectedGroup
    if group and not self.selectedComponent and self:IsEditorUnder(key, group) then return end
    if self.selectedComponent ~= key then self:SelectEditorComponent(key) end
end

-- Handles at the selected component's corners and edge midpoints. They belong to the scaled
-- stage, so their size is divided by the zoom to stay the same on screen. Dragging one moves
-- that side (or corner) and keeps the opposite one where it was: bars change their own sizes
-- (plate width, bar heights), aura rows their icons per line, lines and icon size, anything
-- else its scale (corners only, as it keeps its shape).
local HANDLE_POINTS = {
    { "TOPLEFT", -1, 1 }, { "TOP", 0, 1 }, { "TOPRIGHT", 1, 1 }, { "LEFT", -1, 0 },
    { "RIGHT", 1, 0 }, { "BOTTOMLEFT", -1, -1 }, { "BOTTOM", 0, -1 }, { "BOTTOMRIGHT", 1, -1 },
}
local HANDLE_SIZE, HANDLE_HIT = 12, 22 -- drawn size, clickable size (screen pixels)
-- A part smaller than this many screen pixels both ways (a range dot, a mark, a short level) gets a selection box this
-- big round it, so it shows inside its handles instead of under them when the preview is zoomed out. Bars and long
-- texts keep a box tight to them.
local SELECT_MIN = 30
local HANDLE_COLOURS = { normal = { 1, 0.80, 0.16 }, hover = { 1, 0.96, 0.70 }, pressed = { 1, 0.50, 0.08 } }
local OUTLINE_WIDTH = 2 -- the selection outline, physical pixels (EditorOutlineWidth)
-- Which profile size each bar's handles change: horizontal handles, then vertical ones, with
-- Schema's range and the step. (The health bar's width is the plate's; the power and cast bars
-- have their own, or follow it.)
local function BarSize(key, range, step) return { key = key, range = range, step = step } end
local profileRanges, optionalRanges = Schema.profileRanges, Schema.optionalProfileRanges
local BAR_SIZES = {
    health = { width = BarSize("width", profileRanges.width, 2), height = BarSize("healthHeight", profileRanges.healthHeight, 1) },
    power = { width = BarSize("powerWidth", optionalRanges.powerWidth, 2), height = BarSize("powerHeight", profileRanges.powerHeight, 1) },
    cast = { width = BarSize("castWidth", optionalRanges.castWidth, 2), height = BarSize("castHeight", optionalRanges.castHeight, 1) },
}

-- The size each bar is drawn at: its own, or the one it follows.
local function BarSizes(profile)
    local width = profile.width or 112
    return { width = width, healthHeight = profile.healthHeight, powerHeight = profile.powerHeight,
        powerWidth = profile.powerWidth or width, castWidth = profile.castWidth or width,
        castHeight = profile.castHeight or math.max(5, (profile.healthHeight or 10) - 3) }
end
local AURA_ROWS = { buffs = true, debuffs = true }
local AURA_RANGES = Schema.auraLayoutRanges

local function Stepped(size, value)
    local range, step = size.range, size.step
    return math.max(range[1], math.min(range[2], math.floor(value / step + 0.5) * step))
end

local function Clamp(range, value)
    return math.max(range[1], math.min(range[2], math.floor(value + 0.5)))
end

-- Placement in the hierarchy (Schema's LayoutTransforms): a part is drawn at its parent's centre
-- plus its offset times the parent's drawn scale; its drawn scale is its own times the parent's.
-- A pinned part is the exception: an offset from its place on the parent's edge.
local ROOT_TRANSFORM = { x = 0, y = 0, scale = 1 }

-- A part's size in its own units for stacking and pinning (nil: not on the stage): what it
-- draws. Text parts measure as their text (a level pinned to the name meets the name's text),
-- aura rows as their whole grid, anything else as its frame (sized like the plate's).
function Options:EditorMeasure(key)
    local component = self.editorComponents and self.editorComponents[key]
    local position = self.editorLayout and self.editorLayout[key]
    if not component or not position or not self:IsEditorComponentRelevant(key) then return nil end
    local gridWidth, gridHeight, offset = self:EditorAuraGrid(key)
    if gridWidth then return gridWidth, gridHeight, nil, 0, offset end
    local textWidth, textHeight = self:EditorTextSize(key)
    if textWidth then return textWidth, textHeight end
    -- An idle sample (the cast bar while Test values' casting is off) is placed but takes no room; nor do
    -- combo points on the health bar (their style places them, outside their stack's flow), as on the plates.
    local idle = component.previewIdle or (key == "combo" and self:EditorComboOnBar() ~= nil) or nil
    return component:GetWidth() or 0, component:GetHeight() or 0, idle
end

-- A text part's drawn text size (name, level, guild, threat, tagged, values); nil otherwise.
local TEXT_PARTS = { name = true, level = true, guild = true, threat = true, tagged = true, targetName = true }
function Options:EditorTextSize(key)
    if not (TEXT_PARTS[key] or (type(key) == "string" and key:match("^value%d+$"))) then return nil end
    if key:match("^value%d+$") then
        local profile = self:EditorProfileSettings()
        local slot = profile and profile.valueSlots and profile.valueSlots[key]
        if slot and slot.kind then return nil end
    end
    local component = self.editorComponents and self.editorComponents[key]
    local text = component and component.previewText
    if not (text and text.GetStringWidth and text.GetStringHeight) then return nil end
    -- As the plates measure text (Placement's SafeSize): the rendered string's width and its
    -- font's height, never the font string's frame.
    local width, height = text:GetStringWidth(), nil
    if text.GetFont then
        local _, size = text:GetFont()
        if type(size) == "number" and size > 0 then height = size end
    end
    height = height or text:GetStringHeight()
    if not width or width <= 0 or not height or height <= 0 then return nil end
    return width, height
end

-- How far a part's drawn content sits inside its frame on each side, in its own units: a text
-- part's frame is wider than its text (for easy grabbing); anything else draws its frame.
function Options:EditorContentInset(key)
    local component = self.editorComponents and self.editorComponents[key]
    local width, height = self:EditorTextSize(key)
    if not (component and width) then return 0, 0 end
    return ((component:GetWidth() or width) - width) / 2, ((component:GetHeight() or height) - height) / 2
end

-- An aura row's whole grid in its own units (Schema's AuraGridBox): width, height, and the
-- grid centre's offset from the row frame (its first line). nil for other parts.
function Options:EditorAuraGrid(key)
    if not AURA_ROWS[key] then return nil end
    local profile = self:EditorProfileSettings()
    local aura = profile and profile.auraLayouts and profile.auraLayouts[key]
    if not aura then return nil end
    return Schema.AuraGridBox(aura)
end

-- Every entry's drawn transform, with stacks laid out from the preview's sizes. Worked out once
-- and kept until the layout copy is replaced or InvalidateEditorTransforms is called: after an
-- entry of the copy changes in place, and after the preview's sizes change (its refresh).
local NO_LAYOUT = {}

-- The layout the preview draws: the edited copy, with an Enemies design's Elite / rare mark style placing the mark
-- and the level over it (Schema's MARK.Build, as on the plates; the copy itself is never changed). Made again
-- whenever the transforms are (the copy changes in place while a part is dragged).
function Options:EditorDrawnLayout()
    local layout = self.editorLayout or NO_LAYOUT
    if not self:IsEditorEnemy() then return layout end
    local settings = type(PS.GetSettings) == "function" and PS.GetSettings() or nil
    local style = settings and settings.classificationStyle
    local drawn = self.editorDrawn
    if drawn and self.editorDrawnFor == layout and self.editorDrawnStyle == style then return drawn end
    drawn = Schema.MARK.Build(layout, style)
    self.editorDrawn, self.editorDrawnFor, self.editorDrawnStyle = drawn, layout, style
    return drawn
end

-- The style the preview's mark is drawn in, as an Enemies plate draws it (ClassificationMark.StyleFor).
function Options:EditorMarkStyle(settings)
    settings = settings or (type(PS.GetSettings) == "function" and PS.GetSettings())
    return PS.ClassificationMark.StyleFor(settings, self:EditorDrawnLayout())
end

function Options:EditorTransforms()
    local layout = self:EditorDrawnLayout()
    if self.editorTransforms and self.editorTransformsLayout == layout then return self.editorTransforms end
    -- Each view's own (rawget): a view's fields fall back to Studio's methods (ImportPreview's viewMeta), and
    -- Studio's closures would measure Studio's own parts.
    self.editorMeasureFunction = rawget(self, "editorMeasureFunction") or function(key) return self:EditorMeasure(key) end
    self.editorAbsentFunction = rawget(self, "editorAbsentFunction") or function(key) return self:IsEditorPartAbsent(key) end
    -- Worked out into the view's own tables, refilled each time (a refresh works them out several times, a
    -- group's drag every frame). Never twice at once: a measure that asked for them mid-way gets new ones.
    local into = rawget(self, "editorTransformsInto")
    if into == nil or into.busy then
        into = {}
        if rawget(self, "editorTransformsInto") == nil then self.editorTransformsInto = into end
    end
    into.busy = true
    local ok, transforms = pcall(Schema.LayoutTransforms, layout, self.editorMeasureFunction, self.editorAbsentFunction, into)
    into.busy = nil
    if not ok then error(transforms, 0) end
    self.editorTransforms = transforms
    self.editorTransformsLayout = layout
    return self.editorTransforms
end

-- Whether the preview shows nothing for key because it is off (its eye, its switch in Settings,
-- or a part this plate type does not use): what is pinned to it takes its place, as on the plates.
function Options:IsEditorPartAbsent(key)
    local component = self.editorComponents and self.editorComponents[key]
    -- A mark with nothing to show (the sample is not elite, rare or a boss) passes its place on too.
    return component ~= nil and (not component.targetPreviewVisible or component.previewEmpty == true)
end

local function Showing(region)
    return region ~= nil and (not region.IsShown or region:IsShown() and true or false)
end

-- Whether key is on the stage at full strength: shown, not turned off or hidden by a rule, and
-- drawing something (not a faint sample, such as TAGGED on an untagged unit, nor an empty mark).
-- Only these make a group's or a family's box, and only these are pressed over other parts.
function Options:IsEditorPartDrawn(key)
    local component = self.editorComponents and self.editorComponents[key]
    if not (component and component.previewFitVisible and not component.previewRuleHidden) then return false end
    if not Showing(component) or component.previewIdle then return false end
    if component.previewBar or component.previewTexture or component.previewBox or component.auraIcons then return true end
    if Showing(component.previewIcon) then return true end
    local text = component.previewText
    if not text then return true end
    local alpha = text.GetAlpha and text:GetAlpha() or 1
    return Showing(text) and (text.GetText == nil or (text:GetText() or "") ~= "") and alpha >= 0.99
end

-- The part key's pin meets in the preview (Schema's PinTarget), or nil when it is not pinned.
function Options:EditorPinTarget(key)
    self.editorAbsentFunction = rawget(self, "editorAbsentFunction") or function(part) return self:IsEditorPartAbsent(part) end
    return Schema.PinTarget(self:EditorDrawnLayout(), key, self.editorAbsentFunction)
end

function Options:InvalidateEditorTransforms()
    self.editorTransforms, self.editorDrawn = nil, nil
end

-- A fresh working copy of the edited layout (after Settings changed it). Every refresh asks for one, and most
-- change no layout: while the stored layout and its fallback are the same tables (Settings' GetLayoutSource; a
-- stored layout is replaced, never changed in place) its normalized copy is kept, and while the working copy
-- still matches it (no unsaved change made in place, such as a group dragged) the copy is kept too. The drawn
-- places are worked out again either way (sizes may have changed).
function Options:ReloadEditorLayoutCopy()
    local target, variant = self:EditorTarget(), self:CurrentEditorVariant()
    local normalized
    if type(PS.GetLayoutSource) == "function" then
        local source, fallback = PS.GetLayoutSource(target, variant)
        local kept = self.editorLayoutSource
        if kept and kept.source == source and kept.fallback == fallback then
            normalized = kept.layout
        else
            normalized = PS.GetLayout(target, variant)
            self.editorLayoutSource = { source = source, fallback = fallback, layout = normalized }
        end
    elseif type(PS.GetLayout) == "function" then
        normalized = PS.GetLayout(target, variant)
    end
    if not editorBlueprint.LayoutMatches(self.editorLayout, normalized) then self.editorLayout = CopyEditorLayout(normalized) end
    self.editorTransforms, self.editorDrawn = nil, nil
    return self.editorLayout
end

-- Where key's centre is drawn now (a stacked part where its stack puts it).
function Options:EditorDrawnCentre(key)
    local position = self.editorLayout and self.editorLayout[key]
    if not position then return 0, 0 end
    local transform = self:EditorTransforms()[key]
    if not transform then return 0, 0 end
    return transform.x, transform.y
end

-- Whether key is laid out by its parent's stack (not free, and its parent stacks).
function Options:IsEditorStacked(key)
    local layout = self.editorLayout or {}
    local position = layout[key]
    local parent = position and position.parent and layout[position.parent]
    return parent and parent.stack ~= nil and not position.free and self:EditorMeasure(key) ~= nil or false
end

function Options:EditorPlacement(key)
    local layout = self:EditorDrawnLayout()
    local position = type(key) == "string" and layout[key]
    if not position then return 0, 0, 1, 1 end
    local transforms = self:EditorTransforms()
    local parent = position.parent and layout[position.parent] and transforms[position.parent] or ROOT_TRANSFORM
    local originX, originY = parent.x, parent.y
    -- A pinned part's offset starts at its parent's edge (and its own facing edge), not the
    -- parent's centre: the origin moves out by that difference.
    local transform = position.attach and transforms[key]
    if transform then
        originX = transform.x - (position.x or 0) * parent.scale
        originY = transform.y - (position.y or 0) * parent.scale
    end
    return originX, originY, parent.scale, parent.scale * (position.scale or 1)
end

function Options:EditorDrawnScale(key)
    local _, _, _, drawn = self:EditorPlacement(key)
    return drawn
end

-- Where key's centre is drawn on the stage for the stored offset (x, y).
function Options:EditorVisualCentre(key, x, y)
    local originX, originY, scale = self:EditorPlacement(key)
    return originX + x * scale, originY + y * scale
end

-- The stored offset that draws key's centre at (cx, cy).
function Options:EditorStoredOffset(key, cx, cy)
    local originX, originY, scale = self:EditorPlacement(key)
    return (cx - originX) / scale, (cy - originY) / scale
end

-- Whether key sits somewhere under ancestor in the tree.
function Options:IsEditorUnder(key, ancestor)
    local layout = self.editorLayout or {}
    local current, depth = layout[key] and layout[key].parent, 0
    while current and depth <= Schema.MAX_DEPTH do
        if current == ancestor then return true end
        current, depth = layout[current] and layout[current].parent, depth + 1
    end
    return false
end

-- A tree node's name: a group's own, or the part's label.
function Options:EditorNodeLabel(key)
    local position = self.editorLayout and self.editorLayout[key]
    if key:match("^group%.%d+$") then return position and position.name or L["Group"] end
    return self:EditorComponentLabel(key)
end

-- After a resize step, moves the part so the side or corner opposite the dragged handle stays put.
function Options:KeepEditorResizeEdge()
    local resize = self.editorResize
    local key = resize and resize.key
    local position = key and self.editorLayout and self.editorLayout[key]
    if not position then return end
    local _, _, hw, hh = self:EditorComponentBounds(key)
    if not hw then return end
    local x, y = self:EditorStoredOffset(key, resize.cx + resize.sx * (hw - resize.hw),
        resize.cy + resize.sy * (hh - resize.hh))
    x = Schema.Bounded(Schema.layoutRanges.x, math.floor(x + 0.5))
    y = Schema.Bounded(Schema.layoutRanges.y, math.floor(y + 0.5))
    if x == position.x and y == position.y then return end
    PS.SetComponentPosition(key, x, y, self:EditorTarget(), self:CurrentEditorVariant())
    -- The part and everything laid out from it; the inspector follows when the handle is let go.
    self:ReloadEditorLayoutCopy()
    self:RefreshEditorLayout()
end

-- A group's drawn bounds (centre and half size) from the parts under it drawn at full strength
-- (IsEditorPartDrawn: a hidden target's name or an unlit TAGGED does not stretch it), or from
-- every part on the stage when none is; nil when nothing under it is on the stage.
function Options:EditorGroupBounds(groupKey)
    local left, right, bottom, top
    for pass = 1, 2 do
        for key in pairs(self.editorLayout or {}) do
            if self:IsEditorUnder(key, groupKey) and (pass == 2 or self:IsEditorPartDrawn(key))
                and self:EditorComponentBounds(key) then
                local x, y, hw, hh = self:EditorSelectionBox(key)
                if x then
                    left, right = math.min(left or x - hw, x - hw), math.max(right or x + hw, x + hw)
                    bottom, top = math.min(bottom or y - hh, y - hh), math.max(top or y + hh, y + hh)
                end
            end
        end
        if left then break end
    end
    if not left then return nil end
    return (left + right) / 2, (bottom + top) / 2, (right - left) / 2, (top - bottom) / 2
end

-- Scales a group around a point of the stage (default: its centre), which stays where it is:
-- the group's offset moves so that point keeps its place as everything under it grows or shrinks.
-- light (a corner handle's step): only the preview's layout follows.
function Options:SetEditorGroupScale(groupKey, scale, pivotX, pivotY, start, light)
    local group = self.editorLayout and self.editorLayout[groupKey]
    if not group then return false end
    scale = Schema.ComponentScale(scale)
    start = start or { scale = group.scale or 1, x = group.x, y = group.y }
    local originX, originY, parentScale = self:EditorPlacement(groupKey)
    local drawnX, drawnY = originX + start.x * parentScale, originY + start.y * parentScale
    if not pivotX then
        local cx, cy = self:EditorGroupBounds(groupKey)
        pivotX, pivotY = cx or drawnX, cy or drawnY
    end
    local ratio = scale / start.scale
    local newX, newY = pivotX - ratio * (pivotX - drawnX), pivotY - ratio * (pivotY - drawnY)
    local x = math.floor((newX - originX) / parentScale + 0.5)
    local y = math.floor((newY - originY) / parentScale + 0.5)
    if not PS.SetComponentGroupScale(groupKey, scale, x, y, self:EditorTarget(), self:CurrentEditorVariant()) then
        return false
    end
    if light then
        -- With the group selected, the layout refresh moves its handles too.
        self:ReloadEditorLayoutCopy()
        self:RefreshEditorLayout()
    else
        self:ReloadEditorLayout()
        self:UpdateEditorSelectionHandles()
    end
    return true
end

-- Writes one aura-row field when it changed; true if it did.
local function WriteAuraField(self, key, current, field, value)
    return value ~= nil and current[field] ~= value and PS.SetPlateAuraLayout(self:EditorTarget(), key, field, value) and true
        or false
end

function Options:UpdateEditorResize()
    local resize = self.editorResize
    if not resize or type(GetCursorPosition) ~= "function" then return end
    local cursorX, cursorY = GetCursorPosition()
    local stageScale = self.editorPreviewStage:GetEffectiveScale()
    if type(cursorX) ~= "number" or not stageScale or stageScale <= 0 then return end
    -- How far the dragged side has moved outwards, in stage units.
    local dx = (cursorX - resize.cursorX) / stageScale * resize.sx
    local dy = (cursorY - resize.cursorY) / stageScale * resize.sy
    local key, start = resize.key, resize.start
    if resize.group then
        -- A group scales evenly from its corners, the opposite corner staying put.
        local grow = math.max((resize.hw * 2 + dx) / (resize.hw * 2), (resize.hh * 2 + dy) / (resize.hh * 2))
        local target = Schema.ComponentScale(math.floor(start.scale * grow * 20 + 0.5) / 20)
        if target ~= (self.editorLayout[resize.group].scale or 1) then
            resize.changed = self:SetEditorGroupScale(resize.group, target, resize.cx - resize.sx * resize.hw,
                resize.cy - resize.sy * resize.hh, start, true) or resize.changed
        end
        return
    end
    local profile = PS.GetPlateProfileSettings(self:EditorTarget())
    local changed = false
    -- Each step writes only what changed and redraws the preview; the rest follows on letting go.
    local bar = BAR_SIZES[key]
    if bar then
        -- Bar sizes are in plate units, drawn at the plate's scale and the part's own.
        local unit = start.scale * (profile and profile.scale or 1)
        for axis = 1, 2 do
            local size, delta = bar.width, resize.sx ~= 0 and dx
            if axis == 2 then size, delta = bar.height, resize.sy ~= 0 and dy end
            if delta then
                local value = Stepped(size, start[size.key] + delta / unit)
                if profile and profile[size.key] ~= value then
                    PS.SetPlateProfileOption(self:EditorTarget(), size.key, value)
                    changed = true
                end
            end
        end
        if changed then self:RefreshEditorPreview() end
    elseif start.aura then
        -- An aura row is a grid: its sides set icons per line and lines, its corners icon size.
        local aura = start.aura
        local pitch = (aura.size + aura.spacing) * start.scale
        local lines = math.max(1, math.ceil(aura.count / math.max(1, aura.columns)))
        local size, columns, count
        if resize.sx ~= 0 and resize.sy ~= 0 then
            local grow = math.max((resize.hw * 2 + dx) / (resize.hw * 2), (resize.hh * 2 + dy) / (resize.hh * 2))
            size = Clamp(AURA_RANGES.size, aura.size * grow)
        elseif resize.sx ~= 0 then
            columns = Clamp(AURA_RANGES.columns, (resize.hw * 2 + dx + aura.spacing * start.scale) / pitch)
            count = math.min(AURA_RANGES.count[2], columns * lines)
        else
            local rows = Clamp(AURA_RANGES.count, (resize.hh * 2 + dy + aura.spacing * start.scale) / pitch)
            count = Clamp(AURA_RANGES.count, aura.columns * rows)
        end
        local current = profile and profile.auraLayouts and profile.auraLayouts[key] or NO_LAYOUT
        changed = WriteAuraField(self, key, current, "size", size)
        changed = WriteAuraField(self, key, current, "columns", columns) or changed
        changed = WriteAuraField(self, key, current, "count", count) or changed
        if changed then self:RefreshEditorPreview() end
    else
        local grow = math.max(resize.sx ~= 0 and (resize.hw * 2 + dx) / (resize.hw * 2) or 0,
            resize.sy ~= 0 and (resize.hh * 2 + dy) / (resize.hh * 2) or 0)
        local target = Schema.ComponentScale(math.floor(start.ownScale * grow * 20 + 0.5) / 20)
        if target ~= (self.editorLayout[key].scale or 1)
            and PS.SetComponentScale(key, target, self:EditorTarget(), self:CurrentEditorVariant()) then
            self:ReloadEditorLayoutCopy()
            self:RefreshEditorLayout()
            changed = true
        end
    end
    if changed then
        resize.changed = true
        self:KeepEditorResizeEdge()
    end
end

function Options:StartEditorResize(handle)
    if type(GetCursorPosition) ~= "function" or self:IsEditorBlizzardNames() then return end
    local key = self.selectedComponent
    local groupKey = not key and self.editorSelectedGroup
    local cursorX, cursorY = GetCursorPosition()
    if groupKey then
        local group = self.editorLayout and self.editorLayout[groupKey]
        local cx, cy, hw, hh = self:EditorGroupBounds(groupKey)
        if not group or not cx then return end
        self.editorResize = { group = groupKey, sx = handle.sx, sy = handle.sy, cursorX = cursorX, cursorY = cursorY,
            cx = cx, cy = cy, hw = math.max(1, hw), hh = math.max(1, hh),
            start = { scale = group.scale or 1, x = group.x, y = group.y } }
        handle:SetScript("OnUpdate", function() self:UpdateEditorResize() end)
        return
    end
    local position = key and self.editorLayout and self.editorLayout[key]
    if not position then return end
    local cx, cy, hw, hh = self:EditorComponentBounds(key)
    if not cx then return end
    local profile = PS.GetPlateProfileSettings(self:EditorTarget()) or {}
    local aura = AURA_ROWS[key] and profile.auraLayouts and profile.auraLayouts[key]
    local start = BarSizes(profile)
    start.scale, start.ownScale = self:EditorDrawnScale(key), position.scale or 1
    start.aura = aura and { count = aura.count, columns = aura.columns, size = aura.size, spacing = aura.spacing or 0 }
    self.editorResize = { key = key, sx = handle.sx, sy = handle.sy, cursorX = cursorX, cursorY = cursorY,
        cx = cx, cy = cy, hw = math.max(1, hw), hh = math.max(1, hh), start = start }
    handle:SetScript("OnUpdate", function() self:UpdateEditorResize() end)
end

function Options:StopEditorResize(handle)
    local resize = self.editorResize
    if resize then self:UpdateEditorResize() end
    self.editorResize = nil
    handle:SetScript("OnUpdate", nil)
    -- The steps redrew only the preview: now the controls and the inspector.
    if resize and resize.changed then self:Refresh(true) end
end

-- A handle's look: gold with a dark rim, lighter and larger under the pointer, orange while held.
function Options:PaintEditorHandle(handle)
    local state = handle.pressed and "pressed" or handle.hover and "hover" or "normal"
    local size = (handle.baseSize or HANDLE_SIZE) * (state == "normal" and 1 or 1.3)
    if self:StudioAccess().highContrast then size = size * 1.25 end
    local zoom = self.editorPreviewZoom or 1
    local colour = HANDLE_COLOURS[state]
    handle.state = state
    handle.art:SetColorTexture(colour[1], colour[2], colour[3], 1)
    handle.art:SetSize(size, size)
    handle.border:SetSize(size + 4 / zoom, size + 4 / zoom)
end

-- A selected text part's box: this much (stage px) outside its drawn text on each side.
local SELECTION_PADDING = { 3, 2 }

local function Edges(region)
    if not (region and region.GetLeft and region.GetRight) then return nil end
    local ok, left, right = pcall(region.GetLeft, region)
    if ok then ok, right = pcall(region.GetRight, region) end
    if ok and type(left) == "number" and type(right) == "number" then return left, right end
    return nil
end

-- Where a text part's drawn string is centred across its frame: the offset from the frame's
-- centre, in the frame's units. Its anchor and JustifyH place it (TAGGED is pinned by its left
-- edge, and a string can be wider than its frame); 0 until the client has laid it out.
local function TextCentreOffset(component, text, width)
    local left, right = Edges(text)
    local frameLeft, frameRight = Edges(component)
    if not (left and frameLeft) then return 0 end
    local centre = (left + right) / 2
    local justify = text.GetJustifyH and text:GetJustifyH()
    if right - left > width then
        if justify == "LEFT" then centre = left + width / 2 elseif justify == "RIGHT" then centre = right - width / 2 end
    end
    return centre - (frameLeft + frameRight) / 2
end

-- The selection box on the stage (centre, half size) and its centre's offset from the part's
-- frame (stage units). A text part's box hugs its drawn string: the string's width and the
-- larger of its font's size and its measured height (an outline draws past the font size), plus
-- the padding. Anything else is its drawn bounds (a bar, an icon, an aura row's grid).
function Options:EditorSelectionBox(key)
    local width, height = self:EditorTextSize(key)
    if not width then
        local cx, cy, hw, hh = self:EditorComponentBounds(key)
        if not cx then return nil end
        return cx, cy, hw, hh, 0
    end
    local cx, cy = self:EditorDrawnCentre(key)
    local component = self.editorComponents[key]
    local text = component.previewText
    local measured = text.GetStringHeight and text:GetStringHeight()
    if type(measured) == "number" and measured > height then height = measured end
    local scale = self:EditorDrawnScale(key)
    local dx = TextCentreOffset(component, text, width) * scale
    return cx + dx, cy, width * scale / 2 + SELECTION_PADDING[1], height * scale / 2 + SELECTION_PADDING[2], dx
end

-- A faint outline (no handles) around the selected part and everything drawn under it (what is
-- pinned or stacked to it), so it shows what moves with the part. Hidden unless that reaches
-- past the selection box by more than its padding: a part with nothing drawn under it (only
-- turned-off or unlit parts) has the one box.
function Options:EditorFamilyBounds(key)
    local cx, cy, hw, hh = self:EditorSelectionBox(key)
    if not cx then return nil end
    local ownLeft, ownRight, ownBottom, ownTop = cx - hw, cx + hw, cy - hh, cy + hh
    local left, right, bottom, top = ownLeft, ownRight, ownBottom, ownTop
    for other in pairs(self.editorComponents or {}) do
        if other ~= key and self:IsEditorUnder(other, key) and self:IsEditorPartDrawn(other) then
            local x, y, halfWidth, halfHeight = self:EditorSelectionBox(other)
            if x then
                left, right = math.min(left, x - halfWidth), math.max(right, x + halfWidth)
                bottom, top = math.min(bottom, y - halfHeight), math.max(top, y + halfHeight)
            end
        end
    end
    local padX, padY = SELECTION_PADDING[1], SELECTION_PADDING[2]
    if ownLeft - left <= padX and right - ownRight <= padX and ownBottom - bottom <= padY and top - ownTop <= padY then
        return nil
    end
    return (left + right) / 2, (bottom + top) / 2, (right - left) / 2, (top - bottom) / 2
end

-- An outline's edge width in frame's units: pixels whole physical pixels at its effective scale (the
-- zoom, Studio's scale and the UI's), so every edge draws at any zoom and on any part. Where the
-- client cannot say, pixels at the zoom alone.
function Options:EditorOutlineWidth(frame, pixels)
    local pixel = PS.UI.Controls.PhysicalPixel(frame)
    if pixel then return pixels * pixel end
    return pixels / (self.editorPreviewZoom or 1)
end

-- A box's outline (edges: top, bottom, left, right, made off the pixel grid) in whole physical pixels:
-- each edge `pixels` thick with its outer side on the pixel boundary nearest the frame's own edge, so the
-- outline draws sharp and even at any UI scale, Studio scale and zoom (an edge across a boundary drew as
-- two faint pixels). Where the client cannot place the frame yet, the edges follow its sides as they are.
function Options:PlaceEditorOutline(frame, edges, pixels)
    frame.outlinePixels = pixels
    local width = self:EditorOutlineWidth(frame, pixels)
    local pixel = PS.UI.Controls.PhysicalPixel(frame)
    local left, right = frame.GetLeft and frame:GetLeft(), frame.GetRight and frame:GetRight()
    local top, bottom = frame.GetTop and frame:GetTop(), frame.GetBottom and frame:GetBottom()
    local l, r, t, b = 0, 0, 0, 0
    if pixel and type(left) == "number" and type(right) == "number" and type(top) == "number" and type(bottom) == "number" then
        l, r = math.floor(left / pixel + 0.5) * pixel - left, math.floor(right / pixel + 0.5) * pixel - right
        t, b = math.floor(top / pixel + 0.5) * pixel - top, math.floor(bottom / pixel + 0.5) * pixel - bottom
    end
    -- Edge by edge (no table per call: the selection's outline is placed again as it moves).
    for index, edge in ipairs(edges) do
        local first, x1, y1, second, x2, y2
        if index == 1 then
            first, x1, y1, second, x2, y2 = "TOPLEFT", l, t, "TOPRIGHT", r, t
        elseif index == 2 then
            first, x1, y1, second, x2, y2 = "BOTTOMLEFT", l, b, "BOTTOMRIGHT", r, b
        elseif index == 3 then
            first, x1, y1, second, x2, y2 = "TOPLEFT", l, t, "BOTTOMLEFT", l, b
        elseif index == 4 then
            first, x1, y1, second, x2, y2 = "TOPRIGHT", r, t, "BOTTOMRIGHT", r, b
        end
        if first then
            edge:ClearAllPoints()
            edge:SetPoint(first, frame, first, x1, y1)
            edge:SetPoint(second, frame, second, x2, y2)
            if index <= 2 then edge:SetHeight(width) else edge:SetWidth(width) end
        end
    end
    return width
end

-- A snap guide across the stage at offset (stage units from its centre, along x or y): `pixels` physical
-- pixels thick, its near side on a pixel boundary. Returns the guide's centre offset and thickness.
function Options:EditorPixelLine(stage, offset, pixels, vertical)
    local pixel = PS.UI.Controls.PhysicalPixel(stage)
    if not pixel then return offset, pixels / (self.editorPreviewZoom or 1) end
    local width, origin = pixels * pixel, nil
    if stage.GetCenter then
        local x, y = stage:GetCenter()
        origin = vertical and x or y
    end
    if type(origin) ~= "number" then return offset, width end
    local start = origin + offset - width / 2
    return math.floor(start / pixel + 0.5) * pixel - origin + width / 2, width
end

function Options:UpdateEditorFamilyOutline(key)
    local stage = self.editorPreviewStage
    if not stage then return end
    local outline = self.editorFamilyOutline
    local cx, cy, hw, hh
    if key then cx, cy, hw, hh = self:EditorFamilyBounds(key) end
    if not cx then
        if outline then outline:Hide() end
        return
    end
    if not outline then
        outline = CreateFrame("Frame", nil, stage)
        outline.edges = {}
        for index, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
            { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
            local edge = outline:CreateTexture(nil, "OVERLAY")
            PS.UI.Controls.KeepOffPixelGrid(edge)
            edge:SetPoint(side[1], outline, side[1], 0, 0)
            edge:SetPoint(side[2], outline, side[2], 0, 0)
            edge.horizontal = index <= 2
            outline.edges[index] = edge
        end
        self.editorFamilyOutline = outline
    end
    for _, edge in ipairs(outline.edges) do edge:SetColorTexture(1, 0.8, 0.16, 0.35) end
    outline:ClearAllPoints()
    outline:SetPoint("CENTER", stage, "CENTER", cx, cy)
    outline:SetSize(hw * 2 + 4, hh * 2 + 4)
    outline:SetFrameLevel(stage:GetFrameLevel() + 59)
    self:PlaceEditorOutline(outline, outline.edges, 1)
    outline:Show()
end

function Options:UpdateEditorSelectionHandles()
    local stage = self.editorPreviewStage
    if not stage then return end
    -- The selected text's room (StopEditorTexts), with the selection.
    self:UpdateEditorStopGuide()
    local handles = self.editorSelectionHandles
    if not handles then
        handles = CreateFrame("Frame", nil, stage)
        -- The handles also live in their own list: some clients keep a frame's regions in its
        -- array part, so the frame itself is not iterated.
        handles.list = {}
        -- The selection outline, drawn with the handles above every part (so an overlapping
        -- row never hides it).
        handles.edges = {}
        for index, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
            { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
            local edge = handles:CreateTexture(nil, "OVERLAY", nil, 0)
            PS.UI.Controls.KeepOffPixelGrid(edge)
            edge:SetColorTexture(1, 0.80, 0.16, 0.95)
            edge:SetPoint(side[1], handles, side[1], 0, 0)
            edge:SetPoint(side[2], handles, side[2], 0, 0)
            edge.horizontal = index <= 2
            handles.edges[index] = edge
        end
        for index, spec in ipairs(HANDLE_POINTS) do
            local handle = CreateFrame("Button", nil, handles)
            handle.point, handle.sx, handle.sy = spec[1], spec[2], spec[3]
            handle.border = handle:CreateTexture(nil, "OVERLAY", nil, 1)
            handle.border:SetPoint("CENTER")
            handle.border:SetColorTexture(0.10, 0.06, 0.02, 0.95)
            handle.art = handle:CreateTexture(nil, "OVERLAY", nil, 2)
            handle.art:SetPoint("CENTER")
            handle:EnableMouse(true)
            handle:SetScript("OnEnter", function(instance)
                instance.hover = true
                self:PaintEditorHandle(instance)
            end)
            handle:SetScript("OnLeave", function(instance)
                instance.hover = false
                self:PaintEditorHandle(instance)
            end)
            handle:SetScript("OnMouseDown", function(instance)
                instance.pressed = true
                self:PaintEditorHandle(instance)
                self:StartEditorResize(instance)
            end)
            handle:SetScript("OnMouseUp", function(instance)
                instance.pressed = false
                self:PaintEditorHandle(instance)
                self:StopEditorResize(instance)
            end)
            handle:SetScript("OnHide", function(instance)
                instance.pressed, instance.hover = false, false
                self:StopEditorResize(instance)
            end)
            handles[index] = handle
            handles.list[index] = handle
        end
        self.editorSelectionHandles = handles
    end
    local key = self.selectedComponent
    local groupKey = not key and self.editorSelectedGroup
    local target
    if groupKey then
        -- A selected group's box spans its shown members; its corners scale the group.
        local cx, cy, hw, hh = self:EditorGroupBounds(groupKey)
        if cx then
            self.editorGroupBox = self.editorGroupBox or CreateFrame("Frame", nil, stage)
            target = self.editorGroupBox
            target:ClearAllPoints()
            target:SetPoint("CENTER", stage, "CENTER", cx, cy)
            target:SetSize(math.max(1, hw * 2), math.max(1, hh * 2))
            target:SetFrameLevel(stage:GetFrameLevel() + 40)
        end
    else
        local component = key and self.editorComponents and self.editorComponents[key]
        local position = component and self.editorLayout and self.editorLayout[key]
        if component and position and (position.visible ~= false or component.previewNative) and component:IsShown() then
            target = component
        end
    end
    -- Blizzard's own name: the outline only, as nothing on its plate can be resized.
    local fixed = target ~= nil and (target.previewNative or (key == "backdrop" and self:IsEditorBackdropFitted()))
    if not target then
        handles:Hide()
        self:UpdateEditorFamilyOutline(nil)
        return
    end
    handles:ClearAllPoints()
    -- The box is tight to the part's own drawn rect: a text part's drawn string (EditorSelectionBox),
    -- centred on the string rather than its frame; anything else its frame (an icon, a bar, a row).
    local textWidth = not groupKey and self:EditorTextSize(key)
    local boxWidth, boxHeight, boxOffset
    if textWidth then boxWidth, boxHeight, boxOffset = select(3, self:EditorSelectionBox(key)) end
    local least = SELECT_MIN / (self.editorPreviewZoom or 1)
    if boxWidth then
        handles:SetPoint("CENTER", target, "CENTER", boxOffset, 0)
        local small = boxWidth * 2 < least and boxHeight * 2 < least
        handles:SetSize(small and least or boxWidth * 2, small and least or boxHeight * 2)
    else
        -- The part's size in the stage's units (its own scale over the stage's).
        local function Effective(frame)
            return frame and type(frame.GetEffectiveScale) == "function" and frame:GetEffectiveScale() or 1
        end
        local scale = Effective(target) / Effective(stage)
        local width, height = (target:GetWidth() or 0) * scale, (target:GetHeight() or 0) * scale
        if width >= least or height >= least then
            handles:SetAllPoints(target)
        else
            handles:SetPoint("CENTER", target, "CENTER", 0, 0)
            handles:SetSize(least, least)
        end
    end
    if groupKey then self:RefreshEditorGroupOutlines() end
    self:UpdateEditorFamilyOutline(not groupKey and key or nil)
    -- Above every part on the stage.
    handles:SetFrameLevel(stage:GetFrameLevel() + 60)
    local zoom = self.editorPreviewZoom or 1
    -- The handles belong to the stage (not the part), so only the zoom is undone.
    local size = HANDLE_SIZE / zoom
    local highContrast = self:StudioAccess().highContrast
    self:PlaceEditorOutline(handles, handles.edges, highContrast and 3 or OUTLINE_WIDTH)
    for _, edge in ipairs(handles.edges) do
        edge:SetColorTexture(1, highContrast and 0.92 or 0.80, highContrast and 0 or 0.16, highContrast and 1 or 0.95)
    end
    local bar = BAR_SIZES[key]
    for _, handle in ipairs(handles.list) do
        handle:ClearAllPoints()
        handle:SetPoint("CENTER", handles, handle.point, 0, 0)
        handle:SetSize(size * HANDLE_HIT / HANDLE_SIZE, size * HANDLE_HIT / HANDLE_SIZE)
        handle.baseSize = size
        self:PaintEditorHandle(handle)
        handle:SetFrameLevel(handles:GetFrameLevel() + 1)
        -- Bars offer the handles that change one of their sizes; aura rows all eight; anything
        -- else its corners, as it scales evenly.
        local corner = handle.sx ~= 0 and handle.sy ~= 0
        local usable
        if fixed then
            usable = false
        elseif groupKey then
            usable = corner
        elseif bar then
            usable = (handle.sx ~= 0 and handle.sy == 0 and bar.width) or (handle.sy ~= 0 and handle.sx == 0 and bar.height)
        elseif AURA_ROWS[key] then
            usable = true
        else
            usable = corner
        end
        handle:SetShown(usable and true or false)
    end
    handles:Show()
end

function Options:SetEditorComponentVisibility(key, visible)
    if not self:IsEditorComponentRelevant(key) or self:IsEditorBlizzardNames() then return false end
    if not (self.editorLayout and self.editorLayout[key]) then return false end
    -- The refresh redraws the tree and the inspector; clicking another part's eye selects it.
    WritePartVisibility(self, key, visible and true or false)
    AfterPartVisibility(self)
    if self.selectedComponent ~= key then self:SelectEditorComponent(key) end
    return true
end

-- The health bar anchor the combo points' style puts them at (ComboPoints.BAR_ANCHORS), or nil: none,
-- or the bar is turned off or not drawn in this view.
function Options:EditorComboOnBar()
    local profile = self:EditorProfileSettings()
    local style = profile and profile.styles and profile.styles.combo
    local anchor = style and PS.ComboPoints.BAR_ANCHORS[style.pipAnchor]
    local health = self.editorLayout and self.editorLayout.health
    if not anchor or not health or Schema.TurnedOff(health) or not (self.editorComponents and self.editorComponents.health) then
        return nil
    end
    return anchor
end

-- Whether key's style places it instead of its layout (combo points on the health bar): then its
-- Placement rows, drag and nudges would do nothing, so they are unavailable.
-- Likewise a part the Elite / rare mark's style places, or whose anchor it moved away (Schema's MARK.Placed: the
-- mark and the level with Classic dragon or Before the name, what was pinned to them).
function Options:IsEditorPlacedByStyle(key)
    if key == "combo" then return self:EditorComboOnBar() ~= nil end
    if key == "backdrop" then return self:IsEditorBackdropFitted() end
    return type(key) == "string" and Schema.MARK.Placed(self:EditorDrawnLayout())[key] == true
end

-- The open design's Backdrop style (Nameplates/Backdrop.lua), and whether it fits round parts (Fit to parts) rather
-- than being placed as any part (Fixed size).
function Options:EditorBackdropStyle()
    local profile = self:EditorProfileSettings()
    return profile and profile.styles and profile.styles.backdrop or nil
end

function Options:IsEditorBackdropFitted()
    return not PS.Backdrop.Fixed(self:EditorBackdropStyle())
end

-- Fit to parts in the preview, as the plates fit it (Backdrop.Fit): round the parts it wraps that the sample draws now,
-- from their places (EditorTransforms) and drawn sizes, Padding at the design's scale. With none drawn it waits faintly
-- on its own place, so it can still be found and selected.
local backdropEntries = {}
function Options:PlaceEditorBackdrop()
    local components = self.editorComponents
    local component = components and components.backdrop
    if not (component and component:IsShown() and self:EditorDrawnLayout().backdrop and self:IsEditorBackdropFitted()) then
        return
    end
    local Backdrop, ReadNumber = PS.Backdrop, PS.Secret.ReadNumber
    local style = self:EditorBackdropStyle()
    local scale = (self:EditorProfileSettings() or {}).scale or 1
    local parts, transforms, count = Backdrop.Parts(style), self:EditorTransforms(), 0
    local layout = self:EditorDrawnLayout()
    for _, key in ipairs(Schema.BACKDROP.PARTS) do
        local part = components[key]
        local at = Backdrop.Wraps(parts, layout, key) and part and transforms[key]
        if at and self:IsEditorComponentRelevant(key) and self:IsEditorPartDrawn(key) then
            count = count + 1
            local entry = backdropEntries[count] or {}
            backdropEntries[count] = entry
            local text = part.previewText
            local width = text and ReadNumber(text, "GetStringWidth") or ReadNumber(part, "GetWidth")
            local height = text and (ReadNumber(text, "GetStringHeight") or ReadNumber(text, "GetHeight"))
                or ReadNumber(part, "GetHeight")
            Backdrop.Entry(entry, part, at.x, at.y, part.GetScale and part:GetScale() or 1, width, height)
        end
    end
    component:SetScale(1)
    Backdrop.Unfit(component)
    component.previewBox:SetAlpha(count > 0 and 1 or 0.3)
    if count == 0 or not Backdrop.Fit(component, backdropEntries, count, Backdrop.Padding(style) * scale) then
        local width, height = Backdrop.Size(style)
        local at = transforms.backdrop
        component:ClearAllPoints()
        component:SetPoint("CENTER", self.editorPreviewStage or self.editorCanvas, "CENTER", at and at.x or 0, at and at.y or 0)
        component:SetSize(width * scale, height * scale)
        component:Show()
    end
    for index = 1, count do backdropEntries[index].region = nil end
end

-- Why Placement cannot change key (IsEditorPlacedByStyle), for its unavailable rows.
function Options:EditorPlacedByStyleTip(key)
    if key == "combo" then
        return L["Style › Position puts the combo points on the health bar. Choose Where placed there to place them here."]
    end
    if key == "backdrop" then
        return L["Fit to parts places it round the parts it wraps: move those. Choose Fixed size under Style to place it here."]
    end
    return L["The Elite / rare mark's style places this part (Classic dragon, Before the name). Choose another style "
        .. "there to place it here; your own placement is kept."]
end

-- The Classic dragon round the level, as Placement draws it on the plates (its PlaceDragon): the level centred a
-- curl past the health bar's right end, the mark's dragon on it. True when key was placed so.
function Options:PlaceEditorDragon(key, component)
    local components = self.editorComponents
    local mark = components and components.classification
    local dragon = mark and mark.previewDragon
    if not dragon or (key ~= "level" and key ~= "classification") or self:EditorMarkStyle() ~= "dragon" then return false end
    local D = PS.ClassificationMark.DRAGON
    if key == "level" then
        return components.health ~= nil
            and pcall(component.SetPoint, component, "CENTER", components.health, "RIGHT", D.GAP + D.CURL_X * dragon, 0)
    end
    return components.level ~= nil
        and pcall(component.SetPoint, component, "TOPLEFT", components.level, "CENTER", -D.CURL_X * dragon, D.CURL_Y * dragon)
end

-- The preview's custom part riding a bar's fill (Schema's FILL), as Placement's PlaceOnFill on the plates: anchored to
-- the preview bar's fill texture, so it moves as Test values change the bar; while that bar is not drawn and the part
-- rides the next (fill "next"), the next bar drawn. False when no bar takes it (it then meets the bar's edge).
function Options:PlaceEditorOnFill(component, position, target, x, y)
    local components = self.editorComponents or {}
    local parent = components[target]
    if position.fill == "next" and not (parent and parent:IsShown() and self:IsEditorPartShown(target)) then
        parent = nil
        for _, other in ipairs(Schema.FILL.NEXT[target] or Schema.FILL.OTHER_NEXT) do
            local candidate = components[other]
            if candidate and candidate:IsShown() and self:IsEditorPartShown(other) then
                parent = candidate
                break
            end
        end
    end
    local bar = parent and parent.previewBar
    local ok, fill = false, nil
    if bar and bar.GetStatusBarTexture then ok, fill = pcall(bar.GetStatusBarTexture, bar) end
    if not (ok and fill) then return false end
    local point, relative = Schema.FILL.Points(position.attach, false)
    return pcall(component.SetPoint, component, point, fill, relative, x, y)
end

-- The preview's image or box sized to the part it is anchored to (its slot's fit), as Placement's PlaceFitted: the
-- parent's drawn size and outset px more on each side, centred on it (offset by its x and y). False when not fitted.
function Options:PlaceEditorFitted(key, component, position, scale)
    local profile = key:match("^value%d+$") and self:EditorProfileSettings()
    local slot = profile and profile.valueSlots and profile.valueSlots[key]
    local parentKey = position.parent
    if not (slot and slot.fit and (slot.kind == "icon" or slot.kind == "box") and parentKey
        and not Schema.IsGroupKey(parentKey)) then
        return false
    end
    local parent = self.editorComponents and self.editorComponents[parentKey]
    if not parent then return false end
    local ratio = self:EditorDrawnScale(parentKey) / scale
    local _, _, parentScale = self:EditorPlacement(key)
    local outset = (slot.outset or 0) * parentScale / scale
    component:SetSize(math.max(1, (parent:GetWidth() or 0) * ratio + 2 * outset),
        math.max(1, (parent:GetHeight() or 0) * ratio + 2 * outset))
    return pcall(component.SetPoint, component, "CENTER", parent, "CENTER", (position.x or 0) * parentScale / scale,
        (position.y or 0) * parentScale / scale)
end

function Options:PositionEditorComponent(key)
    local component = self.editorComponents and self.editorComponents[key]
    local position = self:EditorDrawnLayout()[key]
    if not component or not position then return end
    -- Fit to parts: the Backdrop wraps the parts once they are placed (PlaceEditorBackdrop).
    if key == "backdrop" and self:IsEditorBackdropFitted() then return self:PlaceEditorBackdrop() end
    component:ClearAllPoints()
    local originX, originY, positionScale, scale = self:EditorPlacement(key)
    -- Blizzard's own dungeon names: no PlateSmith layout applies (an old layout's scale would draw
    -- one tab's sample smaller than the other's at the same font size).
    if self:IsEditorBlizzardNames() then scale = 1 end
    component:SetScale(scale)
    -- Combo points on the health bar (their style's pipAnchor), as Placement puts them on the plates.
    local onBar = key == "combo" and self:EditorComboOnBar()
    if onBar and pcall(component.SetPoint, component, onBar[1], self.editorComponents.health, onBar[2], 0, onBar[3]) then
        return
    end
    if self:PlaceEditorDragon(key, component) then return end
    component:ClearAllPoints()
    if self:PlaceEditorFitted(key, component, position, scale) then return end
    -- Pinned to a parent's edge: anchored to the parent's drawn text or frame, as on the plates,
    -- so it meets the name exactly however wide it renders.
    local edge = position.attach and Schema.ATTACH_EDGES[position.attach]
    local pinTarget = edge and self:EditorPinDepth(key) and self:EditorPinTarget(key)
    local parentComponent = pinTarget and self.editorComponents and self.editorComponents[pinTarget]
    if parentComponent then
        local _, _, parentScale = self:EditorPlacement(key)
        -- A custom part riding a bar's fill meets the preview bar's fill, as Placement's does on the plates.
        if position.fill and self:PlaceEditorOnFill(component, position, pinTarget, ((position.x or 0) * parentScale) / scale,
            ((position.y or 0) * parentScale) / scale) then
            return
        end
        -- Parts meet with what they draw (a text's measured string, not its wider frame), as on
        -- the plates: both frames' insets are taken off, the parent's in its own drawn scale.
        local ownX, ownY = self:EditorContentInset(key)
        local targetX, targetY = self:EditorContentInset(pinTarget)
        local targetScale = self:EditorDrawnScale(pinTarget) / scale
        -- The parent may still hang off this part from an earlier layout (a caller placing one
        -- part alone): the client refuses that anchor, so the part falls back to its place below.
        if pcall(component.SetPoint, component, edge[3], parentComponent, edge[4],
            ((position.x or 0) * parentScale) / scale - edge[1] * (ownX + targetX * targetScale),
            ((position.y or 0) * parentScale) / scale - edge[2] * (ownY + targetY * targetScale)) then
            return
        end
        component:ClearAllPoints()
    end
    -- Where the hierarchy (and its stacks) draw it; the part's own offsets are in its drawn units.
    local transform = self:EditorTransforms()[key]
    local x = transform and transform.x or originX + position.x * positionScale
    local y = transform and transform.y or originY + position.y * positionScale
    component:SetPoint("CENTER", self.editorPreviewStage or self.editorCanvas, "CENTER", x / scale, y / scale)
end

-- This layout's groups, in tree order: { key, name, members (what sits directly under it and is
-- shown, in order), total (parts under it at any depth, used or not by this plate type) }.
function Options:EditorCustomGroups(settings)
    local groups, layout = {}, self.editorLayout or {}
    local tree, counts = self:EditorTreeIndex(settings), self:EditorTreeCounts(settings)
    for key, position in pairs(layout) do
        if key:match("^group%.%d+$") then
            groups[#groups + 1] = { key = key, name = position.name or L["Group"], order = position.order or 0,
                members = self:EditorTreeChildren(key, settings, tree), total = counts.all[key] or 0 }
        end
    end
    table.sort(groups, function(left, right)
        if left.order ~= right.order then return left.order < right.order end
        return left.key < right.key
    end)
    local byKey = {}
    for _, group in ipairs(groups) do byKey[group.key] = group end
    return groups, byKey
end

-- Who sits directly under whom in the tree: parent key (TREE_ROOT for the top level) -> its
-- children in order. The tree shows groups and the parts this plate type uses; a part under one
-- it does not use shows at the top level.
local TREE_ROOT, NO_CHILDREN = {}, {}
-- Each part's place in editorOrder (kept; made again if the order grows).
local orderRank = { count = 0, rank = {} }
-- into: { shown, tree, lists } kept by the caller (the tree's refresh), whose tables are filled again; the
-- result is then into.tree. Without it every table is new.
local function Recycled(into, field)
    local map = into[field] or {}
    into[field] = map
    return map
end
function Options:EditorTreeIndex(settings, into)
    if orderRank.count ~= #editorOrder then
        for position, key in ipairs(editorOrder) do orderRank.rank[key] = position end
        orderRank.count = #editorOrder
    end
    local layout, rank, shown, tree = self.editorLayout or {}, orderRank.rank, {}, {}
    local lists
    if into then
        shown, tree, lists = Recycled(into, "shown"), Recycled(into, "tree"), Recycled(into, "lists")
        for key in pairs(shown) do shown[key] = nil end
        for parent, list in pairs(tree) do
            for index = #list, 1, -1 do list[index] = nil end
            lists[#lists + 1] = list
            tree[parent] = nil
        end
    end
    local buttons = self.editorComponentButtons
    -- Blizzard's own name stands alone: no groups.
    local groups = not self:IsEditorBlizzardNames(settings)
    for key, position in pairs(layout) do
        if type(position) == "table" and ((groups and key:match("^group%.%d+$"))
            or (buttons and editorDefinitions[key] ~= nil and self:IsEditorComponentRelevant(key, settings))) then
            shown[key] = true
        end
    end
    for key in pairs(shown) do
        local parent = layout[key].parent
        if not (parent and shown[parent]) then parent = TREE_ROOT end
        local list = tree[parent]
        if not list then
            list = lists and lists[#lists] or {}
            if lists then lists[#lists] = nil end
            tree[parent] = list
        end
        list[#list + 1] = key
    end
    local function Before(left, right)
        local a, b = layout[left].order or 99, layout[right].order or 99
        if a ~= b then return a < b end
        local ra, rb = rank[left] or 999, rank[right] or 999
        if ra ~= rb then return ra < rb end
        return left < right
    end
    for _, children in pairs(tree) do table.sort(children, Before) end
    return tree
end

-- What sits directly under parentKey (nil: the top level), in order; tree is an
-- EditorTreeIndex to read from (one is made when not given). The list must not be changed.
function Options:EditorTreeChildren(parentKey, settings, tree)
    tree = tree or self:EditorTreeIndex(settings)
    return tree[parentKey == nil and TREE_ROOT or parentKey] or NO_CHILDREN
end

-- Per ancestor key: how many parts sit under it at any depth (all), how many this plate type
-- uses (used), and how many of those are shown (shown, as the eye shows them).
-- into: a { all, used, shown } kept by the caller, filled again (else a new one).
function Options:EditorTreeCounts(settings, into)
    local layout = self.editorLayout or {}
    local counts = into or { all = {}, used = {}, shown = {} }
    if into then
        for _, map in pairs(into) do
            for key in pairs(map) do map[key] = nil end
        end
    end
    for key, position in pairs(layout) do
        if type(position) == "table" and not key:match("^group%.%d+$") then
            local used = self:IsEditorComponentRelevant(key, settings)
            local visible = used and self:IsEditorPartShown(key, settings)
            local current, depth = position.parent, 0
            while current and layout[current] and depth <= Schema.MAX_DEPTH do
                counts.all[current] = (counts.all[current] or 0) + 1
                if used then counts.used[current] = (counts.used[current] or 0) + 1 end
                if visible then counts.shown[current] = (counts.shown[current] or 0) + 1 end
                current, depth = layout[current].parent, depth + 1
            end
        end
    end
    return counts
end

local function Variant(self) return self:CurrentEditorVariant() end

-- A fresh copy of the layout, then the preview (which lays it out), the tree and the inspector.
function Options:ReloadEditorLayout()
    self:ReloadEditorLayoutCopy()
    self:RefreshEditorAppearance(PS.GetSettings())
end

function Options:AddEditorGroup()
    local key = PS.CreateComponentGroup(nil, self:EditorTarget(), Variant(self))
    if not key then return false end
    self:ReloadEditorLayout()
    self:SelectEditorGroup(key)
    return key
end

-- A selected group: the inspector shows it, and dragging any member in the preview moves them all.
function Options:SelectEditorGroup(groupKey)
    if not (self.editorLayout and self.editorLayout[groupKey]) or self:IsEditorBlizzardNames() then return false end
    self.editorSelectedGroup = groupKey
    self:SelectEditorComponent(nil)
    self:RefreshEditorGroupOutlines()
    return true
end

function Options:RefreshEditorGroupOutlines()
    local groupKey = self.editorSelectedGroup
    for key, component in pairs(self.editorComponents or {}) do
        if component.SetBackdropBorderColor and key ~= "quest" then
            -- Only drawn members: a ghost's box would show faint where nothing is drawn.
            local member = groupKey and self:IsEditorUnder(key, groupKey) and self:IsEditorPartDrawn(key)
            if member then component:SetBackdropBorderColor(1, 0.72, 0.12, 0.9)
            elseif key ~= self.selectedComponent then component:SetBackdropBorderColor(0, 0, 0, 0) end
        end
    end
end

-- The layout reloads below refresh the tree and the inspector with the preview.
function Options:SetEditorComponentGroup(key, groupKey)
    if not PS.SetComponentGroup(key, groupKey, self:EditorTarget(), Variant(self)) then return false end
    self:ReloadEditorLayout()
    self:RefreshEditorGroupOutlines()
    return true
end

function Options:SetEditorGroupOffset(groupKey, x, y)
    if not PS.SetComponentGroupOffset(groupKey, x, y, self:EditorTarget(), Variant(self)) then return false end
    self:ReloadEditorLayout()
    return true
end

function Options:RenameEditorGroup(groupKey, name)
    if not PS.RenameComponentGroup(groupKey, name, self:EditorTarget(), Variant(self)) then return false end
    self:ReloadEditorLayout()
    return true
end

-- Moves groupKey to targetKey's place in the tree (after it when after is true).
function Options:MoveEditorGroupTo(groupKey, targetKey, after)
    if not PS.MoveComponentGroupTo(groupKey, targetKey, after, self:EditorTarget(), Variant(self)) then return false end
    self:ReloadEditorLayout()
    return true
end

-- Moves a node under parentKey (nil: the top level), before beforeKey (nil: last).
function Options:MoveEditorNode(key, parentKey, beforeKey)
    self:SupplyEditorMeasure()
    if not PS.SetComponentParent(key, parentKey, beforeKey, self:EditorTarget(), Variant(self)) then return false end
    self:ReloadEditorLayout()
    self:RefreshEditorGroupOutlines()
    self:UpdateEditorSelectionHandles()
    return true
end

function Options:DeleteEditorGroup(groupKey)
    if not PS.DeleteComponentGroup(groupKey, self:EditorTarget(), Variant(self)) then return false end
    self.editorSelectedGroup = nil
    self:ReloadEditorLayout()
    self:SelectEditorComponent("health")
    return true
end

function Options:ConfirmDeleteEditorGroup(groupKey)
    local group = self.editorLayout and self.editorLayout[groupKey]
    if not group then return nil end
    return self:ConfirmStudioAction(string.format(L["Delete the group %s? Its parts stay where they are."], group.name or ""),
        L["Delete"], function() self:DeleteEditorGroup(groupKey) end)
end

-- Tree drag and drop (EditorTreeDropPlace says where a drop lands). A label follows the pointer
-- and a gold line (or a lit heading) shows where the drop will land.
function Options:EditorTreeRowUnderCursor()
    local cursorY = type(GetCursorPosition) == "function" and select(2, GetCursorPosition())
    for _, row in ipairs(self.editorListRows or {}) do
        local frame = row.frame
        if row.key and frame:IsShown() and frame.IsMouseOver and frame:IsMouseOver() then
            -- How far down the row the pointer is, 0 (top) to 1 (bottom).
            local fraction = 0.5
            if cursorY and frame.GetTop and frame.GetBottom and frame.GetEffectiveScale then
                local top, bottom, scale = frame:GetTop(), frame:GetBottom(), frame:GetEffectiveScale()
                if top and bottom and scale and scale > 0 and top > bottom then
                    fraction = math.max(0, math.min(1, (top - cursorY / scale) / (top - bottom)))
                end
            end
            return row, fraction
        end
    end
    return nil
end

-- Where dropping over row lands, by how far down it the pointer is (like a scene hierarchy): the
-- top quarter puts the node before that row, the bottom quarter after it (same parent), the
-- middle under it (last child). Never under the dragged node itself or one of its children.
-- Returns { parent, before, line (the row top the line sits on), indent, into (the row) }.
function Options:EditorTreeDropPlace(drag, row, fraction)
    if not drag or not row or not row.key then return nil end
    local key = drag.key
    if row.key == key or self:IsEditorUnder(row.key, key) then return nil end
    fraction = fraction or 0.5
    if fraction > 0.25 and fraction < 0.75 then
        return { parent = row.key, into = row }
    end
    local indent = (row.depth or 0) * TREE_INDENT
    if fraction <= 0.25 then
        return { parent = row.parentKey, before = row.key, line = row.top, indent = indent }
    end
    -- After row: before its next sibling, or last under its parent.
    local siblings = self:EditorTreeChildren(row.parentKey)
    local before
    for index, sibling in ipairs(siblings) do
        if sibling == row.key then before = siblings[index + 1] break end
    end
    if before == key then return nil end
    local rows, lineTop = self.editorListRows or {}, row.top + row.height + 1
    -- The line goes below the row's own children, if they are shown.
    for _, candidate in ipairs(rows) do
        if candidate.key and self:IsEditorUnder(candidate.key, row.key) then lineTop = candidate.top + candidate.height + 1 end
    end
    return { parent = row.parentKey, before = before, line = lineTop, indent = indent }
end

function Options:ShowEditorTreeDrop(place)
    local into = place and place.into
    for _, header in ipairs(self.editorTreeHeaders or {}) do
        if header.dropTarget then header.dropTarget:SetShown(into ~= nil and into.frame == header) end
    end
    for _, button in pairs(self.editorComponentButtons or {}) do
        if button.hoverArt then button.hoverArt:SetShown(into ~= nil and into.frame == button) end
    end
    local line = self.editorTreeDropLine
    if not line and self.editorListContent then
        line = self.editorListContent:CreateTexture(nil, "OVERLAY", nil, 7)
        line:SetColorTexture(1, 0.78, 0.25, 0.95)
        self.editorTreeDropLine = line
    end
    if not line then return end
    line:SetShown(place ~= nil and place.line ~= nil)
    if place and place.line then
        local indent = (place.indent or 0) + 8
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT", self.editorListContent, "TOPLEFT", indent, -place.line + 1)
        local access = self:StudioAccess()
        line:SetSize(math.max(1, self.editorListContent:GetWidth() - indent),
            (access.colourBlind or access.highContrast) and 3 or 2)
    end
end

function Options:StartEditorTreeDrag(kind, key)
    if self:IsEditorBlizzardNames() then return end
    self.editorTreeDrag = { kind = kind, key = key }
    local editor = self.editor
    if editor and not self.editorTreeGhost then
        local ghost = CreateFrame("Frame", nil, editor)
        ghost:SetSize(1, 1)
        ghost:SetFrameLevel(editor:GetFrameLevel() + 60)
        ghost.text = ghost:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        ghost.text:SetPoint("LEFT", ghost, "LEFT", 0, 0)
        ghost.text:SetTextColor(1, 0.86, 0.45)
        self.editorTreeGhost = ghost
    end
    local ghost = self.editorTreeGhost
    if ghost then
        ghost.text:SetText(self:EditorNodeLabel(key))
        ghost:Show()
    end
    local list = self.editorList
    if list then
        list:SetScript("OnUpdate", function()
            local row, fraction = self:EditorTreeRowUnderCursor()
            self:ShowEditorTreeDrop(self:EditorTreeDropPlace(self.editorTreeDrag, row, fraction))
            if ghost and type(GetCursorPosition) == "function" and editor.GetLeft and editor:GetLeft() then
                local x, y = GetCursorPosition()
                local scale = editor:GetEffectiveScale()
                ghost:ClearAllPoints()
                ghost:SetPoint("LEFT", editor, "BOTTOMLEFT", x / scale - editor:GetLeft() + 16, y / scale - editor:GetBottom())
            end
        end)
    end
end

function Options:StopEditorTreeDrag()
    local drag = self.editorTreeDrag
    self.editorTreeDrag = nil
    if self.editorList then self.editorList:SetScript("OnUpdate", nil) end
    if self.editorTreeGhost then self.editorTreeGhost:Hide() end
    local row, fraction = self:EditorTreeRowUnderCursor()
    local place = self:EditorTreeDropPlace(drag, row, fraction)
    self:ShowEditorTreeDrop(nil)
    if not place then return false end
    return self:MoveEditorNode(drag.key, place.parent, place.before)
end

-- The preview grid: a line every STEP stage units through the stage's centre, across the whole visible
-- preview (the canvas less INSET: the plate-type tabs above, the panel's rail round it) at every zoom and
-- pan. Lines closer than MIN_SPACING canvas units, or more than MAX_LINES in all, skip to every 2nd,
-- 4th... line, so the pooled textures stay few.
Options.EDITOR_GRID = { step = 30, minSpacing = 6, maxLines = 120, inset = { left = 8, right = 8, top = 48, bottom = 8 } }

local function GridFill(list, centre, spacing, low, high)
    local count, centreIndex = 0, nil
    for k = math.ceil((low - centre) / spacing), math.floor((high - centre) / spacing) do
        count = count + 1
        list[count] = centre + k * spacing
        if k == 0 then centreIndex = count end
    end
    return count, centreIndex
end

-- Pure: the grid lines over area (canvas units from its centre, y up; the stage's centre is pan * zoom).
-- Fills out: x[1..xCount] and y[1..yCount] (positions), xCentre and yCentre (the line through the stage's
-- centre, nil when it is off the area), spacing and every (1 for every line, 2 for every 2nd...).
function Options.EditorGridLines(zoom, panX, panY, area, out)
    local spec = Options.EDITOR_GRID
    local spacing, every = spec.step * zoom, 1
    local width, height = math.max(0, area.right - area.left), math.max(0, area.top - area.bottom)
    while spacing * every < spec.minSpacing
        or math.floor(width / (spacing * every)) + math.floor(height / (spacing * every)) + 2 > spec.maxLines do
        every = every * 2
    end
    spacing = spacing * every
    out.x, out.y = out.x or {}, out.y or {}
    out.xCount, out.xCentre = GridFill(out.x, panX * zoom, spacing, area.left, area.right)
    out.yCount, out.yCentre = GridFill(out.y, panY * zoom, spacing, area.bottom, area.top)
    out.spacing, out.every = spacing, every
    return out
end

local function GridLine(grid, index, centre)
    local line = grid.textures[index]
    if not line then
        line = grid.frame:CreateTexture(nil, "BACKGROUND")
        PS.UI.Controls.KeepOffPixelGrid(line)
        grid.textures[index] = line
    end
    if line.gridCentre ~= centre then
        line.gridCentre = centre
        line:SetColorTexture(0.73, 0.60, 0.37, centre and 0.24 or 0.10)
    end
    line:ClearAllPoints()
    line:Show()
    return line
end

-- Grid lines in whole physical pixels: a line's near edge on a pixel boundary (the canvas centre's
-- place on screen, originX/originY in canvas units, decides where those are) and its width a whole
-- number of pixels, so every line, the centre ones included, draws as thick on every tab and zoom.
Options.EDITOR_GRID_PIXELS = { line = 1, centre = 2 }
local function PixelEdge(position, origin, pixel, pixels)
    local start = position - pixels * pixel / 2
    return math.floor((origin + start) / pixel + 0.5) * pixel - origin
end

-- Runs on zoom, pan and preview layout; returns at once when none of them changed.
function Options:UpdateEditorGrid()
    local grid, canvas = self.editorGrid, self.editorCanvas
    if not grid or not canvas then return end
    local width, height = canvas:GetWidth(), canvas:GetHeight()
    local zoom, panX, panY = self.editorPreviewZoom or 1, self.editorPreviewPanX or 0, self.editorPreviewPanY or 0
    -- One physical pixel in canvas units, and where the canvas centre falls (whole pixels from it).
    local pixel = PS.UI.Controls.PhysicalPixel(grid.frame) or 1
    local originX, originY = 0, 0
    if canvas.GetCenter then
        local x, y = canvas:GetCenter()
        if type(x) == "number" and type(y) == "number" then originX, originY = x, y end
    end
    if grid.zoom == zoom and grid.panX == panX and grid.panY == panY and grid.width == width and grid.height == height
        and grid.pixel == pixel and grid.originX == originX and grid.originY == originY then
        return
    end
    grid.zoom, grid.panX, grid.panY, grid.width, grid.height = zoom, panX, panY, width, height
    grid.pixel, grid.originX, grid.originY = pixel, originX, originY
    local thin, thick = Options.EDITOR_GRID_PIXELS.line, Options.EDITOR_GRID_PIXELS.centre
    local inset, area = Options.EDITOR_GRID.inset, grid.area
    area.left, area.right = -width / 2 + inset.left, width / 2 - inset.right
    area.top, area.bottom = height / 2 - inset.top, -height / 2 + inset.bottom
    Options.EditorGridLines(zoom, panX, panY, area, grid)
    local tall, wide = math.max(0, area.top - area.bottom), math.max(0, area.right - area.left)
    local midX, midY = (area.left + area.right) / 2, (area.top + area.bottom) / 2
    local used = 0
    for index = 1, grid.xCount do
        used = used + 1
        local centre = index == grid.xCentre
        local line = GridLine(grid, used, centre)
        local pixels = centre and thick or thin
        line:SetSize(pixels * pixel, tall)
        line:SetPoint("LEFT", grid.frame, "CENTER", PixelEdge(grid.x[index], originX, pixel, pixels), midY)
    end
    for index = 1, grid.yCount do
        used = used + 1
        local centre = index == grid.yCentre
        local line = GridLine(grid, used, centre)
        local pixels = centre and thick or thin
        line:SetSize(wide, pixels * pixel)
        line:SetPoint("BOTTOM", grid.frame, "CENTER", midX, PixelEdge(grid.y[index], originY, pixel, pixels))
    end
    for index = used + 1, #grid.textures do grid.textures[index]:Hide() end
    grid.used = used
end

-- The stage is scaled by the zoom, so its anchor offset is in stage units: the canvas point
-- shown at the centre of the preview. Zooming keeps that point; panning moves it.
function Options:SetEditorPreviewPan(x, y)
    self.editorPreviewPanX, self.editorPreviewPanY = x, y
    if not self.editorPreviewStage then return end
    self.editorPreviewStage:ClearAllPoints()
    self.editorPreviewStage:SetPoint("CENTER", self.editorCanvas, "CENTER", x, y)
    -- Neither the grid nor the model behind the plate (PreviewModel.lua) is on the stage: they follow here.
    self:UpdateEditorGrid()
    -- The outlines move with the stage: back on whole pixels.
    for _, frame in ipairs({ self.editorSelectionHandles, self.editorFamilyOutline }) do
        if frame:IsShown() and frame.outlinePixels then self:PlaceEditorOutline(frame, frame.edges, frame.outlinePixels) end
    end
    if self.PlaceEditorModel then self:PlaceEditorModel(true) end
end

function Options:SetEditorPreviewZoom(zoom, fitted)
    zoom = tonumber(zoom)
    if not zoom then return false end
    self.editorPreviewFit = fitted and true or false
    self.editorPreviewZoom = fitted and math.max(PREVIEW_ZOOM_MIN, math.min(PREVIEW_ZOOM_MAX, zoom))
        or math.max(PREVIEW_ZOOM_MIN, math.min(PREVIEW_ZOOM_MAX, math.floor(zoom * 4 + 0.5) / 4))
    if self.editorPreviewStage then self.editorPreviewStage:SetScale(self.editorPreviewZoom) end
    if not fitted then self:SetEditorPreviewPan(self.editorPreviewPanX or 0, self.editorPreviewPanY or 0) end
    self:UpdateEditorGrid()
    self:UpdateEditorSelectionHandles()
    if self.PlaceEditorModel then self:PlaceEditorModel(true) end
    if self.editorZoomText then self.editorZoomText:SetText(PS.UI.Controls.PercentText(self.editorPreviewZoom)) end
    -- - and + are off at 100% and 300%.
    if self.editorZoomOutButton then self.editorZoomOutButton:SetEnabled(self.editorPreviewZoom > PREVIEW_ZOOM_MIN + 0.001) end
    if self.editorZoomInButton then self.editorZoomInButton:SetEnabled(self.editorPreviewZoom < PREVIEW_ZOOM_MAX - 0.001) end
    return true
end

-- A shown component's centre and half size on the stage (stage units): its position, the bar
-- a value is attached to, the level's name-following offset, its text and its scale.
function Options:EditorComponentBounds(key)
    local component = self.editorComponents and self.editorComponents[key]
    local position = self.editorLayout and self.editorLayout[key]
    if not component or not position or not component.previewFitVisible then return nil end
    local x, y = self:EditorDrawnCentre(key)
    local width, height = component:GetWidth(), component:GetHeight()
    local text = component.previewText
    local textWidth, textHeight = self:EditorTextSize(key)
    if textWidth then
        -- A text part's box hugs its text (its frame is wider, for easy grabbing).
        width, height = textWidth + 6, textHeight + 4
    else
        if text and text.GetStringWidth then width = math.max(width, text:GetStringWidth()) end
        if text and text.GetStringHeight then height = math.max(height, text:GetStringHeight()) end
    end
    local scale = self:EditorDrawnScale(key)
    -- A multi-line aura row: the box covers every line, not only the first.
    local gridWidth, gridHeight, offset = self:EditorAuraGrid(key)
    if gridWidth then
        width, height = math.max(width, gridWidth), gridHeight
        y = y + offset * scale
    end
    return x, y, width * scale / 2, height * scale / 2
end

-- Fits the plate's shown parts about its centre; zoom fixes the zoom (Studio opens at 100%), otherwise it is
-- the largest in range that shows them all. A refit on resize keeps whichever was asked for.
function Options:FitEditorPreview(zoom)
    self.editorPreviewFitZoom = zoom
    local canvas, stage = self.editorCanvas, self.editorPreviewStage
    if not canvas or not stage or not self.editorLayout then return false end
    local left, right, bottom, top
    for key in pairs(self.editorComponents or {}) do
        local x, y, hw, hh = self:EditorComponentBounds(key)
        if x then
            hw, hh = hw + 3, hh + 3
            left, right = math.min(left or x-hw, x-hw), math.max(right or x+hw, x+hw)
            bottom, top = math.min(bottom or y-hh, y-hh), math.max(top or y+hh, y+hh)
        end
    end
    -- The plate's own centre (0, 0, where it sits over the unit) stays in the middle both ways, so
    -- the grid's centre is in the same place on every plate type: parts on one side only (TAGGED,
    -- the aura rows above) do not pull it off centre; the wider side sets the size.
    local halfWidth = left and math.max(math.abs(left), math.abs(right)) or 0
    local halfHeight = bottom and math.max(math.abs(bottom), math.abs(top)) or 0
    zoom = zoom or (left and math.min(PREVIEW_FIT_ZOOM, (canvas:GetWidth()-32) / math.max(1, 2 * halfWidth),
        (canvas:GetHeight()-112) / math.max(1, 2 * halfHeight)) or PREVIEW_ZOOM_DEFAULT)
    zoom = math.max(PREVIEW_ZOOM_MIN, math.min(PREVIEW_ZOOM_MAX, zoom))
    self:SetEditorPreviewZoom(zoom, true)
    -- The preview's lower controls take a little more room.
    self:SetEditorPreviewPan(0, 12/zoom)
    return true
end

-- Dragging the empty preview pans it; the mouse wheel zooms in quarter steps.
function Options:StartEditorPan()
    if type(GetCursorPosition) ~= "function" or not self.editorPreviewStage then return end
    local cursorX, cursorY = GetCursorPosition()
    self.editorPan = { cursorX = cursorX, cursorY = cursorY,
        x = self.editorPreviewPanX or 0, y = self.editorPreviewPanY or 0 }
    self.editorCanvas:SetScript("OnUpdate", function()
        local pan = self.editorPan
        local x, y = GetCursorPosition()
        local scale = self.editorPreviewStage:GetEffectiveScale()
        if not pan or type(x) ~= "number" or not scale or scale <= 0 then return end
        self.editorPreviewFit = false
        self:SetEditorPreviewPan(pan.x + (x - pan.cursorX) / scale, pan.y + (y - pan.cursorY) / scale)
    end)
end

function Options:StopEditorPan()
    self.editorPan = nil
    if self.editorCanvas then self.editorCanvas:SetScript("OnUpdate", nil) end
end

-- Snapping lines up an edge or the centre of the dragged component with the plate's centre
-- and edges, the plate's text and bar rows, and every other shown component's edges and
-- centre.
local SNAP_DISTANCE = 6

-- The lines key snaps to and its half size: { x = lines, y = lines, hw, hh }. The other parts
-- stay put while one is dragged, so a drag collects them once.
function Options:EditorSnapLines(key)
    local profile = type(PS.GetPlateProfileSettings) == "function"
        and PS.GetPlateProfileSettings(self:EditorTarget()) or PS.GetSettings()
    local plate = ((profile and profile.width or 112) * (profile and profile.scale or 1)) / 2
    local linesX, linesY = { 0, -plate, plate }, { 0, 16, -13 }
    for other in pairs(self.editorComponents or {}) do
        local ox, oy, ohw, ohh
        if other ~= key then ox, oy, ohw, ohh = self:EditorComponentBounds(other) end
        if ox then
            linesX[#linesX + 1], linesX[#linesX + 2], linesX[#linesX + 3] = ox - ohw, ox, ox + ohw
            linesY[#linesY + 1], linesY[#linesY + 2], linesY[#linesY + 3] = oy - ohh, oy, oy + ohh
        end
    end
    local _, _, hw, hh = self:EditorComponentBounds(key)
    local component = self.editorComponents and self.editorComponents[key]
    hw = hw or (component and component.GetWidth and component:GetWidth() / 2) or 0
    hh = hh or (component and component.GetHeight and component:GetHeight() / 2) or 0
    return { x = linesX, y = linesY, hw = hw, hh = hh }
end

-- centre moved onto the nearest line within reach of its centre or either edge (tried in that
-- order), and the line (nil when none is in reach).
local function Nearest(centre, half, lines)
    local best, line
    for _, target in ipairs(lines) do
        for side = 0, 2 do
            local shift = target - (centre + (side == 0 and 0 or side == 1 and -half or half))
            if math.abs(shift) <= SNAP_DISTANCE and (not best or math.abs(shift) < math.abs(best)) then
                best, line = shift, target
            end
        end
    end
    return centre + (best or 0), line
end

-- The snapped centre for key at (x, y) and the lines it snapped to (nil when free on an axis).
-- lines: EditorSnapLines(key), when the caller has them.
function Options:SnapEditorPosition(key, x, y, lines)
    if not self.editorSnap then return x, y end
    lines = lines or self:EditorSnapLines(key)
    local lineX, lineY
    x, lineX = Nearest(x, lines.hw, lines.x)
    y, lineY = Nearest(y, lines.hh, lines.y)
    return x, y, lineX, lineY
end

function Options:SetEditorComponentPosition(key, x, y, snap)
    if not self:IsEditorComponentRelevant(key) or editorDefinitions[key].movable == false then return false end
    if self:IsEditorBlizzardNames() or self:IsEditorPlacedByStyle(key) or self:IsEditorPlayersLocked() then return false end
    x, y = tonumber(x), tonumber(y)
    if not x or not y or x ~= x or y ~= y then return false end
    if snap then
        local cx, cy = self:EditorVisualCentre(key, x, y)
        cx, cy = self:SnapEditorPosition(key, cx, cy)
        x, y = self:EditorStoredOffset(key, cx, cy)
    end
    x = Schema.Bounded(Schema.layoutRanges.x, x)
    y = Schema.Bounded(Schema.layoutRanges.y, y)
    if PS.SetComponentPosition(key, x, y, self:EditorTarget(), self:CurrentEditorVariant()) == false then return false end
    self:ReloadEditorLayoutCopy()
    -- The part and everything laid out from it: its children, a stack's next parts, pinned parts.
    self:RefreshEditorLayout()
    self:RefreshEditorInspectorContext()
    return true
end

-- light (a slider step): only the preview's layout follows; letting go refreshes the inspector.
function Options:SetEditorComponentScale(key, scale, light)
    if not self:IsEditorComponentRelevant(key) or self:IsEditorBlizzardNames() then return false end
    scale = tonumber(scale)
    if not scale or scale ~= scale then return false end
    scale = Schema.ComponentScale(scale)
    if not PS.SetComponentScale(key, scale, self:EditorTarget(), self:CurrentEditorVariant()) then return false end
    self:ReloadEditorLayoutCopy()
    self:RefreshEditorLayout()
    if not light then self:RefreshEditorInspectorContext() end
    return true
end

-- Studio's preview sizes for Settings' drawn positions (stacks, pinned parts).
function Options:SupplyEditorMeasure()
    self.editorMeasureFunction = self.editorMeasureFunction or function(key) return self:EditorMeasure(key) end
    if PS.SetLayoutMeasure then PS.SetLayoutMeasure(self.editorMeasureFunction) end
end

-- Placement: Free (edge nil) keeps the part where it is drawn (with the preview's sizes);
-- pinned to the parent part's edge, it snaps to that edge (Settings' SetComponentAttach), and
-- its X and Y are then an offset from that spot.
function Options:SetEditorAttach(key, edge)
    self:SupplyEditorMeasure()
    if not PS.SetComponentAttach(key, edge, self:EditorTarget(), self:CurrentEditorVariant()) then return false end
    self:ReloadEditorLayout()
    self:UpdateEditorSelectionHandles()
    return true
end

-- Placement: the part's parent (its anchor), keeping it where it is drawn.
function Options:SetEditorAnchor(key, parentKey)
    if parentKey == "" then parentKey = nil end
    return self:MoveEditorNode(key, parentKey, nil)
end

function Options:NudgeEditorComponent(dx, dy)
    local key = self.selectedComponent
    local position = key and self.editorLayout and self.editorLayout[key]
    if not position then return false end
    local step = type(IsShiftKeyDown) == "function" and IsShiftKeyDown() and 10 or 1
    return self:SetEditorComponentPosition(key, position.x + dx * step, position.y + dy * step, false)
end

function Options:CaptureEditorComponent(key)
    local component = self.editorComponents and self.editorComponents[key]
    local canvas = self.editorPreviewStage or self.editorCanvas
    if not component or not canvas or not component.GetCenter or not canvas.GetCenter then return end
    local componentX, componentY = component:GetCenter()
    local canvasX, canvasY = canvas:GetCenter()
    if not componentX or not componentY or not canvasX or not canvasY then return end
    -- GetCenter is in each frame's own scale: the part's (its drawn scale on the stage) and the
    -- stage's. The difference, in stage units, is the drawn centre, stored in the tree.
    local scale = self:EditorDrawnScale(key)
    local x, y = self:EditorStoredOffset(key, componentX * scale - canvasX, componentY * scale - canvasY)
    self:SetEditorComponentPosition(key, x, y, true)
end

function Options:UpdateEditorDrag()
    local drag = self.editorDrag
    if not drag or type(GetCursorPosition) ~= "function" then return end
    local cursorX, cursorY = GetCursorPosition()
    if type(cursorX) ~= "number" or type(cursorY) ~= "number" then return end
    local stage = self.editorPreviewStage or self.editorCanvas
    local scale = stage and stage.GetEffectiveScale and stage:GetEffectiveScale()
        or self.editorPreviewZoom or 1
    if type(scale) ~= "number" or scale <= 0 then scale = 1 end
    -- Drags work on the drawn stage, so the part (or group) moves exactly with the pointer.
    local x = drag.startX + (cursorX - drag.cursorX) / scale
    local y = drag.startY + (cursorY - drag.cursorY) / scale
    if drag.group then
        local localX, localY = self:EditorStoredOffset(drag.group, x, y)
        localX, localY = math.floor(localX + 0.5), math.floor(localY + 0.5)
        if localX == drag.x and localY == drag.y then return end
        drag.x, drag.y = localX, localY
        -- The copy's group moves in place, so the drawn places are worked out again; with the
        -- group selected, the layout refresh also moves its handles.
        local group = self.editorLayout[drag.group]
        group.x, group.y = localX, localY
        self:InvalidateEditorTransforms()
        self:RefreshEditorLayout()
        return
    end
    local lineX, lineY
    -- Holding Shift moves freely for as long as it is held.
    local free = type(IsShiftKeyDown) == "function" and IsShiftKeyDown()
    if self.editorSnap and not free then
        drag.snapLines = drag.snapLines or self:EditorSnapLines(drag.key)
        x, y, lineX, lineY = self:SnapEditorPosition(drag.key, x, y, drag.snapLines)
    end
    -- Unrounded while dragging; the drop commits a rounded position.
    x = math.max(Schema.layoutRanges.x[1], math.min(Schema.layoutRanges.x[2], x))
    y = math.max(Schema.layoutRanges.y[1], math.min(Schema.layoutRanges.y[2], y))
    drag.x, drag.y = x, y
    -- The selection handles are anchored to the part, so they follow it.
    drag.component:ClearAllPoints()
    -- The part's own offsets are in its drawn units.
    drag.component:SetPoint("CENTER", stage, "CENTER", x / drag.partScale, y / drag.partScale)
    if self.editorCoordinateX and self.editorCoordinateY then
        local storedX, storedY = self:EditorStoredOffset(drag.key, x, y)
        storedX, storedY = math.floor(storedX + 0.5), math.floor(storedY + 0.5)
        if storedX ~= drag.shownX or storedY ~= drag.shownY then
            drag.shownX, drag.shownY = storedX, storedY
            self.editorCoordinateX:SetText(tostring(storedX))
            self.editorCoordinateY:SetText(tostring(storedY))
        end
    end
    -- The guides cross the grid's whole area (stage units: the stage is scaled by the zoom).
    local area, zoom = self.editorGrid and self.editorGrid.area, self.editorPreviewZoom or 1
    local spans = area and area.left ~= nil
    local midX = spans and ((area.left + area.right) / 2 / zoom - (self.editorPreviewPanX or 0)) or 0
    local midY = spans and ((area.top + area.bottom) / 2 / zoom - (self.editorPreviewPanY or 0)) or 0
    -- In whole physical pixels (one, two with high contrast or colour-blind), on pixel boundaries.
    local access = self:StudioAccess()
    local pixels = (access.highContrast or access.colourBlind) and 2 or 1
    if self.editorSnapGuideX then
        local at, thickness = self:EditorPixelLine(stage, lineX or x, pixels, true)
        self.editorSnapGuideX:SetShown(lineX ~= nil)
        self.editorSnapGuideX:ClearAllPoints()
        self.editorSnapGuideX:SetPoint("CENTER", stage, "CENTER", at, midY)
        self.editorSnapGuideX:SetWidth(thickness)
        if spans then self.editorSnapGuideX:SetHeight(math.max(1, area.top - area.bottom) / zoom) end
    end
    if self.editorSnapGuideY then
        local at, thickness = self:EditorPixelLine(stage, lineY or y, pixels, false)
        self.editorSnapGuideY:SetShown(lineY ~= nil)
        self.editorSnapGuideY:ClearAllPoints()
        self.editorSnapGuideY:SetPoint("CENTER", stage, "CENTER", midX, at)
        self.editorSnapGuideY:SetHeight(thickness)
        if spans then self.editorSnapGuideY:SetWidth(math.max(1, area.right - area.left) / zoom) end
    end
end

-- While a component is dragged, every other shown component shows its box to line up with.
function Options:ShowEditorComponentOutlines(shown)
    for key, component in pairs(self.editorComponents or {}) do
        if key ~= self.selectedComponent and component.SetBackdropBorderColor and key ~= "quest" then
            component:SetBackdropBorderColor(0.85, 0.75, 0.5, shown and self:IsEditorPartDrawn(key) and 0.55 or 0)
        end
    end
end

function Options:StartEditorDrag(key, component)
    if editorDefinitions[key].movable == false then return end
    if self:IsEditorBlizzardNames() or self:IsEditorPlacedByStyle(key) or self:IsEditorPlayersLocked() then
        if self.selectedComponent ~= key then self:SelectEditorComponent(key) end
        return
    end
    -- With a custom group selected, dragging one of its members moves the whole group.
    local groupKey = self.editorSelectedGroup
    local member = groupKey and self:IsEditorUnder(key, groupKey)
    if member and type(GetCursorPosition) == "function" then
        local cursorX, cursorY = GetCursorPosition()
        local group = self.editorLayout[groupKey]
        local startX, startY = self:EditorVisualCentre(groupKey, group.x, group.y)
        self.editorDrag = { key = key, group = groupKey, component = component, cursorX = cursorX, cursorY = cursorY,
            startX = startX, startY = startY, x = group.x, y = group.y }
        component:SetScript("OnUpdate", function() self:UpdateEditorDrag() end)
        return
    end
    if self.selectedComponent ~= key then self:SelectEditorComponent(key) end
    if type(GetCursorPosition) ~= "function" then component:StartMoving() return end
    local cursorX, cursorY = GetCursorPosition()
    local position = self.editorLayout and self.editorLayout[key]
    if not position or type(cursorX) ~= "number" or type(cursorY) ~= "number" then return end
    local startX, startY = self:EditorDrawnCentre(key)
    self.editorDrag = { key = key, component = component, cursorX = cursorX, cursorY = cursorY,
        startX = startX, startY = startY, x = startX, y = startY, partScale = self:EditorDrawnScale(key) }
    component:SetScript("OnUpdate", function() self:UpdateEditorDrag() end)
    self:ShowEditorComponentOutlines(true)
end

function Options:StopEditorDrag(key, component)
    if editorDefinitions[key].movable == false then return end
    if (self:IsEditorBlizzardNames() or self:IsEditorPlacedByStyle(key)) and not self.editorDrag then return end
    if self.editorDrag and self.editorDrag.key == key then self:UpdateEditorDrag() end
    component:SetScript("OnUpdate", nil)
    if self.editorSnapGuideX then self.editorSnapGuideX:Hide() end
    if self.editorSnapGuideY then self.editorSnapGuideY:Hide() end
    self:ShowEditorComponentOutlines(false)
    local drag = self.editorDrag
    self.editorDrag = nil
    if drag and drag.group then
        self:SetEditorGroupOffset(drag.group, drag.x, drag.y)
        return
    end
    if drag and drag.key == key then
        -- Put somewhere by hand, a stacked part (other than the stack's first) leaves the stack.
        if self:IsEditorStacked(key) and not self:IsEditorStackFirst(key) then
            PS.SetComponentFree(key, true, self:EditorTarget(), self:CurrentEditorVariant())
            self:ReloadEditorLayoutCopy()
        end
        local x, y = self:EditorStoredOffset(key, drag.x, drag.y)
        self:SetEditorComponentPosition(key, x, y, false)
    else
        component:StopMovingOrSizing()
        self:CaptureEditorComponent(key)
    end
end

-- How many pins key's anchor chain has above it (0: placed from the stage); nil when the chain
-- leads back to key or runs deeper than a layout can nest.
function Options:EditorPinDepth(key)
    local depth, node, layout = 0, key, self:EditorDrawnLayout()
    for _ = 1, Schema.MAX_DEPTH + 1 do
        local position = layout[node]
        local edge = position and position.attach and Schema.ATTACH_EDGES[position.attach]
        local target = edge and self:EditorPinTarget(node)
        if not (target and self.editorComponents and self.editorComponents[target]) then return depth end
        if target == key then return nil end
        depth, node = depth + 1, target
    end
    return nil
end

-- Text kept inside the part it is stuck in (Schema's TextStop), as on the plates. Nothing in the preview is protected,
-- so it measures: the room from where a text starts to where it stops (both ends for a centred one), TEXT_STOP_GAP
-- short, caps its text's width (cut short with "...") while the text is longer; 0 lets it run whole.
-- self.editorStops: key -> { stop, grows, room } for each text kept in now (the guide and the Inspector's note read
-- it). Returns whether a cap changed (a text's insets, so where what is pinned to it meets it, change with it).
local STOP_JUSTIFY = { right = "LEFT", left = "RIGHT", both = "CENTER" }
local function StopRoom(component, text, holder, target, bar, grows)
    local own, theirs = component:GetEffectiveScale(), holder:GetEffectiveScale()
    if grows == "both" then
        local left, right, centre = target:GetLeft(), target:GetRight(), text.GetCenter and text:GetCenter()
        if type(left) ~= "number" or type(right) ~= "number" or type(centre) ~= "number" then return nil end
        centre = centre * own
        return 2 * (math.min(centre - left * theirs, right * theirs - centre) / own - Schema.TEXT_STOP_GAP)
    end
    local forward = grows == "right"
    local start = forward and text:GetLeft() or text:GetRight()
    local edge = (forward == bar) and target:GetRight() or target:GetLeft()
    if type(start) ~= "number" or type(edge) ~= "number" then return nil end
    return (edge * theirs - start * own) / own * (forward and 1 or -1) - Schema.TEXT_STOP_GAP
end

function Options:StopEditorTexts()
    local components = self.editorComponents
    if not components then return false end
    local layout, profile = self:EditorDrawnLayout(), self:EditorProfileSettings()
    local stops = self.editorStops or {}
    self.editorStops = stops
    for key in pairs(stops) do stops[key] = nil end
    local changed = false
    for key, component in pairs(components) do
        local text = component.previewText
        if text and text.SetWidth and text.GetLeft and component.GetEffectiveScale and self:EditorTextSize(key) then
            local stop, grows = Schema.TextStop(layout, key, profile, self.editorAbsentFunction)
            local holder = stop and components[stop]
            local cap = 0
            if holder and holder.GetEffectiveScale then
                local bar = stop == layout[key].parent
                local room = StopRoom(component, text, holder, not bar and holder.previewText or holder, bar, grows)
                if room then
                    stops[key] = { stop = stop, grows = grows, room = math.max(1, room) }
                    if text.plateSmithStop then text:SetWidth(0) end
                    local full = text:GetStringWidth() or 0
                    if full > room then cap = math.max(1, math.floor(room)) end
                end
            end
            if text.SetJustifyH then text:SetJustifyH(stops[key] and STOP_JUSTIFY[grows] or "CENTER") end
            if cap == (text.plateSmithStop or 0) then
                if text.plateSmithStop then text:SetWidth(cap) end
            else
                text:SetWidth(cap)
                if cap > 0 and text.SetWordWrap then text:SetWordWrap(false) end
                text.plateSmithStop = cap > 0 and cap or nil
                changed = true
            end
        end
    end
    return changed
end

-- What the Inspector says under Stick to for a text kept inside its part: the part, the way it grows and what it
-- stops at ("Stays inside Health bar · grows → · stops at Value 4"); for a text stuck to an edge but not kept in (it
-- sits outside the part), nothing. nil when key is no such text.
function Options:EditorStopNote(key)
    local stop = key and self.editorStops and self.editorStops[key]
    local position = stop and self.editorLayout and self.editorLayout[key]
    if not position then return nil end
    local parent = self:EditorNodeLabel(position.parent)
    if stop.grows == "both" then
        return string.format(L["Stays inside %s, centred. Free lets it run past."], parent)
    end
    local arrow = stop.grows == "right" and L["grows right"] or L["grows left"]
    if stop.stop == position.parent then
        return string.format(L["Stays inside %s: %s, cut short at its end. Free lets it run past."], parent, arrow)
    end
    return string.format(L["Stays inside %s: %s, cut short before %s. Free lets it run past."], parent, arrow,
        self:EditorNodeLabel(stop.stop))
end

-- The selected text's room on the preview (self.editorStops): a dashed line under it from where it starts to where it
-- stops, a tick at each stop and an arrow the way it grows, in the selection's gold. Hidden for anything else.
local GUIDE_COLOUR = { 1, 0.80, 0.16, 0.9 }
function Options:UpdateEditorStopGuide()
    local key = self.selectedComponent
    local stop = key and self.editorStops and self.editorStops[key]
    local component = stop and self.editorComponents and self.editorComponents[key]
    local text = component and component.previewText
    local guide = self.editorStopGuide
    if not text then
        if guide then guide:Hide() end
        return
    end
    if not guide then
        guide = CreateFrame("Frame", nil, component)
        if guide.EnableMouse then guide:EnableMouse(false) end
        guide.line = guide:CreateTexture(nil, "OVERLAY")
        guide.line:SetTexture(GHOST.h, "REPEAT", "REPEAT")
        guide.ticks = { guide:CreateTexture(nil, "OVERLAY"), guide:CreateTexture(nil, "OVERLAY") }
        guide.arrow = guide:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        for _, tick in ipairs(guide.ticks) do tick:SetColorTexture(GUIDE_COLOUR[1], GUIDE_COLOUR[2], GUIDE_COLOUR[3], 1) end
        guide.line:SetVertexColor(GUIDE_COLOUR[1], GUIDE_COLOUR[2], GUIDE_COLOUR[3], 1)
        guide.arrow:SetTextColor(GUIDE_COLOUR[1], GUIDE_COLOUR[2], GUIDE_COLOUR[3])
        self.editorStopGuide = guide
    end
    guide:SetParent(component)
    guide:SetAlpha(GUIDE_COLOUR[4])
    if guide.SetFrameLevel and component.GetFrameLevel then guide:SetFrameLevel(component:GetFrameLevel() + 2) end
    local room, grows = stop.room, stop.grows
    local point = grows == "right" and "LEFT" or grows == "left" and "RIGHT" or ""
    guide:ClearAllPoints()
    guide:SetPoint("TOP" .. point, text, "BOTTOM" .. point, 0, -2)
    guide:SetSize(room, 7)
    guide.line:ClearAllPoints()
    guide.line:SetPoint("LEFT", guide, "LEFT", 0, 0)
    guide.line:SetSize(room, 1)
    guide.line:SetTexCoord(0, room / GHOST.period, 0, 1)
    local ticks = guide.ticks
    ticks[1]:ClearAllPoints()
    ticks[1]:SetSize(1, 7)
    ticks[2]:ClearAllPoints()
    ticks[2]:SetSize(1, 7)
    guide.arrow:ClearAllPoints()
    if grows == "both" then
        ticks[1]:SetPoint("LEFT", guide, "LEFT", 0, 0)
        ticks[2]:SetPoint("RIGHT", guide, "RIGHT", 0, 0)
        ticks[2]:Show()
        guide.arrow:SetText("< >")
        guide.arrow:SetPoint("CENTER", guide, "CENTER", 0, 0)
    else
        local far = grows == "right" and "RIGHT" or "LEFT"
        ticks[1]:SetPoint(far, guide, far, 0, 0)
        ticks[2]:Hide()
        guide.arrow:SetText(grows == "right" and ">" or "<")
        guide.arrow:SetPoint(far, guide, far, grows == "right" and -3 or 3, 0)
    end
    ticks[1]:Show()
    guide:Show()
end

-- Every component is let go first, then placed parents first: a part is only ever anchored to one
-- already placed for this layout, never to one still anchored to it from the last layout (a
-- profile or plate type that pins them the other way round), which the client refuses.
local layoutScratch, depthScratch = {}, {}
function Options:RefreshEditorLayout()
    if not self.editorCanvas then return end
    local components = self.editorComponents or {}
    local order = layoutScratch
    for index = #order, 1, -1 do order[index] = nil end
    for index, key in ipairs(editorOrder) do
        local component = components[key]
        if component then
            component:ClearAllPoints()
            order[#order + 1] = key
            depthScratch[key] = (self:EditorPinDepth(key) or 0) * 1000 + index
        end
    end
    table.sort(order, function(left, right) return depthScratch[left] < depthScratch[right] end)
    for _, key in ipairs(order) do self:PositionEditorComponent(key) end
    -- A text cut short where it stops (StopEditorTexts) is placed again, and what is pinned to it with it.
    if self:StopEditorTexts() then
        for _, key in ipairs(order) do self:PositionEditorComponent(key) end
    end
    self:PlaceEditorBackdrop()
    self:UpdateEditorStopGuide()
    -- A selected group's box is measured from its members, so it follows every change.
    if self.editorSelectedGroup and not self.selectedComponent then self:UpdateEditorSelectionHandles() end
end

function Options:ResetEditorLayout()
    local defaults = type(PS.GetDefaultLayout) == "function"
        and PS.GetDefaultLayout(self:EditorTarget(), self:CurrentEditorVariant()) or editorDefaults
    self:ApplyEditorLayout(defaults)
    self:SelectEditorComponent((self:CurrentEditorVariant() == "names" or self:IsEditorObject()
        or self:CurrentEditorVariant() == "dungeon") and "name" or "health")
end

Options.studioModel = {
    editorProfiles = editorProfiles,
    modeChoices = modeChoices,
    friendlyChoices = friendlyChoices,
    friendlyPvpChoices = friendlyPvpChoices, friendlyPvpPlaceChoices = friendlyPvpPlaceChoices,
    classificationStyleChoices = classificationStyleChoices,
    classificationIconSizeChoices = classificationIconSizeChoices,
    targetHighlightChoices = targetHighlightChoices,
    targetGlowColourChoices = targetGlowColourChoices,
    -- The edge's colour (targetEdgeColourMode): Gold, as it always was, then the glow's own choices.
    targetEdgeColourChoices = { { value = "gold", label = L["Gold"], help = L["The edge's own gold, as always."] },
        targetGlowColourChoices[1], targetGlowColourChoices[2], targetGlowColourChoices[3], targetGlowColourChoices[4] },
    targetGlowWrapChoices = targetGlowWrapChoices,
    targetGlowPartChoices = targetGlowPartChoices,
    namesOnlyCastTextChoices = namesOnlyCastTextChoices,
    auraSourceChoices = auraSourceChoices,
    AddLabel = AddLabel,
    WidgetName = WidgetName,
}

Options.settingsPanelModel = {
    WidgetName = WidgetName,
    CopyEditorLayout = CopyEditorLayout,
}

-- Everything from the settings: the layout copy, every control, the preview (which lays the
-- parts out) and Studio's look. light: a value changed, so the look (ApplyEditorTheme, a pass
-- over all of Studio's art) is left as it is; Studio opening, accessibility and the preview's
-- plain background take the full refresh. Measured as the studio.refresh action (/ps diagnose's
-- performance.memory).
function Options:Refresh(light)
    local Performance = PS.Performance
    if Performance and Performance.RunAction then
        return Performance.RunAction(Performance.ACTIONS.refresh, self._RefreshNow, self, light)
    end
    return self:_RefreshNow(light)
end

function Options:_RefreshNow(light)
    local settings = PS.GetSettings()
    if not settings then return end
    -- How many refreshes ran (one action asks once: SaveBar's Revert, perf_smoke's counts).
    self.refreshes = (self.refreshes or 0) + 1
    if self.CheckEditorDesign then self:CheckEditorDesign(settings) end
    if type(PS.GetLayout) == "function" then self:ReloadEditorLayoutCopy() end
    if self.RefreshEditorDesignRow then self:RefreshEditorDesignRow(settings) end
    -- One failing control must not leave the guard set, or every slider would
    -- silently stop saving until /reload.
    self.refreshing = true
    local failure
    -- Controls out of sight (another Settings page, another part's rows) wait until they show
    -- (Inspector's IsEditorControlAway).
    local away = self.IsEditorControlAway
    for _, control in ipairs(self.controls) do
        if away and (control.studioPage or control.studioContext or control.settingsPage) and away(self, control) then
            -- A page of Blizzard's Settings refreshes all when it shows: only Studio's wait as stale.
            if not control.settingsPage then
                control.studioStale = true
                self.editorStaleControls = true
            end
        else
            control.studioStale = nil
            local ok, message = pcall(control.Refresh, control, settings)
            if not ok and not failure then failure = message end
        end
    end
    self.refreshing = false
    if failure then PS.Chat.ReportError("options refresh", failure) end
    -- Players and Friendly NPCs › Dungeons & raids switch between Blizzard's name and the overlay's parts with a
    -- setting (the overlay test, a Revert or an import), not only with the plate type.
    local native = self:IsEditorBlizzardNames(settings)
    if self.editorComponents and self.editorBlizzardNamesShown ~= nil and native ~= self.editorBlizzardNamesShown then
        self:RebuildEditorPlateView()
    else
        self.editorBlizzardNamesShown = native
        self:RefreshEditorAppearance(settings)
    end
    if not light then self:ApplyEditorTheme() end
end

-- The open plate type's view changed under it: the tree, preview and inspector start again as a
-- plate-type switch does (the name selected, the preview fitted), without leaving Settings.
function Options:RebuildEditorPlateView()
    self.editorBlizzardNamesShown = self:IsEditorBlizzardNames()
    self.editorSelectedGroup, self.editorInspectingPlate = nil, false
    self.editorPreviewFit = true
    self:ReloadEditorLayoutCopy()
    self:RefreshEditorAppearance(PS.GetSettings())
    self:SelectEditorComponent("name")
    if self.LayoutEditorSettingsPanels then self:LayoutEditorSettingsPanels() end
end

-- What a dragged slider changes, and nothing else: the preview's look, layout and outline (as
-- the resize handles do). The tree, the controls and the inspector refresh when it is let go.
function Options:RefreshEditorPreview()
    local settings = PS.GetSettings()
    if not settings or not self.editor then return end
    if type(PS.GetLayout) == "function" then self:ReloadEditorLayoutCopy() end
    self:RefreshEditorAppearance(settings, true)
    self:UpdateEditorSelectionHandles()
end

-- A dragged slider can step several times a frame: each step is written at once, the preview
-- follows once on the next frame. Without a timer it follows at once.
function Options:QueueRefresh()
    if not (C_Timer and C_Timer.After) then return self:RefreshEditorPreview() end
    if self.refreshQueued then return end
    self.refreshQueued = true
    C_Timer.After(0, function()
        self.refreshQueued = false
        self:RefreshEditorPreview()
    end)
end

-- Register display changes at addon load rather than when the editor is opened;
-- Forever may protect new event subscriptions after the UI has entered combat.
local editorDisplayEventFrame = CreateFrame("Frame")
PS._RegisterEvent(editorDisplayEventFrame, "DISPLAY_SIZE_CHANGED", "platesmith.blueprint-editor")
editorDisplayEventFrame:SetScript("OnEvent", function()
    Options:FitVisualEditorToScreen()
end)
