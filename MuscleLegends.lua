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
local openFortuneWheelRemote = rEvents:FindFirstChild("openFortuneWheelRemote")
local brawlEvent = rEvents:FindFirstChild("brawlEvent")
local questsEvent = rEvents:FindFirstChild("questsEvent")
local codeRemote = rEvents:FindFirstChild("codeRemote")
local christmasGingerbreadHit = rEvents:FindFirstChild("christmasGingerbreadHit")
local equipPetEvent = rEvents:FindFirstChild("equipPetEvent")
local petEvolveEvent = rEvents:FindFirstChild("petEvolveEvent")
local sellPetEvent = rEvents:FindFirstChild("sellPetEvent")
local evolvePowerUpEvent = rEvents:FindFirstChild("evolvePowerUpEvent")
local equipPowerUpEvent = LocalPlayer:FindFirstChild("equipPowerUpEvent")
local ultimatesRemote = rEvents:FindFirstChild("ultimatesRemote")
local groupRemote = rEvents:FindFirstChild("groupRemote")
local consumeBoostEvent = rEvents:FindFirstChild("consumeBoostEvent")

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
local autoOnMachineEnabled = false
local autoRepDelay = 0.05
local autoRepBurst = 3

local autoPunchEnabled = false
local autoPunchDelay = 0.08

local autoRockEnabled = false
local selectedRockMode = "Auto: Best Unlocked"
local autoRockTP = true

local autoRebirthEnabled = false
local rebirthStopAt = 0
local skipRebirthAnim = true
local autoChestsEnabled = false
local autoFreeGiftsEnabled = false
local autoQuestsEnabled = false
local autoSpinWheelEnabled = false
local autoTreadmillEnabled = false
local autoBestMachineEnabled = false
local killAuraEnabled = false
local killAuraHasTargets = false
local killAuraRange = 25
local autoJoinBrawlEnabled = false

local autoCrystalEnabled = false
local selectedCrystal = "Blue Crystal"

local customSpeedEnabled = false
local customSpeedVal = 80
local cframeSpeedEnabled = false
local cframeSpeedVal = 120
local flyEnabled = false
local flySpeedVal = 100
local lockPosEnabled = false
local lockPosCF: CFrame? = nil
local globalKillFarmEnabled = false
local hitboxEnabled = false
local hitboxVisualEnabled = true
local hitboxSizeVal = 25
local autoXmasBossEnabled = false
local autoGingerbreadEnabled = false
local autoBattleNpcEnabled = false
local zeroCooldownToolsEnabled = false
local autoEvolvePowerUpsEnabled = false
local serverSpeedVal = 16
local serverSizeVal = 2
local keepSizeOneEnabled = false
local infJumpEnabled = false
local noclipEnabled = false
local antiAfkEnabled = true
local autoRejoinEnabled = true
local autoEvolvePetsEnabled = false
local autoSellWeakPetsEnabled = false
local sellPetMaxRarity = "Basic + Advanced"
local safeEscapeEnabled = false
local autoUltimatesEnabled = false
local smartFarmEnabled = false
local smartFarmMode = "All Stats (Str + Dur + Agi)"
local smartPhaseSec = 15
local autoConsumablesEnabled = false
local autoBestPetsLoopEnabled = false

-- Window
local Window = Library:CreateWindow({
	Title = "MoroElite",
	Subtitle = "Muscle Legends",
	Size = UDim2.fromOffset(660, 480),
	ShowHud = true,
	ToggleKey = Enum.KeyCode.RightShift,
})

Window:AddTabLabel("Main")
local MainTab = Window:CreateTab({ Name = "Training", Icon = "dumbbell" })
local EventTab = Window:CreateTab({ Name = "Farm & Pets", Icon = "gem" })
local CombatTab = Window:CreateTab({ Name = "Combat & Event", Icon = "swords" })
local PlayerTab = Window:CreateTab({ Name = "Player & TP", Icon = "compass" })
Window:AddTabLabel("Library")
Window:AddConfigsTab()
Window:AddSettingsTab()

-- ===================================================================== --
--                              TRAINING TAB                             --
-- ===================================================================== --
local TrainLeft = MainTab:Column("left")
local TrainRight = MainTab:Column("right")

local SmartSec = TrainLeft:CreateSection({ Name = "Smart Auto Stat Farm", Icon = "cpu", Collapsible = true })
local lblSmartStatus = SmartSec:AddLabel("Status: Idle")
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

SmartSec:AddDropdown({
	Name = "Smart Farm Mode",
	Options = {
		"All Stats (Str + Dur + Agi)",
		"Strength + Durability (Rock + Rep)",
		"Strength Only (Best Machine/Weight)",
		"Durability Only (Best Rock)",
		"Agility Only (Best Treadmill)",
	},
	Default = "All Stats (Str + Dur + Agi)",
	Callback = function(v)
		smartFarmMode = v
	end,
})

SmartSec:AddSlider({
	Name = "Phase Duration (sec)",
	Min = 5,
	Max = 60,
	Default = 15,
	Decimals = 0,
	Callback = function(v)
		smartPhaseSec = v
	end,
})

SmartSec:AddToggle({
	Name = "Smart Stat Farm (1-Click)",
	Description = "Автоматически переключается между качкой, камнем и беговой дорожкой + подбирает лучшие станки",
	Default = false,
	Callback = function(state)
		smartFarmEnabled = state
		if not state then
			autoRepEnabled = false
			autoRockEnabled = false
			autoTreadmillEnabled = false
			autoBestMachineEnabled = false
			if machineInteractRemote then
				pcall(function()
					machineInteractRemote:InvokeServer("leaveMachine")
				end)
			end
			setLabelText(lblSmartStatus, "Status: Idle")
		end
	end,
})

SmartSec:AddToggle({
	Name = "OP 1-Click Mega AFK",
	Description = "Включает сразу Auto Rep + Auto Rock + Auto Rebirth + Chests + Gifts + Quests",
	Default = false,
	Callback = function(state)
		autoRepEnabled = state
		autoRockEnabled = state
		autoRebirthEnabled = state
		autoChestsEnabled = state
		autoFreeGiftsEnabled = state
		autoQuestsEnabled = state
	end,
})

SmartSec:AddToggle({
	Name = "Auto Use Boosts / Protein",
	Description = "Автоматически ест бусты и протеин из consumablesFolder",
	Default = false,
	Callback = function(state)
		autoConsumablesEnabled = state
	end,
})

SmartSec:AddToggle({
	Name = "Auto Equip Best Pets (15s)",
	Description = "Периодически надевает лучших питомцев автоматически",
	Default = false,
	Callback = function(state)
		autoBestPetsLoopEnabled = state
	end,
})

local LiftSec = TrainLeft:CreateSection({ Name = "Auto Lift & Punch", Icon = "zap", Collapsible = true })

LiftSec:AddToggle({
	Name = "Unlock Native Auto-Lift",
	Description = "Включает встроенный геймпасс AutoLiftEnabled на клиенте бесплатно",
	Default = false,
	Callback = function(state)
		pcall(function()
			LocalPlayer:SetAttribute("AutoLiftEnabled", state)
		end)
	end,
})

LiftSec:AddToggle({
	Name = "Auto Workout On Machine",
	Description = "Сам качается (спамит rep / бежит на дорожке), когда ты садишься на любой тренажёр",
	Default = false,
	Callback = function(state)
		autoOnMachineEnabled = state
	end,
})

LiftSec:AddToggle({
	Name = "Zero Cooldown Tools (0s)",
	Description = "Обнуляет repTime и attackTime на всех инструментах для мгновенных ударов и rep",
	Default = false,
	Callback = function(state)
		zeroCooldownToolsEnabled = state
		local function patchContainer(c: Instance?)
			if not c then
				return
			end
			for _, t in ipairs(c:GetChildren()) do
				if t:IsA("Tool") then
					for _, vn in ipairs({ "repTime", "attackTime" }) do
						local nv = t:FindFirstChild(vn)
						if nv and nv:IsA("NumberValue") then
							if state then
								if nv:GetAttribute("MoroOrigCD") == nil then
									nv:SetAttribute("MoroOrigCD", nv.Value)
								end
								nv.Value = 0
							else
								local orig = nv:GetAttribute("MoroOrigCD")
								if type(orig) == "number" then
									nv.Value = orig
								end
							end
						end
					end
				end
			end
		end
		patchContainer(LocalPlayer:FindFirstChild("Backpack"))
		patchContainer(getChar())
	end,
})

LiftSec:AddToggle({
	Name = "Auto Rep (Strength)",
	Description = "Автоматически выбирает лучший снаряд (Weight/Pushups/Situps/Handstands) и спамит rep",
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

LiftSec:AddSlider({
	Name = "Reps Per Tick (OP Burst)",
	Min = 1,
	Max = 15,
	Default = 3,
	Decimals = 0,
	Callback = function(v)
		autoRepBurst = v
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

local RockSec = TrainRight:CreateSection({ Name = "Auto Rock (Durability)", Icon = "shield", Collapsible = true })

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

local MachSec = TrainRight:CreateSection({ Name = "Treadmill & Machines", Icon = "activity", Collapsible = true })

MachSec:AddToggle({
	Name = "Auto Best Treadmill (Agility)",
	Description = "Тепает на лучшую доступную беговую дорожку и бежит",
	Default = false,
	Callback = function(state)
		autoTreadmillEnabled = state
	end,
})

MachSec:AddToggle({
	Name = "Auto Best Machine (Strength)",
	Description = "Садится на лучший доступный тренажёр и качает rep",
	Default = false,
	Callback = function(state)
		autoBestMachineEnabled = state
		if not state and machineInteractRemote then
			pcall(function()
				machineInteractRemote:InvokeServer("leaveMachine")
			end)
		end
	end,
})

MachSec:AddButton({
	Name = "Leave Current Machine",
	Callback = function()
		if machineInteractRemote then
			pcall(function()
				machineInteractRemote:InvokeServer("leaveMachine")
			end)
		end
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

RebSec:AddSlider({
	Name = "Stop Rebirth At (0 = Inf)",
	Min = 0,
	Max = 1000,
	Default = 0,
	Decimals = 0,
	Callback = function(v)
		rebirthStopAt = v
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
local lblStrength = StatsSec:AddLabel("Strength: ...")
local lblDurability = StatsSec:AddLabel("Durability: ...")
local lblAgility = StatsSec:AddLabel("Agility: ...")
local lblRebirths = StatsSec:AddLabel("Rebirths: ...")
local lblGems = StatsSec:AddLabel("Gems: ...")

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

RewSec:AddToggle({
	Name = "Auto Claim Quests",
	Description = "Автоматически собирает выполненные квесты",
	Default = false,
	Callback = function(state)
		autoQuestsEnabled = state
	end,
})

RewSec:AddToggle({
	Name = "Auto Spin Fortune Wheel",
	Description = "Крутит колесо фортуны при наличии спинов",
	Default = false,
	Callback = function(state)
		autoSpinWheelEnabled = state
	end,
})

RewSec:AddButton({
	Name = "Claim Group Reward",
	Callback = function()
		if groupRemote then
			pcall(function()
				groupRemote:InvokeServer("groupRewards", "claim")
			end)
		end
	end,
})

RewSec:AddButton({
	Name = "Redeem All Known Codes",
	Callback = function()
		if not codeRemote then
			return
		end
		local codes = { "SECRET", "musclestorm50", "epicreward500", "megalift500", "spacegems50", "frostgems10", "speedy50", "skyagility50", "supermuscle100", "superpunch100", "launch250", "millionwarriors" }
		task.spawn(function()
			for _, c in ipairs(codes) do
				pcall(function()
					codeRemote:InvokeServer(c)
				end)
			end
			Window:Notify({ Title = "Codes", Text = "Все известные коды проверены!", Type = "success" })
		end)
	end,
})

local PetSec = EvLeft:CreateSection({ Name = "Pets & Ultimates", Icon = "star", Collapsible = true })

PetSec:AddButton({
	Name = "Equip Best Pets",
	Callback = function()
		if not equipPetEvent then
			return
		end
		local pf = LocalPlayer:FindFirstChild("petsFolder")
		local ep = LocalPlayer:FindFirstChild("equippedPets")
		if not pf or not ep then
			return
		end
		local rarityWeight = { Exclusive = 6, Unique = 5, Epic = 4, Rare = 3, Advanced = 2, Basic = 1 }
		local allPets = {}
		for _, folder in ipairs(pf:GetChildren()) do
			local rw = rarityWeight[folder.Name] or 0
			for _, pet in ipairs(folder:GetChildren()) do
				local lvl = pet:FindFirstChild("level")
				local lv = if lvl and (lvl:IsA("IntValue") or lvl:IsA("NumberValue")) then lvl.Value else 0
				table.insert(allPets, { pet = pet, score = rw * 100000 + lv })
			end
		end
		table.sort(allPets, function(a, b)
			return a.score > b.score
		end)
		for _, slot in ipairs(ep:GetChildren()) do
			if slot:IsA("ObjectValue") and slot.Value then
				pcall(function()
					equipPetEvent:FireServer("unequipPet", slot.Value)
				end)
			end
		end
		task.wait(0.15)
		local slots = #ep:GetChildren()
		for i = 1, math.min(slots, #allPets) do
			pcall(function()
				equipPetEvent:FireServer("equipPet", allPets[i].pet)
			end)
		end
		Window:Notify({ Title = "Pets", Text = "Экипированы лучшие питомцы!", Type = "success" })
	end,
})

PetSec:AddToggle({
	Name = "Auto Evolve Pets",
	Description = "Автоматически эволюционирует питомцев через petEvolveEvent",
	Default = false,
	Callback = function(state)
		autoEvolvePetsEnabled = state
	end,
})

PetSec:AddDropdown({
	Name = "Auto Sell Rarity",
	Options = { "Basic", "Basic + Advanced", "Basic + Advanced + Rare" },
	Default = "Basic + Advanced",
	Callback = function(v)
		sellPetMaxRarity = v
	end,
})

PetSec:AddToggle({
	Name = "Auto Sell Weak Pets",
	Description = "Авто-продажа слабых петов (не трогает надетых) — инвентарь не забьётся при фарме кристаллов",
	Default = false,
	Callback = function(state)
		autoSellWeakPetsEnabled = state
	end,
})

PetSec:AddToggle({
	Name = "Auto Upgrade Ultimates",
	Description = "Автоматически качает все ультимейты за Rebirth Tokens",
	Default = false,
	Callback = function(state)
		autoUltimatesEnabled = state
	end,
})

PetSec:AddButton({
	Name = "Equip Best Aura / Power-Up",
	Callback = function()
		if not equipPowerUpEvent then
			return
		end
		local puf = LocalPlayer:FindFirstChild("powerUpsFolder")
		if not puf then
			return
		end
		local rarityWeight = { Unique = 5, Epic = 4, Rare = 3, Advanced = 2, Basic = 1 }
		local bestItem: Instance? = nil
		local bestScore = -1
		for _, folder in ipairs(puf:GetChildren()) do
			local rw = rarityWeight[folder.Name] or 0
			for _, item in ipairs(folder:GetChildren()) do
				local lvl = item:FindFirstChild("level")
				local lv = if lvl and (lvl:IsA("IntValue") or lvl:IsA("NumberValue")) then lvl.Value else 0
				local sc = rw * 100000 + lv
				if sc > bestScore then
					bestScore = sc
					bestItem = item
				end
			end
		end
		if bestItem then
			pcall(function()
				equipPowerUpEvent:FireServer("equipPowerUp", bestItem)
			end)
			Window:Notify({ Title = "Aura", Text = "Экипирована лучшая аура: " .. bestItem.Name, Type = "success" })
		end
	end,
})

PetSec:AddToggle({
	Name = "Auto Evolve Auras / Power-Ups",
	Description = "Автоматически эволюционирует ауры через evolvePowerUpEvent",
	Default = false,
	Callback = function(state)
		autoEvolvePowerUpsEnabled = state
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
--                          COMBAT & EVENT TAB                           --
-- ===================================================================== --
local CombLeft = CombatTab:Column("left")
local CombRight = CombatTab:Column("right")

local PvpSec = CombLeft:CreateSection({ Name = "Kill Aura & Brawl", Icon = "swords", Collapsible = true })

PvpSec:AddToggle({
	Name = "Kill Aura (Punch Players)",
	Description = "Бьёт игроков рядом через Punch + firetouchinterest",
	Default = false,
	Callback = function(state)
		killAuraEnabled = state
	end,
})

PvpSec:AddSlider({
	Name = "Kill Aura Range",
	Min = 10,
	Max = 80,
	Default = 25,
	Decimals = 0,
	Callback = function(v)
		killAuraRange = v
	end,
})

PvpSec:AddToggle({
	Name = "Auto Join Brawl",
	Description = "Автоматически заходит в Brawl",
	Default = false,
	Callback = function(state)
		autoJoinBrawlEnabled = state
	end,
})

PvpSec:AddToggle({
	Name = "Auto Farm Battle Island NPCs",
	Description = "Фармит ботов в enemyNPCs (Battle Island)",
	Default = false,
	Callback = function(state)
		autoBattleNpcEnabled = state
	end,
})

PvpSec:AddToggle({
	Name = "Global Kill Farm (TP All Players)",
	Description = "Телепортируется ко всем уязвимым игрокам на сервере и бьёт их",
	Default = false,
	Callback = function(state)
		globalKillFarmEnabled = state
	end,
})

local function clearHitboxVisuals(resetSize: boolean)
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer and p.Character then
			local pHrp = p.Character:FindFirstChild("HumanoidRootPart")
			if pHrp and pHrp:IsA("BasePart") then
				local box = pHrp:FindFirstChild("MoroHitboxESP")
				if box then
					box:Destroy()
				end
				if resetSize then
					pHrp.Size = Vector3.new(2, 2, 1)
					pHrp.Transparency = 1
				else
					pHrp.Transparency = 1
				end
			end
		end
	end
end

PvpSec:AddToggle({
	Name = "Hitbox Expander (OP Reach)",
	Description = "Увеличивает хитбокс игроков для ударов с большой дистанции",
	Default = false,
	Callback = function(state)
		hitboxEnabled = state
		if not state then
			clearHitboxVisuals(true)
		end
	end,
})

PvpSec:AddToggle({
	Name = "Show Hitbox Visuals",
	Description = "Отображает рамку и подсветку увеличенных хитбоксов",
	Default = true,
	Callback = function(state)
		hitboxVisualEnabled = state
		if not state then
			clearHitboxVisuals(false)
		end
	end,
})

PvpSec:AddSlider({
	Name = "Hitbox Size",
	Min = 5,
	Max = 60,
	Default = 25,
	Decimals = 0,
	Callback = function(v)
		hitboxSizeVal = v
	end,
})

PvpSec:AddToggle({
	Name = "Safe Escape (Low HP < 40%)",
	Description = "При низком ХП мгновенно уводит вверх от игроков",
	Default = false,
	Callback = function(state)
		safeEscapeEnabled = state
	end,
})

local XmasSec = CombRight:CreateSection({ Name = "Christmas Event", Icon = "snowflake", Collapsible = true })

local bossNames = { "Cookie Crusher", "Frostfang Yeti", "Krampus Warlord", "North Star Titan", "Peppermint Commander" }
local selectedBoss = bossNames[1]
XmasSec:AddDropdown({
	Name = "Christmas Boss",
	Options = bossNames,
	Default = selectedBoss,
	Callback = function(v)
		selectedBoss = v
	end,
})

XmasSec:AddButton({
	Name = "TP to Selected Boss",
	Callback = function()
		local hrp = getHRP()
		local boss = workspace:FindFirstChild(selectedBoss)
		if hrp and boss then
			local pivot = boss:GetPivot()
			hrp.CFrame = pivot + Vector3.new(0, 5, 10)
			hrp.AssemblyLinearVelocity = Vector3.zero
		else
			Window:Notify({ Title = "Boss", Text = "Босс не найден в Workspace", Type = "warning" })
		end
	end,
})

XmasSec:AddButton({
	Name = "TP to Christmas Gym",
	Callback = function()
		local hrp = getHRP()
		local cg = workspace:FindFirstChild("ChristmasGym")
		if hrp and cg then
			hrp.CFrame = cg:GetPivot() + Vector3.new(0, 6, 0)
			hrp.AssemblyLinearVelocity = Vector3.zero
		end
	end,
})

XmasSec:AddToggle({
	Name = "Auto Farm Christmas Bosses",
	Description = "Автоматически телепортируется к живым Christmas боссам и бьёт их",
	Default = false,
	Callback = function(state)
		autoXmasBossEnabled = state
	end,
})

XmasSec:AddToggle({
	Name = "Auto Gingerbread & Keys",
	Description = "Ищет Gilded Gingerbread (CollectionService), бьёт их и подбирает ключи",
	Default = false,
	Callback = function(state)
		autoGingerbreadEnabled = state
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
	Name = "CFrame Speedhack (Bypass)",
	Description = "Двигает персонажа через CFrame — обходит любые ограничения WalkSpeed",
	Default = false,
	Callback = function(state)
		cframeSpeedEnabled = state
	end,
})

MoveSec:AddSlider({
	Name = "CFrame Speed",
	Min = 20,
	Max = 500,
	Default = 120,
	Decimals = 0,
	Callback = function(v)
		cframeSpeedVal = v
	end,
})

MoveSec:AddToggle({
	Name = "Fly (WASD + Space/Ctrl)",
	Default = false,
	Callback = function(state)
		flyEnabled = state
		local hum = getHum()
		if hum and not state then
			hum.PlatformStand = false
		end
	end,
})

MoveSec:AddSlider({
	Name = "Fly Speed",
	Min = 20,
	Max = 400,
	Default = 100,
	Decimals = 0,
	Callback = function(v)
		flySpeedVal = v
	end,
})

MoveSec:AddToggle({
	Name = "Lock Position (Anti-Knockback)",
	Description = "Фиксирует позицию персонажа (нельзя оттолкнуть ударами)",
	Default = false,
	Callback = function(state)
		lockPosEnabled = state
		local hrp = getHRP()
		lockPosCF = if state and hrp then hrp.CFrame else nil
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
	Name = "Noclip",
	Default = false,
	Callback = function(state)
		noclipEnabled = state
	end,
})

MoveSec:AddToggle({
	Name = "Bypass Area Barriers",
	Description = "Убирает коллизию невидимых барьеров между зонами (boundaryParts)",
	Default = false,
	Callback = function(state)
		local bp = workspace:FindFirstChild("boundaryParts")
		if bp then
			for _, part in ipairs(bp:GetDescendants()) do
				if part:IsA("BasePart") then
					part.CanCollide = not state
				end
			end
		end
		local lb = workspace:FindFirstChild("legendsBeachBarrierPart")
		if lb and lb:IsA("BasePart") then
			lb.CanCollide = not state
		end
	end,
})

MoveSec:AddToggle({
	Name = "Hide Stat Popups",
	Description = "Отключает всплывающие уведомления статов (ShowPopups = false)",
	Default = false,
	Callback = function(state)
		pcall(function()
			LocalPlayer:SetAttribute("ShowPopups", not state)
		end)
	end,
})

MoveSec:AddToggle({
	Name = "Low Details (FPS Boost)",
	Description = "Убирает тени, партиклы, трейлы и лучи",
	Default = false,
	Callback = function(state)
		pcall(function()
			game:GetService("Lighting").GlobalShadows = not state
		end)
		for _, obj in ipairs(workspace:GetDescendants()) do
			if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") then
				obj.Enabled = not state
			end
		end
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

MoveSec:AddSlider({
	Name = "Server Speed (Remote)",
	Min = 16,
	Max = 500,
	Default = 16,
	Decimals = 0,
	Callback = function(v)
		serverSpeedVal = v
	end,
})

MoveSec:AddButton({
	Name = "Apply Server Speed",
	Callback = function()
		if changeSpeedSizeRemote then
			pcall(function()
				changeSpeedSizeRemote:InvokeServer("changeSpeed", serverSpeedVal)
			end)
		end
	end,
})

MoveSec:AddSlider({
	Name = "Server Size (Remote)",
	Min = 1,
	Max = 100,
	Default = 2,
	Decimals = 0,
	Callback = function(v)
		serverSizeVal = v
	end,
})

MoveSec:AddToggle({
	Name = "Keep Size = 1",
	Description = "Удерживает размер персонажа на 1 (через серверный changeSize и локальный Scale)",
	Default = false,
	Callback = function(state)
		keepSizeOneEnabled = state
		if state and changeSpeedSizeRemote then
			pcall(function()
				changeSpeedSizeRemote:InvokeServer("changeSize", 1)
			end)
		end
	end,
})

MoveSec:AddButton({
	Name = "Apply Server Size",
	Callback = function()
		if changeSpeedSizeRemote then
			pcall(function()
				changeSpeedSizeRemote:InvokeServer("changeSize", serverSizeVal)
			end)
		end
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

do
	local PlrSec = PlRight:CreateSection({ Name = "Players (TP / Spectate)", Icon = "users", Collapsible = true })
	local targetPlrName = ""
	local function getPlrNames(): { string }
		local list = {}
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= LocalPlayer then
				table.insert(list, p.Name)
			end
		end
		table.sort(list)
		if #list == 0 then
			table.insert(list, "(no other players)")
		end
		return list
	end
	local initialPlrs = getPlrNames()
	targetPlrName = initialPlrs[1] or ""
	local plrDrop = PlrSec:AddDropdown({
		Name = "Target Player",
		Options = initialPlrs,
		Default = targetPlrName,
		Callback = function(v)
			targetPlrName = v
		end,
	})
	PlrSec:AddButton({
		Name = "Refresh Players",
		Callback = function()
			local list = getPlrNames()
			targetPlrName = list[1] or ""
			if plrDrop and type(plrDrop.SetOptions) == "function" then
				plrDrop:SetOptions(list)
			end
		end,
	})
	PlrSec:AddButton({
		Name = "TP to Player",
		Callback = function()
			local p = Players:FindFirstChild(targetPlrName)
			local pHrp = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			local hrp = getHRP()
			if hrp and pHrp and pHrp:IsA("BasePart") then
				hrp.CFrame = pHrp.CFrame + Vector3.new(0, 3, 3)
				hrp.AssemblyLinearVelocity = Vector3.zero
			end
		end,
	})
	PlrSec:AddToggle({
		Name = "Spectate Player",
		Default = false,
		Callback = function(state)
			local cam = workspace.CurrentCamera
			if not cam then
				return
			end
			if state then
				local p = Players:FindFirstChild(targetPlrName)
				local pHum = p and p.Character and p.Character:FindFirstChildOfClass("Humanoid")
				if pHum then
					cam.CameraSubject = pHum
				end
			else
				local hum = getHum()
				if hum then
					cam.CameraSubject = hum
				end
			end
		end,
	})
end

-- ===================================================================== --
--                                 LOOPS                                 --
-- ===================================================================== --
pcall(function()
	LocalPlayer:SetAttribute("SkipRebirthAnimation", skipRebirthAnim)
end)

-- Smart Stat Farm Supervisor + Auto Consumables + Auto Best Pets
task.spawn(function()
	local lastPetEquip = 0
	local lastConsume = 0
	local phaseIdx = 1
	local phaseStart = os.clock()

	local function equipBestPetsQuiet()
		if not equipPetEvent then
			return
		end
		local pf = LocalPlayer:FindFirstChild("petsFolder")
		local ep = LocalPlayer:FindFirstChild("equippedPets")
		if not pf or not ep then
			return
		end
		local rarityWeight = { Exclusive = 6, Unique = 5, Epic = 4, Rare = 3, Advanced = 2, Basic = 1 }
		local allPets = {}
		for _, folder in ipairs(pf:GetChildren()) do
			local rw = rarityWeight[folder.Name] or 0
			for _, pet in ipairs(folder:GetChildren()) do
				local lvl = pet:FindFirstChild("level")
				local lv = if lvl and (lvl:IsA("IntValue") or lvl:IsA("NumberValue")) then lvl.Value else 0
				table.insert(allPets, { pet = pet, score = rw * 100000 + lv })
			end
		end
		if #allPets == 0 then
			return
		end
		table.sort(allPets, function(a, b)
			return a.score > b.score
		end)
		for _, slot in ipairs(ep:GetChildren()) do
			if slot:IsA("ObjectValue") and slot.Value then
				pcall(function()
					equipPetEvent:FireServer("unequipPet", slot.Value)
				end)
			end
		end
		task.wait(0.1)
		local slots = #ep:GetChildren()
		for i = 1, math.min(slots, #allPets) do
			pcall(function()
				equipPetEvent:FireServer("equipPet", allPets[i].pet)
			end)
		end
	end

	while running do
		local nowT = os.clock()
		if autoBestPetsLoopEnabled and nowT - lastPetEquip >= 15 then
			lastPetEquip = nowT
			pcall(equipBestPetsQuiet)
		end
		if autoConsumablesEnabled and consumeBoostEvent and nowT - lastConsume >= 5 then
			lastConsume = nowT
			local cf = LocalPlayer:FindFirstChild("consumablesFolder")
			if cf then
				for _, item in ipairs(cf:GetChildren()) do
					if item:IsA("StringValue") then
						pcall(function()
							consumeBoostEvent:FireServer(item.Name)
						end)
						break
					end
				end
			end
		end

		if smartFarmEnabled then
			if smartFarmMode == "All Stats (Str + Dur + Agi)" then
				if nowT - phaseStart >= smartPhaseSec then
					phaseIdx = (phaseIdx % 3) + 1
					phaseStart = nowT
					if machineInteractRemote then
						pcall(function()
							machineInteractRemote:InvokeServer("leaveMachine")
						end)
					end
				end
				if phaseIdx == 1 then
					autoRepEnabled = true
					autoBestMachineEnabled = true
					autoRockEnabled = false
					autoTreadmillEnabled = false
					setLabelText(lblSmartStatus, "Status: Strength (Machine + Rep)")
				elseif phaseIdx == 2 then
					autoRepEnabled = false
					autoBestMachineEnabled = false
					autoRockEnabled = true
					autoTreadmillEnabled = false
					setLabelText(lblSmartStatus, "Status: Durability (Best Rock)")
				else
					autoRepEnabled = false
					autoBestMachineEnabled = false
					autoRockEnabled = false
					autoTreadmillEnabled = true
					setLabelText(lblSmartStatus, "Status: Agility (Best Treadmill)")
				end
			elseif smartFarmMode == "Strength + Durability (Rock + Rep)" then
				autoRepEnabled = true
				autoRockEnabled = true
				autoBestMachineEnabled = false
				autoTreadmillEnabled = false
				setLabelText(lblSmartStatus, "Status: Combo (Best Rock + Rep)")
			elseif smartFarmMode == "Strength Only (Best Machine/Weight)" then
				autoRepEnabled = true
				autoBestMachineEnabled = true
				autoRockEnabled = false
				autoTreadmillEnabled = false
				setLabelText(lblSmartStatus, "Status: Strength (Machine + Rep)")
			elseif smartFarmMode == "Durability Only (Best Rock)" then
				autoRepEnabled = false
				autoBestMachineEnabled = false
				autoRockEnabled = true
				autoTreadmillEnabled = false
				setLabelText(lblSmartStatus, "Status: Durability (Best Rock)")
			elseif smartFarmMode == "Agility Only (Best Treadmill)" then
				autoRepEnabled = false
				autoBestMachineEnabled = false
				autoRockEnabled = false
				autoTreadmillEnabled = true
				setLabelText(lblSmartStatus, "Status: Agility (Best Treadmill)")
			end
		end
		task.wait(0.4)
	end
end)

-- Auto Rep Loop
local function equipBestRepTool()
	local char = getChar()
	local bp = LocalPlayer:FindFirstChild("Backpack")
	local hum = getHum()
	if not char or not hum then
		return
	end
	local candidates = { "Weight", "Pushups", "Situps", "Handstands" }
	local bestTool: Tool? = nil
	local bestScore = -1
	for _, name in ipairs(candidates) do
		local t = char:FindFirstChild(name) or (bp and bp:FindFirstChild(name))
		if t and t:IsA("Tool") then
			local sg = t:FindFirstChild("strengthGain")
			local dg = t:FindFirstChild("durabilityGain")
			local ag = t:FindFirstChild("agilityGain")
			local score = (if sg and (sg:IsA("IntValue") or sg:IsA("NumberValue")) then sg.Value else 0)
				+ (if dg and (dg:IsA("IntValue") or dg:IsA("NumberValue")) then dg.Value else 0)
				+ (if ag and (ag:IsA("IntValue") or ag:IsA("NumberValue")) then ag.Value else 0)
			if name == "Weight" then
				score += 0.5
			end
			if score > bestScore then
				bestScore = score
				bestTool = t
			end
		end
	end
	if bestTool and bestTool.Parent ~= char then
		pcall(function()
			hum:EquipTool(bestTool)
		end)
	end
end

task.spawn(function()
	while running do
		if autoRepEnabled then
			local char = getChar()
			local punchingNow = (autoPunchEnabled or autoRockEnabled or killAuraHasTargets) and char and char:FindFirstChild("Punch")
			if not punchingNow then
				equipBestRepTool()
				for i = 1, autoRepBurst do
					if not running or not autoRepEnabled then
						break
					end
					pcall(function()
						muscleEvent:FireServer("rep")
					end)
				end
			end
			task.wait(autoRepDelay)
		elseif autoOnMachineEnabled then
			local char = getChar()
			local hum = getHum()
			local machVal = LocalPlayer:FindFirstChild("machineInUse")
			local treadVal = LocalPlayer:FindFirstChild("treadmillInUse")
			local onMachine = (machVal and machVal:IsA("ObjectValue") and machVal.Value ~= nil)
				or (hum and hum.SeatPart ~= nil)
				or (char and char:GetAttribute("MachineStandingMount") == true)
			local onTreadmill = treadVal and treadVal:IsA("ObjectValue") and treadVal.Value ~= nil
			if onMachine then
				for i = 1, autoRepBurst do
					if not running or not autoOnMachineEnabled then
						break
					end
					pcall(function()
						muscleEvent:FireServer("rep")
					end)
				end
				task.wait(autoRepDelay)
			elseif onTreadmill and hum then
				hum:Move(Vector3.new(0, 0, -1), true)
				task.wait(0.1)
			else
				task.wait(0.2)
			end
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

-- Auto Rock Loop (StreamingEnabled-safe via GetPivot + RequestStreamAroundAsync)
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
				bestModel = m :: Model
				bestPart = if rp and rp:IsA("BasePart") then rp else nil
				bestDur = reqDur
				if selectedRockMode ~= "Auto: Best Unlocked" then
					break
				end
			end
		end
	end
	return bestModel, bestPart
end

task.spawn(function()
	while running do
		if autoRockEnabled then
			local rockModel, rockPart = findTargetRock()
			local hrp = getHRP()
			if rockModel and hrp then
				local targetPos = if rockPart then rockPart.Position else rockModel:GetPivot().Position
				if autoRockTP and (hrp.Position - targetPos).Magnitude > 14 then
					hrp.CFrame = CFrame.new(targetPos + Vector3.new(0, 3, 6), targetPos)
					hrp.AssemblyLinearVelocity = Vector3.zero
					if not rockPart then
						pcall(LocalPlayer.RequestStreamAroundAsync, LocalPlayer, targetPos)
						task.wait(0.15)
						local rp = rockModel:FindFirstChild("Rock") or rockModel:FindFirstChildWhichIsA("BasePart")
						if rp and rp:IsA("BasePart") then
							rockPart = rp
						end
					end
				end
				if rockPart then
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
			local ls = LocalPlayer:FindFirstChild("leaderstats")
			local reb = ls and ls:FindFirstChild("Rebirths")
			local curReb = if reb and (reb:IsA("IntValue") or reb:IsA("NumberValue")) then reb.Value else 0
			if rebirthStopAt <= 0 or curReb < rebirthStopAt then
				pcall(function()
					rebirthRemote:InvokeServer("rebirthRequest")
				end)
			end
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
		if autoQuestsEnabled and questsEvent then
			local qFolder = LocalPlayer:FindFirstChild("Quests")
			if qFolder then
				for _, cat in ipairs(qFolder:GetChildren()) do
					for _, q in ipairs(cat:GetChildren()) do
						local reqs = q:FindFirstChild("requirements")
						if reqs then
							local done = true
							for _, r in ipairs(reqs:GetChildren()) do
								if r:IsA("IntValue") or r:IsA("NumberValue") then
									local prog = r:FindFirstChild("progress")
									if prog and (prog:IsA("IntValue") or prog:IsA("NumberValue")) and prog.Value < r.Value then
										done = false
										break
									end
								end
							end
							if done then
								pcall(function()
									questsEvent:FireServer("collectQuest", q)
								end)
							end
						end
					end
				end
			end
		end
		if autoSpinWheelEnabled and openFortuneWheelRemote then
			pcall(function()
				openFortuneWheelRemote:InvokeServer("openFortuneWheel", "Fortune Wheel")
			end)
		end
		if keepSizeOneEnabled and changeSpeedSizeRemote then
			pcall(function()
				changeSpeedSizeRemote:InvokeServer("changeSize", 1)
			end)
		end
		if autoJoinBrawlEnabled and brawlEvent then
			pcall(function()
				brawlEvent:FireServer("joinBrawl")
			end)
		end
		if autoEvolvePetsEnabled and petEvolveEvent then
			local pf = LocalPlayer:FindFirstChild("petsFolder")
			if pf then
				for _, folder in ipairs(pf:GetChildren()) do
					for _, pet in ipairs(folder:GetChildren()) do
						if not running or not autoEvolvePetsEnabled then
							break
						end
						pcall(function()
							petEvolveEvent:FireServer("evolvePet", pet.Name)
						end)
					end
				end
			end
		end
		if autoSellWeakPetsEnabled and sellPetEvent then
			local pf = LocalPlayer:FindFirstChild("petsFolder")
			local ep = LocalPlayer:FindFirstChild("equippedPets")
			local equippedSet = {}
			if ep then
				for _, s in ipairs(ep:GetChildren()) do
					if s:IsA("ObjectValue") and s.Value then
						equippedSet[s.Value] = true
					end
				end
			end
			local sellFolders = { Basic = true }
			if sellPetMaxRarity == "Basic + Advanced" or sellPetMaxRarity == "Basic + Advanced + Rare" then
				sellFolders.Advanced = true
			end
			if sellPetMaxRarity == "Basic + Advanced + Rare" then
				sellFolders.Rare = true
			end
			if pf then
				for _, folder in ipairs(pf:GetChildren()) do
					if sellFolders[folder.Name] then
						for _, pet in ipairs(folder:GetChildren()) do
							if not running or not autoSellWeakPetsEnabled then
								break
							end
							if not equippedSet[pet] then
								pcall(function()
									sellPetEvent:FireServer("sellPet", pet)
								end)
							end
						end
					end
				end
			end
		end
		if autoUltimatesEnabled and ultimatesRemote then
			local catalogs = ReplicatedStorage:FindFirstChild("shared") and ReplicatedStorage.shared:FindFirstChild("catalogs")
			local uf = catalogs and catalogs:FindFirstChild("gameUltimatesFolder")
			if uf then
				for _, u in ipairs(uf:GetChildren()) do
					if not running or not autoUltimatesEnabled then
						break
					end
					pcall(function()
						ultimatesRemote:InvokeServer("upgradeUltimate", u.Name)
					end)
				end
			end
		end
		if autoEvolvePowerUpsEnabled and evolvePowerUpEvent then
			local puf = LocalPlayer:FindFirstChild("powerUpsFolder")
			if puf then
				for _, folder in ipairs(puf:GetChildren()) do
					for _, item in ipairs(folder:GetChildren()) do
						if not running or not autoEvolvePowerUpsEnabled then
							break
						end
						pcall(function()
							evolvePowerUpEvent:FireServer("evolvePowerUp", item)
						end)
					end
				end
			end
		end

		pcall(function()
			local ls = LocalPlayer:FindFirstChild("leaderstats")
			local str = ls and ls:FindFirstChild("Strength")
			local reb = ls and ls:FindFirstChild("Rebirths")
			local dur = LocalPlayer:FindFirstChild("Durability")
			local agi = LocalPlayer:FindFirstChild("Agility")
			local gems = LocalPlayer:FindFirstChild("Gems")
			setLabelText(lblStrength, "Strength: " .. (if str then formatShort(str.Value) else "0"))
			setLabelText(lblDurability, "Durability: " .. (if dur then formatShort(dur.Value) else "0"))
			setLabelText(lblAgility, "Agility: " .. (if agi then formatShort(agi.Value) else "0"))
			setLabelText(lblRebirths, "Rebirths: " .. (if reb then tostring(reb.Value) else "0"))
			setLabelText(lblGems, "Gems: " .. (if gems then formatShort(gems.Value) else "0"))
		end)

		task.wait(0.8)
	end
end)

-- Auto Best Treadmill Loop (StreamingEnabled-safe)
task.spawn(function()
	while running do
		if autoTreadmillEnabled then
			local hrp = getHRP()
			local hum = getHum()
			local agiVal = LocalPlayer:FindFirstChild("Agility")
			local myAgi = if agiVal and agiVal:IsA("NumberValue") then agiVal.Value else 0
			local treads = workspace:FindFirstChild("Treadmills")
			if hrp and hum and treads then
				local bestModel: Model? = nil
				local bestPart: BasePart? = nil
				local bestPayout = -1
				for _, t in ipairs(treads:GetChildren()) do
					local req = t:FindFirstChild("requirements")
					local reqAgi = req and req:FindFirstChild("Agility")
					local reqV = if reqAgi and (reqAgi:IsA("IntValue") or reqAgi:IsA("NumberValue")) then reqAgi.Value else 0
					if reqV <= myAgi then
						local pay = t:FindFirstChild("agilityAmount")
						local payV = if pay and (pay:IsA("IntValue") or pay:IsA("NumberValue")) then pay.Value else 0
						if payV >= bestPayout then
							local tp = t:FindFirstChild("treadmillPart") or t:FindFirstChildWhichIsA("BasePart")
							bestPayout = payV
							bestModel = t :: Model
							bestPart = if tp and tp:IsA("BasePart") then tp else nil
						end
					end
				end
				if bestModel then
					local targetPos = if bestPart then bestPart.Position else bestModel:GetPivot().Position
					if (hrp.Position - targetPos).Magnitude > 12 then
						hrp.CFrame = CFrame.new(targetPos + Vector3.new(0, 3.5, 0))
						hrp.AssemblyLinearVelocity = Vector3.zero
						if not bestPart then
							pcall(LocalPlayer.RequestStreamAroundAsync, LocalPlayer, targetPos)
							task.wait(0.15)
						end
					end
					hum:Move(Vector3.new(0, 0, -1), true)
				end
			end
			task.wait(0.15)
		else
			task.wait(0.35)
		end
	end
end)

-- Auto Best Machine Loop (StreamingEnabled-safe)
task.spawn(function()
	while running do
		if autoBestMachineEnabled and machineInteractRemote then
			local mf = workspace:FindFirstChild("machinesFolder")
			local hrp = getHRP()
			local ls = LocalPlayer:FindFirstChild("leaderstats")
			local strVal = ls and ls:FindFirstChild("Strength")
			local myStr = if strVal and (strVal:IsA("IntValue") or strVal:IsA("NumberValue")) then strVal.Value else 0
			if mf and hrp then
				local machInUse = LocalPlayer:FindFirstChild("machineInUse")
				local curMach = machInUse and machInUse:IsA("ObjectValue") and machInUse.Value
				if not curMach then
					local bestModel: Model? = nil
					local bestSeat: BasePart? = nil
					local bestPay = -1
					for _, m in ipairs(mf:GetChildren()) do
						if not m:FindFirstChild("neededDurability") then
							local req = m:FindFirstChild("requirements")
							local reqStr = req and req:FindFirstChild("Strength")
							local reqV = if reqStr and (reqStr:IsA("IntValue") or reqStr:IsA("NumberValue")) then reqStr.Value else 0
							if reqV <= myStr then
								local sg = m:FindFirstChild("strengthGain")
								local dg = m:FindFirstChild("durabilityGain")
								local pay = (if sg and (sg:IsA("IntValue") or sg:IsA("NumberValue")) then sg.Value else 0)
									+ (if dg and (dg:IsA("IntValue") or dg:IsA("NumberValue")) then dg.Value else 0)
								if pay >= bestPay then
									local seat = m:FindFirstChild("interactStep") or m:FindFirstChildWhichIsA("Seat", true)
									bestPay = pay
									bestModel = m :: Model
									bestSeat = if seat and seat:IsA("BasePart") then seat else nil
								end
							end
						end
					end
					if bestModel then
						local targetPos = if bestSeat then bestSeat.Position else bestModel:GetPivot().Position
						if (hrp.Position - targetPos).Magnitude > 14 then
							hrp.CFrame = CFrame.new(targetPos + Vector3.new(0, 3, 0))
							hrp.AssemblyLinearVelocity = Vector3.zero
						end
						if not bestSeat then
							pcall(LocalPlayer.RequestStreamAroundAsync, LocalPlayer, targetPos)
							task.wait(0.15)
							local s = bestModel:FindFirstChild("interactStep") or bestModel:FindFirstChildWhichIsA("Seat", true)
							if s and s:IsA("BasePart") then
								bestSeat = s
							end
						end
						if bestSeat then
							pcall(function()
								machineInteractRemote:InvokeServer("useMachine", bestSeat)
							end)
						end
					end
				end
				pcall(function()
					muscleEvent:FireServer("rep")
				end)
			end
			task.wait(0.1)
		else
			task.wait(0.35)
		end
	end
end)

-- Kill Aura Loop
task.spawn(function()
	while running do
		if killAuraEnabled then
			local hrp = getHRP()
			local char = getChar()
			local hand = (char and (char:FindFirstChild("RightHand") or char:FindFirstChild("LeftHand"))) or hrp
			if hrp and hand and hand:IsA("BasePart") then
				local targets = {}
				for _, p in ipairs(Players:GetPlayers()) do
					if p ~= LocalPlayer and p.Character then
						local pHrp = p.Character:FindFirstChild("HumanoidRootPart")
						local pHum = p.Character:FindFirstChildOfClass("Humanoid")
						if pHrp and pHrp:IsA("BasePart") and pHum and pHum.Health > 0 then
							if (pHrp.Position - hrp.Position).Magnitude <= killAuraRange then
								table.insert(targets, pHrp)
							end
						end
					end
				end
				if #targets > 0 then
					killAuraHasTargets = true
					equipTool("Punch")
					for _, pHrp in ipairs(targets) do
						if type(firetouchinterest) == "function" then
							pcall(firetouchinterest, pHrp, hand, 0)
							pcall(firetouchinterest, pHrp, hand, 1)
						end
					end
					pcall(function()
						muscleEvent:FireServer("punch", "rightHand")
					end)
				else
					killAuraHasTargets = false
				end
			else
				killAuraHasTargets = false
			end
			task.wait(0.12)
		else
			killAuraHasTargets = false
			task.wait(0.3)
		end
	end
end)

-- Speed & Jump
table.insert(connections, RunService.Heartbeat:Connect(function(dt)
	if not running then
		return
	end
	local hrp = getHRP()
	local hum = getHum()
	if customSpeedEnabled and hum and hum.WalkSpeed ~= customSpeedVal then
		hum.WalkSpeed = customSpeedVal
	end
	if keepSizeOneEnabled and hum then
		for _, sn in ipairs({ "BodyHeightScale", "BodyWidthScale", "BodyDepthScale", "HeadScale" }) do
			local sv = hum:FindFirstChild(sn)
			if sv and sv:IsA("NumberValue") and math.abs(sv.Value - 1) > 0.01 then
				sv.Value = 1
			end
		end
	end
	if lockPosEnabled and hrp and lockPosCF then
		hrp.CFrame = lockPosCF
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.AssemblyAngularVelocity = Vector3.zero
	elseif flyEnabled and hrp and hum then
		hum.PlatformStand = true
		local cam = workspace.CurrentCamera
		local dir = Vector3.zero
		if cam then
			local look = cam.CFrame.LookVector
			local right = cam.CFrame.RightVector
			if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir += look end
			if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir -= look end
			if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir += right end
			if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir -= right end
			if UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.yAxis end
			if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then dir -= Vector3.yAxis end
		end
		if dir.Magnitude > 0 then
			hrp.CFrame += dir.Unit * (flySpeedVal * dt)
		end
		hrp.AssemblyLinearVelocity = Vector3.zero
	elseif cframeSpeedEnabled and hrp and hum and hum.MoveDirection.Magnitude > 0.05 then
		local mult = if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift) then 2 else 1
		hrp.CFrame += hum.MoveDirection.Unit * (cframeSpeedVal * mult * dt)
	end
end))

-- Global Kill Farm + Christmas Boss Farm + Hitbox Expander
task.spawn(function()
	while running do
		if hitboxEnabled then
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= LocalPlayer and p.Character then
					local pHrp = p.Character:FindFirstChild("HumanoidRootPart")
					if pHrp and pHrp:IsA("BasePart") then
						pHrp.Size = Vector3.new(hitboxSizeVal, hitboxSizeVal, hitboxSizeVal)
						pHrp.CanCollide = false
						if hitboxVisualEnabled then
							pHrp.Transparency = 0.78
							pHrp.Color = Color3.fromRGB(255, 65, 65)
							pHrp.Material = Enum.Material.ForceField
							local box = pHrp:FindFirstChild("MoroHitboxESP")
							if not box then
								box = Instance.new("SelectionBox")
								box.Name = "MoroHitboxESP"
								box.Adornee = pHrp
								box.Color3 = Color3.fromRGB(255, 65, 65)
								box.SurfaceColor3 = Color3.fromRGB(255, 65, 65)
								box.SurfaceTransparency = 0.85
								box.LineThickness = 0.06
								box.Parent = pHrp
							end
						else
							pHrp.Transparency = 1
							local box = pHrp:FindFirstChild("MoroHitboxESP")
							if box then
								box:Destroy()
							end
						end
					end
				end
			end
		end
		if globalKillFarmEnabled then
			local hrp = getHRP()
			local char = getChar()
			local hand = (char and (char:FindFirstChild("RightHand") or char:FindFirstChild("LeftHand"))) or hrp
			if hrp and hand and hand:IsA("BasePart") then
				equipTool("Punch")
				local nowT = os.clock()
				for _, p in ipairs(Players:GetPlayers()) do
					if not running or not globalKillFarmEnabled then
						break
					end
					if p ~= LocalPlayer and p.Character then
						local prot = tonumber(p.Character:GetAttribute("NewPlayerProtectedUntil")) or 0
						local pHrp = p.Character:FindFirstChild("HumanoidRootPart")
						local pHum = p.Character:FindFirstChildOfClass("Humanoid")
						if prot <= workspace:GetServerTimeNow() and pHrp and pHrp:IsA("BasePart") and pHum and pHum.Health > 0 then
							hrp.CFrame = pHrp.CFrame * CFrame.new(0, 0, 3)
							hrp.AssemblyLinearVelocity = Vector3.zero
							if type(firetouchinterest) == "function" then
								pcall(firetouchinterest, pHrp, hand, 0)
								pcall(firetouchinterest, pHrp, hand, 1)
							end
							pcall(function()
								muscleEvent:FireServer("punch", "rightHand")
							end)
							task.wait(0.08)
						end
					end
				end
			end
		elseif autoXmasBossEnabled then
			local hrp = getHRP()
			local char = getChar()
			local hand = (char and (char:FindFirstChild("RightHand") or char:FindFirstChild("LeftHand"))) or hrp
			if hrp and hand and hand:IsA("BasePart") then
				for _, bName in ipairs(bossNames) do
					if not running or not autoXmasBossEnabled then
						break
					end
					local boss = workspace:FindFirstChild(bName)
					local bHum = boss and boss:FindFirstChildOfClass("Humanoid")
					local bRoot = boss and (boss:FindFirstChild("HumanoidRootPart") or boss:FindFirstChildWhichIsA("BasePart"))
					if bRoot and bRoot:IsA("BasePart") and (not bHum or bHum.Health > 0) then
						equipTool("Punch")
						hrp.CFrame = CFrame.new(bRoot.Position + Vector3.new(0, 4, 6), bRoot.Position)
						hrp.AssemblyLinearVelocity = Vector3.zero
						if type(firetouchinterest) == "function" then
							pcall(firetouchinterest, bRoot, hand, 0)
							pcall(firetouchinterest, bRoot, hand, 1)
						end
						pcall(function()
							muscleEvent:FireServer("punch", "rightHand")
						end)
						break
					end
				end
			end
		elseif autoBattleNpcEnabled then
			local enFolder = workspace:FindFirstChild("enemyNPCs")
			local hrp = getHRP()
			local char = getChar()
			local hand = (char and (char:FindFirstChild("RightHand") or char:FindFirstChild("LeftHand"))) or hrp
			if enFolder and hrp and hand and hand:IsA("BasePart") then
				for _, d in ipairs(enFolder:GetDescendants()) do
					if not running or not autoBattleNpcEnabled then
						break
					end
					if d:IsA("Humanoid") and d.Health > 0 and d.Parent then
						local nHrp = d.Parent:FindFirstChild("HumanoidRootPart") or d.Parent:FindFirstChildWhichIsA("BasePart")
						if nHrp and nHrp:IsA("BasePart") then
							equipTool("Punch")
							hrp.CFrame = nHrp.CFrame * CFrame.new(0, 0, 3)
							hrp.AssemblyLinearVelocity = Vector3.zero
							if type(firetouchinterest) == "function" then
								pcall(firetouchinterest, nHrp, hand, 0)
								pcall(firetouchinterest, nHrp, hand, 1)
							end
							pcall(function()
								muscleEvent:FireServer("punch", "rightHand")
							end)
							break
						end
					end
				end
			end
		end
		if safeEscapeEnabled then
			local hum = getHum()
			local hrp = getHRP()
			if hum and hrp and hum.MaxHealth > 0 and (hum.Health / hum.MaxHealth) < 0.4 then
				hrp.CFrame = hrp.CFrame + Vector3.new(0, 120, 0)
				hrp.AssemblyLinearVelocity = Vector3.zero
			end
		end
		if autoGingerbreadEnabled then
			local cs = game:GetService("CollectionService")
			local hrp = getHRP()
			if hrp then
				for _, keyObj in ipairs(cs:GetTagged("ChristmasHouseKey")) do
					if not running or not autoGingerbreadEnabled then
						break
					end
					local kp = if keyObj:IsA("BasePart") then keyObj else keyObj:FindFirstChildWhichIsA("BasePart", true)
					if kp then
						hrp.CFrame = kp.CFrame + Vector3.new(0, 3, 0)
						hrp.AssemblyLinearVelocity = Vector3.zero
						local pp = keyObj:FindFirstChildWhichIsA("ProximityPrompt", true)
						if pp and type(fireproximityprompt) == "function" then
							pcall(fireproximityprompt, pp)
						end
					end
				end
				for _, gb in ipairs(cs:GetTagged("ChristmasGingerbread")) do
					if not running or not autoGingerbreadEnabled then
						break
					end
					local gp = if gb:IsA("BasePart") then gb else gb:FindFirstChildWhichIsA("BasePart", true)
					if gp and gb:GetAttribute("ChristmasGingerbreadAlive") ~= false then
						hrp.CFrame = gp.CFrame + Vector3.new(0, 4, 4)
						hrp.AssemblyLinearVelocity = Vector3.zero
						equipTool("Punch")
						pcall(function()
							muscleEvent:FireServer("punch", "rightHand")
						end)
						if christmasGingerbreadHit then
							pcall(function()
								christmasGingerbreadHit:FireServer(gb)
							end)
						end
						break
					end
				end
			end
		end
		task.wait(0.12)
	end
end)

table.insert(connections, RunService.Stepped:Connect(function()
	if not running or not noclipEnabled then
		return
	end
	local char = getChar()
	if char then
		for _, p in ipairs(char:GetDescendants()) do
			if p:IsA("BasePart") and p.CanCollide then
				p.CanCollide = false
			end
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
	pcall(clearHitboxVisuals, true)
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
