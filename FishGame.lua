-- MoroElite: Fish / Shark Survival Hub (Void-Safe Food Farm, Bite Aura, Auto Upgrade/Evolve, Teleports, ESP & Utility)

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
local Lighting = game:GetService("Lighting")

local LocalPlayer = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Shared = ReplicatedStorage:WaitForChild("Shared")

local function safeRequire(name: string)
	local m = Shared:FindFirstChild(name)
	if m and m:IsA("ModuleScript") then
		local ok, res = pcall(require, m)
		if ok then
			return res
		end
	end
	return nil
end

local cfg = {
	WorldConfig = safeRequire("WorldConfig"),
	World2Config = safeRequire("World2Config"),
	BiomeDefinitions = safeRequire("BiomeDefinitions"),
	FoodDefinitions = safeRequire("FoodDefinitions"),
	ProgressionConfig = safeRequire("ProgressionConfig"),
	UpgradeDefinitions = safeRequire("UpgradeDefinitions"),
	AbilityUpgradeConfig = safeRequire("AbilityUpgradeConfig"),
	CreatureDefinitions = safeRequire("CreatureDefinitions"),
	AbilityDefinitions = safeRequire("AbilityDefinitions"),
	CombatConfig = safeRequire("CombatConfig"),
	BossConfig = safeRequire("BossConfig"),
	MinibossDefinitions = safeRequire("MinibossDefinitions"),
	SkinConfig = safeRequire("SkinConfig"),
	AfkConfig = safeRequire("AfkConfig"),
}

local remotes = {
	Bite = Remotes:FindFirstChild("Bite"),
	UseAbility = Remotes:FindFirstChild("UseAbility"),
	PickUpgrade = Remotes:FindFirstChild("PickUpgrade"),
	Evolve = Remotes:FindFirstChild("Evolve"),
	BuyAbilityUpgrade = Remotes:FindFirstChild("BuyAbilityUpgrade"),
	Rewards = Remotes:FindFirstChild("Rewards"),
	WheelSpin = Remotes:FindFirstChild("WheelSpin"),
	Rebirth = Remotes:FindFirstChild("Rebirth"),
	Respawn = Remotes:FindFirstChild("Respawn"),
	UseRevive = Remotes:FindFirstChild("UseRevive"),
	PvpEvent = Remotes:FindFirstChild("PvpEvent"),
	Afk = Remotes:FindFirstChild("Afk"),
	Travel = Remotes:FindFirstChild("Travel"),
}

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

-- Build Food XP lookup from FoodDefinitions
local foodXpMap: { [string]: number } = {}
if cfg.FoodDefinitions then
	for _, biomeData in pairs(cfg.FoodDefinitions) do
		if type(biomeData) == "table" and type(biomeData.types) == "table" then
			for _, fType in ipairs(biomeData.types) do
				if type(fType) == "table" and type(fType.id) == "string" and type(fType.xp) == "number" then
					foodXpMap[fType.id] = math.max(foodXpMap[fType.id] or 0, fType.xp)
				end
			end
		end
	end
end

-- Void-safety check for World 1 & World 2
local function isPointInPlayableArea(pos: Vector3): boolean
	local worldNum = tonumber(LocalPlayer:GetAttribute("World")) or 1
	if worldNum == 2 and cfg.World2Config and type(cfg.World2Config.Inside) == "function" then
		local ok, inside = pcall(cfg.World2Config.Inside, pos)
		if ok then
			return inside == true
		end
	end
	if cfg.WorldConfig and type(cfg.WorldConfig.MapCircle) == "table" then
		local mc = cfg.WorldConfig.MapCircle
		local c = mc.center
		local r = tonumber(mc.radius) or 2075
		if c then
			local dx = pos.X - c.X
			local dz = pos.Z - c.Y
			return (dx * dx + dz * dz) <= ((r - 60) * (r - 60))
		end
	end
	return true
end

local function getSafePoint(): Vector3
	local worldNum = tonumber(LocalPlayer:GetAttribute("World")) or 1
	if worldNum == 2 and cfg.World2Config and cfg.World2Config.Center then
		local c = cfg.World2Config.Center
		return Vector3.new(c.X, -150, c.Y)
	end
	return Vector3.new(0, -100, 0)
end

-- Shared State table (keeps top-level register count low)
local st = {
	autoTpFood = false,
	foodMode = "Best XP Food (Void-Safe)",
	autoDodge = false,
	antiVoid = false,
	autoRevive = true,
	autoRespawn = true,
	biteAura = false,
	biteRange = 65,
	biteFilter = "Wild Fish + Minibosses",
	autoChase = false,
	huntMinibosses = false,
	autoAbility = false,
	noAbilityCd = false,
	noBiteCd = false,
	opLunge = false,
	autoPickCards = false,
	autoEvolve = false,
	autoAbilUpgrades = false,
	autoRewards = false,
	autoSpin = false,
	autoRebirth = false,
	infStamina = false,
	swimSpeed = false,
	swimSpeedVal = 150,
	creatureEsp = false,
	foodEsp = false,
	clearWater = false,
	antiAfk = true,
	autoRejoin = true,
}

-- Helper patchers
local origMovement: { [string]: { drain: number, regen: number, maxSpeed: number, burstSpeed: number, accel: number, turnSpeed: number, turnResp: number } } = {}
local function syncCreatureMovement()
	if not cfg.CreatureDefinitions or type(cfg.CreatureDefinitions.Get) ~= "function" then
		return
	end
	local char = getChar()
	local spId = (char and char:GetAttribute("SpeciesId")) or LocalPlayer:GetAttribute("FormId")
	if type(spId) == "string" then
		local ok, def = pcall(cfg.CreatureDefinitions.Get, spId)
		if ok and type(def) == "table" and type(def.movement) == "table" then
			local mv = def.movement
			if not origMovement[spId] then
				origMovement[spId] = {
					drain = mv.burstDrain,
					regen = mv.staminaRegen,
					maxSpeed = mv.maxSpeed,
					burstSpeed = mv.burstSpeed,
					accel = mv.acceleration,
					turnSpeed = mv.turnSpeed,
					turnResp = mv.turnResponse,
				}
			end
			local o = origMovement[spId]
			if st.infStamina then
				mv.burstDrain = 0
				mv.staminaRegen = 500
			else
				mv.burstDrain = o.drain
				mv.staminaRegen = o.regen
			end
			if st.swimSpeed then
				mv.maxSpeed = st.swimSpeedVal
				mv.burstSpeed = st.swimSpeedVal * 1.6
				mv.acceleration = math.max(o.accel, st.swimSpeedVal * 6)
				mv.turnSpeed = math.max(o.turnSpeed, 300)
				mv.turnResponse = math.max(o.turnResp, 18)
			else
				mv.maxSpeed = o.maxSpeed
				mv.burstSpeed = o.burstSpeed
				mv.acceleration = o.accel
				mv.turnSpeed = o.turnSpeed
				mv.turnResponse = o.turnResp
			end
		end
	end
end

local origAbilityCD: { [string]: number } = {}
local function applyNoAbilityCooldown(enabled: boolean)
	if not cfg.AbilityDefinitions or type(cfg.AbilityDefinitions.Abilities) ~= "table" then
		return
	end
	for k, v in pairs(cfg.AbilityDefinitions.Abilities) do
		if type(v) == "table" and type(v.cooldown) == "number" then
			if origAbilityCD[k] == nil then
				origAbilityCD[k] = v.cooldown
			end
			v.cooldown = if enabled then 0 else origAbilityCD[k]
		end
	end
end

local origCombatVals: { [string]: number }? = nil
local function syncCombatConfig()
	local cc = cfg.CombatConfig
	if not cc then
		return
	end
	if not origCombatVals then
		origCombatVals = {
			BiteCooldown = cc.BiteCooldown,
			MissCooldown = cc.MissCooldown,
			HitStop = cc.HitStop,
			KillStop = cc.KillStop,
			LockRange = cc.LockRange,
			DashRange = cc.DashRange,
			DashSpeed = cc.DashSpeed,
		}
	end
	if st.noBiteCd then
		cc.BiteCooldown = 0
		cc.MissCooldown = 0
		cc.HitStop = 0
		cc.KillStop = 0
	else
		cc.BiteCooldown = origCombatVals.BiteCooldown
		cc.MissCooldown = origCombatVals.MissCooldown
		cc.HitStop = origCombatVals.HitStop
		cc.KillStop = origCombatVals.KillStop
	end
	if st.opLunge then
		cc.LockRange = 200
		cc.DashRange = 50
		cc.DashSpeed = 2.5
	else
		cc.LockRange = origCombatVals.LockRange
		cc.DashRange = origCombatVals.DashRange
		cc.DashSpeed = origCombatVals.DashSpeed
	end
end

local function clearCreatureEsp()
	for _, m in ipairs(CollectionService:GetTagged("Creature")) do
		local hl = m:FindFirstChild("MoroFishESP")
		if hl then
			hl:Destroy()
		end
	end
end

local function clearFoodEsp()
	local ff = workspace:FindFirstChild("Food")
	if ff then
		for _, f in ipairs(ff:GetChildren()) do
			local box = f:FindFirstChild("MoroFoodESP")
			if box then
				box:Destroy()
			end
		end
	end
end

-- Window & Tabs
local Window = Library:CreateWindow({
	Title = "MoroElite",
	Subtitle = "Fish / Shark Survival",
	Size = UDim2.fromOffset(660, 480),
	ShowHud = true,
	ToggleKey = Enum.KeyCode.RightShift,
})

Window:AddTabLabel("Main")
local FarmTab = Window:CreateTab({ Name = "Farm & Combat", Icon = "fish" })
local RewTab = Window:CreateTab({ Name = "Progression & Rewards", Icon = "gift" })
local TpTab = Window:CreateTab({ Name = "Teleports & Visuals", Icon = "compass" })
Window:AddTabLabel("Library")
Window:AddConfigsTab()
Window:AddSettingsTab()

-- ===================================================================== --
--                            FARM & COMBAT TAB                          --
-- ===================================================================== --
local FarmLeft = FarmTab:Column("left")
local FarmRight = FarmTab:Column("right")

local FoodSec = FarmLeft:CreateSection({ Name = "Food & Survival", Icon = "zap", Collapsible = true })

FoodSec:AddDropdown({
	Name = "Food Priority",
	Options = { "Best XP Food (Void-Safe)", "Nearest Food (Void-Safe)" },
	Default = "Best XP Food (Void-Safe)",
	Callback = function(v)
		st.foodMode = v
	end,
})

FoodSec:AddToggle({
	Name = "Auto Farm Food (TP)",
	Description = "Ест лучшую/ближайшую еду в безопасной зоне карты (не залезает в Void)",
	Default = false,
	Callback = function(state)
		st.autoTpFood = state
	end,
})

FoodSec:AddToggle({
	Name = "Auto-Dodge / Safe Escape",
	Description = "При ХП < 45% или предупреждении Void уводит в безопасную точку до отхила",
	Default = false,
	Callback = function(state)
		st.autoDodge = state
	end,
})

FoodSec:AddToggle({
	Name = "Anti-Void Boundary Guard",
	Description = "Не даёт заплыть в Void за границы карты (возвращает обратно)",
	Default = false,
	Callback = function(state)
		st.antiVoid = state
	end,
})

FoodSec:AddToggle({
	Name = "Auto Use Revive (Save XP)",
	Description = "При смерти тратит Revive вместо Respawn, если Revives > 0",
	Default = true,
	Callback = function(state)
		st.autoRevive = state
	end,
})

FoodSec:AddToggle({
	Name = "Auto Respawn",
	Description = "Автоматически возрождается при смерти (Remotes.Respawn)",
	Default = true,
	Callback = function(state)
		st.autoRespawn = state
	end,
})

FoodSec:AddToggle({
	Name = "Disable PvP (Safe Farming)",
	Description = "Отключает PvP через PvpEvent / SettingPvp",
	Default = false,
	Callback = function(state)
		pcall(function()
			LocalPlayer:SetAttribute("SettingPvp", not state)
		end)
		if remotes.PvpEvent then
			pcall(function()
				remotes.PvpEvent:FireServer(not state)
			end)
		end
	end,
})

local BiteSec = FarmRight:CreateSection({ Name = "Hunting & Combat", Icon = "swords", Collapsible = true })

BiteSec:AddDropdown({
	Name = "Target Filter",
	Options = { "Wild Fish + Minibosses", "Bosses Only", "All (Incl. Players)" },
	Default = "Wild Fish + Minibosses",
	Callback = function(v)
		st.biteFilter = v
	end,
})

BiteSec:AddToggle({
	Name = "Auto Bite Aura",
	Description = "Кусает до 3 целей в радиусе за тик через Remotes.Bite",
	Default = false,
	Callback = function(state)
		st.biteAura = state
	end,
})

BiteSec:AddSlider({
	Name = "Bite Range",
	Min = 20,
	Max = 150,
	Default = 65,
	Decimals = 0,
	Callback = function(v)
		st.biteRange = v
	end,
})

BiteSec:AddToggle({
	Name = "Auto Chase & Bite",
	Description = "Сам подплывает к целям по фильтру (Void-Safe) и кусает их",
	Default = false,
	Callback = function(state)
		st.autoChase = state
	end,
})

BiteSec:AddToggle({
	Name = "Auto Hunt Minibosses (Biome Hop)",
	Description = "Облетает биомы из MinibossDefinitions в поиске минибоссов (6x XP) и убивает их",
	Default = false,
	Callback = function(state)
		st.huntMinibosses = state
	end,
})

BiteSec:AddToggle({
	Name = "Auto Use Ability (R)",
	Description = "Автоматически прожимает способность на ближайшую цель",
	Default = false,
	Callback = function(state)
		st.autoAbility = state
	end,
})

BiteSec:AddToggle({
	Name = "No Bite Cooldown & No HitStop",
	Description = "Убирает клиентское КД укуса и микрофриз при ударе (CombatConfig)",
	Default = false,
	Callback = function(state)
		st.noBiteCd = state
		syncCombatConfig()
	end,
})

BiteSec:AddToggle({
	Name = "OP Bite Lunge / Lock Range",
	Description = "Увеличивает дальность рывка и автозахвата цели при укусе",
	Default = false,
	Callback = function(state)
		st.opLunge = state
		syncCombatConfig()
	end,
})

BiteSec:AddToggle({
	Name = "No Ability Cooldown (R)",
	Description = "Убирает клиентское КД способности на R (AbilityDefinitions)",
	Default = false,
	Callback = function(state)
		st.noAbilityCd = state
		applyNoAbilityCooldown(state)
	end,
})

-- ===================================================================== --
--                       PROGRESSION & REWARDS TAB                       --
-- ===================================================================== --
local RewLeft = RewTab:Column("left")
local RewRight = RewTab:Column("right")

local ProgSec = RewLeft:CreateSection({ Name = "Auto Evolution & Upgrades", Icon = "cpu", Collapsible = true })

ProgSec:AddToggle({
	Name = "Auto Pick Upgrade Cards",
	Description = "Читает UpgradeOffer и выбирает лучшую карточку (редкость + Bite/HP/Speed)",
	Default = false,
	Callback = function(state)
		st.autoPickCards = state
	end,
})

ProgSec:AddToggle({
	Name = "Auto Evolve (Next Form)",
	Description = "Автоматически эволюционирует в следующую форму при выполнении условий",
	Default = false,
	Callback = function(state)
		st.autoEvolve = state
	end,
})

ProgSec:AddToggle({
	Name = "Auto Upgrade Abilities",
	Description = "Автоматически качает Power / Cooldown / Reach / Duration для текущей формы",
	Default = false,
	Callback = function(state)
		st.autoAbilUpgrades = state
	end,
})

ProgSec:AddToggle({
	Name = "Auto Rebirth",
	Description = "Автоматически делает Rebirth при достижении условий",
	Default = false,
	Callback = function(state)
		st.autoRebirth = state
	end,
})

ProgSec:AddButton({
	Name = "Rebirth Now",
	Callback = function()
		if remotes.Rebirth then
			pcall(function()
				remotes.Rebirth:InvokeServer("go")
			end)
		end
	end,
})

local AutoRewSec = RewRight:CreateSection({ Name = "Rewards & Client Perks", Icon = "gift", Collapsible = true })

AutoRewSec:AddToggle({
	Name = "Auto Claim Rewards",
	Description = "Забирает Daily, Playtime, Missions и Group награды",
	Default = false,
	Callback = function(state)
		st.autoRewards = state
	end,
})

AutoRewSec:AddToggle({
	Name = "Auto Spin Wheel",
	Description = "Крутит колесо фортуны при наличии спинов / таймера FreeSpinAt",
	Default = false,
	Callback = function(state)
		st.autoSpin = state
	end,
})

local origCosmeticsAttr: any = nil
AutoRewSec:AddToggle({
	Name = "Unlock Client Passes (Magnet+ / VIP)",
	Description = "Включает Passes на клиенте (2x клиентский магнит и UI пассов)",
	Default = false,
	Callback = function(state)
		pcall(function()
			LocalPlayer:SetAttribute("Passes", if state then "DoubleXP,DoubleCoins,VIP,LuckyCards,ThickSkin,FoodMagnet" else "")
		end)
	end,
})

AutoRewSec:AddToggle({
	Name = "Unlock Client Skins (Cosmetics UI)",
	Description = "Добавляет все скины из SkinConfig в клиентский Cosmetics JSON для предпросмотра",
	Default = false,
	Callback = function(state)
		local hs = game:GetService("HttpService")
		if origCosmeticsAttr == nil then
			origCosmeticsAttr = LocalPlayer:GetAttribute("Cosmetics") or "{}"
		end
		if not state then
			pcall(function()
				LocalPlayer:SetAttribute("Cosmetics", origCosmeticsAttr)
			end)
			return
		end
		pcall(function()
			local data = hs:JSONDecode(tostring(origCosmeticsAttr))
			if type(data) ~= "table" then
				data = { owned = {}, skins = {}, crates = 0, opened = 0 }
			end
			data.owned = data.owned or {}
			local ownedSet = {}
			for _, v in ipairs(data.owned) do
				ownedSet[v] = true
			end
			local forms = (cfg.ProgressionConfig and cfg.ProgressionConfig.Forms) or {}
			local skins = (cfg.SkinConfig and cfg.SkinConfig.Skins) or {}
			for spId, _ in pairs(forms) do
				for _, sk in ipairs(skins) do
					if type(sk) == "table" and sk.id then
						local key = "skin:" .. tostring(spId) .. ":" .. tostring(sk.id)
						if not ownedSet[key] then
							ownedSet[key] = true
							table.insert(data.owned, key)
						end
					end
				end
			end
			LocalPlayer:SetAttribute("Cosmetics", hs:JSONEncode(data))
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
--                         TELEPORTS & VISUALS TAB                       --
-- ===================================================================== --
local TpLeft = TpTab:Column("left")
local TpRight = TpTab:Column("right")

do
	local TpSec = TpLeft:CreateSection({ Name = "Biomes & Bosses TP", Icon = "map-pin", Collapsible = true })
	local biomeCoords: { [string]: Vector3 } = {}
	local biomeNames: { string } = {}
	if cfg.BiomeDefinitions and type(cfg.BiomeDefinitions.Biomes) == "table" then
		for k, v in pairs(cfg.BiomeDefinitions.Biomes) do
			if type(v) == "table" and v.center and not tostring(k):find("^WavesArena") then
				local c = v.center
				local y = if k == "LavaLakes" then -520 elseif k == "TreeSpires" then -460 elseif k == "BloodKelp" or k == "JellyCaves" then -290 elseif k == "AfkHall" then 20 else -120
				biomeCoords[k] = Vector3.new(c.X, y, c.Z)
				table.insert(biomeNames, k)
			end
		end
	end
	table.sort(biomeNames)
	local selBiome = biomeNames[1] or "ShallowReef"
	if #biomeNames > 0 then
		TpSec:AddDropdown({
			Name = "Biome",
			Options = biomeNames,
			Default = selBiome,
			Callback = function(v)
				selBiome = v
			end,
		})
		TpSec:AddButton({
			Name = "Teleport to Biome",
			Callback = function()
				local root = getRoot()
				local pos = biomeCoords[selBiome]
				if root and pos then
					root.CFrame = CFrame.new(pos)
					root.AssemblyLinearVelocity = Vector3.zero
				end
			end,
		})
	end

	local poiList = {
		"Safe Zone",
		"Razormouth Leviathan",
		"Elder Cryo Worm (W2)",
		"VoidBoss Arena 1",
		"VoidBoss Arena 2",
		"VoidBoss Arena 3",
		"VoidLeviathan (Live)",
	}
	local selPoi = poiList[1]
	TpSec:AddDropdown({
		Name = "Boss / POI",
		Options = poiList,
		Default = selPoi,
		Callback = function(v)
			selPoi = v
		end,
	})
	TpSec:AddButton({
		Name = "Teleport to Boss / POI",
		Callback = function()
			local root = getRoot()
			if not root then
				return
			end
			if selPoi == "Safe Zone" then
				root.CFrame = CFrame.new(getSafePoint())
			elseif selPoi == "Razormouth Leviathan" then
				root.CFrame = CFrame.new(2060, -320, -1300)
			elseif selPoi == "Elder Cryo Worm (W2)" then
				root.CFrame = CFrame.new(14200, -700, -3500)
			elseif selPoi == "VoidBoss Arena 1" then
				root.CFrame = CFrame.new(8150, -350, -200)
			elseif selPoi == "VoidBoss Arena 2" then
				root.CFrame = CFrame.new(19850, -350, -200)
			elseif selPoi == "VoidBoss Arena 3" then
				root.CFrame = CFrame.new(14000, -350, -6050)
			elseif selPoi == "VoidLeviathan (Live)" then
				local vl = workspace:FindFirstChild("VoidLeviathan")
				if vl then
					root.CFrame = vl:GetPivot() + Vector3.new(0, 15, 25)
				else
					Window:Notify({ Title = "Boss", Text = "VoidLeviathan не заспавнен", Type = "warning" })
					return
				end
			end
			root.AssemblyLinearVelocity = Vector3.zero
		end,
	})

	TpSec:AddButton({
		Name = "Toggle AFK Zone (Enter/Leave)",
		Callback = function()
			if not remotes.Afk then
				return
			end
			local inAfk = type(LocalPlayer:GetAttribute("AfkSince")) == "number"
			pcall(function()
				remotes.Afk:InvokeServer(if inAfk then "leave" else "enter")
			end)
		end,
	})

	TpSec:AddButton({
		Name = "Travel World 1 <-> World 2",
		Callback = function()
			if remotes.Travel then
				pcall(function()
					remotes.Travel:InvokeServer()
				end)
			end
		end,
	})
end

local MoveSec = TpRight:CreateSection({ Name = "Movement & Speed", Icon = "wind", Collapsible = true })

MoveSec:AddToggle({
	Name = "Infinite Stamina",
	Description = "Обнуляет расход стамины (burstDrain = 0) для текущей и новых форм",
	Default = false,
	Callback = function(state)
		st.infStamina = state
		syncCreatureMovement()
	end,
})

MoveSec:AddToggle({
	Name = "Swim Speedhack",
	Description = "Ускоряет maxSpeed/burstSpeed в SwimController (работает на ПК и телефоне)",
	Default = false,
	Callback = function(state)
		st.swimSpeed = state
		syncCreatureMovement()
	end,
})

MoveSec:AddSlider({
	Name = "Swim Speed",
	Min = 50,
	Max = 450,
	Default = 150,
	Decimals = 0,
	Callback = function(v)
		st.swimSpeedVal = v
		if st.swimSpeed then
			syncCreatureMovement()
		end
	end,
})

local EspSec = TpRight:CreateSection({ Name = "ESP, Visuals & AFK", Icon = "eye", Collapsible = true })

EspSec:AddToggle({
	Name = "Creatures & Bosses ESP",
	Description = "Золотой = Минибосс/Босс, Красный = Игрок, Голубой = Рыбы",
	Default = false,
	Callback = function(state)
		st.creatureEsp = state
		if not state then
			clearCreatureEsp()
		end
	end,
})

EspSec:AddToggle({
	Name = "High-XP Food ESP (>=25 XP)",
	Description = "Подсвечивает редкую и самую жирную еду (OilBulb, KyaniteShard, RingPearl и др.)",
	Default = false,
	Callback = function(state)
		st.foodEsp = state
		if not state then
			clearFoodEsp()
		end
	end,
})

EspSec:AddToggle({
	Name = "Clear Water (Fullbright)",
	Description = "Убирает подводный фильтр, туман и размытие",
	Default = false,
	Callback = function(state)
		st.clearWater = state
		if state then
			Lighting.Brightness = 2
			local ug = Lighting:FindFirstChild("UnderwaterGrade")
			if ug and ug:IsA("ColorCorrectionEffect") then
				ug.Enabled = false
			end
			local bl = Lighting:FindFirstChild("Blur")
			if bl and bl:IsA("BlurEffect") then
				bl.Enabled = false
			end
			local atm = Lighting:FindFirstChildOfClass("Atmosphere")
			if atm then
				atm.Density = 0
			end
		else
			Lighting.Brightness = 0.65
			local ug = Lighting:FindFirstChild("UnderwaterGrade")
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
		st.antiAfk = state
	end,
})

EspSec:AddToggle({
	Name = "Auto Rejoin on Disconnect",
	Default = true,
	Callback = function(state)
		st.autoRejoin = state
	end,
})

-- ===================================================================== --
--                                 LOOPS                                 --
-- ===================================================================== --
local function getFilteredCreatures(maxRange: number, overrideFilter: string?): { { model: Model, part: BasePart, dist: number, isBoss: boolean } }
	local char = getChar()
	local root = getRoot()
	local res = {}
	if not char or not root then
		return res
	end
	local filter = overrideFilter or st.biteFilter
	for _, model in ipairs(CollectionService:GetTagged("Creature")) do
		if model ~= char and model:IsA("Model") then
			if not model:GetAttribute("Protected") and not model:GetAttribute("Dead") and not model:GetAttribute("HiddenUntil") then
				local isPlayer = Players:GetPlayerFromCharacter(model) ~= nil
				local isBoss = (model:GetAttribute("Boss") ~= nil) or (model:GetAttribute("Miniboss") ~= nil)
				local allowed = false
				if filter == "All (Incl. Players)" then
					allowed = true
				elseif filter == "Bosses Only" then
					allowed = isBoss
				else
					allowed = not isPlayer
				end
				if allowed then
					local part = (model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")) :: BasePart?
					if part and isPointInPlayableArea(part.Position) then
						local d = (part.Position - root.Position).Magnitude
						if d <= maxRange then
							table.insert(res, { model = model, part = part, dist = d, isBoss = isBoss })
						end
					end
				end
			end
		end
	end
	table.sort(res, function(a, b)
		return a.dist < b.dist
	end)
	return res
end

-- Auto Farm Food (TP) Loop: Best XP or Nearest, Void-Safe, Mouth-aligned
task.spawn(function()
	while running do
		local root = getRoot()
		local foodFolder = workspace:FindFirstChild("Food")
		if root and foodFolder and st.autoTpFood then
			local escaping = false
			if st.autoDodge then
				local ch = getChar()
				local hp = tonumber(ch and ch:GetAttribute("Health")) or 1
				local mhp = tonumber(ch and ch:GetAttribute("MaxHealth")) or 1
				escaping = (mhp > 0 and (hp / mhp) < 0.45) or (LocalPlayer:GetAttribute("VoidWarn") == true)
			end
			if not escaping then
				local bestF: BasePart? = nil
				local bestScore = -1e9
				local wantBestXp = (st.foodMode == "Best XP Food (Void-Safe)")
				for _, f in ipairs(foodFolder:GetChildren()) do
					if f:IsA("BasePart") and isPointInPlayableArea(f.Position) then
						local d = (f.Position - root.Position).Magnitude
						if d < 1800 then
							local xp = foodXpMap[f.Name] or 1
							local sc = if wantBestXp then (xp * 15 - d * 0.08) else (-d)
							if sc > bestScore then
								bestScore = sc
								bestF = f
							end
						end
					end
				end
				if bestF and bestF.Parent then
					local deadline = os.clock() + 0.3
					while running and st.autoTpFood and bestF.Parent and os.clock() < deadline do
						local r = getRoot()
						if not r then
							break
						end
						-- Align mouth/nose onto food
						local noseOffset = r.CFrame.LookVector * (r.Size.X * 0.35)
						r.CFrame = CFrame.new(bestF.Position - noseOffset) * r.CFrame.Rotation
						r.AssemblyLinearVelocity = Vector3.zero
						if type(firetouchinterest) == "function" then
							pcall(firetouchinterest, bestF, r, 0)
							pcall(firetouchinterest, bestF, r, 1)
						end
						task.wait(0.05)
					end
				else
					task.wait(0.15)
				end
			else
				task.wait(0.25)
			end
		else
			task.wait(0.25)
		end
	end
end)

-- Combat: Auto Bite Aura + Auto Chase + Miniboss Hunter + Auto Ability + Auto Dodge
task.spawn(function()
	local fleeingUntil = 0
	local mbBiomes = {}
	if cfg.MinibossDefinitions and type(cfg.MinibossDefinitions.Biomes) == "table" and cfg.BiomeDefinitions and type(cfg.BiomeDefinitions.Biomes) == "table" then
		for bName, _ in pairs(cfg.MinibossDefinitions.Biomes) do
			local bInfo = cfg.BiomeDefinitions.Biomes[bName]
			if bInfo and bInfo.center then
				local c = bInfo.center
				local y = if bName == "LavaLakes" then -520 elseif bName == "TreeSpires" then -460 elseif bName == "BloodKelp" or bName == "JellyCaves" then -290 else -120
				table.insert(mbBiomes, Vector3.new(c.X, y, c.Z))
			end
		end
	end
	local mbIdx = 1
	local lastMbHop = 0

	while running do
		local root = getRoot()
		local char = getChar()
		if root and char then
			local hp = tonumber(char:GetAttribute("Health")) or 1
			local mhp = tonumber(char:GetAttribute("MaxHealth")) or 1
			local voidWarn = LocalPlayer:GetAttribute("VoidWarn") == true
			if st.antiVoid and (not isPointInPlayableArea(root.Position) or voidWarn) then
				root.CFrame = CFrame.new(getSafePoint())
				root.AssemblyLinearVelocity = Vector3.zero
				task.wait(0.2)
				continue
			end
			if st.autoDodge and ((mhp > 0 and (hp / mhp) < 0.45) or voidWarn) then
				fleeingUntil = os.clock() + 4
			end
			if st.autoDodge and os.clock() < fleeingUntil and (mhp > 0 and (hp / mhp) < 0.85 or voidWarn) then
				root.CFrame = CFrame.new(getSafePoint())
				root.AssemblyLinearVelocity = Vector3.zero
				task.wait(0.2)
				continue
			end

			if st.huntMinibosses then
				local bosses = getFilteredCreatures(900, "Bosses Only")
				local target = bosses[1]
				if target then
					if target.dist > 14 then
						local dir = (target.part.Position - root.Position)
						local u = if dir.Magnitude > 0.01 then dir.Unit else Vector3.new(0, 0, 1)
						root.CFrame = CFrame.new(target.part.Position - u * 6, target.part.Position)
						root.AssemblyLinearVelocity = Vector3.zero
					end
					if remotes.Bite then
						local dir = (target.part.Position - root.Position)
						local u = if dir.Magnitude > 0.01 then dir.Unit else root.CFrame.LookVector
						pcall(function()
							remotes.Bite:FireServer(u, target.model)
						end)
					end
				elseif #mbBiomes > 0 and os.clock() - lastMbHop >= 3.2 then
					lastMbHop = os.clock()
					local pos = mbBiomes[mbIdx]
					mbIdx = (mbIdx % #mbBiomes) + 1
					if pos and isPointInPlayableArea(pos) then
						root.CFrame = CFrame.new(pos)
						root.AssemblyLinearVelocity = Vector3.zero
					end
				end
			elseif st.autoChase then
				local list = getFilteredCreatures(600)
				local first = list[1]
				if first then
					if first.dist > 14 then
						local dir = (first.part.Position - root.Position)
						local u = if dir.Magnitude > 0.01 then dir.Unit else Vector3.new(0, 0, 1)
						root.CFrame = CFrame.new(first.part.Position - u * 6, first.part.Position)
						root.AssemblyLinearVelocity = Vector3.zero
					end
					if remotes.Bite then
						local dir = (first.part.Position - root.Position)
						local u = if dir.Magnitude > 0.01 then dir.Unit else root.CFrame.LookVector
						pcall(function()
							remotes.Bite:FireServer(u, first.model)
						end)
					end
				end
			elseif st.biteAura and remotes.Bite then
				local list = getFilteredCreatures(st.biteRange)
				for i = 1, math.min(3, #list) do
					local t = list[i]
					local dir = (t.part.Position - root.Position)
					local u = if dir.Magnitude > 0.01 then dir.Unit else root.CFrame.LookVector
					pcall(function()
						remotes.Bite:FireServer(u, t.model)
					end)
				end
			end

			if st.autoAbility and remotes.UseAbility then
				local list = getFilteredCreatures(130)
				local t = list[1]
				local dir = if t and (t.part.Position - root.Position).Magnitude > 0.01
					then (t.part.Position - root.Position).Unit
					else root.CFrame.LookVector
				pcall(function()
					remotes.UseAbility:FireServer(dir, if t then t.model else nil)
				end)
			end
		end
		task.wait(0.12)
	end
end)

-- Progression, Rewards, ESP & Stats Loop
task.spawn(function()
	local rarityScore = { Mythical = 5, Legendary = 4, Epic = 3, Rare = 2, Uncommon = 1, Common = 0 }
	local idPriority = { Bite = 5, Health = 4, Speed = 3, Feeding = 2, Stamina = 1 }
	local abilStats = (cfg.AbilityUpgradeConfig and cfg.AbilityUpgradeConfig.Stats) or { "Power", "Cooldown", "Reach", "Duration" }

	while running do
		-- 1. Smart Upgrade Card Picker (parses UpgradeOffer)
		if st.autoPickCards and remotes.PickUpgrade then
			local pend = tonumber(LocalPlayer:GetAttribute("UpgradesPending")) or 0
			local offer = LocalPlayer:GetAttribute("UpgradeOffer")
			if pend > 0 and type(offer) == "string" and offer ~= "" then
				local bestId: string? = nil
				local bestScore = -1
				for _, entry in ipairs(string.split(offer, ",")) do
					local id, rar = table.unpack(string.split(entry, ":"))
					if id and id ~= "" then
						local sc = (rarityScore[rar or "Common"] or 0) * 10 + (idPriority[id] or 0)
						if sc > bestScore then
							bestScore = sc
							bestId = id
						end
					end
				end
				if bestId then
					pcall(function()
						remotes.PickUpgrade:FireServer(bestId)
					end)
				end
			end
		end

		-- 2. Auto Evolve (checks ProgressionConfig.Forms + WornHere + MissingNeeded)
		if st.autoEvolve and remotes.Evolve and cfg.ProgressionConfig then
			local pc = cfg.ProgressionConfig
			local curForm = LocalPlayer:GetAttribute("FormId")
			local char = getChar()
			local inCombat = char and char:GetAttribute("InCombat") == true
			if type(curForm) == "string" and not inCombat and type(pc.Forms) == "table" then
				local info = pc.Forms[curForm]
				if info and type(info.next) == "table" then
					for _, nf in ipairs(info.next) do
						local okW, worn = pcall(pc.WornHere, nf)
						local okM, missing = pcall(pc.MissingNeeded, LocalPlayer, nf)
						if okW and worn == true and okM and missing == 0 then
							pcall(function()
								remotes.Evolve:FireServer(nf)
							end)
							break
						end
					end
				end
			end
		end

		-- 3. Auto Buy Ability Upgrades
		if st.autoAbilUpgrades and remotes.BuyAbilityUpgrade then
			local curForm = LocalPlayer:GetAttribute("FormId")
			if type(curForm) == "string" then
				for _, statKey in ipairs(abilStats) do
					if not running or not st.autoAbilUpgrades then
						break
					end
					pcall(function()
						remotes.BuyAbilityUpgrade:InvokeServer(curForm, statKey)
					end)
				end
			end
		end

		-- 4. Auto Rewards & Wheel & Rebirth & Respawn
		if st.autoRewards and remotes.Rewards then
			pcall(function() remotes.Rewards:InvokeServer("daily") end)
			pcall(function() remotes.Rewards:InvokeServer("playtime") end)
			pcall(function() remotes.Rewards:InvokeServer("group") end)
			for i = 1, 4 do
				pcall(function() remotes.Rewards:InvokeServer("mission", i) end)
			end
		end
		if st.autoSpin and remotes.WheelSpin then
			local spins = tonumber(LocalPlayer:GetAttribute("Spins")) or 0
			local freeAt = tonumber(LocalPlayer:GetAttribute("FreeSpinAt")) or 9e15
			if spins > 0 or os.time() >= freeAt then
				pcall(function()
					remotes.WheelSpin:InvokeServer()
				end)
			end
		end
		if st.autoRebirth and remotes.Rebirth then
			pcall(function()
				remotes.Rebirth:InvokeServer("go")
			end)
		end
		local ch = getChar()
		if ch and ch:GetAttribute("Dead") == true then
			local revCount = tonumber(LocalPlayer:GetAttribute("Revives")) or 0
			if st.autoRevive and revCount > 0 and remotes.UseRevive then
				pcall(function()
					remotes.UseRevive:FireServer()
				end)
			elseif st.autoRespawn and remotes.Respawn then
				pcall(function()
					remotes.Respawn:FireServer()
				end)
			end
		end

		-- 5. Keep Clear Water & Movement patches applied across evolutions
		if st.infStamina or st.swimSpeed then
			syncCreatureMovement()
		end
		if st.clearWater then
			local ug = Lighting:FindFirstChild("UnderwaterGrade")
			if ug and ug:IsA("ColorCorrectionEffect") and ug.Enabled then
				ug.Enabled = false
			end
			local atm = Lighting:FindFirstChildOfClass("Atmosphere")
			if atm and atm.Density > 0 then
				atm.Density = 0
			end
		end

		-- 6. ESP
		if st.creatureEsp then
			local char = getChar()
			for _, m in ipairs(CollectionService:GetTagged("Creature")) do
				if m ~= char and m:IsA("Model") and not m:GetAttribute("Dead") then
					if not m:FindFirstChild("MoroFishESP") then
						local isBoss = (m:GetAttribute("Boss") ~= nil) or (m:GetAttribute("Miniboss") ~= nil)
						local isPlayer = Players:GetPlayerFromCharacter(m) ~= nil
						local hl = Instance.new("Highlight")
						hl.Name = "MoroFishESP"
						hl.Adornee = m
						hl.FillTransparency = 0.72
						hl.OutlineTransparency = 0
						hl.FillColor = if isBoss then Color3.fromRGB(255, 200, 40) elseif isPlayer then Color3.fromRGB(255, 65, 65) else Color3.fromRGB(70, 220, 255)
						hl.Parent = m
					end
				end
			end
		end
		if st.foodEsp then
			local ff = workspace:FindFirstChild("Food")
			if ff then
				for _, f in ipairs(ff:GetChildren()) do
					if f:IsA("BasePart") and (foodXpMap[f.Name] or 0) >= 25 then
						if not f:FindFirstChild("MoroFoodESP") then
							local box = Instance.new("SelectionBox")
							box.Name = "MoroFoodESP"
							box.Adornee = f
							box.Color3 = Color3.fromRGB(85, 255, 130)
							box.LineThickness = 0.08
							box.Parent = f
						end
					end
				end
			end
		end

		-- 7. Live Stats Labels
		pcall(function()
			local char = getChar()
			local curForm = tostring(LocalPlayer:GetAttribute("FormId") or "?")
			local nextTxt = ""
			if cfg.ProgressionConfig and type(cfg.ProgressionConfig.Forms) == "table" and cfg.ProgressionConfig.Forms[curForm] then
				local nx = cfg.ProgressionConfig.Forms[curForm].next
				if type(nx) == "table" and nx[1] then
					nextTxt = " -> " .. tostring(nx[1])
				end
			end
			setLabelText(lblSpecies, "Form: " .. curForm .. nextTxt)
			setLabelText(lblLevel, string.format("Level: %s (XP: %s/%s)", tostring(LocalPlayer:GetAttribute("Level") or 0), tostring(LocalPlayer:GetAttribute("XP") or 0), tostring(LocalPlayer:GetAttribute("XPNext") or 0)))
			setLabelText(lblBiomass, "Biomass / Coins: " .. tostring(LocalPlayer:GetAttribute("Biomass") or 0))
			if char then
				setLabelText(lblStats, string.format("HP: %d/%d | DMG: %.1f", math.floor(tonumber(char:GetAttribute("Health")) or 0), math.floor(tonumber(char:GetAttribute("MaxHealth")) or 0), tonumber(char:GetAttribute("Damage")) or 0))
			end
			setLabelText(lblRebirth, "Rebirths: " .. tostring(LocalPlayer:GetAttribute("Rebirths") or 0))
		end)

		task.wait(0.8)
	end
end)

-- Heartbeat: CFrame Swim Boost when holding Shift + SwimSpeed (works even without Humanoid)
table.insert(connections, RunService.Heartbeat:Connect(function(dt)
	if not running or not st.swimSpeed then
		return
	end
	local root = getRoot()
	local cam = workspace.CurrentCamera
	if root and cam and (UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)) then
		local dir = Vector3.zero
		if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir += cam.CFrame.LookVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir -= cam.CFrame.LookVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir += cam.CFrame.RightVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir -= cam.CFrame.RightVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.Space) or UserInputService:IsKeyDown(Enum.KeyCode.E) then dir += Vector3.yAxis end
		if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.Q) then dir -= Vector3.yAxis end
		if dir.Magnitude > 0.05 then
			root.CFrame += dir.Unit * (st.swimSpeedVal * 1.5 * dt)
		end
	end
end))

-- Anti-AFK + NetworkPause + Auto Rejoin
table.insert(connections, LocalPlayer.Idled:Connect(function()
	if not running or not st.antiAfk then
		return
	end
	pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.zero)
	end)
end))

task.spawn(function()
	local function destroyNetworkPause()
		if not st.antiAfk then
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
		if running and st.antiAfk and child.Name == "RobloxGui" then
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
			if reconnecting or not running or not st.autoRejoin then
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
	pcall(clearCreatureEsp)
	pcall(clearFoodEsp)
	st.infStamina = false
	st.swimSpeed = false
	pcall(syncCreatureMovement)
	pcall(applyNoAbilityCooldown, false)
	st.noBiteCd = false
	st.opLunge = false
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
