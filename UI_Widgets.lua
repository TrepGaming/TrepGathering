local _, ns = ...

-- Shared look. Two skins:
--   * "forever": the default, built from the game's own dialog, tooltip and button art (gold
--     on dark stone), so it sits with WoW Forever's own windows.
--   * "eui": EllesmereUI's look, applied through its public skinning API
--     (EllesmereUI.RegisterSkin, documented in EllesmereUI's SKINNING_API.md). It is the
--     default whenever EllesmereUI is loaded; Settings can force either one.
-- Every widget made here is remembered so the EllesmereUI skin can repaint it.

local UI = {}
ns.UI = UI

UI.COLORS = {
	accent = "|cffffd100",
	gold = "|cffffd100",
	muted = "|cff9d9d9d",
	good = "|cff1eff00",
	warn = "|cffff8040",
}
UI.ACCENT_RGB = { 1, 0.82, 0 }

local reg = { windows = {}, panels = {}, insets = {}, buttons = {}, checks = {}, radios = {}, edits = {}, closes = {}, icons = {}, bars = {}, texts = {} }
UI.registry = reg
local skin -- EllesmereUI's S table once its callback ran and our skin choice allows it

local WINDOW_BACKDROP = {
	bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
	edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
	tile = true, tileSize = 32, edgeSize = 24,
	insets = { left = 6, right = 6, top = 6, bottom = 6 },
}
local INSET_BACKDROP = {
	bgFile = "Interface\\Buttons\\WHITE8X8",
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	tile = false, edgeSize = 12,
	insets = { left = 3, right = 3, top = 3, bottom = 3 },
}
local ICON_BACKDROP = {
	bgFile = "Interface\\Buttons\\WHITE8X8",
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	tile = false, edgeSize = 10,
	insets = { left = 2, right = 2, top = 2, bottom = 2 },
}

local function ensureBackdrop(frame)
	if not frame.SetBackdrop then Mixin(frame, BackdropTemplateMixin) end
end

function UI.SkinName() return skin and "eui" or "forever" end

function UI.EUIAvailable()
	return EllesmereUI ~= nil and type(EllesmereUI.RegisterSkin) == "function"
end

-- ---------------------------------------------------------------------------
-- Containers
-- ---------------------------------------------------------------------------
function UI.Window(frame)
	ensureBackdrop(frame)
	frame:SetBackdrop(WINDOW_BACKDROP)
	frame:SetBackdropColor(1, 1, 1, 1)
	frame:SetBackdropBorderColor(1, 1, 1, 1)
	table.insert(reg.windows, frame)
	if skin then skin.Shell(frame) end
end

-- A popup panel (flyouts, zone detail): fully opaque.
function UI.Panel(frame)
	ensureBackdrop(frame)
	frame:SetBackdrop(WINDOW_BACKDROP)
	frame:SetBackdropColor(1, 1, 1, 1)
	frame:SetBackdropBorderColor(1, 0.82, 0.2, 1)
	-- A solid fill under the tiled background so nothing behind shows through.
	if not frame.solidBg then
		local bg = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
		bg:SetPoint("TOPLEFT", 5, -5)
		bg:SetPoint("BOTTOMRIGHT", -5, 5)
		bg:SetColorTexture(0.03, 0.03, 0.03, 1)
		frame.solidBg = bg
	end
	table.insert(reg.panels, frame)
	if skin then skin.Panel(frame) end
end

function UI.Inset(parent)
	local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	f:SetBackdrop(INSET_BACKDROP)
	f:SetBackdropColor(0, 0, 0, 0.55)
	f:SetBackdropBorderColor(0.6, 0.5, 0.25, 0.8)
	table.insert(reg.insets, f)
	if skin then skin.Panel(f, { inset = true }) end
	return f
end

-- ---------------------------------------------------------------------------
-- Text
-- ---------------------------------------------------------------------------
-- A font string. Give it a width to make it wrap inside its box.
function UI.Text(parent, template, text, justify, width)
	local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
	if text then fs:SetText(text) end
	if justify then fs:SetJustifyH(justify) end
	if width then
		fs:SetWidth(width)
		fs:SetWordWrap(true)
	end
	table.insert(reg.texts, fs)
	if skin then skin.Font(fs) end
	return fs
end

-- ---------------------------------------------------------------------------
-- Widgets
-- ---------------------------------------------------------------------------
function UI.Button(parent, text, width, height)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width or 100, height or 24)
	b:SetText(text)
	local fs = b:GetFontString()
	if fs and fs:GetStringWidth() + 24 > b:GetWidth() then b:SetWidth(fs:GetStringWidth() + 24) end
	table.insert(reg.buttons, b)
	if skin then skin.Button(b); skin.WhiteButtonLabel(b) end
	return b
end

function UI.Close(btn)
	table.insert(reg.closes, btn)
	if skin then skin.CloseButton(btn) end
	return btn
end

function UI.EditBox(e)
	table.insert(reg.edits, e)
	if skin then skin.EditBox(e) end
	return e
end

function UI.Bar(bar)
	bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
	bar:SetStatusBarColor(0.95, 0.72, 0.1)
	table.insert(reg.bars, bar)
	if skin then skin.ApplyBarFill(bar) end
	return bar
end

-- lockKey (optional): while ns.db[lockKey] is true the frame can't be dragged.
function UI.Movable(frame, saveKey, lockKey)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetClampedToScreen(true)
	frame:SetScript("OnDragStart", function(self)
		if lockKey and ns.db and ns.db[lockKey] then return end
		if not (InCombatLockdown() and self:IsProtected()) then self:StartMoving() end
	end)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local point, _, relPoint, x, y = self:GetPoint()
		ns.char[saveKey] = { point, relPoint, x, y }
	end)
end

-- Floating windows that share the MEDIUM strata (the gathering HUD and the Fishing HUD) stack by
-- use: the one opened or clicked last comes to the front. A window raises itself when shown and
-- when clicked anywhere inside it, child buttons included. Call this after the window's own
-- OnShow script is set (SetScript would replace the hook). A window that holds secure buttons
-- (the Fishing HUD) can't change its level in combat, so it isn't raised then.
local stackable = {}
local function raise(frame)
	if not frame:IsShown() then return end
	if InCombatLockdown() and frame:IsProtected() then return end
	frame:Raise()
end

local function stackableUnderMouse()
	local foci
	if GetMouseFoci then foci = GetMouseFoci()
	elseif GetMouseFocus then foci = { GetMouseFocus() } end
	for _, f in ipairs(foci or {}) do
		while f do
			if stackable[f] then return f end
			f = f.GetParent and f:GetParent()
		end
	end
end

local clickWatcher = CreateFrame("Frame")
clickWatcher:SetScript("OnEvent", function()
	local f = stackableUnderMouse()
	if f then raise(f) end
end)
local watching = false

function UI.Stackable(frame)
	stackable[frame] = true
	frame:SetToplevel(true)
	frame:HookScript("OnShow", raise)
	frame:HookScript("OnMouseDown", raise)
	if not watching then
		-- Clicks on a window's child buttons don't reach its own OnMouseDown; this catches them.
		watching = pcall(clickWatcher.RegisterEvent, clickWatcher, "GLOBAL_MOUSE_DOWN")
	end
end

-- A small lock toggle for a window's title bar, wired to ns.db[key]. The key icon is in full
-- color while locked and faded while the window can be dragged.
local lockButtons = {}
function UI.LockButton(parent, key, what)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(18, 18)
	local t = b:CreateTexture(nil, "ARTWORK")
	t:SetAllPoints()
	t:SetTexture("Interface\\Icons\\INV_Misc_Key_03")
	t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.tex = t
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	function b:Refresh()
		local locked = ns.db and ns.db[key]
		t:SetDesaturated(not locked)
		t:SetAlpha(locked and 1 or 0.55)
	end
	b:SetScript("OnClick", function(self)
		ns.db[key] = not ns.db[key]
		ns:Fire("SETTINGS_CHANGED")
		if self:IsMouseOver() and self:GetScript("OnEnter") then self:GetScript("OnEnter")(self) end
	end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		local locked = ns.db and ns.db[key]
		GameTooltip:SetText(locked and (what .. " locked") or (what .. " unlocked"), 1, 1, 1)
		GameTooltip:AddLine(locked and "Click to unlock it, so you can drag it." or "Drag to move it. Click to lock it in place.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", GameTooltip_Hide)
	b:SetScript("OnShow", b.Refresh)
	lockButtons[#lockButtons + 1] = b
	return b
end
ns:Listen("SETTINGS_CHANGED", function() for _, b in ipairs(lockButtons) do b:Refresh() end end)
ns:Listen("DB_READY", function() for _, b in ipairs(lockButtons) do b:Refresh() end end)

function UI.RestorePosition(frame, saveKey, default)
	frame:ClearAllPoints()
	local p = ns.char[saveKey]
	if p then
		frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	else
		frame:SetPoint(unpack(default))
	end
end

-- Square icon button. The icon sits inside a slot with an even border, so it never spills out.
-- Works on secure buttons too (only regions and a child frame are added).
function UI.StyleIconButton(b, size, label)
	b:SetSize(size, size)
	local slot = CreateFrame("Frame", nil, b, "BackdropTemplate")
	slot:SetAllPoints()
	slot:SetBackdrop(ICON_BACKDROP)
	slot:SetBackdropColor(0, 0, 0, 0.75)
	slot:SetBackdropBorderColor(0.8, 0.65, 0.25, 1)
	slot:SetFrameLevel(math.max(0, b:GetFrameLevel() - 1))
	slot:EnableMouse(false)
	b.slot = slot
	local icon = b:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("TOPLEFT", 3, -3)
	icon:SetPoint("BOTTOMRIGHT", -3, 3)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.icon = icon
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetPoint("TOPLEFT", 3, -3)
	hl:SetPoint("BOTTOMRIGHT", -3, 3)
	hl:SetColorTexture(1, 1, 1, 0.15)
	local count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	count:SetPoint("BOTTOMRIGHT", -3, 3)
	b.count = count
	local badge = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	badge:SetPoint("TOPRIGHT", -3, -3)
	b.badge = badge
	if label then
		local l = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		l:SetPoint("TOP", b, "BOTTOM", 0, -3)
		l:SetText(label)
		b.label = l
		table.insert(reg.texts, l)
	end
	local hint = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	hint:SetPoint("TOP", b.label or b, "BOTTOM", 0, -1)
	b.hint = hint
	table.insert(reg.icons, b)
	if skin then UI.SkinIconForEUI(b) end
	return b
end

function UI.SkinIconForEUI(b)
	if not skin then return end
	b.slot:SetBackdrop(nil)
	b.icon:ClearAllPoints()
	b.icon:SetPoint("TOPLEFT", 1, -1)
	b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
	skin.SquareIcon(b.icon, b)
	if b.label then skin.Font(b.label) end
end

function UI.SetDesaturated(b, off)
	if b.icon then b.icon:SetDesaturated(off) end
	b:SetAlpha(off and 0.55 or 1)
end

-- Checkbox with label, wired to ns.db[key].
function UI.Check(parent, label, key, onChange, tooltip, width)
	local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	c:SetSize(24, 24)
	local fs = UI.Text(c, "GameFontHighlight", label, "LEFT", width or 280)
	fs:SetPoint("LEFT", c, "RIGHT", 4, 0)
	c.labelText = fs
	c:SetScript("OnShow", function(self) self:SetChecked(ns.db[key] and true or false) end)
	c:SetScript("OnClick", function(self)
		ns.db[key] = self:GetChecked() and true or false
		if onChange then onChange(ns.db[key]) end
		ns:Fire("SETTINGS_CHANGED")
	end)
	if tooltip then
		c:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(label, 1, 1, 1)
			GameTooltip:AddLine(tooltip, nil, nil, nil, true)
			GameTooltip:Show()
		end)
		c:SetScript("OnLeave", GameTooltip_Hide)
	end
	table.insert(reg.checks, c)
	if skin then skin.Checkbox(c) end
	return c
end

function UI.Radio(parent, label, width)
	local r = CreateFrame("CheckButton", nil, parent, "UIRadioButtonTemplate")
	local t = UI.Text(r, "GameFontHighlight", label, "LEFT", width or 300)
	t:SetPoint("LEFT", r, "RIGHT", 4, 0)
	r.labelText = t
	table.insert(reg.radios, r)
	if skin then skin.Checkbox(r) end
	return r
end

-- Show the key bound to a binding action, short form, or "".
function UI.KeyHint(action)
	local key = GetBindingKey(action)
	if not key then return "" end
	return GetBindingText(key, "KEY_", true) or key
end

-- Pooled list rows with mouse-wheel scrolling and an optional gamepad cursor.
-- A small dropdown: a button showing the current choice; clicking opens a list below it.
-- options = { { value, label }, ... }; get() returns the current value; set(value) stores a pick.
function UI.Dropdown(parent, width, get, set, options)
	local dd = CreateFrame("Button", nil, parent, "BackdropTemplate")
	dd:SetSize(width, 22)
	ensureBackdrop(dd)
	dd:SetBackdrop(INSET_BACKDROP)
	dd:SetBackdropColor(0, 0, 0, 0.6)
	dd:SetBackdropBorderColor(0.6, 0.5, 0.25, 0.9)
	local text = dd:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	text:SetPoint("LEFT", 8, 0)
	text:SetPoint("RIGHT", -22, 0)
	text:SetJustifyH("LEFT")
	local arrow = dd:CreateTexture(nil, "ARTWORK")
	arrow:SetSize(14, 14)
	arrow:SetPoint("RIGHT", -5, 0)
	arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
	local menu = CreateFrame("Frame", nil, dd, "BackdropTemplate")
	ensureBackdrop(menu)
	menu:SetBackdrop(INSET_BACKDROP)
	menu:SetBackdropColor(0.05, 0.05, 0.05, 0.97)
	menu:SetBackdropBorderColor(0.6, 0.5, 0.25, 1)
	menu:SetPoint("TOPLEFT", dd, "BOTTOMLEFT", 0, -1)
	menu:SetPoint("TOPRIGHT", dd, "BOTTOMRIGHT", 0, -1)
	menu:SetHeight(#options * 20 + 8)
	menu:SetFrameStrata("DIALOG")
	menu:Hide()
	local function labelOf(v)
		for _, o in ipairs(options) do if o[1] == v then return o[2] end end
		return options[1] and options[1][2] or ""
	end
	for i, o in ipairs(options) do
		local b = CreateFrame("Button", nil, menu)
		b:SetHeight(20)
		b:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 20)
		b:SetPoint("TOPRIGHT", -4, -4 - (i - 1) * 20)
		local t = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		t:SetPoint("LEFT", 6, 0)
		t:SetText(o[2])
		b:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
		b:GetHighlightTexture():SetVertexColor(1, 0.82, 0, 0.15)
		b:SetScript("OnClick", function() menu:Hide(); set(o[1]); dd:Refresh() end)
	end
	dd:SetScript("OnClick", function() menu:SetShown(not menu:IsShown()) end)
	dd:SetScript("OnHide", function() menu:Hide() end)
	function dd:Refresh() text:SetText(labelOf(get())) end
	local baseSetEnabled = dd.SetEnabled
	function dd:SetEnabled(on)
		baseSetEnabled(self, on and true or false)
		self:SetAlpha(on and 1 or 0.45)
		if not on then menu:Hide() end
	end
	dd:Refresh()
	table.insert(reg.texts, text)
	if skin then skin.Font(text) end
	return dd
end

function UI.List(parent, rowHeight, numRows, buildRow)
	local list = CreateFrame("Frame", nil, parent)
	list.rows, list.offset, list.data, list.rowHeight = {}, 0, {}, rowHeight
	list.selected = nil
	for i = 1, numRows do
		local row = CreateFrame("Button", nil, list)
		row:SetHeight(rowHeight)
		row:SetPoint("TOPLEFT", 0, -(i - 1) * rowHeight)
		row:SetPoint("RIGHT", list, "RIGHT", -10, 0)
		local sel = row:CreateTexture(nil, "BACKGROUND")
		sel:SetAllPoints()
		sel:SetColorTexture(1, 0.82, 0, 0.15)
		sel:Hide()
		row.selTex = sel
		local hover = row:CreateTexture(nil, "HIGHLIGHT")
		hover:SetAllPoints()
		hover:SetColorTexture(1, 1, 1, 0.07)
		buildRow(row, i)
		list.rows[i] = row
	end
	local bar = CreateFrame("Slider", nil, list)
	bar:SetPoint("TOPRIGHT", 0, 0)
	bar:SetPoint("BOTTOMRIGHT", 0, 0)
	bar:SetWidth(6)
	bar:SetOrientation("VERTICAL")
	bar:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
	bar:GetThumbTexture():SetVertexColor(1, 0.82, 0, 0.6)
	bar:GetThumbTexture():SetSize(6, 30)
	local track = bar:CreateTexture(nil, "BACKGROUND")
	track:SetAllPoints()
	track:SetColorTexture(1, 1, 1, 0.05)
	bar:SetMinMaxValues(0, 0)
	bar:SetValueStep(1)
	bar:SetObeyStepOnDrag(true)
	bar:SetScript("OnValueChanged", function(_, v)
		v = math.floor(v + 0.5)
		if v ~= list.offset then list.offset = v; list:Refresh() end
	end)
	list.bar = bar

	list:EnableMouseWheel(true)
	list:SetScript("OnMouseWheel", function(self, delta) self:Scroll(-delta * 3) end)
	if list.SetClipsChildren then list:SetClipsChildren(true) end

	-- Rows that fit in the list's current height (never more than were built).
	function list:Visible()
		local h = self:GetHeight() or 0
		if h <= 0 then return #self.rows end
		return math.max(1, math.min(#self.rows, math.floor((h + 0.5) / self.rowHeight)))
	end
	function list:MaxOffset() return math.max(0, #self.data - self:Visible()) end
	function list:Scroll(n)
		self.offset = math.min(self:MaxOffset(), math.max(0, self.offset + n))
		self.bar:SetValue(self.offset)
		self:Refresh()
	end
	function list:SetData(data, update)
		self.data = data or {}
		self.offset = math.min(self.offset, self:MaxOffset())
		self.bar:SetMinMaxValues(0, self:MaxOffset())
		self.bar:SetShown(self:MaxOffset() > 0)
		if self.selected and self.selected > #self.data then self.selected = #self.data > 0 and #self.data or nil end
		self.update = update or self.update
		self:Refresh()
	end
	function list:Refresh()
		local visible = self:Visible()
		self.bar:SetMinMaxValues(0, self:MaxOffset())
		self.bar:SetShown(self:MaxOffset() > 0)
		for i, row in ipairs(self.rows) do
			local index = self.offset + i
			local item = i <= visible and self.data[index]
			row.index = index
			if item then
				row:Show()
				self.update(row, item, index)
				row.selTex:SetShown(self.selected == index)
			else
				row:Hide()
			end
		end
	end
	function list:MoveSelection(delta)
		if #self.data == 0 then return end
		self.selected = math.min(#self.data, math.max(1, (self.selected or 0) + delta))
		if self.selected <= self.offset then
			self.offset = self.selected - 1
		elseif self.selected > self.offset + self:Visible() then
			self.offset = self.selected - self:Visible()
		end
		self.bar:SetValue(self.offset)
		self:Refresh()
	end
	function list:SelectedItem() return self.selected and self.data[self.selected] end
	list:SetScript("OnSizeChanged", function(self)
		self.offset = math.min(self.offset, self:MaxOffset())
		if self.update then self:Refresh() end
	end)
	return list
end

-- ---------------------------------------------------------------------------
-- EllesmereUI skin
-- ---------------------------------------------------------------------------
local function setAccentFromEUI(S)
	local r, g, b = S.GetAccentColor()
	if r then
		UI.ACCENT_RGB = { r, g, b }
		UI.COLORS.accent = ("|cff%02x%02x%02x"):format(r * 255, g * 255, b * 255)
	end
end

local function applyEUI(S)
	skin = S
	setAccentFromEUI(S)
	for _, f in ipairs(reg.windows) do S.Shell(f) end
	for _, f in ipairs(reg.panels) do S.Panel(f); if f.solidBg then f.solidBg:Hide() end end
	for _, f in ipairs(reg.insets) do S.Panel(f, { inset = true }) end
	for _, b in ipairs(reg.buttons) do S.Button(b); S.WhiteButtonLabel(b) end
	for _, c in ipairs(reg.checks) do S.Checkbox(c) end
	for _, r in ipairs(reg.radios) do S.Checkbox(r) end
	for _, e in ipairs(reg.edits) do S.EditBox(e) end
	for _, c in ipairs(reg.closes) do S.CloseButton(c) end
	for _, b in ipairs(reg.bars) do S.ApplyBarFill(b) end
	for _, b in ipairs(reg.icons) do UI.SkinIconForEUI(b) end
	for _, t in ipairs(reg.texts) do S.Font(t) end
	S.OnLooksChanged(function()
		setAccentFromEUI(S)
		ns:Fire("SKIN_CHANGED")
	end)
	ns:Fire("SKIN_CHANGED")
end

-- Register with EllesmereUI (it loads before us via OptionalDeps). Its callback runs at login,
-- after our saved settings are loaded, and only if EUI's third-party skinning is on for us.
if UI.EUIAvailable() then
	EllesmereUI.RegisterSkin("TrepGathering", function(S)
		local choice = TrepGatheringDB and TrepGatheringDB.skin or "auto"
		if choice == "forever" then return end
		applyEUI(S)
	end)
end
