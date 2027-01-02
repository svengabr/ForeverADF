-- aDF: debuff frame for WoW: Forever.
-- A from-scratch port of the Turtle WoW addon aDF (Atreyyo, Zebouski, Autignem).
--
-- Core: saved variables, the list of debuffs, which unit the frame describes, events and the slash command.
--
-- What the original also showed, the target's armor and resistances, does not exist here: the Forever client
-- answers 0 for both on every enemy. And while the player is in combat it lets addons read nothing about a
-- unit's debuffs. So the addon reads no debuffs at all: the client draws them itself (see Frame.lua).
local ADDON, ns = ...
ForeverADF = ns

local L = ns.L

ns.MAX_ENTRIES = 30 -- what the options window has room for (two columns of 15)

local DEFAULTS = {
	enabled = true,
	x = 0, y = -160, -- from the middle of the screen; see anchored
	anchored = false, -- x, y: false = the middle of the frame (before 2.10.0, and after a reset), true = the first icon
	iconSize = 30,
	perRow = 7,
	growUp = false, -- new rows above the first one instead of below
	growLeft = false, -- the icons of a row from right to left
	showTimers = true,
	timerSize = 100, -- percent of the size that fits the icons
	timerPos = "top", -- in the icon: "top", "center", "bottom"; outside: "above", "below"
	showSpiral = false,
	font = "", -- name of the font for stacks and time (ns.FontNames), "" for the client's own
	hideOOC = false,
	hideSolo = false,
	hideNoTarget = false,
	locked = false,
	clickThrough = false,
	mergeAP = false, -- one icon for the attack power debuffs (ns.GROUPS)
	mergeArmor = false, -- one icon for Sunder Armor and Expose Armor (ns.GROUPS)
	mergeFaerie = false, -- one icon for Faerie Fire and Curse of Recklessness (ns.GROUPS)
	mergeHit = false, -- one icon for Scorpid Sting and Insect Swarm (ns.GROUPS)
	debuffs = {}, -- [key] = true/false, overrides the default of the entry
	custom = {}, -- list of { id = number }: the player's own debuffs
	order = {}, -- list of keys: the order the player dragged the debuffs into, empty for the built-in one
}

local QUESTION_MARK = "Interface\\Icons\\INV_Misc_QuestionMark"

-- Built-in debuffs that can share one icon, each group behind its own option: a single slot of the aura container
-- lists the spell ids of all members, and the client lights it with whichever is on the unit.
ns.GROUPS = {
	{ option = "mergeArmor", key = "armorreduction", label = "Armor reduction", members = { "sunder", "expose" } },
	{ option = "mergeFaerie", key = "faeriecor", label = "Faerie Fire / Recklessness", members = { "faerie", "cor" } },
	{ option = "mergeAP", key = "apreduction", label = "Attack power reduction",
		members = { "demoshout", "demoroar", "cow" } },
	{ option = "mergeHit", key = "hitreduction", label = "Scorpid Sting / Insect Swarm", members = { "scorpid", "swarm" } },
}

-------------------------------------------------------------------------------
-- Utilities
-------------------------------------------------------------------------------

local issecretvalue = issecretvalue or function() return false end

-- The value, or nil if the client hands it out as a secret (a value an addon may show but not look at).
local function Plain(value)
	if issecretvalue(value) then return nil end
	return value
end

function ns.Print(...)
	print("|cffF5F54AaDF|r:", ...)
end

-- Calls an API function; nil if it is missing or errors (restricted unit tokens raise errors on this client).
local function Try(func, ...)
	if not func then return nil end
	local ok, a, b = pcall(func, ...)
	if ok then return a, b end
	return nil
end

local function SpellName(id)
	if not (C_Spell and C_Spell.GetSpellName) then return nil end
	local name = Plain(Try(C_Spell.GetSpellName, id))
	if type(name) == "string" and name ~= "" then return name end
	return nil
end

local function SpellTexture(id)
	if not (C_Spell and C_Spell.GetSpellTexture) then return nil end
	return Plain(Try(C_Spell.GetSpellTexture, id))
end

local function MergeDefaults(dst, src)
	for key, value in pairs(src) do
		if type(value) == "table" then
			if type(dst[key]) ~= "table" then dst[key] = {} end
			MergeDefaults(dst[key], value)
		elseif dst[key] == nil then
			dst[key] = value
		end
	end
end

-------------------------------------------------------------------------------
-- Debuff list
-------------------------------------------------------------------------------

ns.entries = {} -- every known debuff in display order: the player's, or built-in first, then the player's own
ns.visible = {} -- the enabled ones, in display order
ns.byKey = {}
local idOwner = {} -- [spell id] = key

function ns.IsEnabled(key)
	local saved = ns.db.debuffs[key]
	if saved ~= nil then return saved end
	local entry = ns.byKey[key]
	return entry ~= nil and (entry.custom ~= nil or entry.default == true) or false
end

function ns.SetEnabled(key, enabled)
	ns.db.debuffs[key] = enabled and true or false
	ns.Refresh()
end

-- The entries in the player's order. One without a saved place goes to the end if it is the player's own, and
-- behind its built-in neighbour if an update brought it.
local function Ordered(entries, byKey)
	if #ns.db.order == 0 then return entries end
	local ordered, placed = {}, {}
	for _, key in ipairs(ns.db.order) do
		if byKey[key] and not placed[key] then
			placed[key] = true
			ordered[#ordered + 1] = byKey[key]
		end
	end
	local previous
	for _, entry in ipairs(entries) do
		if not placed[entry.key] then
			local at = entry.custom and #ordered + 1 or 1
			if not entry.custom then
				for index, other in ipairs(ordered) do
					if other == previous then at = index + 1 end
				end
			end
			table.insert(ordered, at, entry)
		end
		previous = entry
	end
	return ordered
end

-- (Re)builds the list of debuffs. Runs at login and whenever the player's own list changes.
function ns.BuildIndex()
	local entries, byKey = {}, {}
	idOwner = {}

	for _, def in ipairs(ns.Debuffs) do
		local entry = { key = def.key, default = def.default, ids = {} }
		for _, id in ipairs(def.ids) do
			-- ids the client does not know are left out: Forever dropped or renumbered some vanilla spells
			if SpellName(id) then
				entry.ids[#entry.ids + 1] = id
				idOwner[id] = def.key
			end
		end
		local first = entry.ids[1]
		if first then
			entry.label = SpellName(first)
			if def.note then entry.label = entry.label .. " (" .. def.note .. ")" end
			entry.icon = SpellTexture(first) or ("Interface\\Icons\\" .. def.icon)
			entries[#entries + 1] = entry
			byKey[entry.key] = entry
		end
	end

	-- A debuff the player had added by spell id joins the list with an update: the built-in entry takes over and
	-- stays on, or its icon would be gone.
	for index = #ns.db.custom, 1, -1 do
		local id = ns.db.custom[index].id
		local owner = idOwner[id]
		if owner then
			if ns.db.debuffs["id:" .. id] ~= false and ns.db.debuffs[owner] == nil then ns.db.debuffs[owner] = true end
			ns.db.debuffs["id:" .. id] = nil
			for place, key in ipairs(ns.db.order) do
				if key == "id:" .. id then ns.db.order[place] = owner end
			end
			table.remove(ns.db.custom, index)
		end
	end

	for _, custom in ipairs(ns.db.custom) do
		local key = "id:" .. custom.id
		if not byKey[key] and not idOwner[custom.id] then
			idOwner[custom.id] = key
			local entry = {
				key = key, custom = custom, ids = { custom.id },
				label = SpellName(custom.id) or ("#" .. custom.id),
				icon = SpellTexture(custom.id) or QUESTION_MARK,
			}
			entries[#entries + 1] = entry
			byKey[key] = entry
		end
	end

	-- before the groups: the order is kept per debuff, and a shared icon stands where the first of its debuffs does
	entries = Ordered(entries, byKey)

	for _, group in ipairs(ns.GROUPS) do
		if ns.db[group.option] then
			local merged = { key = group.key, default = true, ids = {}, members = {}, memberKeys = {} }
			local at
			for _, memberKey in ipairs(group.members) do
				local member = byKey[memberKey]
				if member then
					for index, entry in ipairs(entries) do
						if entry == member then
							at = math.min(at or index, index)
							table.remove(entries, index)
							break
						end
					end
					byKey[memberKey] = nil
					merged.icon = merged.icon or member.icon
					merged.members[#merged.members + 1] = member.label
					merged.memberKeys[#merged.memberKeys + 1] = memberKey
					for _, id in ipairs(member.ids) do
						merged.ids[#merged.ids + 1] = id
						idOwner[id] = group.key
					end
				end
			end
			if at then
				merged.label = L[group.label]
				table.insert(entries, at, merged)
				byKey[group.key] = merged
			end
		end
	end

	ns.entries, ns.byKey = entries, byKey
	ns.BuildVisible()
end

function ns.BuildVisible()
	local visible = {}
	for _, entry in ipairs(ns.entries) do
		if ns.IsEnabled(entry.key) then visible[#visible + 1] = entry end
	end
	ns.visible = visible
end

-- Shows the list after its order changed. In combat the client's slots cannot be moved, and the addon's icons must
-- not move without them, so the frame follows after the fight.
local function Reordered()
	ns.BuildIndex()
	if ns.HUD and InCombatLockdown and InCombatLockdown() then
		ns.HUD.pendingLayout = true
	else
		ns.Refresh()
	end
end

-- Moves a debuff in front of the one that is now at place `before` (#ns.entries + 1: to the end).
function ns.MoveEntry(key, before)
	local moved = ns.byKey[key]
	if not moved then return end
	local order = {}
	local function Add(entry)
		for _, entryKey in ipairs(entry.memberKeys or { entry.key }) do order[#order + 1] = entryKey end
	end
	for index, entry in ipairs(ns.entries) do
		if index == before then Add(moved) end
		if entry ~= moved then Add(entry) end
	end
	if before > #ns.entries then Add(moved) end
	ns.db.order = order
	Reordered()
end

function ns.ResetOrder()
	ns.db.order = {}
	Reordered()
end

-- Client names of the debuffs in a group of ns.GROUPS, for the tooltip of its option.
function ns.GroupNames(group)
	local names = {}
	for _, memberKey in ipairs(group.members) do
		for _, def in ipairs(ns.Debuffs) do
			if def.key == memberKey then
				for _, id in ipairs(def.ids) do
					local name = SpellName(id)
					if name then
						names[#names + 1] = name
						break
					end
				end
			end
		end
	end
	return table.concat(names, ", ")
end

-- Adds a debuff by spell id. Returns the label on success, or nil and a message.
function ns.AddCustom(text)
	text = strtrim(text or "")
	if text == "" then return nil end
	local id = tonumber(text)
	if not id then return nil, L["Please enter a spell ID (a number)."] end
	id = math.floor(id)
	local name = SpellName(id)
	if not name then return nil, L["There is no spell with ID %d in this client."]:format(id) end
	if idOwner[id] then return nil, L["%s is already in the list."]:format(name) end
	if #ns.entries >= ns.MAX_ENTRIES then
		return nil, L["The list is full (%d debuffs)."]:format(ns.MAX_ENTRIES)
	end
	table.insert(ns.db.custom, { id = id })
	ns.db.debuffs["id:" .. id] = true
	ns.BuildIndex()
	ns.Refresh()
	return name
end

function ns.RemoveCustom(key)
	for index, custom in ipairs(ns.db.custom) do
		if "id:" .. custom.id == key then
			table.remove(ns.db.custom, index)
			ns.db.debuffs[key] = nil
			ns.BuildIndex()
			ns.Refresh()
			return true
		end
	end
	return false
end

-------------------------------------------------------------------------------
-- Update
-------------------------------------------------------------------------------

local inCombat = false

-- The unit to describe: a hostile target, or what a friendly target is fighting (a tank's or healer's target).
local function PickUnit()
	if not Try(UnitExists, "target") then return nil end
	if Try(UnitCanAttack, "player", "target") then return "target" end
	if Try(UnitExists, "targettarget") and Try(UnitCanAttack, "player", "targettarget") then
		return "targettarget"
	end
	return nil
end

local function ShouldShow(unit)
	local db = ns.db
	if not db.enabled then return false end
	if db.hideOOC and not inCombat then return false end
	if db.hideSolo and not (IsInGroup and IsInGroup()) then return false end
	if db.hideNoTarget and not unit then return false end
	return true
end

-- rebind: the unit token is the same as before but now means another mob.
function ns.Update(rebind)
	local hud = ns.HUD
	if not hud then return end
	if ns.ShotsBusy and ns.ShotsBusy() then return end -- /adf shots shows made-up debuffs; leave the frame alone
	local unit = PickUnit()
	ns.unit = unit
	hud:BindUnit(unit, rebind == true)
	hud:SetShown(ShouldShow(unit))
end

-- After an option changed: rebuild what is shown.
function ns.Refresh()
	ns.BuildVisible()
	if ns.HUD then ns.HUD:Layout() end
	ns.Update()
end

function ns.ResetPosition()
	ns.db.x, ns.db.y, ns.db.anchored = DEFAULTS.x, DEFAULTS.y, false
	if ns.HUD then ns.HUD:ApplyPosition() end
end

-------------------------------------------------------------------------------
-- Telling the group (Alt + click on an icon)
-------------------------------------------------------------------------------

local ANNOUNCE_AGAIN = 5 -- seconds before the same debuff is announced again
local announcedAt = {} -- [key] = when

local function GroupChannel()
	if not IsInGroup() then return nil end
	if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
	return IsInRaid() and "RAID" or "PARTY"
end

-- Writes to the group that a debuff is missing. Only from the player's own click: in combat the client tells no
-- addon which debuffs are up, so the player looks and decides.
function ns.AnnounceMissing(entry)
	local channel = GroupChannel()
	if not channel then return ns.Print(L["You are not in a group."]) end
	local now = GetTime()
	if announcedAt[entry.key] and now - announcedAt[entry.key] < ANNOUNCE_AGAIN then return end
	local locked = C_ChatInfo and Try(C_ChatInfo.InChatMessagingLockdown)
	local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
	if issecretvalue(locked) or locked or not send
		or not pcall(send, L["%s is missing on the target!"]:format(entry.label), channel) then
		return ns.Print(L["The game does not allow chat messages from addons right now."])
	end
	announcedAt[entry.key] = now
end

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")

events:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" then
		if arg1 ~= ADDON then return end
		if type(ForeverADFCharDB) ~= "table" then ForeverADFCharDB = {} end
		local db = ForeverADFCharDB
		MergeDefaults(db, DEFAULTS)
		-- settings of features that were removed in 2.0.0
		db.showArmor, db.showResists, db.channel, db.announceDrops = nil, nil, nil, nil
		for index = #db.custom, 1, -1 do
			if type(db.custom[index]) ~= "table" or type(db.custom[index].id) ~= "number" then
				table.remove(db.custom, index) -- entries by name cannot be shown in combat
			end
		end
		ns.db = db
		self:UnregisterEvent("ADDON_LOADED")
	elseif event == "PLAYER_LOGIN" then
		inCombat = InCombatLockdown and InCombatLockdown() or false
		ns.BuildIndex()
		ns.CreateHUD()
		self:RegisterEvent("PLAYER_TARGET_CHANGED")
		self:RegisterEvent("UNIT_TARGET")
		self:RegisterEvent("PLAYER_REGEN_DISABLED")
		self:RegisterEvent("PLAYER_REGEN_ENABLED")
		self:RegisterEvent("GROUP_ROSTER_UPDATE")
		self:RegisterEvent("PLAYER_ENTERING_WORLD")
		-- "targettarget" becoming attackable or not has no event of its own
		C_Timer.NewTicker(0.5, function() ns.Update() end)
		ns.Update()
		ns.Print(L["Loaded. Type /adf for the options."])
	elseif event == "PLAYER_TARGET_CHANGED" then
		ns.Update(true)
	elseif event == "UNIT_TARGET" then
		if arg1 == "target" then ns.Update(true) end
	elseif event == "PLAYER_REGEN_DISABLED" then
		inCombat = true
		ns.Update()
	elseif event == "PLAYER_REGEN_ENABLED" then
		inCombat = false
		if ns.HUD and ns.HUD.pendingLayout then ns.HUD:Layout() end
		ns.Update()
	else
		ns.Update()
	end
end)

-------------------------------------------------------------------------------
-- Slash command
-------------------------------------------------------------------------------

SLASH_FOREVERADF1 = "/adf"
SLASH_FOREVERADF2 = "/foreveradf"
SlashCmdList["FOREVERADF"] = function(message)
	local command = strlower(strtrim(message or ""))
	if not ns.db or not ns.HUD then return end
	if command == "" or command == "options" or command == "config" then
		ns.ToggleOptions()
	elseif command == "show" then
		ns.db.enabled = true
		ns.Update()
		ns.Print(L["Frame shown."])
	elseif command == "hide" then
		ns.db.enabled = false
		ns.Update()
		ns.Print(L["Frame hidden. Type /adf show to bring it back."])
	elseif command == "lock" or command == "unlock" then
		ns.db.locked = command == "lock" and not ns.db.locked
		ns.Refresh()
		ns.Print(ns.db.locked and L["Frame locked."] or L["Frame unlocked. Hold Shift and drag to move it."])
	elseif command == "shots" then
		ns.TakeShots()
		return
	elseif command == "shots demo" then
		ns.ToggleDemo()
		return
	elseif command == "reset" then
		ns.ResetPosition()
		ns.Print(L["Position reset."])
	else
		ns.Print(L["Commands:"])
		print("  /adf – " .. L["open the options"])
		print("  /adf show – " .. L["show the frame"])
		print("  /adf hide – " .. L["hide the frame"])
		print("  /adf lock – " .. L["lock or unlock the frame"])
		print("  /adf reset – " .. L["reset the position"])
		return
	end
	if ns.RefreshOptions then ns.RefreshOptions() end
end
