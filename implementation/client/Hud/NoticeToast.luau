--!strict
-- NoticeToast (client, 2026-12-05): one short line in the upper middle of the screen for server events that only this
-- player needs to know about. The server writes a Player attribute "<text>|<anything unique>"; each change shows the
-- text for a moment. Presentation only.
--   RiteToast    (gap step 15): "<rite name>" -> "EMBER RITE BOUND TO YOUR GUN"
--   NoticeToast  (any step):    "<text>"      -> shown as it is
-- Other modules may call NoticeToast.show(text) directly.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local NoticeToast = {}

local label: TextLabel? = nil
local token = 0

function NoticeToast.show(text: string, color: Color3?)
	local l = label
	if l == nil then
		return
	end
	token += 1
	local my = token
	l.Text = string.upper(text)
	l.TextColor3 = color or Color3.fromRGB(255, 200, 120)
	l.TextTransparency = 0
	l.TextStrokeTransparency = 0.3
	task.delay(2.6, function()
		if my == token then
			TweenService:Create(l, TweenInfo.new(0.8), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

function NoticeToast.start()
	if label then
		return
	end
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "SoB_Notice"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 9
	gui.Parent = player:WaitForChild("PlayerGui")
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = UDim2.fromScale(0.5, 0.2)
	l.Size = UDim2.fromScale(0.6, 0.045)
	l.BackgroundTransparency = 1
	l.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
	l.TextScaled = true
	l.TextStrokeColor3 = Color3.new(0, 0, 0)
	l.TextTransparency = 1
	l.TextStrokeTransparency = 1
	l.Parent = gui
	label = l
	local function watch(attr: string, format: (string) -> string, color: Color3?)
		player:GetAttributeChangedSignal(attr):Connect(function()
			local raw = player:GetAttribute(attr)
			if type(raw) == "string" then
				NoticeToast.show(format(string.split(raw, "|")[1]), color)
			end
		end)
	end
	watch("RiteToast", function(name: string): string
		return name .. " bound to your gun"
	end, Color3.fromRGB(255, 150, 60))
	-- D-129 / D-132: this session cannot be saved (the server could not read the saved copy)
	local function saveOff()
		if player:GetAttribute("SaveOff") == true then
			NoticeToast.show("Your progress can't be saved right now - rejoin to fix it", Color3.fromRGB(255, 110, 90))
		end
	end
	player:GetAttributeChangedSignal("SaveOff"):Connect(saveOff)
	player:GetAttributeChangedSignal("MenuOpen"):Connect(function()
		if player:GetAttribute("MenuOpen") ~= true then
			task.delay(2, saveOff)
		end
	end)
	watch("NoticeToast", function(text: string): string
		return text
	end)
end

return NoticeToast
