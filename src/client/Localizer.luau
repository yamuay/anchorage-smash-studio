-- I18N-001: 画面の字を、遊ぶ人の言語に置きかえる（クライアントだけ・見た目だけ。強さ・保存・通信は変えない）。
-- 言語は Roblox の言語の設定（LocalPlayer.LocaleId）で決まり、「遊び方」の言語えらびで変えられる（この回の遊びのあいだだけ）。
-- 日本語の人は何もしない（今までどおり）。日本語以外になったときだけ、画面の字を見はりはじめる:
--   ・PlayerGui の中の TextLabel・TextButton（ボタン・帯・板）
--   ・Workspace の中の看板（BillboardGui・SurfaceGui の字）と ProximityPrompt（「たたく」など）
--   字が変わるたびに、元の日本語を覚えて、訳に置きかえる。言語を変えたら、覚えた日本語から訳し直す。
-- 訳さないもの: TextBox（人が打つ字）、NoTranslate 属性が true の物（言語の名前など）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local LangCore = require(Shared.LangCore)

local player = Players.LocalPlayer
local C = Config.I18N or {}

local Localizer = {}

local dicts = {}
local dataFolder = Shared:FindFirstChild("LangData")
if dataFolder then
	for _, l in ipairs(LangCore.LANGS) do
		-- LM-DETAIL-003: 大きい言語の表は <code>・<code>_2・<code>_3 … に分かれている（scripts/i18n.py の PART_LIMIT）
		local merged = nil
		local n = 1
		while true do
			local name = if n == 1 then l.code else l.code .. "_" .. n
			local m = dataFolder:FindFirstChild(name)
			if not (m and m:IsA("ModuleScript")) then
				break
			end
			local ok, t = pcall(require, m)
			if ok and type(t) == "table" then
				merged = merged or {}
				for k, v in pairs(t) do
					merged[k] = v
				end
			else
				warn("[Localizer] 言語の表を読めない: " .. name)
			end
			n += 1
		end
		if merged then
			dicts[l.code] = merged
		end
	end
end
local core = LangCore.new(dicts)

local function startCode(): string
	if C.ENABLED ~= true then
		return "ja"
	end
	if LangCore.isKnown(C.FORCE) then
		return C.FORCE -- 確かめ用（ふだんは nil）
	end
	return LangCore.normalize(player and player.LocaleId or "")
end

local code = startCode()
local listeners = {}
local orig = setmetatable({}, { __mode = "k" }) -- 物 → 元の日本語
local applied = setmetatable({}, { __mode = "k" }) -- 物 → 入れた訳
local watched = setmetatable({}, { __mode = "k" })
local started = false
local reported = {}

local TEXT_CLASS = { TextLabel = true, TextButton = true }

local function report(text: string, result: string)
	if result == text and RunService:IsStudio() and not reported[text] and LangCore.hasJapanese(text) then
		reported[text] = true
		print("[Localizer] 訳がない（" .. code .. "）: " .. text)
	end
end

-- 今の言語の字（日本語の人にはそのまま）
function Localizer.t(text: string): string
	if code == "ja" or typeof(text) ~= "string" then
		return text
	end
	return core.translate(code, text)
end

function Localizer.code(): string
	return code
end

-- 翻訳を使うか（Config.I18N.ENABLED = false なら、言語ボタンも出さず、ずっと日本語）
function Localizer.enabled(): boolean
	return C.ENABLED == true
end

-- 日本語以外で遊んでいるか（INTL-001 の英語のそえ字を出さないため）
function Localizer.active(): boolean
	return code ~= "ja"
end

local function setText(inst: Instance, prop: string, value: string)
	if inst:GetAttribute("NoTranslate") == true then
		return
	end
	local store = orig[inst]
	if not store then
		store = {}
		orig[inst] = store
	end
	local done = applied[inst]
	if not done then
		done = {}
		applied[inst] = done
	end
	local current = (inst :: any)[prop]
	if done[prop] ~= nil and current == done[prop] then
		return -- 自分で入れた訳（見はりから戻ってきた）
	end
	store[prop] = value
	local out = code == "ja" and value or core.translate(code, value)
	if code ~= "ja" then
		report(value, out)
	end
	done[prop] = out
	if current ~= out then
		(inst :: any)[prop] = out
	end
end

local function watchProp(inst: Instance, prop: string)
	setText(inst, prop, (inst :: any)[prop])
	inst:GetPropertyChangedSignal(prop):Connect(function()
		setText(inst, prop, (inst :: any)[prop])
	end)
end

local function watch(inst: Instance)
	if watched[inst] then
		return
	end
	local cls = inst.ClassName
	local isText = TEXT_CLASS[cls] == true
	local isPrompt = cls == "ProximityPrompt"
	if not isText and not isPrompt then
		return
	end
	if inst:GetAttribute("NoTranslate") == true then
		return
	end
	watched[inst] = true
	if isText then
		watchProp(inst, "Text")
	else
		watchProp(inst, "ActionText")
		watchProp(inst, "ObjectText")
	end
end

-- Workspace の中は、看板の字（BillboardGui・SurfaceGui の下）と ProximityPrompt だけ見る
local function watchWorld(inst: Instance)
	local cls = inst.ClassName
	if cls == "ProximityPrompt" then
		watch(inst)
	elseif TEXT_CLASS[cls] and inst:FindFirstAncestorWhichIsA("LayerCollector") then
		watch(inst)
	end
end

local function start()
	if started then
		return
	end
	started = true
	local gui = player:WaitForChild("PlayerGui")
	for _, d in ipairs(gui:GetDescendants()) do
		watch(d)
	end
	gui.DescendantAdded:Connect(watch)
	Workspace.DescendantAdded:Connect(watchWorld)
	-- 街は物が多いので、少しずつ見る（1 回で全部見ると、入った直後にかくっとする）
	task.spawn(function()
		local all = Workspace:GetDescendants()
		for i, d in ipairs(all) do
			watchWorld(d)
			if i % 3000 == 0 then
				task.wait()
			end
		end
	end)
end

-- 言語を変える（言語えらびのボタンから）。覚えた日本語から訳し直す
function Localizer.set(newCode: string)
	if C.ENABLED ~= true or not LangCore.isKnown(newCode) or newCode == code then
		return
	end
	code = newCode
	if code ~= "ja" then
		start()
	end
	for inst, store in pairs(orig) do
		if inst.Parent ~= nil then
			for prop, value in pairs(store) do
				local out = code == "ja" and value or core.translate(code, value)
				applied[inst] = applied[inst] or {}
				applied[inst][prop] = out
				;(inst :: any)[prop] = out
			end
		end
	end
	for _, fn in ipairs(listeners) do
		task.spawn(fn, code)
	end
end

-- 言語が変わったら呼ぶ（英語のそえ字などを出し直すため）
function Localizer.onChanged(fn)
	table.insert(listeners, fn)
end

-- 訳がなかった文（Studio のコマンドバーで確かめる用）
function Localizer.misses()
	return core.misses()
end

if C.ENABLED == true and code ~= "ja" then
	start()
end

return Localizer
