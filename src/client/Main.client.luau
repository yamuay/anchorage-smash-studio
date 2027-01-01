-- クライアントの起動。画面の配線だけをする。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local Client = script.Parent
local SoundFx = require(Client.SoundFx)
local ClientState = require(Client.ClientState)
local Hud = require(Client.Hud)
local LockerUI = require(Client.LockerUI)
local SmashHud = require(Client.SmashHud)
local SmashCamera = require(Client.SmashCamera)
local SmashResult = require(Client.SmashResult)
local CombatMotion = require(Client.CombatMotion)
local PhotoSpot = require(Client.PhotoSpot) -- INTL-001
local TownLook = require(Client.TownLook) -- TOWN-017
local RealCityFar = require(Client.RealCityFar) -- TOWN-REALMAP-001
local RealLinksClient = require(Client.RealLinksClient) -- EXPAND-AREAS-002
local TownAir = require(Client.TownAir) -- TOWN-LIGHT-001
local FinishFlash = require(Client.FinishFlash)
local ComboCall = require(Client.ComboCall)
local DistrictCall = require(Client.DistrictCall)
local DistrictMap = require(Client.DistrictMap) -- TOWN-008
local JobUI = require(Client.JobUI) -- P2-JOB-001
local TrainUI = require(Client.TrainUI) -- P2-TRAIN-001
local TownSparUI = require(Client.TownSparUI) -- TOWN-SPAR-001
local GuardFx = require(Client.GuardFx) -- P2-GUARD-001
local CheerUI = require(Client.CheerUI) -- P2-CHEER-001
local TourneyUI = require(Client.TourneyUI) -- P2-TOURNEY-001
local TownWaves = require(Client.TownWaves) -- P2-WAVE-001
local TownTraffic = require(Client.TownTraffic) -- TOWN-011
local TownYamakasa = require(Client.TownYamakasa) -- TOWN-013
local TownSmash = require(Client.TownSmash) -- TOWN-015
local LoreLine = require(Client.LoreLine) -- P2-LORE-001
local LandmarkTalk = require(Client.LandmarkTalk) -- TOWN-010
local LandmarkTags = require(Client.LandmarkTags) -- TOWN-LM100: 名所の名前の札（タップでガネーシャの一言）
local Zukan = require(Client.Zukan) -- P2-ZUKAN-001
local AirJump = require(Client.AirJump) -- P2-JUMP-001
local SizeClient = require(Client.SizeClient) -- TOWN-REAL1X-002
local BodyGravity = require(Client.BodyGravity) -- TOWN-JUMP-001
local TumbleGetUp = require(Client.TumbleGetUp) -- TOWN-VEHICLE-SIZE-002
local LastThirty = require(Client.LastThirty) -- P2-LAST30-001
local RefereeSign = require(Client.RefereeSign) -- P2-REFEREE-001
local AnchorPHud = require(Client.AnchorPHud) -- ANCHOR-P-001
local PlayBeacon = require(Client.PlayBeacon) -- BRUSH-MARKER-001
local GodTags = require(Client.GodTags) -- E2E-FIX-001
local GodTalkTags = require(Client.GodTalkTags) -- GOD-TALK-001: 神さまの名前の札のタップで 3 ページの話

-- SAFETY-001: 自由チャットを出さない（旧チャットと TextChat の両方）
task.spawn(function()
	-- 起動直後は失敗することがあるので、成功するまで数回やり直す
	for _ = 1, 10 do
		if pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, false)
		end) then
			return
		end
		task.wait(0.5)
	end
end)
for _, className in ipairs({ "ChatWindowConfiguration", "ChatInputBarConfiguration", "BubbleChatConfiguration" }) do
	pcall(function()
		local config = TextChatService:FindFirstChildOfClass(className)
		if config then
			config.Enabled = false
		end
	end)
end

Remotes.ProfileSync.OnClientEvent:Connect(function(snapshot)
	if typeof(snapshot) == "table" then
		ClientState.setProfile(snapshot)
	end
end)

SoundFx.init() -- SOUND-001。効果音と BGM（番号が 0 のあいだは無音）
Hud.init()
AnchorPHud.init() -- ANCHOR-P-001。右上の自分のアンカレP（本人だけ・ふつうの画面のときだけ）
SmashHud.init() -- P1-SMASH-001。サーバーが SmashState を送らない間（既定）は何も出ない
SmashCamera.init() -- P1-SMASH-004。試合中だけ俯瞰カメラ
TownLook.init() -- TOWN-017。街の「本物の模型」の色と影（カメラが街にあるときだけ）
RealCityFar.init() -- TOWN-REALMAP-001。地図どおりの街の、遠くの軽い形と近くの細かい形の切りかえ（はじめは OFF）
RealLinksClient.init() -- EXPAND-AREAS-002
TownAir.init() -- TOWN-LIGHT-001。街の空気のつぶ・光の筋・葉のすけ・屋上の部品（本人の画面だけ・当たりなし）
PhotoSpot.init() -- INTL-001。百道の浜のきめポーズ写真の場所（台に立つとカメラが写真の向きへ・街だけ）
SmashResult.init() -- P1-SMASH-004。試合が終わったときの称賛の画面
CombatMotion.init() -- P1-MOTION-001。入力のその場で自分のキャラを先に動かす
FinishFlash.init() -- P2-FINISH-001。ふっとばした一しゅんの見せ場（字と光と音。カメラは動かさない）
ComboCall.init() -- P2-COMBO-001。コンビが当たったときのコーチの号令（字と光と音）
DistrictCall.init() -- TOWN-004。街の地区のかけ声（字と地区ごとの光と音）
DistrictMap.init() -- TOWN-008。広場の絵地図の明かりと、地区に入ったときの画面のふちの色
JobUI.init() -- P2-JOB-001。ジョブをえらぶ画面（モンコンを外しているときだけ）
TrainUI.init() -- P2-TRAIN-001。1 人でコーチと練習しているときの設定の板
TownSparUI.init() -- TOWN-SPAR-001。街でコーチをよぶボタン・砂時計・結果の板（本人だけ）
GuardFx.init() -- P2-GUARD-001。ガードしている子の体のふち（全員に見える）
CheerUI.init() -- P2-CHEER-001。試合を見ている子の「おうえん」ボタンと、リングの上のきらきら
TourneyUI.init() -- P2-TOURNEY-001。ジムのリングの「大会」ボタンと「大会 1/3」
TownWaves.init() -- P2-WAVE-001。百道の浜の波（全員同じ時刻・自分の体だけ押す）
TownTraffic.init() -- TOWN-011。街の車・バス・高架の電車・飛行機（全員ほぼ同じ時刻・当たりなし）
TownYamakasa.init() -- TOWN-013。博多の町を駆け巡る舁き山（追い山ふう・全員ほぼ同じ時刻・当たりなし）
TownSmash.init() -- TOWN-015。街のモンコンで乗り物・建物を吹っ飛ばす見た目（決めるのはサーバー）
LoreLine.init() -- P2-LORE-001。コーチのひとことの板（サーバーは表の id だけ送る）
Zukan.init() -- P2-ZUKAN-001。福岡ずかん（名所の話の板の「パシャ」・右上の「ずかん」。その回だけ）
LandmarkTalk.init() -- TOWN-010。ランドマークのガネーシャの話（名前の札をタップしたら出す）
LandmarkTags.init() -- TOWN-LM100
AirJump.init() -- P2-JUMP-001。3 段ジャンプ（地面＋空中 2 回・リングでも街でも・スマホのジャンプボタンでも）
SizeClient.init() -- TOWN-REAL1X-002。実寸の街だけの「大きく／小さく」ボタン（決めるのはサーバー）・カメラ・足音・大きな体の動きの直し
BodyGravity.init() -- TOWN-JUMP-001。実寸の街の 13 倍の体だけ、空中で重力を 13 倍に見せる（倍率はサーバーの属性 BodyGravity）
TumbleGetUp.init() -- TOWN-VEHICLE-SIZE-002。乗り物にはねられてころがったあと、たおれたままにならず、すぐ起き上がる
RefereeSign.init() -- P2-REFEREE-001。レフェリーの合図（ジムの 2 人以上の試合の始まりと終わり）
LastThirty.init() -- P2-LAST30-001。ラスト30秒の盛り上げ（字・ふちの帯・時計・BGM・ライト・太鼓。ジムの 2 人以上の試合だけ）
PlayBeacon.init() -- BRUSH-MARKER-001。街の遊びの台の上の、遠くから見える目印（本人の画面だけ）
GodTags.init() -- E2E-FIX-001。街の神さまの名札・吹き出しが画面の上で重なったら、ずらす（本人の画面だけ）
GodTalkTags.init() -- GOD-TALK-001。街の神さま（小さい・大きい）の名前の札をタップすると、名所と同じ板に 3 ページ（本人の画面だけ）
require(Client.GiantTryUI).init() -- ONBOARD-GIANT-001。はじめての人の「どっちで遊ぶ？」と、ねらうビルの光る輪（本人の画面だけ）
require(Client.FirstHitGuide).init() -- ONBOARD-HIT-001。はじめての人に、最初の技を出すまで技のボタンを指し示す（本人の画面だけ）
require(Client.RankHud).init() -- RETAIN-RANK-001。ドカーン・ランクとミッション（左上の札・ランクアップの帯・ワープの門の板。本人だけ）
require(Client.NavGuide).init() -- NAV-10MIN-001。入ってから 10 分の間の「次にやること」と赤い矢印（帯は SmashHud）
require(Client.RushPick).init() -- RUN-10MIN-001。ステージの間の「パワーを えらぼう」の板（RushHud と同じ "rush" の知らせ）
require(Client.RushHud).init() -- SMASH-RUSH-001。ドカーン・ラッシュの残りの秒と点（ランクの札の下の 1 行・本人だけ）
require(Client.TownGiants).init() -- TOWN-GIANT-001。街の「大はにわ」の見た目・HP の札・合図の赤い輪（決めるのはサーバー）
require(Client.TownMinis).init() -- GODS-CROWD-001。街の小さい神さま 500 体の見た目と「仲間 ○体」（決めるのはサーバー）

-- サーバーの保存データの読み込みを待つ間に取りこぼしても、もう一度もらえるようにする
task.spawn(function()
	local tries = 0
	while not ClientState.profile and tries < 20 and Players.LocalPlayer.Parent do
		Remotes.RequestAction:FireServer("sync")
		tries += 1
		task.wait(1.5)
	end
end)

-- ONBOARD-LOAD-001: 画面の読みこみが終わり、自分のキャラが出たら、サーバーへ 1 回だけ合図する（値なし）。
-- はじめての人の案内（街の体験）を、読みこみの画面が消える前に始めないため
task.spawn(function()
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	local player = Players.LocalPlayer
	local char = player.Character or player.CharacterAdded:Wait()
	char:WaitForChild("HumanoidRootPart", 30)
	Remotes.ClientReady:FireServer()
end)
