-- ShopService: buy and equip items from the shared catalog.
--
-- All purchases are validated here: the item must exist, the player must
-- be able to afford it, and non-consumables can't be bought twice. The
-- client only ever asks; this module decides.
--
-- Equipped trails and titles are applied to the character on spawn, and
-- passives (Spring Shoes) are applied the same way.

local Players = game:GetService("Players")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local ShopCatalog = require(game:GetService("ReplicatedStorage").Shared.ShopCatalog)

local ShopService = {}

local data = nil
local remotes = nil

local SPEED_SODA_MULTIPLIER = 1.5
local SPEED_SODA_DURATION = 15
local SPRING_SHOES_JUMP_HEIGHT = 14

function ShopService.Init(deps)
	data = deps.DataService
	remotes = deps.Remotes

	remotes.BuyItem.OnServerInvoke = function(player, itemId)
		return ShopService.BuyItem(player, itemId)
	end
	remotes.EquipItem.OnServerInvoke = function(player, itemId)
		return ShopService.EquipItem(player, itemId)
	end
	remotes.GetShopState.OnServerInvoke = function(player)
		return ShopService.GetShopState(player)
	end

	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(character)
			task.wait(0.5)
			ShopService.ApplyEquipped(player, character)
		end)
	end)
end

-- Returns (success, message) for the shop UI.
function ShopService.BuyItem(player, itemId)
	local item = ShopCatalog.GetById(itemId)
	if not item then
		return false, "That item doesn't exist."
	end

	if item.Type == "Consumable" then
		if not data.SpendCoins(player, item.Price) then
			return false, "Not enough Slop Coins."
		end
		ShopService.ApplyConsumable(player, item)
		return true, item.Name .. " used!"
	end

	if data.OwnsItem(player, itemId) then
		return false, "You already own that."
	end
	if not data.SpendCoins(player, item.Price) then
		return false, "Not enough Slop Coins."
	end
	data.AddOwned(player, itemId)

	if item.Type == "Passive" then
		local playerData = data.GetData(player)
		if itemId == "shoes_spring" then
			playerData.HasSpringShoes = true
		elseif itemId == "slap_golden" then
			playerData.HasGoldenSlap = true
		end
		local character = player.Character
		if character then
			ShopService.ApplyEquipped(player, character)
		end
		return true, item.Name .. " purchased! It's always active now."
	end

	return true, item.Name .. " purchased! Equip it from the shop."
end

-- Returns (success, message) for the shop UI.
function ShopService.EquipItem(player, itemId)
	local item = ShopCatalog.GetById(itemId)
	if not item then
		return false, "That item doesn't exist."
	end
	if item.Type == "Consumable" or item.Type == "Passive" then
		return false, "That item can't be equipped."
	end
	if not data.OwnsItem(player, itemId) then
		return false, "You don't own that yet."
	end

	local playerData = data.GetData(player)
	if item.Type == "Trail" then
		playerData.EquippedTrail = itemId
	elseif item.Type == "Title" then
		playerData.EquippedTitle = itemId
	end

	local character = player.Character
	if character then
		ShopService.ApplyEquipped(player, character)
	end
	return true, item.Name .. " equipped!"
end

-- What the shop UI needs to render buttons: owned items + what's equipped.
function ShopService.GetShopState(player)
	local playerData = data.GetData(player)
	if not playerData then
		return { Owned = {}, EquippedTrail = nil, EquippedTitle = nil }
	end
	return {
		Owned = playerData.Owned,
		EquippedTrail = playerData.EquippedTrail,
		EquippedTitle = playerData.EquippedTitle,
	}
end

function ShopService.ApplyConsumable(player, item)
	if item.Id ~= "soda_speed" then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local baseSpeed = humanoid.WalkSpeed
	humanoid.WalkSpeed = baseSpeed * SPEED_SODA_MULTIPLIER
	task.delay(SPEED_SODA_DURATION, function()
		if humanoid.Parent then
			humanoid.WalkSpeed = baseSpeed
		end
	end)
end

function ShopService.ApplyEquipped(player, character)
	local playerData = data.GetData(player)
	if not playerData then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	local head = character:FindFirstChild("Head")
	if not humanoid or not root then
		return
	end

	-- Spring Shoes: permanent jump boost.
	if playerData.HasSpringShoes then
		humanoid.JumpHeight = SPRING_SHOES_JUMP_HEIGHT
	end

	-- Trail: two attachments on the root part + a Trail between them.
	local oldTrail = root:FindFirstChild("SlopTrail")
	if oldTrail then
		oldTrail:Destroy()
	end
	for _, child in ipairs(root:GetChildren()) do
		if child:IsA("Attachment") and (child.Name == "SlopTrailTop" or child.Name == "SlopTrailBottom") then
			child:Destroy()
		end
	end
	if playerData.EquippedTrail then
		local item = ShopCatalog.GetById(playerData.EquippedTrail)
		if item and item.Type == "Trail" then
			local top = Instance.new("Attachment")
			top.Name = "SlopTrailTop"
			top.Position = Vector3.new(0, 1, 0)
			top.Parent = root
			local bottom = Instance.new("Attachment")
			bottom.Name = "SlopTrailBottom"
			bottom.Position = Vector3.new(0, -1, 0)
			bottom.Parent = root
			local trail = Instance.new("Trail")
			trail.Name = "SlopTrail"
			trail.Attachment0 = top
			trail.Attachment1 = bottom
			trail.Color = ColorSequence.new(item.TrailColors)
			trail.Lifetime = 0.7
			trail.Parent = root
		end
	end

	-- Title: a name tag above the head.
	if head then
		local oldTag = head:FindFirstChild("SlopTitle")
		if oldTag then
			oldTag:Destroy()
		end
		if playerData.EquippedTitle then
			local item = ShopCatalog.GetById(playerData.EquippedTitle)
			if item and item.Type == "Title" then
				local tag = Instance.new("BillboardGui")
				tag.Name = "SlopTitle"
				tag.Size = UDim2.fromOffset(200, 30)
				tag.StudsOffset = Vector3.new(0, 3, 0)
				tag.AlwaysOnTop = false
				tag.Parent = head
				local label = Instance.new("TextLabel")
				label.Size = UDim2.fromScale(1, 1)
				label.BackgroundTransparency = 1
				label.Text = item.TitleText
				label.TextScaled = true
				label.Font = Enum.Font.GothamBold
				label.TextColor3 = Color3.fromRGB(255, 220, 60)
				label.TextStrokeTransparency = 0.5
				label.Parent = tag
			end
		end
	end
end

return ShopService
