-- The frame on screen: a grid of debuff icons.
--
-- Each icon is two layers. Below, the addon's own dimmed icon: it says "this debuff is tracked and missing".
-- On top, a slot of the client's aura container: the addon names the spell ids a slot is for, and the client
-- itself shows icon, stacks and remaining time while the debuff is on the unit. That is the only way to show a
-- unit's debuffs in combat on this client; the addon never learns which slots are lit.
-- Recipe: CreateFrame("AuraContainer", ..., "CustomAuraContainerTemplate"), as used by Platynator.
local _, ns = ...
local L = ns.L

-- The game's own fonts, under the names LibSharedMedia gives them.
local GAME_FONTS = {
	["Arial Narrow"] = "Fonts\\ARIALN.TTF",
	["Friz Quadrata TT"] = "Fonts\\FRIZQT__.TTF",
	["Morpheus"] = "Fonts\\MORPHEUS.TTF",
	["Skurri"] = "Fonts\\SKURRI.TTF",
}

-- LibSharedMedia, when another addon brought it along; this addon does not ship it.
local function SharedMedia()
	return LibStub and LibStub("LibSharedMedia-3.0", true) or nil
end

-- The names of the fonts to choose from, sorted: the game's, and those of other addons.
function ns.FontNames()
	local names, seen = {}, {}
	local function Add(name)
		if not seen[name] then
			seen[name] = true
			names[#names + 1] = name
		end
	end
	for name in pairs(GAME_FONTS) do Add(name) end
	local media = SharedMedia()
	for _, name in ipairs(media and media:List("font") or {}) do Add(name) end
	table.sort(names)
	return names
end

local probe

-- The file of the font for stacks and time: the chosen one, or the client's own while none is chosen, its addon
-- is gone or the client cannot load it (text without a font raises errors).
local function FontFile()
	local default = GameFontNormal and GameFontNormal:GetFont() or "Fonts\\FRIZQT__.TTF"
	local name = ns.db.font
	if name == "" then return default end
	local media = SharedMedia()
	local file = media and media:Fetch("font", name, true) or GAME_FONTS[name]
	if not file then return default end
	probe = probe or UIParent:CreateFontString(nil, "ARTWORK")
	local ok, loaded = pcall(probe.SetFont, probe, file, 12, "OUTLINE")
	return ok and loaded ~= false and file or default
end
ns.FontFile = FontFile

-- The remaining time on an icon: its font size, and where it stands.
local TIMER_POINTS = {
	top = { "TOP", "TOP", 0, -1 },
	center = { "CENTER", "CENTER", 0, 0 },
	bottom = { "BOTTOMLEFT", "BOTTOMLEFT", 2, 1 }, -- the stacks are at the bottom right
	above = { "BOTTOM", "TOP", 0, 1 },
	below = { "TOP", "BOTTOM", 0, -1 },
}

local function TimerFontSize()
	local fitting = math.max(8, math.floor(ns.db.iconSize * 0.36))
	return math.max(6, math.floor(fitting * ns.db.timerSize / 100 + 0.5))
end

function ns.StyleTimer(timer, parent, font)
	local point = TIMER_POINTS[ns.db.timerPos] or TIMER_POINTS.top
	timer:SetFont(font, TimerFontSize(), "OUTLINE")
	timer:ClearAllPoints()
	timer:SetPoint(point[1], parent, point[2], point[3], point[4])
end

-- Calls a method that may not exist or may be refused on this client.
local function Safe(object, method, ...)
	local func = object and object[method]
	if not func then return false end
	return pcall(func, object, ...)
end

-- Number format for the remaining time the client writes into a slot: seconds, then minutes.
local durationFormatter
local function DurationFormatter()
	if durationFormatter == nil then
		durationFormatter = false
		pcall(function()
			local formatter = C_StringUtil.CreateNumericRuleFormatter()
			local down = Enum.NumericRuleFormatRounding.Down
			formatter:SetBreakpoints({
				{ threshold = 0, step = 1, format = "%d", rounding = down },
				{ threshold = 60, format = "%dm", components = { { div = 60, step = 1, rounding = down } } },
			})
			durationFormatter = formatter
		end)
	end
	return durationFormatter or nil
end

function ns.CreateHUD()
	local hud = CreateFrame("Frame", "ForeverADFFrame", UIParent)
	ns.HUD = hud
	hud:SetFrameStrata("LOW")
	hud:SetMovable(true)
	hud:SetClampedToScreen(true)
	hud.icons = {}
	hud.slots = {} -- [key] = slot frame, or false where none could be made

	local made, container = pcall(CreateFrame, "AuraContainer", nil, hud, "CustomAuraContainerTemplate")
	if made and container and container.AddAuraSlot then
		hud.container = container
		container:SetAllPoints(hud)
		container:SetFrameLevel((hud:GetFrameLevel() or 0) + 5)
		Safe(container, "SetEnabled", false)
	else
		ns.Print(L["This client has no aura container; the icons cannot light up."])
	end

	local function StartMove()
		if not ns.db.locked and IsShiftKeyDown() then
			hud.moving = true
			hud:StartMoving()
		end
	end

	local function StopMove()
		if not hud.moving then return end
		hud.moving = false
		hud:StopMovingOrSizing()
		local x, y = hud:GetCenter()
		local ux, uy = UIParent:GetCenter()
		if x and ux then
			local dx, dy = hud:FirstIconOffset()
			ns.db.x, ns.db.y = math.floor(x - ux + dx + 0.5), math.floor(y - uy + dy + 0.5)
			ns.db.anchored = true
		end
		hud:ApplyPosition()
	end

	---------------------------------------------------------------------------
	-- The addon's own icons (lower layer)
	---------------------------------------------------------------------------

	local function IconEnter(self)
		local entry = self.entry
		if not entry then return end
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
		GameTooltip:SetText(entry.label, 1, 0.82, 0)
		for _, member in ipairs(entry.members or {}) do GameTooltip:AddLine(member, 0.8, 0.8, 0.8) end
		GameTooltip:AddLine(L["Lit: on the target. Dark: missing."], 1, 1, 1, true)
		GameTooltip:AddLine(L["Alt + click: tell the group it is missing"], 0.5, 0.8, 1)
		if not ns.db.locked then GameTooltip:AddLine(L["Shift + drag: move"], 0.5, 0.8, 1) end
		GameTooltip:Show()
	end

	-- The addon cannot know which icons are lit, so the player decides: nothing is said without the click.
	local function IconClick(self, mouseButton)
		if mouseButton == "LeftButton" and IsAltKeyDown() and self.entry then ns.AnnounceMissing(self.entry) end
	end

	local function CreateIcon()
		local button = CreateFrame("Button", nil, hud)
		button:RegisterForDrag("LeftButton")
		button:SetScript("OnDragStart", StartMove)
		button:SetScript("OnDragStop", StopMove)
		button:SetScript("OnClick", IconClick)
		button:SetScript("OnEnter", IconEnter)
		button:SetScript("OnLeave", GameTooltip_Hide)

		button.bg = button:CreateTexture(nil, "BACKGROUND")
		button.bg:SetAllPoints()
		button.bg:SetColorTexture(0, 0, 0, 1)

		button.icon = button:CreateTexture(nil, "ARTWORK")
		button.icon:SetPoint("TOPLEFT", 1, -1)
		button.icon:SetPoint("BOTTOMRIGHT", -1, 1)
		button.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		button.icon:SetDesaturated(true)
		button.icon:SetAlpha(0.3)
		return button
	end

	---------------------------------------------------------------------------
	-- The client's slots (upper layer)
	---------------------------------------------------------------------------

	local function InitSlot(frame)
		local size = ns.db.iconSize
		frame:SetSize(size, size)

		frame.bg = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
		frame.bg:SetAllPoints()
		frame.bg:SetColorTexture(0, 0, 0, 1)

		frame.Icon = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
		frame.Icon:SetPoint("TOPLEFT", 1, -1)
		frame.Icon:SetPoint("BOTTOMRIGHT", -1, 1)
		frame.Icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		Safe(frame, "SetIcon", frame.Icon)

		-- the spiral, drawn and timed by the client like the text; a child frame, so it lies above the icon
		frame.Spiral = CreateFrame("Cooldown", nil, frame, "CooldownFrameTemplate")
		frame.Spiral:SetPoint("TOPLEFT", 1, -1)
		frame.Spiral:SetPoint("BOTTOMRIGHT", -1, 1)
		frame.Spiral:SetFrameLevel(frame:GetFrameLevel() + 1)
		Safe(frame.Spiral, "SetReverse", true)
		Safe(frame.Spiral, "SetDrawEdge", false)
		Safe(frame.Spiral, "SetDrawBling", false)
		Safe(frame.Spiral, "SetHideCountdownNumbers", true) -- the addon writes its own time
		frame.Spiral:SetAlpha(ns.db.showSpiral and 1 or 0)
		Safe(frame, "SetDurationCooldown", frame.Spiral)

		-- stacks and time sit on a frame above the spiral
		frame.Text = CreateFrame("Frame", nil, frame)
		frame.Text:SetAllPoints()
		frame.Text:SetFrameLevel(frame:GetFrameLevel() + 2)

		frame.Count = frame.Text:CreateFontString(nil, "OVERLAY")
		frame.Count:SetFont(FontFile(), 12, "OUTLINE")
		frame.Count:SetPoint("BOTTOMRIGHT", -1, 1)
		Safe(frame, "SetApplicationCount", frame.Count, {})

		frame.Timer = frame.Text:CreateFontString(nil, "OVERLAY")
		ns.StyleTimer(frame.Timer, frame.Text, FontFile())
		frame.Timer:SetTextColor(1, 0.9, 0.4)
		local formatter = DurationFormatter()
		if formatter then Safe(frame, "SetDurationText", frame.Timer, { textFormatter = formatter }) end

		-- the mouse belongs to the addon's own icon below
		Safe(frame, "SetCollapsesLayout", true)
		Safe(frame, "EnableMouse", false)
		Safe(frame, "EnableMouseMotion", false)
	end

	local function EnsureSlot(entry)
		if not hud.container then return nil end
		local slot = hud.slots[entry.key]
		if slot ~= nil then return slot or nil end
		local ids = {}
		for _, id in ipairs(entry.ids) do ids[id] = true end
		-- With two matching auras on the unit (the shared icons: Faerie Fire and Recklessness both up) the slot sorts
		-- them. The default sort compares the caster and other fields that are secret in combat and in instances, and
		-- since the slot was made by the addon, that comparison fails and the slot stays dark. The aura instance id is
		-- not secret, so sort by it alone.
		local sortMethod = AuraContainerSortMethod and AuraContainerSortMethod.AuraInstanceIDOnly
		local ok, frame = pcall(hud.container.AddAuraSlot, hud.container, entry.key, "HARMFUL", {
			initializeFrame = function(frame) pcall(InitSlot, frame) end,
			candidateFilters = { includeSpellIDs = ids },
			sortMethod = sortMethod,
		})
		hud.slots[entry.key] = ok and frame or false
		return ok and frame or nil
	end

	-- Points the container at the unit. force: the token stayed the same but now means another mob.
	function hud:BindUnit(unit, force)
		local box = self.container
		if not box or (unit == self.boundUnit and not force) then return end
		self.boundUnit = unit
		if unit then
			local ok = Safe(box, "SetUnit", unit)
			Safe(box, "SetEnabled", ok)
			-- SetUnit with the same token is a no-op in the client, so a new mob behind "target" would keep the
			-- old mob's slots until its next aura change; UpdateAllAuras is the client's refresh for that case
			if ok and force then Safe(box, "UpdateAllAuras") end
		else
			Safe(box, "SetEnabled", false)
		end
	end

	---------------------------------------------------------------------------
	-- Layout
	---------------------------------------------------------------------------

	-- The grid starts at one corner of the frame, and the first icon keeps its place on the screen whatever comes
	-- or goes behind it. pad: room between that corner and the first icon, for a time that stands outside.
	function hud:SetGrid(count)
		local db = ns.db
		local size = db.iconSize
		local outside = db.showTimers and (db.timerPos == "above" or db.timerPos == "below")
		local gap = outside and TimerFontSize() + 3 or 0
		local grid = {
			corner = (db.growUp and "BOTTOM" or "TOP") .. (db.growLeft and "RIGHT" or "LEFT"),
			right = db.growLeft and -1 or 1, -- the way the icons of a row go
			up = db.growUp and 1 or -1, -- the way the rows go
			pitch = size + gap,
			pad = db.timerPos == (db.growUp and "below" or "above") and gap or 0,
			width = size * db.perRow,
		}
		grid.height = math.max(1, math.ceil(count / db.perRow)) * grid.pitch
		self.grid = grid
		self:SetSize(grid.width, grid.height)
		return grid
	end

	-- From the middle of the frame to the middle of the first icon
	function hud:FirstIconOffset()
		local grid, half = self.grid, ns.db.iconSize / 2
		return -grid.right * (grid.width / 2 - half), -grid.up * (grid.height / 2 - grid.pad - half)
	end

	function hud:ApplyPosition()
		local db, grid = ns.db, self.grid
		if not db.anchored then
			local dx, dy = self:FirstIconOffset()
			db.x, db.y, db.anchored = db.x + dx, db.y + dy, true
		end
		local half = db.iconSize / 2
		self:ClearAllPoints()
		self:SetPoint(grid.corner, UIParent, "CENTER", db.x - grid.right * half, db.y - grid.up * (half + grid.pad))
	end

	-- Sizes and places everything; runs after an option changed.
	function hud:Layout()
		local db = ns.db
		local size, perRow = db.iconSize, db.perRow
		local font = FontFile()
		local count = #ns.visible
		local grid = self:SetGrid(count)
		local mouse = not db.clickThrough
		local lockdown = InCombatLockdown and InCombatLockdown()
		local used = {}
		self.pendingLayout = nil

		for index, entry in ipairs(ns.visible) do
			local button = self.icons[index]
			if not button then
				button = CreateIcon()
				self.icons[index] = button
			end
			local row = math.floor((index - 1) / perRow)
			local column = (index - 1) % perRow
			local x, y = grid.right * column * size, grid.up * (grid.pad + row * grid.pitch)
			button.entry = entry
			button:SetSize(size, size)
			button:ClearAllPoints()
			button:SetPoint(grid.corner, self, grid.corner, x, y)
			button:EnableMouse(mouse)
			button.icon:SetTexture(entry.icon)
			button:Show()

			local slot = EnsureSlot(entry)
			if slot then
				used[entry.key] = true
				Safe(self.container, "SetAuraSlotEnabled", entry.key, true)
				-- the client's own frames may only be moved out of combat; try, and repeat after the fight
				if lockdown then self.pendingLayout = true end
				pcall(function()
					slot:SetSize(size, size)
					slot:ClearAllPoints()
					slot:SetPoint(grid.corner, self, grid.corner, x, y)
					slot.Count:SetFont(font, math.max(9, math.floor(size * 0.45)), "OUTLINE")
					slot.Timer:SetShown(db.showTimers)
					-- the client shows and hides the spiral itself, so the option only makes it see-through
					slot.Spiral:SetAlpha(db.showSpiral and 1 or 0)
					ns.StyleTimer(slot.Timer, slot.Text, font)
				end)
			end
		end
		for index = count + 1, #self.icons do
			self.icons[index].entry = nil
			self.icons[index]:Hide()
		end
		for key, slot in pairs(self.slots) do
			if slot and not used[key] then Safe(self.container, "SetAuraSlotEnabled", key, false) end
		end
		self:ApplyPosition()
	end

	hud:Layout()
	return hud
end
