-- TOWN-006: 福岡の「今」（日本の時間）に合わせて、空と光・ジムの照明・街の窓の灯りを切りかえる。見た目だけ。
-- 決めるのはサーバー（WorldClock・os.time() を日本の時間に直す）。クライアントからは何も受け取らない・新しい Remote なし・保存なし。
-- 知らせ: ReplicatedStorage の属性 WorldSeason・WorldPhase・WorldEvents（"," 区切り）。今は読む側は無い（あとで画面や音を合わせるため）。
-- 試合・当たり・ふっとび・カメラ（§8-SMASH・S5）には関係しない。夜も、子どもが見やすい明るさを保つ（暗くこわくしない）。
-- init() は WorldBuilder.build のあとに呼ぶ。Config.WORLD_CLOCK.ENABLED = false なら何もしない（今までの昼の光のまま）。
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GymPlan = require(Shared.GymPlan)
local WorldClock = require(Shared.WorldClock)
local FukuokaTown = require(script.Parent.FukuokaTown)
local GymEvents = require(script.Parent.GymEvents) -- P2-THAIDAY-001
-- TOWN-023: 1/13 の新しい街（Town13Layout.ENABLED = true）のときだけ、窓・夜の窓・季節の葉を街の Model 全体から探し、
-- 屋台のちょうちんの光は属性 NightLight = true の部品に付ける（今の Config の点は今の街の場所なので使わない）。false なら今と同じ
local Town13Play = require(script.Parent.Town13Play)

local WorldClockService = {}

local current = nil -- 今の状態（WorldClock.stateAt）
local glass = nil -- 街の窓のメッシュ { part, color, material }（最初に 1 回だけ集める）
local lanterns = nil -- 夜だけつける光源（屋台のちょうちん）

local function world()
	return Workspace:FindFirstChild(Config.WORLD_CLOCK.WORLD_NAME or "SmashWorld")
end

-- 窓・夜の窓・季節の葉を探す所。今の街は見た目のフォルダ Visual だけ。新しい街は、ほかのスレッドの Luau の部品
-- （TOWN-020・021 の家や屋台）も Visual の外にあるので、街の Model 全体
local function lookRoot(root)
	local town = root and root:FindFirstChild("FukuokaTown")
	if Town13Play.enabled() then
		return town
	end
	return town and town:FindFirstChild("Visual")
end

-- 空と光（Config.LIGHTING の昼の値に、時間帯の値を重ねる）
local function applyLighting(phase)
	local P = Config.WORLD_CLOCK.PHASES[phase]
	if not P then
		return
	end
	local L = Config.LIGHTING
	Lighting.ClockTime = P.CLOCK_TIME
	Lighting.Brightness = P.BRIGHTNESS or L.BRIGHTNESS
	Lighting.Ambient = P.AMBIENT or L.AMBIENT
	Lighting.OutdoorAmbient = P.OUTDOOR_AMBIENT or L.OUTDOOR_AMBIENT
	Lighting.ExposureCompensation = P.EXPOSURE or L.EXPOSURE
	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if cc then
		cc.TintColor = P.TINT or L.COLOR_CORRECTION.TINT
	end
end

-- ジムの実光源（GymLights の SpotLight）。夜は明るくする（オーナーの指示）
local function applyGymLights(phase, root)
	local folder = root and root:FindFirstChild("GymLights")
	if not folder then
		return 0
	end
	local scale = (Config.WORLD_CLOCK.PHASES[phase] or {}).GYM_LIGHT_SCALE or 1
	local n = 0
	for _, d in ipairs(folder:GetDescendants()) do
		if d:IsA("SpotLight") then
			d.Brightness = GymPlan.LIGHTING.brightness * scale
			n += 1
		end
	end
	return n
end

-- 街の窓（見た目のメッシュのうち *_Glass_*）に灯りをつける・消す。色と材質を変えるだけ（光源は足さない）
local function applyTownWindows(phase, root)
	local visual = lookRoot(root)
	if not visual then
		return 0
	end
	if not glass then
		glass = {}
		for _, d in ipairs(visual:GetDescendants()) do
			if d:IsA("BasePart") and string.find(d.Name, "_Glass_") then
				table.insert(glass, { part = d, color = d.Color, material = d.Material, reflectance = d.Reflectance })
			end
		end
	end
	local W = (Config.WORLD_CLOCK.PHASES[phase] or {}).WINDOWS
	for _, g in ipairs(glass) do
		if g.part.Parent then
			if W then
				g.part.Material = Enum.Material.Neon
				g.part.Color = W
				g.part.Reflectance = 0
			else
				g.part.Material = g.material
				g.part.Color = g.color
				g.part.Reflectance = g.reflectance
			end
		end
	end
	return #glass
end

-- 夜の窓の灯り（見た目のメッシュのうち Night_*）。昼と朝は見せない。夕方と夜だけ、光って見える色にする（光源は足さない）
local function applyNightMeshes(phase, root)
	local visual = lookRoot(root)
	if not visual then
		return 0
	end
	local P = Config.WORLD_CLOCK.PHASES[phase] or {}
	local color = P.NIGHT_WINDOWS
	local share = P.NIGHT_SHARE
	local n = 0
	for _, d in ipairs(visual:GetDescendants()) do
		if d:IsA("BasePart") and string.find(d.Name, "^Night_") then
			-- FIX-NATURAL-001: 間のビル（Night_Brk_f<番号>）は、NIGHT_SHARE の割合だけ灯りをつける（全部のビルが同時に光らないように）。
			-- 消すビルは属性 NightOff = true（TownSmashService が、こわれた建物をもどすときにも消したままにする）
			local num = string.match(d.Name, "^Night_Brk_f(%d+)")
			local off = color ~= nil and share ~= nil and num ~= nil and ((tonumber(num) :: number) * 37 % 100) / 100 >= share
			d:SetAttribute("NightOff", if off then true else nil)
			if d:GetAttribute("Smashed") == true then
				continue -- TOWN-015: 吹っ飛んで消えている建物の窓は光らせない（もどるとき TownSmashService が今の見え方に合わせる）
			end
			d.CastShadow = false
			if off then
				d.Transparency = 1
			elseif color then
				d.Material = Enum.Material.Neon
				-- TOWN-009 中洲: 屋台のちょうちん・川面の灯りは、部品の属性 NightColor の色（assets/studio/build_town_props.luau が付ける）
				local own = d:GetAttribute("NightColor")
				d.Color = if typeof(own) == "Color3" then own else color
				d.Transparency = 0
			else
				d.Transparency = 1
			end
			n += 1
		end
	end
	return n
end

-- 夜だけ見せる行事の部品（TownEvents が属性 NightOnly を付けたもの。花火など）
local function applyNightOnly(phase, root)
	local town = root and root:FindFirstChild("FukuokaTown")
	local events = town and town:FindFirstChild("Events")
	if not events then
		return 0
	end
	local show = phase == "night"
	local n = 0
	for _, d in ipairs(events:GetDescendants()) do
		if d:IsA("BasePart") and d:GetAttribute("NightOnly") == true then
			d.Transparency = show and 0 or 1
			n += 1
		end
	end
	return n
end

-- 季節の木の色（見た目のメッシュのうち Season_<なまえ>_*）。色を変えるだけ
local function applySeason(season, root)
	local visual = lookRoot(root)
	local tints = Config.WORLD_CLOCK.SEASON_TINTS and Config.WORLD_CLOCK.SEASON_TINTS[season]
	if not (visual and tints) then
		return 0
	end
	local n = 0
	for _, d in ipairs(visual:GetDescendants()) do
		if d:IsA("BasePart") then
			local group = string.match(d.Name, "^Season_(%a+)")
			if group and tints[group] then
				d.Color = tints[group]
				n += 1
			end
		end
	end
	return n
end

-- 屋台のちょうちんの光（夜と夕方だけ。影なし・数は Config の表のとおり＝少し）
local function applyLanterns(phase, root)
	local town = root and root:FindFirstChild("FukuokaTown")
	if not town then
		return 0
	end
	local C = Config.WORLD_CLOCK.LANTERNS
	local on = (Config.WORLD_CLOCK.PHASES[phase] or {}).LANTERNS == true
	if not lanterns then
		lanterns = {}
		local ox, oz = town:GetAttribute("OriginX"), town:GetAttribute("OriginZ")
		if not (C and ox and oz) then
			return 0
		end
		local folder = Instance.new("Folder")
		folder.Name = "NightLights"
		local points = C.points
		if Town13Play.enabled() then
			-- 新しい街: 属性 NightLight = true の部品の位置（街の座標に直す）。数は今の点の数まで（重さを今と同じに）
			points = {}
			for _, d in ipairs(town:GetDescendants()) do
				if #points >= #C.points then
					break
				end
				if d:IsA("BasePart") and d:GetAttribute("NightLight") == true then
					table.insert(points, { d.Position.X - ox, d.Position.Y, oz - d.Position.Z })
				end
			end
		end
		for i, p in ipairs(points) do
			local holder = Instance.new("Part")
			holder.Name = "Lantern_" .. i
			holder.Anchored = true
			holder.CanCollide = false
			holder.CanQuery = false
			holder.CanTouch = false
			holder.CastShadow = false
			holder.Transparency = 1
			holder.Size = Vector3.new(0.4, 0.4, 0.4)
			holder.CFrame = CFrame.new(ox + p[1], p[2], oz - p[3]) -- 街の座標 → Roblox（TownKit の K.w と同じ）
			local light = Instance.new("PointLight")
			light.Color = C.color
			light.Range = C.range
			light.Brightness = C.brightness
			light.Shadows = false
			light.Parent = holder
			holder.Parent = folder
			table.insert(lanterns, light)
		end
		folder.Parent = town
	end
	for _, light in ipairs(lanterns) do
		light.Enabled = on
	end
	return #lanterns
end

-- 今の時刻で決め直して、変わっていれば見た目に反映する。戻り値: 今の状態
function WorldClockService.refresh(nowUnix)
	local C = Config.WORLD_CLOCK
	if not C or C.ENABLED ~= true then
		return nil
	end
	local state = WorldClock.stateAt(nowUnix or os.time())
	local changed = current == nil or current.phase ~= state.phase or current.season ~= state.season
	current = state
	ReplicatedStorage:SetAttribute("WorldSeason", state.season)
	ReplicatedStorage:SetAttribute("WorldPhase", state.phase)
	ReplicatedStorage:SetAttribute("WorldEvents", table.concat(state.events, ","))
	if changed then
		local root = world()
		applyLighting(state.phase)
		applyGymLights(state.phase, root)
		applyTownWindows(state.phase, root)
		applyLanterns(state.phase, root)
		applySeason(state.season, root)
		applyNightMeshes(state.phase, root)
	end
	-- 行事の期間に入った・終わったときは、飾りと当たりを作り直す（一覧が前と同じなら FukuokaTown 側で何もしない）
	FukuokaTown.refreshEvents(state.events)
	local okGym, errGym = pcall(GymEvents.refresh, state.date) -- P2-THAIDAY-001: ジムの中の行事（ムエタイの日）
	if not okGym then
		warn("[WorldClockService] ジムの行事を作れない: " .. tostring(errGym))
	end
	applyNightOnly(state.phase, world()) -- 行事を作り直したあとにも当てる（部品の数は少ない）
	return state
end

function WorldClockService.current()
	return current
end

-- WorldBuilder.build のあとに 1 回。そのあとは CHECK_SECONDS ごとに決め直す（時間帯が変わったときだけ見た目が変わる）
function WorldClockService.init()
	local C = Config.WORLD_CLOCK
	if not C or C.ENABLED ~= true then
		return
	end
	WorldClockService.refresh()
	task.spawn(function()
		while true do
			task.wait(C.CHECK_SECONDS or 60)
			local ok, err = pcall(WorldClockService.refresh)
			if not ok then
				warn("[WorldClockService] 決め直しに失敗: " .. tostring(err))
			end
		end
	end)
end

return WorldClockService
