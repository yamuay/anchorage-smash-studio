-- SOUND-001: 効果音と BGM（クライアントだけ・見た目と同じ「かざり」。当たり・勝ち負けには関係しない）。
-- 音の番号は Config.SOUND.IDS（Roblox のクリエイターストアの、Roblox と契約した会社の音源。docs/SOUND_CREDITS.md）。
-- 番号がいくつかある音は、鳴らすたびに 1 つを選び、速さも少しゆらす（同じ音のくり返しに聞こえない）。
-- BGM は 2 曲（ジムと街・試合中）を、ゆっくり入れかえる。
-- 「音：ON／OFF」は、この回の遊びのあいだだけ覚える（保存しない）。
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local S = Config.SOUND

local SoundFx = {}

local group = nil -- SoundGroup（全部の音の親。「音：OFF」はここの音量を 0 にする）
local pools = {} -- [名前] = { Sound, ... }（画面の音。どこにいても同じ大きさ）
local music = {} -- [名前] = Sound（BGM）
local currentMusic = nil -- いま流している BGM の名前
local wantedMusic = "bgm_lobby"
local musicStarted = false
local enabled = true
local lastPlayed = {}
local lastHitOn = setmetatable({}, { __mode = "k" }) -- [当たった人のキャラクター] = 最後に鳴らした時刻（人ごとに別々）
local unmatchedMotion = 0 -- ほかの人ののけぞりで鳴らし、まだ自分の「当たった」の知らせと組になっていない時刻
local unmatchedOwn = 0 -- 自分の「当たった」の知らせで鳴らし、まだのけぞりの知らせと組になっていない時刻
local rng = Random.new()

-- その音の番号の一覧（正しい番号だけ）。Config には 1 つの番号でも、番号の並びでも書ける
local function idsOf(name)
	local value = S.IDS[name]
	local out = {}
	if typeof(value) == "number" then
		value = { value }
	end
	if typeof(value) == "table" then
		for _, id in ipairs(value) do
			if typeof(id) == "number" and id > 0 then
				table.insert(out, id)
			end
		end
	end
	return out
end

local function makeSound(name, id, parent)
	local sound = Instance.new("Sound")
	sound.Name = "Fx_" .. name
	sound.SoundId = "rbxassetid://" .. tostring(id)
	sound.Volume = S.VOLUME[name] or 0.5
	sound.SoundGroup = group
	sound.Parent = parent
	return sound
end

local function pitchFor(name)
	if S.PITCHED[name] then
		return 1 + rng:NextNumber(-S.PITCH_SPREAD, S.PITCH_SPREAD)
	end
	return 1
end

local function tooSoon(key)
	local now = os.clock()
	if lastPlayed[key] and now - lastPlayed[key] < S.MIN_GAP then
		return true
	end
	lastPlayed[key] = now
	return false
end

-- 画面の音を 1 回鳴らす。同じ音は MIN_GAP 秒より短い間隔では重ねない（連打で音がうるさくならない）
function SoundFx.play(name)
	local pool = pools[name]
	if not pool or #pool == 0 or not enabled or tooSoon(name) then
		return
	end
	local sound = pool[rng:NextInteger(1, #pool)]
	sound.PlaybackSpeed = pitchFor(name)
	sound.TimePosition = 0
	sound:Play()
end

-- その人のいる場所で鳴らす（遠いと小さい）。鳴り終わったら消す
function SoundFx.playAt(name, character)
	if not enabled or group == nil or character == nil then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local ids = idsOf(name)
	if not root or #ids == 0 or tooSoon(name .. "@" .. character.Name) then
		return
	end
	local sound = makeSound(name, ids[rng:NextInteger(1, #ids)], root)
	sound.PlaybackSpeed = pitchFor(name)
	sound.RollOffMode = Enum.RollOffMode.Linear
	sound.RollOffMinDistance = S.ROLLOFF_MIN
	sound.RollOffMaxDistance = S.ROLLOFF_MAX
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
	task.delay(6, function() -- 読み込めなかったときも残さない
		if sound.Parent then
			sound:Destroy()
		end
	end)
end

local function playHit(heavy, character)
	local name = heavy and "hit_heavy" or "hit_light"
	if character then
		SoundFx.playAt(name, character)
	else
		SoundFx.play(name)
	end
end

-- 当たりの音（のけぞりの知らせから）。同じ人への同じ 1 発で 2 回鳴らさない。ちがう人への命中は別々に鳴らす（Codex PR #47 P2）
-- isSelf: 当たったのが自分。character: 当たった人のキャラクター
function SoundFx.hitMotion(heavy, character, isSelf)
	local now = os.clock()
	if character then
		if now - (lastHitOn[character] or 0) < S.HIT_GAP then
			return
		end
		lastHitOn[character] = now
	end
	if not isSelf then
		-- サーバーは「のけぞり（全員へ）」→「当たった（当てた人へ）」の順に送る。自分が当てた 1 発なら、ここで 1 回だけ鳴らす
		if now - unmatchedOwn < S.HIT_GAP then
			unmatchedOwn = 0 -- 先に「当たった」が届いていた（順番が入れかわったとき）。もう鳴らしてある
			return
		end
		unmatchedMotion = now
	end
	playHit(heavy, if isSelf then nil else character)
end

-- 当たりの音（自分の技が当たった知らせから）。直前のほかの人ののけぞり 1 つと組にして、同じ 1 発で 2 回鳴らさない
-- コーチに当てたときは、のけぞりの知らせが来ない（サーバーが再生する）ので、ここで鳴らす
function SoundFx.hitByMe(heavy)
	local now = os.clock()
	if now - unmatchedMotion < S.HIT_GAP then
		unmatchedMotion = 0 -- 組になる 1 つだけを消す。ほかの命中の音は消さない
		return
	end
	unmatchedOwn = now
	playHit(heavy, nil)
end

-- BGM の音量をなめらかに変える。曲は止めない（止めたり戻したりで鳴らなくなるのを防ぐ。聞こえない曲は音量 0 で流れ続ける）
local function fade(sound, volume)
	TweenService:Create(sound, TweenInfo.new(S.MUSIC_FADE, Enum.EasingStyle.Sine), { Volume = volume }):Play()
end

local function applyMusic()
	local target = nil
	if enabled then
		target = music[wantedMusic] and wantedMusic or (music.bgm_lobby and "bgm_lobby" or nil) -- 試合の曲が無いときは、ジムの曲のまま
	end
	local changed = target ~= currentMusic or not musicStarted
	for name, sound in pairs(music) do
		if not sound.IsPlaying then
			sound:Play() -- 2 曲とも流しておき、音量で入れかえる
		end
		if changed then
			fade(sound, name == target and (S.VOLUME[name] or 0.4) or 0)
		end
	end
	musicStarted = true
	currentMusic = target
end

-- BGM を選ぶ（"bgm_lobby" | "bgm_match"）。同じ曲なら何もしない
function SoundFx.setMusic(name)
	if name ~= "bgm_lobby" and name ~= "bgm_match" then
		return
	end
	wantedMusic = name
	applyMusic()
end

-- P2-LAST30-001: BGM の速さ（1.0 がふつう）。観戦席ではジムの曲が流れているので、どちらの曲にも同じ速さをかける
function SoundFx.setMusicSpeed(speed)
	if typeof(speed) ~= "number" then
		return
	end
	for _, sound in pairs(music) do
		sound.PlaybackSpeed = math.clamp(speed, 0.5, 2)
	end
end

-- P2-LAST30-001: その画面の音が入っているか（番号が空なら false）
function SoundFx.has(name)
	local pool = pools[name]
	return pool ~= nil and #pool > 0
end

function SoundFx.isEnabled()
	return enabled
end

-- 音が 1 つでも入っているか（入っていなければ、「音」のボタンを出さない）
function SoundFx.available()
	return next(music) ~= nil or next(pools) ~= nil
end

function SoundFx.setEnabled(on)
	enabled = on == true
	if group then
		group.Volume = enabled and 1 or 0
	end
	applyMusic()
end

function SoundFx.init()
	if not S.ENABLED then
		return
	end
	group = Instance.new("SoundGroup")
	group.Name = "SmashSound"
	group.Volume = 1
	group.Parent = SoundService
	local list = {}
	for _, name in ipairs(S.SCREEN) do
		local pool = {}
		for _, id in ipairs(idsOf(name)) do
			local sound = makeSound(name, id, group)
			table.insert(pool, sound)
			table.insert(list, sound)
		end
		if #pool > 0 then
			pools[name] = pool
		end
	end
	for _, name in ipairs({ "bgm_lobby", "bgm_match" }) do
		local ids = idsOf(name)
		if #ids > 0 then
			local sound = makeSound(name, ids[1], group)
			sound.Looped = true
			sound.Volume = 0
			music[name] = sound
			table.insert(list, sound)
		end
	end
	if #list == 0 then
		return
	end
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(list) -- 最初の 1 回目で音がおくれないように。失敗しても遊びには関係ない
		end)
		applyMusic()
	end)
	-- 読みこめない音があったら、Output に 1 回だけ知らせる（番号のまちがい・使えない音を見つけやすく）
	task.delay(S.LOAD_CHECK_AFTER, function()
		for _, inst in ipairs(list) do
			if inst:IsA("Sound") and not inst.IsLoaded then
				warn("[SoundFx] 読みこめない音: " .. inst.Name .. " " .. inst.SoundId)
			end
		end
	end)
end

return SoundFx
