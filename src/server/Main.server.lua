-- Bowski Game: server entry point.
-- Bowski and Nose Guy are the stars. Add game logic here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

Players.PlayerAdded:Connect(function(player)
	print(("Welcome to %s, %s!"):format(Config.GAME_NAME, player.Name))
end)

print(Config.GAME_NAME .. " server is running. Bowski and Nose Guy are ready.")
