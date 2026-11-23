-- SOUND-001: 効果音と BGM（クライアントだけ・見た目と同じ「かざり」。当たり・勝ち負けには関係しない）。
-- 音の番号は Config.SOUND.IDS。0 のものは鳴らさない（アップロード前でも、こわれずに無音で動く）。
-- 音は全部このゲームのために作ったもの（assets/audio/gen_sounds.py）。ほかの人の曲・音は使わない。
-- 「音：ON／OFF」は、この回の遊びのあいだだけ覚える（保存しない）。
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local S = Config.SOUND

local SoundFx = {}

local group: SoundGroup? = nil
local sounds: { [string]: Sound } = {} -- 画面の音（どこにいても同じ大きさ）
local bgm: Sound? = nil
local enabled = true
local lastPlayed: { [string]: number } = {}
local lastHit = 0

local function idOf(name: string): number
	local id = S.IDS[name]
	return (typeof(id) == "number" and id > 0) and id or 0
end

local function newSound(name: string, parent: Instance): Sound?
	local id = idOf(name)
	if not S.ENABLED or id == 0 or group == nil then
		return nil
	end
	local sound = Instance.new("Sound")
	sound.Name = "Fx_" .. name
	sound.SoundId = "rbxassetid://" .. tostring(id)
	sound.Volume = S.VOLUME[name] or 0.5
	sound.SoundGroup = group
	sound.Parent = parent
	return sound
end

-- 画面の音を 1 回鳴らす。同じ音は MIN_GAP 秒より短い間隔では重ねない（連打で音がうるさくならない）
function SoundFx.play(name: string)
	local sound = sounds[name]
	if not sound or not enabled then
		return
	end
	local now = os.clock()
	if lastPlayed[name] and now - lastPlayed[name] < S.MIN_GAP then
		return
	end
	lastPlayed[name] = now
	sound.TimePosition = 0
	sound:Play()
end

-- その人のいる場所で鳴らす（遠いと小さい）。鳴り終わったら消す
function SoundFx.playAt(name: string, character: Model?)
	if not enabled or character == nil then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local key = name .. "@" .. character.Name
	local now = os.clock()
	if lastPlayed[key] and now - lastPlayed[key] < S.MIN_GAP then
		return
	end
	lastPlayed[key] = now
	local sound = newSound(name, root)
	if not sound then
		return
	end
	sound.RollOffMode = Enum.RollOffMode.Linear
	sound.RollOffMinDistance = S.ROLLOFF_MIN
	sound.RollOffMaxDistance = S.ROLLOFF_MAX
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
	task.delay(4, function() -- 読み込めなかったときも残さない
		if sound.Parent then
			sound:Destroy()
		end
	end)
end

-- 当たりの音。同じ 1 発で 2 回鳴らさない（自分の「当たった」の知らせと、相手ののけぞりの知らせが両方届くため）
function SoundFx.hit(heavy: boolean, character: Model?)
	local now = os.clock()
	if now - lastHit < S.HIT_GAP then
		return
	end
	lastHit = now
	local name = heavy and "hit_heavy" or "hit_light"
	if character then
		SoundFx.playAt(name, character)
	else
		SoundFx.play(name)
	end
end

function SoundFx.isEnabled(): boolean
	return enabled
end

-- 音が 1 つでも入っているか（入っていなければ、「音」のボタンを出さない）
function SoundFx.available(): boolean
	return bgm ~= nil or next(sounds) ~= nil
end

function SoundFx.setEnabled(on: boolean)
	enabled = on
	if group then
		group.Volume = on and 1 or 0
	end
	if bgm then
		if on and not bgm.IsPlaying then
			bgm:Play()
		elseif not on and bgm.IsPlaying then
			bgm:Pause()
		end
	end
end

function SoundFx.init()
	if not S.ENABLED then
		return
	end
	local g = Instance.new("SoundGroup")
	g.Name = "SmashSound"
	g.Volume = 1
	g.Parent = SoundService
	group = g
	local list: { Instance } = {}
	for _, name in ipairs(S.SCREEN) do
		local sound = newSound(name, g)
		if sound then
			sounds[name] = sound
			table.insert(list, sound)
		end
	end
	local music = newSound("bgm_gym", g)
	if music then
		music.Looped = true
		bgm = music
		table.insert(list, music)
	end
	if #list == 0 then
		return
	end
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(list) -- 最初の 1 回目で音がおくれないように。失敗しても遊びには関係ない
		end)
		if bgm and enabled and Players.LocalPlayer.Parent then
			bgm:Play()
		end
	end)
end

return SoundFx
