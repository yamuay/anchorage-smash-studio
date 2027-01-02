-- RemoteEvent の置き場。サーバーが作り、クライアントは待って受け取る。
-- クライアントから届く値は「意図」だけ。スコア・勝敗の生値は受け取らない（DESIGN §3）。
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NAMES = {
	-- クライアント → サーバー
	"RequestAction", -- (action: string)
	"SetLoadout", -- (categoryId: string, colorId: string)
	"ToggleFightReady", -- (intent: "toggle" | "sync")  P1-SMASH-001
	"CombatAttack", -- (technique: "jab" | "frontKick" | "smashKick" | "special", gestureId?: string, easy?: boolean)  P1-SMASH-002・"special" は P2-JOB-001・easy は P2-EASY-001（true ならコンビに数えない）
	"ReportNotify", -- (reasonId: string, targetId: string?) 「スタッフに知らせる」。決まった選択肢の id だけ。P0-SAFETY-003。targetId は「何のことか」の答え（サーバーが今たずねている間だけ受け取る）。REPORT-CARE-001
	"ShowMove", -- (gesture: string) 見せる技（試合の外・見た目だけ）。P1-MOTION-003
	"Rematch", -- (roundId: number, choice: "again" | "leave") 結果の画面の「もう一度」「さんぽ」。P1-REMATCH-001
	"SetJob", -- (jobId: string) ジョブを変える意図。JobBook の id だけ。P2-JOB-001
	"TrainSet", -- (key: "move" | "gauge" | "trial" | "spar" | "sparStart" | "sparGo" | "trialSet", value?) れんしゅうの設定の意図（値はサーバーの表で決める）。P2-TRAIN-001・"trial" は P2-TRIAL-001・"sparGo"/"trialSet"（value は表の id だけ）は BRUSH-COACH-001
	"Guard", -- (on: boolean) ガードをする・やめる意図。P2-GUARD-001
	"Cheer", -- () リング全体をおうえんする意図（値なし）。P2-CHEER-001
	"Tourney", -- () 「大会」を始めたい意図（値なし）。P2-TOURNEY-001
	"TownSmash", -- (swingNo: number, kind: "road" | "rail" | "plane", index: number, vehicleNo: number?, position: Vector3) 目の前の乗り物に当たったと思う、という申し出。サーバーが確かめる。TOWN-015
	"TownSpar", -- (intent: "call" | "stop" | "again", level?: string) 街でコーチをよぶ・おわる・もういちど。強さは Config.SPAR.LEVELS の id だけ。サーバー → 本人へ ("state", table) も同じ Remote。TOWN-SPAR-001
	"TownSize", -- (intent: "toggle") TOWN-REAL1X-002 実寸の街で 1 倍と 13 倍を切りかえたい意図。決めるのはサーバー。サーバー → 本人へ (why: "narrow" | "wait" | "locked") も同じ Remote
	"AnchorP", -- (intent: "buy", key: string) ANCHOR-P-001 アンカレP で色と交換したい意図。key は「カテゴリの id:色の id」（LoadoutTypes の値段のある色だけ）。値段・のこり・持っているかはサーバーが保存の中で確かめる
	"Rank", -- (intent: "warp" | "sync", id?: string) RETAIN-RANK-001 ワープの門を使いたい意図（id は門の表の id だけ）・画面の写しがほしい。サーバー → 本人へ ("state" | "gain" | "rankup" | "missionDone" | "landmark" | "warpGo" | "warpNo", table) も同じ Remote
	"OnboardChoice", -- (choice: "giant" | "ganesha" | "gym" | "walk") ONBOARD-GIANT-001 はじめての人の 2 つのえらびの答え。サーバーが今たずねている問いの答えだけ受け取る
	"ClientReady", -- () ONBOARD-LOAD-001 画面の読みこみが終わった合図（値なし・1 人 1 回だけ数える）。はじめての人の案内を、読みこみが終わってから始めるため。時刻はサーバーが自分で計る
	"RushPick", -- (index: number) RUN-10MIN-001 ステージの間の「えらぶパワー」の答え（1〜3）。サーバーが今たずねている間だけ、1 回だけ受け取る
	-- サーバー → クライアント
	"CombatEvent", -- (event: string, data: table) stats など。P1-SMASH-002
	"Motion", -- (userId: number, technique: string) 打撃の動き。見た目だけ。P1-MOTION-001
	"SmashState", -- (state: table) phase・ready・ringCenter など。P1-SMASH-001
	"ProfileSync", -- (snapshot: table)
	"Ui", -- (event: string, data: any)
}

local remotes = {}

if RunService:IsServer() then
	local folder = ReplicatedStorage:FindFirstChild("SmashRemotes")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "SmashRemotes"
		folder.Parent = ReplicatedStorage
	end
	for _, name in ipairs(NAMES) do
		local remote = folder:FindFirstChild(name)
		if not remote then
			remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
		end
		remotes[name] = remote
	end
else
	local folder = ReplicatedStorage:WaitForChild("SmashRemotes")
	for _, name in ipairs(NAMES) do
		remotes[name] = folder:WaitForChild(name)
	end
end

return remotes
