-- Total RP 3's roleplay names on PlateSmith's plates (the roleplayNames setting, 1.4.3; asked for on CurseForge,
-- 2026-11-26). TRP3's own nameplate module works out each unit's name and colour by its own settings (which units, in
-- combat or instances, out of character) and hands them to whoever registers for its OnNamePlateDataUpdated callback,
-- as it does for Plater and Platynator; registering is what turns that module on. PlateSmith keeps a copy per unit
-- token (TRP3 reuses its table) and draws the name (Lifecycle's UpdateIdentity), in TRP3's colour where TRP3 colours
-- names. Without TRP3, or with the setting off, nothing is registered and nothing changes. TRP3's "hide this plate"
-- is not followed: PlateSmith's own rules decide what shows.
local _, PS = ...
local Secret = assert(PS.Secret, "PlateSmith Secret missing")

local Roleplay = {}
PS.Roleplay = Roleplay

local EVENT = "OnNamePlateDataUpdated"
-- names: unit token -> { name, r, g, b } (r nil: TRP3 does not colour it). owner: the object TRP3 calls back.
local names, owner, registered = {}, {}, false
-- Lifecycle's: draws the identity of unit's plate again (set once it loads).
Roleplay.onChange = nil

local function Changed(unit)
    if Roleplay.onChange then Roleplay.onChange(unit) end
end

function owner:OnNamePlateDataUpdated(_, _, unit, info)
    if not Secret.String(unit) then return end
    local name = type(info) == "table" and Secret.String(info.nameUncropped) or nil
    local record = names[unit]
    if name then
        record = record or {}
        record.name, record.r, record.g, record.b = name, nil, nil, nil
        local colour = info.shouldColorName and info.color
        if type(colour) == "table" and type(colour.GetRGB) == "function" then
            local ok, r, g, b = pcall(colour.GetRGB, colour)
            if ok and Secret.Number(r) and Secret.Number(g) and Secret.Number(b) then record.r, record.g, record.b = r, g, b end
        end
        names[unit] = record
    elseif record then
        names[unit] = nil
    else
        return
    end
    Changed(unit)
end

-- The roleplay name for unit's plate ({ name, r, g, b }), or nil.
function Roleplay.For(unit)
    return registered and Secret.String(unit) and names[unit] or nil
end

-- A plate gone: its token's name goes with it (the next unit on the token is TRP3's to name).
function Roleplay.Forget(unit)
    if Secret.String(unit) then names[unit] = nil end
end

-- Whether TRP3's nameplate module is there to register with.
function Roleplay.Available()
    local plates = rawget(_G, "TRP3_NamePlates")
    return type(plates) == "table" and type(plates.RegisterCallback) == "function"
end

-- The setting, applied: registered with TRP3 while on and it is installed; off, unregistered and every name dropped
-- (each plate drawn again with its own).
function Roleplay.Apply(on)
    local plates = rawget(_G, "TRP3_NamePlates")
    if on and not registered and Roleplay.Available() then
        registered = pcall(plates.RegisterCallback, owner, EVENT) == true
    elseif not on and registered then
        registered = false
        if type(plates) == "table" and type(plates.UnregisterCallback) == "function" then
            pcall(plates.UnregisterCallback, owner, EVENT)
        end
        local units = {}
        for unit in pairs(names) do units[#units + 1] = unit end
        for _, unit in ipairs(units) do
            names[unit] = nil
            Changed(unit)
        end
    end
    return registered
end

-- For tests.
Roleplay._owner = owner
function Roleplay._Reset()
    registered = false
    for unit in pairs(names) do names[unit] = nil end
end
