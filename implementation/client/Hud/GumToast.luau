--!strict
-- GumToast (2026-12-04): when the Hexball machine hands you one (Player attribute LastGum "<id>|<n>"), a coloured card
-- drops in at the top centre with its name and effect, holds, then fades. Below it, a small line lists your active
-- hexballs (attribute ActiveGums). Presentation only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local GumConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GumConfig"))
local HudConfig = require(script.Parent:WaitForChild("HudConfig"))
local HudUi = require(script.Parent:WaitForChild("HudUi"))

local GumToast = {}

function GumToast.new(parent: GuiObject)
	local player = Players.LocalPlayer
	local card = HudUi.panel({
		name = "GumToast",
		parent = parent,
		anchor = Vector2.new(0.5, 0),
		size = UDim2.fromScale(0.26, 0.085),
		position = UDim2.fromScale(0.5, -0.15),
	})
	card.Visible = false
	local stroke = HudUi.stroke(card, HudConfig.COLOR_GOLD, 2, 0)
	local title = HudUi.label({
		name = "Title",
		parent = card,
		text = "",
		size = UDim2.fromScale(0.92, 0.5),
		position = UDim2.fromScale(0.04, 0.06),
		color = HudConfig.COLOR_BONE,
		zindex = 6,
		minSize = 10,
		maxSize = 30,
		stroke = 1,
	})
	local body = HudUi.label({
		name = "Body",
		parent = card,
		text = "",
		size = UDim2.fromScale(0.92, 0.36),
		position = UDim2.fromScale(0.04, 0.58),
		color = HudConfig.COLOR_ASH,
		zindex = 6,
		minSize = 8,
		maxSize = 18,
		stroke = 1,
	})
	local active = HudUi.label({
		name = "ActiveGums",
		parent = parent,
		text = "",
		size = UDim2.fromScale(0.4, 0.03),
		position = UDim2.fromScale(0.3, 0.115),
		color = HudConfig.COLOR_GOLD,
		zindex = 5,
		minSize = 8,
		maxSize = 18,
		stroke = 1,
	})

	local token = 0
	local function show()
		local raw = player:GetAttribute(GumConfig.LAST_ATTRIBUTE)
		if type(raw) ~= "string" then
			return
		end
		local id = string.split(raw, "|")[1]
		local g = GumConfig.get(id)
		if g == nil then
			return
		end
		token += 1
		local my = token
		local color = Color3.fromRGB(g.color[1], g.color[2], g.color[3])
		stroke.Color = color
		title.Text = string.upper(g.name)
		title.TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.35)
		body.Text = g.blurb
		card.Visible = true
		card.Position = UDim2.fromScale(0.5, -0.15)
		TweenService:Create(card, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Position = UDim2.fromScale(0.5, 0.02),
		}):Play()
		task.delay(3.2, function()
			if my ~= token then
				return
			end
			local out = TweenService:Create(card, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Position = UDim2.fromScale(0.5, -0.15),
			})
			out.Completed:Once(function()
				if my == token then
					card.Visible = false
				end
			end)
			out:Play()
		end)
	end
	local function refreshActive()
		local raw = player:GetAttribute(GumConfig.ACTIVE_ATTRIBUTE)
		local names: { string } = {}
		if type(raw) == "string" and raw ~= "" then
			for _, id in string.split(raw, ",") do
				local g = GumConfig.get(id)
				if g then
					table.insert(names, g.name)
				end
			end
		end
		active.Text = if #names > 0 then "\u{25C9} " .. table.concat(names, "  \u{25C9} ") else ""
	end
	player:GetAttributeChangedSignal(GumConfig.LAST_ATTRIBUTE):Connect(show)
	player:GetAttributeChangedSignal(GumConfig.ACTIVE_ATTRIBUTE):Connect(refreshActive)
	refreshActive()
end

return GumToast
