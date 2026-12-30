--[[
	NEXORA | Siam Accel   (standalone, client side, Luau)

	- Small UI with categories on the left. No logo button.
	- Press  -  (top right of the window) to hide it. Tap the screen 2 times quickly to bring it back.
	- Category "ยานพาหนะ": faster acceleration for the motorbike you are sitting on.
	  Top speed is NOT changed. The bike only gets to its top speed sooner
	  (stock is about 10 s, default here is 9 s, slider 8 - 10 s; the boost fades in over 3 s).

	How it works (from the game dump, BikeSpecs.accel):
	  the bike model carries Tune_Low / Tune_Mid / Tune_Top power multipliers that the client physics reads.
	  They are multiplied by 10 / Time while you sit on the bike and put back when you get off or turn it off.
	  Only Tune_Low / Tune_Mid are scaled by default. CONFIG.ScaleTop = true adds Tune_Top (skipped on bikes with Tune_GearMult > 1).
]]

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

if not game:IsLoaded() then game.Loaded:Wait() end
local LocalPlayer = Players.LocalPlayer

local CONFIG = {
	GuiName = "NEXORA_SiamAccel",
	StockTime = 10,    -- seconds the stock bike needs to reach top speed
	DefaultTime = 9,   -- target time with the script (closer to 10 = smaller change for the server to notice)
	MinTime = 8,       -- the slider cannot go below this, on purpose
	MaxTime = 10,
	BrakeHold = 2,    -- seconds the boost stays OFF after the brake is released (it is OFF while braking)
	RampSeconds = 3,    -- the boost fades in over this many seconds after you sit on the bike
	ScaleTop = false,   -- true also scales Tune_Top (stronger, but touches the top end of the curve)
	DoubleTapGap = 0.4,   -- seconds between the 2 taps that show the UI
	DoubleTapDist = 80,   -- max pixels between the 2 taps
}

-- run it twice = the old copy is removed first
local env = (getgenv and getgenv()) or _G
if env.NEXORA_SiamAccel_Stop then pcall(env.NEXORA_SiamAccel_Stop) end

local alive = true
local conns = {}
local function track(c) conns[#conns + 1] = c return c end

local cfg = {Accel = false, Time = CONFIG.DefaultTime}

-- =============================== UI HELPERS ===============================
local C = {
	bg = Color3.fromRGB(10, 10, 12), panel = Color3.fromRGB(18, 18, 22), card = Color3.fromRGB(30, 30, 36),
	line = Color3.fromRGB(90, 90, 100), text = Color3.fromRGB(240, 240, 245), mute = Color3.fromRGB(150, 150, 160),
	on = Color3.fromRGB(235, 235, 240), off = Color3.fromRGB(60, 60, 68),
}
local FONT = Enum.Font.GothamMedium

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end
local function corner(o, r) return new("UICorner", {CornerRadius = UDim.new(0, r)}, o) end
local function stroke(o, col, tr)
	return new("UIStroke", {Color = col, Transparency = tr or 0, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, o)
end
local function label(parent, text, size, color, pos, sz, align)
	return new("TextLabel", {
		BackgroundTransparency = 1, Text = text, TextSize = size, Font = FONT, TextColor3 = color,
		Position = pos, Size = sz, TextXAlignment = align or Enum.TextXAlignment.Left, TextWrapped = true,
	}, parent)
end

local function pickParent()
	local ok, h = pcall(function() return gethui and gethui() end)
	if ok and typeof(h) == "Instance" then return h end
	local ok2, cg = pcall(function() return game:GetService("CoreGui") end)
	if ok2 and cg then
		local t = Instance.new("Folder")
		local okp = pcall(function() t.Parent = cg end)
		t:Destroy()
		if okp then return cg end
	end
	return LocalPlayer:WaitForChild("PlayerGui")
end

local gui = new("ScreenGui", {
	Name = CONFIG.GuiName, ResetOnSpawn = false, IgnoreGuiInset = true,
	DisplayOrder = 100, -- below the game's human-check screen (200), so it can always be tapped
	 ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
pcall(function() if syn and syn.protect_gui then syn.protect_gui(gui) end end)
gui.Parent = pickParent()

-- =============================== WINDOW ===============================
local main = new("Frame", {
	Name = "Main", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(460, 280), BackgroundColor3 = C.bg, BorderSizePixel = 0, Active = true,
}, gui)
corner(main, 12)
stroke(main, C.line, 0.3)

local scale = new("UIScale", {}, main)
local function fit()
	local vp = gui.AbsoluteSize
	scale.Scale = math.clamp(math.min((vp.X - 16) / 460, (vp.Y - 16) / 280), 0.5, 1)
end
fit()
track(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit))

local bar = new("Frame", {Name = "Bar", Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1, Active = true}, main)
label(bar, "NEXORA | SIAM", 15, C.text, UDim2.fromOffset(14, 0), UDim2.new(1, -70, 1, 0))
local minBtn = new("TextButton", {
	Text = "-", Font = Enum.Font.GothamBold, TextSize = 22, TextColor3 = C.text, BackgroundColor3 = C.card,
	AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(34, 26), AutoButtonColor = true,
}, bar)
corner(minBtn, 7)
new("Frame", {Position = UDim2.fromOffset(0, 38), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = C.line, BackgroundTransparency = 0.6, BorderSizePixel = 0}, main)

local side = new("Frame", {Position = UDim2.fromOffset(8, 46), Size = UDim2.new(0, 110, 1, -54), BackgroundColor3 = C.panel, BorderSizePixel = 0}, main)
corner(side, 8)
new("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, side)
new("UIPadding", {PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6)}, side)
local content = new("Frame", {Position = UDim2.fromOffset(126, 46), Size = UDim2.new(1, -134, 1, -54), BackgroundTransparency = 1}, main)

-- drag the window by its title bar
local dragInput, dragStart, startPos
track(bar.InputBegan:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
		dragInput, dragStart, startPos = i, i.Position, main.Position
	end
end))
track(UIS.InputChanged:Connect(function(i)
	if dragInput and (i == dragInput or i.UserInputType == Enum.UserInputType.MouseMovement) then
		local d = (i.Position - dragStart) / scale.Scale
		main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
	end
end))
track(UIS.InputEnded:Connect(function(i) if i == dragInput then dragInput = nil end end))

-- =============================== TABS + COMPONENTS ===============================
local pages, tabBtns = {}, {}
local function selectTab(name)
	for n, p in pairs(pages) do p.Visible = (n == name) end
	for n, b in pairs(tabBtns) do
		b.BackgroundColor3 = (n == name) and C.on or C.card
		b.TextColor3 = (n == name) and C.bg or C.text
	end
end
local function addTab(name, order)
	local b = new("TextButton", {
		Text = name, Font = FONT, TextSize = 14, TextColor3 = C.text, BackgroundColor3 = C.card,
		AutoButtonColor = false, Size = UDim2.new(1, 0, 0, 34), LayoutOrder = order,
	}, side)
	corner(b, 8)
	local page = new("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false,
	}, content)
	new("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, page)
	pages[name], tabBtns[name] = page, b
	track(b.Activated:Connect(function() selectTab(name) end))
	return page
end

local function card(page, h)
	local f = new("Frame", {Size = UDim2.new(1, -6, 0, h), BackgroundColor3 = C.panel, BorderSizePixel = 0}, page)
	corner(f, 8)
	return f
end

local function addLabel(page, text, h)
	local f = card(page, h or 34)
	return label(f, text, 13, C.mute, UDim2.fromOffset(10, 0), UDim2.new(1, -20, 1, 0))
end

local function addToggle(page, name, desc, default, cb)
	local f = card(page, 62)
	label(f, name, 14, C.text, UDim2.fromOffset(10, 6), UDim2.new(1, -70, 0, 18))
	local d = label(f, desc, 11, C.mute, UDim2.fromOffset(10, 26), UDim2.new(1, -70, 0, 32))
	d.TextYAlignment = Enum.TextYAlignment.Top
	local pill = new("Frame", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(42, 22), BackgroundColor3 = C.off, BorderSizePixel = 0}, f)
	corner(pill, 11)
	local knob = new("Frame", {Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = C.text, BorderSizePixel = 0}, pill)
	corner(knob, 8)
	local state = default and true or false
	local function render()
		TweenService:Create(pill, TweenInfo.new(0.15), {BackgroundColor3 = state and C.on or C.off}):Play()
		TweenService:Create(knob, TweenInfo.new(0.15), {
			Position = state and UDim2.fromOffset(23, 3) or UDim2.fromOffset(3, 3),
			BackgroundColor3 = state and C.bg or C.text,
		}):Play()
	end
	render()
	local btn = new("TextButton", {Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1)}, f)
	track(btn.Activated:Connect(function() state = not state render() cb(state) end))
	cb(state)
	return function(v) state = v and true or false render() end
end

local function addSlider(page, name, min, max, step, default, fmt, cb)
	local f = card(page, 60)
	label(f, name, 14, C.text, UDim2.fromOffset(10, 6), UDim2.new(1, -90, 0, 18))
	local val = label(f, "", 14, C.text, UDim2.new(1, -80, 0, 6), UDim2.fromOffset(70, 18), Enum.TextXAlignment.Right)
	local rail = new("Frame", {Position = UDim2.fromOffset(12, 40), Size = UDim2.new(1, -24, 0, 6), BackgroundColor3 = C.off, BorderSizePixel = 0}, f)
	corner(rail, 3)
	local fill = new("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.on, BorderSizePixel = 0}, rail)
	corner(fill, 3)
	local knob = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = C.text, BorderSizePixel = 0}, rail)
	corner(knob, 8)
	local hit = new("TextButton", {Text = "", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 28), Size = UDim2.new(1, 0, 0, 30)}, f)
	local function setValue(v, fire)
		v = math.clamp(math.floor((v - min) / step + 0.5) * step + min, min, max)
		local a = (v - min) / (max - min)
		fill.Size = UDim2.fromScale(a, 1)
		knob.Position = UDim2.fromScale(a, 0.5)
		val.Text = string.format(fmt, v)
		if fire then cb(v) end
	end
	local dragging
	local function fromInput(i)
		local a = math.clamp((i.Position.X - rail.AbsolutePosition.X) / math.max(rail.AbsoluteSize.X, 1), 0, 1)
		setValue(min + a * (max - min), true)
	end
	track(hit.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = i
			page.ScrollingEnabled = false
			fromInput(i)
		end
	end))
	track(UIS.InputChanged:Connect(function(i)
		if dragging and (i == dragging or i.UserInputType == Enum.UserInputType.MouseMovement) then fromInput(i) end
	end))
	track(UIS.InputEnded:Connect(function(i)
		if i == dragging then dragging = nil page.ScrollingEnabled = true end
	end))
	setValue(default, true)
end

local function addButton(page, text, cb)
	local b = new("TextButton", {
		Text = text, Font = FONT, TextSize = 14, TextColor3 = C.text, BackgroundColor3 = C.card,
		Size = UDim2.new(1, -6, 0, 38), AutoButtonColor = true,
	}, page)
	corner(b, 8)
	track(b.Activated:Connect(cb))
end

-- =============================== HIDE / SHOW ===============================
local shown = true
local toastLbl = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14), Size = UDim2.fromOffset(280, 28),
	BackgroundColor3 = C.bg, BackgroundTransparency = 0.2, TextColor3 = C.text, Font = FONT, TextSize = 13,
	Text = "", Visible = false, BorderSizePixel = 0,
}, gui)
corner(toastLbl, 8)
stroke(toastLbl, C.line, 0.4)
local toastId = 0
local function toast(text, secs)
	toastId += 1
	local id = toastId
	toastLbl.Text = text
	toastLbl.Visible = true
	task.delay(secs or 2.5, function()
		if toastId == id then toastLbl.Visible = false end
	end)
end

local function setShown(v)
	shown = v
	main.Visible = v
	if v then
		toastLbl.Visible = false
	else
		toast("แตะจอ 2 ครั้งเพื่อเปิดเมนู", 3)
	end
end
track(minBtn.Activated:Connect(function() setShown(false) end))

-- 2 quick taps anywhere on the screen while the UI is hidden
local lastTap, lastPos = 0, nil
track(UIS.InputBegan:Connect(function(input)
	if shown then return end
	local t = input.UserInputType
	if t ~= Enum.UserInputType.Touch and t ~= Enum.UserInputType.MouseButton1 then return end
	local now = os.clock()
	local pos = Vector2.new(input.Position.X, input.Position.Y)
	if lastPos and now - lastTap <= CONFIG.DoubleTapGap and (pos - lastPos).Magnitude <= CONFIG.DoubleTapDist then
		lastTap, lastPos = 0, nil
		setShown(true)
	else
		lastTap, lastPos = now, pos
	end
end))

-- =============================== ACCELERATION ===============================
local statusLbl
local function setStatus(s)
	if statusLbl and statusLbl.Text ~= s then statusLbl.Text = s end
end

local bike, orig, rampStart, brakeUntil = nil, {}, 0, 0
local accelSet -- set later: switches the toggle off on screen

-- true while the brake is held: Space, the on-screen brake button, or S / reverse input while rolling forward
local function braking()
	if LocalPlayer:GetAttribute("TouchBrake") == true then return true end
	if UIS:IsKeyDown(Enum.KeyCode.Space) then return true end
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	return seat ~= nil and seat:IsA("VehicleSeat") and seat.ThrottleFloat < -0.1
end

local function seatedBike()
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local m = seat and seat:IsA("VehicleSeat") and seat.Parent
	if m and m:GetAttribute("BikeModel") then return m end
	return nil
end

local function restore()
	if bike and bike.Parent then
		for k, v in pairs(orig) do bike:SetAttribute(k, v or nil) end -- false = the attribute was absent
	end
	bike, orig = nil, {}
end

local function apply()
	local b = seatedBike()
	-- fail-safe: the game marks a flagged player (GuardCursed) or bike (GuardTroll). Stop boosting at once.
	if cfg.Accel and (LocalPlayer:GetAttribute("GuardCursed") or (b and b:GetAttribute("GuardTroll"))) then
		cfg.Accel = false
		if accelSet then accelSet(false) end
		restore()
		setStatus("สถานะ: ปิดเร่งให้เอง เกมแจ้งว่าถูกตรวจจับ")
		return
	end
	if bike and b ~= bike then restore() end
	if not b then
		setStatus("สถานะ: ไม่ได้นั่งมอเตอร์ไซค์")
		return
	end
	if not cfg.Accel then
		if bike then restore() end
		setStatus("สถานะ: ปิดอยู่")
		return
	end
	if bike ~= b then
		bike = b
		rampStart = os.clock()
		local keys = {"Tune_Low", "Tune_Mid"}
		local gm = b:GetAttribute("Tune_GearMult")
		if CONFIG.ScaleTop and not (type(gm) == "number" and gm > 1) then table.insert(keys, "Tune_Top") end
		for _, k in ipairs(keys) do
			local v = b:GetAttribute(k)
			orig[k] = type(v) == "number" and v or false
		end
	end
	if braking() then brakeUntil = os.clock() + CONFIG.BrakeHold end
	if os.clock() < brakeUntil then
		-- stock values while braking and right after, then the boost fades in again
		for k, o in pairs(orig) do
			if b:GetAttribute(k) ~= (o or nil) then b:SetAttribute(k, o or nil) end
		end
		rampStart = brakeUntil
		setStatus("สถานะ: พักเร่ง (เบรก)")
		return
	end
	local full = CONFIG.StockTime / cfg.Time
	local f = 1 + (full - 1) * math.clamp((os.clock() - rampStart) / CONFIG.RampSeconds, 0, 1)
	for k, o in pairs(orig) do
		local want = (o or 1) * f
		if b:GetAttribute(k) ~= want then b:SetAttribute(k, want) end
	end
	setStatus(string.format("สถานะ: กำลังเร่ง เป้า ~%.1f วิ (x%.2f)", cfg.Time, f))
end

task.spawn(function()
	while alive do
		pcall(apply)
		task.wait(0.1)
	end
	pcall(restore)
end)

-- =============================== CATEGORIES ===============================
local vehicle = addTab("ยานพาหนะ", 1)
statusLbl = addLabel(vehicle, "สถานะ: ไม่ได้นั่งมอเตอร์ไซค์", 34)
accelSet = addToggle(vehicle, "เร่งความเร็วไวขึ้น", "ความเร็วสูงสุดเท่าเดิม แค่ถึงเต็มไวขึ้น ใช้ตอนนั่งมอเตอร์ไซค์", false, function(v)
	cfg.Accel = v
end)
addSlider(vehicle, "เวลาถึงความเร็วเต็ม", CONFIG.MinTime, CONFIG.MaxTime, 0.5, CONFIG.DefaultTime, "%.1f วิ", function(v)
	cfg.Time = v
end)
addLabel(vehicle, "ปกติประมาณ 10 วิ ตั้งที่ 9 วิ = ต่างจากปกติน้อยสุด เลื่อนต่ำลงเสี่ยงขึ้น", 40)

local settings = addTab("ตั้งค่า", 2)
addLabel(settings, "กด - เพื่อซ่อน แล้วแตะจอ 2 ครั้งเพื่อเปิดอีกครั้ง", 46)

local function stop()
	if not alive then return end
	alive = false
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	pcall(restore)
	pcall(function() gui:Destroy() end)
	if env.NEXORA_SiamAccel_Stop == stop then env.NEXORA_SiamAccel_Stop = nil end
end
env.NEXORA_SiamAccel_Stop = stop
addButton(settings, "ปิดสคริปต์ (ลบ UI)", stop)

selectTab("ยานพาหนะ")
toast("โหลดแล้ว กด - เพื่อซ่อนเมนู", 3)
