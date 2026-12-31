--!strict
-- TALK-FULL-TEXT-001（Ryota 2027-01-01「ランドマークや神様の説明パネルのメッセージが切れています。デバイスによって全メッセージが
--   パネルに収まるように調整してください」）: 説明の板（LandmarkTalk）の、板の形と本文の字の大きさを決める計算だけ。
-- Roblox の部品にはさわらない（字の高さは measure でもらう）ので、scripts/test-talk-fit.py で、全部の文 × 言語 × 画面を確かめられる。
-- 決め方: 使える幅と高さ（px）の中で、本文が全部入る いちばん大きな字をえらび、板の高さはその文に合わせる。スクロールはさせない。
local TalkFit = {}

export type Shape = {
	name: string, -- "wide" = 題とボタンが 1 行・"tall" = 題の下にボタンの行
	top: number, -- 本文の上のはし（UIScale の前）
	pad: number, -- 本文の下の余白
	minW: number, -- この形の、いちばんせまい幅
}
export type Input = {
	availW: number, -- 使える幅・高さ（画面の px）
	availH: number,
	maxScale: number, -- ボタンと題の倍率の上限・下限
	minScale: number,
	fontMax: number, -- 本文の字の大きさの上限・下限（画面の px）
	fontMin: number,
	enH: number, -- 英語の行の高さ（UIScale の前。出さないときは 0）
	shapes: { Shape }, -- ためす形（字の大きさが同じなら先の形）。TALL はかならず入れる
	measure: (font: number, width: number) -> number, -- その字の大きさと幅（px）で、本文（いちばん長いページ）が何 px の高さになるか
}
export type Output = {
	shape: Shape,
	scale: number,
	w: number, -- 板の幅・高さ（UIScale の前）
	h: number,
	font: number, -- 本文の字の大きさ（画面の px）
	fits: boolean, -- 全部入ったか（false = いちばん小さい字でも入らない。呼ぶ側がスクロールにする）
}

TalkFit.WIDE = { name = "wide", top = 36, pad = 6, minW = 290 } :: Shape
TalkFit.TALL = { name = "tall", top = 70, pad = 8, minW = 200 } :: Shape
TalkFit.SIDE = 18 -- 本文の左右の余白（UIScale の前）

-- いちばん大きな、room に入る字の大きさ（入る字が無ければ nil）
local function biggest(measure: (number, number) -> number, width: number, room: number, lo: number, hi: number): number?
	local best: number? = nil
	while lo <= hi do
		local mid = (lo + hi) // 2
		if measure(mid, width) <= room then
			best = mid
			lo = mid + 1
		else
			hi = mid - 1
		end
	end
	return best
end

function TalkFit.solve(i: Input): Output
	local fontMin = math.floor(i.fontMin)
	local fontMax = math.max(fontMin, math.floor(i.fontMax))
	local best: Output? = nil
	for _, shape in ipairs(i.shapes) do
		local scale = math.clamp(i.availW / shape.minW, i.minScale, i.maxScale)
		local w = math.max(shape.minW, math.floor(i.availW / scale))
		-- 下限の倍率でも幅が入らない形は使わない（tall だけは、かならず使う）
		if i.availW / shape.minW >= i.minScale or shape == TalkFit.TALL then
			local chrome = shape.top + shape.pad + i.enH
			local width = (w - TalkFit.SIDE) * scale
			-- 板の高さは整数（UDim2 の offset）なので、使える高さも先に整数にしてから、字の入る高さを出す
			local maxH = math.max(chrome, math.floor(i.availH / scale))
			local font = biggest(i.measure, width, (maxH - chrome) * scale, fontMin, fontMax)
			local used = font or fontMin
			local h = math.min(maxH, chrome + math.ceil(i.measure(used, width) / scale))
			local out = { shape = shape, scale = scale, w = w, h = h, font = used, fits = font ~= nil }
			if best == nil or (out.fits and not best.fits) or (out.fits == best.fits and out.font > best.font) then
				best = out
			end
		end
	end
	return best :: Output
end

return TalkFit
