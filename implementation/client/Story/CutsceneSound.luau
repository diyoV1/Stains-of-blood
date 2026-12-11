--!strict
-- CutsceneSound (client, D-140): everything you hear in a cutscene besides the music (FoleyConfig).
--   begin(scene, names)   the scene's background loops, and its spoken lines start loading
--   update(...)           footsteps of whoever is walking, and the line on screen is spoken
--   pose / fx             the sound of a pose or of a screen effect
--   stop()                silence (scene over)    clear()  also forgets the recordings (cutscene over)
-- Voices are Roblox text-to-speech, loaded a little ahead; a line whose voice is not ready just shows as text.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Foley = require(Shared:WaitForChild("FoleyConfig"))
local Cutscene = require(Shared:WaitForChild("CutsceneConfig"))
local MenuState = require(script.Parent.Parent:WaitForChild("MainMenu"):WaitForChild("MenuState"))
local ActorRig = require(script.Parent:WaitForChild("ActorRig"))
local L = Foley.Logic

local CutsceneSound = {}

type Spoken = { tts: any, style: string?, speed: number }

local loops: { Sound } = {}
local ready: { [string]: Spoken } = {} -- "speaker|text" -> loaded voice
local speaking: any = nil
local spokenLine: any = nil
local footfalls: { [any]: number } = {}
local session = 0 -- goes up whenever a scene ends: late loads are thrown away
local tokens = Foley.VOICE_BUDGET
local tokensAt = os.clock()
local chain: { [string]: any } = {} -- the voice's way out: "clear" / "radio" / "demon" -> first node

local function master(): number
	return MenuState.get().volume
end

local function one(h: Foley.Hit?, k: number?)
	if h == nil then
		return
	end
	local volume = h.volume * (k or 1) * master()
	if volume <= 0.01 then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = h.ids[math.random(#h.ids)]
	s.Volume = volume
	s.PlaybackSpeed = h.low + math.random() * (h.high - h.low)
	s.Parent = SoundService
	s:Play()
	task.delay(8, function()
		s:Destroy()
	end)
end

-- Voice routing --------------------------------------------------------------------------------------------------

local function wire(from: Instance, to: Instance)
	local w = Instance.new("Wire")
	w.SourceInstance, w.TargetInstance = from, to
	w.Parent = to
end

local function route(style: string?): Instance
	local key = style or "clear"
	if chain[key] then
		return chain[key]
	end
	local folder = SoundService:FindFirstChild("SoB_Voices")
	if folder == nil then
		folder = Instance.new("Folder");
		(folder :: Instance).Name = "SoB_Voices"
		(folder :: Instance).Parent = SoundService
	end
	local out = Instance.new("AudioDeviceOutput")
	out.Parent = folder
	local first: Instance = out
	if key == "radio" then
		-- a small speaker: no lows, no highs, a bit of grit
		local filter = Instance.new("AudioFilter")
		filter.FilterType = Enum.AudioFilterType.Bandpass
		filter.Frequency, filter.Q = 1500, 0.8
		local grit = Instance.new("AudioDistortion")
		grit.Level = 0.35
		filter.Parent, grit.Parent = folder, folder
		wire(filter, grit)
		wire(grit, out)
		first = filter
	elseif key == "demon" then
		local hall = Instance.new("AudioReverb")
		hall.DecayTime, hall.WetLevel = 4, -4
		hall.Parent = folder
		wire(hall, out)
		first = hall
	end
	chain[key] = first
	return first
end

local function refill()
	local now = os.clock()
	tokens = math.min(Foley.VOICE_BUDGET, tokens + (now - tokensAt) * Foley.VOICE_REFILL)
	tokensAt = now
end

local function lineKey(who: string, text: string): string
	return who .. "|" .. text
end

local function loadVoice(who: string, text: string): Spoken?
	local v = L.voice(who)
	local tts = Instance.new("AudioTextToSpeech")
	tts.Text = L.spoken(text)
	tts.VoiceId, tts.Pitch, tts.Speed = v.id, v.pitch, v.speed
	local first = route(v.style)
	tts.Parent = first.Parent
	wire(tts, first)
	local ok, status = pcall(function()
		return tts:LoadAsync()
	end)
	if not ok or status ~= Enum.AssetFetchStatus.Success then
		tts:Destroy()
		return nil
	end
	return { tts = tts, style = v.style, speed = v.speed }
end

-- Loads the scene's lines in order, inside the request budget.
local function loadVoices(scene: Cutscene.Scene, names: { string }, startedAt: number, mine: number)
	local lines = table.clone(scene.lines)
	table.sort(lines, function(x, y)
		return x.t < y.t
	end)
	for _, line in lines do
		local text = Cutscene.logic.fill(line.text, names)
		local key = lineKey(line.who, text)
		while session == mine and ready[key] == nil and Workspace:GetServerTimeNow() - startedAt < line.t do
			refill()
			if L.maySpeak(tokens, line.d) then
				tokens -= 1
				local got = loadVoice(line.who, text)
				if got then
					if ready[key] then
						got.tts:Destroy()
					else
						ready[key] = got
					end
				end
				break
			elseif line.d < Foley.VOICE_LONG then
				break -- a short line gives way to the next long one
			end
			task.wait(0.5)
		end
		if session ~= mine then
			return
		end
	end
end

local function hush()
	if speaking then
		pcall(function()
			speaking:Stop()
		end)
		speaking = nil
	end
	spokenLine = nil
end

------------------------------------------------------------------------------------------------ scene

function CutsceneSound.begin(scene: Cutscene.Scene, names: { string }, startedAt: number)
	CutsceneSound.stop()
	local mine = session
	for _, l in L.ambience(scene.set) do
		local s = Instance.new("Sound")
		s.Name = "SoB_Ambience"
		s.SoundId, s.Looped, s.PlaybackSpeed, s.Volume = l.id, true, l.speed, 0
		s.Parent = SoundService
		s:Play()
		TweenService:Create(s, TweenInfo.new(1.5), { Volume = l.volume * master() }):Play()
		table.insert(loops, s)
	end
	if master() > 0 then
		task.spawn(loadVoices, scene, names, startedAt, mine)
	end
end

function CutsceneSound.update(scene: Cutscene.Scene, actors: { [string]: ActorRig.Actor }, line: any, names: { string })
	local cam = Workspace.CurrentCamera
	local now = os.clock()
	if cam then
		for _, a in actors do
			if a.walkTo and not a.hidden and a.kind ~= "prop" and now < a.walkStart + a.walkTime then
				local n = L.footfall(now - a.walkStart)
				if footfalls[a] ~= n then
					footfalls[a] = n
					local k = L.near((ActorRig.chest(a) - cam.CFrame.Position).Magnitude)
					local step = L.step(scene.set)
					one(step, k * math.clamp(a.scale, 1, 2))
				end
			end
		end
	end
	if line ~= spokenLine then
		hush()
		spokenLine = line
		if line then
			local got = ready[lineKey(line.who, Cutscene.logic.fill(line.text, names))]
			if got then
				got.tts.Volume = Foley.VOICE_VOLUME * master()
				got.tts.PlaybackSpeed = L.fit(got.tts.TimeLength, line.d)
				got.tts.TimePosition = 0
				got.tts:Play()
				speaking = got.tts
			end
		end
	end
end

function CutsceneSound.pose(actor: ActorRig.Actor, pose: string)
	if actor.hidden or actor.kind == "prop" then
		return
	end
	local cam = Workspace.CurrentCamera
	local k = if cam then L.near((ActorRig.chest(actor) - cam.CFrame.Position).Magnitude) else 1
	one(L.pose(pose, actor.glow), k)
end

function CutsceneSound.fx(name: string)
	one(Foley.FX[name])
end

function CutsceneSound.stop()
	session += 1
	hush()
	table.clear(footfalls)
	for _, s in loops do
		TweenService:Create(s, TweenInfo.new(0.8), { Volume = 0 }):Play()
		task.delay(0.9, function()
			s:Destroy()
		end)
	end
	table.clear(loops)
end

function CutsceneSound.clear()
	CutsceneSound.stop()
	for _, v in ready do
		v.tts:Destroy()
	end
	table.clear(ready)
end

return CutsceneSound
