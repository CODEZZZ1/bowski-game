-- SoundService: one-shot sounds for the game.
--
-- All sound IDs live in Config.SOUNDS. If an entry has no Id, the call
-- is a silent no-op (with a one-time warn) so missing audio never
-- errors at runtime. Sounds are positional: they are parented to a
-- part at the spot they happen, so nearby players hear them loud and
-- far players hear them faint. A sound cleans itself up when it ends.

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local SoundService = {}

local warned = {} -- [soundName] = true, so a missing ID warns once

local function getEntry(name)
	local entry = Config.SOUNDS and Config.SOUNDS[name]
	if not entry or not entry.Id then
		if not warned[name] then
			warned[name] = true
			warn("[SoundService] No sound ID for '" .. tostring(name) .. "' — silent. Add one in Config.SOUNDS.")
		end
		return nil
	end
	return entry
end

-- Play a sound at a part (usually a player's HumanoidRootPart). Returns
-- the Sound instance, or nil when the sound has no ID.
-- opts: { PlaybackSpeed = number, Volume = number }
function SoundService.PlayAt(name, parent, opts)
	local entry = getEntry(name)
	if not entry then
		return nil
	end
	opts = opts or {}

	local sound = Instance.new("Sound")
	sound.Name = "SlopSound_" .. name
	sound.SoundId = "rbxassetid://" .. tostring(entry.Id)
	sound.Volume = opts.Volume or entry.Volume or 0.5
	sound.PlaybackSpeed = opts.PlaybackSpeed or 1
	-- Positional: audible nearby, fades with distance.
	sound.RollOffMinDistance = 8
	sound.RollOffMaxDistance = 80
	sound.Parent = parent or workspace

	sound:Play()

	-- Clean up when it finishes, with a fallback timer so a stuck sound
	-- never lingers. MaxSeconds lets a long track be cut short.
	local maxSeconds = entry.MaxSeconds
	sound.Ended:Connect(function()
		sound:Destroy()
	end)
	task.delay(maxSeconds or 10, function()
		if sound.Parent then
			sound:Stop()
			sound:Destroy()
		end
	end)

	return sound
end

-- Play a sound at one player's character (their root part).
function SoundService.PlayAtPlayer(name, player, opts)
	local character = player and player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end
	return SoundService.PlayAt(name, root, opts)
end

-- Play a sound at every player's character.
function SoundService.PlayAll(name, opts)
	for _, player in ipairs(game:GetService("Players"):GetPlayers()) do
		SoundService.PlayAtPlayer(name, player, opts)
	end
end

function SoundService.Init(_deps)
	-- Nothing to wire up: sounds are played on demand by the services.
end

return SoundService
