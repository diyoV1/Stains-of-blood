--!strict
-- LoreCard (client, D-125): the reading card for a lore piece: an aged-paper card on the left middle of the screen with
-- the kind, the title and the whole text; it stays 8 s (longer texts a bit longer) or until the next one. Display only.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local LoreCard = {}

local gui: ScreenGui? = nil
local card: Frame? = nil
local head: TextLabel? = nil
local body: TextLabel? = nil
local token = 0

local function build()
	local g = Instance.new("ScreenGui")
	g.Name = "SoB_LoreCard"
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.DisplayOrder = 53
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0, 0.5)
	f.Position = UDim2.fromScale(0.03, 0.5)
	f.Size = UDim2.fromScale(0.3, 0.3)
	f.BackgroundColor3 = Color3.fromRGB(214, 198, 166)
	f.BackgroundTransparency = 1
	f.Visible = false
	f.Parent = g
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.04, 0)
	c.Parent = f
	local s = Instance.new("UIStroke")
	s.Color = Color3.fromRGB(110, 20, 18)
	s.Thickness = 2
	s.Parent = f
	local ar = Instance.new("UISizeConstraint")
	ar.MinSize = Vector2.new(260, 150)
	ar.Parent = f
	local h = Instance.new("TextLabel")
	h.BackgroundTransparency = 1
	h.Position = UDim2.fromScale(0.06, 0.05)
	h.Size = UDim2.fromScale(0.88, 0.17)
	h.Font = Enum.Font.Creepster
	h.TextScaled = true
	h.TextXAlignment = Enum.TextXAlignment.Left
	h.TextColor3 = Color3.fromRGB(120, 18, 16)
	h.Parent = f
	local b = Instance.new("TextLabel")
	b.BackgroundTransparency = 1
	b.Position = UDim2.fromScale(0.06, 0.25)
	b.Size = UDim2.fromScale(0.88, 0.7)
	b.Font = Enum.Font.Merriweather
	b.TextScaled = true
	b.TextWrapped = true
	b.TextXAlignment = Enum.TextXAlignment.Left
	b.TextYAlignment = Enum.TextYAlignment.Top
	b.TextColor3 = Color3.fromRGB(40, 28, 22)
	b.Parent = f
	local tc = Instance.new("UITextSizeConstraint")
	tc.MaxTextSize = 22
	tc.Parent = b
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui, card, head, body = g, f, h, b
end

function LoreCard.show(kindWord: string, title: string, text: string)
	if gui == nil then
		build()
	end
	local f, h, b = card :: Frame, head :: TextLabel, body :: TextLabel
	token += 1
	local my = token
	h.Text = string.upper(kindWord) .. "  ·  " .. title
	b.Text = text
	f.Visible = true
	f.BackgroundTransparency = 1
	TweenService:Create(f, TweenInfo.new(0.35), { BackgroundTransparency = 0.05 }):Play()
	task.delay(8 + #text / 60, function()
		if my == token then
			local t = TweenService:Create(f, TweenInfo.new(0.6), { BackgroundTransparency = 1 })
			t:Play()
			t.Completed:Once(function()
				if my == token then
					f.Visible = false
				end
			end)
		end
	end)
end

return LoreCard
