-- The options window (/adf). Built on first use.
local _, ns = ...
local L = ns.L

local GOLD = { 1, 0.82, 0 }
local ROWS_PER_COLUMN = 15
local ROW_HEIGHT = 22
local COLUMN_WIDTH = 315
local LIST_X, LIST_Y = 270, 66 -- the checklist's corner in the window

local window
local checks, sliders, choices, debuffRows = {}, {}, {}, {}
local fontDropdown, fontSample
local orderReset
local drag = {} -- entry: the debuff being dragged, before: the place it would go to, endedAt: when the last drag ended

local BACKDROP = {
	bgFile = "Interface\\Buttons\\WHITE8x8",
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	edgeSize = 14,
	insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

local function Heading(parent, text, x, y)
	local label = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	label:SetPoint("TOPLEFT", x, y)
	label:SetText(text)
	label:SetTextColor(unpack(GOLD))
	local line = parent:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.35)
	line:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -3)
	line:SetSize(220, 1)
	return label
end

local function Tooltip(frame, title, text)
	frame:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(title, 1, 0.82, 0)
		if text then GameTooltip:AddLine(text, 1, 1, 1, true) end
		GameTooltip:Show()
	end)
	frame:SetScript("OnLeave", GameTooltip_Hide)
end

-- onChange: runs instead of ns.Refresh when the option needs more than a redraw.
local function Check(parent, key, text, x, y, tooltip, onChange)
	local box = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	box:SetSize(24, 24)
	box:SetPoint("TOPLEFT", x, y)
	box.label = box:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	box.label:SetPoint("LEFT", box, "RIGHT", 2, 0)
	box.label:SetText(text)
	box:SetHitRectInsets(0, -math.min(box.label:GetStringWidth() or 0, 200), 0, 0)
	box:SetScript("OnClick", function(self)
		ns.db[key] = self:GetChecked() and true or false
		if onChange then onChange() else ns.Refresh() end
	end)
	if tooltip then Tooltip(box, text, tooltip) end
	checks[key] = box
	return box
end

-- suffix: behind the number, such as a percent sign
local function Slider(parent, key, text, low, high, x, y, suffix)
	local slider = CreateFrame("Slider", nil, parent)
	slider:SetOrientation("HORIZONTAL")
	slider:SetSize(200, 16)
	slider:SetPoint("TOPLEFT", x, y - 16)
	slider:EnableMouse(true)

	local track = slider:CreateTexture(nil, "BACKGROUND")
	track:SetColorTexture(1, 1, 1, 0.15)
	track:SetPoint("LEFT")
	track:SetPoint("RIGHT")
	track:SetHeight(4)

	slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
	local thumb = slider:GetThumbTexture()
	if thumb then thumb:SetSize(24, 24) end

	slider.label = slider:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	slider.label:SetPoint("BOTTOMLEFT", slider, "TOPLEFT", 0, 2)

	slider:SetMinMaxValues(low, high)
	slider:SetValueStep(1)
	if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
	slider.text = text:gsub("%%", "%%%%") .. ": |cffffffff%d" .. (suffix or ""):gsub("%%", "%%%%") .. "|r"
	slider:SetScript("OnValueChanged", function(self, value)
		value = math.floor(value + 0.5)
		self.label:SetText(self.text:format(value))
		if ns.db[key] ~= value then
			ns.db[key] = value
			ns.Refresh()
		end
	end)
	sliders[key] = slider
	return slider
end

-- A dropdown for an option with a few fixed values: options is a list of { value, text }.
local function Choice(parent, key, text, options, x, y)
	local label = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	label:SetPoint("TOPLEFT", x, y)
	label:SetText(text)
	local dropdown = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
	dropdown:SetPoint("TOPLEFT", label, "BOTTOMLEFT", -2, -6)
	dropdown:SetWidth(190)
	local function IsChosen(value) return ns.db[key] == value end
	local function Choose(value)
		ns.db[key] = value
		ns.Refresh()
	end
	dropdown:SetupMenu(function(_, root)
		for _, option in ipairs(options) do root:CreateRadio(option[2], IsChosen, Choose, option[1]) end
	end)
	choices[key] = dropdown
	return dropdown
end

local function Button(parent, text, width, onClick)
	local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	button:SetSize(width, 22)
	button:SetText(text)
	button:SetScript("OnClick", onClick)
	return button
end

-------------------------------------------------------------------------------
-- The debuff checklist
-------------------------------------------------------------------------------

-- Where the mouse would drop the dragged debuff: its new place in the list, and the column and line to mark.
local function DropPlace()
	local scale = window:GetEffectiveScale()
	local x, y = GetCursorPosition()
	x, y = x / scale - window:GetLeft(), window:GetTop() - y / scale
	if x < LIST_X - 20 or x > window:GetWidth() or y < 0 or y > window:GetHeight() then return nil end
	local count = math.min(#ns.entries, ns.MAX_ENTRIES)
	local column = math.max(0, math.min(1, math.floor((x - LIST_X) / COLUMN_WIDTH)))
	local line = math.max(0, math.min(ROWS_PER_COLUMN, math.floor((y - LIST_Y) / ROW_HEIGHT + 0.5)))
	if column * ROWS_PER_COLUMN + line > count then -- below the last debuff
		column = math.floor((count - 1) / ROWS_PER_COLUMN)
		line = count - column * ROWS_PER_COLUMN
	end
	return column * ROWS_PER_COLUMN + line + 1, column, line
end

local function DragUpdate()
	local column, line
	drag.before, column, line = DropPlace()
	drag.marker:SetShown(drag.before ~= nil)
	if drag.before then
		drag.marker:ClearAllPoints()
		drag.marker:SetPoint("TOPLEFT", LIST_X + column * COLUMN_WIDTH, -LIST_Y + 2 - line * ROW_HEIGHT)
	end
end

local function DragStart(row)
	if not row.entry then return end
	if not drag.marker then
		drag.marker = CreateFrame("Frame", nil, window)
		drag.marker:SetSize(COLUMN_WIDTH - 20, 2)
		drag.marker:SetFrameLevel(window:GetFrameLevel() + 10)
		local line = drag.marker:CreateTexture(nil, "OVERLAY")
		line:SetAllPoints()
		line:SetColorTexture(unpack(GOLD))
	end
	GameTooltip:Hide()
	drag.entry = row.entry
	row:SetAlpha(0.4)
	row:SetScript("OnUpdate", DragUpdate)
	DragUpdate()
end

-- drop: false when the window closed under the drag
local function DragEnd(row, drop)
	local entry, before = drag.entry, drag.before
	if not entry then return end
	drag.entry, drag.before, drag.endedAt = nil, nil, GetTime()
	drag.marker:Hide()
	row:SetScript("OnUpdate", nil)
	row:SetAlpha(1)
	if drop and before then ns.MoveEntry(entry.key, before) end
	ns.RefreshOptions()
end

local function DebuffRow(parent, index)
	local row = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	row:SetSize(20, 20)
	local column = math.floor((index - 1) / ROWS_PER_COLUMN)
	local line = (index - 1) % ROWS_PER_COLUMN
	row:SetPoint("TOPLEFT", LIST_X + column * COLUMN_WIDTH, -LIST_Y - line * ROW_HEIGHT)
	row:SetHitRectInsets(0, -(COLUMN_WIDTH - 26), 0, 0)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row:RegisterForDrag("LeftButton")
	row:SetScript("OnDragStart", DragStart)
	row:SetScript("OnDragStop", function(self) DragEnd(self, true) end)
	row:SetScript("OnHide", function(self) DragEnd(self, false) end)

	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(16, 16)
	row.icon:SetPoint("LEFT", row, "RIGHT", 2, 0)
	row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

	row.label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	row.label:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
	row.label:SetWidth(COLUMN_WIDTH - 50)
	row.label:SetJustifyH("LEFT")
	row.label:SetWordWrap(false)

	row:SetScript("OnClick", function(self, mouseButton)
		local entry = self.entry
		if not entry then return end
		if drag.entry or drag.endedAt == GetTime() then -- letting go after a drag is not a click
			self:SetChecked(ns.IsEnabled(entry.key))
			return
		end
		if mouseButton == "RightButton" then
			self:SetChecked(ns.IsEnabled(entry.key)) -- the click toggled the box; put it back
			if entry.custom and ns.RemoveCustom(entry.key) then
				ns.Print(L["Removed %s."]:format(entry.label))
				ns.RefreshOptions()
			end
			return
		end
		ns.SetEnabled(entry.key, self:GetChecked() and true or false)
	end)
	row:SetScript("OnEnter", function(self)
		local entry = self.entry
		if not entry or drag.entry then return end
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT", COLUMN_WIDTH - 30, 0)
		GameTooltip:SetText(entry.label, 1, 0.82, 0)
		for _, member in ipairs(entry.members or {}) do GameTooltip:AddLine(member, 0.8, 0.8, 0.8) end
		if entry.custom then GameTooltip:AddLine(L["Your own entry. Right-click to remove it."], 1, 1, 1, true) end
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", GameTooltip_Hide)
	return row
end

-------------------------------------------------------------------------------
-- Window
-------------------------------------------------------------------------------

local function RefreshFontSample()
	fontSample:SetFont(ns.FontFile(), 18, "OUTLINE")
	fontSample:SetText("1 2 3 4 5")
end

local function Build()
	window = CreateFrame("Frame", "ForeverADFOptions", UIParent, "BackdropTemplate")
	window:Hide()
	window:SetSize(900, 566)
	window:SetPoint("CENTER")
	window:SetFrameStrata("DIALOG")
	window:SetToplevel(true)
	window:SetBackdrop(BACKDROP)
	window:SetBackdropColor(0.05, 0.05, 0.07, 0.96)
	window:SetBackdropBorderColor(0.6, 0.6, 0.6)
	window:EnableMouse(true)
	window:SetMovable(true)
	window:SetClampedToScreen(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", window.StartMoving)
	window:SetScript("OnDragStop", window.StopMovingOrSizing)
	table.insert(UISpecialFrames, "ForeverADFOptions") -- Esc closes it

	local title = window:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOP", 0, -14)
	title:SetText("aDF – " .. L["Options"])

	local close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -2, -2)

	-- Left column
	local x, y = 20, -44
	Heading(window, L["Display"], x, y)
	y = y - 22
	local displayChecks = {
		{ "enabled", L["Show the frame"] },
		{ "showTimers", L["Show remaining time"] },
		{ "showSpiral", L["Show cooldown spiral"], L["A clock sweep on each lit icon that shows how much of the debuff is left."] },
		{ "hideOOC", L["Hide out of combat"] },
		{ "hideSolo", L["Hide when not in a group"] },
		{ "hideNoTarget", L["Hide without a target"] },
		{ "locked", L["Lock position"] },
		{ "clickThrough", L["Click-through"], L["The frame ignores the mouse: no tooltips, no moving."] },
	}
	local function Regroup()
		ns.BuildIndex()
		ns.Refresh()
		ns.RefreshOptions()
	end
	local groupChecks = {
		mergeArmor = L["One icon for Sunder/Expose Armor"],
		mergeFaerie = L["One icon for Faerie Fire/Recklessness"],
		mergeAP = L["One icon for attack power debuffs"],
		mergeHit = L["One icon for Scorpid Sting/Insect Swarm"],
	}
	for _, group in ipairs(ns.GROUPS) do
		displayChecks[#displayChecks + 1] = { group.option, groupChecks[group.option],
			L["%s share one icon. It lights up when any of them is on the target."]:format(ns.GroupNames(group)), Regroup }
	end
	for _, def in ipairs(displayChecks) do
		Check(window, def[1], def[2], x, y, def[3], def[4])
		y = y - 24
	end
	y = y - 8
	Slider(window, "iconSize", L["Icon size"], 16, 60, x + 4, y)
	y = y - 42
	Slider(window, "perRow", L["Icons per row"], 1, 15, x + 4, y)
	y = y - 46

	Heading(window, L["Add your own debuff"], x, y)
	y = y - 24
	local input = CreateFrame("EditBox", nil, window, "InputBoxTemplate")
	input:SetSize(110, 20)
	input:SetPoint("TOPLEFT", x + 6, y)
	input:SetAutoFocus(false)
	input:SetMaxLetters(10)
	if input.SetNumeric then input:SetNumeric(true) end
	Tooltip(input, L["Add your own debuff"], L["Enter the spell ID of the debuff. The game shows it only by its ID in combat, so a name is not enough."])
	local function AddFromInput()
		local label, problem = ns.AddCustom(input:GetText())
		if label then
			ns.Print(L["Added %s."]:format(label))
			input:SetText("")
			ns.RefreshOptions()
		elseif problem then
			ns.Print(problem)
		end
		input:ClearFocus()
	end
	input:SetScript("OnEnterPressed", AddFromInput)
	input:SetScript("OnEscapePressed", input.ClearFocus)
	local add = Button(window, L["Add"], 100, AddFromInput)
	add:SetPoint("LEFT", input, "RIGHT", 6, 0)

	-- Right column
	local listHeading = Heading(window, L["Tracked debuffs"], LIST_X, -44)
	orderReset = Button(window, L["Default order"], 150, function()
		ns.ResetOrder()
		ns.RefreshOptions()
	end)
	orderReset:SetPoint("TOPRIGHT", -16, -38)
	local hint = window:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	hint:SetPoint("LEFT", listHeading, "RIGHT", 12, 0)
	hint:SetPoint("RIGHT", orderReset, "LEFT", -8, 0)
	hint:SetJustifyH("LEFT")
	hint:SetWordWrap(false)
	hint:SetText(L["Drag a debuff to change the order of the icons."])

	-- Below the checklist
	local fontLabel = window:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	fontLabel:SetPoint("TOPLEFT", 274, -420)
	fontLabel:SetText(L["Font of stacks and time"])
	fontDropdown = CreateFrame("DropdownButton", nil, window, "WowStyle1DropdownTemplate")
	fontDropdown:SetPoint("TOPLEFT", fontLabel, "BOTTOMLEFT", -2, -6)
	fontDropdown:SetWidth(220)
	if fontDropdown.SetDefaultText then fontDropdown:SetDefaultText(L["Default"]) end
	fontSample = window:CreateFontString(nil, "ARTWORK")
	fontSample:SetPoint("LEFT", fontDropdown, "RIGHT", 14, 0)
	fontSample:SetTextColor(1, 0.9, 0.4)
	local function IsChosen(name) return ns.db.font == name end
	local function Choose(name)
		ns.db.font = name
		ns.Refresh()
		RefreshFontSample()
	end
	fontDropdown:SetupMenu(function(_, root)
		if root.SetScrollMode then root:SetScrollMode(320) end -- other addons can bring a hundred fonts
		root:CreateRadio(L["Default"], IsChosen, Choose, "")
		for _, name in ipairs(ns.FontNames()) do root:CreateRadio(name, IsChosen, Choose, name) end
	end)

	Slider(window, "timerSize", L["Size of the time"], 50, 200, 680, -420, "%")
	Choice(window, "growUp", L["Rows grow"], { { false, L["Down"] }, { true, L["Up"] } }, 274, -474)
	Choice(window, "growLeft", L["Icons grow"], { { false, L["To the right"] }, { true, L["To the left"] } }, 480, -474)
	Choice(window, "timerPos", L["Position of the time"], {
		{ "top", L["Top"] },
		{ "center", L["Center"] },
		{ "bottom", L["Bottom"] },
		{ "above", L["Above the icon"] },
		{ "below", L["Below the icon"] },
	}, 686, -474)

	-- Bottom
	local done = Button(window, L["Close"], 110, function() window:Hide() end)
	done:SetPoint("BOTTOMRIGHT", -16, 14)
	local reset = Button(window, L["Reset position"], 160, function()
		ns.ResetPosition()
		ns.Print(L["Position reset."])
	end)
	reset:SetPoint("RIGHT", done, "LEFT", -8, 0)
end

-- Brings every control in line with the saved options.
function ns.RefreshOptions()
	if not window then return end
	local db = ns.db
	for key, box in pairs(checks) do
		box:SetChecked(db[key] and true or false)
	end
	for key, slider in pairs(sliders) do
		slider.label:SetText(slider.text:format(db[key]))
		slider:SetValue(db[key])
	end
	fontDropdown:GenerateMenu()
	for _, dropdown in pairs(choices) do dropdown:GenerateMenu() end
	RefreshFontSample()
	orderReset:SetEnabled(#db.order > 0)

	for index, entry in ipairs(ns.entries) do
		if index > ns.MAX_ENTRIES then break end
		local row = debuffRows[index]
		if not row then
			row = DebuffRow(window, index)
			debuffRows[index] = row
		end
		row.entry = entry
		row.icon:SetTexture(entry.icon)
		row.label:SetText(entry.label)
		if entry.custom then
			row.label:SetTextColor(0.6, 0.85, 1)
		else
			row.label:SetTextColor(1, 1, 1)
		end
		row:SetChecked(ns.IsEnabled(entry.key))
		row:Show()
	end
	for index = #ns.entries + 1, #debuffRows do
		debuffRows[index].entry = nil
		debuffRows[index]:Hide()
	end
end

function ns.ToggleOptions()
	if not window then Build() end
	if window:IsShown() then
		window:Hide()
	else
		ns.RefreshOptions()
		window:Show()
	end
end
