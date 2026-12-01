-- DataService: per-player session data (coins, owned items, equipped gear)
-- with best-effort DataStore persistence.
--
-- If DataStore is unavailable (for example in Studio without API access
-- enabled) the game still works, but coins and items are session-only.
-- Nothing in the game breaks if a save fails: every DataStore call is
-- wrapped in pcall.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local DataService = {}

local store = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore("BowskiSlopDataV1")
	end)
	if ok then
		store = result
	else
		warn("[Bowski] DataStore unavailable, coins and items are session-only.")
	end
end

-- [Player] = data table. Keys starting with "_" are runtime-only and are
-- never written to the DataStore.
local sessions = {}

local function defaultData()
	return {
		Coins = Config.COINS.StartCoins,
		Owned = {}, -- [itemId] = true
		EquippedTrail = nil, -- itemId
		EquippedTitle = nil, -- itemId
		HasSpringShoes = false,
		HasGoldenSlap = false,
	}
end

local function setupLeaderstats(player, data)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"

	local coins = Instance.new("IntValue")
	coins.Name = "Slop Coins"
	coins.Value = data.Coins
	coins.Parent = leaderstats

	local kos = Instance.new("IntValue")
	kos.Name = "KOs"
	kos.Value = 0
	kos.Parent = leaderstats

	leaderstats.Parent = player
	return coins
end

function DataService.Init()
	Players.PlayerAdded:Connect(function(player)
		DataService.LoadPlayer(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		DataService.SavePlayer(player)
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		DataService.LoadPlayer(player)
	end

	game:BindToClose(function()
		for _, player in ipairs(Players:GetPlayers()) do
			DataService.SavePlayer(player)
		end
	end)
end

function DataService.LoadPlayer(player)
	local data = defaultData()
	if store then
		local ok, saved = pcall(function()
			return store:GetAsync("player_" .. player.UserId)
		end)
		if ok and type(saved) == "table" then
			for key, value in pairs(saved) do
				data[key] = value
			end
		end
	end
	sessions[player] = data
	data._coinsValue = setupLeaderstats(player, data)
end

function DataService.SavePlayer(player)
	local data = sessions[player]
	if not data then
		return
	end
	if store then
		local clean = {}
		for key, value in pairs(data) do
			if type(key) == "string" and key:sub(1, 1) ~= "_" then
				clean[key] = value
			end
		end
		pcall(function()
			store:SetAsync("player_" .. player.UserId, clean)
		end)
	end
	sessions[player] = nil
end

function DataService.GetData(player)
	return sessions[player]
end

function DataService.GetCoins(player)
	local data = sessions[player]
	return data and data.Coins or 0
end

function DataService.AddCoins(player, amount)
	local data = sessions[player]
	if not data then
		return
	end
	data.Coins = math.max(0, data.Coins + amount)
	if data._coinsValue then
		data._coinsValue.Value = data.Coins
	end
end

-- Returns true and deducts the coins, or false if the player can't afford it.
function DataService.SpendCoins(player, amount)
	local data = sessions[player]
	if not data or data.Coins < amount then
		return false
	end
	data.Coins -= amount
	if data._coinsValue then
		data._coinsValue.Value = data.Coins
	end
	return true
end

function DataService.OwnsItem(player, itemId)
	local data = sessions[player]
	return data and data.Owned[itemId] == true
end

function DataService.AddOwned(player, itemId)
	local data = sessions[player]
	if data then
		data.Owned[itemId] = true
	end
end

function DataService.HasGoldenSlap(player)
	local data = sessions[player]
	return data and data.HasGoldenSlap == true
end

return DataService
