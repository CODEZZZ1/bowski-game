-- RoundService: the round loop for Slop Brawl.
--
--   Lobby (30s, mess around) -> Round (3 min FFA, first to 15 KOs or most
--   KOs wins) -> Results (20s, winner + rewards) -> Lobby...
--
-- KO credit: SlapService tags a victim with the attacker's UserId
-- (LastSlapBy / LastSlapAt attributes). Any death within the credit window
-- counts as that attacker's KO, including ring-outs (falling below FallY).
-- State, timer, and scores are broadcast to every client once a second.

local Players = game:GetService("Players")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local RoundService = {}

local data = nil
local remotes = nil
local ragdoll = nil
local sounds = nil

local state = "Lobby"
local stateEndTime = 0
local scores = {} -- [Player] = KOs this round
local resultsWinner = nil -- Player, set during Results
local diedConnections = {} -- [Player] = RBXScriptConnection

function RoundService.GetState()
	return state
end

function RoundService.Init(deps)
	data = deps.DataService
	remotes = deps.Remotes
	ragdoll = deps.RagdollService
	sounds = deps.SoundService

	Players.PlayerAdded:Connect(function(player)
		scores[player] = 0
		RoundService.WatchCharacter(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		scores[player] = nil
		local conn = diedConnections[player]
		if conn then
			conn:Disconnect()
			diedConnections[player] = nil
		end
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		scores[player] = 0
		RoundService.WatchCharacter(player)
	end

	task.spawn(RoundService.Loop)
	task.spawn(RoundService.FallCheck)
end

-- Re-connect the Died handler every time the character spawns.
function RoundService.WatchCharacter(player)
	player.CharacterAdded:Connect(function(character)
		local humanoid = character:WaitForChild("Humanoid")
		local old = diedConnections[player]
		if old then
			old:Disconnect()
		end
		diedConnections[player] = humanoid.Died:Connect(function()
			RoundService.OnPlayerDied(player)
		end)
	end)
end

function RoundService.Broadcast()
	local scoreTable = {}
	for player, kos in pairs(scores) do
		scoreTable[player.Name] = kos
	end
	remotes.RoundState:FireAllClients(state, math.max(0, math.ceil(stateEndTime - os.clock())), scoreTable, resultsWinner and resultsWinner.Name or nil)
end

local function setState(newState, duration)
	state = newState
	stateEndTime = os.clock() + duration
	if newState ~= "Results" then
		resultsWinner = nil
	end
	RoundService.Broadcast()
end

-- Ticks once a second. Returns early when a round is won early.
local function waitState()
	while os.clock() < stateEndTime do
		RoundService.Broadcast()
		task.wait(1)
		if state == "Round" then
			for _, kos in pairs(scores) do
				if kos >= Config.ROUND.TargetKOs then
					return
				end
			end
		end
	end
end

function RoundService.Loop()
	while true do
		setState("Lobby", Config.ROUND.LobbyDuration)
		waitState()
		RoundService.StartRound()
		setState("Round", Config.ROUND.RoundDuration)
		waitState()
		RoundService.EndRound()
		setState("Results", Config.ROUND.ResultsDuration)
		waitState()
	end
end

function RoundService.StartRound()
	for player in pairs(scores) do
		scores[player] = 0
		RoundService.SetLeaderstatKOs(player, 0)
	end
	-- Air horn: the round is on.
	if sounds then
		sounds.PlayAll("RoundStart")
	end
	-- Clean slate: everyone stands up and spawns at a random arena pad.
	local spawns = RoundService.GetArenaSpawns()
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		if character then
			if ragdoll then
				ragdoll.Unragdoll(character)
			end
			local root = character:FindFirstChild("HumanoidRootPart")
			if root and #spawns > 0 then
				local pad = spawns[math.random(1, #spawns)]
				root.CFrame = pad.CFrame + Vector3.new(0, 3, 0)
				root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
				root.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
			end
		end
	end
end

function RoundService.EndRound()
	-- Most KOs wins. Ties go to whoever got there first (first max found).
	local winner = nil
	local best = 0
	for player, kos in pairs(scores) do
		if kos > best then
			best = kos
			winner = player
		end
	end
	resultsWinner = winner
	if winner then
		data.AddCoins(winner, Config.COINS.WinBonus)
		if sounds then
			sounds.PlayAtPlayer("Win", winner)
		end
	end
	for _, player in ipairs(Players:GetPlayers()) do
		data.AddCoins(player, Config.COINS.Participation)
	end
end

function RoundService.OnPlayerDied(player)
	if state ~= "Round" then
		return
	end
	local character = player.Character
	if not character then
		return
	end
	local killerId = character:GetAttribute("LastSlapBy")
	local slapAt = character:GetAttribute("LastSlapAt")
	if not killerId or not slapAt then
		return
	end
	if os.clock() - slapAt > Config.ROUND.KoCreditWindow then
		return
	end
	local killer = Players:GetPlayerByUserId(killerId)
	if not killer or killer == player then
		return
	end
	scores[killer] = (scores[killer] or 0) + 1
	RoundService.SetLeaderstatKOs(killer, scores[killer])
	data.AddCoins(killer, Config.COINS.KoReward)
	if sounds then
		local victimRoot = character:FindFirstChild("HumanoidRootPart")
		if victimRoot then
			sounds.PlayAt("KO", victimRoot)
		end
	end
	remotes.SlapFeedback:FireClient(killer, player.Name, "KO", Config.COINS.KoReward)
	RoundService.Broadcast()
end

-- Ring-outs: anyone below FallY during a round dies and the Died handler
-- credits the KO to whoever slapped them last.
function RoundService.FallCheck()
	while true do
		task.wait(0.5)
		if state == "Round" then
			for _, player in ipairs(Players:GetPlayers()) do
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				if root and humanoid and humanoid.Health > 0 and root.Position.Y < Config.ROUND.FallY then
					humanoid.Health = 0
				end
			end
		end
	end
end

function RoundService.GetArenaSpawns()
	local spawns = {}
	local workspace = game:GetService("Workspace")
	local folder = workspace:FindFirstChild("ArenaSpawns")
	if folder then
		for _, child in ipairs(folder:GetChildren()) do
			if child:IsA("SpawnLocation") then
				table.insert(spawns, child)
			end
		end
	end
	-- Fall back to any SpawnLocation in the Workspace if the arena folder
	-- is missing (for example an older place file).
	if #spawns == 0 then
		for _, child in ipairs(workspace:GetChildren()) do
			if child:IsA("SpawnLocation") then
				table.insert(spawns, child)
			end
		end
	end
	return spawns
end

function RoundService.SetLeaderstatKOs(player, value)
	local leaderstats = player:FindFirstChild("leaderstats")
	local kos = leaderstats and leaderstats:FindFirstChild("KOs")
	if kos then
		kos.Value = value
	end
end

return RoundService
