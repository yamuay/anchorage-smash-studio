-- TOWN-LIGHT-001: 時間帯ごとの空と光の「もとの値」（ジムの見え方 = Config.LIGHTING に Config.WORLD_CLOCK.PHASES を重ねたもの）。
-- サーバー（WorldClockService）が全員に当てる値と、クライアント（TownLook）が街から出たときにもどす値を、同じ 1 か所で決める
-- （2 か所に同じ計算を書くと、片方だけ直したときにジムの光がずれるため）。値を返すだけで、何も書きかえない。
local Config = require(script.Parent.Config)

local SkyLight = {}

-- 戻り値: Lighting にそのまま入れる値の表。知らない時間帯なら nil
function SkyLight.base(phase: string): { [string]: any }?
	local P = Config.WORLD_CLOCK.PHASES[phase]
	if not P then
		return nil
	end
	local L = Config.LIGHTING
	return {
		ClockTime = P.CLOCK_TIME,
		Brightness = P.BRIGHTNESS or L.BRIGHTNESS,
		Ambient = P.AMBIENT or L.AMBIENT,
		OutdoorAmbient = P.OUTDOOR_AMBIENT or L.OUTDOOR_AMBIENT,
		ExposureCompensation = P.EXPOSURE or L.EXPOSURE,
	}
end

return SkyLight
