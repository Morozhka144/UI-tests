-- MoroElite: Stand Simulator Hub (M1/Skills, Dodge, Training, Passes, Teleports & Ghost)
-- Загружает библиотеку MoroElite (GitHub + локальный кэш)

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

if type(_G.__MoroJojoHubCleanup) == "function" then
	pcall(_G.__MoroJojoHubCleanup)
end

if _G.__MoroJojoHubCleanup then
	pcall(_G.__MoroJojoHubCleanup)
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

-- Модули игры
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Client = ReplicatedStorage:WaitForChild("Client")

local PlayerState = require(Client.Core.PlayerState)
local PredictedCast = require(Client.Core.PredictedCast)
local lastAnimCastAt: { [string]: number } = {}
local EnemyUI = require(Client.UI.World.EnemyUI)
local ZoneLocator = require(Client.Core.ZoneLocator)
local QuestsUI = require(Client.UI.V2.QuestsUI)
local CutsceneSkip = require(Client.UI.V2.CutsceneSkip)
local cutsceneOrigs = {
	skipShow = CutsceneSkip and CutsceneSkip.Show,
	arrowMod = (function()
		local cs = Client:FindFirstChild("Cutscenes")
		local m = cs and cs:FindFirstChild("ArrowAwakening")
		if m then
			local ok, mod = pcall(require, m)
			if ok then
				return mod
			end
		end
		return nil
	end)(),
	awakeningMod = (function()
		local cs = Client:FindFirstChild("Cutscenes")
		local m = cs and cs:FindFirstChild("Awakening")
		if m then
			local ok, mod = pcall(require, m)
			if ok then
				return mod
			end
		end
		return nil
	end)(),
}
cutsceneOrigs.arrowPlay = cutsceneOrigs.arrowMod and cutsceneOrigs.arrowMod.Play
cutsceneOrigs.awakeningPlay = cutsceneOrigs.awakeningMod and cutsceneOrigs.awakeningMod.Play
local StandDecks = require(Shared.Combat.StandDecks)
local CardStats = require(Shared.Rules.CardStats)
local AbilityConfig = require(Shared.Config.AbilityConfig)
local BasicHeroConfig = require(Shared.Config.Heroes.BasicHeroConfig)
local TrainingConfig = require(Shared.Config.TrainingConfig)
local TeleportConfig = require(Shared.Config.TeleportConfig)
local ShopConfig = require(Shared.Config.ShopConfig)
local ForgeConfig = require(Shared.Config.ForgeConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local OreDropConfig = require(Shared.Config.OreDropConfig)
local CarryConfig = require(Shared.Config.CarryConfig)
local TraitConfig = require(Shared.Config.TraitConfig)
local PetConfig = require(Shared.Config.PetConfig)
local PotionConfig = require(Shared.Config.PotionConfig)
local ArmorConfig = require(Shared.Config.ArmorConfig)

-- Состояние
local running = true
local extraConnections: { RBXScriptConnection } = {}
local telegraphConn: RBXScriptConnection? = nil

-- Combat
local autoM1Enabled = false
local autoSkillsEnabled = false
local skillsMode = "Remote"
local selectedSkillSlots: { [number]: boolean } = {
	[1] = true,
	[2] = true,
	[3] = true,
	[4] = true,
}
local ignoreBosses = false
local attackTargets: { [string]: boolean } = {
	["Regular Mobs"] = true,
	["Bosses"] = true,
}
local attackSpeedLevel = 7
local attackRange = 42
local autoTPToEnemy = false
local multiTargetAttack = false

-- Dodge
local autoDodge = false
local autoDodgeMelee = false
local blockMeleeHits = false
local returnAfterDodge = true
local dodgeMargin = 5
local activeHazards: { { pos: Vector3, radius: number, expiresAt: number } } = {}
local preDodgeCF: CFrame? = nil
local activeDodges = 0

-- Farm & Progression
local autoTPBestTrain = false
local autoRebirth = false
local autoBestGearEnabled = false
local activeGearZone: string? = nil
local savedPrevStand: string? = nil
local savedPrevArmor: { [string]: string } = {}
local restorePreviousGear: () -> ()
local autoClaimQuests = false
local autoClaimDaily = false
local autoCollectOffline = false
local autoEquipBest = false
local autoFuseAll = false
local autoPickupNearby = false
local autoPickupAll = false
local selectedPickupRarities: { [string]: boolean } = {}
local autoBankOres = false
local autoSellOres = false
local selectedSellRarities: { [string]: boolean } = {}
local isBankingOrPickingUp = false
local autoHatchEgg = false
local autoEquipBestPets = false
local autoGoldenPets = false
local selectedEggName = "Starter Egg"
local hatchCount = 1
local autoOpenBossChests = false
local autoCraftArrow = false
local autoForgeSkip = false
local forgeMode = "Cheapest First (4 Ores)"
local autoUseArrow = false
local useArrowRarity = "Common"
local autoBuyOreUpgrades = false
local autoBuyTree = false
local autoLevelStand = false
local autoClaimIndex = false
local autoRollTrait = false
local targetTraitTier = "Legendary"
local targetTraitName = "Any"
local autoBuyPotions = false
local autoUsePotions = false
local selectedPotionTypes: { [string]: boolean } = {
	Luck = true,
	Power = true,
	Cash = true,
}
local autoForgeArmor = false
local armorForgeSlot = "Coat"
local armorForgeMode = "Cheapest Same Rarity"
local autoEquipBestArmor = false
local autoSellWeakArmor = false

-- AFK Farm Mode
local afkFarmEnabled = false
local afkMode = "Zone Farm (Mobs + Ores)"
local afkZoneName = "Park Outskirts"
local afkIgnoreBosses = true
local afkDisable3D = false
local antiIdleBypass = true
local climbState = {
	idx = 0,
	totalUnlocked = 1,
	trainUntil = 0,
	lastRebirths = -1,
	lastPower = 0,
	curTarget = nil :: Model?,
	targetStartT = 0,
	targetStartHp = 0,
	targetIsBoss = false,
	bossBlockedUntil = 0,
	nextAdvanceAt = 0,
	nextAreaAfterMax = nil :: string?,
	probeArea = nil :: string?,
	probeUntil = 0,
	homeWorld = 0,
	winterUsePrev = false,
	winterSwitchAt = 0,
}

local ZoneList: { string } = {}
local ZoneByName: { [string]: string } = {}
for w = 1, 10 do
	local tbl = TeleportConfig and TeleportConfig["WORLD" .. tostring(w)]
	if type(tbl) == "table" then
		for _, z in ipairs(tbl) do
			local label = "[W" .. tostring(w) .. "] " .. tostring(z.Name or z.Area)
			table.insert(ZoneList, label)
			ZoneByName[label] = z.Area
		end
	end
end
local selectedZoneName = ZoneList[1] or "[W1] Park Outskirts"
afkZoneName = selectedZoneName

-- Passes & Exploits
local unlockPassesActive = false

-- Movement & Ghost
local customSpeedEnabled = false
local customSpeedValue = 45
local infiniteJumpEnabled = false
local shiftSprintEnabled = true
local sprintBaseSpeed: number? = nil
local isGhost = false
local ghostDepth = 8
local ghostConn: RBXScriptConnection? = nil
local ghostPlatform: Part? = nil
local fakeCamPart: Part? = nil

-- Утилиты
local function getHRP(): BasePart?
	local char = LocalPlayer.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function flatVec(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function raycastGroundY(x: number, refY: number, z: number): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	if LocalPlayer.Character then
		table.insert(ignore, LocalPlayer.Character)
	end
	local enemies = workspace:FindFirstChild("Enemies")
	if enemies then
		table.insert(ignore, enemies)
	end
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true

	local hit = workspace:Raycast(Vector3.new(x, refY + 40, z), Vector3.new(0, -120, 0), params)
	if hit and hit.Instance then
		return hit.Position.Y + 3.2
	end
	return nil
end

local function getEquippedStand(): string?
	local data = PlayerState and PlayerState.Data
	if data and type(data.Equipped) == "table" and type(data.Equipped[1]) == "string" then
		return data.Equipped[1]
	end
	local attr = LocalPlayer:GetAttribute("EquippedStand")
	if type(attr) == "string" and #attr > 0 then
		return attr
	end
	return nil
end

local function getFilteredEnemies(origin: Vector3, maxDist: number): { any }
	local out: { any } = {}
	if not (EnemyUI and EnemyUI.Near) then
		return out
	end
	local ok, near = pcall(EnemyUI.Near, origin, maxDist)
	if not ok or type(near) ~= "table" then
		return out
	end
	for _, e in ipairs(near) do
		local model = e.Model
		if model and model.Parent and model:GetAttribute("Dead") ~= true and model:GetAttribute("DeadLocal") ~= true then
			local hum = model:FindFirstChildOfClass("Humanoid")
			if not hum or hum.Health > 0 then
				local isBoss = model:GetAttribute("Boss") == true
				if not (ignoreBosses and isBoss) and ((isBoss and attackTargets["Bosses"]) or (not isBoss and attackTargets["Regular Mobs"])) then
					table.insert(out, e)
				end
			end
		end
	end
	return out
end

-- ===================================================================== --
--                              AUTO DODGE                               --
-- ===================================================================== --
local function pruneHazards()
	local now = os.clock()
	for i = #activeHazards, 1, -1 do
		if now >= activeHazards[i].expiresAt then
			table.remove(activeHazards, i)
		end
	end
end

local function isInsideTelegraphPart(posXZ: Vector3, part: BasePart, margin: number): boolean
	if not part.Parent then
		return false
	end
	if part:IsA("Part") and part.Shape == Enum.PartType.Cylinder then
		local r = math.max(part.Size.Y, part.Size.Z) * 0.5 + margin
		return (posXZ - flatVec(part.Position)).Magnitude <= r
	end
	local localPt = part.CFrame:PointToObjectSpace(Vector3.new(posXZ.X, part.Position.Y, posXZ.Z))
	local half = part.Size * 0.5
	return math.abs(localPt.X) <= (half.X + margin) and math.abs(localPt.Z) <= (half.Z + margin)
end

local function hasActiveTelegraphs(): boolean
	local folder = workspace:FindFirstChild("_EnemyTelegraphs")
	if folder and #folder:GetChildren() > 0 then
		return true
	end
	return #activeHazards > 0
end

local function isPointUnsafe(posXZ: Vector3, margin: number, refY: number): boolean
	if not isGhost and raycastGroundY(posXZ.X, refY, posXZ.Z) == nil then
		return true
	end
	local folder = workspace:FindFirstChild("_EnemyTelegraphs")
	if folder then
		for _, child in ipairs(folder:GetChildren()) do
			if child:IsA("BasePart") and child.Transparency < 0.98 then
				if isInsideTelegraphPart(posXZ, child, margin) then
					return true
				end
			end
		end
	end
	for _, h in ipairs(activeHazards) do
		if (posXZ - h.pos).Magnitude <= (h.radius + margin) then
			return true
		end
	end
	return false
end

local function findBestSafeSpot(hrpPos: Vector3): Vector3?
	pruneHazards()
	local hrpXZ = flatVec(hrpPos)
	if not isPointUnsafe(hrpXZ, dodgeMargin, hrpPos.Y) then
		return nil
	end

	-- Якорь поля битвы: ближайший враг в 60 студах или точка до начала доджа
	local anchorXZ = if preDodgeCF then flatVec(preDodgeCF.Position) else hrpXZ
	local nearEnemies = getFilteredEnemies(hrpPos, 60)
	if nearEnemies[1] and nearEnemies[1].Position then
		anchorXZ = flatVec(nearEnemies[1].Position)
	end

	local bestXZ: Vector3? = nil
	local bestScore = math.huge
	local steps = 16

	local function tryCenter(centerXZ: Vector3, radii: { number }, maxAnchorDist: number, margin: number)
		for _, r in ipairs(radii) do
			for i = 0, steps - 1 do
				local ang = (i / steps) * math.pi * 2
				local candXZ = centerXZ + Vector3.new(math.cos(ang) * r, 0, math.sin(ang) * r)
				local distAnchor = (candXZ - anchorXZ).Magnitude
				if distAnchor <= maxAnchorDist and not isPointUnsafe(candXZ, margin, hrpPos.Y) then
					local distHrp = (candXZ - hrpXZ).Magnitude
					local score = distAnchor * 1.4 + distHrp * 0.6
					if score < bestScore then
						bestScore = score
						bestXZ = candXZ
					end
				end
			end
		end
	end

	-- Ищем безопасную точку в сторону от угроз, оставаясь в пределах поля боя (<= 38 студов от якоря)
	tryCenter(hrpXZ, { 8, 14, 22, 30 }, 38, dodgeMargin)
	tryCenter(anchorXZ, { 14, 20, 28, 34 }, 38, dodgeMargin)

	if not bestXZ then
		-- Запасной поиск чуть шире и с меньшим отступом
		tryCenter(anchorXZ, { 16, 24, 34, 44 }, 52, 2)
	end

	if bestXZ then
		local gY = raycastGroundY(bestXZ.X, hrpPos.Y + 30, bestXZ.Z)
		local safeY = if not isGhost then (gY or hrpPos.Y) else (if gY then (gY - ghostDepth) else hrpPos.Y)
		return Vector3.new(bestXZ.X, safeY, bestXZ.Z)
	end
	return nil
end

local function performDodgeStep()
	local hrp = getHRP()
	if not hrp then
		return
	end
	local safePos = findBestSafeSpot(hrp.Position)
	if safePos then
		if activeDodges == 0 and not preDodgeCF then
			preDodgeCF = hrp.CFrame
		end
		hrp.CFrame = CFrame.new(safePos) * hrp.CFrame.Rotation
		hrp.AssemblyLinearVelocity = Vector3.zero
	end
end

local function extractVec3(val: any): Vector3?
	if typeof(val) == "Vector3" then
		return val
	elseif typeof(val) == "CFrame" then
		return val.Position
	elseif typeof(val) == "Instance" then
		if val:IsA("BasePart") then
			return val.Position
		elseif val:IsA("Model") then
			local pp = val.PrimaryPart or val:FindFirstChild("HumanoidRootPart")
			if pp and pp:IsA("BasePart") then
				return pp.Position
			end
		end
	elseif type(val) == "table" then
		if typeof(val.Position) == "Vector3" then
			return val.Position
		elseif typeof(val.Center) == "Vector3" then
			return val.Center
		elseif typeof(val.At) == "Vector3" then
			return val.At
		end
	end
	return nil
end

if Remotes:FindFirstChild("EnemyTelegraph") then
	telegraphConn = Remotes.EnemyTelegraph.OnClientEvent:Connect(function(a1, a2, a3, a4)
		if not running or not autoDodge then
			return
		end
		local pos = extractVec3(a2) or extractVec3(a1) or extractVec3(a3)
		if not pos then
			return
		end
		local radius = 12
		local duration = 1.2
		if type(a3) == "number" then
			radius = math.max(a3, 4)
		elseif type(a2) == "table" and type(a2.Radius) == "number" then
			radius = math.max(a2.Radius, 4)
		end
		if type(a4) == "number" then
			duration = math.clamp(a4, 0.4, 5)
		elseif type(a2) == "table" and type(a2.Duration) == "number" then
			duration = math.clamp(a2.Duration, 0.4, 5)
		end
		table.insert(activeHazards, {
			pos = flatVec(pos),
			radius = radius,
			expiresAt = os.clock() + duration + 0.2,
		})
		performDodgeStep()
	end)
end

-- ===================================================================== --
--                          PASSES & TELEPORTS                           --
-- ===================================================================== --
local ALL_PASS_IDS = {
	"VIP",
	"DoubleDamage",
	"DoubleLuck",
	"BossLoot",
	"GoldenBag",
	"DiamondBag",
	"DoubleSell",
	"SellAnywhere",
}

local function applyClientPasses(enable: boolean)
	local data = PlayerState and PlayerState.Data
	if data then
		if type(data.Passes) ~= "table" then
			data.Passes = {}
		end
		if type(data.AdminPassOverrides) ~= "table" then
			data.AdminPassOverrides = {}
		end
		for _, pid in ipairs(ALL_PASS_IDS) do
			data.Passes[pid] = if enable then true else nil
			data.AdminPassOverrides[pid] = if enable then true else nil
		end
	end
	for _, pid in ipairs(ALL_PASS_IDS) do
		LocalPlayer:SetAttribute(pid, if enable then true else nil)
	end
	LocalPlayer:SetAttribute("ForgeSkip", enable)
	LocalPlayer:SetAttribute("PetPasses", if enable then "AutoEquip,AutoDelete,ExtraSlots,SuperLuck" else "")
end

local function tpToBestTrainingStation(): boolean
	local hrp = getHRP()
	if not hrp or not TrainingConfig then
		return false
	end
	local folders = if TrainingConfig.StationsFolders
		then TrainingConfig.StationsFolders()
		elseif TrainingConfig.StationsFolder and TrainingConfig.StationsFolder() then { TrainingConfig.StationsFolder() }
		else {}
	if #folders == 0 then
		return false
	end
	local rebirths = (PlayerState and PlayerState.Data and tonumber(PlayerState.Data.Rebirths)) or 0
	local bestPart: Instance? = nil
	local bestMult = -1

	for _, folder in ipairs(folders) do
		for _, st in ipairs(folder:GetChildren()) do
			local paid = st:GetAttribute("PaidBag")
			local mult = tonumber(st:GetAttribute("Multiplier")) or 0
			local unlocked = false
			if paid then
				if not unlockPassesActive then
					local passes = PlayerState and PlayerState.Data and PlayerState.Data.Passes
					unlocked = type(passes) == "table" and passes[paid] == true
					if unlocked and TrainingConfig.PaidBags and TrainingConfig.PaidBags[paid] then
						mult = 999999 + (TrainingConfig.PaidBags[paid].Multiplier or 1)
					end
				end
			elseif mult > 0 and TrainingConfig.RequiredRebirths then
				local req = TrainingConfig.RequiredRebirths(mult)
				if type(req) == "number" and rebirths >= req then
					unlocked = true
				end
			end
			if unlocked and mult > bestMult then
				bestMult = mult
				bestPart = st
			end
		end
	end

	if bestPart then
		local zoneObj = bestPart:FindFirstChild("TrainZone") or bestPart:FindFirstChild("Pad", true) or bestPart:FindFirstChild("Zone", true) or bestPart
		local pos: Vector3? = nil
		if zoneObj:IsA("BasePart") then
			pos = zoneObj.Position
		elseif zoneObj:IsA("Model") then
			pos = zoneObj:GetPivot().Position
		end
		if pos then
			if LocalPlayer:GetAttribute("Training") == bestPart.Name or (flatVec(hrp.Position) - flatVec(pos)).Magnitude <= 4 then
				return false
			end
			hrp.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
			hrp.AssemblyLinearVelocity = Vector3.zero
			return true
		end
	end
	return false
end

local function getOreValue(oreName: string): number
	local oresCfg = (EconomyConfig and EconomyConfig.ORES) or (OreDropConfig and OreDropConfig.ORES) or {}
	local info = oresCfg[oreName]
	if not info then
		return 0
	end
	if tonumber(info.sellValue) then
		return tonumber(info.sellValue) :: number
	end
	local rarities = (EconomyConfig and EconomyConfig.RARITIES) or {}
	return table.find(rarities, info.rarity) or 0
end

local function isOreAllowedToPickup(oreName: string): boolean
	if next(selectedPickupRarities) == nil then
		return true
	end
	local oresCfg = (EconomyConfig and EconomyConfig.ORES) or (OreDropConfig and OreDropConfig.ORES) or {}
	local info = oresCfg[oreName]
	if info and info.rarity then
		return selectedPickupRarities[info.rarity] == true
	end
	return false
end

local function getMaxCarryCapacity(): number
	if OreDropConfig and type(OreDropConfig.CarryOf) == "function" and PlayerState and PlayerState.Data then
		local ok, cap = pcall(OreDropConfig.CarryOf, PlayerState.Data)
		if ok and type(cap) == "number" and cap > 0 then
			return math.floor(cap)
		end
	end
	return (CarryConfig and tonumber(CarryConfig.Capacity)) or 5
end

local function hasPendingTargetOres(): boolean
	local lod = workspace:FindFirstChild("LocalOreDrops")
	if not lod then
		return false
	end
	local carried = tonumber(LocalPlayer:GetAttribute("CarriedOres")) or 0
	local maxCarry = getMaxCarryCapacity()
	if carried >= maxCarry then
		return false
	end
	for _, d in ipairs(lod:GetChildren()) do
		if isOreAllowedToPickup(d.Name) then
			local pp = d:FindFirstChildWhichIsA("ProximityPrompt", true)
			if pp and pp.Enabled then
				return true
			end
		end
	end
	return false
end

local function pickupOres(nearbyOnly: boolean): number
	local hrp = getHRP()
	local lod = workspace:FindFirstChild("LocalOreDrops")
	if not hrp or not lod or type(fireproximityprompt) ~= "function" then
		return 0
	end
	local children = {}
	for _, d in ipairs(lod:GetChildren()) do
		if isOreAllowedToPickup(d.Name) then
			table.insert(children, d)
		end
	end
	if #children == 0 then
		return 0
	end
	-- Сортируем от самой дорогой руды к самой дешёвой
	table.sort(children, function(a, b)
		return getOreValue(a.Name) > getOreValue(b.Name)
	end)

	if not nearbyOnly then
		isBankingOrPickingUp = true
	end
	local savedCF = hrp.CFrame
	local picked = 0
	local maxCarry = getMaxCarryCapacity()
	for _, drop in ipairs(children) do
		if not running then
			break
		end
		if (tonumber(LocalPlayer:GetAttribute("CarriedOres")) or 0) >= maxCarry then
			break
		end
		local pp = drop:FindFirstChildWhichIsA("ProximityPrompt", true)
		if pp and pp.Enabled then
			local pos = if drop:IsA("BasePart") then drop.Position elseif drop:IsA("Model") then drop:GetPivot().Position else nil
			if pos then
				local dist = (pos - hrp.Position).Magnitude
				if not nearbyOnly or dist <= math.max(pp.MaxActivationDistance + 8, 28) then
					if not nearbyOnly and dist > pp.MaxActivationDistance then
						local yOff = if isGhost then -ghostDepth else 3
						hrp.CFrame = CFrame.new(pos + Vector3.new(0, yOff, 0))
						hrp.AssemblyLinearVelocity = Vector3.zero
						task.wait(0.18)
					end
					local deadline = os.clock() + 0.45
					repeat
						pcall(fireproximityprompt, pp)
						task.wait(0.08)
					until not running or not drop.Parent or not pp.Parent or not pp.Enabled or os.clock() >= deadline or (tonumber(LocalPlayer:GetAttribute("CarriedOres")) or 0) >= maxCarry
					picked += 1
				end
			end
		end
	end
	if not nearbyOnly then
		if not afkFarmEnabled and picked > 0 and hrp.Parent then
			hrp.CFrame = savedCF
			hrp.AssemblyLinearVelocity = Vector3.zero
		end
		isBankingOrPickingUp = false
	end
	return picked
end

local function sellSelectedRarityOres(): boolean
	local sellRemote = Remotes:FindFirstChild("SellShards")
	local data = PlayerState and PlayerState.Data
	if not sellRemote or not data or type(data.ForgeShards) ~= "table" then
		return false
	end
	local oresCfg = (EconomyConfig and EconomyConfig.ORES) or (OreDropConfig and OreDropConfig.ORES) or {}
	local toSell: { [string]: number } = {}
	local countTypes = 0
	for oreName, cnt in pairs(data.ForgeShards) do
		local n = math.floor(tonumber(cnt) or 0)
		local info = oresCfg[oreName]
		if n > 0 and info and info.rarity and selectedSellRarities[info.rarity] == true then
			toSell[oreName] = n
			countTypes += 1
		end
	end
	if countTypes == 0 then
		return false
	end
	local ok, res = pcall(function()
		return sellRemote:InvokeServer(toSell)
	end)
	if ok and type(res) == "table" and res.ok then
		return true
	end
	-- Если нет SellAnywhere, быстро тепаемся к SellStall / BaseSpawn, продаём и возвращаемся
	if ok and type(res) == "table" and type(res.err) == "string" and res.err:lower():find("base") then
		local hrp = getHRP()
		if hrp then
			local stall = workspace:FindFirstChild("SellStall")
			local baseCF = if stall then stall:GetPivot() else (LocalPlayer:GetAttribute("BaseSpawn") or CFrame.new(0, 5, 0))
			if typeof(baseCF) == "CFrame" then
				isBankingOrPickingUp = true
				local savedCF = hrp.CFrame
				hrp.CFrame = baseCF + Vector3.new(0, 3, 0)
				hrp.AssemblyLinearVelocity = Vector3.zero
				task.wait(0.2)
				local ok2, res2 = pcall(function()
					return sellRemote:InvokeServer(toSell)
				end)
				if hrp.Parent then
					hrp.CFrame = savedCF
					hrp.AssemblyLinearVelocity = Vector3.zero
				end
				isBankingOrPickingUp = false
				return ok2 and type(res2) == "table" and res2.ok == true
			end
		end
	end
	return false
end

local function craftArrowOnce(): (boolean, any)
	local forgeRemote = Remotes:FindFirstChild("Forge")
	local data = PlayerState and PlayerState.Data
	if not forgeRemote or not data or type(data.ForgeShards) ~= "table" then
		return false, "no_data"
	end
	local minOres = (ForgeConfig and ForgeConfig.MIN_ORES) or 4
	local maxOres = (ForgeConfig and ForgeConfig.MAX_ORES) or 10
	local maxKinds = (ForgeConfig and ForgeConfig.MAX_RARITIES) or 4
	local wantCount = if forgeMode:find("10") then maxOres else minOres
	local bestFirst = forgeMode:find("Best") ~= nil

	local rarityList = (EconomyConfig and EconomyConfig.RARITIES) or (ForgeConfig and ForgeConfig.RARITIES) or { "Common", "Rare", "Epic", "Legendary", "Mythic", "Secret", "Cosmic", "Divine", "Ancient", "Ethereal", "Transcendent", "Eternal" }
	local oresCfg = (EconomyConfig and EconomyConfig.ORES) or (OreDropConfig and OreDropConfig.ORES) or {}

	-- Группируем руду строго по редкости, чтобы никогда не смешивать редкую руду с дешёвой
	local byRarity: { [string]: { rIdx: number, total: number, ores: { { name: string, count: number, val: number } } } } = {}
	for oreName, cnt in pairs(data.ForgeShards) do
		local n = math.floor(tonumber(cnt) or 0)
		if n > 0 then
			local info = oresCfg[oreName]
			local rarity = (info and info.rarity) or "Common"
			local rIdx = table.find(rarityList, rarity) or 1
			local val = (info and tonumber(info.sellValue)) or rIdx
			if not byRarity[rarity] then
				byRarity[rarity] = { rIdx = rIdx, total = 0, ores = {} }
			end
			byRarity[rarity].total += n
			table.insert(byRarity[rarity].ores, { name = oreName, count = n, val = val })
		end
	end

	local validGroups: { { rIdx: number, total: number, ores: { { name: string, count: number, val: number } } } } = {}
	for _, grp in pairs(byRarity) do
		if grp.total >= minOres then
			table.insert(validGroups, grp)
		end
	end

	if #validGroups == 0 then
		return false, "not_enough_same_rarity"
	end

	table.sort(validGroups, function(a, b)
		if bestFirst then
			return a.rIdx > b.rIdx
		end
		return a.rIdx < b.rIdx
	end)

	local chosenGroup = validGroups[1]
	table.sort(chosenGroup.ores, function(a, b)
		if bestFirst then
			return a.val > b.val
		end
		return a.val < b.val
	end)

	local selection: { [string]: number } = {}
	local pickedTotal = 0
	local pickedKinds = 0
	local targetTotal = math.min(wantCount, chosenGroup.total)

	for _, entry in ipairs(chosenGroup.ores) do
		if pickedTotal >= targetTotal or pickedKinds >= maxKinds then
			break
		end
		local take = math.min(entry.count, targetTotal - pickedTotal)
		if take > 0 then
			selection[entry.name] = take
			pickedTotal += take
			pickedKinds += 1
		end
	end

	if pickedTotal < minOres then
		return false, "not_enough_same_rarity"
	end

	local ok, res = pcall(function()
		return forgeRemote:InvokeServer(selection)
	end)
	return ok, res
end

local function useArrowOnce(rarity: string): (boolean, any)
	local useRemote = Remotes:FindFirstChild("UseArrow")
	local data = PlayerState and PlayerState.Data
	if not useRemote or not data or type(data.Arrows) ~= "table" then
		return false, "no_data"
	end
	local targetRarity = rarity
	if targetRarity == "All" then
		for r, cnt in pairs(data.Arrows) do
			if (tonumber(cnt) or 0) > 0 then
				targetRarity = r
				break
			end
		end
	end
	if targetRarity == "All" or (tonumber(data.Arrows[targetRarity]) or 0) <= 0 then
		return false, "no_arrows"
	end
	return pcall(function()
		return useRemote:InvokeServer(targetRarity)
	end)
end

-- ===================================================================== --
--                              GHOST MODE                               --
-- ===================================================================== --
local function disableGhost()
	isGhost = false
	if ghostConn then
		ghostConn:Disconnect()
		ghostConn = nil
	end
	if ghostPlatform then
		ghostPlatform:Destroy()
		ghostPlatform = nil
	end
	if fakeCamPart then
		fakeCamPart:Destroy()
		fakeCamPart = nil
	end
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if Camera and hum then
		Camera.CameraSubject = hum
	end
	if char then
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
				part.CanCollide = true
			end
		end
		local hrp = getHRP()
		if hrp then
			hrp.CFrame = hrp.CFrame + Vector3.new(0, ghostDepth + 2, 0)
			hrp.AssemblyLinearVelocity = Vector3.zero
		end
	end
end

local function enableGhost()
	local hrp = getHRP()
	if not hrp then
		return
	end
	isGhost = true

	ghostPlatform = Instance.new("Part")
	ghostPlatform.Name = "MoroGhostFloor"
	ghostPlatform.Size = Vector3.new(30, 2, 30)
	ghostPlatform.Anchored = true
	ghostPlatform.Transparency = 1
	ghostPlatform.CanCollide = true
	ghostPlatform.Parent = workspace

	fakeCamPart = Instance.new("Part")
	fakeCamPart.Name = "MoroGhostCam"
	fakeCamPart.Size = Vector3.new(1, 1, 1)
	fakeCamPart.Anchored = true
	fakeCamPart.CanCollide = false
	fakeCamPart.Transparency = 1
	fakeCamPart.Parent = workspace

	hrp.CFrame = hrp.CFrame - Vector3.new(0, ghostDepth, 0)
	hrp.AssemblyLinearVelocity = Vector3.zero

	local lastColCheck = 0
	ghostConn = RunService.Heartbeat:Connect(function()
		if not running or not isGhost then
			return
		end
		local char = LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		local now = os.clock()
		if now - lastColCheck >= 0.45 then
			lastColCheck = now
			for _, part in ipairs(char:GetDescendants()) do
				if part:IsA("BasePart") and part.CanCollide then
					part.CanCollide = false
				end
			end
		end
		if ghostPlatform then
			ghostPlatform.CFrame = CFrame.new(root.Position.X, root.Position.Y - 4, root.Position.Z)
		end
		if fakeCamPart and Camera then
			fakeCamPart.CFrame = CFrame.new(root.Position + Vector3.new(0, ghostDepth + 2, 0))
			if Camera.CameraSubject ~= fakeCamPart then
				Camera.CameraSubject = fakeCamPart
			end
		end
	end)
end

local function bankCarriedOres(force: boolean?): boolean
	local hrp = getHRP()
	if not hrp then
		return false
	end
	local carried = tonumber(LocalPlayer:GetAttribute("CarriedOres")) or 0
	if not force and carried <= 0 then
		return false
	end
	local worldNum = if TeleportConfig and TeleportConfig.WorldAt then (tonumber(TeleportConfig.WorldAt(hrp.Position)) or 1) else (if hrp.Position.X > 1500 then 2 elseif hrp.Position.X < -4000 then 3 else 1)
	local baseCF = if worldNum >= 2 then LocalPlayer:GetAttribute("World" .. tostring(worldNum) .. "Spawn") else LocalPlayer:GetAttribute("BaseSpawn")
	if typeof(baseCF) ~= "CFrame" then
		baseCF = LocalPlayer:GetAttribute("BaseSpawn")
	end
	if typeof(baseCF) ~= "CFrame" then
		baseCF = CFrame.new(0, 5, 0)
	end
	isBankingOrPickingUp = true
	local savedCF = hrp.CFrame
	local wasGhost = isGhost
	local okBank, errBank = pcall(function()
		if not wasGhost then
			enableGhost()
		end
		local depth = math.clamp(if ghostDepth and ghostDepth > 0 then ghostDepth else 6, 4, 6)
		local startT = os.clock()
		local undergroundEnd = startT + 2.2
		local deadline = startT + 3.6
		repeat
			if not hrp.Parent then
				break
			end
			if os.clock() < undergroundEnd then
				hrp.CFrame = baseCF - Vector3.new(0, depth, 0)
			else
				if isGhost and not wasGhost then
					disableGhost()
				end
				hrp.CFrame = baseCF + Vector3.new(0, 2, 0)
			end
			hrp.AssemblyLinearVelocity = Vector3.zero
			task.wait(0.1)
		until (tonumber(LocalPlayer:GetAttribute("CarriedOres")) or 0) == 0 or os.clock() >= deadline
		if not wasGhost and isGhost then
			disableGhost()
		end
		if hrp.Parent then
			hrp.CFrame = savedCF
			hrp.AssemblyLinearVelocity = Vector3.zero
		end
	end)
	if not okBank then
		warn("[MoroElite] bankCarriedOres error: " .. tostring(errBank))
	end
	if not wasGhost and isGhost then
		pcall(disableGhost)
	end
	isBankingOrPickingUp = false
	return true
end

-- ===================================================================== --
--                                  UI                                   --
-- ===================================================================== --
local Window = Library:CreateWindow({
	Title = "Moro Elite",
	Subtitle = "Stand Simulator · M1, Dodge & Passes",
	ToggleKey = Enum.KeyCode.RightShift,
})

Window:AddTabLabel("Main")
local CombatTab = Window:CreateTab({ Name = "Combat & Dodge", Icon = "swords" })
local FarmTab = Window:CreateTab({ Name = "AFK & Training", Icon = "flame" })
local OresTab = Window:CreateTab({ Name = "Ores & Forge", Icon = "gem" })
Window:AddTabLabel("Pets & Extras")
local PetsTab = Window:CreateTab({ Name = "Pets & Potions", Icon = "egg" })
local ExploitsTab = Window:CreateTab({ Name = "Passes & Misc", Icon = "shield" })

-- Tab 1: Combat & Dodge
do
local CombatLeft = CombatTab:Column("left")
local CombatRight = CombatTab:Column("right")

local AttackSec = CombatLeft:CreateSection({ Name = "Auto Attack (M1 & Skills)", Icon = "swords", Collapsible = true })

AttackSec:AddToggle({
	Name = "Auto M1 Attack",
	Description = "Автоматически бьёт ближайших врагов базовой атакой стенда",
	Default = false,
	Callback = function(state)
		autoM1Enabled = state
	end,
})

AttackSec:AddToggle({
	Name = "Auto Use Skills (1-4)",
	Description = "Автоматически прожимает способности стенда 1–4 строго по их реальному КД и CastLock",
	Default = false,
	Callback = function(state)
		autoSkillsEnabled = state
	end,
})

AttackSec:AddMultiDropdown({
	Name = "Skills to Use",
	Options = { "Skill 1", "Skill 2", "Skill 3", "Skill 4" },
	Default = { "Skill 1", "Skill 2", "Skill 3", "Skill 4" },
	Max = 4,
	Callback = function(selectedList)
		selectedSkillSlots[1] = false
		selectedSkillSlots[2] = false
		selectedSkillSlots[3] = false
		selectedSkillSlots[4] = false
		for _, item in ipairs(selectedList) do
			if item == "Skill 1" then
				selectedSkillSlots[1] = true
			elseif item == "Skill 2" then
				selectedSkillSlots[2] = true
			elseif item == "Skill 3" then
				selectedSkillSlots[3] = true
			elseif item == "Skill 4" then
				selectedSkillSlots[4] = true
			end
		end
	end,
})

AttackSec:AddDropdown({
	Name = "Skills Mode",
	Options = { "Remote", "Input (UI / Mobile Safe)" },
	Default = "Remote",
	Callback = function(val)
		skillsMode = val
	end,
})

AttackSec:AddMultiDropdown({
	Name = "Attack Targets",
	Options = { "Regular Mobs", "Bosses" },
	Default = { "Regular Mobs", "Bosses" },
	Max = 2,
	Callback = function(selectedList)
		table.clear(attackTargets)
		for _, t in ipairs(selectedList) do
			attackTargets[t] = true
		end
	end,
})

AttackSec:AddToggle({
	Name = "Ignore Bosses",
	Description = "Игнорирует боссов при авто-атаке и ТП к врагам",
	Default = false,
	Callback = function(state)
		ignoreBosses = state
	end,
})

AttackSec:AddSlider({
	Name = "Attack Speed",
	Min = 1,
	Max = 10,
	Default = 7,
	Suffix = " lvl",
	Callback = function(val)
		attackSpeedLevel = math.clamp(math.round(tonumber(val) or 7), 1, 10)
	end,
})

AttackSec:AddToggle({
	Name = "Auto TP to Nearest Enemy",
	Description = "Подлетает к ближайшему врагу на дистанцию удара",
	Default = false,
	Callback = function(state)
		autoTPToEnemy = state
	end,
})

AttackSec:AddToggle({
	Name = "Multi-Target Attack",
	Description = "Бьёт до 5 врагов в радиусе атаки за один цикл вместо одной цели",
	Default = false,
	Callback = function(state)
		multiTargetAttack = state
	end,
})

local DodgeSec = CombatRight:CreateSection({ Name = "Auto Dodge", Icon = "shield", Collapsible = true })

DodgeSec:AddToggle({
	Name = "Auto Dodge Telegraphs",
	Description = "Уклоняется от красных зон боссов (EnemyTelegraph)",
	Default = false,
	Callback = function(state)
		autoDodge = state
		if not state then
			table.clear(activeHazards)
			preDodgeCF = nil
		end
	end,
})

DodgeSec:AddToggle({
	Name = "Auto Dodge Melee (Keep-Away)",
	Description = "Держит дистанцию от врагов в ближнем бою",
	Default = false,
	Callback = function(state)
		autoDodgeMelee = state
	end,
})

DodgeSec:AddToggle({
	Name = "Full Godmode (No Hit & No Stun)",
	Description = "Блокирует весь урон и станы врагов/боссов (EnemyClaim + EnemyHurtMe)",
	Default = false,
	Callback = function(state)
		blockMeleeHits = state
	end,
})

DodgeSec:AddToggle({
	Name = "Return After Dodge",
	Default = true,
	Callback = function(state)
		returnAfterDodge = state
	end,
})

DodgeSec:AddSlider({
	Name = "Dodge Safe Margin",
	Min = 2,
	Max = 20,
	Default = 5,
	Suffix = " studs",
	Callback = function(val)
		dodgeMargin = tonumber(val) or 5
	end,
})
end

-- Tab 2: AFK & Training (SubTabs)
local FarmAfkSub = FarmTab:SubTab({ Name = "AFK & Training", Icon = "cpu" })
local FarmProgSub = FarmTab:SubTab({ Name = "Upgrades & Quests", Icon = "trending-up" })
local FarmLeft = FarmAfkSub:Column("left")
local FarmRight = FarmAfkSub:Column("right")
local FarmProgLeft = FarmProgSub:Column("left")
local FarmProgRight = FarmProgSub:Column("right")

-- Tab 3: Ores & Forge (SubTabs)
local OresMainSub = OresTab:SubTab({ Name = "Ores & Selling", Icon = "gem" })
local OresForgeSub = OresTab:SubTab({ Name = "Forge & Gear", Icon = "hammer" })
local OresLeft = OresMainSub:Column("left")
local OresSellRight = OresMainSub:Column("right")
local OresRight = OresForgeSub:Column("left")
local ArmorRight = OresForgeSub:Column("right")

-- Tab 4: Pets & Potions
local PetsLeft = PetsTab:Column("left")
local PetsRight = PetsTab:Column("right")

do
local AFKSec = FarmLeft:CreateSection({ Name = "AFK Farm Mode", Icon = "cpu", Collapsible = true })

local blackScreenGui: ScreenGui? = nil
local function setBlackScreen(enabled: boolean)
	if enabled then
		if not blackScreenGui or not blackScreenGui.Parent then
			local gui = Instance.new("ScreenGui")
			gui.Name = "ME_BlackScreen"
			gui.ResetOnSpawn = false
			gui.IgnoreGuiInset = true
			gui.DisplayOrder = 100000
			local frame = Instance.new("Frame")
			frame.Size = UDim2.fromScale(1, 1)
			frame.BackgroundColor3 = Color3.new(0, 0, 0)
			frame.BorderSizePixel = 0
			frame.Parent = gui
			local parentGui = (Window and Window.Gui and Window.Gui.Parent) or (type(gethui) == "function" and gethui()) or game:GetService("CoreGui") or LocalPlayer:FindFirstChild("PlayerGui")
			gui.Parent = parentGui
			blackScreenGui = gui
		end
		if blackScreenGui then
			blackScreenGui.Enabled = true
		end
	elseif blackScreenGui then
		blackScreenGui.Enabled = false
	end
end

local afkPrevState: { [string]: boolean }? = nil
local function setAFKFarmState(state: boolean)
	afkFarmEnabled = state
	if state then
		if not afkPrevState then
			afkPrevState = {
				autoM1Enabled = autoM1Enabled,
				autoSkillsEnabled = autoSkillsEnabled,
				autoTPToEnemy = autoTPToEnemy,
				autoPickupAll = autoPickupAll,
				autoBankOres = autoBankOres,
				autoRebirth = autoRebirth,
				autoTPBestTrain = autoTPBestTrain,
				blockMeleeHits = blockMeleeHits,
				ignoreBosses = ignoreBosses,
				autoDodge = autoDodge,
				isGhost = isGhost,
			}
		end
		ghostDepth = 8
		if not isGhost then
			enableGhost()
		end
		autoDodge = (afkMode == "Zone Farm (Mobs + Ores)" or afkMode == "Mobs + Bosses + Auto Rebirth")
		blockMeleeHits = true
		if afkDisable3D then
			setBlackScreen(true)
			pcall(function()
				RunService:Set3dRenderingEnabled(false)
			end)
		end
		if afkMode == "Zone Farm (Mobs + Ores)" or afkMode == "Mobs + Bosses + Auto Rebirth" then
			climbState.idx = 0
			climbState.lastRebirths = -1
			climbState.curTarget = nil
			climbState.bossBlockedUntil = 0
			climbState.nextAdvanceAt = 0
			climbState.probeArea = nil
			climbState.probeUntil = 0
			local h = getHRP()
			climbState.homeWorld = if h and TeleportConfig and TeleportConfig.WorldAt then (tonumber(TeleportConfig.WorldAt(h.Position)) or 0) else 0
			ignoreBosses = if afkMode == "Mobs + Bosses + Auto Rebirth" then false else afkIgnoreBosses
			autoM1Enabled = true
			autoSkillsEnabled = true
			autoTPToEnemy = true
			autoPickupAll = true
			autoBankOres = true
			if afkMode == "Mobs + Bosses + Auto Rebirth" then
				autoRebirth = true
				autoTPBestTrain = false
			end
		else
			autoRebirth = true
			autoTPBestTrain = true
			tpToBestTrainingStation()
		end
	else
		local prev = afkPrevState
		afkPrevState = nil
		if prev then
			autoM1Enabled = prev.autoM1Enabled
			autoSkillsEnabled = prev.autoSkillsEnabled
			autoTPToEnemy = prev.autoTPToEnemy
			autoPickupAll = prev.autoPickupAll
			autoBankOres = prev.autoBankOres
			autoRebirth = prev.autoRebirth
			autoTPBestTrain = prev.autoTPBestTrain
			blockMeleeHits = prev.blockMeleeHits
			ignoreBosses = prev.ignoreBosses
			autoDodge = prev.autoDodge
			if isGhost and not prev.isGhost then
				disableGhost()
			end
		else
			autoTPToEnemy = false
			autoPickupAll = false
			autoBankOres = false
			autoRebirth = false
			autoTPBestTrain = false
			blockMeleeHits = false
			ignoreBosses = false
			autoDodge = false
			if isGhost then
				disableGhost()
			end
		end
		setBlackScreen(false)
		pcall(function()
			RunService:Set3dRenderingEnabled(true)
		end)
	end
end

AFKSec:AddToggle({
	Name = "AFK Farm Mode",
	Description = "Подземный Ghost (8 стадов) + Godmode, приоритетный ТП к руде и полный автофарм",
	Default = false,
	Callback = function(state)
		setAFKFarmState(state)
	end,
})

AFKSec:AddToggle({
	Name = "Candy Cane Farm (1-Click)",
	Description = "Фарм леденцов одной кнопкой: последняя открытая локация, приоритет на эльфов, Ghost + Godmode",
	Default = false,
	Callback = function(state)
		if state then
			afkMode = "Zone Farm (Mobs + Ores)"
			afkZoneName = "Auto: Winter Hunt Zone"
			afkIgnoreBosses = true
			setAFKFarmState(true)
		else
			setAFKFarmState(false)
		end
	end,
})

AFKSec:AddDropdown({
	Name = "AFK Mode",
	Options = { "Zone Farm (Mobs + Ores)", "Mobs + Bosses + Auto Rebirth", "Training + Auto Rebirth" },
	Default = "Zone Farm (Mobs + Ores)",
	Callback = function(val)
		afkMode = val
		if afkFarmEnabled then
			setAFKFarmState(true)
		end
	end,
})

local afkZoneOptions: { string } = { "Auto: Last Unlocked", "Auto: Second-to-Last Unlocked", "Auto: Climb (1st -> Last)", "Auto: Winter Hunt Zone" }
for _, zName in ipairs(ZoneList) do
	table.insert(afkZoneOptions, zName)
end

AFKSec:AddDropdown({
	Name = "AFK Target Zone",
	Options = afkZoneOptions,
	Default = afkZoneName,
	Callback = function(val)
		afkZoneName = val
	end,
})

AFKSec:AddToggle({
	Name = "AFK Ignore Bosses",
	Description = "Игнорировать боссов (бить только обычных мобов)",
	Default = true,
	Callback = function(state)
		afkIgnoreBosses = state
		if afkFarmEnabled and afkMode == "Zone Farm (Mobs + Ores)" then
			ignoreBosses = state
		end
	end,
})

AFKSec:AddToggle({
	Name = "Disable 3D Render",
	Description = "Отключает 3D рендер и ставит чёрный экран (меню остаётся поверх)",
	Default = false,
	Callback = function(state)
		afkDisable3D = state
		setBlackScreen(state)
		pcall(function()
			RunService:Set3dRenderingEnabled(not state)
		end)
	end,
})

AFKSec:AddToggle({
	Name = "Anti-Idle Rejoin Bypass",
	Description = "Блокирует 900с авто-реконнект на спавн без имитации клавиш (ПК + телефон)",
	Default = true,
	Callback = function(state)
		antiIdleBypass = state
	end,
})
end

do
local TrainSec = FarmRight:CreateSection({ Name = "Training & Rebirth", Icon = "flame", Collapsible = true })

TrainSec:AddToggle({
	Name = "Auto TP Best Training Bag",
	Description = "Автоматически ставит на лучшую открытую грушу",
	Default = false,
	Callback = function(state)
		autoTPBestTrain = state
		if state then
			tpToBestTrainingStation()
		end
	end,
})

TrainSec:AddButton({
	Name = "TP to Best Training Bag Now",
	Callback = function()
		if tpToBestTrainingStation() then
			Window:Notify({ Title = "Training", Text = "Телепорт на лучшую грушу выполнен", Type = "success" })
		else
			Window:Notify({ Title = "Training", Text = "Не удалось найти грушу", Type = "warning" })
		end
	end,
})

TrainSec:AddToggle({
	Name = "Auto Rebirth",
	Default = false,
	Callback = function(state)
		autoRebirth = state
	end,
})

TrainSec:AddToggle({
	Name = "Auto Gear (Train / Forge)",
	Description = "В тренажёрке: макс. Power чар + броня на Power; в кузне: макс. Luck чар + броня на Luck; при выходе возвращает прежние",
	Default = false,
	Callback = function(state)
		autoBestGearEnabled = state
		if not state and activeGearZone ~= nil and restorePreviousGear then
			task.spawn(restorePreviousGear)
		end
	end,
})
end

do
local OresSec = OresLeft:CreateSection({ Name = "Ores, Pickup & Bank", Icon = "gem", Collapsible = true })

OresSec:AddToggle({
	Name = "Auto Pickup Nearby Ores",
	Description = "Автоматически подбирает руду рядом с персонажем",
	Default = false,
	Callback = function(state)
		autoPickupNearby = state
	end,
})

OresSec:AddToggle({
	Name = "Auto Pickup Needed Ores (TP)",
	Description = "Периодически тепается к руде выбранных редкостей, собирает и возвращает назад",
	Default = false,
	Callback = function(state)
		autoPickupAll = state
	end,
})

local pickupRarityOpts = (EconomyConfig and EconomyConfig.RARITIES) or (ForgeConfig and ForgeConfig.RARITIES) or { "Common", "Rare", "Epic", "Legendary", "Mythic", "Secret", "Cosmic", "Divine", "Ancient", "Ethereal", "Transcendent", "Eternal", "Celestial", "Infinite", "Supreme", "Absolute" }

OresSec:AddMultiDropdown({
	Name = "Pickup Rarity Whitelist",
	Options = pickupRarityOpts,
	Max = #pickupRarityOpts,
	Callback = function(selectedList)
		table.clear(selectedPickupRarities)
		for _, r in ipairs(selectedList) do
			selectedPickupRarities[r] = true
		end
	end,
})

OresSec:AddToggle({
	Name = "Hide Non-Target Ores",
	Description = "Скрывает модели, подсветку и надписи руд, которые не подходят под Pickup Rarity Whitelist",
	Default = false,
	Callback = function(state)
		LocalPlayer:SetAttribute("MoroHideNonTargetOres", state)
	end,
})

OresSec:AddButton({
	Name = "TP & Collect Needed Ores Now",
	Callback = function()
		task.spawn(function()
			local n = pickupOres(false)
			Window:Notify({ Title = "Ores", Text = "Собрано руды: " .. tostring(n), Type = "info" })
		end)
	end,
})

OresSec:AddToggle({
	Name = "Auto Bank Carried Ores",
	Description = "Автоматически относит руду на базу, когда руки заполнены",
	Default = false,
	Callback = function(state)
		autoBankOres = state
	end,
})

OresSec:AddButton({
	Name = "Empty Backpack (TP Spawn & Back)",
	Description = "Тепает на спавн, сдаёт руду из рюкзака и сразу возвращает назад",
	Callback = function()
		task.spawn(function()
			bankCarriedOres(true)
		end)
	end,
})

OresSec:AddToggle({
	Name = "Auto Open Boss Chests",
	Default = false,
	Callback = function(state)
		autoOpenBossChests = state
	end,
})
end

do
local SellOresSec = OresSellRight:CreateSection({ Name = "Sell Ores", Icon = "coins", Collapsible = true })

SellOresSec:AddToggle({
	Name = "Auto Sell Selected Rarities",
	Description = "Автоматически продаёт руду выбранных редкостей из ForgeShards",
	Default = false,
	Callback = function(state)
		autoSellOres = state
	end,
})

local sellRarityOpts = (EconomyConfig and EconomyConfig.RARITIES) or (ForgeConfig and ForgeConfig.RARITIES) or { "Common", "Rare", "Epic", "Legendary", "Mythic", "Secret", "Cosmic", "Divine", "Ancient", "Ethereal", "Transcendent", "Eternal", "Celestial", "Infinite", "Supreme", "Absolute" }

SellOresSec:AddMultiDropdown({
	Name = "Rarities to Sell",
	Options = sellRarityOpts,
	Max = #sellRarityOpts,
	Callback = function(selectedList)
		table.clear(selectedSellRarities)
		for _, r in ipairs(selectedList) do
			selectedSellRarities[r] = true
		end
	end,
})

SellOresSec:AddButton({
	Name = "Sell Selected Rarities Now",
	Callback = function()
		task.spawn(function()
			if sellSelectedRarityOres() then
				Window:Notify({ Title = "Auto Sell", Text = "Выбранные редкости проданы", Type = "success" })
			else
				Window:Notify({ Title = "Auto Sell", Text = "Нет подходящей руды для продажи", Type = "info" })
			end
		end)
	end,
})

SellOresSec:AddButton({
	Name = "Sell All Ores Now",
	Callback = function()
		if Remotes:FindFirstChild("SellAll") then
			task.spawn(function()
				pcall(function()
					Remotes.SellAll:InvokeServer()
				end)
			end)
		end
	end,
})
end

local ForgeSec = OresRight:CreateSection({ Name = "Forge & Arrows", Icon = "sparkles", Collapsible = true })

ForgeSec:AddToggle({
	Name = "Auto Craft Arrows (Forge)",
	Description = "Автоматически крафтит стрелы из руды в кузнице",
	Default = false,
	Callback = function(state)
		autoCraftArrow = state
	end,
})

local function applyForgeSkip()
	if not autoForgeSkip then
		return
	end
	if LocalPlayer:GetAttribute("ForgeSkip") ~= true then
		LocalPlayer:SetAttribute("ForgeSkip", true)
	end
	local pg = LocalPlayer:FindFirstChild("PlayerGui")
	if not pg then
		return
	end
	local cutSkip = pg:FindFirstChild("CutsceneSkip")
	if cutSkip and cutSkip:IsA("ScreenGui") and cutSkip.Enabled then
		local btn = cutSkip:FindFirstChild("Button", true)
		if btn and btn:IsA("GuiButton") and type(firesignal) == "function" then
			pcall(firesignal, btn.Activated)
		end
	end
	local stud = pg:FindFirstChild("StudUI")
	local forgePanel = stud and stud:FindFirstChild("Forge", true)
	local corner = forgePanel and forgePanel:FindFirstChild("Corner", true)
	local skipBtn = corner and corner:FindFirstChild("Skip")
	if skipBtn and skipBtn:IsA("GuiButton") then
		local lbl = skipBtn:FindFirstChild("Label", true)
		if lbl and lbl:IsA("TextLabel") and lbl.Text:find("OFF") and type(firesignal) == "function" then
			pcall(firesignal, skipBtn.Activated)
		end
	end
end

ForgeSec:AddToggle({
	Name = "Auto Skip Cutscenes (Forge + Arrow)",
	Description = "Автоматически включает Skip в кузне и мгновенно скипает катсцены кузни и стрелы",
	Default = false,
	Callback = function(state)
		autoForgeSkip = state
		if CutsceneSkip and cutsceneOrigs.skipShow then
			CutsceneSkip.Show = if state
				then function(onSkip, ...)
					if autoForgeSkip and running and type(onSkip) == "function" then
						task.defer(onSkip)
						return
					end
					return cutsceneOrigs.skipShow(onSkip, ...)
				end
				else cutsceneOrigs.skipShow
		end
		if cutsceneOrigs.arrowMod and cutsceneOrigs.arrowPlay then
			cutsceneOrigs.arrowMod.Play = if state
				then function(standId, onDone, ...)
					if autoForgeSkip and running then
						if type(onDone) == "function" then
							task.defer(onDone)
						end
						return
					end
					return cutsceneOrigs.arrowPlay(standId, onDone, ...)
				end
				else cutsceneOrigs.arrowPlay
		end
		if cutsceneOrigs.awakeningMod and cutsceneOrigs.awakeningPlay then
			cutsceneOrigs.awakeningMod.Play = if state
				then function(a1, a2, ...)
					if autoForgeSkip and running then
						if type(a2) == "function" then
							task.defer(a2)
						elseif type(a1) == "function" then
							task.defer(a1)
						end
						return
					end
					return cutsceneOrigs.awakeningPlay(a1, a2, ...)
				end
				else cutsceneOrigs.awakeningPlay
		end
		if state then
			applyForgeSkip()
		end
	end,
})

ForgeSec:AddDropdown({
	Name = "Forge Mode",
	Options = {
		"Cheapest First (4 Ores)",
		"Cheapest Max (10 Ores)",
		"Best First (4 Ores)",
		"Best Max (10 Ores)",
	},
	Default = "Cheapest First (4 Ores)",
	Callback = function(val)
		forgeMode = val
	end,
})

ForgeSec:AddButton({
	Name = "Craft Arrow Now",
	Callback = function()
		task.spawn(function()
			local ok, res = craftArrowOnce()
			if ok and type(res) == "table" and res.ok then
				Window:Notify({ Title = "Forge", Text = "Скрафчена стрела: " .. tostring(res.rarity), Type = "success" })
			else
				Window:Notify({ Title = "Forge", Text = "Не хватает руды (нужно мин. 4)", Type = "warning" })
			end
		end)
	end,
})

ForgeSec:AddToggle({
	Name = "Auto Use Arrows",
	Default = false,
	Callback = function(state)
		autoUseArrow = state
	end,
})

ForgeSec:AddDropdown({
	Name = "Arrow Rarity",
	Options = { "All", "Common", "Rare", "Epic", "Legendary", "Mythic", "Ancient", "Transcendent" },
	Default = "Common",
	Callback = function(val)
		useArrowRarity = val
	end,
})

ForgeSec:AddButton({
	Name = "Use Arrow Now",
	Callback = function()
		task.spawn(function()
			useArrowOnce(useArrowRarity)
		end)
	end,
})

local function selectSameRarityOresForArmor(bestFirst: boolean): { [string]: number }?
	local data = PlayerState and PlayerState.Data
	if not data or type(data.ForgeShards) ~= "table" then
		return nil
	end
	local needOres = (ArmorConfig and tonumber(ArmorConfig.SELL_ORES)) or 4
	if needOres < 4 then
		needOres = 4
	end
	local rarityList = (EconomyConfig and EconomyConfig.RARITIES) or (ForgeConfig and ForgeConfig.RARITIES) or { "Common", "Rare", "Epic", "Legendary", "Mythic", "Secret", "Cosmic", "Divine", "Ancient", "Ethereal", "Transcendent", "Eternal" }
	local oresCfg = (EconomyConfig and EconomyConfig.ORES) or (OreDropConfig and OreDropConfig.ORES) or {}
	local byRarity: { [string]: { rIdx: number, total: number, ores: { { name: string, count: number, val: number } } } } = {}
	for oreName, cnt in pairs(data.ForgeShards) do
		local n = math.floor(tonumber(cnt) or 0)
		if n > 0 then
			local info = oresCfg[oreName]
			local rarity = (info and info.rarity) or "Common"
			local rIdx = table.find(rarityList, rarity) or 1
			local val = (info and tonumber(info.sellValue)) or rIdx
			if not byRarity[rarity] then
				byRarity[rarity] = { rIdx = rIdx, total = 0, ores = {} }
			end
			byRarity[rarity].total += n
			table.insert(byRarity[rarity].ores, { name = oreName, count = n, val = val })
		end
	end
	local valid: { any } = {}
	for _, grp in pairs(byRarity) do
		if grp.total >= needOres then
			table.insert(valid, grp)
		end
	end
	if #valid == 0 then
		return nil
	end
	table.sort(valid, function(a, b)
		if bestFirst then
			return a.rIdx > b.rIdx
		end
		return a.rIdx < b.rIdx
	end)
	local chosen = valid[1]
	table.sort(chosen.ores, function(a, b)
		if bestFirst then
			return a.val > b.val
		end
		return a.val < b.val
	end)
	local selection: { [string]: number } = {}
	local picked = 0
	for _, entry in ipairs(chosen.ores) do
		if picked >= needOres then
			break
		end
		local take = math.min(entry.count, needOres - picked)
		if take > 0 then
			selection[entry.name] = take
			picked += take
		end
	end
	return if picked >= needOres then selection else nil
end

local function forgeArmorOnce(slotOverride: string?): (boolean, any)
	local forgeArmorRemote = Remotes:FindFirstChild("ForgeArmor")
	if not forgeArmorRemote then
		return false, "no_remote"
	end
	local bestFirst = armorForgeMode:find("Best") ~= nil
	local slotsToForge = if slotOverride then { slotOverride } elseif armorForgeSlot == "Both" then { "Coat", "Ring" } else { armorForgeSlot }
	local lastOk, lastRes = false, "not_enough"
	for _, slot in ipairs(slotsToForge) do
		local sel = selectSameRarityOresForArmor(bestFirst)
		if not sel then
			break
		end
		local ok, res = pcall(function()
			return forgeArmorRemote:InvokeServer(sel, slot, autoForgeSkip)
		end)
		lastOk, lastRes = ok, res
		task.wait(0.45)
	end
	return lastOk, lastRes
end

local function getArmorScore(item: any): number
	if type(item) ~= "table" then
		return 0
	end
	local tierMap = (ArmorConfig and ArmorConfig.TIER) or {}
	local rScore = (item.R and tonumber(tierMap[item.R])) or 1
	local vScore = tonumber(item.V) or 0
	local lScore = tonumber(item.L) or 1
	return rScore * 100000 + vScore * 1000 + lScore
end

local function equipBestArmorOnce()
	local wearRemote = Remotes:FindFirstChild("WearArmor")
	local armorData = PlayerState and PlayerState.Data and PlayerState.Data.Armor
	if not wearRemote or type(armorData) ~= "table" or type(armorData.Items) ~= "table" then
		return
	end
	local worn = if type(armorData.Worn) == "table" then armorData.Worn else {}
	for _, slot in ipairs({ "Coat", "Ring" }) do
		local bestId: string? = nil
		local bestScore = -1
		for id, item in pairs(armorData.Items) do
			if type(item) == "table" and item.S == slot then
				local sc = getArmorScore(item)
				if sc > bestScore then
					bestScore = sc
					bestId = id
				end
			end
		end
		if bestId and worn[slot] ~= bestId then
			pcall(function()
				wearRemote:InvokeServer(bestId)
			end)
		end
	end
end

local function sellWeakArmorOnce()
	local sellRemote = Remotes:FindFirstChild("SellArmor")
	local armorData = PlayerState and PlayerState.Data and PlayerState.Data.Armor
	if not sellRemote or type(armorData) ~= "table" or type(armorData.Items) ~= "table" then
		return
	end
	local worn = if type(armorData.Worn) == "table" then armorData.Worn else {}
	local wornScores: { [string]: number } = {}
	for _, slot in ipairs({ "Coat", "Ring" }) do
		local wId = worn[slot]
		if wId and armorData.Items[wId] then
			wornScores[slot] = getArmorScore(armorData.Items[wId])
		end
	end
	local toSell: { string } = {}
	for id, item in pairs(armorData.Items) do
		if type(item) == "table" and item.S then
			local wId = worn[item.S]
			if id ~= wId then
				local wScore = wornScores[item.S] or 0
				if wId and getArmorScore(item) <= wScore then
					table.insert(toSell, id)
				end
			end
		end
	end
	if #toSell > 0 then
		pcall(function()
			sellRemote:InvokeServer(toSell)
		end)
	end
end

do
local ArmorSec = ArmorRight:CreateSection({ Name = "Armor (Forge, Equip & Sell)", Icon = "shield", Collapsible = true })

ArmorSec:AddToggle({
	Name = "Auto Forge Armor",
	Description = "Автоматически крафтит Coat / Ring из руды одинаковой редкости",
	Default = false,
	Callback = function(state)
		autoForgeArmor = state
	end,
})

ArmorSec:AddDropdown({
	Name = "Armor Slot",
	Options = { "Coat", "Ring", "Both" },
	Default = "Coat",
	Callback = function(val)
		armorForgeSlot = val
	end,
})

ArmorSec:AddDropdown({
	Name = "Armor Forge Mode",
	Options = { "Cheapest Same Rarity", "Best Same Rarity" },
	Default = "Cheapest Same Rarity",
	Callback = function(val)
		armorForgeMode = val
	end,
})

ArmorSec:AddButton({
	Name = "Forge Armor Now",
	Callback = function()
		task.spawn(function()
			forgeArmorOnce(nil)
		end)
	end,
})

ArmorSec:AddToggle({
	Name = "Auto Equip Best Armor",
	Description = "Автоматически надевает лучшие Coat и Ring",
	Default = false,
	Callback = function(state)
		autoEquipBestArmor = state
		if state then
			task.spawn(equipBestArmorOnce)
		end
	end,
})

ArmorSec:AddToggle({
	Name = "Auto Sell Weak Armor",
	Description = "Продаёт не надетую броню слабее текущей",
	Default = false,
	Callback = function(state)
		autoSellWeakArmor = state
	end,
})
end

do
local RewardsSec = FarmProgRight:CreateSection({ Name = "Quests, Daily & Stands", Icon = "gift", Collapsible = true })

RewardsSec:AddToggle({
	Name = "Auto Claim Quests",
	Description = "Автоматически забирает выполненные квесты",
	Default = false,
	Callback = function(state)
		autoClaimQuests = state
	end,
})

RewardsSec:AddToggle({
	Name = "Auto Claim Daily",
	Default = false,
	Callback = function(state)
		autoClaimDaily = state
	end,
})

RewardsSec:AddToggle({
	Name = "Auto Collect Offline Power",
	Default = false,
	Callback = function(state)
		autoCollectOffline = state
	end,
})

RewardsSec:AddToggle({
	Name = "Auto Equip Best",
	Default = false,
	Callback = function(state)
		autoEquipBest = state
	end,
})

RewardsSec:AddToggle({
	Name = "Auto Fuse All",
	Default = false,
	Callback = function(state)
		autoFuseAll = state
	end,
})
end

do
local UpgradesSec = FarmProgLeft:CreateSection({ Name = "Upgrades & Progression", Icon = "trending-up", Collapsible = true })

UpgradesSec:AddToggle({
	Name = "Auto Buy Ore Upgrades",
	Description = "Автоматически качает Carry, Cash, Luck, Health",
	Default = false,
	Callback = function(state)
		autoBuyOreUpgrades = state
	end,
})

UpgradesSec:AddToggle({
	Name = "Auto Buy Upgrade Tree",
	Description = "Автоматически открывает узлы дерева улучшений",
	Default = false,
	Callback = function(state)
		autoBuyTree = state
	end,
})

UpgradesSec:AddToggle({
	Name = "Auto Level Up Stand",
	Default = false,
	Callback = function(state)
		autoLevelStand = state
	end,
})

UpgradesSec:AddToggle({
	Name = "Auto Claim Index",
	Default = false,
	Callback = function(state)
		autoClaimIndex = state
	end,
})
end

local EggList: { string } = {}
local EggByName: { [string]: any } = {}
if PetConfig and type(PetConfig.EGGS) == "table" then
	local sorted = table.clone(PetConfig.EGGS)
	table.sort(sorted, function(a, b)
		return (tonumber(a.order) or 999) < (tonumber(b.order) or 999)
	end)
	for _, e in ipairs(sorted) do
		if type(e) == "table" and e.name and e.id then
			table.insert(EggList, e.name)
			EggByName[e.name] = e
		end
	end
end
if #EggList == 0 then
	table.insert(EggList, "Starter Egg")
end
selectedEggName = EggList[1]

local function hatchEggOnce(): (boolean, any)
	local petsRemote = Remotes:FindFirstChild("Pets")
	local eggCfg = EggByName[selectedEggName]
	if not petsRemote or not eggCfg then
		return false, "no_egg"
	end
	local payload = { Egg = eggCfg.id, Count = hatchCount }
	local ok, res = pcall(function()
		return petsRemote:InvokeServer("Hatch", payload)
	end)
	if ok and type(res) == "table" and res.Ok == false and type(res.Reason) == "string" then
		local rLow = res.Reason:lower()
		local hatchPos: Vector3? = if typeof(eggCfg.anchor) == "Vector3" then eggCfg.anchor else nil
		local pwLocal = workspace:FindFirstChild("PetWorldLocal")
		local pw = workspace:FindFirstChild("PetWorld")
		local stand = (pwLocal and pwLocal:FindFirstChild("EggStand_" .. tostring(eggCfg.id)))
			or (pw and pw:FindFirstChild("EggArea_" .. tostring(eggCfg.id)))
		if stand then
			local petEgg = stand:FindFirstChild("PetEgg_" .. tostring(eggCfg.id)) or stand
			local pos = if petEgg:IsA("BasePart") then petEgg.Position elseif petEgg:IsA("Model") then petEgg:GetPivot().Position else nil
			if pos and pos.Y > -20 then
				hatchPos = pos
			end
		end
		if (rLow:find("walk") or rLow:find("far") or rLow:find("close") or rLow:find("range") or rLow:find("near")) and hatchPos then
			local hrp = getHRP()
			if hrp then
				isBankingOrPickingUp = true
				local savedCF = hrp.CFrame
				hrp.CFrame = CFrame.new(hatchPos + Vector3.new(4, 3, 0))
				hrp.AssemblyLinearVelocity = Vector3.zero
				task.wait(0.15)
				ok, res = pcall(function()
					return petsRemote:InvokeServer("Hatch", payload)
				end)
				if hrp.Parent and not autoHatchEgg then
					hrp.CFrame = savedCF
					hrp.AssemblyLinearVelocity = Vector3.zero
				end
				isBankingOrPickingUp = false
			end
		end
	end
	return ok, res
end

local EggsSec = PetsLeft:CreateSection({ Name = "Eggs & Pets", Icon = "egg", Collapsible = true })

EggsSec:AddToggle({
	Name = "Auto Hatch Egg",
	Description = "Автоматически открывает выбранное яйцо",
	Default = false,
	Callback = function(state)
		autoHatchEgg = state
	end,
})

EggsSec:AddDropdown({
	Name = "Select Egg",
	Options = EggList,
	Default = selectedEggName,
	Callback = function(val)
		selectedEggName = val
	end,
})

EggsSec:AddDropdown({
	Name = "Hatch Amount",
	Options = { "1", "3" },
	Default = "1",
	Callback = function(val)
		hatchCount = tonumber(val) or 1
	end,
})

EggsSec:AddButton({
	Name = "Hatch Egg Now",
	Callback = function()
		task.spawn(function()
			local ok, res = hatchEggOnce()
			if ok and type(res) == "table" and res.Ok == false then
				Window:Notify({ Title = "Eggs", Text = tostring(res.Reason or "Ошибка"), Type = "warning" })
			end
		end)
	end,
})

EggsSec:AddToggle({
	Name = "Auto Equip Best Pets",
	Description = "Автоматически надевает лучших питомцев через Remotes.Pets('EquipBest')",
	Default = false,
	Callback = function(state)
		autoEquipBestPets = state
		if state and Remotes:FindFirstChild("Pets") then
			task.spawn(function()
				pcall(function()
					Remotes.Pets:InvokeServer("EquipBest")
				end)
			end)
		end
	end,
})

EggsSec:AddButton({
	Name = "Equip Best Pets Now",
	Callback = function()
		if Remotes:FindFirstChild("Pets") then
			task.spawn(function()
				pcall(function()
					Remotes.Pets:InvokeServer("EquipBest")
				end)
			end)
		end
	end,
})

local function goldenAllPetsOnce()
	local petsRemote = Remotes:FindFirstChild("Pets")
	local owned = PlayerState and PlayerState.Data and PlayerState.Data.Pets and PlayerState.Data.Pets.Owned
	if not petsRemote or type(owned) ~= "table" then
		return
	end
	local needs = (PetConfig and tonumber(PetConfig.GOLDEN_NEEDS)) or 5
	for uid, info in pairs(owned) do
		if type(uid) == "string" and not uid:find("@") and type(info) == "table" then
			local copies = tonumber(info.Copies) or 0
			if copies >= (needs - 1) then
				pcall(function()
					petsRemote:InvokeServer("Golden", { Pet = uid })
				end)
			end
		end
	end
end

EggsSec:AddToggle({
	Name = "Auto Golden Pets",
	Description = "Автоматически превращает питомцев в Golden при накоплении копий (5/5)",
	Default = false,
	Callback = function(state)
		autoGoldenPets = state
		if state then
			task.spawn(goldenAllPetsOnce)
		end
	end,
})

EggsSec:AddButton({
	Name = "Make Golden Now",
	Callback = function()
		task.spawn(goldenAllPetsOnce)
	end,
})

local function buyPotionsOnce()
	local buyRemote = Remotes:FindFirstChild("BuyPotion")
	if not buyRemote or not PotionConfig then
		return
	end
	local data = PlayerState and PlayerState.Data
	local stockData = data and data.PotionStock
	local slot = if PotionConfig.Slot then PotionConfig.Slot(workspace:GetServerTimeNow()) else (stockData and stockData.Slot)
	local bought = if type(stockData) == "table" and stockData.Slot == slot and type(stockData.Bought) == "table" then stockData.Bought else {}
	local seed = workspace:GetAttribute((PotionConfig and PotionConfig.SEED_ATTRIBUTE) or "PotionSeed")
	if type(seed) ~= "number" then
		seed = 0
	end
	if not (slot and PotionConfig.StockFor) then
		return
	end
	local okStock, stock = pcall(PotionConfig.StockFor, seed, slot)
	if not okStock or type(stock) ~= "table" then
		return
	end
	for pType, tiersMap in pairs(stock) do
		if selectedPotionTypes[pType] == true and type(tiersMap) == "table" then
			for pTier, qty in pairs(tiersMap) do
				local maxQty = tonumber(qty) or 0
				if maxQty > 0 then
					local bagKey = pType .. "." .. pTier
					local curBought = tonumber(bought[bagKey]) or 0
					if curBought < maxQty then
						pcall(function()
							buyRemote:InvokeServer(pType, pTier)
						end)
					end
				end
			end
		end
	end
end

local function usePotionsOnce()
	local useRemote = Remotes:FindFirstChild("UsePotion")
	local data = PlayerState and PlayerState.Data
	if not useRemote or not data or type(data.PotionBag) ~= "table" then
		return
	end
	local active = if type(data.Potions) == "table" then data.Potions else {}
	local nowSrv = workspace:GetServerTimeNow()
	local tierOrder = { "Mega", "Large", "Medium", "Small" }
	for _, pType in ipairs({ "Luck", "Power", "Cash" }) do
		if selectedPotionTypes[pType] == true then
			local cur = active[pType]
			local isActive = type(cur) == "table" and (tonumber(cur.Ends) or 0) > nowSrv
			if not isActive then
				for _, tier in ipairs(tierOrder) do
					local bagKey = pType .. "." .. tier
					if (tonumber(data.PotionBag[bagKey]) or 0) > 0 then
						pcall(function()
							useRemote:InvokeServer(pType, tier)
						end)
						break
					end
				end
			end
		end
	end
end

do
local PotionsSec = PetsRight:CreateSection({ Name = "Potions (Auto Buy & Use)", Icon = "flask-conical", Collapsible = true })

PotionsSec:AddToggle({
	Name = "Auto Buy Potions",
	Description = "Скупает выбранные зелья в магазине при обновлении стока",
	Default = false,
	Callback = function(state)
		autoBuyPotions = state
		if state then
			task.spawn(buyPotionsOnce)
		end
	end,
})

PotionsSec:AddToggle({
	Name = "Auto Use Potions",
	Description = "Автоматически использует лучшее зелье, когда эффект закончился",
	Default = false,
	Callback = function(state)
		autoUsePotions = state
		if state then
			task.spawn(usePotionsOnce)
		end
	end,
})

PotionsSec:AddMultiDropdown({
	Name = "Potion Types",
	Options = { "Luck", "Power", "Cash" },
	Default = { "Luck", "Power", "Cash" },
	Max = 3,
	Callback = function(selectedList)
		table.clear(selectedPotionTypes)
		for _, p in ipairs(selectedList) do
			selectedPotionTypes[p] = true
		end
	end,
})

PotionsSec:AddButton({
	Name = "Use Potions Now",
	Callback = function()
		task.spawn(usePotionsOnce)
	end,
})
end

local function getZoneUnder(pos: Vector3): string?
	local rayOrigin = pos + Vector3.new(0, 30, 0)
	if ZoneLocator and ZoneLocator.Under then
		local ok, z = pcall(ZoneLocator.Under, rayOrigin)
		if ok and type(z) == "string" then
			return z
		end
	end
	local worlds = workspace:FindFirstChild("Worlds")
	if not worlds then
		return nil
	end
	local areasFolders: { Instance } = {}
	for _, w in ipairs(worlds:GetChildren()) do
		local af = w:FindFirstChild("Areas")
		if af then
			table.insert(areasFolders, af)
		end
	end
	if #areasFolders == 0 then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = areasFolders
	params.RespectCanCollide = true
	local hit = workspace:Raycast(rayOrigin, Vector3.new(0, -100, 0), params)
	if not hit or not hit.Instance then
		return nil
	end
	local cur: Instance? = hit.Instance
	while cur and cur.Parent do
		if cur.Parent.Name == "Areas" and cur.Parent.Parent and cur.Parent.Parent.Parent == worlds then
			local areaId = cur:GetAttribute("AreaId")
			return if type(areaId) == "string" then areaId else nil
		end
		cur = cur.Parent
	end
	return nil
end

local function getAreaTeleportPos(areaKey: string): Vector3?
	local worlds = workspace:FindFirstChild("Worlds")
	if not worlds then
		return nil
	end
	for _, w in ipairs(worlds:GetChildren()) do
		local areas = w:FindFirstChild("Areas")
		if areas then
			for _, areaFolder in ipairs(areas:GetChildren()) do
				if areaFolder:GetAttribute("AreaId") == areaKey or areaFolder.Name:lower():find(areaKey:lower(), 1, true) then
					local marker = areaFolder:FindFirstChild("Arrival") or areaFolder:FindFirstChild("Spawn") or areaFolder:FindFirstChild("Center")
					if marker then
						return if marker:IsA("BasePart") then marker.Position else marker:GetPivot().Position
					end
					local bestGround: BasePart? = nil
					local bestGroundArea = 0
					local bestAny: BasePart? = nil
					local bestAnyArea = 0
					for _, d in ipairs(areaFolder:GetDescendants()) do
						if d:IsA("BasePart") and d.CanCollide and d.Size.X >= 12 and d.Size.Z >= 12 then
							local a = d.Size.X * d.Size.Z
							if d.Position.Y < 45 and a > bestGroundArea then
								bestGroundArea = a
								bestGround = d
							end
							if a > bestAnyArea then
								bestAnyArea = a
								bestAny = d
							end
						end
					end
					local chosen = bestGround or bestAny
					if chosen then
						return Vector3.new(chosen.Position.X, chosen.Position.Y + chosen.Size.Y * 0.5 + 3, chosen.Position.Z)
					end
				end
			end
		end
	end
	return nil
end

-- Tab 5: Passes & Misc (SubTabs)
do
local ExpMoveSub = ExploitsTab:SubTab({ Name = "Teleports & Ghost", Icon = "ghost" })
local ExpMiscSub = ExploitsTab:SubTab({ Name = "Passes & Traits", Icon = "crown" })
local ExpMoveLeft = ExpMoveSub:Column("left")
local ExpRight = ExpMoveSub:Column("right")
local ExpLeft = ExpMiscSub:Column("left")
local ExpTraitRight = ExpMiscSub:Column("right")

local PassSec = ExpLeft:CreateSection({ Name = "Gamepasses & Donations", Icon = "crown", Collapsible = true })

PassSec:AddToggle({
	Name = "Unlock All Passes (Client)",
	Description = "Разблокирует VIP, GoldenBag, DiamondBag, DoubleDamage/Luck/Sell, SellAnywhere, ForgeSkip и PetPasses",
	Default = false,
	Callback = function(state)
		unlockPassesActive = state
		applyClientPasses(state)
		Window:Notify({
			Title = "Passes",
			Text = if state then "Все пассы активированы на клиенте" else "Пассы сброшены",
			Type = if state then "success" else "info",
		})
	end,
})

PassSec:AddButton({
	Name = "Claim Group Gift",
	Callback = function()
		if Remotes:FindFirstChild("GroupGift") then
			task.spawn(function()
				pcall(function()
					Remotes.GroupGift:InvokeServer()
				end)
			end)
		end
	end,
})

local TraitOptions: { string } = { "Any" }
if TraitConfig and type(TraitConfig.TRAITS) == "table" then
	for _, t in ipairs(TraitConfig.TRAITS) do
		local tName = t.Name or t.name or t.Id or t.id
		if type(tName) == "string" then
			table.insert(TraitOptions, tName)
		end
	end
end

local TraitSec = ExpTraitRight:CreateSection({ Name = "Stand Traits (Auto Roll)", Icon = "sparkles", Collapsible = true })

TraitSec:AddToggle({
	Name = "Auto Roll Trait",
	Description = "Автоматически крутит чар стенда через TraitRoll до нужной редкости/чара",
	Default = false,
	Callback = function(state)
		autoRollTrait = state
	end,
})

TraitSec:AddDropdown({
	Name = "Stop At Tier",
	Options = { "Any", "Epic", "Legendary", "Mythic", "Secret" },
	Default = "Legendary",
	Callback = function(val)
		targetTraitTier = val
	end,
})

TraitSec:AddDropdown({
	Name = "Stop At Specific Trait",
	Options = TraitOptions,
	Default = "Any",
	Callback = function(val)
		targetTraitName = val
	end,
})

TraitSec:AddButton({
	Name = "Roll Trait Once",
	Callback = function()
		local r = Remotes:FindFirstChild("TraitRoll")
		if r then
			task.spawn(function()
				pcall(function()
					r:InvokeServer()
				end)
			end)
		end
	end,
})

local TeleportSec = ExpMoveLeft:CreateSection({ Name = "Zone Teleports", Icon = "map-pin", Collapsible = true })

TeleportSec:AddDropdown({
	Name = "Zone Teleport",
	Options = ZoneList,
	Default = selectedZoneName,
	Callback = function(val)
		selectedZoneName = val
	end,
})

TeleportSec:AddButton({
	Name = "Teleport to Selected Zone",
	Callback = function()
		local areaKey = ZoneByName[selectedZoneName]
		local hrp = getHRP()
		if areaKey and hrp then
			local pPos = getAreaTeleportPos(areaKey)
			if not pPos and TeleportConfig and TeleportConfig.Pad then
				local pad = TeleportConfig.Pad(areaKey)
				if pad then
					pPos = if pad:IsA("BasePart") then pad.Position else pad:GetPivot().Position
				end
			end
			if pPos then
				hrp.CFrame = CFrame.new(pPos + Vector3.new(0, 4, 0))
				hrp.AssemblyLinearVelocity = Vector3.zero
				return
			end
		end
		Window:Notify({ Title = "Teleport", Text = "Точка зоны не найдена", Type = "warning" })
	end,
})

TeleportSec:AddButton({
	Name = "TP to Spawn",
	Description = "Телепорт на спавн (BaseSpawn / World2Spawn)",
	Callback = function()
		local hrp = getHRP()
		if not hrp then
			return
		end
		local worldNum = if TeleportConfig and TeleportConfig.WorldAt then (tonumber(TeleportConfig.WorldAt(hrp.Position)) or 1) else (if hrp.Position.X > 1500 then 2 elseif hrp.Position.X < -4000 then 3 else 1)
	local baseCF = if worldNum >= 2 then LocalPlayer:GetAttribute("World" .. tostring(worldNum) .. "Spawn") else LocalPlayer:GetAttribute("BaseSpawn")
		if typeof(baseCF) ~= "CFrame" then
			baseCF = LocalPlayer:GetAttribute("BaseSpawn")
		end
		if typeof(baseCF) ~= "CFrame" then
			baseCF = CFrame.new(0, 5, 0)
		end
		hrp.CFrame = baseCF + Vector3.new(0, 3, 0)
		hrp.AssemblyLinearVelocity = Vector3.zero
	end,
})

TeleportSec:AddButton({
	Name = "TP to World 1 Spawn",
	Callback = function()
		local hrp = getHRP()
		if not hrp then
			return
		end
		local baseCF = LocalPlayer:GetAttribute("BaseSpawn")
		if typeof(baseCF) ~= "CFrame" then
			baseCF = CFrame.new(0, 5, 0)
		end
		hrp.CFrame = baseCF + Vector3.new(0, 3, 0)
		hrp.AssemblyLinearVelocity = Vector3.zero
	end,
})

TeleportSec:AddButton({
	Name = "TP to World 2 Spawn",
	Callback = function()
		local hrp = getHRP()
		if not hrp then
			return
		end
		local baseCF = LocalPlayer:GetAttribute("World2Spawn")
		if typeof(baseCF) ~= "CFrame" then
			baseCF = CFrame.new(2995.2, 5, -120)
		end
		hrp.CFrame = baseCF + Vector3.new(0, 3, 0)
		hrp.AssemblyLinearVelocity = Vector3.zero
	end,
})

local MoveSec = ExpRight:CreateSection({ Name = "Movement & Ghost", Icon = "ghost", Collapsible = true })

MoveSec:AddToggle({
	Name = "Custom WalkSpeed",
	Default = false,
	Callback = function(state)
		customSpeedEnabled = state
		local char = LocalPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum and not state then
			hum.WalkSpeed = 16
		end
	end,
})

MoveSec:AddSlider({
	Name = "WalkSpeed",
	Min = 16,
	Max = 180,
	Default = 45,
	Suffix = " ws",
	Callback = function(val)
		customSpeedValue = tonumber(val) or 45
	end,
})

MoveSec:AddToggle({
	Name = "Infinite Jump",
	Default = false,
	Callback = function(state)
		infiniteJumpEnabled = state
	end,
})

MoveSec:AddToggle({
	Name = "Shift Sprint (x1.5)",
	Description = "Увеличивает скорость бега в 1.5 раза при удержании Shift",
	Default = true,
	Callback = function(state)
		shiftSprintEnabled = state
		if not state and sprintBaseSpeed then
			local char = LocalPlayer.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum and not customSpeedEnabled then
				hum.WalkSpeed = sprintBaseSpeed
			end
			sprintBaseSpeed = nil
		end
	end,
})

local lowDetailsConn: RBXScriptConnection? = nil
local lowDetailsVfxConn: RBXScriptConnection? = nil
local lowDetailsToken = 0
local origVfxHooks: { [string]: any }? = nil
local function applyLowDetails(enabled: boolean)
	lowDetailsToken += 1
	local myToken = lowDetailsToken
	if type(_G.__MoroFireServerState) == "table" then
		_G.__MoroFireServerState.handler = nil
	end
	pcall(applyAfkCleaner, false)
	if lowDetailsConn then
		lowDetailsConn:Disconnect()
		lowDetailsConn = nil
	end
	if lowDetailsVfxConn then
		lowDetailsVfxConn:Disconnect()
		lowDetailsVfxConn = nil
	end
	pcall(function()
		local HeroVFX = require(ReplicatedStorage.Client.VFX.HeroVFX)
		local StandFX = require(ReplicatedStorage.Client.VFX.StandFX)
		if not origVfxHooks then
			origVfxHooks = {
				hEmit = HeroVFX.Emit,
				hShake = HeroVFX.Shake,
				sShake = StandFX.Shake,
			}
		end
		if enabled then
			HeroVFX.Emit = function() end
			HeroVFX.Shake = function() end
			StandFX.Shake = function() end
		elseif origVfxHooks then
			HeroVFX.Emit = origVfxHooks.hEmit
			HeroVFX.Shake = origVfxHooks.hShake
			StandFX.Shake = origVfxHooks.sShake
		end
	end)
	pcall(function()
		local sRemote = Remotes:FindFirstChild("Settings")
		if sRemote and sRemote:IsA("RemoteEvent") then
			if enabled then
				sRemote:FireServer("Effects", "Lite")
				sRemote:FireServer("Shake", false)
				sRemote:FireServer("OthersCosmetics", false)
			else
				sRemote:FireServer("Effects", "Auto")
				sRemote:FireServer("Shake", true)
				sRemote:FireServer("OthersCosmetics", true)
			end
		end
	end)
	local lighting = game:GetService("Lighting")
	pcall(function()
		lighting.GlobalShadows = not enabled
		if enabled then
			lighting.FogEnd = 1e9
		end
		for _, eff in ipairs(lighting:GetChildren()) do
			if eff:IsA("Atmosphere") then
				if enabled then
					if eff:GetAttribute("MoroOrigParent") == nil then
						eff:SetAttribute("MoroOrigDensity", eff.Density)
					end
					eff.Density = 0
				elseif eff:GetAttribute("MoroOrigDensity") ~= nil then
					eff.Density = eff:GetAttribute("MoroOrigDensity")
				end
			elseif eff:IsA("BloomEffect") or eff:IsA("BlurEffect") or eff:IsA("DepthOfFieldEffect") or eff:IsA("SunRaysEffect") then
				eff.Enabled = not enabled
			end
		end
	end)
	pcall(function()
		local terrain = workspace.Terrain
		if terrain and enabled then
			terrain.WaterWaveSize = 0
			terrain.WaterWaveSpeed = 0
			terrain.WaterReflectance = 0
			terrain.WaterTransparency = 0
			terrain.Decoration = false
		end
	end)
	pcall(function()
		settings().Rendering.QualityLevel = if enabled then Enum.QualityLevel.Level01 else Enum.QualityLevel.Automatic
	end)
	local heroVfxFolder = workspace:FindFirstChild("_HeroVFX")
	if heroVfxFolder and enabled then
		pcall(function()
			heroVfxFolder:ClearAllChildren()
		end)
		lowDetailsVfxConn = heroVfxFolder.ChildAdded:Connect(function(child)
			if running and lowDetailsToken == myToken then
				task.defer(function()
					if child.Parent then
						pcall(function()
							child:Destroy()
						end)
					end
				end)
			end
		end)
		table.insert(extraConnections, lowDetailsVfxConn)
	end
	local telegraphs = workspace:FindFirstChild("_EnemyTelegraphs")
	local oreDrops = workspace:FindFirstChild("LocalOreDrops")
	local function processObj(obj: Instance, hide: boolean)
		if (telegraphs and obj:IsDescendantOf(telegraphs)) or (oreDrops and obj:IsDescendantOf(oreDrops)) then
			return
		end
		if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") or obj:IsA("Sparkles") or obj:IsA("Smoke") or obj:IsA("Fire") or obj:IsA("PointLight") or obj:IsA("SpotLight") or obj:IsA("SurfaceLight") then
			if hide then
				if obj:GetAttribute("MoroOrigLdmEn") == nil then
					obj:SetAttribute("MoroOrigLdmEn", obj.Enabled)
				end
				obj.Enabled = false
			else
				local orig = obj:GetAttribute("MoroOrigLdmEn")
				if type(orig) == "boolean" then
					obj.Enabled = orig
				end
			end
		elseif hide and obj:IsA("BasePart") then
			obj.CastShadow = false
			obj.Reflectance = 0
			if obj.Material ~= Enum.Material.SmoothPlastic then
				obj.Material = Enum.Material.SmoothPlastic
			end
		elseif obj:IsA("Decal") or obj:IsA("Texture") then
			if hide then
				if obj:GetAttribute("MoroOrigDecalT") == nil then
					obj:SetAttribute("MoroOrigDecalT", obj.Transparency)
				end
				obj.Transparency = 1
			else
				local orig = obj:GetAttribute("MoroOrigDecalT")
				if type(orig) == "number" then
					obj.Transparency = orig
				end
			end
		end
	end
	if enabled then
		local worldsFolder = workspace:FindFirstChild("Worlds")
		if worldsFolder then
			task.spawn(function()
				for i, obj in ipairs(worldsFolder:GetDescendants()) do
					if not running or lowDetailsToken ~= myToken then
						break
					end
					processObj(obj, true)
					if i % 250 == 0 then
						task.wait()
					end
				end
			end)
		end
		lowDetailsConn = workspace.DescendantAdded:Connect(function(obj)
			if running and lowDetailsToken == myToken and (obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") or obj:IsA("Sparkles") or obj:IsA("Smoke") or obj:IsA("Fire") or obj:IsA("PointLight") or obj:IsA("SpotLight") or obj:IsA("SurfaceLight")) then
				processObj(obj, true)
			end
		end)
		table.insert(extraConnections, lowDetailsConn)
	end
end

MoveSec:AddToggle({
	Name = "Low Details Mode (Max FPS)",
	Description = "Убирает эффекты атак/скиллов (_HeroVFX), текстуры, траву, тени, свет и ставит Lite режим",
	Default = false,
	Callback = function(state)
		applyLowDetails(state)
	end,
})

local applyAfkCleaner = (function()
local afkCleanerEnabled = false
local afkCleanerToken = 0
local afkCleanerConns: { RBXScriptConnection } = {}
local afkHiddenWorlds: { [Instance]: Instance } = {}
local afkHiddenViewports: { [Instance]: Instance } = {}
local afkHiddenPets: { [Instance]: Instance } = {}

local function getCurrentWorldNum(): number?
	local hrp = getHRP()
	if not hrp then
		return nil
	end
	if TeleportConfig and type(TeleportConfig.WorldAt) == "function" then
		local ok, w = pcall(TeleportConfig.WorldAt, hrp.Position)
		if ok and type(w) == "number" then
			return w
		end
	end
	return nil
end

local function syncAfkWorlds(enabled: boolean)
	local worldsFolder = workspace:FindFirstChild("Worlds")
	if not enabled or not worldsFolder then
		for wObj, origParent in pairs(afkHiddenWorlds) do
			if wObj and origParent and origParent.Parent then
				pcall(function()
					wObj.Parent = origParent
				end)
			end
		end
		table.clear(afkHiddenWorlds)
		return
	end
	local curW = getCurrentWorldNum()
	if not curW then
		return
	end
	local keepName = "World" .. tostring(curW)
	local toRestore = {}
	for wObj, origParent in pairs(afkHiddenWorlds) do
		if wObj.Name == keepName and origParent and origParent.Parent then
			table.insert(toRestore, { wObj, origParent })
		end
	end
	for _, pair in ipairs(toRestore) do
		pcall(function()
			pair[1].Parent = pair[2]
		end)
		afkHiddenWorlds[pair[1]] = nil
	end
	for _, child in ipairs(worldsFolder:GetChildren()) do
		if child.Name ~= keepName and string.sub(child.Name, 1, 5) == "World" then
			afkHiddenWorlds[child] = worldsFolder
			pcall(function()
				child.Parent = nil
			end)
		end
	end
end

local function applyAfkCleaner(enabled: boolean)
	afkCleanerEnabled = enabled
	afkCleanerToken += 1
	local myToken = afkCleanerToken
	for _, c in ipairs(afkCleanerConns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	table.clear(afkCleanerConns)

	if not enabled then
		syncAfkWorlds(false)
		for wm, origParent in pairs(afkHiddenViewports) do
			if wm and origParent and origParent.Parent then
				pcall(function()
					wm.Parent = origParent
				end)
			end
		end
		table.clear(afkHiddenViewports)
		for pet, origParent in pairs(afkHiddenPets) do
			if pet and origParent and origParent.Parent then
				pcall(function()
					pet.Parent = origParent
				end)
			end
		end
		table.clear(afkHiddenPets)
		return
	end

	-- 1. Скрываем неактивные миры (разгружает физику и примитивы)
	syncAfkWorlds(true)

	-- 2. Выгружаем тяжёлые 3D-модели из ViewportFrame в StudUI (Stands/Winter ~35k инстансов)
	task.spawn(function()
		local pg = LocalPlayer:FindFirstChild("PlayerGui")
		local studUI = pg and pg:FindFirstChild("StudUI")
		local panelArea = studUI and studUI:FindFirstChild("Root") and studUI.Root:FindFirstChild("PanelArea")
		if panelArea then
			for i, desc in ipairs(panelArea:GetDescendants()) do
				if not running or not afkCleanerEnabled or afkCleanerToken ~= myToken then
					break
				end
				if desc:IsA("WorldModel") and desc.Parent and desc.Parent:IsA("ViewportFrame") then
					afkHiddenViewports[desc] = desc.Parent
					pcall(function()
						desc.Parent = nil
					end)
				end
				if i % 400 == 0 then
					task.wait()
				end
			end
		end
	end)

	-- 3. Прячем чужих питомцев (ClientPets)
	local cpFolder = workspace:FindFirstChild("ClientPets")
	local myPrefix = LocalPlayer.Name .. "_"
	local function handlePet(pet: Instance)
		if pet.Name ~= "PetFX" and string.sub(pet.Name, 1, #myPrefix) ~= myPrefix then
			afkHiddenPets[pet] = cpFolder
			pcall(function()
				pet.Parent = nil
			end)
		end
	end
	if cpFolder then
		for _, pet in ipairs(cpFolder:GetChildren()) do
			handlePet(pet)
		end
		local cpConn = cpFolder.ChildAdded:Connect(function(pet)
			if running and afkCleanerEnabled and afkCleanerToken == myToken then
				task.defer(function()
					if running and afkCleanerEnabled and afkCleanerToken == myToken and pet.Parent == cpFolder then
						handlePet(pet)
					end
				end)
			end
		end)
		table.insert(afkCleanerConns, cpConn)
		table.insert(extraConnections, cpConn)
	end

	-- 4. Периодическая синхронизация мира, дальних EnemyUI и чистка эффектов
	task.spawn(function()
		while running and afkCleanerEnabled and afkCleanerToken == myToken do
			syncAfkWorlds(true)
			local hrp = getHRP()
			local myPos = hrp and hrp.Position
			if myPos then
				local eui = workspace:FindFirstChild("EnemyUI")
				if eui then
					for _, bb in ipairs(eui:GetChildren()) do
						if bb:IsA("BillboardGui") and bb.Enabled and bb.Adornee and bb.Adornee:IsA("BasePart") then
							if (bb.Adornee.Position - myPos).Magnitude > 250 then
								bb.Enabled = false
							end
						end
					end
				end
			end
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= LocalPlayer and p.Character then
					for _, d in ipairs(p.Character:GetDescendants()) do
						if d:IsA("BasePart") then
							d.LocalTransparencyModifier = 1
						elseif d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") then
							d.Enabled = false
						end
					end
				end
			end
			task.wait(2.5)
		end
	end)
end
return applyAfkCleaner
end)()

MoveSec:AddToggle({
	Name = "AFK Memory & FPS Cleaner",
	Description = "Отключает неактивные миры, 3D-модели в StudUI, чужих петов/игроков и чистит лаги при долгом АФК",
	Default = false,
	Callback = function(state)
		applyAfkCleaner(state)
	end,
})

MoveSec:AddToggle({
	Name = "Disable 3D Rendering (AFK)",
	Description = "Отключает 3D-рендер для снижения нагрузки на телефон/ПК (интерфейс остаётся)",
	Default = false,
	Callback = function(state)
		pcall(function()
			RunService:Set3dRenderingEnabled(not state)
		end)
	end,
})

MoveSec:AddToggle({
	Name = "Ghost Mode (Underground)",
	Description = "Опускает персонажа под землю, камера остаётся сверху",
	Default = false,
	Callback = function(state)
		if state then
			enableGhost()
		else
			disableGhost()
		end
	end,
})
end

-- ===================================================================== --
--                              LOOPS                                    --
-- ===================================================================== --

local function getMoveMeta(moveId: string): (number, boolean)
	if AbilityConfig and AbilityConfig.Get then
		local ok, def = pcall(AbilityConfig.Get, moveId)
		if ok and type(def) == "table" then
			local lock = if type(def.CastLock) == "number" and def.CastLock > 0 then def.CastLock else 0.25
			return lock, def.Predict == true
		end
	end
	return 0.25, true
end

-- Auto M1 & Skills
task.spawn(function()
	local useAbility = Remotes:FindFirstChild("UseAbility")
	while running do
		if (autoM1Enabled or autoSkillsEnabled or autoTPToEnemy) and useAbility then
			local hrp = getHRP()
			local standId = getEquippedStand()
			if hrp and standId then
				local enemies = getFilteredEnemies(hrp.Position, if autoTPToEnemy then 400 else attackRange)
				local myZone = getZoneUnder(hrp.Position)
				local target = enemies[1]
				if autoTPToEnemy and type(myZone) == "string" then
					target = nil
					for _, e in ipairs(enemies) do
						if e.Position and getZoneUnder(e.Position) == myZone then
							target = e
							break
						end
					end
				end
				if afkFarmEnabled and afkZoneName == "Auto: Winter Hunt Zone" then
					for _, e in ipairs(enemies) do
						local m = e.Model
						if m and e.Position and (type(myZone) ~= "string" or getZoneUnder(e.Position) == myZone) then
							if m.Name:lower():find("elf") or m:GetAttribute("Elf") == true or m:GetAttribute("WinterElf") == true then
								target = e
								break
							end
						end
					end
				end
				if afkFarmEnabled and afkZoneName == "Auto: Climb (1st -> Last)" and climbState.curTarget and climbState.targetIsBoss then
					for _, e in ipairs(enemies) do
						if e.Model == climbState.curTarget then
							target = e
							break
						end
					end
				end
				if target and target.Position then
					if autoTPToEnemy and not isBankingOrPickingUp and not (autoPickupAll and hasPendingTargetOres()) and target.Distance and target.Distance > 22 then
						if not (autoDodge and isPointUnsafe(flatVec(hrp.Position), dodgeMargin, hrp.Position.Y)) then
							local dir = flatVec(hrp.Position - target.Position)
							local u = if dir.Magnitude > 0.1 then dir.Unit else Vector3.new(0, 0, 1)
							local dest = target.Position + u * 18
							if not isPointUnsafe(flatVec(dest), dodgeMargin, target.Position.Y) then
								local gY = raycastGroundY(dest.X, target.Position.Y + 20, dest.Z)
								local sy = if not isGhost then (gY or target.Position.Y) else ((gY or target.Position.Y) - ghostDepth)
								hrp.CFrame = CFrame.lookAt(Vector3.new(dest.X, sy, dest.Z), Vector3.new(target.Position.X, sy, target.Position.Z))
								hrp.AssemblyLinearVelocity = Vector3.zero
							end
						end
					end

					local deck = StandDecks and StandDecks[standId]
					if deck then
						local hitList = {}
						if multiTargetAttack then
							for _, e in ipairs(enemies) do
								if e and e.Position and (e.Position - hrp.Position).Magnitude <= attackRange and (not autoTPToEnemy or type(myZone) ~= "string" or getZoneUnder(e.Position) == myZone) then
									table.insert(hitList, e)
									if #hitList >= 5 then
										break
									end
								end
							end
						end
						if #hitList == 0 and (target.Position - hrp.Position).Magnitude <= attackRange then
							hitList[1] = target
						end

						if #hitList > 0 then
							local movesQueue: { string } = {}
							local abilitiesTbl = AbilityConfig and (AbilityConfig.Abilities or AbilityConfig)
							if autoSkillsEnabled and skillsMode == "Remote" then
								local cdMult = if Progression and Progression.CooldownMultiplier and PlayerState and PlayerState.Data then (tonumber(Progression.CooldownMultiplier(PlayerState.Data, LocalPlayer.Character)) or 1) else 1
								local nowClk = os.clock()
								for slot = 1, 4 do
									if selectedSkillSlots[slot] then
										local move = deck[slot]
										if move and move.Id then
											local mCfg = abilitiesTbl and abilitiesTbl[move.Id]
											local rawCd = if type(mCfg) == "table" and tonumber(mCfg.Cooldown) then tonumber(mCfg.Cooldown) :: number else 1
											local realCd = math.max(0.3, rawCd * cdMult)
											if nowClk - (lastAnimCastAt["skill_" .. move.Id] or 0) >= realCd then
												table.insert(movesQueue, move.Id)
											end
										end
									end
								end
							end
							if autoM1Enabled and deck.Primary then
								table.insert(movesQueue, deck.Primary)
							end

							if #movesQueue > 0 then
								for _, tEnemy in ipairs(hitList) do
									if not running then
										break
									end
									local tPos = tEnemy.Position
									local tDist = (tPos - hrp.Position).Magnitude
									for _, moveId in ipairs(movesQueue) do
										if not running or not (autoM1Enabled or autoSkillsEnabled) then
											break
										end
										local mCfg = abilitiesTbl and abilitiesTbl[moveId]
										local mReach = if type(mCfg) == "table" and tonumber(mCfg.Range or mCfg.Reach) then math.min(attackRange, tonumber(mCfg.Range or mCfg.Reach) :: number) else attackRange
										if tDist <= mReach then
											local isSkill = moveId ~= deck.Primary
											if isSkill then
												lastAnimCastAt["skill_" .. moveId] = os.clock()
											end
											local castLock, isPredict = getMoveMeta(moveId)
											pcall(function()
												useAbility:FireServer(standId, moveId, tPos, isPredict, PredictedCast.NextCastId())
											end)
											if isSkill then
												task.wait(castLock + 0.02)
											end
										end
									end
								end
							end

							if autoSkillsEnabled and skillsMode ~= "Remote" and type(firesignal) == "function" then
								local pg = LocalPlayer:FindFirstChild("PlayerGui")
								local stud = pg and pg:FindFirstChild("StudUI")
								local root = stud and stud:FindFirstChild("Root")
								local abFrame = root and root:FindFirstChild("Abilities")
								if abFrame then
									for slot = 1, 4 do
										if selectedSkillSlots[slot] then
											local btn = abFrame:FindFirstChild("Ability" .. tostring(slot))
											if btn and btn:IsA("GuiButton") and btn.Visible then
												pcall(firesignal, btn.Activated)
											end
										end
									end
								end
							end
						end
					end
				end
			end
			task.wait(math.max(0.05, 0.52 - attackSpeedLevel * 0.05))
		else
			task.wait(0.25)
		end
	end
end)

-- Instant Auto Dodge & Melee Keep-Away (Heartbeat)
do
local lastDodgeTick = 0
table.insert(extraConnections, RunService.Heartbeat:Connect(function()
	if not running or isBankingOrPickingUp or (not autoDodge and not autoDodgeMelee) then
		return
	end
	local now = os.clock()
	if now - lastDodgeTick < 0.04 then
		return
	end
	lastDodgeTick = now
	local hrp = getHRP()
	if not hrp then
		return
	end
	if autoDodge then
		pruneHazards()
		if hasActiveTelegraphs() then
			performDodgeStep()
		elseif preDodgeCF and returnAfterDodge and not isPointUnsafe(flatVec(preDodgeCF.Position), dodgeMargin, preDodgeCF.Position.Y) then
			hrp.CFrame = preDodgeCF
			hrp.AssemblyLinearVelocity = Vector3.zero
			preDodgeCF = nil
		end
	end
	if autoDodgeMelee then
		local enemies = getFilteredEnemies(hrp.Position, 22)
		local e = enemies[1]
		if e and e.Position then
			local hrpXZ = flatVec(hrp.Position)
			local eXZ = flatVec(e.Position)
			local delta = hrpXZ - eXZ
			local safeDist = (e.Radius or 2) + 9 + dodgeMargin
			if delta.Magnitude < safeDist then
				local baseDir = if delta.Magnitude > 0.05 then delta.Unit else Vector3.new(1, 0, 0)
				for _, deg in ipairs({ 0, 45, -45, 90, -90, 135, -135, 180 }) do
					local rad = math.rad(deg)
					local c, s = math.cos(rad), math.sin(rad)
					local dir = Vector3.new(baseDir.X * c - baseDir.Z * s, 0, baseDir.X * s + baseDir.Z * c)
					local candXZ = eXZ + dir * (safeDist + 2)
					if not isPointUnsafe(candXZ, dodgeMargin, hrp.Position.Y) then
						local sy = if not isGhost then (raycastGroundY(candXZ.X, hrp.Position.Y, candXZ.Z) or hrp.Position.Y) else hrp.Position.Y
						hrp.CFrame = CFrame.new(candXZ.X, sy, candXZ.Z) * hrp.CFrame.Rotation
						hrp.AssemblyLinearVelocity = Vector3.zero
						break
					end
				end
			end
		end
	end
end))
end

-- Anti-EnemyClaim + Anti-EnemyHurtMe + Anti-IdleRejoin hook (ONLY FireServer, NOT global __namecall)
do
	local enemyClaim = Remotes:FindFirstChild("EnemyClaim")
	local enemyHurtMe = Remotes:FindFirstChild("EnemyHurtMe")
	local requestIdleRejoin = Remotes:FindFirstChild("RequestIdleRejoin")
	local stateTbl = _G.__MoroFireServerState
	if type(stateTbl) ~= "table" then
		stateTbl = {}
		_G.__MoroFireServerState = stateTbl
	end
	stateTbl.handler = function(self: any): boolean
		if not running then
			return false
		end
		if blockMeleeHits and (self == enemyClaim or self == enemyHurtMe) then
			return true
		end
		if (antiIdleBypass or afkFarmEnabled) and requestIdleRejoin and self == requestIdleRejoin then
			return true
		end
		return false
	end
	if not stateTbl.hooked and type(hookfunction) == "function" then
		stateTbl.hooked = true
		pcall(function()
			local dummy = Instance.new("RemoteEvent")
			local origFire = dummy.FireServer
			dummy:Destroy()
			local oldFire: any = nil
			oldFire = hookfunction(origFire, newcclosure(function(self, ...)
				if not checkcaller() then
					local h = _G.__MoroFireServerState and _G.__MoroFireServerState.handler
					if h and h(self) then
						return nil
					end
				end
				return oldFire(self, ...)
			end))
		end)
	end
end

-- Fast Pickup & Chests Loop
task.spawn(function()
	while running do
		local okLoop, errLoop = pcall(function()
			if autoBankOres then
				local carried = tonumber(LocalPlayer:GetAttribute("CarriedOres")) or 0
				local maxCarry = getMaxCarryCapacity()
				if carried >= maxCarry then
					bankCarriedOres(false)
				end
			end
			if autoPickupNearby then
				pickupOres(true)
			end
			if autoPickupAll then
				pickupOres(false)
			end
			if autoBankOres then
				local carried = tonumber(LocalPlayer:GetAttribute("CarriedOres")) or 0
				local maxCarry = getMaxCarryCapacity()
				if carried >= maxCarry then
					bankCarriedOres(false)
				end
			end
			if autoOpenBossChests and type(fireproximityprompt) == "function" then
				local bc = workspace:FindFirstChild("BossChests")
				if bc then
					for _, chest in ipairs(bc:GetChildren()) do
						local pp = chest:FindFirstChildWhichIsA("ProximityPrompt", true)
						if pp and pp.Enabled then
							pcall(fireproximityprompt, pp)
						end
					end
				end
			end
			if autoForgeSkip then
				applyForgeSkip()
			end
			local lod = workspace:FindFirstChild("LocalOreDrops")
			if lod then
				local hideFilter = (LocalPlayer:GetAttribute("MoroHideNonTargetOres") == true) and (next(selectedPickupRarities) ~= nil)
				for _, drop in ipairs(lod:GetChildren()) do
					local shouldHide = hideFilter and (not isOreAllowedToPickup(drop.Name))
					local wasHidden = drop:GetAttribute("MoroHidden") == true
					if shouldHide then
						if not wasHidden then
							drop:SetAttribute("MoroHidden", true)
						end
						if drop:IsA("BasePart") and drop.Transparency ~= 1 then
							if drop:GetAttribute("MoroOrigTrans") == nil then
								drop:SetAttribute("MoroOrigTrans", drop.Transparency)
							end
							drop.Transparency = 1
						end
						for _, obj in ipairs(drop:GetDescendants()) do
							if obj:IsA("BasePart") and obj.Transparency ~= 1 then
								if obj:GetAttribute("MoroOrigTrans") == nil then
									obj:SetAttribute("MoroOrigTrans", obj.Transparency)
								end
								obj.Transparency = 1
							elseif (obj:IsA("BillboardGui") or obj:IsA("ParticleEmitter") or obj:IsA("PointLight") or obj:IsA("SpotLight") or obj:IsA("SurfaceLight") or obj:IsA("Beam") or obj:IsA("Trail") or obj:IsA("Highlight") or obj:IsA("ProximityPrompt")) and obj.Enabled then
								if obj:GetAttribute("MoroOrigEn") == nil then
									obj:SetAttribute("MoroOrigEn", true)
								end
								obj.Enabled = false
							end
						end
					elseif wasHidden then
						drop:SetAttribute("MoroHidden", false)
						if drop:IsA("BasePart") then
							local orig = drop:GetAttribute("MoroOrigTrans")
							if type(orig) == "number" then
								drop.Transparency = orig
							end
						end
						for _, obj in ipairs(drop:GetDescendants()) do
							if obj:IsA("BasePart") then
								local orig = obj:GetAttribute("MoroOrigTrans")
								if type(orig) == "number" then
									obj.Transparency = orig
								end
							elseif obj:IsA("BillboardGui") or obj:IsA("ParticleEmitter") or obj:IsA("PointLight") or obj:IsA("SpotLight") or obj:IsA("SurfaceLight") or obj:IsA("Beam") or obj:IsA("Trail") or obj:IsA("Highlight") or obj:IsA("ProximityPrompt") then
								local orig = obj:GetAttribute("MoroOrigEn")
								if type(orig) == "boolean" then
									obj.Enabled = orig
								end
							end
						end
					end
				end
			end
		end)
		if not okLoop then
			isBankingOrPickingUp = false
			warn("[MoroElite] FastPickup loop error: " .. tostring(errLoop))
		end
		task.wait(0.35)
	end
end)

-- Auto Hatch Egg Loop
task.spawn(function()
	while running do
		if autoHatchEgg then
			hatchEggOnce()
			task.wait((PetConfig and tonumber(PetConfig.HATCH_COOLDOWN)) or 0.6)
		else
			task.wait(0.35)
		end
	end
end)

-- Farm & Rewards Loops
task.spawn(function()
	while running do
		if autoRebirth and Remotes:FindFirstChild("Rebirth") then
			pcall(function()
				Remotes.Rebirth:InvokeServer()
			end)
			if autoTPBestTrain then
				task.wait(0.4)
				tpToBestTrainingStation()
			end
		end
		if autoCraftArrow then
			craftArrowOnce()
		end
		if autoForgeArmor then
			forgeArmorOnce(nil)
		end
		if autoEquipBestArmor then
			equipBestArmorOnce()
		end
		if autoSellWeakArmor then
			sellWeakArmorOnce()
		end
		if autoBuyPotions then
			buyPotionsOnce()
		end
		if autoUsePotions then
			usePotionsOnce()
		end
		if autoGoldenPets then
			goldenAllPetsOnce()
		end
		if autoSellOres then
			sellSelectedRarityOres()
		end
		if autoUseArrow then
			useArrowOnce(useArrowRarity)
		end
		if autoBuyOreUpgrades and Remotes:FindFirstChild("BuyOreUpgrade") then
			for _, id in ipairs({ "Carry", "Cash", "Luck", "Health" }) do
				pcall(function()
					Remotes.BuyOreUpgrade:InvokeServer(id)
				end)
			end
		end
		if autoBuyTree and Remotes:FindFirstChild("TreeBuy") then
			local treeFolder = ReplicatedStorage:FindFirstChild("UpgradeTreeLayout")
			local bought = (PlayerState and PlayerState.Data and PlayerState.Data.TreeBought) or {}
			if treeFolder then
				for _, node in ipairs(treeFolder:GetChildren()) do
					if not bought[node.Name] and node.Name ~= "RoomFX" and node.Name ~= "Backdrops" and node.Name ~= "Backdrop" and node.Name ~= "Origin" then
						pcall(function()
							Remotes.TreeBuy:InvokeServer(node.Name)
						end)
					end
				end
			end
		end
		if autoLevelStand and Remotes:FindFirstChild("LevelStand") then
			pcall(function()
				Remotes.LevelStand:InvokeServer()
			end)
		end
		if autoClaimIndex and Remotes:FindFirstChild("ClaimIndex") then
			pcall(function()
				Remotes.ClaimIndex:InvokeServer()
			end)
		end
		if autoRollTrait and Remotes:FindFirstChild("TraitRoll") then
			local standId = getEquippedStand()
			local tData = PlayerState and PlayerState.Data and PlayerState.Data.Trait
			local rolls = (tData and tonumber(tData.Rolls)) or 0
			local curTraitId = (standId and tData and type(tData.ByStand) == "table" and tData.ByStand[standId]) or ""
			local matched = false
			if targetTraitName ~= "Any" and curTraitId ~= "" then
				if curTraitId == targetTraitName or curTraitId:lower() == targetTraitName:gsub("%s+", ""):lower() then
					matched = true
				end
			elseif targetTraitTier ~= "Any" and curTraitId ~= "" and TraitConfig and TraitConfig.ById then
				local info = TraitConfig.ById[curTraitId]
				local tier = info and (info.Tier or info.tier or info.Rarity or info.rarity)
				local ranks = TraitConfig.TIER_RANK
				if tier and ranks and ranks[tier] and ranks[targetTraitTier] and ranks[tier] >= ranks[targetTraitTier] then
					matched = true
				end
			end
			if matched then
				autoRollTrait = false
				Window:Notify({ Title = "Traits", Text = "Выпал нужный чар: " .. tostring(curTraitId), Type = "success" })
			elseif rolls > 0 then
				pcall(function()
					Remotes.TraitRoll:InvokeServer()
				end)
			end
		end
		if autoClaimQuests and Remotes:FindFirstChild("ClaimQuest") and QuestsUI and QuestsUI.Rows and PlayerState.Data then
			local ok, rows = pcall(QuestsUI.Rows, PlayerState.Data)
			if ok and type(rows) == "table" then
				for _, r in ipairs(rows) do
					if r.ready and r.slotIndex then
						pcall(function()
							Remotes.ClaimQuest:InvokeServer(r.slotIndex)
						end)
					end
				end
			end
		end
		if autoClaimDaily and Remotes:FindFirstChild("DailyClaim") then
			pcall(function()
				Remotes.DailyClaim:InvokeServer()
			end)
		end
		if autoCollectOffline then
			if Remotes:FindFirstChild("OfflinePowerCollect") then
				pcall(function()
					Remotes.OfflinePowerCollect:InvokeServer()
				end)
			end
			if Remotes:FindFirstChild("OfflineCollect") then
				pcall(function()
					Remotes.OfflineCollect:InvokeServer()
				end)
			end
		end
		if autoEquipBest and Remotes:FindFirstChild("EquipBest") then
			pcall(function()
				Remotes.EquipBest:InvokeServer()
			end)
		end
		if autoEquipBestPets and Remotes:FindFirstChild("Pets") then
			pcall(function()
				Remotes.Pets:InvokeServer("EquipBest")
			end)
		end
		if autoFuseAll and Remotes:FindFirstChild("FuseAll") then
			pcall(function()
				Remotes.FuseAll:InvokeServer()
			end)
		end
		if unlockPassesActive then
			applyClientPasses(true)
		end
		task.wait(1.5)
	end
end)

-- Movement Connections
table.insert(extraConnections, RunService.Heartbeat:Connect(function()
	if not running then
		return
	end
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then
		sprintBaseSpeed = nil
		return
	end
	local sprinting = shiftSprintEnabled and (UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift))
	if customSpeedEnabled then
		sprintBaseSpeed = nil
		local target = if sprinting then (customSpeedValue * 1.5) else customSpeedValue
		if hum.WalkSpeed ~= target then
			hum.WalkSpeed = target
		end
	elseif sprinting then
		if not sprintBaseSpeed then
			sprintBaseSpeed = hum.WalkSpeed
		end
		local target = (sprintBaseSpeed :: number) * 1.5
		if math.abs(hum.WalkSpeed - target) > 0.05 then
			hum.WalkSpeed = target
		end
	elseif sprintBaseSpeed then
		hum.WalkSpeed = sprintBaseSpeed
		sprintBaseSpeed = nil
	end
end))

table.insert(extraConnections, UserInputService.JumpRequest:Connect(function()
	if not running or not infiniteJumpEnabled then
		return
	end
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
	end
end))

table.insert(extraConnections, LocalPlayer.Idled:Connect(function()
	if not running or (not afkFarmEnabled and not antiIdleBypass) then
		return
	end
	pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.zero)
	end)
end))

-- Тихий сброс 900с AntiIdleRejoinController без реального ввода клавиатуры/тача (ПК + телефон)
task.spawn(function()
	local fakeInput = {
		UserInputType = Enum.UserInputType.Touch,
		UserInputState = Enum.UserInputState.End,
		KeyCode = Enum.KeyCode.Unknown,
		Delta = Vector3.zero,
		Position = Vector3.zero,
	}
	while running do
		if antiIdleBypass or afkFarmEnabled then
			pcall(function()
				local pg = LocalPlayer:FindFirstChild("PlayerGui")
				local loader = pg and pg:FindFirstChild("AntiIdleRejoinLoader")
				if loader then
					loader:Destroy()
				end
				if type(getconnections) == "function" then
					for _, conn in ipairs(getconnections(LocalPlayer.Idled)) do
						local fn = conn.Function
						if type(fn) == "function" then
							local src = if debug and debug.info then tostring(debug.info(fn, "s")) else ""
							if src:find("AntiIdleRejoinController") then
								pcall(function()
									conn:Disable()
								end)
							end
						end
					end
					for _, sig in ipairs({ UserInputService.InputBegan, UserInputService.InputEnded }) do
						for _, conn in ipairs(getconnections(sig)) do
							local fn = conn.Function
							if type(fn) == "function" then
								local src = if debug and debug.info then tostring(debug.info(fn, "s")) else ""
								if src:find("AntiIdleRejoinController") then
									pcall(fn, fakeInput)
								end
							end
						end
					end
				end
				local rem = tonumber(LocalPlayer:GetAttribute("AntiIdleSecondsRemaining"))
				if rem and rem < 850 then
					LocalPlayer:SetAttribute("AntiIdleLastActivityAt", os.time())
					LocalPlayer:SetAttribute("AntiIdleSecondsRemaining", 900)
				end
			end)
		end
		task.wait(10)
	end
end)

-- Network Pause Fix + Auto Rejoin (из DemonSoul)
task.spawn(function()
	local CoreGui = game:GetService("CoreGui")
	local GuiService = game:GetService("GuiService")
	local TeleportService = game:GetService("TeleportService")

	local function destroyNetworkPause()
		pcall(function()
			local robloxGui = CoreGui:FindFirstChild("RobloxGui")
			if robloxGui then
				local netPause = robloxGui:FindFirstChild("CoreScripts/NetworkPause")
				if netPause then
					netPause:Destroy()
				end
			end
		end)
	end

	task.spawn(function()
		destroyNetworkPause()
		table.insert(extraConnections, CoreGui.ChildAdded:Connect(function(child)
			if running and child.Name == "RobloxGui" then
				task.wait(0.1)
				destroyNetworkPause()
			end
		end))
	end)

	local currentPlace = game.PlaceId
	local currentServer = game.JobId
	local reconnecting = false

	local function reconnect()
		if reconnecting or not running or not (antiIdleBypass or afkFarmEnabled) then
			return
		end
		reconnecting = true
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

	pcall(function()
		table.insert(extraConnections, GuiService.ErrorMessageChanged:Connect(function()
			if not running or not (antiIdleBypass or afkFarmEnabled) then
				return
			end
			local errorMsg = GuiService:GetErrorMessage()
			if errorMsg and errorMsg ~= "" then
				task.wait(5)
				reconnect()
			end
		end))
	end)
end)

local function resolveAfkAreaKey(): string?
	local modeKey: string? = nil
	if afkZoneName == "Auto: Last Unlocked" then
		modeKey = "last"
	elseif afkZoneName == "Auto: Second-to-Last Unlocked" then
		modeKey = "prev"
	elseif afkZoneName == "Auto: Climb (1st -> Last)" then
		modeKey = "climb"
	elseif afkZoneName == "Auto: Winter Hunt Zone" then
		modeKey = "winter"
	end
	if modeKey == nil then
		return ZoneByName[afkZoneName]
	end
	local data = PlayerState and PlayerState.Data
	local gates = data and data.Gates
	local unlocked: { string } = {}
	local worldStartIdx: { [number]: number } = {}
	local maxOpenWorld = 1
	local firstLockedAfter: string? = nil
	for w = 1, 10 do
		local tbl = TeleportConfig and TeleportConfig["WORLD" .. tostring(w)]
		if type(tbl) == "table" and #tbl > 0 then
			local worldOpen = (w == 1)
			if not worldOpen and data then
				if TeleportConfig.RouteOpen then
					local okRoute, openRes = pcall(TeleportConfig.RouteOpen, data, w)
					if okRoute and openRes == true then
						worldOpen = true
					end
				end
				if not worldOpen and data["World" .. tostring(w) .. "Revealed"] == true then
					worldOpen = true
				end
				if not worldOpen and type(gates) == "table" and tbl[1].Gate and gates[tbl[1].Gate] == true then
					worldOpen = true
				end
			end
			if worldOpen then
				maxOpenWorld = w
				for i, z in ipairs(tbl) do
					if i == 1 or z.Gate == "Tutorial" or (type(gates) == "table" and gates[z.Gate] == true) then
						table.insert(unlocked, z.Area)
						if not worldStartIdx[w] then
							worldStartIdx[w] = #unlocked
						end
					elseif not firstLockedAfter then
						firstLockedAfter = z.Area
					end
				end
			end
		end
	end
	if #unlocked == 0 then
		return nil
	end
	if modeKey == "winter" then
		return unlocked[#unlocked]
	end
	if modeKey == "climb" then
		climbState.totalUnlocked = #unlocked
		climbState.nextAreaAfterMax = firstLockedAfter
		if climbState.probeArea then
			local foundProbe = table.find(unlocked, climbState.probeArea)
			if foundProbe then
				climbState.idx = foundProbe
				climbState.probeArea = nil
				climbState.probeUntil = 0
			elseif os.clock() < climbState.probeUntil then
				return climbState.probeArea
			else
				climbState.probeArea = nil
				climbState.probeUntil = 0
			end
		end
		if climbState.idx <= 0 then
			local hrp = getHRP()
			local startIdx: number? = nil
			if hrp and os.clock() >= climbState.trainUntil then
				local curZ = getZoneUnder(hrp.Position)
				if curZ then
					startIdx = table.find(unlocked, curZ)
				end
			end
			if not startIdx then
				local targetW = if climbState.homeWorld > 0 then climbState.homeWorld else maxOpenWorld
				startIdx = worldStartIdx[targetW] or worldStartIdx[maxOpenWorld] or 1
			end
			climbState.idx = startIdx :: number
		end
		return unlocked[math.clamp(climbState.idx, 1, #unlocked)]
	end
	local offsetFromEnd = if modeKey == "prev" then 1 else 0
	return unlocked[math.max(1, #unlocked - offsetFromEnd)]
end

-- AFK Farm Supervisor Loop (Подземный Ghost 8 стадов + возврат в зону/тренажёрку после смерти или сдачи руды)
task.spawn(function()
	while running do
		if afkFarmEnabled then
			local hrp = getHRP()
			if hrp then
				local trainingNow = (afkMode == "Training + Auto Rebirth") or (afkMode ~= "Training + Auto Rebirth" and afkZoneName == "Auto: Climb (1st -> Last)" and os.clock() < climbState.trainUntil)
				ghostDepth = 8
				if trainingNow then
					if isGhost then
						disableGhost()
					end
					autoDodge = false
				else
					if not isGhost then
						enableGhost()
					end
					autoDodge = (afkMode == "Zone Farm (Mobs + Ores)" or afkMode == "Mobs + Bosses + Auto Rebirth")
				end
				blockMeleeHits = true

				if afkMode == "Zone Farm (Mobs + Ores)" or afkMode == "Mobs + Bosses + Auto Rebirth" then
					local nowT = os.clock()
					local baseIgnoreBosses = if afkMode == "Mobs + Bosses + Auto Rebirth" then false else afkIgnoreBosses
					ignoreBosses = if (afkZoneName == "Auto: Climb (1st -> Last)" and nowT < climbState.bossBlockedUntil) then true else baseIgnoreBosses

					if afkZoneName == "Auto: Climb (1st -> Last)" then
						local data = PlayerState and PlayerState.Data
						local curReb = tonumber(data and data.Rebirths) or 0
						local myPower = tonumber(tostring(data and data.Power)) or 0
						if climbState.lastRebirths >= 0 and (curReb > climbState.lastRebirths or (climbState.lastPower > 1e6 and myPower < climbState.lastPower * 0.01)) then
							if TeleportConfig and TeleportConfig.WorldAt then
								climbState.homeWorld = tonumber(TeleportConfig.WorldAt(hrp.Position)) or climbState.homeWorld
							end
							climbState.trainUntil = nowT + 40
							climbState.idx = 0
							climbState.curTarget = nil
							climbState.targetIsBoss = false
							climbState.bossBlockedUntil = 0
							climbState.nextAdvanceAt = nowT + 41
						elseif climbState.lastRebirths < 0 and myPower < 1e7 then
							climbState.trainUntil = nowT + 40
						end
						climbState.lastRebirths = curReb
						climbState.lastPower = myPower

						if nowT < climbState.trainUntil then
							tpToBestTrainingStation()
						elseif isBankingOrPickingUp or (autoPickupAll and hasPendingTargetOres()) then
							-- Пока собираем руду или сдаём рюкзак — не считаем таймер боя по мобу
							if not climbState.targetIsBoss then
								climbState.curTarget = nil
							end
						else
							local curArea = getZoneUnder(hrp.Position)
							local prevModel = climbState.curTarget
							if prevModel then
								local prevDead = (not prevModel.Parent) or (prevModel:GetAttribute("Dead") == true) or (prevModel:GetAttribute("DeadLocal") == true)
								local prevHum = if prevModel.Parent then prevModel:FindFirstChildOfClass("Humanoid") else nil
								if not prevDead and prevHum and prevHum.Health <= 0 then
									prevDead = true
								end
								if prevDead then
									local ttk = nowT - climbState.targetStartT
									if climbState.targetIsBoss then
										-- Босс побеждён: сразу идём на следующую открытую зону (или пробуем войти в следующую закрытую)
										if ttk <= 12.0 then
											if climbState.idx < climbState.totalUnlocked then
												climbState.idx += 1
											elseif climbState.nextAreaAfterMax then
												climbState.probeArea = climbState.nextAreaAfterMax
												climbState.probeUntil = nowT + 2.5
											end
										end
										climbState.curTarget = nil
										climbState.targetIsBoss = false
									elseif ttk <= 2.5 and nowT >= climbState.nextAdvanceAt then
										-- Обычный моб убит быстро: пробуем босса 1 раз (если жив и не в 60с блоке)
										local bossModel: Model? = nil
										if not baseIgnoreBosses and nowT >= climbState.bossBlockedUntil then
											local nearBossCheck = getFilteredEnemies(hrp.Position, 400)
											for _, be in ipairs(nearBossCheck) do
												if be.Model and be.Position and be.Model:GetAttribute("Boss") == true and (not curArea or getZoneUnder(be.Position) == curArea) then
													bossModel = be.Model
													break
												end
											end
										end
										if bossModel then
											local bHum = bossModel:FindFirstChildOfClass("Humanoid")
											climbState.curTarget = bossModel
											climbState.targetStartT = nowT
											climbState.targetStartHp = if bHum then bHum.Health else 0
											climbState.targetIsBoss = true
										elseif nowT >= climbState.bossBlockedUntil and climbState.idx < climbState.totalUnlocked then
											-- Босса нет (на КД): ваншот (<=0.5s) прыгает на +3, быстрый килл на +1
											local step = if ttk <= 0.5 then 3 else 1
											climbState.idx = math.min(climbState.totalUnlocked, climbState.idx + step)
											climbState.curTarget = nil
										elseif nowT >= climbState.bossBlockedUntil and climbState.nextAreaAfterMax and nowT >= climbState.nextAdvanceAt then
											-- На максимальной открытой зоне, босса нет: пробуем зайти в следующую (вдруг ворота уже открылись)
											climbState.probeArea = climbState.nextAreaAfterMax
											climbState.probeUntil = nowT + 2.5
											climbState.nextAdvanceAt = nowT + 15.0
											climbState.curTarget = nil
										else
											climbState.curTarget = nil
										end
									else
										climbState.curTarget = nil
									end
								elseif prevHum and prevHum.MaxHealth > 0 then
									local elapsed = nowT - climbState.targetStartT
									if climbState.targetIsBoss then
										local startHp = if climbState.targetStartHp > 0 then climbState.targetStartHp else prevHum.MaxHealth
										local lostRatio = (startHp - prevHum.Health) / startHp
										if (elapsed >= 6.0 and lostRatio < 0.30) or (elapsed >= 12.0 and prevHum.Health > prevHum.MaxHealth * 0.25) then
											-- Босс потерял <30% за 6с или всё ещё >25% после 12с: бросаем на 60с и фармим мобов тут
											climbState.bossBlockedUntil = nowT + 60.0
											climbState.curTarget = nil
											climbState.targetIsBoss = false
											ignoreBosses = true
										end
									else
										local startHp = if climbState.targetStartHp > 0 then climbState.targetStartHp else prevHum.MaxHealth
										local lostRatio = (startHp - prevHum.Health) / startHp
										if elapsed >= 5.0 and lostRatio < 0.40 and climbState.idx > 1 then
											-- Моб потерял <40% за 5с: откат на 1 зону назад и запрет перехода вперёд на 40с
											climbState.idx -= 1
											climbState.nextAdvanceAt = nowT + 40.0
											climbState.curTarget = nil
										end
									end
								end
							end

							if not climbState.curTarget then
								local nearList = getFilteredEnemies(hrp.Position, 45)
								for _, e in ipairs(nearList) do
									if e.Model and e.Position and (not curArea or getZoneUnder(e.Position) == curArea) then
										if e.Model:GetAttribute("Boss") ~= true then
											local eHum = e.Model:FindFirstChildOfClass("Humanoid")
											climbState.curTarget = e.Model
											climbState.targetStartT = nowT
											climbState.targetStartHp = if eHum then eHum.Health else 0
											climbState.targetIsBoss = false
											break
										end
									end
								end
							end
						end
					end

					if (afkZoneName ~= "Auto: Climb (1st -> Last)" or os.clock() >= climbState.trainUntil) and not isBankingOrPickingUp and not (autoPickupAll and hasPendingTargetOres()) then
						local areaKey = resolveAfkAreaKey()
						local curZone = getZoneUnder(hrp.Position)
						if areaKey and curZone ~= areaKey then
							local pPos = getAreaTeleportPos(areaKey)
							if not pPos and TeleportConfig and TeleportConfig.Pad then
								local pad = TeleportConfig.Pad(areaKey)
								if pad then
									pPos = if pad:IsA("BasePart") then pad.Position else pad:GetPivot().Position
								end
							end
							if pPos then
								local yOff = if climbState.probeArea == areaKey then 2 else -ghostDepth
								hrp.CFrame = CFrame.new(pPos.X, pPos.Y + yOff, pPos.Z)
								hrp.AssemblyLinearVelocity = Vector3.zero
							end
						end
					end
				elseif afkMode == "Training + Auto Rebirth" then
					tpToBestTrainingStation()
				end
			end
			task.wait(if (afkZoneName == "Auto: Climb (1st -> Last)" or afkZoneName == "Auto: Winter Hunt Zone") then 0.3 else 0.8)
		else
			task.wait(0.5)
		end
	end
end)

-- ===================================================================== --
--                      AUTO BEST GEAR (TRAIN / FORGE)                   --
-- ===================================================================== --
local function getTraitStatBonus(traitId: string?, effectKey: string, defaultBase: number): number
	if type(traitId) ~= "string" or traitId == "" or not TraitConfig or type(TraitConfig.TRAITS) ~= "table" then
		return defaultBase
	end
	for _, t in ipairs(TraitConfig.TRAITS) do
		if t.id == traitId or t.Id == traitId or t.name == traitId or t.Name == traitId then
			return tonumber(t.effects and t.effects[effectKey]) or defaultBase
		end
	end
	return defaultBase
end

local function getBestTraitStand(effectKey: string): string?
	local data = PlayerState and PlayerState.Data
	local cards = data and data.Cards
	local byStand = data and data.Trait and data.Trait.ByStand
	if type(cards) ~= "table" or type(byStand) ~= "table" then
		return nil
	end
	local defaultBase = if effectKey == "Power" then 1 else 0
	local bestId: string? = nil
	local bestVal = defaultBase
	local bestLevel = -1
	for standId, entry in pairs(cards) do
		if type(entry) == "table" and (entry.Count or 1) > 0 and StandDecks[standId] then
			local val = getTraitStatBonus(byStand[standId], effectKey, defaultBase)
			local lvl = tonumber(entry.Level) or 1
			if val > bestVal or (val > defaultBase and val == bestVal and lvl > bestLevel) then
				bestVal = val
				bestLevel = lvl
				bestId = standId
			end
		end
	end
	return bestId
end

local function getBestArmorForStat(statKey: string): { [string]: string }
	local out: { [string]: string } = {}
	local items = PlayerState and PlayerState.Data and PlayerState.Data.Armor and PlayerState.Data.Armor.Items
	if type(items) ~= "table" then
		return out
	end
	local bestVal: { [string]: number } = {}
	for itemId, item in pairs(items) do
		if type(item) == "table" and item.K == statKey and type(item.S) == "string" then
			local v = tonumber(item.V) or 0
			if v > (bestVal[item.S] or -1) then
				bestVal[item.S] = v
				out[item.S] = itemId
			end
		end
	end
	return out
end

local function equipStandById(targetId: string?)
	if type(targetId) ~= "string" or targetId == "" then
		return
	end
	local cur = getEquippedStand()
	if cur == targetId then
		return
	end
	local equipRemote = Remotes:FindFirstChild("Equip")
	if equipRemote and equipRemote:IsA("RemoteFunction") then
		pcall(function()
			equipRemote:InvokeServer(targetId)
		end)
	end
end

local function wearArmorMap(targetMap: { [string]: string })
	local wearRemote = Remotes:FindFirstChild("WearArmor")
	if not (wearRemote and wearRemote:IsA("RemoteFunction")) then
		return
	end
	local worn = PlayerState and PlayerState.Data and PlayerState.Data.Armor and PlayerState.Data.Armor.Worn
	for _, armorId in pairs(targetMap) do
		if type(armorId) == "string" and armorId ~= "" then
			local alreadyWorn = false
			if type(worn) == "table" then
				for _, wId in pairs(worn) do
					if wId == armorId then
						alreadyWorn = true
						break
					end
				end
			end
			if not alreadyWorn then
				pcall(function()
					wearRemote:InvokeServer(armorId)
				end)
			end
		end
	end
end

local function isInsideForgeZone(pos: Vector3): boolean
	for _, hut in ipairs(CollectionService:GetTagged("ForgeHut")) do
		if hut:IsDescendantOf(workspace) then
			local sp = hut:FindFirstChild("ShopPart")
			if sp and sp:IsA("BasePart") then
				local lp = sp.CFrame:PointToObjectSpace(pos)
				local half = sp.Size * 0.5
				if math.abs(lp.X) <= half.X + 2 and math.abs(lp.Z) <= half.Z + 2 and math.abs(lp.Y) <= 14 then
					return true
				end
			else
				local ok, pivot = pcall(function()
					return hut:GetPivot().Position
				end)
				if ok and pivot and (pos - pivot).Magnitude <= 20 then
					return true
				end
			end
		end
	end
	return false
end

restorePreviousGear = function()
	if savedPrevStand then
		equipStandById(savedPrevStand)
	end
	if next(savedPrevArmor) ~= nil then
		wearArmorMap(savedPrevArmor)
	end
	activeGearZone = nil
	savedPrevStand = nil
	table.clear(savedPrevArmor)
end

task.spawn(function()
	while running do
		if autoBestGearEnabled then
			local hrp = getHRP()
			if hrp then
				local inTrain = type(LocalPlayer:GetAttribute("Training")) == "string" and LocalPlayer:GetAttribute("Training") ~= ""
				local targetZone: string? = if inTrain then "Training" elseif isInsideForgeZone(hrp.Position) then "Forge" else nil
				if targetZone ~= activeGearZone then
					if activeGearZone == nil and targetZone ~= nil then
						savedPrevStand = getEquippedStand()
						table.clear(savedPrevArmor)
						local worn = PlayerState and PlayerState.Data and PlayerState.Data.Armor and PlayerState.Data.Armor.Worn
						if type(worn) == "table" then
							for slot, id in pairs(worn) do
								if type(id) == "string" and id ~= "" then
									savedPrevArmor[slot] = id
								end
							end
						end
					end

					if targetZone == "Training" then
						activeGearZone = "Training"
						equipStandById(getBestTraitStand("Power"))
						wearArmorMap(getBestArmorForStat("Power"))
					elseif targetZone == "Forge" then
						activeGearZone = "Forge"
						equipStandById(getBestTraitStand("Luck"))
						wearArmorMap(getBestArmorForStat("Luck"))
					else
						restorePreviousGear()
					end
				end
			end
			task.wait(0.3)
		else
			task.wait(0.5)
		end
	end
end)

-- ===================================================================== --
--                          PROFILE & SETTINGS                           --
-- ===================================================================== --
do
local ProfileSec = Window:GetProfileTab():Column("left"):CreateSection({ Name = "Session Stats", Icon = "activity" })
ProfileSec:AddStat({
	Name = "Equipped Stand",
	Get = function()
		return tostring(getEquippedStand() or "None")
	end,
})
ProfileSec:AddStat({
	Name = "Power",
	Get = function()
		return tostring((PlayerState and PlayerState.Data and PlayerState.Data.Power) or 0)
	end,
})
ProfileSec:AddStat({
	Name = "Cash",
	Get = function()
		return tostring((PlayerState and PlayerState.Data and PlayerState.Data.Cash) or 0)
	end,
})
ProfileSec:AddStat({
	Name = "Rebirths",
	Get = function()
		return tostring((PlayerState and PlayerState.Data and PlayerState.Data.Rebirths) or 0)
	end,
})
ProfileSec:AddStat({
	Name = "Candy Canes",
	Get = function()
		local w = PlayerState and PlayerState.Data and PlayerState.Data.Winter26
		return tostring((type(w) == "table" and w.Canes) or 0)
	end,
})
ProfileSec:AddStat({
	Name = "Ghost Mode",
	Get = function()
		return isGhost and '<font color="#3CDC82">ON</font>' or "off"
	end,
})
ProfileSec:AddStat({
	Name = "Passes (Client)",
	Get = function()
		return unlockPassesActive and '<font color="#3CDC82">UNLOCKED</font>' or "off"
	end,
})
end

Window:AddSettingsTab()

-- Cleanup при перезапуске
_G.__MoroJojoHubCleanup = function()
	running = false
	if CutsceneSkip and cutsceneOrigs.skipShow then
		CutsceneSkip.Show = cutsceneOrigs.skipShow
	end
	if cutsceneOrigs.arrowMod and cutsceneOrigs.arrowPlay then
		cutsceneOrigs.arrowMod.Play = cutsceneOrigs.arrowPlay
	end
	if cutsceneOrigs.awakeningMod and cutsceneOrigs.awakeningPlay then
		cutsceneOrigs.awakeningMod.Play = cutsceneOrigs.awakeningPlay
	end
	if blackScreenGui then
		pcall(function()
			blackScreenGui:Destroy()
		end)
		blackScreenGui = nil
	end
	pcall(function()
		RunService:Set3dRenderingEnabled(true)
	end)
	if isGhost then
		disableGhost()
	end
	if type(_G.__MoroFireServerState) == "table" then
		_G.__MoroFireServerState.handler = nil
	end
	pcall(applyAfkCleaner, false)
	if lowDetailsConn then
		lowDetailsConn:Disconnect()
		lowDetailsConn = nil
	end
	if Window and Window.Gui then
		pcall(function()
			Window.Gui:Destroy()
		end)
	end
	if telegraphConn then
		telegraphConn:Disconnect()
		telegraphConn = nil
	end
	for _, conn in ipairs(extraConnections) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(extraConnections)
end

Window:Notify({
	Title = "MoroElite",
	Text = "Stand Simulator Hub загружен!",
	Type = "success",
})
