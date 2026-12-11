--!strict
-- MusicController (client, D-131): one music player for the whole game (MusicConfig).
--   set(layer, key)   a layer asks for a track ("story" = the mission, "cutscene" = the scene); nil = no wish
--   sfx(name, volume?, speed?)   a one-shot cinematic sound
-- The base layers look after themselves: the menu track until you press PLAY, dread while rounds run, the boss track
-- while a boss is alive, the sad one on game over. Tracks cross-fade; loudness follows the menu's volume setting.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Music = require(Shared:WaitForChild("MusicConfig"))
local RoundConfig = require(Shared:WaitForChild("RoundConfig"))
local MenuState = require(script.Parent:WaitForChild("MainMenu"):WaitForChild("MenuState"))
local C, L = Music.config, Music.logic

local MusicController = {}

local started = false
local wants: { [string]: string } = {}
local playing: string? = nil
local current: Sound? = nil

local function master(): number
	local ok, v = pcall(function()
		return MenuState.get().volume
	end)
	return if ok and type(v) == "number" then v else 0.8
end

local function refresh()
	local key = L.pick(wants)
	if key == playing then
		return
	end
	playing = key
	local old = current
	current = nil
	if old then
		TweenService:Create(old, TweenInfo.new(C.FADE), { Volume = 0 }):Play()
		task.delay(C.FADE + 0.1, function()
			old:Destroy()
		end)
	end
	if key == nil then
		return
	end
	local track = C.TRACKS[key]
	local s = Instance.new("Sound")
	s.Name = "SoB_Music_" .. key
	s.SoundId = track.id
	s.Looped = true
	s.Volume = 0
	s.Parent = SoundService
	s:Play()
	TweenService:Create(s, TweenInfo.new(C.FADE), { Volume = track.volume * master() }):Play()
	current = s
end

function MusicController.set(layer: string, key: string?)
	wants[layer] = key :: any
	if started then
		refresh()
	end
end

function MusicController.sfx(name: string, volume: number?, speed: number?)
	local id = C.SFX[name]
	if id == nil or id == "" then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = (volume or 0.8) * master()
	s.PlaybackSpeed = speed or 1
	s.Parent = SoundService
	s:Play()
	task.delay(12, function()
		s:Destroy()
	end)
end

local function base()
	local player = Players.LocalPlayer
	local state = ReplicatedStorage:FindFirstChild(RoundConfig.STATE_FOLDER)
	local inGame = player:GetAttribute(RoundConfig.IN_GAME_ATTRIBUTE) == true
	local round = state and state:GetAttribute("RoundState")
	wants.base = if not inGame then "menu" elseif round == "GameOver" then "sad" else "dread"
	wants.boss = (
		if inGame and state and state:GetAttribute("BossActive") == true and round ~= "GameOver" then "boss" else nil
	) :: any
	local song = ReplicatedStorage:GetAttribute(C.SECRET_ATTRIBUTE) -- D-138
	local on = type(song) == "number" and workspace:GetServerTimeNow() - song < C.SECRET_TIME
	wants.secret = (if on and inGame and round ~= "GameOver" then "secret" else nil) :: any
	refresh()
end

function MusicController.start()
	if started then
		return
	end
	started = true
	while true do
		base()
		local s, key = current, playing
		if s and key and s.Volume > 0 then
			-- follow the volume setting once the fade in is over
			local goal = C.TRACKS[key].volume * master()
			if s.TimePosition > C.FADE + 0.5 and math.abs(s.Volume - goal) > 0.01 then
				s.Volume = goal
			end
		elseif s and key and master() > 0 and s.TimePosition > C.FADE + 0.5 then
			s.Volume = C.TRACKS[key].volume * master()
		end
		task.wait(0.5)
	end
end

return MusicController
