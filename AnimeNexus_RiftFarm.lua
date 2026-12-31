--[[
	Anime Nexus : Awakening  |  Dimensional Rift (รอยแยกมิติ) auto farm
	Executor, client side, Luau.

	What it does (all through the game's own UI, no remotes are fired by this script):
	  1. Run screen   : switches on the game's built-in "Auto" button (path, blessings, rest, shop, fights)
	  2. End screen   : presses "Play again" (RiftAgain) after a short delay, win or lose
	  3. Rift gate    : presses "Enter" when you are on the gate page with nothing running
	  4. Anti AFK

	Start it once while the Rift panel is open (gate page, run page or result page).
	Hotkey F6 (or the small button / NEXORA Hub toggle) turns it on and off.
	Needs: firesignal OR getconnections (falls back to a virtual mouse click).
]]

-- =============================== CONFIG ===============================
local CONFIG = {
	StartEnabled = true,
	ToggleKey    = Enum.KeyCode.F6,
	Tick         = 1,      -- seconds between UI checks
	AgainDelay   = 2.5,    -- seconds to wait on the result screen before "Play again"
	ActionGap    = 2,      -- minimum seconds between two presses of the same button
	MaxRuns      = 0,      -- 0 = unlimited, otherwise stop after this many started runs
	ShowButton   = true,   -- small on/off button (skipped automatically when NEXORA Hub is found)
}

-- =============================== SERVICES ===============================
local Players    = game:GetService("Players")
local UIS        = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local VIM        = game:GetService("VirtualInputManager")
local LocalPlayer = Players.LocalPlayer
local PlayerGui   = LocalPlayer:WaitForChild("PlayerGui")

local env = (typeof(getgenv) == "function" and getgenv()) or _G
if env.RiftFarm and env.RiftFarm.Stop then pcall(env.RiftFarm.Stop) end -- re-run safe

-- =============================== STATE ===============================
local Farm = {Enabled = false, Runs = 0, Alive = true}
local conns, cooldown = {}, {}
local againSince = nil
local autoPressedForRun = false
local statusButton -- optional small GUI

-- The game's own Rift UI module (same cached table the game uses). Holds .Auto and .Fighting.
local riftMod
task.spawn(function()
	local ok, mod = pcall(function()
		local client = LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("Client", 15)
		return require(client:WaitForChild("Rift", 15))
	end)
	if ok and type(mod) == "table" then riftMod = mod end
end)

-- =============================== HELPERS ===============================
local function shown(obj)
	local o = obj
	while o and o ~= PlayerGui do
		if o:IsA("GuiObject") and not o.Visible then return false end
		if o:IsA("ScreenGui") and not o.Enabled then return false end
		o = o.Parent
	end
	return o == PlayerGui
end

local function labelText(btn)
	local lbl = btn:FindFirstChildWhichIsA("TextLabel", true)
	return lbl and lbl.Text or ""
end

-- one pass over PlayerGui, returns the three buttons we care about (or nil)
local function scan()
	local found = {}
	for _, d in ipairs(PlayerGui:GetDescendants()) do
		local n = d.Name
		if (n == "RiftAgain" or n == "Auto" or n == "Enter") and d:IsA("TextButton") and shown(d) then
			if n == "Auto" then
				-- the run header always has Quit / Bless / Auto side by side; this rules out other "Auto" buttons
				if not found.Auto and d.Parent and d.Parent:FindFirstChild("Quit") then found.Auto = d end
			elseif n == "Enter" then
				local t = labelText(d):lower()
				if not found.Enter and (t:find("rift", 1, true) or labelText(d):find("รอยแยก", 1, true)) then found.Enter = d end
			else
				found.Again = found.Again or d
			end
		end
	end
	return found
end

-- Activated is what the game listens to (ui.tap -> Activated:Connect)
local function press(btn)
	if typeof(firesignal) == "function" and pcall(firesignal, btn.Activated) then return true end
	if typeof(getconnections) == "function" then
		local fired = false
		for _, c in ipairs(getconnections(btn.Activated)) do
			if pcall(function() c:Fire() end) then fired = true end
		end
		if fired then return true end
	end
	-- last resort: real mouse click at the button centre
	local pos = btn.AbsolutePosition + btn.AbsoluteSize / 2 + GuiService:GetGuiInset()
	local ok = pcall(function()
		VIM:SendMouseButtonEvent(pos.X, pos.Y, 0, true, game, 0)
		task.wait(0.05)
		VIM:SendMouseButtonEvent(pos.X, pos.Y, 0, false, game, 0)
	end)
	return ok
end

local function ready(key)
	local t = os.clock()
	if (cooldown[key] or 0) > t then return false end
	cooldown[key] = t + CONFIG.ActionGap
	return true
end

local function refreshStatus()
	if statusButton then
		statusButton.Text = ("Rift Farm: %s  |  runs %d"):format(Farm.Enabled and "ON" or "OFF", Farm.Runs)
		statusButton.BackgroundColor3 = Farm.Enabled and Color3.fromRGB(40, 140, 80) or Color3.fromRGB(60, 60, 60)
	end
end

local function notify(msg)
	local hub = env.PremiumHub
	if hub and hub.Notify then pcall(hub.Notify, hub, msg) end
end

-- =============================== CORE LOOP ===============================
local function step()
	local f = scan()

	-- result screen (win or lose): Play again
	if f.Again then
		againSince = againSince or os.clock()
		autoPressedForRun = false
		if os.clock() - againSince >= CONFIG.AgainDelay and f.Again.Active and ready("again") then
			if CONFIG.MaxRuns > 0 and Farm.Runs >= CONFIG.MaxRuns then
				Farm.SetEnabled(false)
				notify("Rift Farm: reached MaxRuns")
				return
			end
			if press(f.Again) then
				Farm.Runs += 1
				againSince = nil
				refreshStatus()
			end
		end
		return
	end
	againSince = nil

	-- run screen: make sure the game's own Auto is on
	if f.Auto then
		if riftMod and riftMod.Fighting then return end -- a battle is playing, leave it alone
		local on
		if riftMod then on = riftMod.Auto == true else on = autoPressedForRun end
		if not on and ready("auto") then
			if press(f.Auto) then autoPressedForRun = true end
		end
		return
	end
	autoPressedForRun = false

	-- gate page with nothing running: Enter
	if f.Enter and f.Enter.Active and ready("enter") then
		if CONFIG.MaxRuns > 0 and Farm.Runs >= CONFIG.MaxRuns then
			Farm.SetEnabled(false)
			return
		end
		if press(f.Enter) then
			Farm.Runs += 1
			refreshStatus()
		end
	end
end

function Farm.SetEnabled(v)
	Farm.Enabled = v and true or false
	againSince, autoPressedForRun = nil, false
	refreshStatus()
end

task.spawn(function()
	while Farm.Alive do
		if Farm.Enabled then
			local ok, err = pcall(step)
			if not ok then warn("[RiftFarm] " .. tostring(err)) end
		end
		task.wait(CONFIG.Tick)
	end
end)

function Farm.Stop()
	Farm.Alive, Farm.Enabled = false, false
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	if statusButton and statusButton.Parent then statusButton.Parent:Destroy() end
end
env.RiftFarm = Farm

-- =============================== ANTI AFK ===============================
table.insert(conns, LocalPlayer.Idled:Connect(function()
	pcall(function()
		local vu = game:GetService("VirtualUser")
		vu:CaptureController()
		vu:ClickButton2(Vector2.new())
	end)
end))

-- =============================== HOTKEY ===============================
table.insert(conns, UIS.InputBegan:Connect(function(i, gp)
	if gp or i.KeyCode ~= CONFIG.ToggleKey then return end
	Farm.SetEnabled(not Farm.Enabled)
	notify("Rift Farm " .. (Farm.Enabled and "ON" or "OFF"))
end))

-- =============================== UI ===============================
local hubOk = false
local hub = env.PremiumHub -- NEXORA Hub, if it is already running
if hub and hub.AddTab then
	hubOk = pcall(function()
		local tab = hub:AddTab("Rift Farm")
		local sec = tab:Section("Dimensional Rift", true)
		sec:Toggle({
			Name = "Auto Farm Rift",
			Description = "Turns on the game's Auto inside a rift, presses Play again when a run ends, and enters the rift from the gate page.",
			Default = CONFIG.StartEnabled,
			NoSave = true,
			Callback = function(v) Farm.SetEnabled(v) end,
		})
	end)
end

if not hubOk and CONFIG.ShowButton then
	pcall(function()
		local sg = Instance.new("ScreenGui")
		sg.Name = "RiftFarmStatus"
		sg.ResetOnSpawn = false
		sg.DisplayOrder = 999
		local okParent = pcall(function() sg.Parent = (typeof(gethui) == "function" and gethui()) or game:GetService("CoreGui") end)
		if not okParent or not sg.Parent then sg.Parent = PlayerGui end
		local b = Instance.new("TextButton")
		b.AnchorPoint = Vector2.new(0.5, 0)
		b.Position = UDim2.new(0.5, 0, 0, 6)
		b.Size = UDim2.fromOffset(210, 28)
		b.Font = Enum.Font.GothamMedium
		b.TextSize = 14
		b.TextColor3 = Color3.new(1, 1, 1)
		b.BorderSizePixel = 0
		b.Parent = sg
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
		b.Activated:Connect(function() Farm.SetEnabled(not Farm.Enabled) end)
		statusButton = b
	end)
end

Farm.SetEnabled(CONFIG.StartEnabled)
print("[RiftFarm] loaded. Toggle: " .. CONFIG.ToggleKey.Name)
