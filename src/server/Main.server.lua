-- Bowski Game: server entry point.
-- Creates the shared remotes, then starts every service:
-- DataService (coins + saves), RagdollService (R key + slap ragdolls),
-- RoundService (Lobby -> Slop Brawl -> Results), SlapService (combat),
-- ShopService (buy / equip), SoundService (one-shot sounds),
-- NpcService (Bowski + Nose Guy wandering the lobby).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

-- Shared remote objects, created once and passed to the services that need them.
local remotesFolder = Instance.new("Folder")
remotesFolder.Name = "Remotes"
remotesFolder.Parent = ReplicatedStorage

local function makeEvent(name)
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = remotesFolder
	return remote
end

local function makeFunction(name)
	local remote = Instance.new("RemoteFunction")
	remote.Name = name
	remote.Parent = remotesFolder
	return remote
end

local Remotes = {
	Slap = makeEvent("Slap"), -- client -> server: slap with charge 0..1
	Ragdoll = makeEvent("Ragdoll"), -- client -> server: toggle ragdoll (R key)
	BuyItem = makeFunction("BuyItem"), -- client -> server: buy a shop item
	EquipItem = makeFunction("EquipItem"), -- client -> server: equip an owned item
	GetShopState = makeFunction("GetShopState"), -- client -> server: owned + equipped items
	RoundState = makeEvent("RoundState"), -- server -> client: state, timer, scores
	SlapFeedback = makeEvent("SlapFeedback"), -- server -> client: hit / KO / style popups
}

local DataService = require(script:WaitForChild("DataService"))
local RagdollService = require(script:WaitForChild("RagdollService"))
local RoundService = require(script:WaitForChild("RoundService"))
local SlapService = require(script:WaitForChild("SlapService"))
local ShopService = require(script:WaitForChild("ShopService"))
local SoundService = require(script:WaitForChild("SoundService"))
local NpcService = require(script:WaitForChild("NpcService"))

Players.RespawnTime = Config.ROUND.RespawnTime

DataService.Init()
SoundService.Init()
RagdollService.Init({ Remotes = Remotes, SoundService = SoundService })
RoundService.Init({ Remotes = Remotes, DataService = DataService, RagdollService = RagdollService, SoundService = SoundService })
SlapService.Init({ Remotes = Remotes, RagdollService = RagdollService, RoundService = RoundService, DataService = DataService, SoundService = SoundService })
ShopService.Init({ Remotes = Remotes, DataService = DataService })
NpcService.Init({ RagdollService = RagdollService, SoundService = SoundService })

print(Config.GAME_NAME .. " server is running. Slap, ragdoll, Slop Brawl, sounds, and lobby NPCs are live.")
