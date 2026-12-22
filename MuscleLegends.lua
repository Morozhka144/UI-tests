-- MoroElite: Muscle Legends Hub (Auto Rep, Auto Punch, Auto Rock, Auto Rebirth, Chests, Crystals & Teleports)

local function LoadMoroElite()
	local cache = "MoroElite.lua"
	local url = "https://raw.githubusercontent.com/Morozhka144/GUI2222/main/MoroElite.lua"

	local okHttp, content = pcall(function()
		return game:HttpGet(url)
	end)
	if okHttp and type(content) == "string" and #content > 100 then
		if writefile then
			pcall(writefile, cache, content)
		end
		local fn, err = loadstring(content)
		if fn then
			local okLib, lib = pcall(fn)
			if okLib and lib then
				return lib
			end
		else
			warn("[MoroElite] Compile error: " .. tostring(err))
		end
	end

	if isfile and isfile(cache) and readfile then
		local fn, err = loadstring(readfile(cache))
		if fn then
			local okLib, lib = pcall(fn)
			if okLib and lib then
				return lib
			end
		else
			warn("[MoroElite] Cache compile error: " .. tostring(err))
		end
	end

	return nil
end

local Library = LoadMoroElite()
if not Library then
	warn("[MoroElite] Не удалось загрузить библиотеку MoroElite!")
	return
end

if type(_G.__MoroMuscleCleanup) == "function" then
	pcall(_G.__MoroMuscleCleanup)
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")
local CoreGui = game:GetService("CoreGui")
local GuiService = game:GetService("GuiService")
local TeleportService = game:GetService("TeleportService")

local LocalPlayer = Players.LocalPlayer
local rEvents = ReplicatedStorage:WaitForChild("rEvents")
local muscleEvent = LocalPlayer:WaitForChild("muscleEvent")

local rebirthRemote = rEvents:FindFirstChild("rebirthRemote")
local openCrystalRemote = rEvents:FindFirstChild("openCrystalRemote")
local checkChestRemote = rEvents:FindFirstChild("checkChestRemote")
local freeGiftClaimRemote = rEvents:FindFirstChild("freeGiftClaimRemote")
local changeSpeedSizeRemote = rEvents:FindFirstChild("changeSpeedSizeRemote")
local machineInteractRemote = rEvents:FindFirstChild("machineInteractRemote")

local running = true
local connections: { RBXScriptConnection } = {}

local function getChar()
	return LocalPlayer.Character
end

local function getHRP(): BasePart?
	local c = getChar()
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function getHum(): Humanoid?
	local c = getChar()
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function equipTool(toolName: string): Tool?
	local char = getChar()
	if not char then
		return nil
	end
	local equipped = char:FindFirstChild(toolName)
	if equipped and equipped:IsA("Tool") then
		return equipped
	end
	local bp = LocalPlayer:FindFirstChild("Backpack")
	local tool = bp and bp:FindFirstChild(toolName)
	local hum = getHum()
	if tool and tool:IsA("Tool") and hum then
		pcall(function()
			hum:EquipTool(tool)
		end)
		return tool
	end
	return nil
end

local function formatShort(n: number): string
	local abs = math.abs(n)
	local suffixes = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }
	local idx = 1
	while abs >= 1000 and idx < #suffixes do
		abs /= 1000
		idx += 1
	end
	local sign = if n < 0 then "-" else ""
	if idx == 1 then
		return sign .. tostring(math.floor(abs))
	end
	return string.format("%s%.2f%s", sign, abs, suffixes[idx])
end

-- State
local autoRepEnabled = false
local autoRepTool = "Weight"
local autoRepDelay = 0.05

local autoPunchEnabled = false
local autoPunchDelay = 0.08

local autoRockEnabled = false
local selectedRockMode = "Auto: Best Unlocked"
local autoRockTP = true

local autoRebirthEnabled = false
local skipRebirthAnim = true
local autoChestsEnabled = false
local autoFreeGiftsEnabled = false

local autoCrystalEnabled = false
local selectedCrystal = "Blue Crystal"

local customSpeedEnabled = false
local customSpeedVal = 80
local infJumpEnabled = false
local antiAfkEnabled = true
local autoRejoinEnabled = true

-- Window
local Window = Library:CreateWindow({
	Title = "MoroElite",
	Subtitle = "Muscle Legends",
	Size = UDim2.fromOffset(660, 480),
	ShowHud = true,
	ToggleKey = Enum.KeyCode.RightShift,
})

local MainTab = Window:CreateTab({ Name = "Training", Icon = "dumbbell" })
local EventTab = Window:CreateTab({ Name = "Crystals & Chests", Icon = "gem" })
local PlayerTab = Window:CreateTab({ Name = "Player & TP", Icon = "compass" })

-- ===================================================================== --
--                              TRAINING TAB                             --
-- ===================================================================== --
local TrainLeft = MainTab:Column("left")
local TrainRight = MainTab:Column("right")

local LiftSec = TrainLeft:CreateSection({ Name = "Auto Lift & Punch", Icon = "zap", Collapsible = true })

LiftSec:AddDropdown({
	Name = "Training Tool",
	Options = { "Weight", "Pushups", "Situps", "Handstands" },
	Default = "Weight",
	Callback = function(v)
		autoRepTool = v
	end,
})

LiftSec:AddToggle({
	Name = "Auto Rep (Strength)",
	Description = "Экипирует выбранный снаряд и спамит rep через muscleEvent",
	Default = false,
	Callback = function(state)
		autoRepEnabled = state
	end,
})

LiftSec:AddSlider({
	Name = "Rep Delay (sec)",
	Min = 0.01,
	Max = 0.5,
	Default = 0.05,
	Decimals = 2,
	Callback = function(v)
		autoRepDelay = v
	end,
})

LiftSec:AddToggle({
	Name = "Auto Punch (Fast)",
	Description = "Быстрые удары кулаком (muscleEvent punch)",
	Default = false,
	Callback = function(state)
		autoPunchEnabled = state
	end,
})

LiftSec:AddSlider({
	Name = "Punch Delay (sec)",
	Min = 0.02,
	Max = 0.5,
	Default = 0.08,
	Decimals = 2,
	Callback = function(v)
		autoPunchDelay = v
	end,
})

local RockSec = TrainLeft:CreateSection({ Name = "Auto Rock (Durability)", Icon = "shield", Collapsible = true })

local rockOptions = {
	"Auto: Best Unlocked",
	"Tiny Rock",
	"Punching Rock",
	"Frozen Rock",
	"Inferno Rock",
	"Rock Of Legends",
	"Muscle King Mountain",
	"Ancient Jungle Rock",
	"Glacial Rock",
	"Industrial Rock",
}

RockSec:AddDropdown({
	Name = "Target Rock",
	Options = rockOptions,
	Default = "Auto: Best Unlocked",
	Callback = function(v)
		selectedRockMode = v
	end,
})

RockSec:AddToggle({
	Name = "TP to Rock",
	Description = "Телепортироваться к выбранному камню",
	Default = true,
	Callback = function(state)
		autoRockTP = state
	end,
})

RockSec:AddToggle({
	Name = "Auto Punch Rock",
	Description = "Автоматически бьёт лучший доступный камень (firetouchinterest + punch)",
	Default = false,
	Callback = function(state)
		autoRockEnabled = state
	end,
})

local RebSec = TrainRight:CreateSection({ Name = "Rebirth & Stats", Icon = "refresh-cw", Collapsible = true })

RebSec:AddToggle({
	Name = "Auto Rebirth",
	Description = "Автоматически делает Rebirth при достижении нужной силы",
	Default = false,
	Callback = function(state)
		autoRebirthEnabled = state
	end,
})

RebSec:AddToggle({
	Name = "Skip Rebirth Animation",
	Description = "Выставляет SkipRebirthAnimation = true",
	Default = true,
	Callback = function(state)
		skipRebirthAnim = state
		pcall(function()
			LocalPlayer:SetAttribute("SkipRebirthAnimation", state)
		end)
	end,
})

RebSec:AddButton({
	Name = "Rebirth Now",
	Callback = function()
		if rebirthRemote then
			pcall(function()
				rebirthRemote:InvokeServer("rebirthRequest")
			end)
		end
	end,
})

local StatsSec = TrainRight:CreateSection({ Name = "Live Stats", Icon = "bar-chart-2", Collapsible = true })
local lblStrength = StatsSec:AddLabel({ Text = "Strength: ..." })
local lblDurability = StatsSec:AddLabel({ Text = "Durability: ..." })
local lblAgility = StatsSec:AddLabel({ Text = "Agility: ..." })
local lblRebirths = StatsSec:AddLabel({ Text = "Rebirths: ..." })
local lblGems = StatsSec:AddLabel({ Text = "Gems: ..." })

-- ===================================================================== --
--                          CRYSTALS & CHESTS TAB                        --
-- ===================================================================== --
local EvLeft = EventTab:Column("left")
local EvRight = EventTab:Column("right")

local CrysSec = EvLeft:CreateSection({ Name = "Crystals", Icon = "gem", Collapsible = true })

local crystalList = {}
do
	local mcf = workspace:FindFirstChild("mapCrystalsFolder")
	if mcf then
		local seen = {}
		for _, c in ipairs(mcf:GetChildren()) do
			if not seen[c.Name] then
				seen[c.Name] = true
				table.insert(crystalList, c.Name)
			end
		end
	end
	if #crystalList == 0 then
		crystalList = { "Blue Crystal", "Green Crystal", "Frost Crystal", "Mythical Crystal", "Inferno Crystal", "Legends Crystal" }
	end
	table.sort(crystalList)
end

CrysSec:AddDropdown({
	Name = "Crystal",
	Options = crystalList,
	Default = crystalList[1],
	Callback = function(v)
		selectedCrystal = v
	end,
})

CrysSec:AddToggle({
	Name = "Auto Open Crystal",
	Description = "Автоматически открывает выбранный кристалл",
	Default = false,
	Callback = function(state)
		autoCrystalEnabled = state
	end,
})

CrysSec:AddButton({
	Name = "Open Selected Crystal Once",
	Callback = function()
		if openCrystalRemote then
			pcall(function()
				openCrystalRemote:InvokeServer("openCrystal", selectedCrystal)
			end)
		end
	end,
})

local RewSec = EvRight:CreateSection({ Name = "Chests & Free Gifts", Icon = "gift", Collapsible = true })

RewSec:AddToggle({
	Name = "Auto Claim All Chests",
	Description = "Собирает все сундуки по КД через checkChestRemote",
	Default = false,
	Callback = function(state)
		autoChestsEnabled = state
	end,
})

RewSec:AddToggle({
	Name = "Auto Claim Free Gifts",
	Description = "Автоматически забирает подарки за время в игре (gift1..gift8)",
	Default = false,
	Callback = function(state)
		autoFreeGiftsEnabled = state
	end,
})

RewSec:AddButton({
	Name = "Claim All Chests Now",
	Callback = function()
		if not checkChestRemote then
			return
		end
		local catalogs = ReplicatedStorage:FindFirstChild("shared") and ReplicatedStorage.shared:FindFirstChild("catalogs")
		local cr = catalogs and catalogs:FindFirstChild("chestRewards")
		if cr then
			for _, c in ipairs(cr:GetChildren()) do
				pcall(function()
					checkChestRemote:InvokeServer(c.Name)
				end)
			end
		end
	end,
})

-- ===================================================================== --
--                           PLAYER & TP TAB                             --
-- ===================================================================== --
local PlLeft = PlayerTab:Column("left")
local PlRight = PlayerTab:Column("right")

local MoveSec = PlLeft:CreateSection({ Name = "Movement & AFK", Icon = "wind", Collapsible = true })

MoveSec:AddToggle({
	Name = "Custom WalkSpeed",
	Default = false,
	Callback = function(state)
		customSpeedEnabled = state
	end,
})

MoveSec:AddSlider({
	Name = "WalkSpeed",
	Min = 16,
	Max = 350,
	Default = 80,
	Decimals = 0,
	Callback = function(v)
		customSpeedVal = v
	end,
})

MoveSec:AddToggle({
	Name = "Infinite Jump",
	Default = false,
	Callback = function(state)
		infJumpEnabled = state
	end,
})

MoveSec:AddToggle({
	Name = "Anti-AFK + NetworkPause Fix",
	Description = "Блокирует кик за АФК и убирает CoreScripts/NetworkPause",
	Default = true,
	Callback = function(state)
		antiAfkEnabled = state
	end,
})

MoveSec:AddToggle({
	Name = "Auto Rejoin on Disconnect",
	Description = "Авто-переподключение при разрыве соединения",
	Default = true,
	Callback = function(state)
		autoRejoinEnabled = state
	end,
})

local TpSec = PlRight:CreateSection({ Name = "Area Teleports", Icon = "map-pin", Collapsible = true })

local tpMap: { [string]: CFrame } = {}
local tpNames: { string } = {}
do
	local folder = workspace:FindFirstChild("areaTeleportParts")
	if folder then
		for _, p in ipairs(folder:GetChildren()) do
			if p:IsA("BasePart") then
				tpMap[p.Name] = p.CFrame + Vector3.new(0, 4, 0)
				table.insert(tpNames, p.Name)
			end
		end
	end
	table.sort(tpNames)
end

local selectedTp = tpNames[1] or ""
if #tpNames > 0 then
	TpSec:AddDropdown({
		Name = "Teleport Destination",
		Options = tpNames,
		Default = selectedTp,
		Callback = function(v)
			selectedTp = v
		end,
	})
	TpSec:AddButton({
		Name = "Teleport Now",
		Callback = function()
			local hrp = getHRP()
			local cf = tpMap[selectedTp]
			if hrp and cf then
				hrp.CFrame = cf
				hrp.AssemblyLinearVelocity = Vector3.zero
			end
		end,
	})
end

TpSec:AddButton({
	Name = "Leave Current Machine",
	Callback = function()
		if machineInteractRemote then
			pcall(function()
				machineInteractRemote:InvokeServer("leaveMachine")
			end)
		end
	end,
})

-- ===================================================================== --
--                                 LOOPS                                 --
-- ===================================================================== --
pcall(function()
	LocalPlayer:SetAttribute("SkipRebirthAnimation", skipRebirthAnim)
end)

-- Auto Rep Loop
task.spawn(function()
	while running do
		if autoRepEnabled then
			equipTool(autoRepTool)
			pcall(function()
				muscleEvent:FireServer("rep")
			end)
			task.wait(autoRepDelay)
		else
			task.wait(0.25)
		end
	end
end)

-- Auto Punch Loop
task.spawn(function()
	local hand = true
	while running do
		if autoPunchEnabled then
			equipTool("Punch")
			hand = not hand
			pcall(function()
				muscleEvent:FireServer("punch", if hand then "rightHand" else "leftHand")
			end)
			task.wait(autoPunchDelay)
		else
			task.wait(0.25)
		end
	end
end)

-- Auto Rock Loop
local function findTargetRock(): (Model?, BasePart?)
	local mf = workspace:FindFirstChild("machinesFolder")
	if not mf then
		return nil, nil
	end
	local durVal = LocalPlayer:FindFirstChild("Durability")
	local myDur = if durVal and durVal:IsA("NumberValue") then durVal.Value else 0

	local bestModel: Model? = nil
	local bestPart: BasePart? = nil
	local bestDur = -1

	for _, m in ipairs(mf:GetChildren()) do
		local nd = m:FindFirstChild("neededDurability")
		if nd and nd:IsA("IntValue") then
			local reqDur = nd.Value
			local match = if selectedRockMode == "Auto: Best Unlocked"
				then (reqDur <= myDur and reqDur >= bestDur)
				else (m.Name == selectedRockMode and reqDur <= myDur)
			if match then
				local rp = m:FindFirstChild("Rock") or m:FindFirstChildWhichIsA("BasePart")
				if rp and rp:IsA("BasePart") then
					bestModel = m :: Model
					bestPart = rp
					bestDur = reqDur
					if selectedRockMode ~= "Auto: Best Unlocked" then
						break
					end
				end
			end
		end
	end
	return bestModel, bestPart
end

task.spawn(function()
	while running do
		if autoRockEnabled then
			local _, rockPart = findTargetRock()
			local hrp = getHRP()
			if rockPart and hrp then
				if autoRockTP and (hrp.Position - rockPart.Position).Magnitude > 14 then
					hrp.CFrame = CFrame.new(rockPart.Position + Vector3.new(0, 3, 6), rockPart.Position)
					hrp.AssemblyLinearVelocity = Vector3.zero
				end
				local punchTool = equipTool("Punch")
				local char = getChar()
				local handPart = (char and (char:FindFirstChild("RightHand") or char:FindFirstChild("LeftHand"))) or hrp
				if type(firetouchinterest) == "function" and handPart and handPart:IsA("BasePart") then
					pcall(firetouchinterest, rockPart, handPart, 0)
					pcall(firetouchinterest, rockPart, handPart, 1)
				end
				if punchTool then
					pcall(function()
						muscleEvent:FireServer("punch", "rightHand")
					end)
				end
			end
			task.wait(0.12)
		else
			task.wait(0.3)
		end
	end
end)

-- Slow Loop: Rebirth, Chests, Free Gifts, Crystals, Stats UI
task.spawn(function()
	while running do
		if autoRebirthEnabled and rebirthRemote then
			pcall(function()
				rebirthRemote:InvokeServer("rebirthRequest")
			end)
		end
		if autoChestsEnabled and checkChestRemote then
			local catalogs = ReplicatedStorage:FindFirstChild("shared") and ReplicatedStorage.shared:FindFirstChild("catalogs")
			local cr = catalogs and catalogs:FindFirstChild("chestRewards")
			if cr then
				for _, c in ipairs(cr:GetChildren()) do
					if not running or not autoChestsEnabled then
						break
					end
					pcall(function()
						checkChestRemote:InvokeServer(c.Name)
					end)
				end
			end
		end
		if autoFreeGiftsEnabled and freeGiftClaimRemote then
			for i = 1, 8 do
				if not running or not autoFreeGiftsEnabled then
					break
				end
				pcall(function()
					freeGiftClaimRemote:InvokeServer("claimGift", i)
				end)
			end
		end
		if autoCrystalEnabled and openCrystalRemote then
			pcall(function()
				openCrystalRemote:InvokeServer("openCrystal", selectedCrystal)
			end)
		end

		pcall(function()
			local ls = LocalPlayer:FindFirstChild("leaderstats")
			local str = ls and ls:FindFirstChild("Strength")
			local reb = ls and ls:FindFirstChild("Rebirths")
			local dur = LocalPlayer:FindFirstChild("Durability")
			local agi = LocalPlayer:FindFirstChild("Agility")
			local gems = LocalPlayer:FindFirstChild("Gems")
			lblStrength:SetText("Strength: " .. (if str then formatShort(str.Value) else "0"))
			lblDurability:SetText("Durability: " .. (if dur then formatShort(dur.Value) else "0"))
			lblAgility:SetText("Agility: " .. (if agi then formatShort(agi.Value) else "0"))
			lblRebirths:SetText("Rebirths: " .. (if reb then tostring(reb.Value) else "0"))
			lblGems:SetText("Gems: " .. (if gems then formatShort(gems.Value) else "0"))
		end)

		task.wait(0.8)
	end
end)

-- Speed & Jump
table.insert(connections, RunService.Heartbeat:Connect(function()
	if not running then
		return
	end
	if customSpeedEnabled then
		local hum = getHum()
		if hum and hum.WalkSpeed ~= customSpeedVal then
			hum.WalkSpeed = customSpeedVal
		end
	end
end))

table.insert(connections, UserInputService.JumpRequest:Connect(function()
	if not running or not infJumpEnabled then
		return
	end
	local hum = getHum()
	if hum then
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
	end
end))

-- Anti-AFK + NetworkPause Fix + Auto Rejoin
table.insert(connections, LocalPlayer.Idled:Connect(function()
	if not running or not antiAfkEnabled then
		return
	end
	pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.zero)
	end)
end))

task.spawn(function()
	local function destroyNetworkPause()
		if not antiAfkEnabled then
			return
		end
		pcall(function()
			local robloxGui = CoreGui:FindFirstChild("RobloxGui")
			local netPause = robloxGui and robloxGui:FindFirstChild("CoreScripts/NetworkPause")
			if netPause then
				netPause:Destroy()
			end
		end)
	end
	destroyNetworkPause()
	table.insert(connections, CoreGui.ChildAdded:Connect(function(child)
		if running and antiAfkEnabled and child.Name == "RobloxGui" then
			task.wait(0.1)
			destroyNetworkPause()
		end
	end))
end)

do
	local currentPlace = game.PlaceId
	local currentServer = game.JobId
	local reconnecting = false
	pcall(function()
		table.insert(connections, GuiService.ErrorMessageChanged:Connect(function()
			if reconnecting or not running or not autoRejoinEnabled then
				return
			end
			local err = GuiService:GetErrorMessage()
			if err and err ~= "" then
				reconnecting = true
				task.wait(5)
				pcall(function()
					TeleportService:TeleportToPlaceInstance(currentPlace, currentServer, LocalPlayer)
				end)
				task.wait(10)
				if running then
					pcall(function()
						TeleportService:Teleport(currentPlace, LocalPlayer)
					end)
				end
			end
		end))
	end)
end

_G.__MoroMuscleCleanup = function()
	running = false
	for _, c in ipairs(connections) do
		pcall(function()
			c:Disconnect()
		end)
	end
	table.clear(connections)
	if Window and Window.Gui then
		pcall(function()
			Window.Gui:Destroy()
		end)
	end
end

Window:Notify({
	Title = "MoroElite",
	Text = "Muscle Legends Hub загружен!",
	Type = "success",
})
