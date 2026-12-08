-- INTL-001: 海外の人向けの表示（磨きこみ案の 6 番）。技の名前とかけ声の、ローマ字と短い英語を返すだけ（クライアントだけ・見た目だけ）。
-- Config.INTL.SHOW = "auto" のときは、Roblox の言語の設定（LocalPlayer.LocaleId）が日本語でない人だけに出す。日本の子の画面は今までどおり。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local I = Config.INTL
local Localizer = require(script.Parent.Localizer) -- I18N-001

local Intl = {}

-- 英語を足すか
function Intl.on(): boolean
	if not I or I.ENABLED ~= true or I.SHOW == "never" then
		return false
	end
	-- I18N-001: 画面ぜんたいをその人の言語に置きかえているときは、英語のそえ字を出さない（同じ意味が 2 回出るため）
	if Localizer.active() then
		return false
	end
	if I.SHOW == "always" then
		return true
	end
	local locale = string.lower(tostring(Players.LocalPlayer and Players.LocalPlayer.LocaleId or ""))
	return locale ~= "" and string.sub(locale, 1, 2) ~= "ja"
end

-- 技の英語（無い id・出さない人は nil）
function Intl.move(id: any): string?
	if typeof(id) ~= "string" or not Intl.on() then
		return nil
	end
	return I.MOVES[id]
end

-- かけ声のローマ字と意味（地区の id から。無い id・出さない人は nil）
function Intl.call(id: any): string?
	if typeof(id) ~= "string" or not Intl.on() then
		return nil
	end
	return I.CALLS[id]
end

-- 決まった短い英語（無い key・出さない人は nil）
function Intl.text(key: string): string?
	if not Intl.on() then
		return nil
	end
	return I.TEXT[key]
end

-- 日本語の名前に、英語を足した字（英語が無いときは日本語だけ）。sep: 間の字（既定は空白 2 つ・ボタンは改行）
function Intl.withMove(name: string, id: any, sep: string?): string
	local en = Intl.move(id)
	if en and en ~= name then
		return name .. (sep or "  ") .. en
	end
	return name
end

return Intl
