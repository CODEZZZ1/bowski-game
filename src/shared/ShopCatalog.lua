-- Shop catalog for the Bowski game.
-- Shared so the client can render the shop UI and the server can validate
-- purchases from the same source of truth. Never trust the client: the
-- server re-checks price and ownership on every purchase.
--
-- Types:
--   "Trail"       - a trail that follows the player, equipped from the shop
--   "Title"       - a title shown above the player's head, equipped from the shop
--   "Consumable"  - bought and used immediately (Speed Soda)
--   "Passive"     - bought once, always active afterwards

local ShopCatalog = {}

ShopCatalog.ITEMS = {
	{
		Id = "trail_slime",
		Name = "Slime Trail",
		Description = "Leave a trail of suspicious green slime wherever you go.",
		Price = 150,
		Type = "Trail",
		TrailColors = { Color3.fromRGB(80, 200, 60), Color3.fromRGB(140, 255, 90) },
	},
	{
		Id = "trail_confetti",
		Name = "Confetti Trail",
		Description = "Every step is a party. A very small, very fast party.",
		Price = 200,
		Type = "Trail",
		TrailColors = { Color3.fromRGB(255, 60, 60), Color3.fromRGB(255, 220, 60), Color3.fromRGB(60, 140, 255) },
	},
	{
		Id = "trail_fire",
		Name = "Fire Trail",
		Description = "You are on fire. This is fine. This is cool, even.",
		Price = 300,
		Type = "Trail",
		TrailColors = { Color3.fromRGB(255, 140, 0), Color3.fromRGB(255, 60, 0), Color3.fromRGB(255, 220, 60) },
	},
	{
		Id = "trail_rainbow",
		Name = "Rainbow Trail",
		Description = "The full rainbow. Maximum slop energy.",
		Price = 500,
		Type = "Trail",
		TrailColors = {
			Color3.fromRGB(255, 60, 60),
			Color3.fromRGB(255, 160, 0),
			Color3.fromRGB(255, 230, 0),
			Color3.fromRGB(80, 200, 60),
			Color3.fromRGB(60, 140, 255),
			Color3.fromRGB(160, 80, 255),
		},
	},
	{
		Id = "title_slop",
		Name = "Title: Certified Slop",
		Description = "A title that floats above your head. Wear it proud.",
		Price = 100,
		Type = "Title",
		TitleText = "Certified Slop",
	},
	{
		Id = "title_nose",
		Name = "Title: Nose Knows",
		Description = "The nose knows. The nose always knows.",
		Price = 100,
		Type = "Title",
		TitleText = "Nose Knows",
	},
	{
		Id = "title_ragdoll",
		Name = "Title: Ragdoll Royalty",
		Description = "For players who fly further than they walk.",
		Price = 250,
		Type = "Title",
		TitleText = "Ragdoll Royalty",
	},
	{
		Id = "soda_speed",
		Name = "Speed Soda",
		Description = "Chug it for +50% speed for 15 seconds. Tastes like static.",
		Price = 75,
		Type = "Consumable",
	},
	{
		Id = "shoes_spring",
		Name = "Spring Shoes",
		Description = "Bounce higher forever. Boing.",
		Price = 400,
		Type = "Passive",
	},
	{
		Id = "slap_golden",
		Name = "Golden Slap",
		Description = "+25% slap knockback forever. Your hand is now a weapon of mass hilarity.",
		Price = 600,
		Type = "Passive",
	},
}

local byId = {}
for _, item in ipairs(ShopCatalog.ITEMS) do
	byId[item.Id] = item
end

function ShopCatalog.GetById(itemId)
	return byId[itemId]
end

return ShopCatalog
