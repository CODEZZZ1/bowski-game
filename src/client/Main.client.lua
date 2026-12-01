-- Bowski Game: client entry point.
--
-- What lives here:
--   * Slap input: hold left mouse to charge, release to slap. Quick tap on
--     mobile also slaps.
--   * Ragdoll key: R toggles ragdoll (the server decides if you're locked
--     in from a slap).
--   * HUD: round state + timer, your KOs, your Slop Coins, charge bar,
--     and hit / KO / style popups.
--   * Shop UI: buy and equip items from the shared catalog.
--
-- The client never decides anything that matters: damage, knockback,
-- coins, and purchases are all validated on the server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer

local shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(shared:WaitForChild("Config"))
local ShopCatalog = require(shared:WaitForChild("ShopCatalog"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local slapRemote = remotes:WaitForChild("Slap")
local ragdollRemote = remotes:WaitForChild("Ragdoll")
local buyItemFn = remotes:WaitForChild("BuyItem")
local equipItemFn = remotes:WaitForChild("EquipItem")
local getShopStateFn = remotes:WaitForChild("GetShopState")
local roundStateEvent = remotes:WaitForChild("RoundState")
local slapFeedbackEvent = remotes:WaitForChild("SlapFeedback")

-- ---------------------------------------------------------------- UI setup

local gui = Instance.new("ScreenGui")
gui.Name = "BowskiUI"
gui.ResetOnSpawn = false -- keep the HUD and shop across deaths
gui.Parent = player:WaitForChild("PlayerGui")

-- Top bar: round state + timer, KOs, coins.
local topBar = Instance.new("Frame")
topBar.Size = UDim2.new(0, 460, 0, 36)
topBar.Position = UDim2.new(0.5, -230, 0, 10)
topBar.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
topBar.BackgroundTransparency = 0.25
topBar.BorderSizePixel = 0
topBar.Parent = gui

local stateLabel = Instance.new("TextLabel")
stateLabel.Size = UDim2.new(0.55, 0, 1, 0)
stateLabel.Position = UDim2.new(0, 10, 0, 0)
stateLabel.BackgroundTransparency = 1
stateLabel.Text = "LOBBY"
stateLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
stateLabel.TextScaled = true
stateLabel.Font = Enum.Font.GothamBold
stateLabel.TextXAlignment = Enum.TextXAlignment.Left
stateLabel.Parent = topBar

local kosLabel = Instance.new("TextLabel")
kosLabel.Size = UDim2.new(0.2, 0, 1, 0)
kosLabel.Position = UDim2.new(0.55, 0, 0, 0)
kosLabel.BackgroundTransparency = 1
kosLabel.Text = "KOs: 0"
kosLabel.TextColor3 = Color3.fromRGB(255, 220, 60)
kosLabel.TextScaled = true
kosLabel.Font = Enum.Font.GothamBold
kosLabel.Parent = topBar

local coinsLabel = Instance.new("TextLabel")
coinsLabel.Size = UDim2.new(0.25, -10, 1, 0)
coinsLabel.Position = UDim2.new(0.75, 0, 0, 0)
coinsLabel.BackgroundTransparency = 1
coinsLabel.Text = "0 coins"
coinsLabel.TextColor3 = Color3.fromRGB(140, 255, 90)
coinsLabel.TextScaled = true
coinsLabel.Font = Enum.Font.GothamBold
coinsLabel.Parent = topBar

-- Charge bar: fills while holding the mouse, yellow -> red.
local chargeBack = Instance.new("Frame")
chargeBack.Size = UDim2.new(0, 220, 0, 14)
chargeBack.Position = UDim2.new(0.5, -110, 1, -60)
chargeBack.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
chargeBack.BackgroundTransparency = 0.3
chargeBack.BorderSizePixel = 0
chargeBack.Visible = false
chargeBack.Parent = gui

local chargeFill = Instance.new("Frame")
chargeFill.Size = UDim2.new(0, 0, 1, 0)
chargeFill.BackgroundColor3 = Color3.fromRGB(255, 220, 60)
chargeFill.BorderSizePixel = 0
chargeFill.Parent = chargeBack

local chargeText = Instance.new("TextLabel")
chargeText.Size = UDim2.new(1, 0, 0, 20)
chargeText.Position = UDim2.new(0, 0, -1.6, 0)
chargeText.BackgroundTransparency = 1
chargeText.Text = "HOLD TO CHARGE SLAP"
chargeText.TextColor3 = Color3.fromRGB(255, 255, 255)
chargeText.TextScaled = true
chargeText.Font = Enum.Font.GothamBold
chargeText.Parent = chargeBack

-- Feedback popup: big center text for hits, KOs, and style bonuses.
local feedbackLabel = Instance.new("TextLabel")
feedbackLabel.Size = UDim2.new(0, 500, 0, 60)
feedbackLabel.Position = UDim2.new(0.5, -250, 0.3, 0)
feedbackLabel.BackgroundTransparency = 1
feedbackLabel.Text = ""
feedbackLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
feedbackLabel.TextScaled = true
feedbackLabel.Font = Enum.Font.GothamBold
feedbackLabel.TextStrokeTransparency = 0.2
feedbackLabel.Parent = gui

local function showFeedback(text, color)
	feedbackLabel.Text = text
	feedbackLabel.TextColor3 = color or Color3.fromRGB(255, 255, 255)
	feedbackLabel.TextTransparency = 0
	task.spawn(function()
		task.wait(1.2)
		for i = 1, 10 do
			feedbackLabel.TextTransparency = i / 10
			task.wait(0.05)
		end
		feedbackLabel.Text = ""
		feedbackLabel.TextTransparency = 0
	end)
end

-- ---------------------------------------------------------------- Shop UI

local shopOpen = false
local shopState = { Owned = {}, EquippedTrail = nil, EquippedTitle = nil }
local rowButtons = {} -- [itemId] = TextButton

local shopButton = Instance.new("TextButton")
shopButton.Size = UDim2.new(0, 90, 0, 40)
shopButton.Position = UDim2.new(1, -100, 0, 10)
shopButton.BackgroundColor3 = Color3.fromRGB(255, 220, 60)
shopButton.Text = "SHOP"
shopButton.TextColor3 = Color3.fromRGB(30, 30, 40)
shopButton.TextScaled = true
shopButton.Font = Enum.Font.GothamBold
shopButton.Parent = gui

local shopFrame = Instance.new("Frame")
shopFrame.Size = UDim2.new(0, 520, 0, 430)
shopFrame.Position = UDim2.new(0.5, -260, 0.5, -215)
shopFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
shopFrame.Visible = false
shopFrame.Parent = gui

local shopTitle = Instance.new("TextLabel")
shopTitle.Size = UDim2.new(1, -50, 0, 40)
shopTitle.Position = UDim2.new(0, 10, 0, 0)
shopTitle.BackgroundTransparency = 1
shopTitle.Text = "SLOP SHOP"
shopTitle.TextColor3 = Color3.fromRGB(255, 220, 60)
shopTitle.TextScaled = true
shopTitle.Font = Enum.Font.GothamBold
shopTitle.TextXAlignment = Enum.TextXAlignment.Left
shopTitle.Parent = shopFrame

local shopMessage = Instance.new("TextLabel")
shopMessage.Size = UDim2.new(1, -60, 0, 24)
shopMessage.Position = UDim2.new(0, 10, 0, 40)
shopMessage.BackgroundTransparency = 1
shopMessage.Text = ""
shopMessage.TextColor3 = Color3.fromRGB(255, 255, 255)
shopMessage.TextScaled = true
shopMessage.Font = Enum.Font.Gotham
shopMessage.TextXAlignment = Enum.TextXAlignment.Left
shopMessage.Parent = shopFrame

local closeButton = Instance.new("TextButton")
closeButton.Size = UDim2.new(0, 40, 0, 40)
closeButton.Position = UDim2.new(1, -40, 0, 0)
closeButton.BackgroundTransparency = 1
closeButton.Text = "X"
closeButton.TextColor3 = Color3.fromRGB(255, 255, 255)
closeButton.TextScaled = true
closeButton.Font = Enum.Font.GothamBold
closeButton.Parent = shopFrame

local shopList = Instance.new("ScrollingFrame")
shopList.Size = UDim2.new(1, -20, 1, -80)
shopList.Position = UDim2.new(0, 10, 0, 70)
shopList.BackgroundTransparency = 1
shopList.ScrollBarThickness = 6
shopList.CanvasSize = UDim2.new(0, 0, 0, #ShopCatalog.ITEMS * 70)
shopList.Parent = shopFrame

local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 6)
listLayout.Parent = shopList

local function refreshShopRows()
	for _, item in ipairs(ShopCatalog.ITEMS) do
		local button = rowButtons[item.Id]
		if button then
			local owned = shopState.Owned[item.Id] == true
			if item.Type == "Consumable" then
				button.Text = "Buy (" .. item.Price .. ")"
			elseif item.Type == "Passive" then
				button.Text = owned and "Owned" or "Buy (" .. item.Price .. ")"
			elseif owned then
				local equipped = (item.Type == "Trail" and shopState.EquippedTrail == item.Id)
					or (item.Type == "Title" and shopState.EquippedTitle == item.Id)
				button.Text = equipped and "Equipped" or "Equip"
			else
				button.Text = "Buy (" .. item.Price .. ")"
			end
		end
	end
end

for _, item in ipairs(ShopCatalog.ITEMS) do
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 64)
	row.BackgroundColor3 = Color3.fromRGB(50, 50, 65)
	row.BorderSizePixel = 0
	row.Parent = shopList

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, -120, 0, 24)
	nameLabel.Position = UDim2.new(0, 10, 0, 4)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = item.Name
	nameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	nameLabel.TextScaled = true
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.Parent = row

	local descLabel = Instance.new("TextLabel")
	descLabel.Size = UDim2.new(1, -120, 0, 32)
	descLabel.Position = UDim2.new(0, 10, 0, 28)
	descLabel.BackgroundTransparency = 1
	descLabel.Text = item.Description
	descLabel.TextColor3 = Color3.fromRGB(200, 200, 210)
	descLabel.TextScaled = true
	descLabel.Font = Enum.Font.Gotham
	descLabel.TextXAlignment = Enum.TextXAlignment.Left
	descLabel.TextWrapped = true
	descLabel.Parent = row

	local action = Instance.new("TextButton")
	action.Size = UDim2.new(0, 100, 0, 36)
	action.Position = UDim2.new(1, -110, 0, 14)
	action.BackgroundColor3 = Color3.fromRGB(140, 255, 90)
	action.Text = "Buy (" .. item.Price .. ")"
	action.TextColor3 = Color3.fromRGB(30, 30, 40)
	action.TextScaled = true
	action.Font = Enum.Font.GothamBold
	action.Parent = row
	rowButtons[item.Id] = action

	action.MouseButton1Click:Connect(function()
		local owned = shopState.Owned[item.Id] == true
		if owned and (item.Type == "Trail" or item.Type == "Title") then
			local ok, message = equipItemFn:InvokeServer(item.Id)
			shopMessage.Text = message or ""
		else
			local ok, message = buyItemFn:InvokeServer(item.Id)
			shopMessage.Text = message or ""
		end
		local ok, state = pcall(function()
			return getShopStateFn:InvokeServer()
		end)
		if ok and state then
			shopState = state
			refreshShopRows()
		end
	end)
end

local function setShopOpen(open)
	shopOpen = open
	shopFrame.Visible = open
	if open then
		local ok, state = pcall(function()
			return getShopStateFn:InvokeServer()
		end)
		if ok and state then
			shopState = state
			refreshShopRows()
		end
	end
end

shopButton.MouseButton1Click:Connect(function()
	setShopOpen(not shopOpen)
end)
closeButton.MouseButton1Click:Connect(function()
	setShopOpen(false)
end)

-- ---------------------------------------------------------------- Slap input

local charging = false
local chargeStart = 0
local chargeSound = nil -- wind-up sound while holding (boing pitched up)

local function startChargeSound()
	local entry = Config.SOUNDS and Config.SOUNDS.Charge
	if not entry or not entry.Id then
		return
	end
	local sound = Instance.new("Sound")
	sound.Name = "SlopCharge"
	sound.SoundId = "rbxassetid://" .. tostring(entry.Id)
	sound.Volume = entry.Volume or 0.5
	sound.PlaybackSpeed = 0.8
	sound.Parent = SoundService
	sound:Play()
	chargeSound = sound
end

local function stopChargeSound()
	if chargeSound then
		chargeSound:Stop()
		chargeSound:Destroy()
		chargeSound = nil
	end
end

local function startCharge()
	if charging then
		return
	end
	charging = true
	chargeStart = os.clock()
	chargeBack.Visible = true
	startChargeSound()
end

local function releaseCharge()
	if not charging then
		return
	end
	charging = false
	chargeBack.Visible = false
	stopChargeSound()
	local held = os.clock() - chargeStart
	local charge = math.clamp(held / Config.SLAP.ChargeTime, 0, 1)
	slapRemote:FireServer(charge)
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		startCharge()
	elseif input.KeyCode == Enum.KeyCode.R then
		ragdollRemote:FireServer()
	end
end)

UserInputService.InputEnded:Connect(function(input, gameProcessed)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		releaseCharge()
	end
end)

-- Quick tap on mobile: a short slap (no hold-to-charge on touch yet).
UserInputService.TouchTap:Connect(function(_position, gameProcessed)
	if gameProcessed then
		return
	end
	slapRemote:FireServer(0.25)
end)

-- Charge bar fill, updated every frame while holding.
RunService.RenderStepped:Connect(function()
	if charging then
		local charge = math.clamp((os.clock() - chargeStart) / Config.SLAP.ChargeTime, 0, 1)
		chargeFill.Size = UDim2.new(charge, 0, 1, 0)
		-- Wind-up rises in pitch as the charge builds.
		if chargeSound then
			chargeSound.PlaybackSpeed = 0.8 + charge * 0.9
		end
		if charge >= 1 then
			chargeFill.BackgroundColor3 = Color3.fromRGB(255, 60, 60)
			chargeText.Text = "MAX SLAP!"
		elseif charge >= Config.SLAP.RagdollCharge then
			chargeFill.BackgroundColor3 = Color3.fromRGB(255, 140, 0)
			chargeText.Text = "RAGDOLL SLAP!"
		else
			chargeFill.BackgroundColor3 = Color3.fromRGB(255, 220, 60)
			chargeText.Text = "HOLD TO CHARGE SLAP"
		end
	end
end)

-- ---------------------------------------------------------------- Server updates

roundStateEvent.OnClientEvent:Connect(function(state, timeLeft, scores, winnerName)
	local myKOs = scores and scores[player.Name] or 0
	kosLabel.Text = "KOs: " .. tostring(myKOs)
	if state == "Lobby" then
		stateLabel.Text = "LOBBY - next round in " .. tostring(timeLeft) .. "s"
	elseif state == "Round" then
		stateLabel.Text = "SLOP BRAWL - " .. tostring(timeLeft) .. "s left"
	elseif state == "Results" then
		if winnerName then
			stateLabel.Text = "WINNER: " .. winnerName .. "!"
		else
			stateLabel.Text = "ROUND OVER - nobody scored!"
		end
	else
		stateLabel.Text = state
	end
end)

slapFeedbackEvent.OnClientEvent:Connect(function(targetName, kind, amount)
	if kind == "HIT" then
		showFeedback("SLAPPED " .. targetName .. "! -" .. tostring(amount), Color3.fromRGB(255, 220, 60))
	elseif kind == "KO" then
		showFeedback("KO! " .. targetName .. " + " .. tostring(amount) .. " coins", Color3.fromRGB(140, 255, 90))
	elseif kind == "STYLE" then
		showFeedback("STYLE! Ragdoll Flyer + " .. tostring(amount) .. " coins", Color3.fromRGB(160, 80, 255))
	end
end)

-- Coins label follows the leaderstat.
local leaderstats = player:WaitForChild("leaderstats")
local coinsValue = leaderstats:WaitForChild("Slop Coins")
local function updateCoins()
	coinsLabel.Text = tostring(coinsValue.Value) .. " coins"
end
coinsValue.Changed:Connect(updateCoins)
updateCoins()

print("Bowski client is running. Hold click to charge a slap, press R to ragdoll.")
