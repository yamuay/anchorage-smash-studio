--!strict
-- MOTION-BIO-001（オーナー 2026-12-31「パンチやキックのエモートや吹っ飛びも敵味方関係なく…ブラッシュアップ」）:
-- プレイヤー・コーチと同じ動きのデータ（CombatMotionStrikes）を、クライアントが関節を直接回す体（大きな神さま・小さい神さま）でも使えるようにする。
-- 時刻を渡すと、その時の形（GodShadow の形と同じ書き方・ラジアン）を返す。見た目だけ。
-- 形の項目: hip（こし）・hipPos（こしのずれ。1 倍の R15 の studs）・waist・head・armL/R・elbowL/R・legL/R・kneeL/R・footL/R
local STRIKES = require(script.Parent.CombatMotionStrikes) :: any

local MotionClips = {}

local KEY_OF: { [string]: string } = {
	LowerTorso = "hip", UpperTorso = "waist", Head = "head",
	LeftUpperArm = "armL", LeftLowerArm = "elbowL", RightUpperArm = "armR", RightLowerArm = "elbowR",
	LeftUpperLeg = "legL", LeftLowerLeg = "kneeL", LeftFoot = "footL",
	RightUpperLeg = "legR", RightLowerLeg = "kneeR", RightFoot = "footR",
}
-- 脚の長さ（1 倍の R15。もものつけ根 → 足首）。体の大きさに合わせて hipPos をのばすのに使う
MotionClips.LEG = 0.9207 + 1.0097

type Clip = { length: number, times: { number }, rots: { [string]: { CFrame } }, pos: { Vector3 } }
local clips: { [string]: Clip | false } = {}

-- はじめて使う時に 1 回だけ、度の表を CFrame の列に直す
local function clipOf(name: string): Clip?
	local c = clips[name]
	if c ~= nil then
		return c or nil
	end
	local spec = STRIKES[name]
	if not spec then
		clips[name] = false
		return nil
	end
	local legs = STRIKES[name .. "Legs"]
	local out: Clip = { length = spec.length, times = {}, rots = {}, pos = {} }
	for i, frame in ipairs(spec.frames) do
		out.times[i] = frame[1]
		for _, source in ipairs({ frame[2], legs and legs.frames[i][2] or {} }) do
			for part, a in pairs(source) do
				local key = KEY_OF[part]
				if key then
					local list = out.rots[key]
					if not list then
						list = {}
						out.rots[key] = list
					end
					list[i] = CFrame.Angles(math.rad(a[1]), math.rad(a[2]), math.rad(a[3]))
					if key == "hip" then
						out.pos[i] = Vector3.new(a[4] or 0, a[5] or 0, a[6] or 0)
					end
				end
			end
		end
	end
	clips[name] = out
	return out
end

function MotionClips.has(name: string): boolean
	return clipOf(name) ~= nil
end

function MotionClips.length(name: string): number
	local c = clipOf(name)
	return if c then c.length else 0
end

-- 時刻 t の形（新しい表。呼んだ側が書きかえてよい）。t は 0〜長さにおさめる
function MotionClips.sample(name: string, t: number): any
	local pose: any = { body = Vector3.zero, lunge = 0, drop = 0, back = 0 }
	local c = clipOf(name)
	if not c then
		return pose
	end
	local times = c.times
	local n = #times
	local i = 1
	while i < n - 1 and t >= times[i + 1] do
		i += 1
	end
	local j = math.min(i + 1, n)
	local span = times[j] - times[i]
	local u = if span > 0 then math.clamp((t - times[i]) / span, 0, 1) else 0
	for key, list in pairs(c.rots) do
		local x, y, z = list[i]:Lerp(list[j], u):ToEulerAnglesXYZ()
		pose[key] = Vector3.new(x, y, z)
	end
	pose.hipPos = if c.pos[i] then c.pos[i]:Lerp(c.pos[j], u) else Vector3.zero
	return pose
end

return MotionClips
