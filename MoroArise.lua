-- MoroElite: Full Hub (Attributes, Arise, Dodge, Progression, Ghost, Presets & Auto Delete)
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

-- Очистка предыдущих подключений при перезапуске
if _G.__MoroAttrHubCleanup then
	pcall(_G.__MoroAttrHubCleanup)
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local HttpService = game:GetService("HttpService")
local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

-- Безопасное подключение клиентских и общих модулей игры
local Network: any = nil
local AriseMod: any = nil
local MobRenderer: any = nil
local SharedConfig: any = nil
local StageLayout: any = nil

pcall(function()
	local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
	if sharedFolder then
		if sharedFolder:FindFirstChild("config") then
			SharedConfig = (require :: any)(sharedFolder.config)
		end
		if sharedFolder:FindFirstChild("stage_layout") then
			StageLayout = (require :: any)(sharedFolder.stage_layout)
		end
	end
	local clientFolder = LocalPlayer:WaitForChild("PlayerScripts"):FindFirstChild("Client")
	if not clientFolder then
		return
	end
	local netMod = clientFolder:FindFirstChild("network")
	if netMod then
		Network = (require :: any)(netMod)
	end
	local elitesFolder = clientFolder:FindFirstChild("elites")
	if elitesFolder and elitesFolder:FindFirstChild("arise") then
		AriseMod = (require :: any)(elitesFolder.arise)
	end
	local mobsFolder = clientFolder:FindFirstChild("mobs")
	if mobsFolder and mobsFolder:FindFirstChild("mob_renderer") then
		MobRenderer = (require :: any)(mobsFolder.mob_renderer)
	end
end)

-- Состояние скрипта
local running = true
local protectAttributes = true
local lockedAttributes: { [string]: any } = {}
local attrConnections: { [string]: RBXScriptConnection } = {}
local extraConnections: { RBXScriptConnection } = {}
local isApplyingAttr = false
local bossAttackUnsub: any = nil
local mobAttackUnsub: any = nil

local autoClickRemote = false
local clickIntervalMs = 130
local autoRebirthRemote = false
local autoTPBetterTraining = false
local travelWorldForTraining = false
local autoClaimGifts = false
local autoClaimDaily = false
local autoClaimQuests = false

local autoArise = false
local autoAriseTP = false
local returnAfterAriseTP = false
local autoTPToAliveBoss = false
local onlyTargetElites = true

local autoDodge = false
local autoDodgeMelee = true
local autoDodgeLavaSafe = true
local returnAfterDodge = true
local dodgeMargin = 6
local triedAriseIds: { [number]: number } = {}

local activeDodges = 0
local preDodgeCF: CFrame? = nil
local activeSafeZone: { pos: Vector3, radius: number, untilTime: number }? = nil

type HazardEntry = {
	isLine: boolean,
	p1: Vector3,
	p2: Vector3,
	radius: number,
	expiresAt: number,
}
local activeHazards: { HazardEntry } = {}

-- Настройки Smart Presets & Gear
local autoUpdatePreset = false
local presetStatMap: { [number]: string } = {
	[1] = "power",
	[2] = "damage",
	[3] = "wins",
	[4] = "best",
}
local activePresetIndex = 1
local isUpdatingPreset = false

-- Настройки контекстного авто-переключения пресетов
local autoPresetOnTraining = false
local autoPresetOnWinsRoom = false
local trainingPresetIdx = 1
local winsRoomPresetIdx = 3
local returnPresetMode = "Previous"
local savedBeforeContextPreset: number? = nil
local currentContextMode: string = "none"

local selectedDeleteRarities: { [string]: boolean } = {}
local protectPresetAndEquipped = true
local autoDeleteOnDrop = false
local autoMergeItems = false
local autoMergeElites = false

-- Настройки Progression & Ghost
local autoAttackEnabled = false
local selectedAttackTargets: { [string]: boolean } = {}
local strikeSpeedLevel = 7
local autoJoinWorldBoss = false
local lastWorldBossEndAt = 0
local autoProgress = false
local autoColossusFarm = false
local isGhost = false
local ghostDepth = 10
local ghostConn: RBXScriptConnection? = nil
local ghostPlatform: Part? = nil
local fakeCamPart: Part? = nil

local customSpeedEnabled = false
local customSpeedValue = 45
local infiniteJumpEnabled = false
local noclipEnabled = false

local function setAndProtectAttr(name: string, value: any, protect: boolean?)
	if protect == nil then
		protect = true
	end
	if protect then
		lockedAttributes[name] = value
	else
		lockedAttributes[name] = nil
	end

	if LocalPlayer:GetAttribute(name) ~= value then
		isApplyingAttr = true
		LocalPlayer:SetAttribute(name, value)
		isApplyingAttr = false
	end

	if protect and not attrConnections[name] then
		attrConnections[name] = LocalPlayer:GetAttributeChangedSignal(name):Connect(function()
			if not running or isApplyingAttr or not protectAttributes then
				return
			end
			local target = lockedAttributes[name]
			if target ~= nil and LocalPlayer:GetAttribute(name) ~= target then
				task.defer(function()
					if not running or not protectAttributes then
						return
					end
					isApplyingAttr = true
					LocalPlayer:SetAttribute(name, target)
					isApplyingAttr = false
				end)
			end
		end)
	end
end

local function removeProtectedAttr(name: string)
	lockedAttributes[name] = nil
	if attrConnections[name] then
		attrConnections[name]:Disconnect()
		attrConnections[name] = nil
	end
end

local function parseAttrValue(raw: string): any
	local trimmed = raw:match("^%s*(.-)%s*$") or raw
	if trimmed == "true" then
		return true
	elseif trimmed == "false" then
		return false
	end
	local num = tonumber(trimmed)
	if num ~= nil then
		return num
	end
	return trimmed
end

local function getHRP(): BasePart?
	local char = LocalPlayer.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- ===================================================================== --
--                         SMART PRESETS & GEAR                          --
-- ===================================================================== --
local function splitAttrList(attrName: string): { string }
	local raw = tostring(LocalPlayer:GetAttribute(attrName) or "")
	local res: { string } = {}
	for _, part in ipairs(string.split(raw, ",")) do
		if part ~= "" then
			table.insert(res, part)
		end
	end
	return res
end

local function sameMultiset(a: { string }, b: { string }): boolean
	if #a ~= #b then
		return false
	end
	local counts: { [string]: number } = {}
	for _, v in ipairs(a) do
		counts[v] = (counts[v] or 0) + 1
	end
	for _, v in ipairs(b) do
		local c = counts[v]
		if not c or c <= 0 then
			return false
		end
		counts[v] = c - 1
	end
	return true
end

local function getPresetsData(): { any }
	local raw = LocalPlayer:GetAttribute("presets")
	if type(raw) ~= "string" or #raw == 0 then
		return {}
	end
	local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
	if ok and type(decoded) == "table" then
		return decoded
	end
	return {}
end

local function detectCurrentPresetIndex(): number
	local presets = getPresetsData()
	local eqItems = splitAttrList("equipped_items")
	for idx, p in ipairs(presets) do
		if type(p) == "table" then
			local pItems = if type(p.items) == "table" then p.items else {}
			if sameMultiset(pItems, eqItems) then
				return idx
			end
		end
	end
	return activePresetIndex
end

local function getOpenItemSlots(): { number }
	local slots: { number } = {}
	for _, s in ipairs(splitAttrList("item_slots")) do
		local n = tonumber(s)
		if n then
			table.insert(slots, n)
		end
	end
	if #slots == 0 then
		return { 1, 2, 3 }
	end
	return slots
end

local function equipBestAndSavePreset(presetIdx: number, silent: boolean?): boolean
	if not (Network and Network.equip_best and Network.equip_best.fire and Network.save_preset and Network.save_preset.fire) then
		return false
	end
	local stat = presetStatMap[presetIdx] or "power"

	pcall(Network.equip_best.fire, {
		keep = false,
		items = stat,
		relics = "skip",
		item_slots = getOpenItemSlots(),
	})

	task.wait(0.4)
	if not running then
		return false
	end

	local afterItems = splitAttrList("equipped_items")
	local presets = getPresetsData()
	local savedP = presets[presetIdx]
	local savedItems = if type(savedP) == "table" and type(savedP.items) == "table" then savedP.items else {}

	local changedFromSaved = not sameMultiset(afterItems, savedItems)

	if changedFromSaved then
		pcall(Network.save_preset.fire, presetIdx)
		if not silent then
			return true
		end
	end
	return changedFromSaved
end

local function deleteSelectedRarityItems(): number
	if not (Network and Network.delete_items and Network.delete_items.fire) then
		return 0
	end
	if not (SharedConfig and SharedConfig.items and SharedConfig.items.by_id) then
		return 0
	end

	local hasSelected = false
	for _, enabled in pairs(selectedDeleteRarities) do
		if enabled then
			hasSelected = true
			break
		end
	end
	if not hasSelected then
		return 0
	end

	local rawItems = LocalPlayer:GetAttribute("items")
	if type(rawItems) ~= "string" or #rawItems == 0 then
		return 0
	end
	local ok, ownedItems = pcall(HttpService.JSONDecode, HttpService, rawItems)
	if not ok or type(ownedItems) ~= "table" then
		return 0
	end

	local protectedSet: { [string]: boolean } = {}
	if protectPresetAndEquipped then
		for _, id in ipairs(splitAttrList("equipped_items")) do
			protectedSet[id] = true
		end
		for _, p in ipairs(getPresetsData()) do
			if type(p) == "table" and type(p.items) == "table" then
				for _, id in ipairs(p.items) do
					protectedSet[tostring(id)] = true
				end
			end
		end
	end

	local toDelete: { string } = {}
	for itemId, cnt in pairs(ownedItems) do
		local countNum = tonumber(cnt) or 0
		if countNum > 0 and not protectedSet[itemId] then
			local info = SharedConfig.items.by_id[itemId]
			if info and info.rarity and selectedDeleteRarities[info.rarity] then
				table.insert(toDelete, itemId)
			end
		end
	end

	if #toDelete > 0 then
		pcall(Network.delete_items.fire, toDelete)
	end
	return #toDelete
end

-- ===================================================================== --
--                       UNIVERSAL AUTO DODGE LOGIC                      --
-- ===================================================================== --
local LINE_KINDS: { [string]: boolean } = {
	line = true,
	fan = true,
	cone = true,
	door = true,
	echo_lane = true,
	script_line = true,
	silhouette = true,
	hammer_line = true,
	wyrm_lane = true,
	obsidian_row = true,
	aurelith_line = true,
	nereth_sweep = true,
	moon_lane = true,
	harpoon = true,
	pale_fire = true,
}

local function flatVec(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function isLineKind(kind: string): boolean
	if LINE_KINDS[kind] then
		return true
	end
	if kind:find("line") or kind:find("lane") or kind:find("sweep") or kind:find("row") or kind:find("fan") then
		return true
	end
	return false
end

local function pruneExpiredHazards()
	local now = os.clock()
	for i = #activeHazards, 1, -1 do
		if activeHazards[i].expiresAt <= now then
			table.remove(activeHazards, i)
		end
	end
end

local function raycastGroundY(x: number, refY: number, z: number): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	if LocalPlayer.Character then
		table.insert(ignore, LocalPlayer.Character)
	end
	local ce = workspace:FindFirstChild("ColossusEffects")
	if ce then
		table.insert(ignore, ce)
	end
	local mobs = workspace:FindFirstChild("Mobs")
	if mobs then
		table.insert(ignore, mobs)
	end
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true

	local hit = workspace:Raycast(Vector3.new(x, refY + 40, z), Vector3.new(0, -120, 0), params)
	if hit and hit.Instance then
		return hit.Position.Y + 3.2
	end
	return nil
end

local function isInsideColossusArena(posXZ: Vector3): boolean
	if not (StageLayout and StageLayout.COLOSSUS and SharedConfig and SharedConfig.rift and SharedConfig.colossus) then
		return true
	end
	local center = flatVec(SharedConfig.rift.center)
	local maxR = (tonumber(SharedConfig.colossus.arena_radius) or 84) - 6
	return (posXZ - center).Magnitude <= maxR
end

local function isInsideCurrentArenaBounds(posXZ: Vector3, originPos: Vector3?): boolean
	if StageLayout and StageLayout.COLOSSUS then
		return isInsideColossusArena(posXZ)
	end
	local hrp = getHRP()
	local refPos = originPos or (hrp and hrp.Position)
	if not refPos then
		return true
	end

	-- Проверяем, что под точкой есть твёрдый пол (чтобы не тепало в пустоту / под землю)
	if not isGhost and raycastGroundY(posXZ.X, refPos.Y, posXZ.Z) == nil then
		return false
	end

	if not StageLayout then
		return true
	end
	if StageLayout.in_rift and StageLayout.in_rift(refPos) then
		if SharedConfig and SharedConfig.rift and SharedConfig.rift.center then
			local center = flatVec(SharedConfig.rift.center)
			local maxR = (tonumber(SharedConfig.rift.arena_radius or SharedConfig.rift.radius) or 78) - 4
			return (posXZ - center).Magnitude <= maxR
		end
		return true
	end
	if StageLayout.TOWER or (StageLayout.in_dungeon and StageLayout.in_dungeon(refPos)) then
		return true
	end

	if StageLayout.arena_at then
		local curArena = StageLayout.arena_at(refPos)
		if curArena ~= nil then
			local halfW = ((StageLayout.SIZE and tonumber(StageLayout.SIZE.half_width)) or 36) - 4
			if math.abs(posXZ.X) > halfW then
				return false
			end
			if StageLayout.arena_at(Vector3.new(posXZ.X, refPos.Y, posXZ.Z)) ~= curArena then
				return false
			end
		end
	end
	return true
end

local function getHotPlates(): { { pos: Vector3, halfX: number, halfZ: number } }
	local plates: { { pos: Vector3, halfX: number, halfZ: number } } = {}
	local ce = workspace:FindFirstChild("ColossusEffects")
	if not ce then
		return plates
	end
	for _, c in ipairs(ce:GetChildren()) do
		if c:IsA("BasePart") and c.Size.X >= 8 and math.abs(c.Size.Y - 0.3) < 0.08 then
			table.insert(plates, {
				pos = flatVec(c.Position),
				halfX = c.Size.X * 0.5 + 2.2,
				halfZ = c.Size.Z * 0.5 + 2.2,
			})
		end
	end
	return plates
end

local function isPointUnsafe(posXZ: Vector3, margin: number, platesCache: { { pos: Vector3, halfX: number, halfZ: number } }?, originPos: Vector3?): boolean
	if not isInsideCurrentArenaBounds(posXZ, originPos) then
		return true
	end

	-- 1. Проверяем шахматные плиты в ColossusEffects
	local plates = platesCache or getHotPlates()
	for _, pl in ipairs(plates) do
		if math.abs(posXZ.X - pl.pos.X) <= pl.halfX and math.abs(posXZ.Z - pl.pos.Z) <= pl.halfZ then
			return true
		end
	end

	-- 2. Проверяем все активные круги и полосы
	for _, h in ipairs(activeHazards) do
		local safeR = h.radius + margin
		if not h.isLine then
			if (posXZ - h.p2).Magnitude <= safeR then
				return true
			end
		else
			local seg = h.p2 - h.p1
			local lenSq = seg:Dot(seg)
			if lenSq > 0.01 then
				local t = math.clamp((posXZ - h.p1):Dot(seg) / lenSq, 0, 1)
				local closest = h.p1 + seg * t
				if (posXZ - closest).Magnitude <= safeR then
					return true
				end
			end
		end
	end

	return false
end

local function findBestSafeSpot(hrpPos: Vector3): Vector3?
	pruneExpiredHazards()
	local plates = getHotPlates()
	local hrpXZ = flatVec(hrpPos)

	if not isPointUnsafe(hrpXZ, dodgeMargin, plates, hrpPos) then
		return nil
	end

	local bestPos: Vector3? = nil
	local bestDist = math.huge
	local radii = { 7, 12, 18, 24, 32, 42, 54, 68 }
	local angleSteps = 16

	for _, r in ipairs(radii) do
		for i = 0, angleSteps - 1 do
			local ang = (i / angleSteps) * math.pi * 2
			local candXZ = hrpXZ + Vector3.new(math.cos(ang) * r, 0, math.sin(ang) * r)
			if not isPointUnsafe(candXZ, dodgeMargin, plates, hrpPos) then
				local d = (candXZ - hrpXZ).Magnitude
				if d < bestDist then
					bestDist = d
					bestPos = Vector3.new(candXZ.X, hrpPos.Y, candXZ.Z)
				end
			end
		end
		if bestPos then
			return bestPos
		end
	end

	-- Запасной поиск с меньшим отступом, если вся зона плотно заставлена
	for _, r in ipairs(radii) do
		for i = 0, angleSteps - 1 do
			local ang = (i / angleSteps) * math.pi * 2
			local candXZ = hrpXZ + Vector3.new(math.cos(ang) * r, 0, math.sin(ang) * r)
			if not isPointUnsafe(candXZ, 1.5, plates, hrpPos) then
				return Vector3.new(candXZ.X, hrpPos.Y, candXZ.Z)
			end
		end
	end

	return nil
end

local function performImmediateMultiDodge()
	local hrp = getHRP()
	if not hrp then
		return
	end
	if activeSafeZone and os.clock() < activeSafeZone.untilTime then
		return
	end
	local safePos = findBestSafeSpot(hrp.Position)
	if safePos then
		if activeDodges == 0 and not preDodgeCF then
			preDodgeCF = hrp.CFrame
		end
		local safeY = if not isGhost then (raycastGroundY(safePos.X, hrp.Position.Y, safePos.Z) or safePos.Y) else safePos.Y
		hrp.CFrame = CFrame.new(safePos.X, safeY, safePos.Z) * hrp.CFrame.Rotation
		hrp.AssemblyLinearVelocity = Vector3.zero
	end
end

local function performDodge(safePos: Vector3, holdSeconds: number)
	local hrp = getHRP()
	if not hrp then
		return
	end

	if activeDodges == 0 and not preDodgeCF then
		preDodgeCF = hrp.CFrame
	end
	activeDodges += 1

	local safeY = if not isGhost then (raycastGroundY(safePos.X, hrp.Position.Y, safePos.Z) or safePos.Y) else safePos.Y
	hrp.CFrame = CFrame.new(safePos.X, safeY, safePos.Z) * hrp.CFrame.Rotation
	hrp.AssemblyLinearVelocity = Vector3.zero

	task.wait(holdSeconds)
	activeDodges = math.max(0, activeDodges - 1)
end

if Network and Network.boss_attack and Network.boss_attack.on then
	bossAttackUnsub = Network.boss_attack.on(function(_mobId: number, kind: string, p1: any, p2: any, size: any, duration: any)
		if not running or (not autoDodge and not autoColossusFarm) then
			return
		end
		if typeof(p1) ~= "Vector3" or typeof(p2) ~= "Vector3" or type(size) ~= "number" or type(duration) ~= "number" then
			return
		end
		if duration <= 0 then
			return
		end

		local kindStr = tostring(kind)

		-- Безопасная зона (например, forge_safe при лаве на полу)
		if kindStr == "forge_safe" or kindStr:find("safe") then
			if not autoDodgeLavaSafe then
				return
			end
			task.spawn(function()
				local hrp = getHRP()
				if not hrp then
					return
				end
				activeSafeZone = {
					pos = p2,
					radius = math.max(size, 2),
					untilTime = os.clock() + duration + 0.2,
				}
				local safeTarget = Vector3.new(p2.X, hrp.Position.Y, p2.Z)
				performDodge(safeTarget, duration + 0.15)
				if activeSafeZone and os.clock() >= activeSafeZone.untilTime then
					activeSafeZone = nil
				end
			end)
			return
		end

		-- Регистрируем угрозу в общий список (кроме pyrrhox_plates, их читаем напрямую из ColossusEffects)
		if not kindStr:find("plate") then
			local radius = math.max(size, 2)
			if kindStr == "fan" or kindStr == "cone" then
				radius = radius * 1.35
			end
			table.insert(activeHazards, {
				isLine = isLineKind(kindStr),
				p1 = flatVec(p1),
				p2 = flatVec(p2),
				radius = radius,
				expiresAt = os.clock() + duration + 0.15,
			})
		end

		-- Если мы уже стоим в активной сейф-зоне от лавы, не выходим из неё
		if activeSafeZone and os.clock() < activeSafeZone.untilTime then
			return
		end

		task.spawn(function()
			if kindStr:find("plate") then
				RunService.Heartbeat:Wait()
			end
			performImmediateMultiDodge()
		end)
	end)
end

-- Непрерывный цикл проверки всех активных угроз и шахматных плит
task.spawn(function()
	while running do
		if autoDodge or autoColossusFarm then
			pruneExpiredHazards()
			local hrp = getHRP()
			if hrp then
				if activeSafeZone and os.clock() < activeSafeZone.untilTime then
					local safeXZ = flatVec(activeSafeZone.pos)
					if (flatVec(hrp.Position) - safeXZ).Magnitude > math.max(activeSafeZone.radius - 1, 2) then
						hrp.CFrame = CFrame.new(safeXZ.X, hrp.Position.Y, safeXZ.Z) * hrp.CFrame.Rotation
						hrp.AssemblyLinearVelocity = Vector3.zero
					end
				else
					local plates = getHotPlates()
					if #activeHazards > 0 or #plates > 0 then
						performImmediateMultiDodge()
					elseif activeDodges == 0 and preDodgeCF then
						if returnAfterDodge and running and hrp.Parent and not isPointUnsafe(flatVec(preDodgeCF.Position), dodgeMargin, plates) then
							hrp.CFrame = preDodgeCF
							hrp.AssemblyLinearVelocity = Vector3.zero
						end
						preDodgeCF = nil
					end
				end
			end
			task.wait(0.04)
		else
			table.clear(activeHazards)
			preDodgeCF = nil
			task.wait(0.25)
		end
	end
end)

if Network and Network.mob_attack and Network.mob_attack.on then
	mobAttackUnsub = Network.mob_attack.on(function(mobId: number)
		if not running or not autoDodge or not autoDodgeMelee then
			return
		end
		if not MobRenderer or not MobRenderer.find then
			return
		end

		local ok, mob = pcall(MobRenderer.find, mobId)
		if not ok or type(mob) ~= "table" then
			return
		end

		local windup = (mob.kind and tonumber(mob.kind.attack_windup)) or 0.4
		local mobRadius = (mob.kind and tonumber(mob.kind.radius)) or 2
		local reach = mobRadius + 4

		task.spawn(function()
			if mob.death_clock then
				return
			end

			local mPos: Vector3? = mob.position
			if typeof(mPos) ~= "Vector3" then
				return
			end

			local hrp = getHRP()
			if not hrp then
				return
			end

			local delta = flatVec(hrp.Position) - flatVec(mPos)
			local dist = delta.Magnitude
			local safeDist = reach + dodgeMargin
			if dist <= safeDist then
				local dir = if dist > 0.05 then delta.Unit else Vector3.new(1, 0, 0)
				local safeXZ = flatVec(mPos) + dir * (safeDist + 2)
				performDodge(Vector3.new(safeXZ.X, hrp.Position.Y, safeXZ.Z), windup + 0.12)
			end
		end)
	end)
end

-- ===================================================================== --
--                           AUTO ARISE LOGIC                            --
-- ===================================================================== --
local function pressKeyE()
	pcall(function()
		VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.E, false, game)
		task.wait(0.06)
		VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.E, false, game)
	end)
end

local function findNearestAriseAnchorPos(origin: Vector3): Vector3?
	local bestPos: Vector3? = nil
	local bestDist = math.huge
	for _, obj in ipairs(workspace:GetChildren()) do
		if obj.Name == "AriseAnchor" and obj:IsA("BasePart") then
			local d = (obj.Position - origin).Magnitude
			if d < bestDist then
				bestDist = d
				bestPos = obj.Position
			end
		end
	end
	return bestPos
end

local function tryAriseMob(id: number, pos: Vector3?, allowTP: boolean, stateObj: Instance?)
	local now = os.clock()
	if triedAriseIds[id] and (now - triedAriseIds[id]) < 3.5 then
		return
	end

	local hrp = getHRP()
	if not hrp then
		return
	end

	local targetPos = pos or findNearestAriseAnchorPos(hrp.Position)
	local dist = targetPos and ((targetPos - hrp.Position) * Vector3.new(1, 0, 1)).Magnitude or 0
	local savedCF = hrp.CFrame
	local didTP = false

	if targetPos and dist > 26 then
		if not allowTP then
			return
		end
		hrp.CFrame = CFrame.new(targetPos + Vector3.new(0, 3, 0))
		hrp.AssemblyLinearVelocity = Vector3.zero
		didTP = true
		task.wait(0.1)
	end

	triedAriseIds[id] = os.clock()

	-- Прямой вызов сети + ProximityPrompt (не трогаем VirtualInputManager на телефоне, чтобы не пропадали кнопки)
	if Network and Network.arise and Network.arise.fire then
		pcall(Network.arise.fire, id)
	end
	if type(fireproximityprompt) == "function" then
		for _, obj in ipairs(workspace:GetChildren()) do
			if obj.Name == "AriseAnchor" then
				local pp = obj:FindFirstChildOfClass("ProximityPrompt")
				if pp then
					pcall(fireproximityprompt, pp)
				end
			end
		end
	end
	if not UserInputService.TouchEnabled then
		pressKeyE()
	end

	if didTP and returnAfterAriseTP and hrp.Parent then
		-- Ждём пока пройдёт анимация и сервер обработает Arise (до 2.8 сек)
		local deadline = os.clock() + 2.8
		while running and os.clock() < deadline do
			if stateObj and stateObj:GetAttribute("raise") ~= "ready" then
				task.wait(0.2)
				break
			end
			task.wait(0.1)
		end
		if running and hrp.Parent then
			hrp.CFrame = savedCF
			hrp.AssemblyLinearVelocity = Vector3.zero
		end
	end
end

local function scanAndArise(allowTP: boolean): number
	local playerGui = LocalPlayer:FindFirstChild("PlayerGui")
	local mobStates = playerGui and playerGui:FindFirstChild("MobStates")
	if not mobStates then
		return 0
	end

	local count = 0
	for _, state in ipairs(mobStates:GetChildren()) do
		if state:GetAttribute("owner") == LocalPlayer.UserId and state:GetAttribute("raise") == "ready" then
			local id = tonumber(state:GetAttribute("id"))
			if id then
				local corpsePos: Vector3? = nil
				if MobRenderer and MobRenderer.corpse then
					local ok, cData = pcall(MobRenderer.corpse, id)
					if ok and type(cData) == "table" and typeof(cData.position) == "Vector3" then
						corpsePos = cData.position
					end
				end
				tryAriseMob(id, corpsePos, allowTP, state)
				count += 1
			end
		end
	end
	return count
end

-- ===================================================================== --
--                       GHOST MODE (UNDERGROUND)                        --
-- ===================================================================== --
local function setGhostMode(enable: boolean)
	isGhost = enable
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
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")

	if not enable then
		if hum and Camera then
			Camera.CameraSubject = hum
		end
		if char then
			for _, d in ipairs(char:GetDescendants()) do
				if d:IsA("BasePart") then
					d.LocalTransparencyModifier = 0
				end
			end
		end
		if hrp then
			hrp.AssemblyLinearVelocity = Vector3.zero
		end
		return
	end

	if not hrp then
		isGhost = false
		return
	end

	local plat = Instance.new("Part")
	plat.Name = "GhostSafePlatform"
	plat.Size = Vector3.new(12, 1, 12)
	plat.Anchored = true
	plat.CanCollide = true
	plat.Transparency = 1
	plat.Parent = workspace
	ghostPlatform = plat

	local camAnchor = Instance.new("Part")
	camAnchor.Name = "GhostCamAnchor"
	camAnchor.Transparency = 1
	camAnchor.CanCollide = false
	camAnchor.Anchored = true
	camAnchor.Parent = workspace
	fakeCamPart = camAnchor

	if Camera then
		Camera.CameraSubject = camAnchor
	end

	ghostConn = RunService.Heartbeat:Connect(function()
		if not running or not isGhost then
			return
		end
		local c = LocalPlayer.Character
		local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or not root.Parent then
			return
		end

		local realCF = root.CFrame
		if fakeCamPart then
			fakeCamPart.CFrame = realCF
		end
		if c then
			for _, d in ipairs(c:GetDescendants()) do
				if d:IsA("BasePart") and d ~= root then
					d.LocalTransparencyModifier = 0.55
				end
			end
		end

		local underCF = realCF * CFrame.new(0, -ghostDepth, 0)
		root.CFrame = underCF
		if ghostPlatform then
			ghostPlatform.CFrame = underCF * CFrame.new(0, -3, 0)
		end

		RunService.RenderStepped:Wait()
		if root.Parent then
			root.CFrame = realCF
		end
	end)
end

-- Создание окна MoroElite
local Window = Library:CreateWindow({
	Title = "Moro Elite",
	Subtitle = "Full Hub · Auto Farm, Dodge & Presets",
	ToggleKey = Enum.KeyCode.RightShift,
})

Window:AddTabLabel("Main")
local FarmTab = Window:CreateTab({ Name = "Farm & Progress", Icon = "swords" })
local BossTab = Window:CreateTab({ Name = "Bosses & Dodge", Icon = "shield" })
local PresetsTab = Window:CreateTab({ Name = "Gear & Presets", Icon = "layers" })
local MiscTab = Window:CreateTab({ Name = "Exploits & Misc", Icon = "sparkles" })

-- ===================================================================== --
--                        TAB 1: FARM & PROGRESS                         --
-- ===================================================================== --
local FarmLeft = FarmTab:Column("left")
local FarmRight = FarmTab:Column("right")

local ClickSec = FarmLeft:CreateSection({ Name = "Auto Click & Rebirth", Icon = "mouse-pointer-click", Collapsible = true })

ClickSec:AddToggle({
	Name = "Auto Click (Server Remote)",
	Description = "Отправляет реальные клики на сервер (сила растёт без анимации)",
	Default = false,
	Callback = function(state)
		autoClickRemote = state
		Window:Notify({
			Title = "Auto Click",
			Text = state and "Автокликер включён!" or "Автокликер выключен",
			Type = state and "success" or "info",
		})
	end,
})

ClickSec:AddSlider({
	Name = "Click Interval",
	Min = 125,
	Max = 500,
	Default = 130,
	Suffix = " ms",
	Callback = function(val)
		clickIntervalMs = tonumber(val) or 130
	end,
})

ClickSec:AddToggle({
	Name = "Auto Rebirth (Server Remote)",
	Description = "Автоматически вызывает перерождение",
	Default = false,
	Callback = function(state)
		autoRebirthRemote = state
	end,
})

local function teleportToBestTrainingPad(onlyIfAlreadyTraining: boolean): boolean
	local hrp = getHRP()
	if not hrp then
		return false
	end

	local currentPen = tonumber(LocalPlayer:GetAttribute("training_pen")) or 0
	if onlyIfAlreadyTraining and currentPen <= 0 then
		return false
	end

	local unlockedSet: { [number]: boolean } = {}
	for _, s in ipairs(splitAttrList("training_unlocked")) do
		local n = tonumber(s)
		if n then
			unlockedSet[n] = true
		end
	end

	local pensCfg = SharedConfig and SharedConfig.training and SharedConfig.training.pens
	if type(pensCfg) ~= "table" then
		return false
	end

	local curMult = (pensCfg[currentPen] and tonumber(pensCfg[currentPen].multiplier)) or 0
	local currentWorld = (StageLayout and tonumber(StageLayout.WORLD)) or 1
	local worldOpen = tonumber(LocalPlayer:GetAttribute("world_open")) or currentWorld

	if travelWorldForTraining and Network and Network.travel_world and Network.travel_world.fire then
		local bestGlobalWorld = currentWorld
		local bestGlobalMult = curMult
		for penId, _ in pairs(unlockedSet) do
			local cfg = pensCfg[penId]
			if cfg and (tonumber(cfg.multiplier) or 0) > bestGlobalMult then
				local w = tonumber(cfg.world) or currentWorld
				if w <= worldOpen then
					bestGlobalMult = tonumber(cfg.multiplier) or 0
					bestGlobalWorld = w
				end
			end
		end
		if bestGlobalWorld > currentWorld then
			pcall(Network.travel_world.fire, bestGlobalWorld)
			return true
		end
	end

	local tgFolder = workspace:FindFirstChild("TrainingGrounds", true)
	if not tgFolder then
		return false
	end

	local bestPenId: number? = nil
	local bestMult = curMult
	local bestZone: BasePart? = nil

	for _, station in ipairs(tgFolder:GetChildren()) do
		local penId = tonumber(station:GetAttribute("pen"))
		if penId and unlockedSet[penId] then
			local cfg = pensCfg[penId]
			local mult = (cfg and tonumber(cfg.multiplier)) or 0
			local zone = station:FindFirstChild("Zone")
			if zone and zone:IsA("BasePart") and mult > bestMult then
				bestMult = mult
				bestPenId = penId
				bestZone = zone
			end
		end
	end

	if bestPenId and bestZone and bestPenId ~= currentPen then
		hrp.CFrame = CFrame.new(bestZone.Position + Vector3.new(0, 3, 0))
		hrp.AssemblyLinearVelocity = Vector3.zero
		local cfg = pensCfg[bestPenId]
		local padName = (cfg and cfg.name) or ("Station " .. tostring(bestPenId))
		Window:Notify({
			Title = "Training Upgrade",
			Text = string.format("ТП на %s (x%s Power)", tostring(padName), tostring(bestMult)),
			Type = "success",
		})
		return true
	end

	return false
end

ClickSec:AddToggle({
	Name = "Auto TP to Better Training Pad",
	Description = "Если открылась новая качалка после ребирта — тепает на неё",
	Default = false,
	Callback = function(state)
		autoTPBetterTraining = state
		if state then
			task.spawn(teleportToBestTrainingPad, true)
		end
	end,
})

ClickSec:AddToggle({
	Name = "Travel World for Better Training",
	Description = "Переходить в новый мир, если лучшая качалка там",
	Default = false,
	Callback = function(state)
		travelWorldForTraining = state
	end,
})

ClickSec:AddButton({
	Name = "TP to Best Training Pad Now",
	Icon = "zap",
	Callback = function()
		local moved = teleportToBestTrainingPad(false)
		if not moved then
			Window:Notify({ Title = "Training", Text = "Ты уже на лучшей доступной качалке!", Type = "info" })
		end
	end,
})

local function onTrainingUnlockedChanged()
	if not running or not autoTPBetterTraining then
		return
	end
	task.defer(function()
		task.wait(0.35)
		if running and autoTPBetterTraining then
			teleportToBestTrainingPad(true)
		end
	end)
end

table.insert(extraConnections, LocalPlayer:GetAttributeChangedSignal("training_unlocked"):Connect(onTrainingUnlockedChanged))
table.insert(extraConnections, LocalPlayer:GetAttributeChangedSignal("rebirths"):Connect(onTrainingUnlockedChanged))

local RewardsSec = FarmLeft:CreateSection({ Name = "Gifts, Daily & Quests", Icon = "gift", Collapsible = true })

local function claimAllGifts()
	if not (Network and Network.claim_gift and Network.claim_gift.fire) then
		return
	end
	for _, tier in ipairs({ "small", "medium", "large" }) do
		pcall(Network.claim_gift.fire, tier)
	end
end

RewardsSec:AddToggle({
	Name = "Auto Claim Gifts",
	Description = "Собирает 5m / 15m / 60m подарки по готовности",
	Default = false,
	Callback = function(state)
		autoClaimGifts = state
	end,
})

RewardsSec:AddButton({
	Name = "Claim All Gifts Now",
	Icon = "gift",
	Primary = true,
	Callback = function()
		claimAllGifts()
		Window:Notify({ Title = "Gifts", Text = "Запрос на сбор подарков отправлен", Type = "info" })
	end,
})

RewardsSec:AddToggle({
	Name = "Auto Claim Daily Reward",
	Default = false,
	Callback = function(state)
		autoClaimDaily = state
	end,
})

RewardsSec:AddToggle({
	Name = "Auto Claim Quests (Daily & Weekly)",
	Description = "Автоматически забирает выполненные квесты",
	Default = false,
	Callback = function(state)
		autoClaimQuests = state
	end,
})

local PROMO_CODES = { "WORLD13", "WORLD12", "SORRYFORRESTART", "WORLD1RESTART2" }
RewardsSec:AddButton({
	Name = "Redeem All Available Codes",
	Description = "Активирует все доступные промокоды (WORLD13, WORLD12, SORRYFORRESTART, WORLD1RESTART2)",
	Callback = function()
		if not (Network and Network.redeem_code and Network.redeem_code.fire) then
			Window:Notify({ Title = "MoroElite", Text = "Network.redeem_code недоступен", Type = "error" })
			return
		end
		task.spawn(function()
			Window:Notify({ Title = "Promo Codes", Text = "Активация " .. #PROMO_CODES .. " промокодов...", Type = "info" })
			for i, code in ipairs(PROMO_CODES) do
				pcall(Network.redeem_code.fire, code)
				if i < #PROMO_CODES then
					task.wait(1.15)
				end
			end
			Window:Notify({ Title = "Promo Codes", Text = "Все доступные промокоды отправлены (" .. #PROMO_CODES .. ")", Type = "success" })
		end)
	end,
})

local CombatSec = FarmRight:CreateSection({ Name = "Auto Attack (Combat)", Icon = "swords", Collapsible = true })

CombatSec:AddToggle({
	Name = "Auto Attack",
	Description = "Быстрая авто-атака по выбранным типам целей",
	Default = false,
	Callback = function(state)
		autoAttackEnabled = state
	end,
})

CombatSec:AddMultiDropdown({
	Name = "Attack Targets",
	Options = { "Regular Mobs", "Stage Bosses", "World Boss" },
	Max = 3,
	Callback = function(selectedList)
		table.clear(selectedAttackTargets)
		for _, targetType in ipairs(selectedList) do
			selectedAttackTargets[targetType] = true
		end
	end,
})

CombatSec:AddSlider({
	Name = "Auto Attack Speed",
	Min = 1,
	Max = 10,
	Default = 7,
	Suffix = " lvl",
	Callback = function(val)
		strikeSpeedLevel = math.clamp(math.round(tonumber(val) or 7), 1, 10)
	end,
})

local StageProgSec = FarmRight:CreateSection({ Name = "Stage Progression & Worlds", Icon = "compass", Collapsible = true })

StageProgSec:AddToggle({
	Name = "Auto Progress Stages",
	Description = "Заходит на арену, бьёт мобов издалека и забирает победы",
	Default = false,
	Callback = function(state)
		autoProgress = state
		Window:Notify({
			Title = "Auto Progress",
			Text = state and "Авто-прохождение запущено!" or "Остановлено",
			Type = state and "success" or "info",
		})
	end,
})

StageProgSec:AddButton({
	Name = "Travel to Highest Unlocked World",
	Icon = "globe",
	Primary = true,
	Callback = function()
		local worldOpen = tonumber(LocalPlayer:GetAttribute("world_open")) or 1
		if Network and Network.travel_world and Network.travel_world.fire then
			pcall(Network.travel_world.fire, worldOpen)
			Window:Notify({ Title = "World Travel", Text = "Переход в мир #" .. worldOpen, Type = "success" })
		end
	end,
})

local worldOptions: { string } = {}
local worldNameMap: { [string]: number } = {}
if SharedConfig and SharedConfig.worlds then
	for idx, w in ipairs(SharedConfig.worlds) do
		local label = string.format("%d. %s", idx, tostring(w.name or ("World " .. idx)))
		table.insert(worldOptions, label)
		worldNameMap[label] = idx
	end
else
	table.insert(worldOptions, "1. World 1")
	worldNameMap["1. World 1"] = 1
end

local selectedWorldIdx = 1
StageProgSec:AddDropdown({
	Name = "Select World",
	Options = worldOptions,
	Default = worldOptions[1],
	Callback = function(val)
		selectedWorldIdx = worldNameMap[val] or 1
	end,
})

StageProgSec:AddButton({
	Name = "Travel to Selected World",
	Icon = "send",
	Callback = function()
		if Network and Network.travel_world and Network.travel_world.fire then
			pcall(Network.travel_world.fire, selectedWorldIdx)
			Window:Notify({ Title = "World Travel", Text = "Телепорт в мир #" .. selectedWorldIdx, Type = "info" })
		end
	end,
})

-- ===================================================================== --
--                        TAB 2: BOSSES & DODGE                          --
-- ===================================================================== --
local BossLeft = BossTab:Column("left")
local BossRight = BossTab:Column("right")

local DodgeSec = BossLeft:CreateSection({ Name = "Auto Dodge (All Attacks)", Icon = "shield", Collapsible = true })

DodgeSec:AddToggle({
	Name = "Auto Dodge All Attacks",
	Description = "Мгновенно уходит из всех красных зон, кругов и шахматных плит",
	Default = false,
	Callback = function(state)
		autoDodge = state
	end,
})

DodgeSec:AddToggle({
	Name = "Keep Distance from Mobs (Melee)",
	Description = "Постоянно держит персонажа в стороне от мобов",
	Default = true,
	Callback = function(state)
		autoDodgeMelee = state
	end,
})

DodgeSec:AddToggle({
	Name = "Auto TP to Safe Zone (Lava)",
	Description = "При лаве на полу телепортирует в безопасную зону",
	Default = true,
	Callback = function(state)
		autoDodgeLavaSafe = state
	end,
})

DodgeSec:AddToggle({
	Name = "Return After Dodge",
	Description = "Возвращает обратно после окончания всех угроз",
	Default = true,
	Callback = function(state)
		returnAfterDodge = state
	end,
})

DodgeSec:AddSlider({
	Name = "Dodge Safe Margin",
	Min = 2,
	Max = 15,
	Default = 6,
	Suffix = " st",
	Callback = function(val)
		dodgeMargin = tonumber(val) or 6
	end,
})

local ColossusSec = BossLeft:CreateSection({ Name = "Shadow Colossus", Icon = "flame", Collapsible = true })

ColossusSec:AddToggle({
	Name = "Auto Shadow Colossus (Full AFK)",
	Description = "Сам запускает бой, бьёт вблизи, доджит атаки и жмёт Заново",
	Default = false,
	Callback = function(state)
		autoColossusFarm = state
		Window:Notify({
			Title = "Shadow Colossus",
			Text = state and "Автофарм Колосса запущен!" or "Остановлен",
			Type = state and "success" or "info",
		})
	end,
})

ColossusSec:AddButton({
	Name = "Start / Retry Colossus Now",
	Icon = "play",
	Primary = true,
	Callback = function()
		if Network and Network.colossus_enter and Network.colossus_enter.fire then
			pcall(Network.colossus_enter.fire)
			Window:Notify({ Title = "Shadow Colossus", Text = "Запуск боя...", Type = "info" })
		end
	end,
})

local AriseSec = BossRight:CreateSection({ Name = "Auto Arise", Icon = "ghost", Collapsible = true })

AriseSec:AddToggle({
	Name = "Auto Arise (In Range)",
	Description = "Автоматически поднимает боссов в радиусе 30",
	Default = false,
	Callback = function(state)
		autoArise = state
	end,
})

AriseSec:AddToggle({
	Name = "Auto Arise + TP to Boss",
	Description = "Телепортируется к трупу босса и поднимает его",
	Default = false,
	Callback = function(state)
		autoAriseTP = state
	end,
})

AriseSec:AddToggle({
	Name = "Return After Arise TP",
	Description = "Ждёт окончания шкалы Arise и возвращает обратно",
	Default = false,
	Callback = function(state)
		returnAfterAriseTP = state
	end,
})

AriseSec:AddButton({
	Name = "Arise Ready Bosses Now",
	Icon = "sparkles",
	Primary = true,
	Callback = function()
		local raised = scanAndArise(true)
		Window:Notify({
			Title = "Auto Arise",
			Text = raised > 0 and ("Попытка Arise отправлена (" .. raised .. ")") or "Нет готовых трупов боссов",
			Type = raised > 0 and "success" or "info",
		})
	end,
})

local BossTPSec = BossRight:CreateSection({ Name = "Boss Teleports", Icon = "crosshair", Collapsible = true })

BossTPSec:AddToggle({
	Name = "Auto TP to Alive Boss",
	Description = "Телепортируется к живому боссу для фарма",
	Default = false,
	Callback = function(state)
		autoTPToAliveBoss = state
	end,
})

BossTPSec:AddToggle({
	Name = "Only Target Elites / Bosses",
	Description = "Игнорировать обычных мобов при ТП",
	Default = true,
	Callback = function(state)
		onlyTargetElites = state
	end,
})

BossTPSec:AddToggle({
	Name = "Auto Join & TP World Boss",
	Description = "Автоматически заходит к мировому боссу при его появлении",
	Default = false,
	Callback = function(state)
		autoJoinWorldBoss = state
	end,
})

BossTPSec:AddButton({
	Name = "Join & TP to World Boss Now",
	Icon = "skull",
	Primary = true,
	Callback = function()
		if Network and Network.world_boss_join and Network.world_boss_join.fire then
			pcall(Network.world_boss_join.fire)
		end
		local wb = ReplicatedStorage:FindFirstChild("WorldBoss")
		local bx = wb and tonumber(wb:GetAttribute("boss_x")) or 0
		local bz = wb and tonumber(wb:GetAttribute("boss_z")) or 1500
		local hrp = getHRP()
		if hrp then
			hrp.CFrame = CFrame.new(bx, math.max(hrp.Position.Y, 4), bz + 20)
			hrp.AssemblyLinearVelocity = Vector3.zero
		end
		Window:Notify({ Title = "World Boss", Text = "Переход к мировому боссу!", Type = "info" })
	end,
})

-- ===================================================================== --
--                         TAB 3: GEAR & PRESETS                         --
-- ===================================================================== --
local PresetsLeft = PresetsTab:Column("left")
local PresetsRight = PresetsTab:Column("right")

local AutoPresetSec = PresetsLeft:CreateSection({ Name = "Smart Preset Auto-Updater", Icon = "sparkles", Collapsible = true })

AutoPresetSec:AddToggle({
	Name = "Auto Equip & Save on Drop",
	Description = "При выпадении лучшего предмета под билд надевает и сохраняет пресет",
	Default = false,
	Callback = function(state)
		autoUpdatePreset = state
		if state then
			activePresetIndex = detectCurrentPresetIndex()
			task.spawn(function()
				if isUpdatingPreset then
					return
				end
				isUpdatingPreset = true
				local updated = equipBestAndSavePreset(activePresetIndex)
				isUpdatingPreset = false
				if updated then
					Window:Notify({
						Title = "Smart Presets",
						Text = string.format("Preset %d (%s) обновлён и сохранён!", activePresetIndex, presetStatMap[activePresetIndex]),
						Type = "success",
					})
				end
			end)
		end
	end,
})

AutoPresetSec:AddDropdown({
	Name = "Preset 1 Build Stat",
	Options = { "power", "damage", "wins", "best", "health", "speed" },
	Default = "power",
	Callback = function(val)
		presetStatMap[1] = val
	end,
})

AutoPresetSec:AddDropdown({
	Name = "Preset 2 Build Stat",
	Options = { "power", "damage", "wins", "best", "health", "speed" },
	Default = "damage",
	Callback = function(val)
		presetStatMap[2] = val
	end,
})

AutoPresetSec:AddDropdown({
	Name = "Preset 3 Build Stat",
	Options = { "power", "damage", "wins", "best", "health", "speed" },
	Default = "wins",
	Callback = function(val)
		presetStatMap[3] = val
	end,
})

AutoPresetSec:AddDropdown({
	Name = "Preset 4 Build Stat",
	Options = { "power", "damage", "wins", "best", "health", "speed" },
	Default = "best",
	Callback = function(val)
		presetStatMap[4] = val
	end,
})

local PresetActionsSec = PresetsLeft:CreateSection({ Name = "Quick Switch & Update", Icon = "layers", Collapsible = true })

local function switchPreset(idx: number)
	activePresetIndex = idx
	if Network and Network.load_preset and Network.load_preset.fire then
		pcall(Network.load_preset.fire, idx)
	end
	if autoUpdatePreset then
		task.delay(0.45, function()
			if not running or isUpdatingPreset then
				return
			end
			isUpdatingPreset = true
			local updated = equipBestAndSavePreset(idx)
			isUpdatingPreset = false
			if updated then
				Window:Notify({
					Title = "Smart Presets",
					Text = string.format("Preset %d (%s) обновлён!", idx, presetStatMap[idx]),
					Type = "success",
				})
			end
		end)
	end
end

PresetActionsSec:AddButton({
	Name = "Load Preset 1",
	Icon = "zap",
	Callback = function()
		switchPreset(1)
		Window:Notify({ Title = "Presets", Text = "Надет Preset 1 (" .. presetStatMap[1] .. ")", Type = "info" })
	end,
})

PresetActionsSec:AddButton({
	Name = "Load Preset 2",
	Icon = "swords",
	Callback = function()
		switchPreset(2)
		Window:Notify({ Title = "Presets", Text = "Надет Preset 2 (" .. presetStatMap[2] .. ")", Type = "info" })
	end,
})

PresetActionsSec:AddButton({
	Name = "Load Preset 3",
	Icon = "trophy",
	Callback = function()
		switchPreset(3)
		Window:Notify({ Title = "Presets", Text = "Надет Preset 3 (" .. presetStatMap[3] .. ")", Type = "info" })
	end,
})

PresetActionsSec:AddButton({
	Name = "Load Preset 4",
	Icon = "star",
	Callback = function()
		switchPreset(4)
		Window:Notify({ Title = "Presets", Text = "Надет Preset 4 (" .. presetStatMap[4] .. ")", Type = "info" })
	end,
})

PresetActionsSec:AddButton({
	Name = "Upgrade & Save All Presets",
	Icon = "save",
	Primary = true,
	Callback = function()
		if isUpdatingPreset then
			return
		end
		task.spawn(function()
			isUpdatingPreset = true
			local origIdx = detectCurrentPresetIndex()
			local total = math.max(3, #getPresetsData())
			for i = 1, math.min(4, total) do
				if not running then
					break
				end
				if Network and Network.load_preset and Network.load_preset.fire then
					pcall(Network.load_preset.fire, i)
					task.wait(0.3)
				end
				equipBestAndSavePreset(i, true)
				task.wait(0.2)
			end
			if running and Network and Network.load_preset and Network.load_preset.fire then
				pcall(Network.load_preset.fire, origIdx)
				activePresetIndex = origIdx
			end
			isUpdatingPreset = false
			Window:Notify({ Title = "Smart Presets", Text = "Все пресеты обновлены и сохранены!", Type = "success" })
		end)
	end,
})

local ContextPresetSec = PresetsRight:CreateSection({ Name = "Context Auto-Switch", Icon = "repeat", Collapsible = true })

ContextPresetSec:AddToggle({
	Name = "Auto Preset on Training Pad",
	Description = "На тренажёрке ставит пресет на Power, при выходе возвращает",
	Default = false,
	Callback = function(state)
		autoPresetOnTraining = state
		if not state and currentContextMode == "training" then
			currentContextMode = "none"
		end
	end,
})

ContextPresetSec:AddToggle({
	Name = "Auto Preset in Wins Room",
	Description = "В зоне побед между стадиями ставит пресет на Wins, при выходе возвращает",
	Default = false,
	Callback = function(state)
		autoPresetOnWinsRoom = state
		if not state and currentContextMode == "wins" then
			currentContextMode = "none"
		end
	end,
})

ContextPresetSec:AddDropdown({
	Name = "Training (Power) Preset",
	Options = { "1", "2", "3", "4" },
	Default = "1",
	Callback = function(val)
		trainingPresetIdx = tonumber(val) or 1
	end,
})

ContextPresetSec:AddDropdown({
	Name = "Wins Room Preset",
	Options = { "1", "2", "3", "4" },
	Default = "3",
	Callback = function(val)
		winsRoomPresetIdx = tonumber(val) or 3
	end,
})

ContextPresetSec:AddDropdown({
	Name = "Return Preset (On Exit)",
	Options = { "Previous", "1", "2", "3", "4" },
	Default = "Previous",
	Callback = function(val)
		returnPresetMode = val
	end,
})

local AutoDeleteSec = PresetsRight:CreateSection({ Name = "Auto Delete & Merge", Icon = "trash-2", Collapsible = true })

AutoDeleteSec:AddMultiDropdown({
	Name = "Rarities to Delete",
	Options = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Abyssal" },
	Max = 7,
	Callback = function(selectedList)
		table.clear(selectedDeleteRarities)
		for _, r in ipairs(selectedList) do
			selectedDeleteRarities[r] = true
		end
	end,
})

AutoDeleteSec:AddToggle({
	Name = "Protect Equipped & Preset Items",
	Description = "Не удалять надетые и сохранённые в пресетах вещи",
	Default = true,
	Callback = function(state)
		protectPresetAndEquipped = state
	end,
})

AutoDeleteSec:AddToggle({
	Name = "Auto Delete on Drop",
	Description = "Автоматически удаляет выбранные редкости при выпадении",
	Default = false,
	Callback = function(state)
		autoDeleteOnDrop = state
		if state then
			task.spawn(function()
				local deleted = deleteSelectedRarityItems()
				if deleted > 0 then
					Window:Notify({ Title = "Auto Delete", Text = "Удалено типов предметов: " .. deleted, Type = "info" })
				end
			end)
		end
	end,
})

AutoDeleteSec:AddButton({
	Name = "Delete Selected Rarities Now",
	Icon = "trash-2",
	Primary = true,
	Callback = function()
		local deleted = deleteSelectedRarityItems()
		Window:Notify({
			Title = "Auto Delete",
			Text = deleted > 0 and ("Удалено типов предметов: " .. deleted) or "Нет подходящих предметов",
			Type = deleted > 0 and "success" or "info",
		})
	end,
})

AutoDeleteSec:AddToggle({
	Name = "Auto Merge All Items",
	Description = "Автоматически сливает дубликаты предметов в звёзды",
	Default = false,
	Callback = function(state)
		autoMergeItems = state
	end,
})

AutoDeleteSec:AddToggle({
	Name = "Auto Merge All Elites",
	Description = "Автоматически сливает дубликаты элиток в звёзды",
	Default = false,
	Callback = function(state)
		autoMergeElites = state
	end,
})

AutoDeleteSec:AddButton({
	Name = "Merge Items & Elites + Equip Best Elites",
	Icon = "sparkles",
	Callback = function()
		if Network then
			if Network.merge_all_items and Network.merge_all_items.fire then
				pcall(Network.merge_all_items.fire)
			end
			if Network.merge_all_elites and Network.merge_all_elites.fire then
				pcall(Network.merge_all_elites.fire)
			end
			if Network.equip_best_elites and Network.equip_best_elites.fire then
				task.delay(0.3, function()
					pcall(Network.equip_best_elites.fire)
				end)
			end
			Window:Notify({ Title = "Merge", Text = "Слияние и экипировка выполнены!", Type = "success" })
		end
	end,
})

local function onInventoryChanged()
	if not running then
		return
	end
	task.defer(function()
		if not running then
			return
		end
		if autoMergeItems and Network and Network.merge_all_items and Network.merge_all_items.fire then
			pcall(Network.merge_all_items.fire)
			task.wait(0.2)
		end
		if autoDeleteOnDrop then
			deleteSelectedRarityItems()
		end
		if autoUpdatePreset and not isUpdatingPreset and currentContextMode == "none" then
			isUpdatingPreset = true
			task.wait(0.25)
			if currentContextMode == "none" then
				local idx = detectCurrentPresetIndex()
				activePresetIndex = idx
				local updated = equipBestAndSavePreset(idx)
				if updated then
					Window:Notify({
						Title = "Smart Presets",
						Text = string.format("Новый лучший предмет! Preset %d (%s) сохранён", idx, presetStatMap[idx]),
						Type = "success",
					})
				end
			end
			isUpdatingPreset = false
		end
	end)
end

local function onElitesChanged()
	if not running or not autoMergeElites then
		return
	end
	task.defer(function()
		if Network and Network.merge_all_elites and Network.merge_all_elites.fire then
			pcall(Network.merge_all_elites.fire)
		end
	end)
end

table.insert(extraConnections, LocalPlayer:GetAttributeChangedSignal("items"):Connect(onInventoryChanged))
table.insert(extraConnections, LocalPlayer:GetAttributeChangedSignal("elites"):Connect(onElitesChanged))

-- ===================================================================== --
--                       TAB 4: EXPLOITS & MISC                          --
-- ===================================================================== --
local MiscLeft = MiscTab:Column("left")
local MiscRight = MiscTab:Column("right")

local GhostSec = MiscLeft:CreateSection({ Name = "Ghost (Underground) & Movement", Icon = "eye-off", Collapsible = true })

GhostSec:AddToggle({
	Name = "Ghost Mode (Underground)",
	Description = "Прячет твоё тело под землю от других игроков",
	Default = false,
	Callback = function(state)
		setGhostMode(state)
		Window:Notify({
			Title = "Ghost Mode",
			Text = state and "Персонаж скрыт под землёй!" or "Ghost выключен",
			Type = state and "success" or "info",
		})
	end,
})

GhostSec:AddSlider({
	Name = "Ghost Underground Depth",
	Min = 5,
	Max = 25,
	Default = 10,
	Suffix = " st",
	Callback = function(val)
		ghostDepth = tonumber(val) or 10
	end,
})

GhostSec:AddToggle({
	Name = "Custom WalkSpeed",
	Default = false,
	Callback = function(state)
		customSpeedEnabled = state
		local char = LocalPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not state and hum then
			hum.WalkSpeed = 16
		end
	end,
})

GhostSec:AddSlider({
	Name = "WalkSpeed",
	Min = 16,
	Max = 150,
	Default = 45,
	Suffix = " ws",
	Callback = function(val)
		customSpeedValue = tonumber(val) or 45
	end,
})

GhostSec:AddToggle({
	Name = "Infinite Jump",
	Default = false,
	Callback = function(state)
		infiniteJumpEnabled = state
	end,
})

GhostSec:AddToggle({
	Name = "Noclip",
	Default = false,
	Callback = function(state)
		noclipEnabled = state
	end,
})

local UnlocksSec = MiscRight:CreateSection({ Name = "Client Unlocks (Attributes)", Icon = "key", Collapsible = true })

UnlocksSec:AddToggle({
	Name = "Unlock OP Auto Clicker",
	Description = "Ставит auto_clicker_op_owned = true",
	Default = false,
	Callback = function(state)
		if state then
			setAndProtectAttr("auto_clicker_op_owned", true, true)
			Window:Notify({ Title = "Attributes", Text = "OP Auto Clicker разблокирован", Type = "success" })
		else
			removeProtectedAttr("auto_clicker_op_owned")
			LocalPlayer:SetAttribute("auto_clicker_op_owned", false)
		end
	end,
})

UnlocksSec:AddDropdown({
	Name = "Auto Clicker Mode",
	Options = { "op", "free", "off" },
	Default = tostring(LocalPlayer:GetAttribute("auto_clicker") or "off"),
	Callback = function(val)
		setAndProtectAttr("auto_clicker", val, true)
		if Network and Network.set_auto_clicker and Network.set_auto_clicker.fire then
			pcall(Network.set_auto_clicker.fire, val)
		end
		Window:Notify({ Title = "Auto Clicker", Text = "Режим: " .. tostring(val), Type = "info" })
	end,
})

UnlocksSec:AddToggle({
	Name = "Unlock Auto Rebirth",
	Description = "Ставит auto_rebirth_owned = true",
	Default = false,
	Callback = function(state)
		if state then
			setAndProtectAttr("auto_rebirth_owned", true, true)
			Window:Notify({ Title = "Attributes", Text = "Auto Rebirth разблокирован", Type = "success" })
		else
			removeProtectedAttr("auto_rebirth_owned")
			LocalPlayer:SetAttribute("auto_rebirth_owned", false)
		end
	end,
})

UnlocksSec:AddToggle({
	Name = "Enable Auto Rebirth (Attr)",
	Description = "Ставит auto_rebirth = true",
	Default = false,
	Callback = function(state)
		if state then
			setAndProtectAttr("auto_rebirth", true, true)
		else
			removeProtectedAttr("auto_rebirth")
			LocalPlayer:SetAttribute("auto_rebirth", false)
		end
	end,
})

UnlocksSec:AddToggle({
	Name = "Protect Attributes from Reset",
	Description = "Возвращает значения при сбросе игрой",
	Default = true,
	Callback = function(state)
		protectAttributes = state
	end,
})

UnlocksSec:AddButton({
	Name = "Unlock All Client Passes",
	Icon = "sparkles",
	Primary = true,
	Callback = function()
		setAndProtectAttr("auto_clicker_op_owned", true, true)
		setAndProtectAttr("auto_clicker", "op", true)
		setAndProtectAttr("auto_rebirth_owned", true, true)
		Window:Notify({ Title = "Moro Elite", Text = "Все клиентские пассы активированы!", Type = "success" })
	end,
})

local EditorSec = MiscRight:CreateSection({ Name = "Custom Attribute Editor", Icon = "wrench", Collapsible = true })
local customAttrName = ""
local customAttrVal = ""
local protectCustom = true

EditorSec:AddTextbox({
	Name = "Attribute Name",
	Placeholder = "например: auto_clicker_op_owned",
	Callback = function(val)
		customAttrName = val
	end,
})

EditorSec:AddTextbox({
	Name = "Attribute Value",
	Placeholder = "true / false / число / строка",
	Callback = function(val)
		customAttrVal = val
	end,
})

EditorSec:AddToggle({
	Name = "Lock Custom Attribute",
	Default = true,
	Callback = function(state)
		protectCustom = state
	end,
})

EditorSec:AddButton({
	Name = "Apply Attribute",
	Icon = "check",
	Primary = true,
	Callback = function()
		local name = customAttrName:match("^%s*(.-)%s*$") or ""
		if name == "" then
			Window:Notify({ Title = "Ошибка", Text = "Введи имя атрибута", Type = "warning" })
			return
		end
		local parsed = parseAttrValue(customAttrVal)
		setAndProtectAttr(name, parsed, protectCustom)
		Window:Notify({
			Title = "Attribute Set",
			Text = string.format("%s = %s", name, tostring(parsed)),
			Type = "success",
		})
	end,
})
-- ===================================================================== --
--                           BACKGROUND LOOPS                            --
-- ===================================================================== --
-- Infinite Jump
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

-- WalkSpeed & Noclip
table.insert(extraConnections, RunService.Stepped:Connect(function()
	if not running then
		return
	end
	local char = LocalPlayer.Character
	if not char then
		return
	end
	if customSpeedEnabled then
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum and hum.WalkSpeed ~= customSpeedValue then
			hum.WalkSpeed = customSpeedValue
		end
	end
	if noclipEnabled then
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") and part.CanCollide then
				part.CanCollide = false
			end
		end
	end
end))

-- Auto Attack (Mobs / Stage Bosses / World Boss)
task.spawn(function()
	local worldBossFirstId = (SharedConfig and SharedConfig.world_boss and tonumber(SharedConfig.world_boss.first_id)) or 65000
	while running do
		local strikeMobs = autoAttackEnabled and selectedAttackTargets["Regular Mobs"] == true
		local strikeStageBosses = autoAttackEnabled and selectedAttackTargets["Stage Bosses"] == true
		local strikeWorldBoss = autoAttackEnabled and selectedAttackTargets["World Boss"] == true
		local anyActive = strikeMobs or strikeStageBosses or strikeWorldBoss
		if anyActive and Network and Network.strike and Network.strike.fire then
			-- 1. Обычные мобы и боссы стадий
			if (strikeMobs or strikeStageBosses) and MobRenderer and MobRenderer.all then
				local ok, mobs = pcall(MobRenderer.all)
				if ok and type(mobs) == "table" then
					for _, mob in pairs(mobs) do
						if not running or not autoAttackEnabled then
							break
						end
						local state = mob.state
						if state and state:GetAttribute("alive") ~= false and state:GetAttribute("raise") == nil and mob.id then
							local isBoss = state:GetAttribute("elite") == true
							if (isBoss and strikeStageBosses) or (not isBoss and strikeMobs) then
								pcall(Network.strike.fire, mob.id)
							end
						end
					end
				end
			end

			-- 2. World Boss (спавнится каждые ~8 мин)
			if strikeWorldBoss then
				local wb = ReplicatedStorage:FindFirstChild("WorldBoss")
				if wb and wb:GetAttribute("phase") == "fight" then
					if wb:GetAttribute("guarded") == true then
						local guardsStr = tostring(wb:GetAttribute("guards") or "")
						local gIdx = 0
						for _, valStr in ipairs(string.split(guardsStr, ",")) do
							gIdx += 1
							if (tonumber(valStr) or 0) > 0 then
								pcall(Network.strike.fire, worldBossFirstId + gIdx)
							end
						end
					else
						pcall(Network.strike.fire, worldBossFirstId)
					end
				end
			end

			local intervalSec = math.max(0.02, 0.52 - strikeSpeedLevel * 0.05)
			task.wait(intervalSec)
		else
			task.wait(0.3)
		end
	end
end)

-- Auto Join World Boss
task.spawn(function()
	while running do
		if autoJoinWorldBoss then
			local wb = ReplicatedStorage:FindFirstChild("WorldBoss")
			if wb and wb:GetAttribute("phase") == "fight" then
				local endsAt = tonumber(wb:GetAttribute("ends_at")) or 0
				if endsAt > 0 and endsAt ~= lastWorldBossEndAt then
					lastWorldBossEndAt = endsAt
					if Network and Network.world_boss_join and Network.world_boss_join.fire then
						pcall(Network.world_boss_join.fire)
					end
					task.wait(0.4)
					local bx = tonumber(wb:GetAttribute("boss_x")) or 0
					local bz = tonumber(wb:GetAttribute("boss_z")) or 1500
					local hrp = getHRP()
					if hrp then
						hrp.CFrame = CFrame.new(bx, math.max(hrp.Position.Y, 4), bz + 20)
						hrp.AssemblyLinearVelocity = Vector3.zero
					end
					Window:Notify({ Title = "World Boss", Text = "Авто-вход на мирового босса!", Type = "info" })
				end
			end
			task.wait(2)
		else
			task.wait(2)
		end
	end
end)

-- Continuous Melee Keep-Away (держит персонажа в стороне от мобов)
task.spawn(function()
	while running do
		local keepAway = (autoDodge and autoDodgeMelee) or autoProgress
		if keepAway and MobRenderer and MobRenderer.all and (not activeSafeZone or os.clock() >= activeSafeZone.untilTime) then
			local hrp = getHRP()
			if hrp then
				local ok, mobs = pcall(MobRenderer.all)
				if ok and type(mobs) == "table" then
					local hrpXZ = flatVec(hrp.Position)
					local threatPos: Vector3? = nil
					local threatSafeDist = 0
					local closestDist = math.huge

					for _, mob in pairs(mobs) do
						local state = mob.state
						if state and state:GetAttribute("alive") ~= false and state:GetAttribute("raise") == nil then
							local mPos: Vector3? = mob.position
							if mob.model and mob.model.root then
								mPos = mob.model.root.Position
							end
							if typeof(mPos) == "Vector3" then
								local mobXZ = flatVec(mPos)
								local dist = (hrpXZ - mobXZ).Magnitude
								local mobRad = (mob.kind and tonumber(mob.kind.radius)) or 2
								local safeDist = mobRad + 4 + dodgeMargin
								if dist < safeDist and dist < closestDist then
									closestDist = dist
									threatPos = mobXZ
									threatSafeDist = safeDist
								end
							end
						end
					end

					if threatPos then
						local delta = hrpXZ - threatPos
						local baseDir = if delta.Magnitude > 0.05 then delta.Unit else Vector3.new(1, 0, 0)
						local stepDist = threatSafeDist + 3
						local chosenXZ: Vector3? = nil
						local angles = { 0, 45, -45, 90, -90, 135, -135, 180 }
						for _, deg in ipairs(angles) do
							local rad = math.rad(deg)
							local c = math.cos(rad)
							local s = math.sin(rad)
							local dir = Vector3.new(baseDir.X * c - baseDir.Z * s, 0, baseDir.X * s + baseDir.Z * c)
							local candXZ = threatPos + dir * stepDist
							if not isPointUnsafe(candXZ, dodgeMargin, nil, hrp.Position) then
								chosenXZ = candXZ
								break
							end
						end
						if chosenXZ then
							local safeY = if not isGhost then (raycastGroundY(chosenXZ.X, hrp.Position.Y, chosenXZ.Z) or hrp.Position.Y) else hrp.Position.Y
							hrp.CFrame = CFrame.new(chosenXZ.X, safeY, chosenXZ.Z) * hrp.CFrame.Rotation
							hrp.AssemblyLinearVelocity = Vector3.zero
						end
					end
				end
			end
			task.wait(0.1)
		else
			task.wait(0.3)
		end
	end
end)

-- Auto Shadow Colossus (Full AFK)
task.spawn(function()
	while running do
		if autoColossusFarm and StageLayout and StageLayout.COLOSSUS then
			local inColossus = LocalPlayer:GetAttribute("colossus_in")
			if inColossus == nil then
				-- В лобби или на экране результатов: ждём немного и запускаем заново
				task.wait(1.2)
				if running and autoColossusFarm and LocalPlayer:GetAttribute("colossus_in") == nil then
					if Network and Network.colossus_enter and Network.colossus_enter.fire then
						pcall(Network.colossus_enter.fire)
					end
					task.wait(2.0)
				end
			else
				local hrp = getHRP()
				if hrp then
					-- Проверка на камни (Gorrath gimmick: "GET ON A ROCK!")
					local rockTarget: Vector3? = nil
					local rawRocks = LocalPlayer:GetAttribute("colossus_rocks")
					if type(rawRocks) == "string" and #rawRocks > 0 then
						local nowSrv = workspace:GetServerTimeNow()
						for entry in string.gmatch(rawRocks, "[^;]+") do
							local rx, rz, _rr, rUntil = string.match(entry, "^([%-%d%.]+),([%-%d%.]+),(%d+),([%d%.]+)$")
							local ux = tonumber(rx)
							local uz = tonumber(rz)
							local ut = tonumber(rUntil)
							if ux and uz and ut and ut > nowSrv then
								rockTarget = Vector3.new(ux, hrp.Position.Y, uz)
								break
							end
						end
					end

					if rockTarget and (flatVec(hrp.Position) - flatVec(rockTarget)).Magnitude > 3 then
						hrp.CFrame = CFrame.new(rockTarget.X, math.max(hrp.Position.Y, 6), rockTarget.Z)
						hrp.AssemblyLinearVelocity = Vector3.zero
					elseif MobRenderer and MobRenderer.all then
						local ok, mobs = pcall(MobRenderer.all)
						if ok and type(mobs) == "table" then
							for _, mob in pairs(mobs) do
								if not running or not autoColossusFarm then
									break
								end
								local state = mob.state
								if state and state:GetAttribute("alive") ~= false and mob.id then
									-- Держимся в close_reach (<= 18 студов) только когда нет активных угроз и плит
									if activeDodges == 0 and #activeHazards == 0 and #getHotPlates() == 0 and not rockTarget then
										local mPos: Vector3? = mob.position
										if mob.model and mob.model.root then
											mPos = mob.model.root.Position
										end
										if typeof(mPos) == "Vector3" then
											local delta = flatVec(hrp.Position) - flatVec(mPos)
											if delta.Magnitude > 18 then
												local dir = if delta.Magnitude > 0.1 then delta.Unit else Vector3.new(0, 0, -1)
												local closeXZ = flatVec(mPos) + dir * 15
												if not isPointUnsafe(closeXZ, dodgeMargin) then
													hrp.CFrame = CFrame.new(closeXZ.X, hrp.Position.Y, closeXZ.Z) * hrp.CFrame.Rotation
													hrp.AssemblyLinearVelocity = Vector3.zero
												end
											end
										end
									end
									if Network and Network.strike and Network.strike.fire then
										pcall(Network.strike.fire, mob.id)
									end
								end
							end
						end
					end
				end
				task.wait(math.max(0.05, 0.52 - strikeSpeedLevel * 0.05))
			end
		else
			task.wait(0.5)
		end
	end
end)

-- Auto Progress Stages (заходит на арену с 1-го доступного стейджа -> бьёт мобов издалека и доджит -> забирает победы в конце)
task.spawn(function()
	local sawAliveInStage: number? = nil
	while running do
		if autoProgress and StageLayout and SharedConfig and SharedConfig.worlds then
			local hrp = getHRP()
			if hrp then
				local worldIdx = tonumber(StageLayout.WORLD) or 1
				local worldCfg = SharedConfig.worlds[worldIdx]
				local worldOpen = tonumber(LocalPlayer:GetAttribute("world_open")) or 1
				local stageCleared = tonumber(LocalPlayer:GetAttribute("stage_cleared")) or 0

				if worldCfg and stageCleared >= (worldCfg.last_stage or 9999) and worldOpen > worldIdx then
					if Network and Network.travel_world and Network.travel_world.fire then
						pcall(Network.travel_world.fire, worldIdx + 1)
						sawAliveInStage = nil
						task.wait(3)
						continue
					end
				end

				if worldCfg then
					local firstStage = worldCfg.first_stage or 1
					local lastStage = worldCfg.last_stage or math.max(firstStage, stageCleared + 1)
					local targetStage = math.clamp(stageCleared + 1, firstStage, lastStage)
					local curArena = StageLayout.arena_at and StageLayout.arena_at(hrp.Position)

					local aliveInStage = 0
					if curArena == targetStage and MobRenderer and MobRenderer.all then
						local ok, mobs = pcall(MobRenderer.all)
						if ok and type(mobs) == "table" then
							for _, mob in pairs(mobs) do
								local state = mob.state
								if state and state:GetAttribute("alive") ~= false and state:GetAttribute("raise") == nil then
									aliveInStage += 1
								end
							end
						end
						if aliveInStage > 0 then
							sawAliveInStage = targetStage
						end
					end

					if (stageCleared >= targetStage or (curArena == targetStage and sawAliveInStage == targetStage and aliveInStage == 0)) and StageLayout.wins_room_center then
						-- Все мобы стадии убиты: заходим в комнату побед забрать победы и открыть следующую
						local winsPos = StageLayout.wins_room_center(targetStage)
						if typeof(winsPos) == "Vector3" and (flatVec(hrp.Position) - flatVec(winsPos)).Magnitude > 6 then
							hrp.CFrame = CFrame.new(winsPos.X, hrp.Position.Y, winsPos.Z)
							hrp.AssemblyLinearVelocity = Vector3.zero
						end
					elseif curArena ~= targetStage and StageLayout.top_z and StageLayout.locked_z then
						-- Заходим в комнату стадии (безопасно у входа, не в толпе мобов)
						sawAliveInStage = nil
						local topZ = StageLayout.top_z(targetStage)
						local lockZ = StageLayout.locked_z(targetStage)
						local entryZ = topZ - math.min(12, math.abs(topZ - lockZ) * 0.25)
						hrp.CFrame = CFrame.new(0, hrp.Position.Y, entryZ)
						hrp.AssemblyLinearVelocity = Vector3.zero
					elseif MobRenderer and MobRenderer.all and Network and Network.strike and Network.strike.fire then
						-- Бьём живых мобов стадии дистанционно, оставаясь в стороне
						local ok, mobs = pcall(MobRenderer.all)
						if ok and type(mobs) == "table" then
							for _, mob in pairs(mobs) do
								if not running or not autoProgress then
									break
								end
								local state = mob.state
								if state and state:GetAttribute("alive") ~= false and state:GetAttribute("raise") == nil and mob.id then
									pcall(Network.strike.fire, mob.id)
								end
							end
						end
					end
				end
			end
			task.wait(math.max(0.05, 0.52 - strikeSpeedLevel * 0.05))
		else
			sawAliveInStage = nil
			task.wait(0.5)
		end
	end
end)

-- Auto Arise и Auto TP к боссу
task.spawn(function()
	while running do
		if autoArise or autoAriseTP then
			pcall(scanAndArise, autoAriseTP)
			task.wait(0.25)
		else
			task.wait(0.5)
		end
	end
end)

task.spawn(function()
	while running do
		if autoTPToAliveBoss and MobRenderer and MobRenderer.all then
			local hrp = getHRP()
			if hrp then
				local ok, mobs = pcall(MobRenderer.all)
				if ok and type(mobs) == "table" then
					local bestPos: Vector3? = nil
					local bestDist = math.huge
					for _, mob in pairs(mobs) do
						local state = mob.state
						if state and state:GetAttribute("alive") ~= false and state:GetAttribute("raise") == nil then
							local isElite = state:GetAttribute("elite") == true
							if not onlyTargetElites or isElite then
								local mPos: Vector3? = mob.position
								if mob.model and mob.model.root then
									mPos = mob.model.root.Position
								end
								if typeof(mPos) == "Vector3" then
									local d = (mPos - hrp.Position).Magnitude
									if d < bestDist then
										bestDist = d
										bestPos = mPos
									end
								end
							end
						end
					end
					if bestPos and bestDist > 12 then
						hrp.CFrame = CFrame.new(bestPos + Vector3.new(0, 2, 4))
						hrp.AssemblyLinearVelocity = Vector3.zero
					end
				end
			end
			task.wait(0.35)
		else
			task.wait(0.5)
		end
	end
end)

-- Context Auto-Switch (Training Pad & Wins Room)
local function isInWinsRoom(pos: Vector3): boolean
	if not StageLayout or StageLayout.TOWER or StageLayout.COLOSSUS then
		return false
	end
	if StageLayout.in_rift and StageLayout.in_rift(pos) then
		return false
	end
	if StageLayout.in_dungeon and StageLayout.in_dungeon(pos) then
		return false
	end
	if not (StageLayout.stage_at and StageLayout.wins_room_center and StageLayout.stage_size and StageLayout.SIZE) then
		return false
	end
	local s = StageLayout.stage_at(pos.Z)
	local center = StageLayout.wins_room_center(s)
	local sz = StageLayout.stage_size(s)
	local halfW = StageLayout.SIZE.half_width or 36
	local roomLen = (sz and sz.wins_room_length) or 32
	if typeof(center) == "Vector3" then
		return math.abs(pos.X) <= halfW and math.abs(pos.Z - center.Z) <= (roomLen / 2 + 2)
	end
	return false
end

task.spawn(function()
	while running do
		if autoPresetOnTraining or autoPresetOnWinsRoom then
			local hrp = getHRP()
			local inTraining = autoPresetOnTraining and ((tonumber(LocalPlayer:GetAttribute("training_pen")) or 0) > 0)
			local inWins = autoPresetOnWinsRoom and hrp ~= nil and isInWinsRoom(hrp.Position)

			local desiredMode = "none"
			local targetPreset: number? = nil
			if inWins then
				desiredMode = "wins"
				targetPreset = winsRoomPresetIdx
			elseif inTraining then
				desiredMode = "training"
				targetPreset = trainingPresetIdx
			end

			if desiredMode ~= currentContextMode then
				if desiredMode ~= "none" and targetPreset then
					if currentContextMode == "none" then
						savedBeforeContextPreset = detectCurrentPresetIndex()
					end
					currentContextMode = desiredMode
					if Network and Network.load_preset and Network.load_preset.fire then
						pcall(Network.load_preset.fire, targetPreset)
						activePresetIndex = targetPreset
					end
				elseif currentContextMode ~= "none" then
					currentContextMode = "none"
					local restoreIdx = tonumber(returnPresetMode) or savedBeforeContextPreset or detectCurrentPresetIndex()
					savedBeforeContextPreset = nil
					if restoreIdx and Network and Network.load_preset and Network.load_preset.fire then
						pcall(Network.load_preset.fire, restoreIdx)
						activePresetIndex = restoreIdx
					end
				end
			end
			task.wait(0.25)
		else
			task.wait(0.5)
		end
	end
end)

-- Auto Click & Rebirth
task.spawn(function()
	while running do
		if autoClickRemote and Network and Network.click and Network.click.fire then
			pcall(Network.click.fire)
			task.wait(math.max(0.125, clickIntervalMs / 1000))
		else
			task.wait(0.2)
		end
	end
end)

task.spawn(function()
	while running do
		if autoRebirthRemote and Network and Network.rebirth and Network.rebirth.fire then
			pcall(Network.rebirth.fire)
			task.wait(1.5)
		else
			task.wait(0.5)
		end
	end
end)

-- Gifts, Daily & Quests
task.spawn(function()
	while running do
		if autoClaimGifts then
			local rawGifts = LocalPlayer:GetAttribute("gifts")
			if type(rawGifts) == "string" and #rawGifts > 0 then
				local ok, parsed = pcall(HttpService.JSONDecode, HttpService, rawGifts)
				if ok and type(parsed) == "table" and Network and Network.claim_gift and Network.claim_gift.fire then
					local now = os.time()
					for tier, info in pairs(parsed) do
						if type(info) == "table" and (tonumber(info.ready_at) or math.huge) <= now then
							pcall(Network.claim_gift.fire, tier)
						end
					end
				end
			end
		end

		if autoClaimDaily and LocalPlayer:GetAttribute("daily_ready") == true then
			if Network and Network.claim_daily and Network.claim_daily.fire then
				pcall(Network.claim_daily.fire)
			end
		end

		if autoClaimQuests and Network and Network.claim_quest and Network.claim_quest.fire and SharedConfig and SharedConfig.quests then
			local rawQuests = LocalPlayer:GetAttribute("quests")
			if type(rawQuests) == "string" and #rawQuests > 0 then
				local ok, qData = pcall(HttpService.JSONDecode, HttpService, rawQuests)
				if ok and type(qData) == "table" then
					for _, isWeekly in ipairs({ false, true }) do
						local bucketKey = if isWeekly then "weekly" else "daily"
						local bucket = qData[bucketKey]
						local cfgList = SharedConfig.quests[bucketKey]
						if type(bucket) == "table" and type(cfgList) == "table" then
							local prog = if type(bucket.progress) == "table" then bucket.progress else {}
							local claimed = if type(bucket.claimed) == "table" then bucket.claimed else {}
							for _, qCfg in ipairs(cfgList) do
								local qId = qCfg.id
								local goal = tonumber(qCfg.goal) or 0
								if qId and not claimed[qId] and (tonumber(prog[qId]) or 0) >= goal then
									pcall(Network.claim_quest.fire, isWeekly, qId)
								end
							end
						end
					end
				end
			end
		end

		task.wait(3)
	end
end)

-- ===================================================================== --
--                          PROFILE & SETTINGS                           --
-- ===================================================================== --
local ProfileSec = Window:GetProfileTab():Column("left"):CreateSection({ Name = "Session Stats", Icon = "activity" })
ProfileSec:AddStat({
	Name = "Auto Clicker",
	Get = function()
		return tostring(LocalPlayer:GetAttribute("auto_clicker") or "off")
	end,
})
ProfileSec:AddStat({
	Name = "Ghost Mode",
	Get = function()
		return isGhost and '<font color="#3CDC82">ON</font>' or "off"
	end,
})
ProfileSec:AddStat({
	Name = "Active Preset",
	Get = function()
		local idx = detectCurrentPresetIndex()
		return string.format("Preset %d (%s)", idx, presetStatMap[idx] or "?")
	end,
})
ProfileSec:AddStat({
	Name = "Highest Stage",
	Get = function()
		return tostring(LocalPlayer:GetAttribute("highest_stage") or 0)
	end,
})
ProfileSec:AddStat({
	Name = "Arise Misses",
	Get = function()
		return tostring(LocalPlayer:GetAttribute("arise_misses") or 0)
	end,
})
ProfileSec:AddStat({
	Name = "Rebirths",
	Get = function()
		return tostring(LocalPlayer:GetAttribute("rebirths") or 0)
	end,
})
ProfileSec:AddStat({
	Name = "Wins",
	Get = function()
		return tostring(LocalPlayer:GetAttribute("wins") or 0)
	end,
})

Window:AddSettingsTab()

_G.__MoroAttrHubCleanup = function()
	running = false
	if isGhost then
		pcall(setGhostMode, false)
	end
	if type(bossAttackUnsub) == "function" then
		pcall(bossAttackUnsub)
	end
	if type(mobAttackUnsub) == "function" then
		pcall(mobAttackUnsub)
	end
	for _, conn in ipairs(extraConnections) do
		if conn.Connected then
			conn:Disconnect()
		end
	end
	table.clear(extraConnections)
	for name, conn in pairs(attrConnections) do
		if conn.Connected then
			conn:Disconnect()
		end
		attrConnections[name] = nil
	end
end