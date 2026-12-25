-- MoroElite: Fish / Shark Survival Hub (Food Magnet, Auto Bite Aura, Auto Farm, Upgrades, Rewards & ESP)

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

if type(_G.__MoroFishCleanup) == "function" then
	pcall(_G.__MoroFishCleanup)
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")
local CoreGui = game:GetService("CoreGui")
local GuiService = game:GetService("GuiService")
local TeleportService = game:GetService("TeleportService")

local LocalPlayer = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local BiteRemote = Remotes:FindFirstChild("Bite")
local UseAbilityRemote = Remotes:FindFirstChild("UseAbility")
local PickUpgradeRemote = Remotes:FindFirstChild("PickUpgrade")
local RewardsRemote = Remotes:FindFirstChild("Rewards")
local WheelSpinRemote = Remotes:FindFirstChild("WheelSpin")
local RebirthRemote = Remotes:FindFirstChild("Rebirth")
local RespawnRemote = Remotes:FindFirstChild("Respawn")
local PvpEventRemote = Remotes:FindFirstChild("PvpEvent")

local UpgradeDefinitions = nil
pcall(function()
	UpgradeDefinitions = require(ReplicatedStorage.Shared.UpgradeDefinitions)
end)
local CreatureDefinitions = nil
pcall(function()
	CreatureDefinitions = require(ReplicatedStorage.Shared.CreatureDefinitions)
end)
local FoodMagnet = nil
pcall(function()
	FoodMagnet = require(ReplicatedStorage.Shared.FoodMagnet)
end)
local AbilityDefinitions = nil
pcall(function()
	AbilityDefinitions = require(ReplicatedStorage.Shared.AbilityDefinitions)
end)
local CombatConfig = nil
pcall(function()
	CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)
end)

local running = true
local connections: { RBXScriptConnection } = {}

local function getChar(): Model?
	return LocalPlayer.Character
end

local function getRoot(): BasePart?
	local c = getChar()
	if not c then
		return nil
	end
	return (c.PrimaryPart or c:FindFirstChild("HumanoidRootPart") or c:FindFirstChildWhichIsA("BasePart")) :: BasePart?
end

local function getHum(): Humanoid?
	local c = getChar()
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function setLabelText(lbl: any, txt: string)
	if not lbl then
		return
	end
	if type(lbl.Set) == "function" then
		pcall(lbl.Set, txt)
	elseif type(lbl.SetText) == "function" then
		pcall(lbl.SetText, lbl, txt)
	end
end

-- State
local autoTpFoodEnabled = false
local autoRespawnEnabled = true
local clearWaterEnabled = false

local biteAuraEnabled = false
local biteAuraRange = 65
local biteIncludePlayers = false
local autoChaseCreatures = false
local autoAbilityEnabled = false
local noAbilityCooldownEnabled = false
local noBiteCooldownEnabled = false
local opLungeEnabled = false

local autoPickUpgradeEnabled = false
local autoRewardsEnabled = false
local autoSpinWheelEnabled = false
local autoRebirthEnabled = false

local infStaminaEnabled = false
local swimSpeedEnabled = false
local swimSpeedVal = 120
local espEnabled = false
local antiAfkEnabled = true
local autoRejoinEnabled = true

-- Window
local Window = Library:CreateWindow({
	Title = "MoroElite",
	Subtitle = "Fish / Shark Survival",
	Size = UDim2.fromOffset(660, 480),
	ShowHud = true,
	ToggleKey = Enum.KeyCode.RightShift,
})

Window:AddTabLabel("Main")
local FarmTab = Window:CreateTab({ Name = "Farm & Combat", Icon = "fish" })
local RewTab = Window:CreateTab({ Name = "Rewards & Stats", Icon = "gift" })
local MoveTab = Window:CreateTab({ Name = "Movement & ESP", Icon = "wind" })
Window:AddTabLabel("Library")
Window:AddConfigsTab()
Window:AddSettingsTab()

-- ===================================================================== --
--                            FARM & COMBAT TAB                          --
-- ===================================================================== --
local FarmLeft = FarmTab:Column("left")
local FarmRight = FarmTab:Column("right")

local FoodSec = FarmLeft:CreateSection({ Name = "Food & Growth", Icon = "zap", Collapsible = true })

FoodSec:AddToggle({
	Name = "Auto Farm Food (TP)",
	Description = "Телепортируется к ближайшей еде и ждёт её съедания",
	Default = false,
	Callback = function(state)
		autoTpFoodEnabled = state
	end,
})

FoodSec:AddToggle({
	Name = "Auto Respawn",
	Description = "Автоматически возрождается при смерти (Remotes.Respawn)",
	Default = true,
	Callback = function(state)
		autoRespawnEnabled = state
	end,
})

FoodSec:AddButton({
	Name = "TP to Safe Zone",
	Callback = function()
		local root = getRoot()
		if not root then
			return
		end
		for _, sz in ipairs(CollectionService:GetTagged("SafeZone")) do
			local p = if sz:IsA("BasePart") then sz else sz:FindFirstChildWhichIsA("BasePart", true)
			if p then
				root.CFrame = p.CFrame + Vector3.new(0, 5, 0)
				root.AssemblyLinearVelocity = Vector3.zero
				return
			end
		end
		Window:Notify({ Title = "TP", Text = "SafeZone не найдена", Type = "warning" })
	end,
})

FoodSec:AddButton({
	Name = "TP to VoidLeviathan",
	Callback = function()
		local root = getRoot()
		local vl = workspace:FindFirstChild("VoidLeviathan")
		if root and vl then
			root.CFrame = vl:GetPivot() + Vector3.new(0, 15, 25)
			root.AssemblyLinearVelocity = Vector3.zero
		else
			Window:Notify({ Title = "Boss", Text = "VoidLeviathan не найден", Type = "warning" })
		end
	end,
})

local BiteSec = FarmRight:CreateSection({ Name = "Bite Aura & Hunting", Icon = "swords", Collapsible = true })

BiteSec:AddToggle({
	Name = "Auto Bite Aura",
	Description = "Автоматически кусает существ в радиусе через Remotes.Bite",
	Default = false,
	Callback = function(state)
		biteAuraEnabled = state
	end,
})

BiteSec:AddSlider({
	Name = "Bite Range",
	Min = 20,
	Max = 150,
	Default = 65,
	Decimals = 0,
	Callback = function(v)
		biteAuraRange = v
	end,
})

BiteSec:AddToggle({
	Name = "Include Players (PvP)",
	Description = "Включить других игроков в цели Bite Aura",
	Default = false,
	Callback = function(state)
		biteIncludePlayers = state
	end,
})

BiteSec:AddToggle({
	Name = "Auto Chase & Bite Fish",
	Description = "Сам подплывает/тепается к ближайшим рыбам и кусает их",
	Default = false,
	Callback = function(state)
		autoChaseCreatures = state
	end,
})

BiteSec:AddToggle({
	Name = "Auto Use Ability",
	Description = "Автоматически прожимает способность на ближайшую цель",
	Default = false,
	Callback = function(state)
		autoAbilityEnabled = state
	end,
})

local origAbilityCD: { [string]: number } = {}
local function applyNoAbilityCooldown(enabled: boolean)
	if not AbilityDefinitions or type(AbilityDefinitions.Abilities) ~= "table" then
		return
	end
	for k, v in pairs(AbilityDefinitions.Abilities) do
		if type(v) == "table" and type(v.cooldown) == "number" then
			if origAbilityCD[k] == nil then
				origAbilityCD[k] = v.cooldown
			end
			v.cooldown = if enabled then 0 else origAbilityCD[k]
		end
	end
end

BiteSec:AddToggle({
	Name = "No Ability Cooldown (R)",
	Description = "Убирает клиентское КД способности на R (cooldown = 0 в AbilityDefinitions)",
	Default = false,
	Callback = function(state)
		noAbilityCooldownEnabled = state
		applyNoAbilityCooldown(state)
	end,
})

local origCombatVals = nil
local function syncCombatConfig()
	if not CombatConfig then
		return
	end
	if not origCombatVals then
		origCombatVals = {
			BiteCooldown = CombatConfig.BiteCooldown,
			MissCooldown = CombatConfig.MissCooldown,
			HitStop = CombatConfig.HitStop,
			KillStop = CombatConfig.KillStop,
			LockRange = CombatConfig.LockRange,
			DashRange = CombatConfig.DashRange,
			DashSpeed = CombatConfig.DashSpeed,
		}
	end
	if noBiteCooldownEnabled then
		CombatConfig.BiteCooldown = 0
		CombatConfig.MissCooldown = 0
		CombatConfig.HitStop = 0
		CombatConfig.KillStop = 0
	else
		CombatConfig.BiteCooldown = origCombatVals.BiteCooldown
		CombatConfig.MissCooldown = origCombatVals.MissCooldown
		CombatConfig.HitStop = origCombatVals.HitStop
		CombatConfig.KillStop = origCombatVals.KillStop
	end
	if opLungeEnabled then
		CombatConfig.LockRange = 200
		CombatConfig.DashRange = 50
		CombatConfig.DashSpeed = 2.5
	else
		CombatConfig.LockRange = origCombatVals.LockRange
		CombatConfig.DashRange = origCombatVals.DashRange
		CombatConfig.DashSpeed = origCombatVals.DashSpeed
	end
end

BiteSec:AddToggle({
	Name = "No Bite Cooldown & No HitStop",
	Description = "Убирает клиентское КД укуса и микрофриз при ударе (CombatConfig)",
	Default = false,
	Callback = function(state)
		noBiteCooldownEnabled = state
		syncCombatConfig()
	end,
})

BiteSec:AddToggle({
	Name = "OP Bite Lunge / Lock Range",
	Description = "Увеличивает дальность рывка и автозахвата цели при укусе",
	Default = false,
	Callback = function(state)
		opLungeEnabled = state
		syncCombatConfig()
	end,
})

BiteSec:AddToggle({
	Name = "Disable PvP (Safe Farming)",
	Description = "Отключает PvP через PvpEvent / SettingPvp",
	Default = false,
	Callback = function(state)
		pcall(function()
			LocalPlayer:SetAttribute("SettingPvp", not state)
		end)
		if PvpEventRemote then
			pcall(function()
				PvpEventRemote:FireServer(not state)
			end)
		end
	end,
})

-- ===================================================================== --
--                          REWARDS & STATS TAB                          --
-- ===================================================================== --
local RewLeft = RewTab:Column("left")
local RewRight = RewTab:Column("right")

local AutoRewSec = RewLeft:CreateSection({ Name = "Auto Upgrades & Rewards", Icon = "gift", Collapsible = true })

AutoRewSec:AddToggle({
	Name = "Auto Pick Upgrade Cards",
	Description = "Автоматически выбирает карточки улучшений при повышении уровня",
	Default = false,
	Callback = function(state)
		autoPickUpgradeEnabled = state
	end,
})

AutoRewSec:AddToggle({
	Name = "Auto Claim Rewards",
	Description = "Забирает Daily, Playtime, Missions и Group награды",
	Default = false,
	Callback = function(state)
		autoRewardsEnabled = state
	end,
})

AutoRewSec:AddToggle({
	Name = "Auto Spin Wheel",
	Description = "Крутит колесо фортуны при наличии спинов / бесплатного спина",
	Default = false,
	Callback = function(state)
		autoSpinWheelEnabled = state
	end,
})

AutoRewSec:AddToggle({
	Name = "Auto Rebirth",
	Description = "Автоматически делает Rebirth при достижении условий",
	Default = false,
	Callback = function(state)
		autoRebirthEnabled = state
	end,
})

AutoRewSec:AddButton({
	Name = "Rebirth Now",
	Callback = function()
		if RebirthRemote then
			pcall(function()
				RebirthRemote:InvokeServer("go")
			end)
		end
	end,
})

AutoRewSec:AddToggle({
	Name = "Unlock Client Passes (Magnet+ / VIP)",
	Description = "Выставляет Passes на клиенте (разблокирует клиентские перки вроде 2x Magnet+ и UI)",
	Default = false,
	Callback = function(state)
		pcall(function()
			LocalPlayer:SetAttribute("Passes", if state then "DoubleXP,DoubleCoins,VIP,LuckyCards,ThickSkin,FoodMagnet" else "")
		end)
	end,
})

local StatSec = RewRight:CreateSection({ Name = "Live Stats", Icon = "bar-chart-2", Collapsible = true })
local lblSpecies = StatSec:AddLabel("Form: ...")
local lblLevel = StatSec:AddLabel("Level: ...")
local lblBiomass = StatSec:AddLabel("Biomass / Coins: ...")
local lblStats = StatSec:AddLabel("HP / DMG: ...")
local lblRebirth = StatSec:AddLabel("Rebirths: ...")

-- ===================================================================== --
--                           MOVEMENT & ESP TAB                          --
-- ===================================================================== --
local MoveLeft = MoveTab:Column("left")
local MoveRight = MoveTab:Column("right")

local SpeedSec = MoveLeft:CreateSection({ Name = "Speed & Stamina", Icon = "zap", Collapsible = true })

local origBurstDrain: { [string]: { drain: number, regen: number } } = {}
local function applyInfStamina(enabled: boolean)
	if not CreatureDefinitions or type(CreatureDefinitions.Get) ~= "function" then
		return
	end
	local char = getChar()
	local spId = (char and char:GetAttribute("SpeciesId")) or LocalPlayer:GetAttribute("FormId")
	if type(spId) == "string" then
		local ok, def = pcall(CreatureDefinitions.Get, spId)
		if ok and type(def) == "table" and type(def.movement) == "table" then
			if not origBurstDrain[spId] then
				origBurstDrain[spId] = {
					drain = def.movement.burstDrain,
					regen = def.movement.staminaRegen,
				}
			end
			if enabled then
				def.movement.burstDrain = 0
				def.movement.staminaRegen = 500
			else
				def.movement.burstDrain = origBurstDrain[spId].drain
				def.movement.staminaRegen = origBurstDrain[spId].regen
			end
		end
	end
end

SpeedSec:AddToggle({
	Name = "Infinite Stamina",
	Description = "Обнуляет расход стамины (burstDrain = 0) в CreatureDefinitions для SwimController",
	Default = false,
	Callback = function(state)
		infStaminaEnabled = state
		applyInfStamina(state)
	end,
})

SpeedSec:AddToggle({
	Name = "CFrame Swim Speedhack",
	Description = "Ускоряет плавание через CFrame по направлению движения (Shift = x2)",
	Default = false,
	Callback = function(state)
		swimSpeedEnabled = state
	end,
})

SpeedSec:AddSlider({
	Name = "Swim Speed",
	Min = 30,
	Max = 350,
	Default = 120,
	Decimals = 0,
	Callback = function(v)
		swimSpeedVal = v
	end,
})

local EspSec = MoveRight:CreateSection({ Name = "ESP & AFK", Icon = "eye", Collapsible = true })

local function clearEsp()
	for _, m in ipairs(CollectionService:GetTagged("Creature")) do
		local hl = m:FindFirstChild("MoroFishESP")
		if hl then
			hl:Destroy()
		end
	end
end

EspSec:AddToggle({
	Name = "Creatures & Players ESP",
	Description = "Подсвечивает существ, боссов и игроков через Highlight",
	Default = false,
	Callback = function(state)
		espEnabled = state
		if not state then
			clearEsp()
		end
	end,
})

EspSec:AddToggle({
	Name = "Clear Water (Fullbright)",
	Description = "Убирает подводный фильтр, туман и размытие для идеальной видимости",
	Default = false,
	Callback = function(state)
		clearWaterEnabled = state
		local lg = game:GetService("Lighting")
		if state then
			lg.Brightness = 2
			local ug = lg:FindFirstChild("UnderwaterGrade")
			if ug and ug:IsA("ColorCorrectionEffect") then
				ug.Enabled = false
			end
			local bl = lg:FindFirstChild("Blur")
			if bl and bl:IsA("BlurEffect") then
				bl.Enabled = false
			end
			local atm = lg:FindFirstChildOfClass("Atmosphere")
			if atm then
				atm.Density = 0
			end
		else
			lg.Brightness = 0.65
			local ug = lg:FindFirstChild("UnderwaterGrade")
			if ug and ug:IsA("ColorCorrectionEffect") then
				ug.Enabled = true
			end
		end
	end,
})

EspSec:AddToggle({
	Name = "Anti-AFK + NetworkPause Fix",
	Default = true,
	Callback = function(state)
		antiAfkEnabled = state
	end,
})

EspSec:AddToggle({
	Name = "Auto Rejoin on Disconnect",
	Default = true,
	Callback = function(state)
		autoRejoinEnabled = state
	end,
})

-- ===================================================================== --
--                                 LOOPS                                 --
-- ===================================================================== --
local function getNearestCreature(maxRange: number): (Model?, BasePart?)
	local char = getChar()
	local root = getRoot()
	if not char or not root then
		return nil, nil
	end
	local bestModel: Model? = nil
	local bestPart: BasePart? = nil
	local bestDist = maxRange
	for _, model in ipairs(CollectionService:GetTagged("Creature")) do
		if model ~= char and model:IsA("Model") then
			if not model:GetAttribute("Protected") and not model:GetAttribute("Dead") then
				local isPlayer = Players:GetPlayerFromCharacter(model) ~= nil
				if not isPlayer or biteIncludePlayers then
					local part = (model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")) :: BasePart?
					if part then
						local d = (part.Position - root.Position).Magnitude
						if d < bestDist then
							bestDist = d
							bestModel = model
							bestPart = part
						end
					end
				end
			end
		end
	end
	return bestModel, bestPart
end

-- Auto Farm Food (TP): waits until food is actually eaten before moving to next
task.spawn(function()
	while running do
		local root = getRoot()
		local foodFolder = workspace:FindFirstChild("Food")
		if root and foodFolder and autoTpFoodEnabled then
			local bestF: BasePart? = nil
			local bestD = 999999
			for _, f in ipairs(foodFolder:GetChildren()) do
				if f:IsA("BasePart") then
					local d = (f.Position - root.Position).Magnitude
					if d < bestD then
						bestD = d
						bestF = f
					end
				end
			end
			if bestF and bestF.Parent then
				local deadline = os.clock() + 0.35
				while running and autoTpFoodEnabled and bestF.Parent and os.clock() < deadline do
					local r = getRoot()
					if not r then
						break
					end
					r.CFrame = CFrame.new(bestF.Position)
					r.AssemblyLinearVelocity = Vector3.zero
					if type(firetouchinterest) == "function" then
						pcall(firetouchinterest, bestF, r, 0)
						pcall(firetouchinterest, bestF, r, 1)
					end
					task.wait(0.05)
				end
			else
				task.wait(0.1)
			end
		else
			task.wait(0.25)
		end
	end
end)

-- Bite Aura + Chase + Ability
task.spawn(function()
	while running do
		if biteAuraEnabled or autoChaseCreatures or autoAbilityEnabled then
			local root = getRoot()
			if root then
				if autoChaseCreatures then
					local target, tPart = getNearestCreature(500)
					if target and tPart then
						if (tPart.Position - root.Position).Magnitude > 14 then
							root.CFrame = CFrame.new(tPart.Position - (tPart.Position - root.Position).Unit * 6, tPart.Position)
							root.AssemblyLinearVelocity = Vector3.zero
						end
						if BiteRemote then
							local dir = (tPart.Position - root.Position)
							local u = if dir.Magnitude > 0.01 then dir.Unit else root.CFrame.LookVector
							pcall(function()
								BiteRemote:FireServer(u, target)
							end)
						end
					end
				elseif biteAuraEnabled and BiteRemote then
					local target, tPart = getNearestCreature(biteAuraRange)
					if target and tPart then
						local dir = (tPart.Position - root.Position)
						local u = if dir.Magnitude > 0.01 then dir.Unit else root.CFrame.LookVector
						pcall(function()
							BiteRemote:FireServer(u, target)
						end)
					end
				end
				if autoAbilityEnabled and UseAbilityRemote then
					local target, tPart = getNearestCreature(120)
					local dir = if tPart and (tPart.Position - root.Position).Magnitude > 0.01
						then (tPart.Position - root.Position).Unit
						else root.CFrame.LookVector
					pcall(function()
						UseAbilityRemote:FireServer(dir, target)
					end)
				end
			end
			task.wait(0.12)
		else
			task.wait(0.25)
		end
	end
end)

-- Slow Loop: Upgrades, Rewards, Wheel, Rebirth, ESP, Stats
task.spawn(function()
	while running do
		if autoPickUpgradeEnabled and PickUpgradeRemote and UpgradeDefinitions and type(UpgradeDefinitions.Order) == "table" then
			local pend = tonumber(LocalPlayer:GetAttribute("UpgradesPending")) or 0
			if pend > 0 then
				local firstId = UpgradeDefinitions.Order[1]
				if firstId then
					pcall(function()
						PickUpgradeRemote:FireServer(firstId)
					end)
				end
			end
		end
		if autoRewardsEnabled and RewardsRemote then
			pcall(function() RewardsRemote:InvokeServer("daily") end)
			pcall(function() RewardsRemote:InvokeServer("playtime") end)
			pcall(function() RewardsRemote:InvokeServer("group") end)
			for i = 1, 4 do
				pcall(function() RewardsRemote:InvokeServer("mission", i) end)
			end
		end
		if autoSpinWheelEnabled and WheelSpinRemote then
			local spins = tonumber(LocalPlayer:GetAttribute("Spins")) or 0
			local freeAt = tonumber(LocalPlayer:GetAttribute("FreeSpinAt")) or 9e15
			if spins > 0 or os.time() >= freeAt then
				pcall(function()
					WheelSpinRemote:InvokeServer()
				end)
			end
		end
		if autoRebirthEnabled and RebirthRemote then
			pcall(function()
				RebirthRemote:InvokeServer("go")
			end)
		end
		if autoRespawnEnabled and RespawnRemote then
			local char = getChar()
			if char and char:GetAttribute("Dead") == true then
				pcall(function()
					RespawnRemote:FireServer()
				end)
			end
		end
		if clearWaterEnabled then
			local lg = game:GetService("Lighting")
			local ug = lg:FindFirstChild("UnderwaterGrade")
			if ug and ug:IsA("ColorCorrectionEffect") and ug.Enabled then
				ug.Enabled = false
			end
			local atm = lg:FindFirstChildOfClass("Atmosphere")
			if atm and atm.Density > 0 then
				atm.Density = 0
			end
		end
		if espEnabled then
			local char = getChar()
			for _, m in ipairs(CollectionService:GetTagged("Creature")) do
				if m ~= char and m:IsA("Model") and not m:GetAttribute("Dead") then
					if not m:FindFirstChild("MoroFishESP") then
						local hl = Instance.new("Highlight")
						hl.Name = "MoroFishESP"
						hl.Adornee = m
						hl.FillTransparency = 0.75
						hl.OutlineTransparency = 0
						hl.FillColor = if Players:GetPlayerFromCharacter(m) then Color3.fromRGB(255, 70, 70) else Color3.fromRGB(70, 220, 255)
						hl.Parent = m
					end
				end
			end
		end
		pcall(function()
			local char = getChar()
			setLabelText(lblSpecies, "Form: " .. tostring(LocalPlayer:GetAttribute("FormId") or "?"))
			setLabelText(lblLevel, string.format("Level: %s (XP: %s/%s)", tostring(LocalPlayer:GetAttribute("Level") or 0), tostring(LocalPlayer:GetAttribute("XP") or 0), tostring(LocalPlayer:GetAttribute("XPNext") or 0)))
			setLabelText(lblBiomass, "Biomass / Coins: " .. tostring(LocalPlayer:GetAttribute("Biomass") or 0))
			if char then
				setLabelText(lblStats, string.format("HP: %d/%d | DMG: %.1f", math.floor(tonumber(char:GetAttribute("Health")) or 0), math.floor(tonumber(char:GetAttribute("MaxHealth")) or 0), tonumber(char:GetAttribute("Damage")) or 0))
			end
			setLabelText(lblRebirth, "Rebirths: " .. tostring(LocalPlayer:GetAttribute("Rebirths") or 0))
		end)
		task.wait(1.0)
	end
end)

-- Heartbeat: Infinite Stamina & Swim Speedhack
table.insert(connections, RunService.Heartbeat:Connect(function(dt)
	if not running then
		return
	end
	local char = getChar()
	local root = getRoot()
	local hum = getHum()
	if infStaminaEnabled then
		applyInfStamina(true)
	end
	if swimSpeedEnabled and root and hum and hum.MoveDirection.Magnitude > 0.05 then
		local mult = if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift) then 2 else 1
		root.CFrame += hum.MoveDirection.Unit * (swimSpeedVal * mult * dt)
	end
end))

-- Anti-AFK + NetworkPause + Auto Rejoin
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

_G.__MoroFishCleanup = function()
	running = false
	pcall(clearEsp)
	pcall(applyInfStamina, false)
	pcall(applyNoAbilityCooldown, false)
	noBiteCooldownEnabled = false
	opLungeEnabled = false
	pcall(syncCombatConfig)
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
	Text = "Fish Survival Hub загружен!",
	Type = "success",
})
