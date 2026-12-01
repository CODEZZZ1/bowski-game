-- SlapService: the core combat. The slap is the heart of the game, so
-- the feel matters: hold to charge, release to launch someone.
--
-- The client sends a charge (0..1). The server validates everything that
-- matters: cooldown, range, and a forward cone. Damage, knockback, and
-- ragdoll are all computed here, never trusted from the client.
--
-- A slap tags the victim (LastSlapBy / LastSlapAt attributes) so the
-- RoundService can credit the KO even if the victim dies a few seconds
-- later, for example by flying off the map.

local Players = game:GetService("Players")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local SlapService = {}

local remotes = nil
local ragdoll = nil
local round = nil
local data = nil
local sounds = nil

local lastSlapAt = {} -- [Player] = os.clock() of their last accepted slap

local function lerp(a, b, t)
	return a + (b - a) * t
end

local function getRoot(character)
	return character and character:FindFirstChild("HumanoidRootPart")
end

function SlapService.Init(deps)
	remotes = deps.Remotes
	ragdoll = deps.RagdollService
	round = deps.RoundService
	data = deps.DataService
	sounds = deps.SoundService

	remotes.Slap.OnServerEvent:Connect(function(player, charge)
		SlapService.HandleSlap(player, charge)
	end)
end

function SlapService.HandleSlap(player, charge)
	charge = math.clamp(tonumber(charge) or 0, 0, 1)

	local character = player.Character
	local root = getRoot(character)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return
	end

	local now = os.clock()
	if lastSlapAt[player] and now - lastSlapAt[player] < Config.SLAP.Cooldown then
		return
	end
	lastSlapAt[player] = now

	local damage = lerp(Config.SLAP.BaseDamage, Config.SLAP.MaxDamage, charge)
	local knockback = lerp(Config.SLAP.BaseKnockback, Config.SLAP.MaxKnockback, charge)
	if data and data.HasGoldenSlap(player) then
		knockback *= 1.25
	end

	local look = root.CFrame.LookVector
	local cosArc = math.cos(math.rad(Config.SLAP.ArcDegrees / 2))
	local inRound = round and round.GetState() == "Round"

	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player then
			local targetChar = other.Character
			local targetRoot = getRoot(targetChar)
			local targetHumanoid = targetChar and targetChar:FindFirstChildOfClass("Humanoid")
			if targetRoot and targetHumanoid and targetHumanoid.Health > 0 then
				local toTarget = targetRoot.Position - root.Position
				local distance = toTarget.Magnitude
				if distance <= Config.SLAP.Range and distance > 0.01 then
					local direction = toTarget / distance
					-- Forward cone, flattened so height differences don't matter.
					local flatLook = Vector3.new(look.X, 0, look.Z)
					local flatDir = Vector3.new(direction.X, 0, direction.Z)
					if flatLook.Magnitude > 0.01 and flatDir.Magnitude > 0.01 then
						if flatLook.Unit:Dot(flatDir.Unit) >= cosArc then
							SlapService.ApplyHit(player, other, targetChar, targetRoot, targetHumanoid, direction, damage, knockback, charge, inRound)
						end
					end
				end
			end
		end
	end
end

function SlapService.ApplyHit(attacker, victim, victimChar, victimRoot, victimHumanoid, direction, damage, knockback, charge, inRound)
	-- Tag the victim so a delayed death (ring-out, fall) credits the attacker.
	victimChar:SetAttribute("LastSlapBy", attacker.UserId)
	victimChar:SetAttribute("LastSlapAt", os.clock())
	local hitPos = victimRoot.Position

	-- Launch them up and away so they fly, not just slide.
	local flatDir = Vector3.new(direction.X, 0, direction.Z)
	if flatDir.Magnitude < 0.01 then
		flatDir = Vector3.new(0, 0, -1)
	end
	local launch = (flatDir.Unit + Vector3.new(0, 0.45, 0)).Unit
	-- Impulse = mass * velocity change, so every body flies the same distance.
	victimRoot:ApplyImpulse(launch * knockback * victimRoot.AssemblyMass)

	victimHumanoid:TakeDamage(damage)

	-- Slap sound at the victim, so everyone nearby hears the hit.
	if sounds then
		sounds.PlayAt("Slap", victimRoot)
	end

	local shouldRagdoll = charge >= Config.SLAP.RagdollCharge or knockback >= Config.SLAP.RagdollKnockback
	if shouldRagdoll and ragdoll then
		ragdoll.Ragdoll(victimChar, Config.SLAP.RagdollDuration, Config.SLAP.RagdollLock)
		-- Boing for the ragdoll launch.
		if sounds then
			sounds.PlayAt("Ragdoll", victimRoot)
		end
		-- Ragdoll Flyer style bonus: one hit launches them 30+ studs.
		task.delay(1, function()
			if not inRound then
				return
			end
			local stillChar = victim.Character
			local stillRoot = stillChar and stillChar.Parent and stillChar:FindFirstChild("HumanoidRootPart")
			if stillRoot then
				local flown = (stillRoot.Position - hitPos).Magnitude
				if flown >= Config.COINS.StyleDistance then
					data.AddCoins(attacker, Config.COINS.StyleBonus)
					remotes.SlapFeedback:FireClient(attacker, victim.Name, "STYLE", Config.COINS.StyleBonus)
				end
			end
		end)
	end

	remotes.SlapFeedback:FireClient(attacker, victim.Name, "HIT", damage)
end

return SlapService
