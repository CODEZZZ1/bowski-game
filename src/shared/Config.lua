-- Shared settings for the Bowski game.
-- Both the server and the client can require this module.

local Config = {}

Config.GAME_NAME = "Bowski Game"

Config.CHARACTERS = {
	Bowski = {
		DisplayName = "Bowski",
		Description = "Tall green monster with a giant egg torso, tiny horns, camo shorts, and a sneaker in one hand.",
		ModelFile = "assets/models/bowski.obj",
	},
	NoseGuy = {
		DisplayName = "Nose Guy",
		Description = "The barber-sketch old man with the giant nose. Blocky body, bow tie, clown shoes, scissors in hand.",
		ModelFile = "assets/models/noseguy.obj",
	},
}

return Config
