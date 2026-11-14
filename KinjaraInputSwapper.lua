-- Kinjara Input Swapper: a movable on-screen button that flips the "Enable Gamepad UI" option.
--   Left-click        : swap between keyboard and controller UI (asks to confirm)
--   Left-drag         : move the button (when unlocked)
--   Right-click       : open settings

local ADDON_NAME = ...
-- Setting behind Options > System > Gamepad (Alpha) > "Enable Gamepad UI".
-- If the in-game values turn out different, change ON_VALUE / OFF_VALUE.
local CVAR = "InputDeviceInterfaceStyle"
local ON_VALUE = "1"
local OFF_VALUE = "0"
-- Custom icons (square, power-of-two size, 32-bit, uncompressed .tga):
--   icons\color\icon_keyboard.tga   icons\color\icon_controller.tga
--   icons\white\icon_keyboard.tga   icons\white\icon_controller.tga
-- The "Icon style" setting picks the folder; the button shows the icon for the CURRENT mode.
local ICON_FOLDER = "Interface\\AddOns\\KinjaraInputSwapper\\icons\\"
local MIN_SIZE, MAX_SIZE = 24, 160 -- range of the "Icon size" slider
local HOVER_ALPHA = 1.0  -- opacity when the mouse IS over the button
local FADE_TIME = 0.2    -- seconds for a full fade

-- Defaults for saved settings (changed in the settings window)
local DEFAULTS = {
	idleAlpha = 0.05,    -- opacity when the mouse is NOT over the button
	locked = false,
	size = 40,           -- icon size (in UI units)
	iconStyle = "color", -- "color", "white", or "custom" (white icons tinted with customColor)
	customColor = { r = 0.4, g = 0.7, b = 1.0 },
	showBackground = false,             -- solid square behind the icon
	bgColor = { r = 0, g = 0, b = 0 },
	bgAlpha = 0.6,                      -- background opacity (multiplied by icon opacity)
	promptOnConnect = true,     -- offer Controller mode when a controller connects
	promptOnDisconnect = false, -- offer Keyboard mode when a controller disconnects
}
local STARTUP_GRACE = 5 -- seconds after login/reload to ignore "connected" events
                        -- (the game reports already-plugged-in controllers at startup)

-- Key binding labels (Options > Keybindings > AddOns)
BINDING_HEADER_KINJARAINPUTSWAPPER = "Kinjara Input Swapper"
BINDING_NAME_KINJARAINPUTSWAPPER_TOGGLE = "Toggle Gamepad UI"

local GetCVarValue = (C_CVar and C_CVar.GetCVar) or GetCVar
local SetCVarValue = (C_CVar and C_CVar.SetCVar) or SetCVar

local db -- = KinjaraInputSwapperDB once loaded

local function CVarExists()
	return GetCVarValue(CVAR) ~= nil
end

local function IsEnabled()
	return GetCVarValue(CVAR) == ON_VALUE
end

local function Notify(msg, r, g, b)
	UIErrorsFrame:AddMessage(msg, r or 1, g or 1, b or 1)
end

---------------------------------------------------------------------------
-- Button
---------------------------------------------------------------------------
local button = CreateFrame("Button", "KinjaraInputSwapperButton", UIParent)
button:SetSize(DEFAULTS.size, DEFAULTS.size)
button:SetFrameStrata("MEDIUM")
button:SetClampedToScreen(true)
button:SetMovable(true)
button:EnableMouse(true)
button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
button:RegisterForDrag("LeftButton")

-- Optional background behind the icon (off by default so transparency shows through).
local background = button:CreateTexture(nil, "BACKGROUND")
background:SetAllPoints()
background:Hide()

local function UpdateBackground()
	if db and db.showBackground then
		local c = db.bgColor
		background:SetColorTexture(c.r, c.g, c.b, db.bgAlpha)
		background:Show()
	else
		background:Hide()
	end
end

local icon = button:CreateTexture(nil, "ARTWORK")
icon:SetAllPoints()

-- Hover glow: a brightened copy of the icon itself, so it keeps the icon's shape.
local highlight = button:CreateTexture(nil, "HIGHLIGHT")
highlight:SetAllPoints()
highlight:SetBlendMode("ADD")
highlight:SetAlpha(0.35)

-- Show the controller icon when Gamepad UI is on, the keyboard icon when it's off.
local function UpdateLook()
	local style = (db and db.iconStyle) or DEFAULTS.iconStyle
	local folder = (style == "custom") and "white" or style -- custom = tinted white icons
	local texture = ICON_FOLDER .. folder .. "\\" .. (IsEnabled() and "icon_controller" or "icon_keyboard")

	local r, g, b = 1, 1, 1
	if style == "custom" and db and db.customColor then
		r, g, b = db.customColor.r, db.customColor.g, db.customColor.b
	end
	icon:SetVertexColor(r, g, b)
	highlight:SetVertexColor(r, g, b)
	-- TRILINEAR filtering keeps large source images smooth when drawn smaller
	icon:SetTexture(texture, nil, nil, "TRILINEAR")
	highlight:SetTexture(texture, nil, nil, "TRILINEAR")
	highlight:SetBlendMode("ADD")
end

local function ShowTooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:AddLine("Kinjara Input Swapper")
	if not CVarExists() then
		GameTooltip:AddLine("Setting '" .. CVAR .. "' not found on this client", 1, 0.5, 0)
	elseif IsEnabled() then
		GameTooltip:AddLine("Mode: Controller", 1, 1, 1)
	else
		GameTooltip:AddLine("Mode: Keyboard", 1, 1, 1)
	end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine("Left-click: swap mode", 0.8, 0.8, 0.8)
	if not (db and db.locked) then
		GameTooltip:AddLine("Drag: move", 0.8, 0.8, 0.8)
	end
	GameTooltip:AddLine("Right-click: settings", 0.8, 0.8, 0.8)
	GameTooltip:Show()
end

---------------------------------------------------------------------------
-- Fading (idle opacity <-> hover opacity)
---------------------------------------------------------------------------
local fadeTarget = DEFAULTS.idleAlpha
button:SetAlpha(DEFAULTS.idleAlpha)

local function FadeOnUpdate(self, elapsed)
	local current = self:GetAlpha()
	local step = elapsed / FADE_TIME
	if current < fadeTarget then
		current = math.min(current + step, fadeTarget)
	else
		current = math.max(current - step, fadeTarget)
	end
	self:SetAlpha(current)
	if current == fadeTarget then
		self:SetScript("OnUpdate", nil)
	end
end

local function FadeTo(alpha)
	fadeTarget = alpha
	button:SetScript("OnUpdate", FadeOnUpdate)
end

-- Apply a new idle opacity immediately (used by the settings slider)
local function SetIdleAlpha(alpha)
	db.idleAlpha = alpha
	if not button:IsMouseOver() then
		fadeTarget = alpha
		button:SetScript("OnUpdate", nil)
		button:SetAlpha(alpha)
	end
end

---------------------------------------------------------------------------
-- Toggling (deferred until after combat if needed)
---------------------------------------------------------------------------
local pending
local events = CreateFrame("Frame")

local function Apply(enable)
	if not CVarExists() then
		Notify("Kinjara Input Swapper: setting '" .. CVAR .. "' not found on this client", 1, 0.5, 0)
		return
	end
	if InCombatLockdown() then
		pending = enable
		events:RegisterEvent("PLAYER_REGEN_ENABLED")
		Notify("Will switch to " .. (enable and "Controller" or "Keyboard") .. " mode after combat.", 1, 0.8, 0)
		return
	end
	SetCVarValue(CVAR, enable and ON_VALUE or OFF_VALUE)
	UpdateLook()
end

-- Confirmation popup shown before swapping (the swap reloads the UI).
StaticPopupDialogs["KINJARA_INPUT_SWAPPER_CONFIRM"] = {
	text = "%sSwitch to %s mode?\n\nThis will reload your interface.",
	button1 = YES,
	button2 = NO,
	OnAccept = function(self, enable)
		Apply(enable)
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
}

-- Ask to switch to Controller (enable = true) or Keyboard (enable = false) mode.
-- `reason` is an optional line shown above the question (e.g. "Controller connected.").
local function PromptSwitch(enable, reason)
	if not CVarExists() or IsEnabled() == enable then return end
	local prefix = reason and ("|cffffd100" .. reason .. "|r\n\n") or ""
	StaticPopup_Hide("KINJARA_INPUT_SWAPPER_CONFIRM")
	StaticPopup_Show("KINJARA_INPUT_SWAPPER_CONFIRM", prefix, enable and "Controller" or "Keyboard", enable)
end

-- Global so Bindings.xml / macros can call it: /run KinjaraInputSwapper_Toggle()
function KinjaraInputSwapper_Toggle()
	PromptSwitch(not IsEnabled())
end

---------------------------------------------------------------------------
-- Settings window
---------------------------------------------------------------------------
local settings = CreateFrame("Frame", "KinjaraInputSwapperSettings", UIParent)
settings:SetSize(380, 425)
settings:SetPoint("CENTER")
settings:SetFrameStrata("HIGH") -- below DIALOG so the color picker opens on top
settings:SetClampedToScreen(true)
settings:SetMovable(true)
settings:EnableMouse(true)
settings:RegisterForDrag("LeftButton")
settings:SetScript("OnDragStart", settings.StartMoving)
settings:SetScript("OnDragStop", settings.StopMovingOrSizing)
settings:Hide()
tinsert(UISpecialFrames, "KinjaraInputSwapperSettings") -- Escape closes it

-- Border + background
local border = settings:CreateTexture(nil, "BACKGROUND")
border:SetAllPoints()
border:SetColorTexture(0.35, 0.35, 0.35, 1)
local bg = settings:CreateTexture(nil, "BORDER")
bg:SetPoint("TOPLEFT", 1, -1)
bg:SetPoint("BOTTOMRIGHT", -1, 1)
bg:SetColorTexture(0.06, 0.06, 0.08, 0.95)

local title = settings:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
title:SetPoint("TOP", 0, -12)
title:SetText("Kinjara Input Swapper")

local close = CreateFrame("Button", nil, settings, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", 0, 0)

-- Sliders ------------------------------------------------------------------
-- Creates a labeled slider. `format(value)` builds the label text;
-- `onChange(value)` is called with the rounded value.
local function CreateSlider(anchor, offsetY, minValue, maxValue, lowLabel, highLabel, format, onChange)
	local label = settings:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	if anchor then
		label:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, offsetY)
	else
		label:SetPoint("TOPLEFT", 20, offsetY)
	end

	local slider = CreateFrame("Slider", nil, settings)
	slider:SetOrientation("HORIZONTAL")
	slider:SetSize(340, 17)
	slider:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -8)
	slider:SetMinMaxValues(minValue, maxValue)
	slider:SetValueStep(1)
	if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
	slider:EnableMouseWheel(true)

	local track = slider:CreateTexture(nil, "BACKGROUND")
	track:SetPoint("LEFT")
	track:SetPoint("RIGHT")
	track:SetHeight(6)
	track:SetColorTexture(0.25, 0.25, 0.3, 1)

	slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")

	local lowText = slider:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	lowText:SetPoint("TOPLEFT", slider, "BOTTOMLEFT", 0, -2)
	lowText:SetText(lowLabel)
	local highText = slider:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	highText:SetPoint("TOPRIGHT", slider, "BOTTOMRIGHT", 0, -2)
	highText:SetText(highLabel)

	slider:SetScript("OnValueChanged", function(self, value)
		value = math.floor(value + 0.5)
		label:SetText(format(value))
		if db then onChange(value) end
	end)
	slider:SetScript("OnMouseWheel", function(self, delta)
		self:SetValue(self:GetValue() + delta)
	end)

	slider.label = label
	slider.format = format
	return slider
end

local opacitySlider = CreateSlider(nil, -48, 0, 100, "0%", "100%",
	function(v) return "Icon opacity: " .. v .. "%" end,
	function(v) SetIdleAlpha(v / 100) end)

local sizeSlider = CreateSlider(opacitySlider, -24, MIN_SIZE, MAX_SIZE, tostring(MIN_SIZE), tostring(MAX_SIZE),
	function(v) return "Icon size: " .. v end,
	function(v)
		db.size = v
		button:SetSize(v, v)
	end)

-- Icon style (Colored / White) ---------------------------------------------
local styleLabel = settings:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
styleLabel:SetPoint("TOPLEFT", sizeSlider, "BOTTOMLEFT", 0, -24)
styleLabel:SetText("Icon style:")

local styleButtons = {}
local SelectStyle -- defined below

local function CreateStyleOption(style, text, anchor, offsetX)
	local box = CreateFrame("CheckButton", nil, settings)
	box:SetSize(24, 24)
	box:SetPoint("LEFT", anchor, "RIGHT", offsetX, 0)
	box:SetNormalTexture("Interface\\Buttons\\UI-RadioButton")
	box:GetNormalTexture():SetTexCoord(0, 0.25, 0, 1)
	box:SetCheckedTexture("Interface\\Buttons\\UI-RadioButton")
	box:GetCheckedTexture():SetTexCoord(0.25, 0.5, 0, 1)
	box:SetHighlightTexture("Interface\\Buttons\\UI-RadioButton", "ADD")
	box:GetHighlightTexture():SetTexCoord(0.5, 0.75, 0, 1)

	local label = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	label:SetPoint("LEFT", box, "RIGHT", 2, 0)
	label:SetText(text)
	box.label = label

	box:SetScript("OnClick", function()
		SelectStyle(style)
	end)
	styleButtons[style] = box
	return box
end

function SelectStyle(style)
	db.iconStyle = style
	for s, b in pairs(styleButtons) do
		b:SetChecked(s == style)
	end
	UpdateLook()
end

local colorOption = CreateStyleOption("color", "Colored", styleLabel, 8)
local whiteOption = CreateStyleOption("white", "White", colorOption.label, 14)
local customOption = CreateStyleOption("custom", "Custom", whiteOption.label, 14)

-- Color swatches -----------------------------------------------------------
-- Opens the game's color wheel for db[key]; onChange() runs on every change.
local function OpenColorPicker(key, onChange)
	local old = db[key]
	local function Set(r, g, b)
		db[key] = { r = r, g = g, b = b }
		onChange()
	end
	local function OnColorChanged()
		Set(ColorPickerFrame:GetColorRGB())
	end
	local function OnCancel()
		Set(old.r, old.g, old.b)
	end

	if ColorPickerFrame.SetupColorPickerAndShow then
		-- Newer clients
		ColorPickerFrame:SetupColorPickerAndShow({
			r = old.r, g = old.g, b = old.b,
			hasOpacity = false,
			swatchFunc = OnColorChanged,
			cancelFunc = OnCancel,
		})
	else
		-- Older clients
		ColorPickerFrame.hasOpacity = false
		ColorPickerFrame.func = OnColorChanged
		ColorPickerFrame.cancelFunc = OnCancel
		ColorPickerFrame.previousValues = { old.r, old.g, old.b }
		ColorPickerFrame:SetColorRGB(old.r, old.g, old.b)
		ColorPickerFrame:Hide()
		ColorPickerFrame:Show()
	end
end

local swatches = {}

-- A small clickable color square bound to db[key].
local function CreateSwatch(key, tooltip, onClick)
	local swatch = CreateFrame("Button", nil, settings)
	swatch:SetSize(18, 18)
	local swatchBorder = swatch:CreateTexture(nil, "BACKGROUND")
	swatchBorder:SetAllPoints()
	swatchBorder:SetColorTexture(0.8, 0.8, 0.8, 1)
	local swatchColor = swatch:CreateTexture(nil, "ARTWORK")
	swatchColor:SetPoint("TOPLEFT", 2, -2)
	swatchColor:SetPoint("BOTTOMRIGHT", -2, 2)

	function swatch:Refresh()
		local c = db[key]
		swatchColor:SetColorTexture(c.r, c.g, c.b, 1)
	end

	swatch:SetScript("OnClick", onClick)
	swatch:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(tooltip)
		GameTooltip:Show()
	end)
	swatch:SetScript("OnLeave", function() GameTooltip:Hide() end)
	table.insert(swatches, swatch)
	return swatch
end

-- Custom icon color (clicking also selects "Custom")
local customSwatch
customSwatch = CreateSwatch("customColor", "Pick custom icon color", function()
	SelectStyle("custom")
	OpenColorPicker("customColor", function()
		customSwatch:Refresh()
		UpdateLook()
	end)
end)
customSwatch:SetPoint("LEFT", customOption.label, "RIGHT", 6, 0)

-- Checkboxes ---------------------------------------------------------------
local checkboxes = {}

-- Creates a checkbox bound to db[key], placed below `anchor`.
-- `onChange` (optional) runs after the value changes.
local function CreateCheckbox(key, text, anchor, offsetY, onChange)
	local box = CreateFrame("CheckButton", nil, settings)
	box:SetSize(24, 24)
	box:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, offsetY)
	box:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
	box:SetPushedTexture("Interface\\Buttons\\UI-CheckBox-Down")
	box:SetHighlightTexture("Interface\\Buttons\\UI-CheckBox-Highlight", "ADD")
	box:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")

	local label = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	label:SetPoint("LEFT", box, "RIGHT", 4, 0)
	label:SetPoint("RIGHT", settings, "RIGHT", -16, 0) -- wrap instead of overflowing
	label:SetJustifyH("LEFT")
	label:SetText(text)

	box:SetScript("OnClick", function(self)
		db[key] = self:GetChecked() and true or false
		if onChange then onChange() end
	end)
	box.key = key
	table.insert(checkboxes, box)
	return box
end

-- Background ---------------------------------------------------------------
local bgBox = CreateCheckbox("showBackground", "Show background", styleLabel, -20, UpdateBackground)
bgBox:SetPoint("TOPLEFT", styleLabel, "BOTTOMLEFT", -4, -20)

local bgSwatch
bgSwatch = CreateSwatch("bgColor", "Pick background color", function()
	OpenColorPicker("bgColor", function()
		bgSwatch:Refresh()
		UpdateBackground()
	end)
end)
bgSwatch:SetPoint("LEFT", bgBox, "RIGHT", 120, 0)

local bgSlider = CreateSlider(bgBox, -10, 0, 100, "0%", "100%",
	function(v) return "Background opacity: " .. v .. "%" end,
	function(v)
		db.bgAlpha = v / 100
		UpdateBackground()
	end)
bgSlider.label:SetPoint("TOPLEFT", bgBox, "BOTTOMLEFT", 4, -10)

-- Other options ------------------------------------------------------------
local lockBox = CreateCheckbox("locked", "Lock button position", bgSlider, -24)
lockBox:SetPoint("TOPLEFT", bgSlider, "BOTTOMLEFT", -4, -24)
local connectBox = CreateCheckbox("promptOnConnect", "Prompt to swap when controller connects", lockBox, -4)
local disconnectBox = CreateCheckbox("promptOnDisconnect", "Prompt to swap when controller disconnects", connectBox, -4)

-- Fill in current values whenever the window opens
settings:SetScript("OnShow", function()
	for s, value in pairs({
		[opacitySlider] = math.floor(db.idleAlpha * 100 + 0.5),
		[sizeSlider] = db.size,
		[bgSlider] = math.floor(db.bgAlpha * 100 + 0.5),
	}) do
		s:SetValue(value)
		s.label:SetText(s.format(value))
	end
	for _, box in ipairs(checkboxes) do
		box:SetChecked(db[box.key])
	end
	for style, box in pairs(styleButtons) do
		box:SetChecked(db.iconStyle == style)
	end
	for _, swatch in ipairs(swatches) do
		swatch:Refresh()
	end
end)

local function ToggleSettings()
	if settings:IsShown() then
		settings:Hide()
	else
		settings:Show()
	end
end

---------------------------------------------------------------------------
-- Button scripts
---------------------------------------------------------------------------
button:SetScript("OnClick", function(self, mouseButton)
	if mouseButton == "RightButton" then
		ToggleSettings()
	else
		KinjaraInputSwapper_Toggle()
	end
end)

button:SetScript("OnDragStart", function(self)
	if not db.locked then
		self:StartMoving()
	end
end)

button:SetScript("OnDragStop", function(self)
	self:StopMovingOrSizing()
	local point, _, relPoint, x, y = self:GetPoint()
	db.point, db.relPoint = point, relPoint
	db.x, db.y = x, y
end)

button:SetScript("OnEnter", function(self)
	FadeTo(HOVER_ALPHA)
	ShowTooltip(self)
end)
button:SetScript("OnLeave", function()
	FadeTo(db.idleAlpha)
	GameTooltip:Hide()
end)

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("CVAR_UPDATE")
-- Controller events (wrapped in pcall in case this client doesn't have them)
pcall(events.RegisterEvent, events, "GAME_PAD_CONNECTED")
pcall(events.RegisterEvent, events, "GAME_PAD_DISCONNECTED")

local readyAt = math.huge -- ignore controller "connected" events until after startup

events:SetScript("OnEvent", function(self, event, arg1)
	if event == "GAME_PAD_CONNECTED" then
		if db and db.promptOnConnect and GetTime() >= readyAt then
			PromptSwitch(true, "Controller connected.")
		end
		return
	elseif event == "GAME_PAD_DISCONNECTED" then
		if db and db.promptOnDisconnect then
			PromptSwitch(false, "Controller disconnected.")
		end
		return
	end

	if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
		KinjaraInputSwapperDB = KinjaraInputSwapperDB or {}
		db = KinjaraInputSwapperDB
		for key, value in pairs(DEFAULTS) do
			if db[key] == nil then db[key] = value end
		end
		button:SetSize(db.size, db.size)
		button:ClearAllPoints()
		button:SetPoint(db.point or "CENTER", UIParent, db.relPoint or "CENTER", db.x or 0, db.y or 200)
		fadeTarget = db.idleAlpha
		button:SetAlpha(db.idleAlpha)
		UpdateLook()
		UpdateBackground()
	elseif event == "PLAYER_ENTERING_WORLD" then
		readyAt = GetTime() + STARTUP_GRACE
		UpdateLook()
	elseif event == "CVAR_UPDATE" then
		UpdateLook() -- stay in sync if the setting is changed elsewhere
	elseif event == "PLAYER_REGEN_ENABLED" then
		self:UnregisterEvent("PLAYER_REGEN_ENABLED")
		if pending ~= nil then
			local value = pending
			pending = nil
			Apply(value)
		end
	end
end)
