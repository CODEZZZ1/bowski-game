-- Shared settings for the Bowski game.
-- Both the server and the client can require this module.

local Config = {}

Config.GAME_NAME = "Bowski: Slop Simulator"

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

-- Slap combat tuning. The slap is the heart of the game: a short-range hit
-- with big knockback. Hold to charge it up, release to launch someone.
Config.SLAP = {
	Range = 8, -- studs, how far a slap reaches
	ArcDegrees = 100, -- cone in front of the slapper that a slap can hit
	Cooldown = 0.7, -- seconds between slaps
	ChargeTime = 0.8, -- seconds of holding to reach a full charge
	BaseDamage = 25, -- quick tap
	MaxDamage = 50, -- full charge
	BaseKnockback = 40, -- studs/sec of velocity change on a quick tap
	MaxKnockback = 90, -- studs/sec on a full charge
	RagdollCharge = 0.6, -- charge at/above this ragdolls the victim
	RagdollKnockback = 70, -- ...or knockback at/above this
	RagdollDuration = 1.5, -- seconds a slap victim stays ragdolled
	RagdollLock = 1.0, -- seconds before a slap victim can stand up early with R
}

-- Ragdoll (R key, plus slap victims). On-demand ragdoll auto-stands.
Config.RAGDOLL = {
	MaxDuration = 5, -- seconds before an on-demand ragdoll stands back up
}

-- Round loop for Slop Brawl (FFA deathmatch).
Config.ROUND = {
	LobbyDuration = 30, -- seconds of messing around between rounds
	RoundDuration = 180, -- 3 minute rounds
	ResultsDuration = 20, -- podium / results screen
	TargetKOs = 15, -- first to this many KOs ends the round early
	RespawnTime = 2, -- seconds before a KO'd player respawns
	FallY = -50, -- below this height counts as a ring-out KO
	KoCreditWindow = 5, -- seconds after a slap for a death to credit the slapper
}

-- Currencies. Slop Coins are the only currency in the MVP.
Config.COINS = {
	StartCoins = 100, -- every player starts with this many
	KoReward = 25, -- coins per KO
	WinBonus = 100, -- coins for winning the round
	Participation = 10, -- coins for playing a round to the end
	StyleBonus = 15, -- Ragdoll Flyer: one hit launches a player 30+ studs
	StyleDistance = 30, -- studs flown for the style bonus
}

-- Sounds. Every ID below was verified against a live source on 2026-12-01:
-- DigRoblox's verified sound list (each ID checked against Roblox
-- directly) and rblxdb (checked against Roblox's economy asset API).
--   Slap 85449695594510 "Slap Sound" by xXInkdBananaXx, 0:01
--   Ragdoll 2772396665 "Cartoon Jump Sound [HQ] - BOING" by Dizzota, 0:01
--   KO 5058160717 "Vine boom sound effect" by benorpenor, 0:03
--   Win 1899337607 "Happy Wheels Victory Sound" by Regalijan, 0:04
--   RoundStart 678089961 "MLG SOUND EFFECT AIR HORNS!" by Random_User54, 0:03
-- Charge has no verified slide-whistle ID yet, so it reuses the boing
-- pitched up as a wind-up. Drop a real slide-whistle asset ID in here
-- when Luke finds one. If an entry has no Id, SoundService stays silent
-- for it instead of erroring.
-- MaxSeconds caps how long a sound plays (the Win track is 4s; set
-- lower to cut a long track short).
Config.SOUNDS = {
	Slap = { Id = 85449695594510, Volume = 0.7 },
	Ragdoll = { Id = 2772396665, Volume = 0.7 },
	KO = { Id = 5058160717, Volume = 0.8 },
	Win = { Id = 1899337607, Volume = 0.7, MaxSeconds = 4 },
	RoundStart = { Id = 678089961, Volume = 0.7 },
	Charge = { Id = 2772396665, Volume = 0.5 }, -- boing pitched up; see note above
}

-- Lobby NPCs. Bowski and Nose Guy are single MeshParts, not rigged
-- characters, so all motion is CFrame updates on the anchored part.
-- Home is where they start (and where Nose Guy stays near). Bowski
-- wanders a ring around the plaza so he never clips the center platform.
Config.NPC = {
	Bowski = {
		Home = Vector3.new(0, 2.5, 18),
		WanderMinRadius = 14, -- from the plaza center (0, 0)
		WanderMaxRadius = 22,
		WalkSpeed = 4, -- studs/sec while wandering
		ChaseRange = 16, -- a player this close gets chased...
		ChaseSpeed = 8,
		ChaseDuration = 10, -- ...for at most this many seconds
		ChaseCooldown = 8, -- ...then he leaves them alone for this long
		SlapBackChance = 0.25, -- clicking Bowski may earn a slap back
		Lines = {
			"Bowski says hi. Bowski is tall. You are small.",
			"I carry a sneaker. Nobody knows why. Not even me.",
			"Slap me and I slap back. Those are the rules.",
			"Have you seen my other sneaker? I only have one.",
			"ROAR. (That was my roar. I am working on it.)",
			"The ducks pay rent now. Do not ask.",
		},
	},
	NoseGuy = {
		Home = Vector3.new(18, 2.5, 10),
		WanderRadius = 4, -- he stays near the barber stall
		WalkSpeed = 2.5,
		Lines = {
			"Haircut? $5. Nose trim? Also $5. Same thing, really.",
			"My nose has seen things. Mostly the inside of this barbershop.",
			"No, you cannot touch the nose. Yes, everyone asks.",
			"Suspicious hot dog? Fresh today. Probably.",
			"I cut hair AND secrets. Mostly secrets.",
			"The scissors are for hair. The nose is for smelling lies.",
		},
	},
}

return Config
