-- Hand-curated (no generator): each release's highlights for players, shown once by the What's new window on the first
-- login after PlateSmith updates (Studio/WhatsNew.lua). Keyed by the release ("1.4.0", never a build's "+stamp"): a
-- subtitle (optional) and its sections, each a heading and its items (one short line each, at most 80 characters), in Studio's
-- names for things. A release without an entry shows no window.
--
-- Source: the release's New and Changed sections in CHANGELOG.md, shortened by hand.
local _, PS = ...
local L = PS.L

PS.ReleaseNotes = {
    ["1.4.4"] = {
        sections = {
            {
                title = L["Fixed"],
                items = {
                    L["Friendly names turned off in a dungeon stay off in the next one."],
                },
            },
        },
    },
    ["1.4.3"] = {
        sections = {
            {
                title = L["New"],
                items = {
                    L["Threat windows: a Layer, so bags and the map open over them."],
                    L["Threat %: pick how it reads on a mob you hold (Studio › Threat)."],
                    L["Interrupted casts say who interrupted them (Studio › Cast bar)."],
                    L["Total RP 3 names on plates when TRP3 is installed (Studio › Name)."],
                },
            },
            {
                title = L["Changed"],
                items = {
                    L["Threat windows start on Medium; pick Top for the old placement."],
                    L["Tanking: % shows how far ahead you are, not a flat 100%."],
                    L["Losing threat warns once someone has 80% of yours."],
                    L["Unfriendly mobs are orange, between hostile red and neutral yellow."],
                },
            },
            {
                title = L["Fixed"],
                items = {
                    L["Cultivate in instances: says ready? and marks a refused node."],
                    L["Dead players' plates show 0 health, not their ghost's."],
                    L["NPCs no longer take class colours: friendly green, neutral yellow."],
                    L["Text stuck inside a bar stays inside it, cut short with \"...\"."],
                    L["Blizzard look: Friendly NPCs match the tooltip (orange when unfriendly)."],
                    L["Blizzard look: the level is coloured by difficulty, as Blizzard's."],
                    L["Friendly players' names no longer turn green by mistake."],
                    L["Off-tank colour shows in dungeons and raids too, not red."],
                    L["No red flash on a mob you hold when it casts at someone else."],
                    L["Updating to a look's latest keeps your own changes."],
                },
            },
        },
    },
    ["1.4.2"] = {
        sections = {
            {
                title = L["New"],
                items = {
                    L["Pets get a look of their own: Type › Pets, beside Totems."],
                    L["Threat windows: a bar-chart button opens the threat breakdown."],
                    L["Right-click a threat row: the breakdown, following that player."],
                    L["Group replay: your casts on the graph, and everyone's damage."],
                    L["Packs pulled under 5 seconds apart join into one pull."],
                },
            },
            {
                title = L["Changed"],
                items = {
                    L["Threat breakdown keeps your pulls after a reload; Keep holds one."],
                    L["Pulls are named by the enemy you targeted, or by the zone."],
                },
            },
            {
                title = L["Fixed"],
                items = {
                    L["Level colours grey only mobs that give no XP."],
                    L["Threat breakdown counts Lacerate at x3."],
                    L["Cultivate says when a herb is above your level."],
                },
            },
        },
    },
    ["1.4.1"] = {
        sections = {
            {
                title = L["New"],
                items = {
                    L["Class icon for players: Studio › + Add › Icons › Class icon."],
                    L["Threat breakdown: Group replay tab, the group's threat through a pull."],
                },
            },
            {
                title = L["Changed"],
                items = {
                    L["Threat breakdown lists your last ten pulls; click one to view it."],
                    L["Threat breakdown shows a bar per ability, with the working on hover."],
                    L["Group replay lists each aggro change; click one to jump to it."],
                    L["Threat breakdown counts Cat Form threat (x0.71)."],
                },
            },
            {
                title = L["Fixed"],
                items = {
                    L["Enemy cast bars show the time left in combat."],
                    L["Objects that appear in combat show their name once the fight ends."],
                    L["What's new no longer blocks clicks to the game."],
                    L["Target spotlight reaches the name when the game hides it."],
                },
            },
        },
    },
    ["1.4.0"] = {
        subtitle = L["Here is what this update brings. Everything below is in Blueprint Studio."],
        sections = {
            {
                title = L["On your plates"],
                items = {
                    L["Incoming heals and absorbs on health bars."],
                    L["Totems with a look of their own: Type › Totems, even just an icon."],
                    L["Images on any plate: PlateSmith's pictures, game atlases or your own."],
                    L["Your target's edge by class, reaction, threat or a colour you pick."],
                    L["Corpse plates for looting."],
                    L["Range, Behind you and Decoration sets in + Add."],
                },
            },
            {
                title = L["In Studio"],
                items = {
                    L["Search that goes straight to the setting you typed."],
                    L["A tidier Settings list, with Profiles, Hidden auras and My media."],
                    L["Hidden auras: hide Resurrection Sickness and the like."],
                    L["Friendly players for everyone, your group, or group and guild."],
                    L["+ Word in rules, and Range and Creature test values."],
                    L["A minimap button: left-click Studio, right-click Settings."],
                },
            },
            {
                title = L["When something looks wrong"],
                items = {
                    L["Threat breakdown: your own threat on each pull."],
                    L["/ps diagnose › Activity: what changed a setting, and which addon."],
                    L["Clicks pass through the empty edges round Studio."],
                },
            },
        },
    },
}
