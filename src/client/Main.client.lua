-- Bowski Game: client entry point.

local Players = game:GetService("Players")
local player = Players.LocalPlayer

player.CharacterAdded:Connect(function(character)
	print("Your character spawned. Go find Bowski!")
end)
