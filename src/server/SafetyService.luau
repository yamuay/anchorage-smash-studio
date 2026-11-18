-- SAFETY-001: 自由チャットを出さない。TextChat の画面部品を実行時に無効にする。
-- Studio 側の設定（ChatVersion など）の確認は人間が行い、画面写真を残す（SAFETY_MATRIX）。
local TextChatService = game:GetService("TextChatService")

local SafetyService = {}

local CLASSES = {
	"ChatWindowConfiguration",
	"ChatInputBarConfiguration",
	"BubbleChatConfiguration",
	"ChannelTabsConfiguration",
}

function SafetyService.apply()
	for _, className in ipairs(CLASSES) do
		local ok, err = pcall(function()
			local config = TextChatService:FindFirstChildOfClass(className)
			if config then
				config.Enabled = false
			end
		end)
		if not ok then
			warn("[Safety] " .. className .. " を無効にできませんでした: " .. tostring(err))
		end
	end
end

return SafetyService
