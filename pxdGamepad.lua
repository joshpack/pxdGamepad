-- pxd Gamepad: when a controller connects, ask once whether to switch to controller mode.
-- Yes = turns on "Enable Gamepad UI" (the game reloads the interface). No = nothing happens.
-- Slimmed down from Kinjara Input Swapper (MIT, (c) 2026 Kinjara).

local CVAR, ON, OFF = "InputDeviceInterfaceStyle", "1", "0"
local STARTUP_GRACE = 5   -- the game reports an already-plugged-in controller at login; ignore that
local ICON = "Interface/AddOns/pxdGamepad/controller"

local GetCVarValue = (C_CVar and C_CVar.GetCVar) or GetCVar
local SetCVarValue = (C_CVar and C_CVar.SetCVar) or SetCVar

local function IsOn() return GetCVarValue(CVAR) == ON end

local events = CreateFrame("Frame")
local pendingSwitch = false

local db
-- sets the option, checks it really changed, then reloads so the game picks it up
local function Apply(enable)
  local want = enable and ON or OFF
  local ok, err = pcall(SetCVarValue, CVAR, want)
  if GetCVarValue(CVAR) ~= want then pcall(ConsoleExec, CVAR .. " " .. want) end   -- second way to set it
  local now = GetCVarValue(CVAR)
  DEFAULT_CHAT_FRAME:AddMessage("|cff00e5ffpxd Gamepad|r: " .. CVAR .. " = " .. tostring(now)
    .. (ok and "" or (" (error: " .. tostring(err) .. ")")) .. (now == want and ", reloading..." or " (wanted " .. want .. ", reloading anyway)"), 1, 1, 0.6)
  -- reload either way: the interface only picks the new mode up on a reload
  C_Timer.After(0.7, ReloadUI)
end
local function Switch(enable)
  if InCombatLockdown() then
    pendingSwitch = enable and "on" or "off"
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    UIErrorsFrame:AddMessage("pxd Gamepad: switching modes after combat.", 1, 0.8, 0)
    return
  end
  Apply(enable)
end

-- own flat window (no Blizzard popup, so nothing can get blocked)
local popup
local target = true
local head, body
local function Ask(enable, reason)
  if GetCVarValue(CVAR) == nil or IsOn() == enable then return end
  target = enable
  if not popup then
    popup = CreateFrame("Frame", "pxdGamepadPopup", UIParent, "BackdropTemplate")
    popup:SetSize(380, 130)
    popup:SetPoint("CENTER", 0, 160)
    popup:SetFrameStrata("DIALOG")
    popup:SetBackdrop({ bgFile = "Interface/Buttons/WHITE8x8", edgeFile = "Interface/Buttons/WHITE8x8", edgeSize = 1 })
    popup:SetBackdropColor(0.05, 0.05, 0.1, 0.96)
    popup:SetBackdropBorderColor(0, 0.9, 1, 1)
    popup:EnableMouse(true)
    -- controller: A (PAD1) = Yes, B (PAD2) = No
    popup:EnableGamePadButton(true)
    popup:SetScript("OnGamePadButtonDown", function(self, key)
      if key == "PAD1" then self:Hide(); Switch(target)
      elseif key == "PAD2" then self:Hide() end
    end)

    local icon = popup:CreateTexture(nil, "ARTWORK")
    icon:SetSize(88, 88); icon:SetPoint("LEFT", 14, 0)
    icon:SetTexture(ICON, nil, nil, "TRILINEAR")

    head = popup:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    head:SetPoint("TOPLEFT", icon, "TOPRIGHT", 14, -4)
    head:SetTextColor(0, 0.9, 1)
    body = popup:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    body:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -6)
    body:SetPoint("RIGHT", popup, "RIGHT", -14, 0)
    body:SetJustifyH("LEFT")

    local function Button(text, x, primary, onClick)
      local b = CreateFrame("Button", nil, popup, "BackdropTemplate")
      b:SetSize(80, 24); b:SetPoint("BOTTOMRIGHT", x, 12)
      b:SetBackdrop({ bgFile = "Interface/Buttons/WHITE8x8", edgeFile = "Interface/Buttons/WHITE8x8", edgeSize = 1 })
      local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
      fs:SetPoint("CENTER"); fs:SetText(text)
      local function paint(over)
        if primary then b:SetBackdropColor(0, over and 0.75 or 0.6, over and 0.9 or 0.75, 1); b:SetBackdropBorderColor(0, 0.9, 1, 1)
        else b:SetBackdropColor(over and 0.25 or 0.15, over and 0.25 or 0.15, over and 0.32 or 0.2, 1); b:SetBackdropBorderColor(0.4, 0.4, 0.5, 1) end
      end
      paint(false)
      b:SetScript("OnEnter", function() paint(true) end)
      b:SetScript("OnLeave", function() paint(false) end)
      b:SetScript("OnClick", onClick)
    end
    Button("Yes", -14, true, function() popup:Hide(); Switch(target) end)
    Button("No", -104, false, function() popup:Hide() end)
  end
  head:SetText(reason or (enable and "Controller mode" or "Keyboard mode"))
  body:SetText("Switch to " .. (enable and "controller" or "keyboard") .. " mode?\nThis reloads your interface.")
  popup:Show()
end

local readyAt = math.huge
events:RegisterEvent("PLAYER_ENTERING_WORLD")
pcall(events.RegisterEvent, events, "GAME_PAD_CONNECTED")
events:SetScript("OnEvent", function(self, event)
  if event == "GAME_PAD_CONNECTED" then
    if GetTime() >= readyAt then Ask(true, "Controller connected") end
  elseif event == "PLAYER_ENTERING_WORLD" then
    readyAt = GetTime() + STARTUP_GRACE
  elseif event == "PLAYER_REGEN_ENABLED" then
    self:UnregisterEvent("PLAYER_REGEN_ENABLED")
    if pendingSwitch then local v = pendingSwitch == "on"; pendingSwitch = false; Apply(v) end
  end
end)

SLASH_PXDGAMEPAD1 = "/pxdgamepad"
SlashCmdList["PXDGAMEPAD"] = function() if popup then popup:Hide() end; Ask(not IsOn()) end

-- small icon button to switch by hand: click = ask, drag = move (Shift not needed)
local button = CreateFrame("Button", "pxdGamepadButton", UIParent)
button:SetSize(43, 43); button:SetFrameStrata("MEDIUM")
button:SetClampedToScreen(true); button:SetMovable(true)
button:RegisterForDrag("LeftButton")
-- solid backing so the button can always be seen, even if the picture is slow to load
local back = button:CreateTexture(nil, "BACKGROUND")
back:SetAllPoints(); back:SetColorTexture(0, 0.9, 1, 1)
local backIn = button:CreateTexture(nil, "BORDER")
backIn:SetPoint("TOPLEFT", 2, -2); backIn:SetPoint("BOTTOMRIGHT", -2, 2); backIn:SetColorTexture(0.12, 0.1, 0.3, 1)
local tex = button:CreateTexture(nil, "ARTWORK")
tex:SetAllPoints(); tex:SetTexture(ICON, nil, nil, "TRILINEAR")
local glow = button:CreateTexture(nil, "HIGHLIGHT")
glow:SetAllPoints(); glow:SetTexture(ICON, nil, nil, "TRILINEAR"); glow:SetBlendMode("ADD"); glow:SetAlpha(0.4)
local function Look() tex:SetDesaturated(false); tex:SetAlpha(1); button:SetAlpha(1) end
button:SetScript("OnClick", function() if popup then popup:Hide() end; Ask(not IsOn()) end)
button:SetScript("OnDragStart", function(self) self:StartMoving() end)
button:SetScript("OnDragStop", function(self)
  self:StopMovingOrSizing()
  local p, _, rp, x, y = self:GetPoint()
  if db then db.pos = { p, rp, x, y } end
end)
button:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:AddLine("pxd Gamepad")
  GameTooltip:AddLine(IsOn() and "Controller mode. Click to switch to keyboard." or "Keyboard mode. Click to switch to controller.", 1, 1, 1)
  GameTooltip:AddLine("Drag to move", 0.7, 0.7, 0.7)
  GameTooltip:Show()
end)
button:SetScript("OnLeave", function() GameTooltip:Hide() end)
button:SetPoint("CENTER", UIParent, "CENTER", 0, 200)
-- with the pxd hub installed the on-screen button is replaced by a menu entry
if pxdHub and pxdHub.Register then
  pxdHub.Register("pxd Gamepad", function() if popup then popup:Hide() end; Ask(not IsOn()) end, "Switch between keyboard and controller mode")
  button:Hide()
end
local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:RegisterEvent("CVAR_UPDATE")
loader:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then
    pxdGamepadDB = pxdGamepadDB or {}
    db = pxdGamepadDB
    if db.pos then button:ClearAllPoints(); button:SetPoint(db.pos[1], UIParent, db.pos[2], db.pos[3], db.pos[4]) end
  end
  Look()
end)
