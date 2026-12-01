-- NpcService: Bowski and Nose Guy as lobby NPCs.
--
-- They are single MeshParts, not rigged characters, so there are no
-- limbs to animate. All motion is CFrame updates on the anchored part:
-- waypoint wandering, an idle hop-bob, and facing nearby players.
-- Bowski wanders a ring around the plaza and sometimes chases a nearby
-- player for a few seconds. Nose Guy stays near his barber stall.
-- Clicking either one gets a joke line; clicking Bowski may earn a
-- slap back (those are the rules).
--
-- The part's base rotation (the -90-degree X rotation that stands the
-- Z-up mesh upright) is captured at startup and preserved, so yawing
-- never tips the model over.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local NpcService = {}

local ragdoll = nil
local sounds = nil

local npcs = {} -- [name] = npc state

local function yawTo(from, to)
	-- Yaw (radians) that faces `from` toward `to`, so the model's face
	-- (its local +Y, which the upright rotation points at world -Z)
	-- looks at the target.
	local dx = to.X - from.X
	local dz = to.Z - from.Z
	return math.atan2(-dx, -dz)
end

local function lerpAngle(a, b, t)
	-- Shortest-arc lerp between two angles.
	local diff = (b - a) % (math.pi * 2)
	if diff > math.pi then
		diff = diff - math.pi * 2
	end
	return a + diff * t
end

local function randomPointInRing(minRadius, maxRadius)
	local angle = math.random() * math.pi * 2
	local radius = minRadius + math.random() * (maxRadius - minRadius)
	return Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
end

local function makeSpeechGui(part)
	local gui = Instance.new("BillboardGui")
	gui.Name = "NpcSpeech"
	gui.Size = UDim2.new(8, 0, 2, 0)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 4.5, 0)
	gui.AlwaysOnTop = true
	gui.Enabled = false
	gui.Parent = part

	local label = Instance.new("TextLabel")
	label.Name = "Line"
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 0.4
	label.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextWrapped = true
	label.Parent = gui

	return gui, label
end

local function showLine(npc, text)
	npc.speechLabel.Text = text
	npc.speechGui.Enabled = true
	npc.speechUntil = os.clock() + 4
end

local function pickWaypoint(npc)
	local cfg = npc.config
	if npc.name == "Bowski" then
		local p = randomPointInRing(cfg.WanderMinRadius, cfg.WanderMaxRadius)
		return Vector3.new(p.X, cfg.Home.Y, p.Z)
	else
		local angle = math.random() * math.pi * 2
		local radius = math.random() * cfg.WanderRadius
		return Vector3.new(
			cfg.Home.X + math.cos(angle) * radius,
			cfg.Home.Y,
			cfg.Home.Z + math.sin(angle) * radius
		)
	end
end

local function nearestPlayer(position, maxDistance)
	local best = nil
	local bestDist = maxDistance
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and humanoid and humanoid.Health > 0 then
			local dist = (root.Position - position).Magnitude
			if dist < bestDist then
				best = player
				bestDist = dist
			end
		end
	end
	return best, bestDist
end

local function slapBack(npc, player)
	-- Bowski returns the favor: a small launch and a short ragdoll.
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local away = root.Position - npc.part.Position
	away = Vector3.new(away.X, 0, away.Z)
	if away.Magnitude < 0.01 then
		away = Vector3.new(0, 0, 1)
	end
	local launch = (away.Unit + Vector3.new(0, 0.5, 0)).Unit
	root:ApplyImpulse(launch * 45 * root.AssemblyMass)
	if ragdoll then
		ragdoll.Ragdoll(character, 1, 0.5)
	end
	if sounds then
		sounds.PlayAt("Ragdoll", root)
	end
end

local function onClicked(npc, player)
	local lines = npc.config.Lines
	local line = lines[math.random(1, #lines)]
	-- Bowski sometimes answers a click with a slap back instead.
	if npc.name == "Bowski" and math.random() < (npc.config.SlapBackChance or 0) then
		showLine(npc, "HEY. That one hurt.")
		slapBack(npc, player)
	else
		showLine(npc, line)
		if npc.name == "NoseGuy" and sounds then
			-- Nose honk.
			sounds.PlayAt("Ragdoll", npc.part)
		end
	end
end

local function setupNpc(name, modelName, config)
	local model = workspace:FindFirstChild(modelName)
	if not model then
		warn("[NpcService] Model '" .. modelName .. "' not found in Workspace — " .. name .. " NPC disabled.")
		return nil
	end
	local part = model:FindFirstChildOfClass("MeshPart")
	if not part then
		warn("[NpcService] No MeshPart in '" .. modelName .. "' — " .. name .. " NPC disabled.")
		return nil
	end

	-- Anchored: the NPCs are scenery that walks, not physics props.
	part.Anchored = true
	part.CFrame = CFrame.new(config.Home) * CFrame.Angles(0, 0, 0) * (part.CFrame - part.CFrame.Position)

	local click = Instance.new("ClickDetector")
	click.MaxActivationDistance = 12
	click.Parent = part

	local speechGui, speechLabel = makeSpeechGui(part)

	local npc = {
		name = name,
		config = config,
		part = part,
		-- The upright rotation, captured once and preserved forever.
		baseRot = part.CFrame - part.CFrame.Position,
		pos = config.Home,
		yaw = 0,
		waypoint = nil,
		pauseUntil = 0,
		chaseTarget = nil,
		chaseUntil = 0,
		chaseCooldownUntil = 0,
		bobPhase = math.random() * math.pi * 2,
		speechGui = speechGui,
		speechLabel = speechLabel,
		speechUntil = 0,
	}

	click.MouseClick:Connect(function(player)
		onClicked(npc, player)
	end)

	npcs[name] = npc
	return npc
end

local function updateNpc(npc, dt, now)
	local cfg = npc.config
	local part = npc.part
	if not part.Parent then
		return
	end

	-- Hide the speech bubble when its time is up.
	if npc.speechGui.Enabled and now >= npc.speechUntil then
		npc.speechGui.Enabled = false
	end

	local targetYaw = npc.yaw
	local moving = false

	-- Bowski's chase: a nearby player gets chased for a few seconds.
	if npc.name == "Bowski" then
		if npc.chaseTarget then
			local character = npc.chaseTarget.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not root or not humanoid or humanoid.Health <= 0 or now >= npc.chaseUntil then
				npc.chaseTarget = nil
				npc.chaseCooldownUntil = now + cfg.ChaseCooldown
				npc.waypoint = nil
			else
				npc.waypoint = Vector3.new(root.Position.X, cfg.Home.Y, root.Position.Z)
				npc.speed = cfg.ChaseSpeed
				moving = true
			end
		elseif now >= npc.chaseCooldownUntil then
			local player, _dist = nearestPlayer(npc.pos, cfg.ChaseRange)
			if player then
				npc.chaseTarget = player
				npc.chaseUntil = now + cfg.ChaseDuration
			end
		end
	end

	-- Wandering: pick a waypoint, walk to it, pause, repeat.
	if not moving and not npc.chaseTarget then
		if npc.waypoint then
			npc.speed = cfg.WalkSpeed
			moving = true
		elseif now >= npc.pauseUntil then
			npc.waypoint = pickWaypoint(npc)
			npc.speed = cfg.WalkSpeed
			moving = true
		end
	end

	if moving and npc.waypoint then
		local toTarget = npc.waypoint - npc.pos
		toTarget = Vector3.new(toTarget.X, 0, toTarget.Z)
		local dist = toTarget.Magnitude
		if dist < 0.5 then
			npc.waypoint = nil
			npc.pauseUntil = now + 1 + math.random() * 2
		else
			local step = math.min(dist, (npc.speed or cfg.WalkSpeed) * dt)
			npc.pos = npc.pos + toTarget.Unit * step
			targetYaw = yawTo(npc.pos, npc.waypoint)
		end
	else
		-- Idle: face a nearby player if there is one.
		local player, _dist = nearestPlayer(npc.pos, 12)
		if player then
			local root = player.Character:FindFirstChild("HumanoidRootPart")
			if root then
				targetYaw = yawTo(npc.pos, root.Position)
			end
		end
	end

	-- Smooth turn, then hop-bob (up only, so the feet stay on the floor).
	npc.yaw = lerpAngle(npc.yaw, targetYaw, math.min(1, dt * 6))
	npc.bobPhase = npc.bobPhase + dt * 3
	local bobY = cfg.Home.Y + math.abs(math.sin(npc.bobPhase)) * 0.15
	part.CFrame = CFrame.new(npc.pos.X, bobY, npc.pos.Z)
		* CFrame.Angles(0, npc.yaw, 0)
		* npc.baseRot
end

function NpcService.Init(deps)
	ragdoll = deps.RagdollService
	sounds = deps.SoundService

	setupNpc("Bowski", "bowski", Config.NPC.Bowski)
	setupNpc("NoseGuy", "noseguy", Config.NPC.NoseGuy)

	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		for _, npc in pairs(npcs) do
			updateNpc(npc, dt, now)
		end
	end)

	print("[NpcService] Lobby NPCs live: Bowski wanders and chases, Nose Guy minds the barber stall.")
end

return NpcService
