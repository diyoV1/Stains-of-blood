--!strict
-- HudController: owns the in-game HUD (client only; presentation of state the server already decided).
--   HudController.start()                       build the HUD (call once, after MenuController.start())
--   HudController.showHitMarker(isHeadshot)     for the future weapon step
--   HudController.showPoints(amount, isHeadshot) floating "+points" popup
-- The HUD is hidden while the LocalPlayer attribute "MenuOpen" is true (set by MenuController) and shown after PLAY.
-- Layout (approved 2026-12-01): minimap top-left, round top-right, crosshair centre, health + Blood points
-- bottom-left, gun panel bottom-right. Two ScreenGuis: "Hud" (inside the device safe area) and "HudOverlay"
-- (full bleed, for the damage vignette).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FxSettings = require(Shared:WaitForChild("FxSettings"))
local MenuSettings = require(Shared:WaitForChild("MenuSettings"))
local MenuState = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("MenuState"))
local CenterFx = require(script.Parent:WaitForChild("CenterFx"))
local DamageVignette = require(script.Parent:WaitForChild("DamageVignette"))
local HitDirection = require(script.Parent:WaitForChild("HitDirection"))
local GumToast = require(script.Parent:WaitForChild("GumToast"))
local InventoryHud = require(script.Parent:WaitForChild("InventoryHud"))
local GunPanel = require(script.Parent:WaitForChild("GunPanel"))
local HudConfig = require(script.Parent:WaitForChild("HudConfig"))
local HudUi = require(script.Parent:WaitForChild("HudUi"))
local Minimap = require(script.Parent:WaitForChild("Minimap"))
local RoundBanner = require(script.Parent:WaitForChild("RoundBanner"))
local StatusPanel = require(script.Parent:WaitForChild("StatusPanel"))

local HudController = {}

local player = Players.LocalPlayer
local started = false
local centerFx: CenterFx.Instance_? = nil

local function newGui(name: string, order: number, safeInsets: boolean): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = order
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	pcall(function()
		gui.ScreenInsets = if safeInsets then Enum.ScreenInsets.DeviceSafeInsets else Enum.ScreenInsets.None
	end)
	return gui
end

-- Weapon step hooks. Safe to call before start() (ignored).
function HudController.showHitMarker(isHeadshot: boolean)
	if centerFx then
		centerFx.showHitMarker(isHeadshot == true)
	end
end

function HudController.showPoints(amount: number, isHeadshot: boolean)
	if centerFx then
		centerFx.showPoints(amount, isHeadshot == true)
	end
end

function HudController.start()
	if started then
		return
	end
	started = true

	local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
	local touch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	local ctx: HudUi.Ctx = { touch = touch, density = MenuState.effectDensity }

	-- our own health bar replaces the default one
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	end)

	local gui = newGui("Hud", 50, true)
	local overlayGui = newGui("HudOverlay", 51, false)

	-- "Scaled" follows the UI size setting (counter-sized so it still fills the screen), "Shake" jitters on round change
	local scaled = HudUi.frame({ name = "Scaled", parent = gui, anchor = Vector2.new(0.5, 0.5), transparency = 1 })
	scaled.Position = UDim2.fromScale(0.5, 0.5)
	local uiScale = Instance.new("UIScale")
	uiScale.Parent = scaled
	local shake = HudUi.frame({ name = "Shake", parent = scaled, transparency = 1 })
	local overlayRoot = HudUi.frame({ name = "Root", parent = overlayGui, transparency = 1 })

	local shakeLeft = 0
	local rng = Random.new()
	local function startShake()
		if ctx.density() > 0 and FxSettings.motion() >= 1 then
			shakeLeft = HudConfig.SHAKE_TIME
		end
	end

	-- 2026-12-07: PvP has no zombies, rounds or Blood: no minimap (zombie dots), no round banner, no points row
	local pvp = game:GetService("ReplicatedStorage"):GetAttribute("GameMode") == "Deathmatch"
	local minimap = if pvp then nil else Minimap.new(shake, touch)
	local round = if pvp then nil else RoundBanner.new(shake, ctx, startShake)
	local vignette = DamageVignette.new(overlayRoot)
	HitDirection.new(overlayRoot) -- UI pass 2026-12-04: red arc toward the zombie that hit you
	GumToast.new(scaled) -- 2026-12-04 hexball pick-up card + active list
	InventoryHud.new(scaled, ctx) -- 2026-12-04 armor, bandage / medkit slots, bag card (B)
	local status = StatusPanel.new(shake, ctx, vignette.hit)
	if pvp then
		local points = shake:FindFirstChild("Points", true)
		if points and points:IsA("GuiObject") then
			points.Visible = false
		end
	end
	GunPanel.new(shake, ctx) -- attribute-driven, no per-frame work
	local fx = CenterFx.new(shake, ctx)
	centerFx = fx

	local function applySettings()
		local scale = MenuSettings.uiScale(MenuState.get().uiSize)
		uiScale.Scale = scale
		scaled.Size = UDim2.fromScale(1 / scale, 1 / scale)
	end
	MenuState.changed.connect(applySettings)
	applySettings()

	local function applyVisibility()
		local show = player:GetAttribute(HudConfig.MENU_ATTRIBUTE) ~= true
		gui.Enabled = show
		overlayGui.Enabled = show
	end
	player:GetAttributeChangedSignal(HudConfig.MENU_ATTRIBUTE):Connect(applyVisibility)
	applyVisibility()

	RunService.RenderStepped:Connect(function(dt: number)
		if not gui.Enabled then
			return
		end
		if minimap then
			minimap.step(dt)
		end
		if round then
			round.step(dt)
		end
		status.step(dt)
		if shakeLeft > 0 then
			shakeLeft = math.max(0, shakeLeft - dt)
			local strength = HudConfig.SHAKE_PIXELS * (shakeLeft / HudConfig.SHAKE_TIME)
			shake.Position = UDim2.fromOffset(rng:NextNumber(-1, 1) * strength, rng:NextNumber(-1, 1) * strength)
		elseif shake.Position ~= UDim2.fromOffset(0, 0) then
			shake.Position = UDim2.fromOffset(0, 0)
		end
	end)

	gui.Parent = playerGui
	overlayGui.Parent = playerGui
end

return HudController
