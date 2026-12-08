-- I18N-001: 言語えらび（「遊び方」の板の右上のボタン → 8 つの言語のボタン）。
-- えらんだ言語はこの回の遊びのあいだだけ（保存しない・サーバーに送らない）。はじめは Roblox の言語の設定で決まる。
-- 言語の名前は、どの言語の人にも同じに見せる（NoTranslate）。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LangCore = require(ReplicatedStorage:WaitForChild("Shared").LangCore)

local UI = require(script.Parent.UI)
local Localizer = require(script.Parent.Localizer)

local LangPicker = {}

local BUTTON_TEXT = "言語 / Language"

local function noTranslate(inst: Instance)
	inst:SetAttribute("NoTranslate", true)
end

-- parent（「遊び方」の板）の右上に、言語えらびのボタンを付ける
function LangPicker.attach(parent: GuiObject, size: UDim2, position: UDim2)
	if not Localizer.enabled() then
		return -- Config.I18N.ENABLED = false のときは、ボタンを作らない
	end
	local panel
	local buttons = {}
	local function refresh()
		for code, b in pairs(buttons) do
			b.BackgroundColor3 = code == Localizer.code() and UI.colors.green or UI.colors.blue
		end
	end
	local open = UI.button(parent, BUTTON_TEXT, size, position, UI.colors.dim, function()
		panel.Visible = not panel.Visible
		refresh()
	end, { maxSize = 20 })
	noTranslate(open)
	open.ZIndex = (parent.ZIndex or 1) + 1

	panel = UI.frame(parent, UDim2.new(0.9, 0, 0.72, 0), UDim2.fromScale(0.5, 0.55), UI.colors.panel, { anchor = Vector2.new(0.5, 0.5), radius = 12 })
	UI.stroke(panel, UI.colors.gold, 3)
	panel.ZIndex = (parent.ZIndex or 1) + 5
	panel.Visible = false
	local cols, rows = 2, math.ceil(#LangCore.LANGS / 2)
	for i, l in ipairs(LangCore.LANGS) do
		local col, row = (i - 1) % cols, (i - 1) // cols
		local b = UI.button(
			panel,
			l.name,
			UDim2.new(0.44, 0, 0.8 / rows - 0.03, 0),
			UDim2.new(0.04 + col * 0.48, 0, 0.06 + row * (0.8 / rows), 0),
			UI.colors.blue,
			function()
				Localizer.set(l.code)
				panel.Visible = false
				refresh()
			end,
			{ maxSize = 22 }
		)
		b.ZIndex = panel.ZIndex + 1
		noTranslate(b)
		buttons[l.code] = b
	end
	local close = UI.button(panel, "×", UDim2.new(0.3, 0, 0.1, 0), UDim2.new(0.35, 0, 0.88, 0), UI.colors.dim, function()
		panel.Visible = false
	end, { maxSize = 22 })
	close.ZIndex = panel.ZIndex + 1
	noTranslate(close)
	refresh()
	return open
end

return LangPicker
