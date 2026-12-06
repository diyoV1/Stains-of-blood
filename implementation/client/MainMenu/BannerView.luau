--!strict
-- BannerView (client, D-109): draws a BannerConfig banner as a GUI frame — used by the PROFILE panel, the scoreboards
-- and the PvP "killed by" card. NORMAL: gradient + big faint motif + rim. LEGENDARY: the gradient flows, a shine
-- sweeps across, the rim pulses, embers rise, and a "LEGENDARY" tag. Presentation only.
-- BannerView.make(parent, id, opts) -> Frame (size / position it yourself). One shared RenderStepped drives every
-- animated banner; destroyed banners drop out of it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Banner = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BannerConfig"))

local L = Banner.logic

local BannerView = {}

export type Options = {
	title: string?, -- big text (default: the banner's name)
	sub: string?, -- small text under it
	tag: boolean?, -- show the NORMAL / LEGENDARY tag (default true)
	zIndex: number?,
	locked: boolean?, -- greyed, with a lock
}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

type Live = { frame: Frame, grad: UIGradient, shine: Frame, rim: UIStroke, embers: { Frame }, seed: number }
local live: { Live } = {}
local loop: RBXScriptConnection? = nil

local function step()
	local t = os.clock()
	local i = 1
	while i <= #live do
		local a = live[i]
		if a.frame.Parent == nil then
			table.remove(live, i)
		else
			if a.frame.Visible then
				a.grad.Offset = Vector2.new(math.sin(t * 0.6 + a.seed) * 0.35, 0)
				a.grad.Rotation = (t * 12 + a.seed * 40) % 360
				local s = ((t * 0.45 + a.seed) % 1.6) - 0.3
				a.shine.Position = UDim2.fromScale(s, 0.5)
				a.rim.Transparency = 0.15 + 0.35 * (0.5 + 0.5 * math.sin(t * 3 + a.seed))
				for k, e in a.embers do
					local u = ((t * (0.25 + k * 0.03) + k * 0.37 + a.seed) % 1)
					e.Position = UDim2.fromScale((k * 0.137 + a.seed) % 1, 1.05 - u * 1.1)
					e.BackgroundTransparency = 0.2 + 0.8 * u
				end
			end
			i += 1
		end
	end
	if #live == 0 and loop then
		loop:Disconnect()
		loop = nil
	end
end

local function label(parent: Instance, text: string, size: UDim2, pos: UDim2, font: Enum.Font, color: Color3, z: number)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = pos
	l.Font = font
	l.TextScaled = true
	l.TextColor3 = color
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Text = text
	l.ZIndex = z
	l.Parent = parent
	return l
end

function BannerView.make(parent: Instance, id: number, opts: Options?): Frame
	local o: Options = opts or {}
	local b = L.get(id) or (L.get(Banner.config.DEFAULT) :: Banner.Banner)
	local z = o.zIndex or 1
	local f = Instance.new("Frame")
	f.Name = "Banner_" .. b.id
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.BorderSizePixel = 0
	f.ClipsDescendants = true
	f.ZIndex = z
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.12, 0)
	corner.Parent = f
	local grad = Instance.new("UIGradient")
	local stops = {}
	for k, c in b.colors do
		table.insert(stops, ColorSequenceKeypoint.new((k - 1) / (#b.colors - 1), rgb(c)))
	end
	grad.Color = ColorSequence.new(stops)
	grad.Rotation = b.rotation
	grad.Parent = f
	local rim = Instance.new("UIStroke")
	rim.Color = rgb(b.rim)
	rim.Thickness = if b.legendary then 3 else 2
	rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rim.Parent = f

	local motif = label(
		f,
		b.motif,
		UDim2.fromScale(0.42, 1.3),
		UDim2.fromScale(0.62, -0.15),
		Enum.Font.GothamBlack,
		rgb(b.text),
		z + 1
	)
	motif.TextTransparency = 0.78
	motif.TextXAlignment = Enum.TextXAlignment.Center

	local title = label(
		f,
		string.upper(o.title or b.name),
		UDim2.fromScale(0.8, if o.sub then 0.46 else 0.6),
		UDim2.fromScale(0.05, if o.sub then 0.1 else 0.2),
		Enum.Font.GothamBlack,
		rgb(b.text),
		z + 3
	)
	title.TextStrokeTransparency = 0.6
	if o.sub then
		local sub = label(
			f,
			o.sub,
			UDim2.fromScale(0.8, 0.28),
			UDim2.fromScale(0.05, 0.6),
			Enum.Font.GothamBold,
			rgb(b.text),
			z + 3
		)
		sub.TextTransparency = 0.15
	end
	if o.tag ~= false then
		local tag = label(
			f,
			if b.legendary then "LEGENDARY" else "",
			UDim2.fromScale(0.3, 0.2),
			UDim2.fromScale(0.68, 0.06),
			Enum.Font.GothamBlack,
			Color3.fromRGB(255, 215, 120),
			z + 3
		)
		tag.TextXAlignment = Enum.TextXAlignment.Right
		tag.TextStrokeTransparency = 0.4
	end

	if o.locked then
		local shade = Instance.new("Frame")
		shade.Size = UDim2.fromScale(1, 1)
		shade.BackgroundColor3 = Color3.new(0, 0, 0)
		shade.BackgroundTransparency = 0.35
		shade.BorderSizePixel = 0
		shade.ZIndex = z + 4
		shade.Parent = f
		local lock = label(
			f,
			"🔒",
			UDim2.fromScale(0.2, 0.6),
			UDim2.fromScale(0.78, 0.2),
			Enum.Font.GothamBlack,
			Color3.new(1, 1, 1),
			z + 5
		)
		lock.TextXAlignment = Enum.TextXAlignment.Center
		f.Parent = parent
		return f
	end

	if b.legendary then
		local shine = Instance.new("Frame")
		shine.Name = "Shine"
		shine.AnchorPoint = Vector2.new(0.5, 0.5)
		shine.Size = UDim2.fromScale(0.12, 2)
		shine.Rotation = 20
		shine.BackgroundColor3 = Color3.new(1, 1, 1)
		shine.BorderSizePixel = 0
		shine.ZIndex = z + 2
		local sg = Instance.new("UIGradient")
		sg.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		sg.Parent = shine
		shine.Parent = f
		local embers: { Frame } = {}
		for k = 1, 7 do
			local e = Instance.new("Frame")
			e.Size = UDim2.fromScale(0.012, 0.05)
			e.SizeConstraint = Enum.SizeConstraint.RelativeXY
			e.BackgroundColor3 = rgb(b.rim)
			e.BorderSizePixel = 0
			e.ZIndex = z + 2
			local ec = Instance.new("UICorner")
			ec.CornerRadius = UDim.new(1, 0)
			ec.Parent = e
			e.Parent = f
			embers[k] = e
		end
		table.insert(
			live,
			{ frame = f, grad = grad, shine = shine, rim = rim, embers = embers, seed = (b.id % 7) * 0.31 }
		)
		if loop == nil then
			loop = RunService.RenderStepped:Connect(step)
		end
	end
	f.Parent = parent
	return f
end

-- A player's banner id as everyone sees it (the replicated attribute; default when missing).
function BannerView.idOf(player: Player?): number
	local v = player and player:GetAttribute(Banner.config.ATTRIBUTE)
	return if type(v) == "number" then v else Banner.config.DEFAULT
end

-- Player by name or the local player (helper for HUD code that has only a name).
function BannerView.player(name: string?): Player?
	if name == nil then
		return Players.LocalPlayer
	end
	return Players:FindFirstChild(name) :: Player?
end

return BannerView
