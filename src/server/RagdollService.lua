-- RagdollService: server-side ragdoll.
--
-- How it works: every Motor6D in the character is disabled and replaced
-- with a BallSocketConstraint, and the Humanoid is put in the Physics
-- state so the body flops around. Unragdolling removes the sockets and
-- re-enables the motors. Works for both R6 and R15 rigs.
--
-- A ragdoll can be locked briefly (slap victims can't stand up for the
-- first second, so the hit actually lands). On-demand ragdolls from the
-- R key are never locked.

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local RagdollService = {}

local remotes = nil
local sounds = nil

-- [Model] = { parts = { {motor, socket, a0, a1} }, humanoid, untilTime, lockedUntil }
local active = {}

local function createSockets(character)
	local created = {}
	for _, descendant in ipairs(character:GetDescendants()) do
		if descendant:IsA("Motor6D") then
			local part0, part1 = descendant.Part0, descendant.Part1
			if part0 and part1 then
				descendant.Enabled = false

				local a0 = Instance.new("Attachment")
				a0.CFrame = descendant.C0
				a0.Parent = part0

				local a1 = Instance.new("Attachment")
				a1.CFrame = descendant.C1
				a1.Parent = part1

				local socket = Instance.new("BallSocketConstraint")
				socket.Name = "SlopRagdollSocket"
				socket.Attachment0 = a0
				socket.Attachment1 = a1
				socket.Parent = part1

				table.insert(created, { motor = descendant, socket = socket, a0 = a0, a1 = a1 })
			end
		end
	end
	return created
end

function RagdollService.IsRagdolled(character)
	return active[character] ~= nil
end

-- duration: seconds until the character stands back up on its own.
-- lockTime: seconds during which an early stand-up (R key) is ignored.
function RagdollService.Ragdoll(character, duration, lockTime)
	if not character or not character.Parent then
		return false
	end
	local now = os.clock()
	if active[character] then
		-- Already ragdolled: just refresh the timer.
		active[character].untilTime = now + (duration or Config.SLAP.RagdollDuration)
		if lockTime then
			active[character].lockedUntil = now + lockTime
		end
		return true
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return false
	end

	humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
	humanoid.AutoRotate = false
	humanoid:ChangeState(Enum.HumanoidStateType.Physics)

	active[character] = {
		parts = createSockets(character),
		humanoid = humanoid,
		untilTime = now + (duration or Config.SLAP.RagdollDuration),
		lockedUntil = now + (lockTime or 0),
	}

	-- Clean up if the character dies or is removed while ragdolled.
	humanoid.Died:Connect(function()
		RagdollService.Unragdoll(character)
	end)

	-- Auto-stand timer. The loop (not a fixed wait) lets a refresh extend it.
	task.spawn(function()
		while active[character] and os.clock() < active[character].untilTime do
			task.wait(0.1)
		end
		if active[character] then
			RagdollService.Unragdoll(character)
		end
	end)

	return true
end

function RagdollService.Unragdoll(character)
	local data = active[character]
	if not data then
		return
	end
	active[character] = nil

	for _, entry in ipairs(data.parts) do
		if entry.motor then
			entry.motor.Enabled = true
		end
		if entry.socket then
			entry.socket:Destroy()
		end
		if entry.a0 then
			entry.a0:Destroy()
		end
		if entry.a1 then
			entry.a1:Destroy()
		end
	end

	local humanoid = data.humanoid
	if humanoid and humanoid.Parent and humanoid.Health > 0 then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, true)
		humanoid.AutoRotate = true
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end

-- R key toggles ragdoll on demand. Locked (slap) ragdolls ignore the toggle
-- until the lock expires, so a slap victim can't instantly stand back up.
function RagdollService.Toggle(player)
	local character = player.Character
	if not character then
		return
	end
	if active[character] then
		if os.clock() < active[character].lockedUntil then
			return
		end
		RagdollService.Unragdoll(character)
	else
		RagdollService.Ragdoll(character, Config.RAGDOLL.MaxDuration, 0)
		-- On-demand flop gets a boing at the player.
		if sounds then
			local root = character:FindFirstChild("HumanoidRootPart")
			if root then
				sounds.PlayAt("Ragdoll", root)
			end
		end
	end
end

function RagdollService.Init(deps)
	remotes = deps.Remotes
	sounds = deps.SoundService
	remotes.Ragdoll.OnServerEvent:Connect(function(player)
		RagdollService.Toggle(player)
	end)
end

return RagdollService
