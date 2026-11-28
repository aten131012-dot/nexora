-- GUINO1 : ตัวแสดงข้อผิดพลาดบนจอ (ใช้ได้แม้สคริปต์หลักพัง)
local __errCount = 0
local function showError(where, err)
	local msg = "[GUINO1] " .. tostring(where) .. "\n" .. tostring(err)
	pcall(warn, msg)
	pcall(function()
		__errCount = __errCount + 1
		local sg = Instance.new("ScreenGui")
		sg.Name = "GUINO1_ERR"
		sg.ResetOnSpawn = false
		sg.IgnoreGuiInset = true
		local box = Instance.new("TextButton")
		box.Size = UDim2.new(1, -20, 0, 130)
		box.Position = UDim2.fromOffset(10, 10 + (__errCount - 1) * 138)
		box.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
		box.BackgroundTransparency = 0.05
		box.TextColor3 = Color3.new(1, 1, 1)
		box.TextWrapped = true
		box.TextXAlignment = Enum.TextXAlignment.Left
		box.TextYAlignment = Enum.TextYAlignment.Top
		box.TextSize = 12
		box.Font = Enum.Font.Code
		box.Text = "GUINO1 รันไม่ผ่านบางส่วน - แคปหน้าจอนี้ส่งมาได้เลย (แตะเพื่อปิด)\n" .. string.sub(msg, 1, 700)
		box.Parent = sg
		box.MouseButton1Click:Connect(function() sg:Destroy() end)
		local ok = pcall(function() sg.Parent = gethui() end)
		if not ok or not sg.Parent then
			sg.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
		end
	end)
end

local function __main()
--[[
  GUINO1  |  NEXORA HUB GUI  (Roblox LocalScript / executor)
  ไฟล์เดียวจบ: หน้าโหลด + หน้าต่าง + หมวดหน้าหลัก + หมวดตั้งค่า
  - Studio: วางใน LocalScript (StarterGui)
  - ตัวรันสคริปต์: เปิดไฟล์นี้แล้วรันทั้งไฟล์
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local PhysicsService = game:GetService("PhysicsService")
local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")
local HttpService = game:GetService("HttpService")
local LocalPlayer = Players.LocalPlayer

-- ===================== CONFIG =====================
local HUB_TITLE = "NEXORA HUB"
local LOGO_ID = "rbxassetid://86383017875768"
local BG_ID = "rbxassetid://103808357914530"
local DISCORD_ICON = "rbxassetid://8387379664" -- รูปปุ่ม Discord
local DISCORD_LINK = "https://discord.gg/vHRMNpDsQ4"
local BG_DIM = 0.3 -- ความมืดทับภาพพื้นหลัง 0-1
local MIN_LOAD = 4.5 -- วินาทีขั้นต่ำของหน้าโหลด
local WIN_W, WIN_H = 540, 330
local WHITE = Color3.new(1, 1, 1)
local EFFECTS_ON = true
local lang = "TH"
local VERSION = "GUINO1 v2"

-- เสียง: {id, ความดัง, ความเร็ว} (ใส่ rbxassetid://ไอดีของคุณแทนได้)
local SOUND_ON = true
local MASTER_VOL = 0.5 -- ความดังรวม 0-1 (ปรับได้ในหน้า ตั้งค่า)
local SFX = {
	click = {"rbxasset://sounds/electronicpingshort.wav", 0.5, 1.2},
	note = {"rbxasset://sounds/electronicpingshort.wav", 0.45, 1.0},
	tick = {"rbxasset://sounds/electronicpingshort.wav", 0.25, 1.4},
	whoosh = {"rbxasset://sounds/swordslash.wav", 0.35, 1.0},
	boom = {"rbxasset://sounds/impact_explosion_03.mp3", 0.3, 0.9},
	gun = {"rbxasset://sounds/impact_explosion_03.mp3", 0.6, 2.4}, -- เสียงยิง (แทนด้วย rbxassetid://ไอดีเสียงปืนของคุณได้)
	stab = {"rbxasset://sounds/swordslash.wav", 0.7, 0.9},         -- เสียงแทง
}
-- ==================================================

-- ===== โหลดการตั้งค่าที่บันทึกไว้ (ถ้าเครื่องรองรับ readfile) =====
local SAVE_FILE = "GUINO1_settings.json"
local function loadSaved()
	local ok, data = pcall(function()
		if isfile and readfile and isfile(SAVE_FILE) then
			return HttpService:JSONDecode(readfile(SAVE_FILE))
		end
	end)
	if ok and type(data) == "table" then return data end
	return {}
end
local SAVED = loadSaved()
-- ค่าที่หมวดอื่นเก็บเอง (ปุ่มเลขท่าเต้น / กล่องแจ้งเตือนการฆ่า) เขียนลงไฟล์ตั้งค่าพร้อมกัน
local PERSIST = {favs = (type(SAVED.favs) == "table") and SAVED.favs or nil, kf = (type(SAVED.kf) == "table") and SAVED.kf or nil}
-- ฟังก์ชันที่เปิดอยู่ (คีย์ = ชื่อสวิตช์ภาษาอังกฤษ) ใช้บันทึก/เปิดอัตโนมัติหลังรันสคริปต์ใหม่
local TogReg = {}
local SAVED_TOGGLES = (type(SAVED.toggles) == "table") and SAVED.toggles or {}
local AUTO_TOGGLES = (SAVED.autoToggles == true)
local AUTOSAVE = (SAVED.autosave ~= false)
if SAVED.sound ~= nil then SOUND_ON = SAVED.sound and true or false end
if tonumber(SAVED.vol) then MASTER_VOL = math.clamp(tonumber(SAVED.vol), 0, 1) end
if SAVED.fx ~= nil then EFFECTS_ON = SAVED.fx and true or false end
if tonumber(SAVED.dim) then BG_DIM = math.clamp(tonumber(SAVED.dim), 0, 0.8) end
if SAVED.lang == "EN" or SAVED.lang == "TH" then lang = SAVED.lang end

-- รันสคริปต์อัตโนมัติหลังเข้าเกมใหม่/ย้ายเซิร์ฟ (ตั้งค่าได้ในหน้า ตั้งค่า)
local AUTORUN_FILE = "GUINO1.lua" -- ชื่อไฟล์สคริปต์ในโฟลเดอร์ workspace ของตัวรัน
local AUTORUN_ON = (SAVED.autorun == true)
local AUTORUN_URL = (type(SAVED.autorunUrl) == "string") and SAVED.autorunUrl or ""

local T = {
	TH = {s1 = "ตรวจสอบระบบ", s2 = "โหลดทรัพยากร", s3 = "เชื่อมต่อโมดูล", s4 = "พร้อมใช้งาน"},
	EN = {s1 = "Checking system", s2 = "Loading assets", s3 = "Linking modules", s4 = "Ready"},
}

-- ฟอนต์ (ถ้าเครื่องไม่มีจะใช้ Gotham แทน)
local function pickFont(name, fallback)
	local ok, f = pcall(function() return Enum.Font[name] end)
	return (ok and f) or fallback
end
local TITLE_FONT = pickFont("Michroma", Enum.Font.GothamBlack)
local HUD_FONT = pickFont("Sarpanch", Enum.Font.GothamBold)

-- ===== ธีมสี (ค่าเริ่มต้น = ขาว) =====
local THEMES = {
	{"ขาว", "White", Color3.fromRGB(235, 235, 235)},
	{"แดง", "Red", Color3.fromRGB(226, 52, 72)},
	{"เขียว", "Green", Color3.fromRGB(28, 190, 120)},
	{"ฟ้า", "Cyan", Color3.fromRGB(70, 190, 255)},
	{"ม่วง", "Purple", Color3.fromRGB(165, 110, 255)},
	{"ทอง", "Gold", Color3.fromRGB(255, 190, 60)},
}
local themeIdx = math.clamp(math.floor(tonumber(SAVED.theme) or 1), 1, #THEMES)
local ACCENT = THEMES[themeIdx][3]
local accentFns = {}
local function onAccent(fn)
	accentFns[#accentFns + 1] = fn
	fn(ACCENT)
end
local function setAccent(i)
	themeIdx = i
	ACCENT = THEMES[i][3]
	for _, f in ipairs(accentFns) do f(ACCENT) end
end
-- สีตัวอักษรที่อ่านออกบนพื้นสี accent
local function onAccentText(c)
	return (0.299 * c.R + 0.587 * c.G + 0.114 * c.B > 0.6) and Color3.fromRGB(10, 10, 10) or WHITE
end

-- helpers
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function corner(o, r) return new("UICorner", {CornerRadius = UDim.new(0, r)}, o) end
local function stroke(o, c, tr, th)
	return new("UIStroke", {Color = c, Transparency = tr or 0.5, Thickness = th or 1}, o)
end
local function tw(o, t, props, style, dir)
	local tween = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tween:Play()
	return tween
end

-- แสงวิ่งรอบขอบ (สีตามธีม)
local spinners = {}
local COMET = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.5, 0.88),
	NumberSequenceKeypoint.new(1, 0),
})
local function glow(parent, thickness, speed)
	local s = new("UIStroke", {Color = ACCENT, Thickness = thickness or 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, parent)
	local g = new("UIGradient", {Transparency = COMET}, s)
	table.insert(spinners, {g = g, speed = speed or 90})
	onAccent(function(c) s.Color = c end)
	return s, g
end

-- สายฟ้าขาว (ang เป็นเรเดียน) แตกกิ่งได้
local function bolt(parent, x, y, ang, len, thick, z, depth)
	depth = depth or 0
	local pts = {Vector2.new(x, y)}
	local segs = math.random(4, 7)
	local cx, cy = x, y
	for _ = 1, segs do
		local a = ang + math.rad(math.random(-45, 45))
		cx = cx + math.cos(a) * len / segs
		cy = cy + math.sin(a) * len / segs
		pts[#pts + 1] = Vector2.new(cx, cy)
	end
	local frames = {}
	for i = 1, #pts - 1 do
		local p1, p2 = pts[i], pts[i + 1]
		local d = p2 - p1
		local mid = UDim2.fromOffset((p1.X + p2.X) / 2, (p1.Y + p2.Y) / 2)
		local rot = math.deg(math.atan2(d.Y, d.X))
		for _, layer in ipairs({{thick * 3, 0.8}, {thick, 0}}) do
			frames[#frames + 1] = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = mid, Size = UDim2.fromOffset(d.Magnitude + 1, layer[1]), Rotation = rot, BackgroundColor3 = WHITE, BackgroundTransparency = layer[2], BorderSizePixel = 0, ZIndex = z or 20}, parent)
		end
	end
	if depth < 1 and len > 20 then
		for _ = 1, 2 do
			if math.random() < 0.6 then
				local p = pts[math.random(2, #pts - 1)]
				bolt(parent, p.X, p.Y, ang + math.rad(math.random(-70, 70)), len * 0.5, math.max(1, thick - 1), z, depth + 1)
			end
		end
	end
	task.delay(0.07, function()
		for _, f in ipairs(frames) do tw(f, 0.2, {BackgroundTransparency = 1}) end
		task.delay(0.22, function()
			for _, f in ipairs(frames) do f:Destroy() end
		end)
	end)
end

-- คลื่นกระแทกวงกลม
local function shock(parent, x, y, size, dur, z)
	dur = dur or 0.6
	local f = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(4, 4), BackgroundTransparency = 1, ZIndex = z or 20}, parent)
	corner(f, 1000)
	local s = stroke(f, WHITE, 0, 2)
	tw(f, dur, {Size = UDim2.fromOffset(size, size)})
	tw(s, dur, {Transparency = 1, Thickness = 0.5})
	task.delay(dur + 0.05, function() f:Destroy() end)
end

-- ประกาย
local function spark(parent, x, y, ang, dist, size, z)
	size = size or 3
	local f = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(size, size), Rotation = math.random(0, 90), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = z or 20}, parent)
	local d = 0.35 + math.random() * 0.3
	tw(f, d, {Position = UDim2.fromOffset(x + math.cos(ang) * dist, y + math.sin(ang) * dist), BackgroundTransparency = 1, Size = UDim2.fromOffset(1, 1)})
	task.delay(d + 0.05, function() f:Destroy() end)
end
local function burst(parent, x, y, n, dist, z)
	for _ = 1, n do
		spark(parent, x, y, math.random() * math.pi * 2, dist * (0.5 + math.random() * 0.7), math.random(2, 4), z)
	end
end

-- ripple effect สำหรับปุ่มสี่เหลี่ยม
local function ripple(parent, bw, bh, z)
	local f = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(4, 4), BackgroundColor3 = WHITE, BackgroundTransparency = 0.4, BorderSizePixel = 0, ClipsDescendants = false, ZIndex = (z or 5) + 1}, parent)
	corner(f, 100)
	tw(f, 0.4, {Size = UDim2.fromOffset(bw * 1.6, bh * 1.6), BackgroundTransparency = 1})
	task.delay(0.42, function() f:Destroy() end)
end

-- หลุมดำ (เอฟเฟกต์โดนยิง/โดนมีด): วงดำยุบตัวกลางจอ + วงแหวนหมุน + คลื่นกระแทก
local FXLayer = nil
local function fxLayer()
	if FXLayer and FXLayer.Parent then return FXLayer end
	FXLayer = new("ScreenGui", {Name = "GUINO1_FX", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 60, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}, nil)
	local ok = pcall(function() FXLayer.Parent = gethui() end)
	if not ok or not FXLayer.Parent then FXLayer.Parent = LocalPlayer:WaitForChild("PlayerGui") end
	return FXLayer
end
local function blackHoleFX(x, y, big)
	local layer = fxLayer()
	local sz = big and 90 or 54
	local hole = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(2, 2), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 25}, layer)
	corner(hole, 1000)
	local ring = stroke(hole, ACCENT, 0.1, 3)
	local grad = new("UIGradient", {Transparency = COMET}, ring)
	onAccent(function(c) ring.Color = c end)
	local spin = 0
	local conn
	conn = RunService.RenderStepped:Connect(function(dt)
		spin = spin + dt * 480
		grad.Rotation = spin % 360
	end)
	-- ดูดเข้า: ขยายเร็วแล้วยุบวูบเดียว ให้ความรู้สึกหลุมดำกลืนเป้าหมาย
	tw(hole, 0.12, {Size = UDim2.fromOffset(sz, sz), BackgroundTransparency = 0.15}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	burst(layer, x, y, 10, sz * 0.9, 26)
	task.delay(0.14, function()
		tw(hole, 0.22, {Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1}, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		tw(ring, 0.22, {Transparency = 1})
	end)
	task.delay(0.4, function()
		if conn then conn:Disconnect() end
		hole:Destroy()
	end)
end

-- แฟลงสีขาว
local function flashFrame(parent, z, strength, dur)
	dur = dur or 0.25
	local f = new("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 1 - (strength or 0.8), BorderSizePixel = 0, ZIndex = z or 30}, parent)
	tw(f, dur, {BackgroundTransparency = 1})
	task.delay(dur + 0.05, function() f:Destroy() end)
end

-- เสียงนุ่ม: บีบช่วงความสูงต่ำให้แคบ + ตัดเสียงแหลม + คุมความดังรวม
local function softPitch(sp)
	return math.clamp(0.8 + (sp - 0.7) * 0.35, 0.55, 1.5)
end
local function sfx(name, vol, speed)
	if not SOUND_ON or MASTER_VOL <= 0 then return end
	local d = SFX[name]
	if not d then return end
	local s = Instance.new("Sound")
	s.SoundId = d[1]
	s.Volume = (vol or d[2]) * MASTER_VOL
	s.PlaybackSpeed = softPitch(speed or d[3])
	pcall(function()
		local eq = Instance.new("EqualizerSoundEffect")
		eq.HighGain = -18
		eq.MidGain = -3
		eq.LowGain = 2
		eq.Parent = s
	end)
	s.Parent = SoundService
	s:Play()
	s.Ended:Connect(function() s:Destroy() end)
	task.delay(6, function()
		if s.Parent then s:Destroy() end
	end)
end
local function sfxSeq(name, speeds, gap, vol)
	for i, sp in ipairs(speeds) do
		task.delay((i - 1) * gap, function() sfx(name, vol, sp) end)
	end
end

-- เอฟเฟคปุ่ม: ชี้ขยาย / กดยุบ
local function fx(btn, hoverColor)
	local us = new("UIScale", {Scale = 1}, btn)
	local rest = btn.BackgroundColor3
	local hovered = false
	btn.MouseEnter:Connect(function()
		hovered = true
		tw(us, 0.12, {Scale = 1.1})
		tw(btn, 0.12, {BackgroundColor3 = hoverColor})
	end)
	btn.MouseLeave:Connect(function()
		hovered = false
		tw(us, 0.12, {Scale = 1})
		tw(btn, 0.12, {BackgroundColor3 = rest})
	end)
	btn.MouseButton1Down:Connect(function() tw(us, 0.08, {Scale = 0.9}) end)
	btn.MouseButton1Up:Connect(function()
		tw(us, 0.12, {Scale = hovered and 1.1 or 1}, Enum.EasingStyle.Back)
	end)
end

local dragMoved = 0
local function makeDrag(handle, target)
	local dragging, dStart, sPos
	handle.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging, dStart, sPos, dragMoved = true, i.Position, target.Position, 0
			i.Changed:Connect(function()
				if i.UserInputState == Enum.UserInputState.End then dragging = false end
			end)
		end
	end)
	UIS.InputChanged:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - dStart
			dragMoved = math.max(dragMoved, d.Magnitude)
			target.Position = UDim2.new(sPos.X.Scale, sPos.X.Offset + d.X, sPos.Y.Scale, sPos.Y.Offset + d.Y)
		end
	end)
end

-- gui
pcall(function()
	local hui = gethui and gethui()
	for _, parent in ipairs({LocalPlayer:FindFirstChild("PlayerGui") or LocalPlayer, hui or LocalPlayer}) do
		local old = parent:FindFirstChild("NEXORA_HIDDEN_GUI")
		if old then old:Destroy() end
	end
end)
local gui = new("ScreenGui", {Name = "NEXORA_HIDDEN_GUI", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}, nil)
pcall(function() gui.ScreenInsets = Enum.ScreenInsets.None end)
local okHui = pcall(function() gui.Parent = gethui() end)
if not okHui or not gui.Parent then gui.Parent = LocalPlayer:WaitForChild("PlayerGui") end

local cam = workspace.CurrentCamera
local vp = cam and cam.ViewportSize or Vector2.new(800, 400)
local base = math.clamp(math.min(vp.X / (WIN_W + 40), vp.Y / (WIN_H + 30)), 0.55, 1)

-- ลูปกลางตัวเดียว (Heartbeat)
local frameFns = {}
local T0 = os.clock()
local function onFrame(fn)
	frameFns[fn] = true
	return function() frameFns[fn] = nil end
end
local hb
hb = RunService.Heartbeat:Connect(function(dt)
	if not gui.Parent then hb:Disconnect() return end
	local t = os.clock() - T0
	for fn in pairs(frameFns) do fn(t, dt) end
end)
onFrame(function(t)
	for _, s in ipairs(spinners) do s.g.Rotation = (t * s.speed) % 360 end
end)

-- ===== รันสคริปต์อัตโนมัติหลังย้ายเซิร์ฟ/เข้าใหม่ (ต้องใช้ตัวรันที่รองรับ queue_on_teleport) =====
local function autorunCode()
	if AUTORUN_URL ~= "" then
		return string.format("loadstring(game:HttpGet(%q))()", AUTORUN_URL)
	end
	return string.format("local f = %q if isfile and isfile(f) then loadstring(readfile(f))() end", AUTORUN_FILE)
end
local lastQueue = -100
local function queueAutorun()
	local q = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
	if not q then return false end
	if os.clock() - lastQueue < 20 then return true end
	lastQueue = os.clock()
	return (pcall(q, autorunCode()))
end
pcall(function()
	LocalPlayer.OnTeleport:Connect(function(state)
		if AUTORUN_ON and (state == Enum.TeleportState.Started or state == Enum.TeleportState.RequestedFromServer) then
			queueAutorun()
		end
	end)
end)

-- ตัวกันพัง: ถ้าส่วนไหนผิดพลาดจะแสดงข้อความบนจอ (แตะเพื่อปิด) และส่วนอื่นยังทำงานต่อ
local function guard(where, fn)
	local ok, err = xpcall(fn, function(e) return tostring(e) .. "\n" .. debug.traceback("", 2) end)
	if not ok then showError(where, err) end
	return ok
end

-- ===================== หน้าต่าง + หัวเรื่อง + แถบข้าง =====================
local Win = new("Frame", {Name = "Win", Size = UDim2.fromOffset(WIN_W, WIN_H), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Visible = false}, gui)
local scale = new("UIScale", {Scale = base}, Win)
local Main = new("CanvasGroup", {Name = "Main", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(12, 12, 12), BorderSizePixel = 0, GroupTransparency = 1}, Win)
corner(Main, 16)
local Rim = new("Frame", {Name = "Rim", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5}, Win)
corner(Rim, 16)
glow(Rim, 2.5, 90)
local Rim2 = new("Frame", {Name = "Rim2", Size = UDim2.new(1, 8, 1, 8), Position = UDim2.fromOffset(-4, -4), BackgroundTransparency = 1, ZIndex = 5}, Win)
corner(Rim2, 20)
glow(Rim2, 1, -150)

new("ImageLabel", {Name = "Background", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = BG_ID, ScaleType = Enum.ScaleType.Crop, ZIndex = 1}, Main)
local Dim = new("Frame", {Name = "Dim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1 - BG_DIM, BorderSizePixel = 0, ZIndex = 1}, Main)

-- แสงสแกนไล่ลง + ฝุ่นแสงลอย
local Scan = new("Frame", {Size = UDim2.new(1, 0, 0, 70), Position = UDim2.fromOffset(0, -70), BackgroundColor3 = WHITE, BackgroundTransparency = 0.88, BorderSizePixel = 0, ZIndex = 2}, Main)
new("UIGradient", {Rotation = 90, Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.5, 0),
	NumberSequenceKeypoint.new(1, 1),
})}, Scan)
local dust = {}
for i = 1, 16 do
	local sz = math.random(1, 3)
	local f = new("Frame", {Size = UDim2.fromOffset(sz, sz), BackgroundColor3 = WHITE, BackgroundTransparency = 0.4 + math.random() * 0.4, BorderSizePixel = 0, ZIndex = 2}, Main)
	dust[i] = {f = f, x = math.random(0, WIN_W), y = math.random(0, WIN_H), sp = 10 + math.random() * 25, ph = math.random() * 6.28}
end
onFrame(function(t, dt)
	Scan.Position = UDim2.fromOffset(0, ((t * 0.3) % 1) * (WIN_H + 140) - 70)
	for _, p in ipairs(dust) do
		p.y = p.y - p.sp * dt
		if p.y < -4 then
			p.y = WIN_H + 4
			p.x = math.random(0, WIN_W)
		end
		p.f.Position = UDim2.fromOffset(p.x + math.sin(t + p.ph) * 8, p.y)
	end
end)

-- หัวเรื่อง: โลโก้ + ชื่อ + คำรอง (สไตล์ MOBILE INTERFACE)
local Top = new("Frame", {Name = "Top", Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 0, 40), BackgroundColor3 = Color3.fromRGB(8, 8, 8), BackgroundTransparency = 0.2, BorderSizePixel = 0, ZIndex = 3}, Main)
corner(Top, 12)
stroke(Top, Color3.fromRGB(120, 120, 120), 0.65, 1)
local Logo = new("ImageLabel", {Name = "Logo", Size = UDim2.fromOffset(30, 30), Position = UDim2.fromOffset(7, 5), BackgroundTransparency = 1, Image = LOGO_ID, ZIndex = 4}, Top)
corner(Logo, 9)
local logoStroke = stroke(Logo, ACCENT, 0.1, 1.5)
onAccent(function(c) logoStroke.Color = c end)
local TitleLbl = new("TextLabel", {Position = UDim2.fromOffset(46, 4), Size = UDim2.fromOffset(220, 18), BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, Font = TITLE_FONT, TextSize = 12, TextColor3 = WHITE, Text = HUB_TITLE, ZIndex = 4}, Top)
new("UIGradient", {Color = ColorSequence.new(WHITE, Color3.fromRGB(150, 150, 150)), Rotation = 90}, TitleLbl)
new("UIStroke", {Color = WHITE, Thickness = 1, Transparency = 0.85}, TitleLbl)
local SubLbl = new("TextLabel", {Position = UDim2.fromOffset(46, 22), Size = UDim2.fromOffset(220, 14), BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, Font = HUD_FONT, TextSize = 11, TextColor3 = ACCENT, Text = "MOBILE INTERFACE", ZIndex = 4}, Top)
onAccent(function(c) SubLbl.TextColor3 = c end)

-- ปุ่มแบนเรียบ กดแล้วมีประกาย + เสียงนุ่ม
local function topBtn(txt, w, off)
	local b = new("TextButton", {Size = UDim2.fromOffset(w, 26), Position = UDim2.new(1, -(off + w), 0.5, -13), BackgroundColor3 = Color3.fromRGB(32, 32, 32), BackgroundTransparency = 0.15, Text = txt, Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = WHITE, RichText = true, AutoButtonColor = false, ZIndex = 4}, Top)
	corner(b, 8)
	stroke(b, Color3.fromRGB(110, 110, 110), 0.35, 1)
	fx(b, Color3.fromRGB(58, 58, 58))
	b.MouseButton1Click:Connect(function()
		burst(b, w / 2, 13, 7, 18, 30)
		sfx("click", nil, 1.7 + math.random() * 0.5)
	end)
	return b
end
local BtnClose = topBtn("×", 26, 8)
local BtnMin = topBtn("-", 26, 38)
local BtnSize = topBtn("□", 26, 68)

-- ปุ่มภาษา แสดงเป็น TH/EN (ภาษาที่ใช้อยู่เป็นตัวขาว)
local function langText()
	if lang == "TH" then
		return '<font color="rgb(255,255,255)">TH</font><font color="rgb(120,120,120)">/EN</font>'
	end
	return '<font color="rgb(120,120,120)">TH/</font><font color="rgb(255,255,255)">EN</font>'
end
local BtnLang = topBtn("", 54, 98)
BtnLang.Font = TITLE_FONT
BtnLang.TextSize = 9
BtnLang.Text = langText()
makeDrag(Top, Win)

-- แถบข้าง (โปรไฟล์ + เมนูใหญ่ สไตล์ในภาพ)
local SIDE_W = 130
local Side = new("Frame", {Name = "Side", Position = UDim2.fromOffset(6, 52), Size = UDim2.new(0, SIDE_W, 1, -58), BackgroundColor3 = Color3.fromRGB(10, 10, 10), BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = 3}, Main)
corner(Side, 14)
stroke(Side, Color3.fromRGB(120, 120, 120), 0.65, 1)

-- ===================== ตรรกะหน้าต่าง + แถบข้าง + โลโก้ลอย =====================
local Content = new("Frame", {Name = "Content", Position = UDim2.fromOffset(6 + SIDE_W + 6, 52), Size = UDim2.new(1, -(6 + SIDE_W + 12), 1, -58), BackgroundTransparency = 1, ZIndex = 3}, Main)

-- ภาษา: ข้อความสองภาษาที่สลับได้
local langRegs = {}
local function applyOne(e) e.o.Text = (lang == "TH") and e.th or e.en end
local function tr(obj, th, en)
	local e = {o = obj, th = th, en = en}
	langRegs[#langRegs + 1] = e
	applyOne(e)
	return e
end
local function applyLang()
	for _, e in ipairs(langRegs) do applyOne(e) end
end

-- ตัวช่วย UI
local GRAY = Color3.fromRGB(180, 180, 180)
local function copyText(s)
	local f = setclipboard or toclipboard or (syn and syn.write_clipboard)
	if f then
		local ok = pcall(f, s)
		return ok
	end
	return false
end
local function mkLabel(parent, x, y, w, h, text, size, color, font, align)
	return new("TextLabel", {Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1, Text = text or "", TextSize = size or 12, TextColor3 = color or WHITE, Font = font or Enum.Font.GothamBold, TextXAlignment = align or Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5}, parent)
end
local function mkCard(parent, h, order)
	local f = new("Frame", {Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = Color3.fromRGB(14, 14, 14), BackgroundTransparency = 0.25, BorderSizePixel = 0, LayoutOrder = order, ZIndex = 4}, parent)
	corner(f, 12)
	stroke(f, Color3.fromRGB(120, 120, 120), 0.6, 1)
	return f
end
-- เอฟเฟคปุ่มกว้าง (ไม่ขยายขนาด)
local function fxFlat(btn, hoverColor)
	local rest = btn.BackgroundColor3
	btn.MouseEnter:Connect(function() tw(btn, 0.12, {BackgroundColor3 = hoverColor}) end)
	btn.MouseLeave:Connect(function() tw(btn, 0.12, {BackgroundColor3 = rest}) end)
	btn.MouseButton1Down:Connect(function() tw(btn, 0.08, {BackgroundTransparency = 0.5}) end)
	btn.MouseButton1Up:Connect(function() tw(btn, 0.12, {BackgroundTransparency = 0.15}) end)
end

-- ป้ายแจ้งเตือนเล็กๆ ด้านล่างหน้าต่าง
local Toast = new("TextLabel", {AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 28), Size = UDim2.fromOffset(280, 26), BackgroundColor3 = Color3.fromRGB(235, 235, 235), BackgroundTransparency = 0.05, TextColor3 = Color3.fromRGB(10, 10, 10), Font = HUD_FONT, TextSize = 13, Text = "", ZIndex = 40}, Main)
corner(Toast, 13)
local toastId = 0
local function toast(th, en)
	toastId = toastId + 1
	local id = toastId
	Toast.Text = (lang == "TH") and th or (en or th)
	tw(Toast, 0.2, {Position = UDim2.new(0.5, 0, 1, -10)}, Enum.EasingStyle.Back)
	task.delay(1.8, function()
		if id == toastId then tw(Toast, 0.2, {Position = UDim2.new(0.5, 0, 1, 28)}) end
	end)
end
local function copyToast(s, th, en)
	if copyText(s) then
		toast(th, en)
	else
		toast("เครื่องนี้ไม่รองรับการคัดลอก", "Copy not supported here")
	end
end

-- ค่าที่บันทึกได้ + ฟังก์ชันบันทึก
local userScale = tonumber(SAVED.scale) and math.clamp(tonumber(SAVED.scale), 0.7, 1.4) or 1
local uiOpacity = tonumber(SAVED.opacity) and math.clamp(tonumber(SAVED.opacity), 0.5, 1) or 1
local saveQueued = false
local function saveSettings(force)
	if (not AUTOSAVE and not force) or not writefile or saveQueued then return end
	saveQueued = true
	task.delay(0.6, function()
		saveQueued = false
		pcall(function()
			writefile(SAVE_FILE, HttpService:JSONEncode({
				sound = SOUND_ON, vol = MASTER_VOL, fx = EFFECTS_ON, dim = BG_DIM,
				scale = userScale, opacity = uiOpacity, theme = themeIdx, lang = lang, autosave = AUTOSAVE,
				autorun = AUTORUN_ON, autorunUrl = AUTORUN_URL,
				toggles = SAVED_TOGGLES, autoToggles = AUTO_TOGGLES,
				favs = PERSIST.favs, kf = PERSIST.kf,
			}))
		end)
	end)
end

-- ฟังก์ชันเซิร์ฟเวอร์ (เติมไว้ในหมวดตั้งค่า ใช้ร่วมกับหน้าหลัก)
local SRV = {}

-- สายฟ้ารอบหน้าต่าง
local function strikeWin(big)
	local side = math.random(1, 4)
	local x, y, ang
	if side == 1 then x, y, ang = math.random(20, WIN_W - 20), 0, -90
	elseif side == 2 then x, y, ang = math.random(20, WIN_W - 20), WIN_H, 90
	elseif side == 3 then x, y, ang = 0, math.random(20, WIN_H - 20), 180
	else x, y, ang = WIN_W, math.random(20, WIN_H - 20), 0 end
	bolt(Win, x, y, math.rad(ang + math.random(-25, 25)), big and math.random(60, 110) or math.random(30, 70), big and 3 or 2, 20)
end

-- เปิด/ปิดหน้าต่าง (มีเสียงนุ่ม)
local isBig = false
local opened = false
local function target() return base * userScale * (isBig and 1.2 or 1) end
local function openWin()
	if opened then return end
	opened = true
	Win.Visible = true
	scale.Scale = target() * 0.8
	tw(scale, 0.3, {Scale = target()}, Enum.EasingStyle.Back)
	tw(Main, 0.22, {GroupTransparency = 1 - uiOpacity})
	if EFFECTS_ON then
		flashFrame(Main, 30, 0.55, 0.45)
		shock(Win, WIN_W / 2, WIN_H / 2, 760, 0.7, 25)
		for _ = 1, 6 do strikeWin(true) end
	end
	sfx("whoosh", 0.45, 1.5)
	sfxSeq("note", {1.4, 1.9}, 0.07, 0.4)
end
local function closeWin()
	if not opened then return end
	opened = false
	tw(scale, 0.18, {Scale = target() * 0.85})
	tw(Main, 0.18, {GroupTransparency = 1})
	sfx("whoosh", 0.4, 0.9)
	sfxSeq("note", {1.5, 1.1}, 0.07, 0.35)
	task.delay(0.2, function()
		if not opened then Win.Visible = false end
	end)
end

-- หน้า (Pages)
local Pages, NavBtns = {}, {}
local currentTab
local function makePage(name)
	local p = new("ScrollingFrame", {Name = name, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = WHITE, ScrollBarImageTransparency = 0.5, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y, Visible = false, ZIndex = 3}, Content)
	new("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, p)
	new("UIPadding", {PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8)}, p)
	Pages[name] = p
	return p
end
makePage("home")
makePage("settings")
for _, pn in ipairs({"esp", "fling", "warp", "murder", "sheriff", "farm", "event", "music", "decor", "player", "fx", "anim"}) do makePage(pn) end

-- ไอคอนวาดจากกรอบ (เห็นชัวร์ ไม่พึ่งฟอนต์/อิโมจิ): บ้าน + เฟือง
local function makeIcon(kind, parent, x, y, sc)
	local box = new("Frame", {Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(22, 22), BackgroundTransparency = 1, ZIndex = 6}, parent)
	if sc then new("UIScale", {Scale = sc}, box) end
	local parts = {}
	local function part(px, py, w, h, r, rot, keep)
		local f = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(px, py), Size = UDim2.fromOffset(w, h), Rotation = rot or 0, BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 6}, box)
		if r and r > 0 then corner(f, r) end
		if not keep then parts[#parts + 1] = f end
		return f
	end
	local hole
	if kind == "home" then
		part(11, 9, 13, 13, 2, 45)
		part(11, 15, 14, 10, 2, 0)
		hole = part(11, 17, 4, 6, 1, 0, true)
	elseif kind == "user" then
		part(11, 7, 9, 9, 4, 0)
		part(11, 17, 15, 9, 4, 0)
		hole = part(11, 11, 1, 1, 0, 0, true)
	elseif kind == "list" then
		part(11, 5, 16, 3, 1, 0)
		part(11, 11, 16, 3, 1, 0)
		part(11, 17, 16, 3, 1, 0)
		hole = part(11, 11, 1, 1, 0, 0, true)
	elseif kind == "star" then
		part(11, 11, 13, 13, 2, 0)
		part(11, 11, 13, 13, 2, 45)
		hole = part(11, 11, 5, 5, 2, 0, true)
	else
		part(11, 11, 19, 4, 1, 0)
		part(11, 11, 19, 4, 1, 90)
		part(11, 11, 19, 4, 1, 45)
		part(11, 11, 19, 4, 1, -45)
		part(11, 11, 14, 14, 7, 0)
		hole = part(11, 11, 6, 6, 3, 0, true)
	end
	return {
		setColor = function(c) for _, f in ipairs(parts) do f.BackgroundColor3 = c end end,
		setHole = function(c) hole.BackgroundColor3 = c end,
	}
end

-- สไตล์ปุ่มเมนู: ปุ่มที่เลือก = พื้นสี accent + แถบขาวด้านซ้าย (เหมือนในภาพ)
local NAV_IDLE = Color3.fromRGB(30, 30, 30)
local function styleNav()
	for n, nb in pairs(NavBtns) do
		local on = (n == currentTab)
		local fg = on and onAccentText(ACCENT) or GRAY
		tw(nb.b, 0.18, {BackgroundColor3 = on and ACCENT or NAV_IDLE, BackgroundTransparency = on and 0 or 0.2})
		tw(nb.ind, 0.18, {BackgroundTransparency = on and 0 or 1})
		nb.ind.BackgroundColor3 = onAccentText(ACCENT)
		tw(nb.lb, 0.18, {TextColor3 = fg})
		nb.ic.setColor(fg)
		nb.ic.setHole(on and ACCENT or NAV_IDLE)
	end
end
onAccent(styleNav)

local function selectTab(name, silent)
	if currentTab == name then return end
	currentTab = name
	for n, p in pairs(Pages) do p.Visible = (n == name) end
	styleNav()
	local pg = Pages[name]
	pg.Position = UDim2.fromOffset(0, 10)
	tw(pg, 0.2, {Position = UDim2.fromOffset(0, 0)})
	if not silent then sfx("click", nil, 1.5) end
end

-- เพิ่มหมวดใหม่: navBtn("home"|"gear"|"user"|"list"|"star"|nil, "ชื่อไทย", "EN NAME", "ชื่อหน้า", false) + makePage("ชื่อหน้า")
-- kind = nil -> ไม่วาดไอคอน (ใช้อิโมจิในชื่อแทน) / ปุ่มที่ไม่ใช่ atBottom อยู่ในกรอบเลื่อนได้
local NAV_H = 34
local navTop = 0
local NavScroll = new("ScrollingFrame", {Name = "NavScroll", Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, 0, 1, -(NAV_H + 14)), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2, ScrollBarImageColor3 = WHITE, ScrollBarImageTransparency = 0.5, CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y, ZIndex = 4}, Side)
local function navBtn(kind, th, en, name, atBottom)
	local yTop = 8 + navTop * (NAV_H + 6)
	if not atBottom then
		navTop = navTop + 1
		NavScroll.CanvasSize = UDim2.fromOffset(0, yTop + NAV_H + 8)
	end
	local b = new("TextButton", {AnchorPoint = Vector2.new(0, atBottom and 1 or 0), Position = UDim2.new(0, 8, atBottom and 1 or 0, atBottom and -8 or yTop), Size = UDim2.new(1, -16, 0, NAV_H), BackgroundColor3 = NAV_IDLE, BackgroundTransparency = 0.2, Text = "", AutoButtonColor = false, ZIndex = 4}, atBottom and Side or NavScroll)
	corner(b, 10)
	stroke(b, Color3.fromRGB(120, 120, 120), 0.7, 1)
	local ind = new("Frame", {Size = UDim2.fromOffset(3, 16), Position = UDim2.new(0, 3, 0.5, -8), BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 6}, b)
	corner(ind, 2)
	local ic
	local lx = 36
	if kind then
		ic = makeIcon(kind, b, 12, 8, 0.8)
	else
		ic = {setColor = function() end, setHole = function() end}
		lx = 12
	end
	local lb = new("TextLabel", {Position = UDim2.fromOffset(lx, 0), Size = UDim2.new(1, -(lx + 4), 1, 0), BackgroundTransparency = 1, Font = HUD_FONT, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = GRAY, ZIndex = 6}, b)
	tr(lb, th, en)
	NavBtns[name] = {b = b, ind = ind, ic = ic, lb = lb}
	b.MouseButton1Click:Connect(function() selectTab(name) end)
end

navBtn("home", "หน้าหลัก", "HOME", "home", false)
navBtn(nil, "👁️ ESP", "👁️ ESP", "esp", false)
navBtn(nil, "🧻 ฟลิ้ง", "🧻 FLING", "fling", false)
navBtn(nil, "🐋 วาร์ป", "🐋 WARP", "warp", false)
navBtn(nil, "🔪 ฆาตกร", "🔪 MURDERER", "murder", false)
navBtn(nil, "🔫 นายอำเภอ", "🔫 SHERIFF", "sheriff", false)
navBtn(nil, "🪙 ฟาร์ม", "🪙 FARM", "farm", false)
navBtn(nil, "🍬 อีเวนท์", "🍬 EVENT", "event", false)
navBtn(nil, "🎵 เพลง", "🎵 MUSIC", "music", false)
navBtn(nil, "🦵 ของตกแต่ง", "🦵 DECOR", "decor", false)
navBtn(nil, "🏃 ผู้เล่น", "🏃 PLAYER", "player", false)
navBtn(nil, "✨ เอฟเฟค", "✨ EFFECTS", "fx", false)
navBtn(nil, "💃 อนิเมชั่น", "💃 ANIMATION", "anim", false)
navBtn("gear", "ตั้งค่า", "SETTINGS", "settings", true)
selectTab("home", true)

-- ตัวสุ่มค่าสถานะกลาง (ทุก 0.25 วินาที ทำงานเฉพาะตอนเปิดหน้าต่าง)
local Stats = game:GetService("Stats")
local sampleCbs = {}
local function onSample(cb) sampleCbs[#sampleCbs + 1] = cb end
local S = {fps = 60, ping = 0, mem = 0}
do
	local acc, frames = 0, 0
	onFrame(function(t, dt)
		acc = acc + dt
		frames = frames + 1
		if acc < 0.25 then return end
		S.fps = frames / acc
		acc, frames = 0, 0
		if not opened then return end
		S.ping, S.mem = 0, 0
		pcall(function() S.ping = Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
		pcall(function() S.mem = Stats:GetTotalMemoryUsageMb() end)
		for _, cb in ipairs(sampleCbs) do cb(S, t) end
	end)
end
-- ปุ่มบนแถบ
BtnLang.MouseButton1Click:Connect(function()
	lang = (lang == "TH") and "EN" or "TH"
	BtnLang.Text = langText()
	applyLang()
	saveSettings()
	sfxSeq("note", {1.6, 2.1}, 0.06, 0.4)
end)
BtnSize.MouseButton1Click:Connect(function()
	isBig = not isBig
	if opened then tw(scale, 0.2, {Scale = target()}) end
end)
BtnMin.MouseButton1Click:Connect(closeWin)
BtnClose.MouseButton1Click:Connect(function() gui:Destroy() end)

-- โลโก้ลอย (แสดงตลอด)
local Float = new("Frame", {Name = "Float", Size = UDim2.fromOffset(64, 64), Position = UDim2.new(0, 16, 0.5, -32), BackgroundTransparency = 1, Visible = false, ZIndex = 10}, gui)
local FI = new("Frame", {Name = "FI", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 10}, Float)
local FS = new("UIScale", {Scale = 1}, FI)
local RingA = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(58, 58), BackgroundTransparency = 1, ZIndex = 11}, FI)
corner(RingA, 16)
glow(RingA, 2, 140)
local RingB = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(72, 72), BackgroundTransparency = 1, ZIndex = 11}, FI)
corner(RingB, 20)
glow(RingB, 1.5, -100)
local FloatBtn = new("ImageButton", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(46, 46), BackgroundColor3 = Color3.fromRGB(12, 12, 12), Image = LOGO_ID, AutoButtonColor = false, ZIndex = 12}, FI)
corner(FloatBtn, 12)
fx(FloatBtn, Color3.fromRGB(40, 40, 40))
makeDrag(FloatBtn, Float)
FloatBtn.MouseButton1Click:Connect(function()
	if dragMoved < 6 then
		shock(FI, 32, 32, 150, 0.6, 9)
		burst(FI, 32, 32, 10, 34, 14)
		if opened then closeWin() else openWin() end
	end
end)

-- จุดแสงโคจรรอบโลโก้ลอย
local orb = {}
for i = 1, 3 do
	local d = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(5, 5), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 13}, FI)
	corner(d, 3)
	stroke(d, WHITE, 0.6, 2)
	orb[i] = {f = d, sp = 1.6 + i * 0.5, ph = i * 2.1, r = 38 + i * 2}
end
onFrame(function(t)
	FI.Position = UDim2.new(0.5, 0, 0.5, math.sin(t * 2.2) * 3)
	for _, o in ipairs(orb) do
		local a = t * o.sp + o.ph
		o.f.Position = UDim2.fromOffset(32 + math.cos(a) * o.r, 32 + math.sin(a) * o.r)
	end
end)

-- สายฟ้ารอบโลโก้ลอย
local function strikeFloat()
	local side = math.random(1, 4)
	local x, y, ang
	if side == 1 then x, y, ang = math.random(10, 54), 3, -90
	elseif side == 2 then x, y, ang = math.random(10, 54), 61, 90
	elseif side == 3 then x, y, ang = 3, math.random(10, 54), 180
	else x, y, ang = 61, math.random(10, 54), 0 end
	bolt(FI, x, y, math.rad(ang + math.random(-25, 25)), math.random(14, 30), 1, 20)
end

-- ตัวจัดจังหวะสายฟ้า/คลื่น (ปิดได้ในหน้า ตั้งค่า)
task.spawn(function()
	local nextBigT = 0
	while gui.Parent do
		task.wait(0.22 + math.random() * 0.5)
		if opened and EFFECTS_ON then
			strikeWin(false)
			if math.random() < 0.4 then task.delay(0.06, strikeWin) end
			if os.clock() > nextBigT and math.random() < 0.18 then
				nextBigT = os.clock() + 3
				for _ = 1, 3 do strikeWin(true) end
				flashFrame(Main, 30, 0.3, 0.3)
				sfx("boom", 0.2, 1.8)
			end
		end
	end
end)
task.spawn(function()
	while gui.Parent do
		task.wait(0.35 + math.random() * 0.45)
		if Float.Visible and EFFECTS_ON then strikeFloat() end
	end
end)
task.spawn(function()
	while gui.Parent do
		task.wait(2.2)
		if Float.Visible and EFFECTS_ON then shock(FI, 32, 32, 130, 0.9, 9) end
	end
end)

-- คีย์ลัด RightShift เปิด/ปิด GUI
UIS.InputBegan:Connect(function(i, gp)
	if gp or not Float.Visible then return end
	if i.KeyCode == Enum.KeyCode.RightShift then
		if opened then closeWin() else openWin() end
	end
end)

local function runLoading()

-- ===================== หน้าโหลด: สร้างฉาก =====================
local L = {}
L.root = new("CanvasGroup", {Name = "Loading", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(4, 4, 4), BorderSizePixel = 0, ZIndex = 100}, gui)
L.bg = new("ImageLabel", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.1, 1.1), BackgroundTransparency = 1, Image = BG_ID, ImageTransparency = 0.5, ScaleType = Enum.ScaleType.Crop, ZIndex = 101}, L.root)
new("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = 102}, L.root)

-- ขอบมืด (vignette)
local function vig(pos, size, rot)
	local f = new("Frame", {Position = pos, Size = size, BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 102}, L.root)
	new("UIGradient", {Rotation = rot, Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})}, f)
end
vig(UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.3), 90)
vig(UDim2.fromScale(0, 0.7), UDim2.fromScale(1, 0.3), 270)
vig(UDim2.fromScale(0, 0), UDim2.fromScale(0.25, 1), 0)
vig(UDim2.fromScale(0.75, 0), UDim2.fromScale(0.25, 1), 180)

-- แสงสแกน + ฝุ่นแสง
L.scan = new("Frame", {Size = UDim2.new(1, 0, 0, 90), BackgroundColor3 = WHITE, BackgroundTransparency = 0.88, BorderSizePixel = 0, ZIndex = 103}, L.root)
new("UIGradient", {Rotation = 90, Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.5, 0),
	NumberSequenceKeypoint.new(1, 1),
})}, L.scan)
L.dust = {}
for i = 1, 34 do
	local sz = math.random(1, 3)
	local f = new("Frame", {Size = UDim2.fromOffset(sz, sz), BackgroundColor3 = WHITE, BackgroundTransparency = 0.3 + math.random() * 0.5, BorderSizePixel = 0, ZIndex = 103}, L.root)
	L.dust[i] = {f = f, x = math.random(), y = math.random(), sp = 0.04 + math.random() * 0.1, ph = math.random() * 6.28}
end

-- กรอบมุม HUD + ข้อความมุมจอ
local function bracket(ax, ay)
	local h = new("Frame", {AnchorPoint = Vector2.new(ax, ay), Position = UDim2.new(ax, ax == 0 and 16 or -16, ay, ay == 0 and 16 or -16), Size = UDim2.fromOffset(28, 28), BackgroundTransparency = 1, ZIndex = 104}, L.root)
	for _, sz in ipairs({UDim2.new(1, 0, 0, 2), UDim2.new(0, 2, 1, 0)}) do
		new("Frame", {AnchorPoint = Vector2.new(ax, ay), Position = UDim2.fromScale(ax, ay), Size = sz, BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 104}, h)
	end
end
bracket(0, 0)
bracket(1, 0)
bracket(0, 1)
bracket(1, 1)
new("TextLabel", {Position = UDim2.fromOffset(52, 18), Size = UDim2.fromOffset(260, 14), BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, Font = HUD_FONT, TextSize = 12, TextColor3 = Color3.fromRGB(200, 200, 200), Text = "NEXORA // BOOT SEQUENCE", ZIndex = 104}, L.root)
new("TextLabel", {AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -52, 1, -18), Size = UDim2.fromOffset(120, 14), BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Right, Font = HUD_FONT, TextSize = 12, TextColor3 = Color3.fromRGB(200, 200, 200), Text = "GUINO1", ZIndex = 104}, L.root)

-- เวที (กลางจอ)
L.stage = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(320, 400), BackgroundTransparency = 1, ZIndex = 104}, L.root)
new("UIScale", {Scale = math.clamp(vp.Y / 430, 0.5, 1.5)}, L.stage)
L.CX, L.CY = 160, 170

-- วงแหวนหมุน
local function ring(size, th, speed)
	local f = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(L.CX, L.CY), Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, ZIndex = 104}, L.stage)
	corner(f, size)
	glow(f, th, speed)
	return f
end
ring(260, 2, 60)
ring(292, 1.5, -95)

-- โลโก้ + กรอบแสง + ภาพซ้อนกลิตช์
local LR = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(L.CX, L.CY), Size = UDim2.fromOffset(100, 100), BackgroundTransparency = 1, ZIndex = 105}, L.stage)
corner(LR, 26)
glow(LR, 3, 150)
L.ghosts = {}
for i = 1, 2 do
	local g = new("ImageLabel", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(L.CX, L.CY), Size = UDim2.fromOffset(84, 84), BackgroundTransparency = 1, Image = LOGO_ID, ImageTransparency = 1, ZIndex = 105}, L.stage)
	corner(g, 18)
	L.ghosts[i] = g
end
L.logo = new("ImageLabel", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(L.CX, L.CY), Size = UDim2.fromOffset(84, 84), BackgroundColor3 = Color3.fromRGB(12, 12, 12), Image = LOGO_ID, ZIndex = 106}, L.stage)
corner(L.logo, 18)
L.logoScale = new("UIScale", {Scale = 1}, L.logo)

-- ตัวการ์ตูนนินจา (ประกอบจาก Frame ในแคนวาส เพื่อทำภาพเงาตามหลังได้)
L.runner = new("CanvasGroup", {AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(100, 74), BackgroundTransparency = 1, ZIndex = 108}, L.stage)
do
	local R = L.runner
	local SUIT = Color3.fromRGB(178, 178, 178)
	local SUIT2 = Color3.fromRGB(135, 135, 135)
	local HEAD = Color3.fromRGB(238, 238, 238)
	local VISOR = Color3.fromRGB(8, 8, 8)

	local function box(x, y, w, h, c, r, z)
		local f = new("Frame", {Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = c, BorderSizePixel = 0, ZIndex = z}, R)
		corner(f, r)
		return f
	end
	-- แขน/ขา 2 ท่อน หมุนที่ข้อต่อ (holder กลาง)
	local function limb(px, py, w, l1, l2, c, z, foot)
		local h1 = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(px, py), Size = UDim2.fromOffset(w, l1 * 2), BackgroundTransparency = 1, ZIndex = z}, R)
		corner(new("Frame", {Position = UDim2.fromOffset(0, l1), Size = UDim2.fromOffset(w, l1), BackgroundColor3 = c, BorderSizePixel = 0, ZIndex = z}, h1), 2)
		local h2 = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(w / 2, l1 * 2), Size = UDim2.fromOffset(w, l2 * 2), BackgroundTransparency = 1, ZIndex = z}, h1)
		corner(new("Frame", {Position = UDim2.fromOffset(0, l2), Size = UDim2.fromOffset(w, l2), BackgroundColor3 = c, BorderSizePixel = 0, ZIndex = z}, h2), 2)
		corner(new("Frame", {Position = UDim2.fromOffset(0, l2 * 2 - 4), Size = UDim2.fromOffset(w + (foot and 4 or 0), 4), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = z}, h2), 2)
		return h1, h2
	end

	-- ผ้าพันคอ 5 ท่อน (ต่อกันเป็นโซ่ ยื่นไปทางหลัง)
	local scarf = {}
	local parentS = R
	for i = 1, 5 do
		local hh = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = (i == 1) and UDim2.fromOffset(44, 16) or UDim2.fromOffset(0, 2), Size = UDim2.fromOffset(16, 4), BackgroundTransparency = 1, ZIndex = 2}, parentS)
		corner(new("Frame", {Size = UDim2.fromOffset(8, 4), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 2}, hh), 2)
		scarf[i] = hh
		parentS = hh
	end

	local legB1, legB2 = limb(48, 40, 5, 8, 8, SUIT2, 1, true)
	local armB1, armB2 = limb(50, 27, 4, 6, 6, SUIT2, 1, false)
	box(45, 24, 10, 16, SUIT, 4, 3)
	box(49, 26, 2, 11, WHITE, 1, 4)
	box(42, 8, 16, 16, HEAD, 8, 4)
	local visor = box(48, 13, 10, 5, VISOR, 2, 5)
	stroke(visor, WHITE, 0.5, 1.5)
	box(52, 15, 2, 2, WHITE, 1, 6)
	box(55, 15, 2, 2, WHITE, 1, 6)
	local legF1, legF2 = limb(52, 40, 5, 8, 8, SUIT, 6, true)
	local armF1, armF2 = limb(50, 27, 4, 6, 6, SUIT, 6, false)

	L.rp = {legB1 = legB1, legB2 = legB2, armB1 = armB1, armB2 = armB2, legF1 = legF1, legF2 = legF2, armF1 = armF1, armF2 = armF2, scarf = scarf}
end

-- ชื่อ + % + แถบโหลด + สถานะ
L.title = new("TextLabel", {Position = UDim2.fromOffset(0, -4), Size = UDim2.fromOffset(320, 26), BackgroundTransparency = 1, Font = TITLE_FONT, TextSize = 18, TextColor3 = WHITE, Text = "", ZIndex = 106}, L.stage)
new("UIGradient", {Color = ColorSequence.new(WHITE, Color3.fromRGB(150, 150, 150)), Rotation = 90}, L.title)
new("UIStroke", {Color = WHITE, Thickness = 2, Transparency = 0.8}, L.title)
L.pct = new("TextLabel", {Position = UDim2.fromOffset(0, 328), Size = UDim2.fromOffset(320, 30), BackgroundTransparency = 1, Font = TITLE_FONT, TextSize = 22, TextColor3 = WHITE, Text = "0%", ZIndex = 106}, L.stage)
new("UIGradient", {Color = ColorSequence.new(WHITE, Color3.fromRGB(150, 150, 150)), Rotation = 90}, L.pct)
local Bar = new("Frame", {Position = UDim2.fromOffset(60, 364), Size = UDim2.fromOffset(200, 8), BackgroundColor3 = Color3.fromRGB(40, 40, 40), BorderSizePixel = 0, ZIndex = 106}, L.stage)
corner(Bar, 4)
stroke(Bar, WHITE, 0.6, 1)
L.fill = new("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 107}, Bar)
corner(L.fill, 4)
L.shim = new("Frame", {Size = UDim2.new(0, 36, 1, 0), Position = UDim2.fromScale(-0.2, 0), BackgroundColor3 = Color3.fromRGB(150, 150, 150), BackgroundTransparency = 0.3, BorderSizePixel = 0, ZIndex = 108}, L.fill)
L.status = new("TextLabel", {Position = UDim2.fromOffset(0, 378), Size = UDim2.fromOffset(320, 16), BackgroundTransparency = 1, Font = HUD_FONT, TextSize = 13, TextColor3 = Color3.fromRGB(190, 190, 190), Text = "", ZIndex = 106}, L.stage)

-- ===================== หน้าโหลด: ลูปแอนิเมชัน + เสียงเปิดตัว + ฉากจบ =====================
local lstart = os.clock()
local assetsDone = false
task.spawn(function()
	pcall(function() ContentProvider:PreloadAsync({L.bg, L.logo}) end)
	assetsDone = true
end)

-- เสียงเปิดตัว: หวือ + บูมทุ้ม + โน้ตไล่ขึ้น
sfx("whoosh", 0.6, 0.7)
sfx("boom", 0.4, 0.7)
sfxSeq("note", {0.8, 1.0, 1.2, 1.6}, 0.12, 0.4)

local CX, CY = L.CX, L.CY
local HF = 58 -- ระยะเท้าจากกลางโลโก้ (ปรับให้วิ่งชิดกรอบ)
local nextGhost, nextSpark, nextCrackle, nextShock, nextGlitch, nextBig, nextTip = 0, 0, 0, 0, 1.2, 2.2, 0
local glitchUntil, shakeUntil = 0, 0
local lastN, lastDecile = 0, 0
local finished = false

local function finish()
	L.status.Text = T[lang].s4
	flashFrame(L.root, 120, 1, 0.7)
	shock(L.stage, CX, CY, 520, 0.8, 110)
	task.delay(0.12, function() shock(L.stage, CX, CY, 420, 0.8, 110) end)
	for i = 1, 10 do
		local ang = (i / 10) * math.pi * 2 + math.random() * 0.3
		bolt(L.stage, CX + math.cos(ang) * 55, CY + math.sin(ang) * 55, ang, math.random(80, 140), 3, 110)
	end
	burst(L.stage, CX, CY, 28, 150, 110)
	sfx("whoosh", 0.6, 1.0)
	sfx("boom", 0.5, 1.2)
	sfxSeq("note", {1.0, 1.25, 1.5, 2.0, 2.5}, 0.07, 0.45)
	L.logoScale.Scale = 1.25
	tw(L.logoScale, 0.4, {Scale = 1}, Enum.EasingStyle.Back)
	task.wait(0.45)
	local fade = tw(L.root, 0.5, {GroupTransparency = 1})
	Float.Visible = true
	FS.Scale = 0
	tw(FS, 0.5, {Scale = 1}, Enum.EasingStyle.Back)
	task.delay(0.15, openWin)
	fade.Completed:Connect(function() L.root:Destroy() end)
end

local stopLoop
stopLoop = onFrame(function(_, dt)
	if not L.root.Parent then stopLoop() return end
	local e = os.clock() - lstart

	-- พื้นหลังซูมช้า, สแกน, ฝุ่นแสง
	local z = 1.08 + 0.04 * math.sin(e * 0.6)
	L.bg.Size = UDim2.fromScale(z, z)
	L.scan.Position = UDim2.new(0, 0, ((e * 0.35) % 1.3) - 0.15, 0)
	for _, p in ipairs(L.dust) do
		p.y = p.y - p.sp * dt
		if p.y < -0.02 then
			p.y = 1.02
			p.x = math.random()
		end
		p.f.Position = UDim2.fromScale(p.x + math.sin(e + p.ph) * 0.01, p.y)
	end

	-- โลโก้หายใจ + กลิตช์
	L.logoScale.Scale = 1 + 0.03 * math.sin(e * 5)
	if e >= nextGlitch then
		glitchUntil = e + 0.14
		nextGlitch = e + 1.0 + math.random() * 1.2
		sfx("tick", 0.3, 2.8)
	end
	if e < glitchUntil then
		L.ghosts[1].Position = UDim2.fromOffset(CX + 4, CY)
		L.ghosts[2].Position = UDim2.fromOffset(CX - 4, CY + 1)
		L.ghosts[1].ImageTransparency = 0.45
		L.ghosts[2].ImageTransparency = 0.45
		L.logo.Position = UDim2.fromOffset(CX + math.random(-2, 2), CY + math.random(-1, 1))
	else
		L.ghosts[1].ImageTransparency = 1
		L.ghosts[2].ImageTransparency = 1
		L.logo.Position = UDim2.fromOffset(CX, CY)
	end

	-- นินจาวิ่งรอบกรอบโลโก้ (เท้าชี้เข้าหาโลโก้ เอนตัวไปข้างหน้า)
	local a = e * 2.6
	local c, sn = math.abs(math.cos(a)), math.abs(math.sin(a))
	local r = HF / (c ^ 4 + sn ^ 4) ^ 0.25 + 24 + 3 * math.abs(math.sin(e * 16))
	local rx, ry = CX + r * math.cos(a), CY + r * math.sin(a)
	L.runner.Position = UDim2.fromOffset(rx, ry)
	L.runner.Rotation = math.deg(a) + 100

	-- แกว่งแขนขา ผ้าพันคอพลิ้ว
	local ph = e * 15
	local P = L.rp
	P.legF1.Rotation = -math.sin(ph) * 52
	P.legF2.Rotation = math.max(0, 28 + 36 * math.sin(ph + 1.3))
	P.legB1.Rotation = math.sin(ph) * 52
	P.legB2.Rotation = math.max(0, 28 + 36 * math.sin(ph + 1.3 + math.pi))
	P.armF1.Rotation = math.sin(ph) * 45
	P.armF2.Rotation = -(35 + 20 * math.sin(ph))
	P.armB1.Rotation = -math.sin(ph) * 45
	P.armB2.Rotation = -(35 - 20 * math.sin(ph))
	for i, s in ipairs(P.scarf) do s.Rotation = math.sin(e * 14 - i * 0.9) * 16 - 4 end

	-- ภาพเงาตามหลัง
	if e >= nextGhost then
		nextGhost = e + 0.07
		local g = L.runner:Clone()
		g.ZIndex = 107
		g.GroupTransparency = 0.55
		g.Parent = L.stage
		tw(g, 0.3, {GroupTransparency = 1})
		task.delay(0.33, function() g:Destroy() end)
	end

	-- ประกายใต้เท้า
	if e >= nextSpark then
		nextSpark = e + 0.07
		local px, py = rx - math.cos(a) * 19, ry - math.sin(a) * 19
		spark(L.stage, px, py, a - math.pi / 2 + (math.random() - 0.5) * 1.2, 14 + math.random() * 14, math.random(2, 3), 107)
	end

	-- สายฟ้าแลบจากโลโก้
	if e >= nextCrackle then
		nextCrackle = e + 0.12 + math.random() * 0.18
		local ang = math.random() * math.pi * 2
		bolt(L.stage, CX + math.cos(ang) * 48, CY + math.sin(ang) * 48, ang, math.random(40, 85), 2, 107)
	end

	-- คลื่นกระแทกจากโลโก้
	if e >= nextShock then
		nextShock = e + 1.1
		shock(L.stage, CX, CY, 320, 1.0, 104)
	end

	-- ฟ้าผ่าลงจากบนจอ + จอสั่น + แฟลช + เสียงตูม
	if e >= nextBig then
		nextBig = e + 1.8 + math.random() * 1.5
		local sw = L.root.AbsoluteSize.X
		bolt(L.root, math.random(0, math.max(1, math.floor(sw))), 0, math.pi / 2 + (math.random() - 0.5) * 0.5, math.random(160, 260), 3, 110)
		flashFrame(L.root, 109, 0.25, 0.3)
		shakeUntil = e + 0.14
		sfx("boom", 0.35, 0.9)
	end
	if e < shakeUntil then
		L.stage.Position = UDim2.new(0.5, math.random(-3, 3), 0.5, math.random(-3, 3))
	else
		L.stage.Position = UDim2.fromScale(0.5, 0.5)
	end

	-- ชื่อพิมพ์ทีละตัว (มีเสียงติ๊ก) + กระพริบ
	local title = HUB_TITLE
	local n = math.min(#title, math.floor(e / 0.1))
	if n > lastN then
		lastN = n
		sfx("tick", 0.25, 2.2 + n * 0.05)
	end
	L.title.Text = title:sub(1, n)
	L.title.TextTransparency = (math.random() < 0.02) and 0.6 or 0

	-- ความคืบหน้า
	local p = math.min(e / MIN_LOAD, 1)
	if not assetsDone and e < 9 then p = math.min(p, 0.95) end
	L.fill.Size = UDim2.new(p, 0, 1, 0)
	L.shim.Position = UDim2.new(((e * 0.9) % 1.4) - 0.2, 0, 0, 0)
	L.pct.Text = math.floor(p * 100) .. "%"
	local key = p < 0.25 and "s1" or p < 0.55 and "s2" or p < 0.9 and "s3" or "s4"
	L.status.Text = T[lang][key] .. string.rep(".", math.floor(e * 3) % 4)

	-- เสียงติ๊งทุก 10%
	local dec = math.floor(p * 10)
	if dec > lastDecile then
		lastDecile = dec
		sfx("note", 0.3, 1.0 + p)
	end

	-- ประกายที่ปลายแถบ
	if p > 0.02 and e >= nextTip then
		nextTip = e + 0.09
		spark(L.stage, 60 + 200 * p, 368, -math.pi / 2 + (math.random() - 0.5) * 1.5, 12 + math.random() * 10, 2, 107)
	end

	if p >= 1 and not finished then
		finished = true
		stopLoop()
		task.defer(finish)
	end
end)

end
if not guard("loading", runLoading) then
	Float.Visible = true
	openWin()
end

-- ===================== หมวดหน้าหลัก =====================
local function buildHome()
	local P = Pages.home
	local MarketplaceService = game:GetService("MarketplaceService")
	local CW = 384 -- ความกว้างการ์ด
	local FONT = Enum.Font.GothamBold
	local GN = 28 -- จำนวนจุดบนกราฟ

	local function gradText(lbl)
		new("UIGradient", {Color = ColorSequence.new(WHITE, Color3.fromRGB(150, 150, 150)), Rotation = 90}, lbl)
	end
	-- หัวข้อการ์ด: แท่งสี accent + ชื่อ
	local function heading(card, th, en)
		local bar = new("Frame", {Position = UDim2.fromOffset(12, 9), Size = UDim2.fromOffset(3, 12), BackgroundColor3 = ACCENT, BorderSizePixel = 0, ZIndex = 6}, card)
		corner(bar, 2)
		onAccent(function(c) bar.BackgroundColor3 = c end)
		tr(mkLabel(card, 20, 8, 250, 14, "", 10, WHITE, TITLE_FONT), th, en)
	end
	-- มุมกรอบสไตล์ HUD
	local function brackets(card)
		for _, c in ipairs({{0, 0}, {1, 0}, {0, 1}, {1, 1}}) do
			local ax, ay = c[1], c[2]
			local h = new("Frame", {AnchorPoint = Vector2.new(ax, ay), Position = UDim2.new(ax, ax == 0 and 3 or -3, ay, ay == 0 and 3 or -3), Size = UDim2.fromOffset(9, 9), BackgroundTransparency = 1, ZIndex = 7}, card)
			for _, sz in ipairs({UDim2.new(1, 0, 0, 1), UDim2.new(0, 1, 1, 0)}) do
				local ln = new("Frame", {AnchorPoint = Vector2.new(ax, ay), Position = UDim2.fromScale(ax, ay), Size = sz, BackgroundColor3 = ACCENT, BackgroundTransparency = 0.3, BorderSizePixel = 0, ZIndex = 7}, h)
				onAccent(function(col) ln.BackgroundColor3 = col end)
			end
		end
	end
	-- ช่องข้อมูลเล็ก (ป้ายเล็ก + ค่า)
	local function chip(parent, x, y, w, h, th, en, vs)
		local c = new("Frame", {Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = Color3.fromRGB(8, 8, 8), BackgroundTransparency = 0.2, BorderSizePixel = 0, ZIndex = 6}, parent)
		corner(c, 8)
		stroke(c, Color3.fromRGB(120, 120, 120), 0.65, 1)
		tr(mkLabel(c, 7, 2, w - 14, 11, "", 9, GRAY, HUD_FONT), th, en)
		local v = mkLabel(c, 7, 12, w - 14, h - 13, "-", vs or 12, WHITE, FONT)
		return v, c
	end
	local function tapCopy(parent, text, th, en)
		local b = new("TextButton", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 9}, parent)
		b.MouseButton1Click:Connect(function()
			sfx("click", nil, 1.5)
			copyToast(text, th, en)
		end)
	end
	-- ปุ่มสั้นในการ์ด
	local function qbtn(parent, x, y, w, h, th, en, cb)
		local b = new("TextButton", {Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = Color3.fromRGB(32, 32, 32), BackgroundTransparency = 0.15, Font = FONT, TextSize = 11, TextColor3 = WHITE, AutoButtonColor = false, ZIndex = 6}, parent)
		corner(b, 8)
		stroke(b, Color3.fromRGB(110, 110, 110), 0.4, 1)
		fxFlat(b, Color3.fromRGB(58, 58, 58))
		tr(b, th, en)
		b.MouseButton1Click:Connect(function()
			sfx("click", nil, 1.6)
			cb()
		end)
		return b
	end

	-- ===== 1) ตัวละคร =====
	local c1 = mkCard(P, 96, 1)
	brackets(c1)
	local ringF = new("Frame", {Position = UDim2.fromOffset(8, 12), Size = UDim2.fromOffset(72, 72), BackgroundTransparency = 1, ZIndex = 5}, c1)
	corner(ringF, 20)
	glow(ringF, 2, 110)
	local pic = new("ImageLabel", {Position = UDim2.fromOffset(13, 17), Size = UDim2.fromOffset(62, 62), BackgroundColor3 = Color3.fromRGB(30, 30, 30), Image = "rbxthumb://type=AvatarHeadShot&id=" .. LocalPlayer.UserId .. "&w=150&h=150", ZIndex = 6}, c1)
	corner(pic, 16)
	local nm = mkLabel(c1, 90, 12, 230, 22, LocalPlayer.DisplayName, 17, WHITE, Enum.Font.GothamBlack)
	gradText(nm)
	mkLabel(c1, 90, 34, 230, 14, "@" .. LocalPlayer.Name, 12, GRAY, HUD_FONT)
	local idV, idC = chip(c1, 90, 56, 92, 30, "ไอดี • แตะคัดลอก", "ID • TAP COPY", 11)
	idV.Text = tostring(LocalPlayer.UserId)
	tapCopy(idC, tostring(LocalPlayer.UserId), "คัดลอก ID แล้ว", "ID copied")
	local ageV = chip(c1, 188, 56, 86, 30, "อายุบัญชี", "ACCOUNT AGE", 11)
	ageV.Text = LocalPlayer.AccountAge .. " d"
	local clockV = chip(c1, 280, 56, 92, 30, "เวลาเครื่อง", "LOCAL TIME", 11)
	local live = new("Frame", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 14), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = ACCENT, BorderSizePixel = 0, ZIndex = 7}, c1)
	corner(live, 4)
	onAccent(function(c) live.BackgroundColor3 = c end)
	tr(mkLabel(c1, 250, 11, 110, 14, "", 10, GRAY, HUD_FONT, Enum.TextXAlignment.Right), "ออนไลน์", "ONLINE")

	-- ===== เลือด (แถบแบ่งช่อง) =====
	local hc = mkCard(P, 62, 2)
	brackets(hc)
	heading(hc, "// เลือด", "// HEALTH")
	local hBig = mkLabel(hc, 0, 7, CW - 12, 20, "- / -", 15, WHITE, TITLE_FONT, Enum.TextXAlignment.Right)
	gradText(hBig)
	local SEG = 24
	local segW = (CW - 24 - 2 * (SEG - 1)) / SEG
	local segs = {}
	for i = 1, SEG do
		local sgm = new("Frame", {Position = UDim2.fromOffset(12 + (i - 1) * (segW + 2), 34), Size = UDim2.fromOffset(segW, 16), BackgroundColor3 = ACCENT, BackgroundTransparency = 0.82, BorderSizePixel = 0, ZIndex = 6}, hc)
		corner(sgm, 3)
		segs[i] = sgm
	end
	onAccent(function(c)
		for _, sgm in ipairs(segs) do sgm.BackgroundColor3 = c end
	end)

	-- ===== 2) แมพ =====
	local c2 = mkCard(P, 108, 3)
	brackets(c2)
	local mapBg = new("ImageLabel", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ImageTransparency = 0.82, ScaleType = Enum.ScaleType.Crop, ZIndex = 4}, c2)
	corner(mapBg, 12)
	local mapImg = new("ImageLabel", {Position = UDim2.fromOffset(10, 14), Size = UDim2.fromOffset(80, 80), BackgroundColor3 = Color3.fromRGB(30, 30, 30), ZIndex = 6}, c2)
	corner(mapImg, 14)
	local mapStroke = stroke(mapImg, ACCENT, 0.2, 1.5)
	onAccent(function(c) mapStroke.Color = c end)
	task.spawn(function()
		local cands = {
			"rbxthumb://type=GameIcon&id=" .. game.PlaceId .. "&w=150&h=150",
			"rbxthumb://type=GameIcon&id=" .. game.GameId .. "&w=150&h=150",
			"rbxthumb://type=Asset&id=" .. game.PlaceId .. "&w=150&h=150",
		}
		for _, u in ipairs(cands) do
			mapImg.Image = u
			pcall(function() ContentProvider:PreloadAsync({mapImg}) end)
			if mapImg.IsLoaded then break end
		end
		mapBg.Image = mapImg.Image
	end)
	local mapName = mkLabel(c2, 100, 10, 270, 20, (game.Name ~= "" and game.Name) or "Place", 15, WHITE, Enum.Font.GothamBlack)
	gradText(mapName)
	task.spawn(function()
		local ok, info = pcall(function() return MarketplaceService:GetProductInfo(game.PlaceId) end)
		if ok and info and info.Name then mapName.Text = info.Name end
	end)
	local pV, pC = chip(c2, 100, 36, 132, 30, "ไอดีแมพ • Place ID", "PLACE ID", 11)
	pV.Text = tostring(game.PlaceId)
	tapCopy(pC, tostring(game.PlaceId), "คัดลอก Place ID แล้ว", "Place ID copied")
	local uV, uC = chip(c2, 238, 36, 132, 30, "Universe ID", "UNIVERSE ID", 11)
	uV.Text = tostring(game.GameId)
	tapCopy(uC, tostring(game.GameId), "คัดลอก Universe ID แล้ว", "Universe ID copied")
	local jV, jC = chip(c2, 100, 70, 132, 30, "Job ID", "JOB ID", 11)
	jV.Text = (game.JobId ~= "" and string.sub(game.JobId, 1, 14) .. "..") or "-"
	tapCopy(jC, game.JobId, "คัดลอก Job ID แล้ว", "Job ID copied")
	local plV = chip(c2, 238, 70, 132, 30, "ผู้เล่นในแมพ", "PLAYERS", 11)

	-- ===== 3) Discord (ใช้รูปไอคอนที่กำหนด) =====
	local dc = new("TextButton", {Size = UDim2.new(1, 0, 0, 58), BackgroundColor3 = Color3.fromRGB(32, 32, 32), BackgroundTransparency = 0.15, Text = "", AutoButtonColor = false, LayoutOrder = 4, ZIndex = 4}, P)
	corner(dc, 12)
	local dcStroke = stroke(dc, ACCENT, 0.5, 1)
	onAccent(function(c) dcStroke.Color = c end)
	fxFlat(dc, Color3.fromRGB(58, 58, 58))
	local dcIcon = new("ImageLabel", {Position = UDim2.fromOffset(10, 9), Size = UDim2.fromOffset(40, 40), BackgroundColor3 = Color3.fromRGB(20, 20, 20), Image = DISCORD_ICON, ScaleType = Enum.ScaleType.Fit, ZIndex = 6}, dc)
	corner(dcIcon, 10)
	local dcFallback = new("TextLabel", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = TITLE_FONT, TextSize = 14, TextColor3 = WHITE, Text = "DC", Visible = false, ZIndex = 7}, dcIcon)
	task.spawn(function()
		pcall(function() ContentProvider:PreloadAsync({dcIcon}) end)
		if not dcIcon.IsLoaded then
			local idNum = string.match(DISCORD_ICON, "%d+")
			if idNum then dcIcon.Image = "rbxthumb://type=Asset&id=" .. idNum .. "&w=150&h=150" end
			pcall(function() ContentProvider:PreloadAsync({dcIcon}) end)
		end
		if not dcIcon.IsLoaded then
			dcIcon.Image = ""
			dcFallback.Visible = true
		end
	end)
	mkLabel(dc, 60, 8, 200, 18, "Discord", 15, WHITE, Enum.Font.GothamBlack)
	tr(mkLabel(dc, 60, 26, 220, 13, "", 10, GRAY, HUD_FONT), "แตะเพื่อคัดลอกลิงก์เข้าร่วม", "TAP TO COPY THE INVITE LINK")
	mkLabel(dc, 60, 39, 220, 13, DISCORD_LINK, 10, WHITE, HUD_FONT)
	local pill = new("Frame", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(56, 26), BackgroundColor3 = ACCENT, BorderSizePixel = 0, ZIndex = 6}, dc)
	corner(pill, 13)
	local pillTxt = new("TextLabel", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = FONT, TextSize = 11, TextColor3 = onAccentText(ACCENT), Text = "COPY", ZIndex = 7}, pill)
	onAccent(function(c)
		pill.BackgroundColor3 = c
		pillTxt.TextColor3 = onAccentText(c)
	end)
	dc.MouseButton1Click:Connect(function()
		burst(dc, 300, 29, 8, 26, 10)
		sfx("click", nil, 1.7)
		copyToast(DISCORD_LINK, "คัดลอกลิงก์ Discord แล้ว", "Discord link copied")
	end)

	-- ===== 4) คำสั่งด่วน =====
	local qa = mkCard(P, 112, 5)
	brackets(qa)
	heading(qa, "// คำสั่งด่วน", "// QUICK ACTIONS")
	local bw3 = (CW - 20 - 12) / 3
	local function qpos(col, row) return 10 + col * (bw3 + 6), 30 + row * 38 end
	local function addQ(col, row, th, en, cb)
		local x, y = qpos(col, row)
		qbtn(qa, x, y, bw3, 32, th, en, cb)
	end
	addQ(0, 0, "คัดลอกชื่อ", "Copy name", function()
		copyToast(LocalPlayer.Name, "คัดลอกชื่อแล้ว", "Name copied")
	end)
	addQ(1, 0, "ลิงก์โปรไฟล์", "Profile link", function()
		copyToast("https://www.roblox.com/users/" .. LocalPlayer.UserId .. "/profile", "คัดลอกลิงก์โปรไฟล์แล้ว", "Profile link copied")
	end)
	addQ(2, 0, "ลิงก์เกม", "Game link", function()
		copyToast("https://www.roblox.com/games/" .. game.PlaceId, "คัดลอกลิงก์เกมแล้ว", "Game link copied")
	end)
	addQ(0, 1, "รีเซ็ตตัวละคร", "Reset char", function()
		local ch = LocalPlayer.Character
		local hum = ch and ch:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.Health = 0
			toast("รีเซ็ตตัวละครแล้ว", "Character reset")
		else
			toast("ไม่พบตัวละคร", "Character not found")
		end
	end)
	addQ(1, 1, "สุ่มย้ายเซิร์ฟ", "Server hop", function() SRV.hop() end)
	addQ(2, 1, "เข้าเกมใหม่", "Rejoin", function() SRV.rejoin() end)

	-- ===== 5) ประสิทธิภาพ: กราฟเส้นสด =====
	local sc = mkCard(P, 226, 6)
	brackets(sc)
	heading(sc, "// ประสิทธิภาพ", "// PERFORMANCE")

	local function makeLine(parent, x, y, w, h)
		local area = new("Frame", {Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 6}, parent)
		for i = 1, 3 do
			new("Frame", {Position = UDim2.fromOffset(0, math.floor(h * i / 4)), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0.9, BorderSizePixel = 0, ZIndex = 6}, area)
		end
		local bw = w / (GN - 1)
		local cols, lines = {}, {}
		local colored = {}
		for i = 1, GN do
			local c = new("Frame", {AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset((i - 1) * bw, h), Size = UDim2.fromOffset(bw + 1, 1), BackgroundColor3 = ACCENT, BorderSizePixel = 0, Visible = false, ZIndex = 6}, area)
			new("UIGradient", {Rotation = 90, Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.72),
				NumberSequenceKeypoint.new(1, 1),
			})}, c)
			cols[i] = c
			colored[#colored + 1] = c
		end
		for i = 1, GN - 1 do
			local ln = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(2, 2), BackgroundColor3 = ACCENT, BorderSizePixel = 0, Visible = false, ZIndex = 7}, area)
			lines[i] = ln
			colored[#colored + 1] = ln
		end
		local dot = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 8}, area)
		corner(dot, 3)
		local dotStroke = stroke(dot, ACCENT, 0.3, 2)
		onAccent(function(c)
			for _, f in ipairs(colored) do f.BackgroundColor3 = c end
			dotStroke.Color = c
		end)
		return {cols = cols, lines = lines, dot = dot, w = w, h = h}
	end
	local function drawLine(g, hist, mx)
		local w, h = g.w, g.h
		local off = GN - #hist
		local bw = w / (GN - 1)
		local pts = {}
		for i = 1, GN do
			local v = hist[i - off]
			if v then
				pts[i] = Vector2.new((i - 1) * bw, h - 3 - math.clamp(v / mx, 0, 1) * (h - 8))
			end
		end
		for i = 1, GN do
			local p = pts[i]
			local col = g.cols[i]
			if p then
				col.Visible = true
				col.Position = UDim2.fromOffset(p.X, h)
				col.Size = UDim2.fromOffset(bw + 1, h - p.Y)
			else
				col.Visible = false
			end
		end
		for i = 1, GN - 1 do
			local a, b = pts[i], pts[i + 1]
			local ln = g.lines[i]
			if a and b then
				local d = b - a
				ln.Visible = true
				ln.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
				ln.Size = UDim2.fromOffset(d.Magnitude + 1, 2)
				ln.Rotation = math.deg(math.atan2(d.Y, d.X))
			else
				ln.Visible = false
			end
		end
		local last = pts[GN]
		if last then g.dot.Position = UDim2.fromOffset(last.X, last.Y) end
	end
	local function panel(x, title)
		local pw = 177
		local pf = new("Frame", {Position = UDim2.fromOffset(x, 28), Size = UDim2.fromOffset(pw, 120), BackgroundColor3 = Color3.fromRGB(8, 8, 8), BackgroundTransparency = 0.2, BorderSizePixel = 0, ZIndex = 5}, sc)
		corner(pf, 10)
		stroke(pf, Color3.fromRGB(120, 120, 120), 0.65, 1)
		mkLabel(pf, 8, 6, 70, 12, title, 10, GRAY, TITLE_FONT)
		local state = mkLabel(pf, 0, 6, pw - 8, 12, "-", 9, WHITE, HUD_FONT, Enum.TextXAlignment.Right)
		local big = mkLabel(pf, 8, 18, 120, 28, "-", 22, WHITE, TITLE_FONT)
		gradText(big)
		local info = mkLabel(pf, 8, 46, pw - 16, 12, "", 9, GRAY, HUD_FONT)
		return {big = big, state = state, info = info, g = makeLine(pf, 6, 62, pw - 12, 52)}
	end
	local pFps = panel(10, "FPS")
	local pPing = panel(197, "PING")

	local V = {}
	local cw3 = (CW - 20 - 12) / 3
	local function chipAt(col, row, th, en, vs)
		return chip(sc, 10 + col * (cw3 + 6), 156 + row * 36, cw3, 30, th, en, vs)
	end
	V.mem = chipAt(0, 0, "หน่วยความจำ", "MEMORY")
	V.players = chipAt(1, 0, "ผู้เล่น", "PLAYERS")
	V.time = chipAt(2, 0, "เวลาที่อยู่", "SESSION")
	V.speed = chipAt(0, 1, "ความเร็ววิ่ง", "WALKSPEED")
	V.jump = chipAt(1, 1, "แรงกระโดด", "JUMP")
	V.pos = chipAt(2, 1, "ตำแหน่ง", "POSITION", 10)

	local fpsHist, pingHist = {}, {}
	local function push(h, v)
		h[#h + 1] = v
		if #h > GN then table.remove(h, 1) end
	end
	local function stat(h)
		local sum, mn, mx = 0, math.huge, 0
		for _, v in ipairs(h) do
			sum = sum + v
			if v < mn then mn = v end
			if v > mx then mx = v end
		end
		return sum / math.max(#h, 1), (mn == math.huge) and 0 or mn, mx
	end
	local function updPanel(pn, hist, floorMax, bigText, stTh, stEn)
		local avg, mn, mx = stat(hist)
		drawLine(pn.g, hist, math.max(floorMax, mx * 1.1))
		pn.big.Text = bigText
		pn.state.Text = (lang == "TH") and stTh or stEn
		pn.info.Text = string.format("MIN %d   AVG %d   MAX %d", math.floor(mn + 0.5), math.floor(avg + 0.5), math.floor(mx + 0.5))
	end

	-- ===== 6) รายชื่อผู้เล่นในเซิร์ฟ =====
	local pl = new("Frame", {Size = UDim2.new(1, 0, 0, 40), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Color3.fromRGB(14, 14, 14), BackgroundTransparency = 0.25, BorderSizePixel = 0, LayoutOrder = 7, ZIndex = 4}, P)
	corner(pl, 12)
	stroke(pl, Color3.fromRGB(120, 120, 120), 0.6, 1)
	new("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, pl)
	new("UIPadding", {PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8)}, pl)
	local plHead = new("TextLabel", {Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, Font = TITLE_FONT, TextSize = 10, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 0, ZIndex = 5}, pl)
	local plHeadE = tr(plHead, "// ผู้เล่นในเซิร์ฟ", "// PLAYERS IN SERVER")
	local plRows = {}
	local function refreshPlayers()
		for _, r in ipairs(plRows) do r:Destroy() end
		plRows = {}
		local list = Players:GetPlayers()
		plHeadE.th = "// ผู้เล่นในเซิร์ฟ (" .. #list .. ")"
		plHeadE.en = "// PLAYERS IN SERVER (" .. #list .. ")"
		applyOne(plHeadE)
		for i = 1, math.min(#list, 12) do
			local p = list[i]
			local r = new("Frame", {Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = Color3.fromRGB(8, 8, 8), BackgroundTransparency = 0.2, BorderSizePixel = 0, LayoutOrder = i, ZIndex = 5}, pl)
			corner(r, 8)
			local hs = new("ImageLabel", {Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(22, 22), BackgroundColor3 = Color3.fromRGB(30, 30, 30), Image = "rbxthumb://type=AvatarHeadShot&id=" .. p.UserId .. "&w=48&h=48", ZIndex = 6}, r)
			corner(hs, 11)
			mkLabel(r, 32, 2, 200, 14, p.DisplayName .. ((p == LocalPlayer) and "  (YOU)" or ""), 11)
			mkLabel(r, 32, 15, 200, 12, "@" .. p.Name, 9, GRAY, HUD_FONT)
			local cb = new("TextButton", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(62, 20), BackgroundColor3 = Color3.fromRGB(32, 32, 32), BackgroundTransparency = 0.15, Font = FONT, TextSize = 10, TextColor3 = WHITE, AutoButtonColor = false, ZIndex = 6}, r)
			corner(cb, 6)
			stroke(cb, Color3.fromRGB(110, 110, 110), 0.4, 1)
			fxFlat(cb, Color3.fromRGB(58, 58, 58))
			tr(cb, "คัดลอก ID", "COPY ID")
			cb.MouseButton1Click:Connect(function()
				sfx("click", nil, 1.6)
				copyToast(tostring(p.UserId), "คัดลอก ID ผู้เล่นแล้ว", "Player ID copied")
			end)
			plRows[#plRows + 1] = r
		end
	end
	refreshPlayers()
	local pendingRefresh = false
	local function queueRefresh()
		if pendingRefresh then return end
		pendingRefresh = true
		task.delay(0.5, function()
			pendingRefresh = false
			if gui.Parent then refreshPlayers() end
		end)
	end
	Players.PlayerAdded:Connect(queueRefresh)
	Players.PlayerRemoving:Connect(queueRefresh)

	-- ===== อัปเดตสด =====
	onFrame(function(t)
		if opened and currentTab == "home" then
			live.BackgroundTransparency = (math.sin(t * 4) + 1) / 2 * 0.8
		end
	end)
	onSample(function(s, t)
		if currentTab ~= "home" then return end
		clockV.Text = os.date("%H:%M:%S")
		local ch = LocalPlayer.Character
		local hum = ch and ch:FindFirstChildOfClass("Humanoid")
		local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
		if hum then
			local mx = math.max(hum.MaxHealth, 1)
			local ratio = math.clamp(hum.Health / mx, 0, 1)
			local lit = math.floor(ratio * SEG + 0.5)
			local blink = ratio < 0.3 and math.floor(t * 4) % 2 == 0
			for i = 1, SEG do
				segs[i].BackgroundTransparency = (i <= lit) and (blink and 0.6 or 0) or 0.82
			end
			hBig.Text = math.floor(hum.Health + 0.5) .. " / " .. math.floor(mx + 0.5)
			V.speed.Text = tostring(math.floor(hum.WalkSpeed * 10 + 0.5) / 10)
			local jp = hum.UseJumpPower and hum.JumpPower or hum.JumpHeight
			V.jump.Text = tostring(math.floor(jp * 10 + 0.5) / 10)
		end
		if hrp then
			local p = hrp.Position
			V.pos.Text = string.format("%d, %d, %d", math.floor(p.X), math.floor(p.Y), math.floor(p.Z))
		end

		push(fpsHist, s.fps)
		push(pingHist, s.ping)
		local fWord = (s.fps >= 55 and {"ลื่นไหล", "SMOOTH"}) or (s.fps >= 30 and {"พอใช้", "OK"}) or {"กระตุก", "LOW"}
		local pWord = (s.ping <= 80 and {"ดีมาก", "GOOD"}) or (s.ping <= 160 and {"พอใช้", "OK"}) or {"สูง", "HIGH"}
		updPanel(pFps, fpsHist, 60, tostring(math.floor(s.fps + 0.5)), fWord[1], fWord[2])
		updPanel(pPing, pingHist, 100, math.floor(s.ping) .. " ms", pWord[1], pWord[2])

		V.mem.Text = math.floor(s.mem) .. " MB"
		V.players.Text = #Players:GetPlayers() .. "/" .. Players.MaxPlayers
		plV.Text = #Players:GetPlayers() .. " / " .. Players.MaxPlayers
		local sec = math.floor(t)
		V.time.Text = string.format("%02d:%02d:%02d", sec // 3600, (sec % 3600) // 60, sec % 60)
	end)
end

guard("home", buildHome)

-- ===================== หมวดตั้งค่า =====================
local function buildSettings()
	local P = Pages.settings
	local TeleportService = game:GetService("TeleportService")
	local Lighting = game:GetService("Lighting")
	local FONT = Enum.Font.GothamBold
	local CW = 384
	local MAXP = 1 -- ถือว่า "ว่าง" เมื่อมีผู้เล่นไม่เกินกี่คน
	local order = 0
	local function nextOrder()
		order = order + 1
		return order
	end
	local function pct(v) return math.floor(v * 100 + 0.5) .. "%" end

	local function section(th, en)
		local h = new("Frame", {Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, LayoutOrder = nextOrder(), ZIndex = 5}, P)
		local bar = new("Frame", {Position = UDim2.fromOffset(2, 4), Size = UDim2.fromOffset(3, 12), BackgroundColor3 = ACCENT, BorderSizePixel = 0, ZIndex = 5}, h)
		corner(bar, 2)
		onAccent(function(c) bar.BackgroundColor3 = c end)
		tr(mkLabel(h, 12, 3, 300, 14, "", 11, WHITE, TITLE_FONT), th, en)
	end
	local function row(h) return mkCard(P, h, nextOrder()) end

	-- สวิตช์เปิด/ปิด
	local function toggle(th, en, init, cb)
		local r = row(38)
		local lb = new("TextLabel", {Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -80, 1, 0), BackgroundTransparency = 1, Font = FONT, TextSize = 13, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5}, r)
		tr(lb, th, en)
		local track = new("TextButton", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(42, 22), BackgroundColor3 = Color3.fromRGB(50, 50, 50), Text = "", AutoButtonColor = false, ZIndex = 5}, r)
		corner(track, 11)
		stroke(track, Color3.fromRGB(120, 120, 120), 0.4, 1)
		local knob = new("Frame", {AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = Color3.fromRGB(170, 170, 170), BorderSizePixel = 0, ZIndex = 6}, track)
		corner(knob, 8)
		local state = init
		local function render(anim)
			local d = anim and 0.15 or 0
			tw(track, d, {BackgroundColor3 = state and ACCENT or Color3.fromRGB(50, 50, 50)})
			tw(knob, d, {Position = state and UDim2.new(1, -19, 0.5, 0) or UDim2.new(0, 3, 0.5, 0), BackgroundColor3 = state and onAccentText(ACCENT) or Color3.fromRGB(170, 170, 170)})
		end
		render(false)
		onAccent(function() render(false) end)
		track.MouseButton1Click:Connect(function()
			state = not state
			render(true)
			sfx("click", nil, 1.5)
			cb(state)
		end)
	end

	-- สไลเดอร์
	local function slider(th, en, minV, maxV, init, fmt, cb)
		local r = row(48)
		tr(mkLabel(r, 12, 5, 260, 16, "", 13), th, en)
		local val = mkLabel(r, 0, 5, 372, 16, fmt(init), 12, GRAY, HUD_FONT, Enum.TextXAlignment.Right)
		local track = new("TextButton", {Position = UDim2.new(0, 12, 0, 31), Size = UDim2.new(1, -24, 0, 6), BackgroundColor3 = Color3.fromRGB(50, 50, 50), Text = "", AutoButtonColor = false, ZIndex = 5}, r)
		corner(track, 3)
		local fill = new("Frame", {Size = UDim2.fromScale(math.clamp((init - minV) / (maxV - minV), 0, 1), 1), BackgroundColor3 = ACCENT, BorderSizePixel = 0, ZIndex = 6}, track)
		corner(fill, 3)
		onAccent(function(c) fill.BackgroundColor3 = c end)
		local knob = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 7}, fill)
		corner(knob, 7)
		local function setFrac(f)
			f = math.clamp(f, 0, 1)
			fill.Size = UDim2.fromScale(f, 1)
			local v = minV + (maxV - minV) * f
			val.Text = fmt(v)
			cb(v)
		end
		local function fromInput(pos)
			setFrac((pos.X - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X))
		end
		local dragging = false
		track.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				fromInput(i.Position)
				i.Changed:Connect(function()
					if i.UserInputState == Enum.UserInputState.End then dragging = false end
				end)
			end
		end)
		UIS.InputChanged:Connect(function(i)
			if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
				fromInput(i.Position)
			end
		end)
	end

	-- แถวปุ่ม (หลายปุ่มเรียงกัน)
	local function buttons(items)
		local r = row(36)
		local n = #items
		local gap = 6
		local w = (CW - 16 - gap * (n - 1)) / n
		for i, it in ipairs(items) do
			local b = new("TextButton", {Position = UDim2.fromOffset(8 + (i - 1) * (w + gap), 5), Size = UDim2.fromOffset(w, 26), BackgroundColor3 = Color3.fromRGB(32, 32, 32), BackgroundTransparency = 0.15, Font = FONT, TextSize = 11, TextColor3 = WHITE, AutoButtonColor = false, ZIndex = 5}, r)
			corner(b, 8)
			stroke(b, Color3.fromRGB(110, 110, 110), 0.4, 1)
			fxFlat(b, Color3.fromRGB(58, 58, 58))
			tr(b, it[1], it[2])
			b.MouseButton1Click:Connect(function()
				sfx("click", nil, 1.6)
				it[3](b)
			end)
		end
		return r
	end

	-- ช่องกรอกข้อความ
	local function inputRow(th, en, init, placeholder, cb)
		local r = row(58)
		tr(mkLabel(r, 12, 5, 360, 16, "", 13), th, en)
		local tb = new("TextBox", {Position = UDim2.fromOffset(10, 26), Size = UDim2.new(1, -20, 0, 26), BackgroundColor3 = Color3.fromRGB(8, 8, 8), BackgroundTransparency = 0.2, Font = HUD_FONT, TextSize = 12, TextColor3 = WHITE, PlaceholderText = placeholder, PlaceholderColor3 = Color3.fromRGB(120, 120, 120), Text = init, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5}, r)
		corner(tb, 8)
		stroke(tb, Color3.fromRGB(110, 110, 110), 0.4, 1)
		new("UIPadding", {PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8)}, tb)
		tb.FocusLost:Connect(function() cb(tb.Text) end)
	end

	-- ===== เซิร์ฟเวอร์ =====
	section("// เซิร์ฟเวอร์", "// SERVER")
	buttons({
		{"หาเซิร์ฟ 0-1 คน", "Find 0-1 player", function() SRV.search() end},
		{"สุ่มย้ายเซิร์ฟ", "Server hop", function() SRV.hop() end},
		{"เข้าเกมใหม่", "Rejoin", function() SRV.rejoin() end},
	})
	local statusRow = row(28)
	local statusLbl = mkLabel(statusRow, 12, 0, 360, 28, "", 11, GRAY, HUD_FONT)
	statusLbl.TextYAlignment = Enum.TextYAlignment.Center
	local statusE = tr(statusLbl, "พร้อมค้นหาเซิร์ฟเวอร์", "Ready to search")
	local function setStatus(th, en)
		statusE.th, statusE.en = th, en
		applyOne(statusE)
	end
	local results = new("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = nextOrder(), ZIndex = 4}, P)
	new("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, results)
	buttons({
		{"คัดลอก Job ID", "Copy Job ID", function()
			copyToast(game.JobId, "คัดลอก Job ID แล้ว", "Job ID copied")
		end},
		{"คัดลอกโค้ดเข้าเซิร์ฟ", "Copy join script", function()
			local s = string.format('game:GetService("TeleportService"):TeleportToPlaceInstance(%d, "%s", game.Players.LocalPlayer)', game.PlaceId, game.JobId)
			copyToast(s, "คัดลอกโค้ดแล้ว", "Script copied")
		end},
	})

	local function httpGet(url)
		local ok, res = pcall(function() return game:HttpGet(url) end)
		if ok and type(res) == "string" and #res > 0 then return res end
		local req = (syn and syn.request) or request or http_request or (http and http.request)
		if req then
			local ok2, r = pcall(req, {Url = url, Method = "GET"})
			if ok2 and type(r) == "table" then
				local body = r.Body or r.body
				if type(body) == "string" and #body > 0 then return body end
			end
		end
		local ok3, res3 = pcall(function() return HttpService:GetAsync(url) end)
		if ok3 and type(res3) == "string" then return res3 end
		return nil
	end
	local function fetchServers(maxPages)
		local all = {}
		local cursor = ""
		for _ = 1, maxPages do
			local url = "https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&excludeFullGames=true&limit=100"
			if cursor ~= "" then url = url .. "&cursor=" .. cursor end
			local body = httpGet(url)
			if not body then break end
			local ok, data = pcall(function() return HttpService:JSONDecode(body) end)
			if not ok or type(data) ~= "table" or type(data.data) ~= "table" then break end
			for _, s in ipairs(data.data) do all[#all + 1] = s end
			if not data.nextPageCursor then break end
			cursor = data.nextPageCursor
		end
		return all
	end
	local function joinServer(id)
		toast("กำลังย้ายเซิร์ฟเวอร์...", "Teleporting...")
		local ok = pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, id, LocalPlayer) end)
		if not ok then toast("ย้ายเซิร์ฟไม่สำเร็จ", "Teleport failed") end
	end
	local function clearResults()
		for _, c in ipairs(results:GetChildren()) do
			if c:IsA("Frame") then c:Destroy() end
		end
	end
	local function addResult(s, i)
		local r = mkCard(results, 32, i)
		local txt = string.format("%d/%d PLAYERS  •  PING %s  •  FPS %s", s.playing or 0, s.maxPlayers or 0, s.ping and (s.ping .. " ms") or "-", s.fps and tostring(math.floor(s.fps)) or "-")
		local l = mkLabel(r, 12, 0, 270, 32, txt, 11, WHITE, HUD_FONT)
		l.TextYAlignment = Enum.TextYAlignment.Center
		local jb = new("TextButton", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(66, 22), BackgroundColor3 = ACCENT, Font = FONT, TextSize = 12, TextColor3 = onAccentText(ACCENT), AutoButtonColor = false, ZIndex = 6}, r)
		corner(jb, 8)
		onAccent(function(c)
			jb.BackgroundColor3 = c
			jb.TextColor3 = onAccentText(c)
		end)
		tr(jb, "เข้าร่วม", "Join")
		jb.MouseButton1Click:Connect(function()
			sfx("click", nil, 1.6)
			joinServer(s.id)
		end)
	end

	local busy = false
	SRV.search = function()
		if busy then return end
		busy = true
		clearResults()
		setStatus("กำลังค้นหาเซิร์ฟเวอร์...", "Searching servers...")
		task.spawn(function()
			local list = fetchServers(3)
			local low = {}
			for _, s in ipairs(list) do
				if s.id ~= game.JobId and (s.playing or 0) <= MAXP then low[#low + 1] = s end
			end
			local near = false
			if #low == 0 then
				near = true
				for _, s in ipairs(list) do
					if s.id ~= game.JobId then low[#low + 1] = s end
				end
			end
			table.sort(low, function(a, b) return (a.playing or 0) < (b.playing or 0) end)
			if #list == 0 then
				setStatus("ดึงข้อมูลไม่ได้ (เน็ตหรือโดนจำกัดความถี่) ลองใหม่อีกครั้ง", "Could not fetch servers (network or rate limit). Try again")
			elseif #low == 0 then
				setStatus("ไม่พบเซิร์ฟเวอร์อื่น", "No other servers found")
			else
				for i = 1, math.min(#low, 8) do addResult(low[i], i) end
				if near then
					setStatus("ไม่มีเซิร์ฟ 0-1 คน แสดงเซิร์ฟที่คนน้อยที่สุดแทน", "No 0-1 player servers. Showing the emptiest ones")
				else
					setStatus("พบ " .. #low .. " เซิร์ฟที่มี 0-1 คน", "Found " .. #low .. " servers with 0-1 players")
				end
			end
			busy = false
		end)
	end
	SRV.hop = function()
		if busy then return end
		busy = true
		setStatus("กำลังหาเซิร์ฟเวอร์ให้ย้าย...", "Looking for a server...")
		task.spawn(function()
			local list = fetchServers(2)
			local pool = {}
			for _, s in ipairs(list) do
				if s.id ~= game.JobId and (s.playing or 0) < (s.maxPlayers or 0) then pool[#pool + 1] = s end
			end
			busy = false
			if #pool == 0 then
				setStatus("ไม่พบเซิร์ฟเวอร์ให้ย้าย", "No server to hop to")
				toast("ไม่พบเซิร์ฟเวอร์ให้ย้าย", "No server to hop to")
				return
			end
			joinServer(pool[math.random(1, #pool)].id)
		end)
	end
	SRV.rejoin = function()
		toast("กำลังเข้าเกมใหม่...", "Rejoining...")
		pcall(function() TeleportService:Teleport(game.PlaceId, LocalPlayer) end)
	end

	-- ===== รูปลักษณ์ =====
	section("// รูปลักษณ์", "// APPEARANCE")
	do
		local r = row(60)
		tr(mkLabel(r, 12, 5, 300, 16, "", 13), "ธีมสี", "Theme color")
		local rings = {}
		for i, th in ipairs(THEMES) do
			local b = new("TextButton", {Position = UDim2.fromOffset(12 + (i - 1) * 42, 26), Size = UDim2.fromOffset(30, 30), BackgroundColor3 = th[3], Text = "", AutoButtonColor = false, ZIndex = 5}, r)
			corner(b, 15)
			rings[i] = stroke(b, WHITE, (i == themeIdx) and 0 or 1, 2)
			b.MouseButton1Click:Connect(function()
				setAccent(i)
				for j, st in ipairs(rings) do st.Transparency = (j == i) and 0 or 1 end
				sfx("click", nil, 1.6)
				saveSettings()
			end)
		end
	end
	slider("ความมืดพื้นหลัง", "Background dim", 0, 0.8, BG_DIM, pct, function(v)
		BG_DIM = v
		Dim.BackgroundTransparency = 1 - v
		saveSettings()
	end)
	slider("ขนาด GUI", "GUI size", 0.7, 1.4, userScale, pct, function(v)
		userScale = v
		if opened then scale.Scale = target() end
		saveSettings()
	end)
	slider("ความโปร่งใสหน้าต่าง", "Window opacity", 0.5, 1, uiOpacity, pct, function(v)
		uiOpacity = v
		if opened then Main.GroupTransparency = 1 - v end
		saveSettings()
	end)

	-- ===== เสียงและเอฟเฟค =====
	section("// เสียงและเอฟเฟค", "// SOUND & EFFECTS")
	toggle("เสียง", "Sound", SOUND_ON, function(v)
		SOUND_ON = v
		saveSettings()
	end)
	slider("ระดับเสียง", "Volume", 0, 1, MASTER_VOL, pct, function(v)
		MASTER_VOL = v
		saveSettings()
	end)
	toggle("เอฟเฟค (สายฟ้า/ประกาย)", "Effects (lightning/sparks)", EFFECTS_ON, function(v)
		EFFECTS_ON = v
		saveSettings()
	end)

	-- ===== เครื่องมือในเกม =====
	section("// เครื่องมือในเกม", "// GAME TOOLS")
	local camNow = workspace.CurrentCamera
	slider("มุมมองกล้อง (FOV)", "Camera FOV", 50, 120, camNow and camNow.FieldOfView or 70, function(v) return math.floor(v + 0.5) .. " deg" end, function(v)
		pcall(function() workspace.CurrentCamera.FieldOfView = v end)
	end)

	local afkConn
	toggle("กันโดนเตะเมื่อ AFK", "Anti-AFK", false, function(v)
		if v then
			afkConn = LocalPlayer.Idled:Connect(function()
				pcall(function()
					local VU = game:GetService("VirtualUser")
					VU:CaptureController()
					VU:ClickButton2(Vector2.new())
				end)
			end)
		elseif afkConn then
			afkConn:Disconnect()
			afkConn = nil
		end
	end)

	local rejoinConn
	toggle("เข้าเกมใหม่อัตโนมัติเมื่อหลุด", "Auto rejoin on disconnect", false, function(v)
		if v then
			task.spawn(function()
				pcall(function()
					local CoreGui = game:GetService("CoreGui")
					local overlay = CoreGui:WaitForChild("RobloxPromptGui", 5):WaitForChild("promptOverlay", 5)
					rejoinConn = overlay.ChildAdded:Connect(function(c)
						if c.Name == "ErrorPrompt" then
							task.wait(1.5)
							pcall(function() TeleportService:Teleport(game.PlaceId, LocalPlayer) end)
						end
					end)
				end)
			end)
		elseif rejoinConn then
			rejoinConn:Disconnect()
			rejoinConn = nil
		end
	end)

	local saved
	toggle("โหมดประหยัด FPS", "FPS saver", false, function(v)
		pcall(function()
			if v then
				saved = {shadows = Lighting.GlobalShadows, quality = settings().Rendering.QualityLevel}
				Lighting.GlobalShadows = false
				settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
			elseif saved then
				Lighting.GlobalShadows = saved.shadows
				settings().Rendering.QualityLevel = saved.quality
			end
		end)
	end)

	local caps = {30, 60, 120, 999}
	local capI = 0
	buttons({
		{"จำกัด FPS", "FPS cap", function(b)
			if not setfpscap then
				toast("เครื่องนี้ไม่รองรับจำกัด FPS", "FPS cap not supported")
				return
			end
			capI = capI % #caps + 1
			setfpscap(caps[capI])
			b.Text = "FPS: " .. (caps[capI] >= 999 and "MAX" or tostring(caps[capI]))
		end},
		{"รีเซ็ตตำแหน่ง GUI", "Reset GUI position", function()
			Win.Position = UDim2.fromScale(0.5, 0.5)
			Float.Position = UDim2.new(0, 16, 0.5, -32)
			toast("รีเซ็ตตำแหน่งแล้ว", "Position reset")
		end},
	})

	-- ===== ระบบ =====
	section("// ระบบ", "// SYSTEM")
	toggle("บันทึกการตั้งค่าอัตโนมัติ", "Auto-save settings", AUTOSAVE, function(v)
		AUTOSAVE = v
		saveSettings(true)
	end)
	buttons({
		{"💾 บันทึกฟังก์ชันที่เปิดอยู่", "💾 Save enabled functions", function()
			local t, n = {}, 0
			for key, e in pairs(TogReg) do
				if e.get() then t[key] = true n = n + 1 end
			end
			SAVED_TOGGLES = t
			saveSettings(true)
			toast("บันทึกแล้ว " .. n .. " ฟังก์ชัน", "Saved " .. n .. " functions")
		end},
	})
	toggle("เปิดฟังก์ชันที่บันทึกไว้อัตโนมัติหลังรันสคริปต์", "Auto-enable saved functions after running", AUTO_TOGGLES, function(v)
		AUTO_TOGGLES = v
		saveSettings(true)
	end)
	local function debugInfo()
		local ex = "?"
		pcall(function()
			if identifyexecutor then ex = identifyexecutor() end
		end)
		return string.format("%s | exec=%s | place=%d | job=%s | players=%d | fps=%d | ping=%d | view=%dx%d | lang=%s", VERSION, tostring(ex), game.PlaceId, game.JobId, #Players:GetPlayers(), math.floor(S.fps), math.floor(S.ping), math.floor(vp.X), math.floor(vp.Y), lang)
	end
	buttons({
		{"คัดลอกข้อมูลดีบัก", "Copy debug info", function()
			copyToast(debugInfo(), "คัดลอกข้อมูลดีบักแล้ว", "Debug info copied")
		end},
		{"ล้างค่าที่บันทึก", "Clear saved settings", function()
			pcall(function()
				if isfile and delfile and isfile(SAVE_FILE) then delfile(SAVE_FILE) end
			end)
			toast("ล้างค่าที่บันทึกแล้ว (มีผลตอนรันใหม่)", "Saved settings cleared (applies next run)")
		end},
	})

	-- ===== รันสคริปต์อัตโนมัติหลังเข้าเกมใหม่ =====
	toggle("รันสคริปต์อัตโนมัติหลังเข้าเกมใหม่", "Auto-run script after rejoin", AUTORUN_ON, function(v)
		AUTORUN_ON = v
		saveSettings()
		if v then
			if queueAutorun() then
				toast("ตั้งคิวรันอัตโนมัติแล้ว", "Auto-run queued")
			else
				toast("ตัวรันนี้ไม่รองรับ queue_on_teleport", "Executor lacks queue_on_teleport")
			end
		end
	end)
	inputRow("ลิงก์สคริปต์ (เว้นว่าง = ใช้ไฟล์ GUINO1.lua)", "Script URL (empty = use GUINO1.lua)", AUTORUN_URL, "https://...", function(txt)
		local u = (txt or ""):gsub("^%s+", ""):gsub("%s+$", "")
		AUTORUN_URL = u
		saveSettings()
		toast("บันทึกลิงก์สคริปต์แล้ว", "Script URL saved")
	end)
	buttons({
		{"ทดสอบตั้งคิวรัน", "Test queue", function()
			if queueAutorun() then
				toast("ตั้งคิวแล้ว จะรันตอนย้ายเซิร์ฟครั้งถัดไป", "Queued for the next teleport")
			else
				toast("ตัวรันนี้ไม่รองรับ queue_on_teleport", "Executor lacks queue_on_teleport")
			end
		end},
		{"ติดตั้ง autoexec", "Install autoexec", function()
			local ok = pcall(function()
				if makefolder and isfolder and not isfolder("autoexec") then makefolder("autoexec") end
				writefile("autoexec/GUINO1_loader.lua", autorunCode())
			end)
			toast(ok and "เขียนไฟล์ autoexec แล้ว" or "เขียนไฟล์ autoexec ไม่ได้", ok and "autoexec file written" or "Could not write autoexec file")
		end},
	})

	local hint = row(46)
	local hl = mkLabel(hint, 12, 4, 360, 38, "", 11, GRAY, HUD_FONT)
	hl.TextWrapped = true
	hl.TextYAlignment = Enum.TextYAlignment.Center
	tr(hl, "คีย์ลัด: กด RightShift เพื่อเปิด/ปิด GUI  •  " .. VERSION, "Hotkey: press RightShift to toggle the GUI  •  " .. VERSION)
end

guard("settings", buildSettings)
local function __games()

-- ===================== หมวดเกม: ESP / ฟลิ้ง / วาร์ป / ฆาตกร / นายอำเภอ / ฟาร์ม / อีเวนท์ / เพลง / ของตกแต่ง =====================
-- ชื่อวัตถุที่ใช้ตรวจบทบาท/หาเหรียญ/หาปืนที่ตก (ชื่อที่พบบ่อยในแมพ MM2 ยังไม่ยืนยันกับเวอร์ชันล่าสุด)
-- ถ้าเกมเปลี่ยนชื่อ แก้ตรงนี้ที่เดียว
local CFG = {
	KNIFE_TOOL = "Knife",          -- Tool ของฆาตกร (อยู่ใน Character หรือ Backpack)
	GUN_TOOL = "Gun",              -- Tool ของนายอำเภอ
	GUNDROP = "GunDrop",           -- ปืนที่ตกบนพื้นเมื่อนายอำเภอตาย
	COIN = "Coin_Server",          -- ชื่อชิ้นส่วนเหรียญ
	COIN_CONTAINER = "CoinContainer", -- โฟลเดอร์เหรียญในแมพ (อยู่ใต้โมเดลแมพใน workspace)
}
local fti = firetouchinterest -- อาจเป็น nil ถ้าตัวรันไม่รองรับ

local cleanups = {}
local function onCleanup(fn) cleanups[#cleanups + 1] = fn end
gui.Destroying:Connect(function()
	for _, fn in ipairs(cleanups) do pcall(fn) end
end)

-- ---------- ตัวช่วยร่วม ----------
local ROLE_COLOR = {
	murder = Color3.fromRGB(255, 50, 50),
	sheriff = Color3.fromRGB(50, 120, 255),
	innocent = Color3.fromRGB(50, 220, 90),
}
local ROLE_NAME = {
	murder = {"ฆาตกร", "Murderer"},
	sheriff = {"นายอำเภอ", "Sheriff"},
	innocent = {"คนธรรมดา", "Innocent"},
}
local function roleName(r) return ROLE_NAME[r][(lang == "TH") and 1 or 2] end
local function rgbTag(c)
	return string.format("rgb(%d,%d,%d)", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end
local function esc(s)
	return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function hasTool(plr, name)
	local ch = plr.Character
	if ch and ch:FindFirstChild(name) then return true end
	local bp = plr:FindFirstChildOfClass("Backpack")
	return bp ~= nil and bp:FindFirstChild(name) ~= nil
end
-- บทบาทดูจากไอเทมที่ถืออยู่: มีมีด = ฆาตกร, มีปืน = นายอำเภอ, ไม่มี = คนธรรมดา
-- บทบาทจากข้อมูลของเกมเอง (RemoteFunction GetPlayerData / RemoteEvent PlayerDataChanged ใน ReplicatedStorage)
-- รู้ตั้งแต่เริ่มรอบ ไม่ต้องรอให้ใครหยิบมีด/ปืนขึ้นมา ชื่อรีโมทและรูปแบบข้อมูลยังไม่ได้ยืนยันกับเกมจริง
-- อ่านไม่ได้ก็ใช้วิธีเดิม (ดูจากไอเทม) แทนอัตโนมัติ
local function isAlive(plr)
	local ch = plr.Character
	local h = ch and ch:FindFirstChildOfClass("Humanoid")
	return h ~= nil and h.Health > 0
end
local RoleData = {} -- ชื่อผู้เล่น -> "murder" / "sheriff" / "innocent"
local ROLE_MAP = {murderer = "murder", murder = "murder", sheriff = "sheriff", hero = "sheriff", innocent = "innocent"}
local function ingestRoles(t, full)
	if type(t) ~= "table" then return end
	if full then
		-- ข้อมูลเต็มจากเกม: คนที่ไม่อยู่ในข้อมูลแล้ว = ล้างบทบาทเก่าทิ้ง (แก้บทบาทรอบก่อนค้าง)
		for name in pairs(RoleData) do
			if t[name] == nil then RoleData[name] = nil end
		end
	end
	for name, d in pairs(t) do
		if type(name) == "string" and type(d) == "table" and type(d.Role) == "string" then
			-- ฟิลด์ Dead/Killed ชื่อยังไม่ได้ยืนยันกับเกมจริง (เป็นแค่ตัวช่วยเสริม ตัวตัดสินหลักคือเลือด Humanoid ใน roleOf)
			if d.Dead == true or d.Killed == true then
				RoleData[name] = nil
			else
				RoleData[name] = ROLE_MAP[string.lower(d.Role)] -- Role อื่น (ล็อบบี้ ฯลฯ) = nil แล้วใช้ไอเทมแทน
			end
		end
	end
end
-- มีแมพที่กำลังเล่นอยู่ไหม (cache 0.5 วิ)
local __roundT, __roundV = 0, false
local function roundActive()
	local now = os.clock()
	if now - __roundT > 0.5 then
		__roundT = now
		__roundV = false
		for _, c in ipairs(workspace:GetChildren()) do
			if c:FindFirstChild(CFG.COIN_CONTAINER) then __roundV = true break end
		end
	end
	return __roundV
end
local function roleOf(plr)
	-- ตายแล้ว/ไม่มีตัวละคร = คนธรรมดา (ไม่เอาบทบาทเก่า ไม่เอามีด/ปืนที่ค้างใน Backpack)
	if not isAlive(plr) then return "innocent" end
	local hk, hg = hasTool(plr, CFG.KNIFE_TOOL), hasTool(plr, CFG.GUN_TOOL)
	-- ไอเทมที่ถืออยู่จริงเชื่อถือได้กว่าข้อมูลที่แคชไว้
	if hk then return "murder" end
	if hg then return "sheriff" end
	-- ข้อมูลบทบาทจากเกม (มีตั้งแต่ช่วงสุ่ม/นับถอยหลังก่อนเริ่ม ก่อนที่ใครจะได้มีด/ปืน)
	-- ข้อมูลเก่าค้างถูกล้างตอนรับข้อมูลเต็มจากเกมแล้ว (ดู ingestRoles)
	return RoleData[plr.Name] or "innocent"
end
do
	local RS = game:GetService("ReplicatedStorage")
	local evConn
	task.spawn(function()
		local getter, changed
		local RESET_EVERY = 5 -- วินาที: ล้างบทบาทที่จำไว้ทั้งหมดแล้วอ่านใหม่จากเกม
		local lastReset = os.clock()
		while gui.Parent do
			local rem = RS:FindFirstChild("Remotes")
			local gp = rem and rem:FindFirstChild("Gameplay")
			if not (getter and getter.Parent) then
				-- ข้อมูลผู้เล่นในรอบ (บทบาท) อยู่ที่ Remotes.Gameplay.GetCurrentPlayerData ส่วน Extras.GetPlayerData เป็นข้อมูลโปรไฟล์ ไม่ใช่บทบาท
				local g = (gp and gp:FindFirstChild("GetCurrentPlayerData")) or RS:FindFirstChild("GetCurrentPlayerData", true)
				getter = (g and g:IsA("RemoteFunction")) and g or nil
			end
			if not changed then
				local c = (gp and gp:FindFirstChild("PlayerDataChanged")) or nil
				if c and c:IsA("RemoteEvent") then
					changed = c
					evConn = c.OnClientEvent:Connect(function(t) pcall(ingestRoles, t) end)
				end
			end
			if getter then
				local ok, res = pcall(function() return getter:InvokeServer() end)
				-- ล้าง+ใส่ใหม่ในจังหวะเดียว (ไม่มี yield คั่น) ไม่ให้บทบาทกระพริบเป็นคนธรรมดา
				if os.clock() - lastReset >= RESET_EVERY then
					lastReset = os.clock()
					table.clear(RoleData)
				end
				if ok then pcall(ingestRoles, res, true) end
			elseif os.clock() - lastReset >= RESET_EVERY then
				lastReset = os.clock()
				table.clear(RoleData)
			end
			-- คนตายแล้วไม่เก็บบทบาท (ข้อมูลจากเกมอาจยังมี Role ของคนตายค้าง)
			for _, pl in ipairs(Players:GetPlayers()) do
				if RoleData[pl.Name] and not isAlive(pl) then RoleData[pl.Name] = nil end
			end
			task.wait(0.6)
		end
	end)
	local spawnConns = {}
	spawnConns[#spawnConns + 1] = Players.PlayerRemoving:Connect(function(pl) RoleData[pl.Name] = nil end)
	onCleanup(function()
		if evConn then evConn:Disconnect() end
		for _, c in ipairs(spawnConns) do pcall(function() c:Disconnect() end) end
	end)
end
-- ตรวจชื่อชิ้นส่วนว่าเป็นขา/เท้า: side = "left" / "right" / nil (ทั้งสองข้าง)
-- รองรับ LeftUpperLeg, RightFoot, "Left Leg", LeftLeg ฯลฯ
local function isLegName(name, side)
	local n = string.lower(name)
	if not (n:find("leg", 1, true) or n:find("foot", 1, true)) then return false end
	if side == "right" then return n:find("right", 1, true) ~= nil end
	if side == "left" then return n:find("left", 1, true) ~= nil end
	return true
end
local Shared = {flinging = false, shape = 1, onThrow = nil, onShoot = nil} -- flinging: ฟลิ้งกำลังทำงาน (ปิดเดินทะลุชั่วคราว) / shape: รูปแบบอาร์กิวเมนต์ปา-ยิง / onThrow, onShoot: ตัวต่อเอฟเฟคภาพ (หมวดเอฟเฟคมาผูกให้)
local function myParts()
	local ch = LocalPlayer.Character
	return ch, ch and ch:FindFirstChildOfClass("Humanoid"), ch and ch:FindFirstChild("HumanoidRootPart")
end
local function playerRoot(p)
	local ch = p.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	local root = ch and ch:FindFirstChild("HumanoidRootPart")
	if hum and root and hum.Health > 0 then return root, hum end
	return nil
end
local function others()
	local t = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer then t[#t + 1] = p end
	end
	table.sort(t, function(a, b) return a.Name:lower() < b.Name:lower() end)
	return t
end
local function findRolePlayer(role)
	for _, p in ipairs(others()) do
		if playerRoot(p) and roleOf(p) == role then return p end
	end
	return nil
end
local function warpCF(cf)
	local _, hum, root = myParts()
	if not (hum and root) or hum.Health <= 0 then return false end
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = cf
	return true
end
local function findCoinContainer()
	for _, c in ipairs(workspace:GetChildren()) do
		local cc = c:FindFirstChild(CFG.COIN_CONTAINER)
		if cc then return cc end
	end
	return nil
end
local function instPos(o)
	if o:IsA("BasePart") then return o.Position end
	if o:IsA("Model") then return o:GetPivot().Position end
	return nil
end

-- ---------- ชุดสร้างแถวควบคุม (สวิตช์/สไลเดอร์/ปุ่ม/ช่องกรอก) ใช้กับทุกหมวดใหม่ ----------
local function makeKit(P)
	local FONT = Enum.Font.GothamBold
	local CW = 384
	local order = 0
	local function nextOrder()
		order = order + 1
		return order
	end
	local function row(h) return mkCard(P, h, nextOrder()) end
	local K = {}

	function K.section(th, en)
		local h = new("Frame", {Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, LayoutOrder = nextOrder(), ZIndex = 5}, P)
		local bar = new("Frame", {Position = UDim2.fromOffset(2, 4), Size = UDim2.fromOffset(3, 12), BackgroundColor3 = ACCENT, BorderSizePixel = 0, ZIndex = 5}, h)
		corner(bar, 2)
		onAccent(function(c) bar.BackgroundColor3 = c end)
		tr(mkLabel(h, 12, 3, 300, 14, "", 11, WHITE, TITLE_FONT), th, en)
	end

	-- แถวข้อความ (รองรับ RichText) คืนฟังก์ชันตั้งข้อความสองภาษา
	function K.status(th, en, h)
		local r = row(h or 34)
		local lb = mkLabel(r, 12, 0, CW - 24, h or 34, "", 11, GRAY, HUD_FONT)
		lb.TextYAlignment = Enum.TextYAlignment.Center
		lb.TextWrapped = true
		lb.RichText = true
		local e = tr(lb, th, en)
		return function(nth, nen)
			e.th, e.en = nth, nen
			applyOne(e)
		end
	end

	function K.toggle(th, en, init, cb)
		local r = row(38)
		local lb = new("TextLabel", {Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -80, 1, 0), BackgroundTransparency = 1, Font = FONT, TextSize = 13, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5}, r)
		tr(lb, th, en)
		local track = new("TextButton", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(42, 22), BackgroundColor3 = Color3.fromRGB(50, 50, 50), Text = "", AutoButtonColor = false, ZIndex = 5}, r)
		corner(track, 11)
		stroke(track, Color3.fromRGB(120, 120, 120), 0.4, 1)
		local knob = new("Frame", {AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = Color3.fromRGB(170, 170, 170), BorderSizePixel = 0, ZIndex = 6}, track)
		corner(knob, 8)
		local state = init and true or false
		local function render(anim)
			local d = anim and 0.15 or 0
			tw(track, d, {BackgroundColor3 = state and ACCENT or Color3.fromRGB(50, 50, 50)})
			tw(knob, d, {Position = state and UDim2.new(1, -19, 0.5, 0) or UDim2.new(0, 3, 0.5, 0), BackgroundColor3 = state and onAccentText(ACCENT) or Color3.fromRGB(170, 170, 170)})
		end
		render(false)
		onAccent(function() render(false) end)
		track.MouseButton1Click:Connect(function()
			state = not state
			render(true)
			sfx("click", nil, 1.5)
			cb(state)
		end)
		local key, n = tostring(en), 1
		while TogReg[key] do
			n = n + 1
			key = tostring(en) .. "#" .. n
		end
		TogReg[key] = {
			get = function() return state end,
			apply = function(v)
				v = v and true or false
				if state ~= v then
					state = v
					render(true)
					pcall(cb, v)
				end
			end,
		}
		return {set = function(v) state = v and true or false render(true) end}
	end

	function K.slider(th, en, minV, maxV, init, fmt, cb)
		local r = row(48)
		tr(mkLabel(r, 12, 5, 260, 16, "", 13), th, en)
		local val = mkLabel(r, 0, 5, 372, 16, fmt(init), 12, GRAY, HUD_FONT, Enum.TextXAlignment.Right)
		local track = new("TextButton", {Position = UDim2.new(0, 12, 0, 31), Size = UDim2.new(1, -24, 0, 6), BackgroundColor3 = Color3.fromRGB(50, 50, 50), Text = "", AutoButtonColor = false, ZIndex = 5}, r)
		corner(track, 3)
		local fill = new("Frame", {Size = UDim2.fromScale(math.clamp((init - minV) / (maxV - minV), 0, 1), 1), BackgroundColor3 = ACCENT, BorderSizePixel = 0, ZIndex = 6}, track)
		corner(fill, 3)
		onAccent(function(c) fill.BackgroundColor3 = c end)
		local knob = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 7}, fill)
		corner(knob, 7)
		local function setFrac(f)
			f = math.clamp(f, 0, 1)
			fill.Size = UDim2.fromScale(f, 1)
			local v = minV + (maxV - minV) * f
			val.Text = fmt(v)
			cb(v)
		end
		local function fromInput(pos)
			setFrac((pos.X - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X))
		end
		local dragging = false
		track.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				fromInput(i.Position)
				i.Changed:Connect(function()
					if i.UserInputState == Enum.UserInputState.End then dragging = false end
				end)
			end
		end)
		local conn = UIS.InputChanged:Connect(function(i)
			if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
				fromInput(i.Position)
			end
		end)
		onCleanup(function() conn:Disconnect() end)
		return r
	end

	function K.buttons(items)
		local r = row(36)
		local n = #items
		local gap = 6
		local w = (CW - 16 - gap * (n - 1)) / n
		for i, it in ipairs(items) do
			local b = new("TextButton", {Position = UDim2.fromOffset(8 + (i - 1) * (w + gap), 5), Size = UDim2.fromOffset(w, 26), BackgroundColor3 = Color3.fromRGB(32, 32, 32), BackgroundTransparency = 0.15, Font = FONT, TextSize = 11, TextColor3 = WHITE, AutoButtonColor = false, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5}, r)
			corner(b, 8)
			stroke(b, Color3.fromRGB(110, 110, 110), 0.4, 1)
			fxFlat(b, Color3.fromRGB(58, 58, 58))
			tr(b, it[1], it[2])
			b.MouseButton1Click:Connect(function()
				sfx("click", nil, 1.6)
				ripple(b, b.AbsoluteSize.X, b.AbsoluteSize.Y, 5)
				it[3](b)
			end)
		end
		return r
	end

	function K.input(th, en, init, placeholder, cb)
		local r = row(58)
		tr(mkLabel(r, 12, 5, 360, 16, "", 13), th, en)
		local tb = new("TextBox", {Position = UDim2.fromOffset(10, 26), Size = UDim2.new(1, -20, 0, 26), BackgroundColor3 = Color3.fromRGB(8, 8, 8), BackgroundTransparency = 0.2, Font = HUD_FONT, TextSize = 12, TextColor3 = WHITE, PlaceholderText = placeholder, PlaceholderColor3 = Color3.fromRGB(120, 120, 120), Text = init, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5}, r)
		corner(tb, 8)
		stroke(tb, Color3.fromRGB(110, 110, 110), 0.4, 1)
		new("UIPadding", {PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8)}, tb)
		tb.FocusLost:Connect(function() cb(tb.Text) end)
		return tb
	end

	-- ตัวเลือกผู้เล่น: < ชื่อ > + รีเฟรช (ชื่อมีสีตามบทบาท)
	function K.picker()
		local r = row(40)
		local sel = nil
		local lbl = mkLabel(r, 46, 0, 250, 40, "", 12, WHITE, FONT, Enum.TextXAlignment.Center)
		lbl.TextYAlignment = Enum.TextYAlignment.Center
		lbl.RichText = true
		local function render()
			local list = others()
			local found = false
			for _, p in ipairs(list) do
				if p == sel then found = true end
			end
			if not found then sel = list[1] end
			if sel then
				lbl.Text = string.format('<font color="%s">%s</font> <font color="rgb(150,150,150)">(@%s)</font>', rgbTag(ROLE_COLOR[roleOf(sel)]), esc(sel.DisplayName), esc(sel.Name))
			else
				lbl.Text = (lang == "TH") and "ไม่มีผู้เล่นอื่น" or "No other players"
			end
		end
		local function step(d)
			local list = others()
			if #list == 0 then sel = nil render() return end
			local idx = table.find(list, sel) or 0
			idx = ((idx - 1 + d) % #list) + 1
			sel = list[idx]
			render()
		end
		local function small(x, w, text, fn)
			local b = new("TextButton", {Position = UDim2.fromOffset(x, 6), Size = UDim2.fromOffset(w, 28), BackgroundColor3 = Color3.fromRGB(32, 32, 32), BackgroundTransparency = 0.15, Font = FONT, TextSize = 11, TextColor3 = WHITE, Text = text, AutoButtonColor = false, ZIndex = 5}, r)
			corner(b, 8)
			stroke(b, Color3.fromRGB(110, 110, 110), 0.4, 1)
			fxFlat(b, Color3.fromRGB(58, 58, 58))
			b.MouseButton1Click:Connect(function()
				sfx("click", nil, 1.6)
				fn()
			end)
		end
		small(8, 34, "<", function() step(-1) end)
		small(300, 34, ">", function() step(1) end)
		small(340, 36, "REF", function() render() end)
		onSample(render)
		render()
		return {get = function() return sel end}
	end

	-- กรอบว่างสำหรับใส่แถวเอง (สูงตามเนื้อหา)
	function K.container()
		local f = new("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = nextOrder(), ZIndex = 4}, P)
		new("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, f)
		return f
	end

	return K
end

-- ---------- ตัวเก็บของอัตโนมัติ (ใช้ร่วมกันระหว่างฟาร์มเหรียญกับอีเวนท์) ----------
-- findAll() คืนรายการ BasePart เป้าหมาย / getSpeed() คืนความเร็ว studs ต่อวินาที / interval = ระยะสแกนใหม่ (วินาที)
local function makeCollector(findAll, getSpeed, interval)
	local C = {on = false, token = 0, count = 0}
	local visited = setmetatable({}, {__mode = "k"})
	local cache, lastScan = {}, -100
	local function candidates()
		local t = os.clock()
		if t - lastScan > interval then
			lastScan = t
			cache = findAll() or {}
		end
		return cache
	end
	-- ชิ้นที่เพิ่งไปถึงจะถูกข้าม 8 วินาที กันวนค้างกับชิ้นที่เก็บไม่ได้
	local function pick(pos)
		local now = os.clock()
		local best, bd = nil, math.huge
		for _, part in ipairs(candidates()) do
			if part.Parent and (visited[part] == nil or now - visited[part] > 8) then
				local d = (part.Position - pos).Magnitude
				if d < bd then best, bd = part, d end
			end
		end
		return best
	end
	function C.seen() return #candidates() end
	function C.resetCount() C.count = 0 end
	function C.stop()
		C.on = false
		C.token = C.token + 1
	end
	function C.start()
		if C.on then return end
		C.on = true
		C.token = C.token + 1
		local my = C.token
		task.spawn(function()
			while C.on and C.token == my and gui.Parent do
				local dt = RunService.Heartbeat:Wait()
				local _, hum, root = myParts()
				if root and hum and hum.Health > 0 then
					local target = pick(root.Position)
					if target then
						local goal = target.Position
						local delta = goal - root.Position
						local dist = delta.Magnitude
						local step = math.max(10, getSpeed()) * dt
						root.AssemblyLinearVelocity = Vector3.zero
						if dist <= step then
							root.CFrame = root.CFrame.Rotation + goal
							if fti then
								pcall(fti, root, target, 0)
								pcall(fti, root, target, 1)
							end
							visited[target] = os.clock()
							C.count = C.count + 1
						else
							root.CFrame = root.CFrame + delta.Unit * step
						end
					end
				end
			end
		end)
	end
	onCleanup(C.stop)
	return C
end

-- ===================== ตัวช่วยใหม่: ทะลุ + ลอยค้าง + ป้องกันโดนเตะ =====================
-- Float: ใช้ตอนฟาร์มลอย (ทะลุทุกอย่าง + ตัวลอยนิ่งไม่ตก) เรียก acquire/release เป็นคู่
local Float = {n = 0, changed = setmetatable({}, {__mode = "k"})}
local function floatAttach()
	local _, _, root = myParts()
	if not root then return end
	if Float.bv and Float.bv.Parent == root then return end
	if Float.bv then pcall(function() Float.bv:Destroy() end) end
	local bv = Instance.new("BodyVelocity")
	bv.Name = "GUINO1_Hold"
	bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
	bv.Velocity = Vector3.zero
	bv.Parent = root
	Float.bv = bv
end
local function floatStep()
	local ch = LocalPlayer.Character
	if not ch then return end
	for _, p in ipairs(ch:GetDescendants()) do
		if p:IsA("BasePart") and p.CanCollide then
			Float.changed[p] = true
			p.CanCollide = false
		end
	end
	floatAttach()
end
function Float.acquire()
	Float.n = Float.n + 1
	if Float.n > 1 then return end
	Float.conn = RunService.Stepped:Connect(function() pcall(floatStep) end)
	pcall(floatAttach)
end
function Float.release()
	if Float.n <= 0 then return end
	Float.n = Float.n - 1
	if Float.n > 0 then return end
	if Float.conn then Float.conn:Disconnect() Float.conn = nil end
	if Float.bv then pcall(function() Float.bv:Destroy() end) Float.bv = nil end
	for p in pairs(Float.changed) do
		if p.Parent then p.CanCollide = true end
	end
	Float.changed = setmetatable({}, {__mode = "k"})
end

-- Guard: ป้องกันโดนเตะ (ฝั่งเครื่องเราเท่านั้น)
--  1) บล็อกคำสั่ง LocalPlayer:Kick() ที่เกมสั่งจากสคริปต์ฝั่งเรา (ต้องมี hookmetamethod)
--  2) กัน AFK (Idled)
--  3) กันตกนอกแมพ: ถ้าตกต่ำกว่าระดับทำลายของ workspace จะดึงกลับจุดยืนล่าสุด
-- เซิร์ฟเวอร์เตะเองจากฝั่งเซิร์ฟเวอร์ ฝั่งเราบล็อกไม่ได้ จึงรับประกัน 100% ไม่ได้
local Guard = {on = false, hooked = false, farm = false}
local function installKickBlock()
	if Guard.hooked then return true end
	if not (hookmetamethod and getnamecallmethod) then return false end
	local old
	local function handler(self, ...)
		local m = getnamecallmethod()
		if Guard.on and (m == "Kick" or m == "kick") and self == LocalPlayer then
			return nil
		end
		return old(self, ...)
	end
	local ok = pcall(function()
		old = hookmetamethod(game, "__namecall", newcclosure and newcclosure(handler) or handler)
	end)
	if ok and old then
		Guard.hooked = true
		if hookfunction then
			pcall(function()
				local k
				k = hookfunction(LocalPlayer.Kick, function(self, ...)
					if Guard.on and self == LocalPlayer then return nil end
					return k(self, ...)
				end)
			end)
		end
	end
	return Guard.hooked
end
local lastSafe, lastSafeT = nil, 0
local function voidWatch()
	local _, hum, root = myParts()
	if not (root and hum and hum.Health > 0) then return end
	if root.Position.Y < workspace.FallenPartsDestroyHeight + 60 then
		if lastSafe then
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = lastSafe
		end
	elseif hum.FloorMaterial ~= Enum.Material.Air and os.clock() - lastSafeT > 0.5 then
		lastSafe = root.CFrame + Vector3.new(0, 3, 0)
		lastSafeT = os.clock()
	end
end
-- ส่ง "การใช้งานจริง" เป็นระยะตอนฟาร์ม กันเกมมองว่าเรา AFK (ไม่มีนิ้ว/เมาส์ขยับ)
local lastPulse = 0
local function activityPulse()
	local now = os.clock()
	if now - lastPulse < 1.5 then return end
	lastPulse = now
	pcall(function()
		local VU = game:GetService("VirtualUser")
		local cf = workspace.CurrentCamera.CFrame
		VU:CaptureController()
		VU:Button2Down(Vector2.new(0, 0), cf)
		task.wait(0.05)
		VU:Button2Up(Vector2.new(0, 0), cf)
	end)
	pcall(function()
		local VIM = game:GetService("VirtualInputManager")
		VIM:SendKeyEvent(true, Enum.KeyCode.W, false, game)
		task.wait(0.05)
		VIM:SendKeyEvent(false, Enum.KeyCode.W, false, game)
	end)
	pcall(function()
		local _, hum = myParts()
		if hum then hum:Move(Vector3.new(0, 0, -1), true) end
	end)
end
function Guard.setOn(v)
	Guard.on = v and true or false
	if Guard.on then
		installKickBlock()
		if not Guard.afk then
			Guard.afk = LocalPlayer.Idled:Connect(function()
				pcall(function()
					local VU = game:GetService("VirtualUser")
					VU:CaptureController()
					VU:ClickButton2(Vector2.new())
				end)
			end)
		end
		if not Guard.hb then
			Guard.hb = RunService.Heartbeat:Connect(function()
				pcall(voidWatch)
				if Guard.farm then pcall(activityPulse) end
			end)
		end
	else
		if Guard.afk then Guard.afk:Disconnect() Guard.afk = nil end
		if Guard.hb then Guard.hb:Disconnect() Guard.hb = nil end
	end
end
function Guard.text()
	if not Guard.on then
		return "ป้องกันโดนเตะ: ปิดอยู่", "Kick protection: off"
	end
	if Guard.hooked then
		return "เปิดอยู่: บล็อกคำสั่ง Kick ฝั่งเรา + กัน AFK + กันตกนอกแมพ (เซิร์ฟเวอร์เตะเองกันไม่ได้ 100%)", "On: client Kick blocked + anti-AFK + anti-void (a server-side kick cannot be blocked 100%)"
	end
	return "เปิดอยู่แต่ตัวรันไม่รองรับ hookmetamethod: ได้แค่กัน AFK + กันตกนอกแมพ", "On, but this executor lacks hookmetamethod: only anti-AFK + anti-void"
end
onCleanup(function()
	Guard.setOn(false)
	while Float.n > 0 do Float.release() end
end)

-- ===================== ESP =====================
local function buildEsp()
	local K = makeKit(Pages.esp)
	local ESP = {role = false, tracer = false, box = false, dist = false}

	local espGui = new("ScreenGui", {Name = "GUINO1_ESP", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = -1, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}, nil)
	local okH = pcall(function() espGui.Parent = gethui() end)
	if not okH or not espGui.Parent then espGui.Parent = LocalPlayer:WaitForChild("PlayerGui") end

	local recs = {}
	local function mkRec()
		local rec = {}
		rec.line = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), BorderSizePixel = 0, Visible = false, ZIndex = 1}, espGui)
		rec.box = new("Frame", {BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, ZIndex = 2}, espGui)
		rec.boxStroke = new("UIStroke", {Thickness = 1.5}, rec.box)
		rec.hpBg = new("Frame", {BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.35, BorderSizePixel = 0, Visible = false, ZIndex = 2}, espGui)
		rec.hpFill = new("Frame", {AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, ZIndex = 3}, rec.hpBg)
		rec.hpText = new("TextLabel", {BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = WHITE, TextStrokeTransparency = 0.4, TextXAlignment = Enum.TextXAlignment.Right, Visible = false, ZIndex = 3}, espGui)
		rec.name = new("TextLabel", {BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 13, TextStrokeTransparency = 0.3, TextYAlignment = Enum.TextYAlignment.Bottom, Visible = false, ZIndex = 3}, espGui)
		return rec
	end
	local function hideRec(rec)
		rec.line.Visible = false
		rec.box.Visible = false
		rec.hpBg.Visible = false
		rec.hpText.Visible = false
		rec.name.Visible = false
		if rec.hl then rec.hl.Enabled = false end
	end
	local function destroyRec(rec)
		for _, k in ipairs({"line", "box", "hpBg", "hpText", "name", "hl"}) do
			if rec[k] then pcall(function() rec[k]:Destroy() end) end
		end
	end
	local function ensureHl(rec, char)
		if rec.hl and rec.hl.Parent == char then return rec.hl end
		if rec.hl then rec.hl:Destroy() end
		local h = Instance.new("Highlight")
		h.Name = "GUINO1_HL"
		h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		h.FillTransparency = 0.35
		h.OutlineTransparency = 0
		h.Adornee = char
		h.Parent = char
		rec.hl = h
		return h
	end
	local function setLine(f, a, b, thick)
		local d = b - a
		f.Size = UDim2.fromOffset(d.Magnitude, thick)
		f.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
		f.Rotation = math.deg(math.atan2(d.Y, d.X))
	end

	local roles, lastRole = {}, -100
	local wasOn = false
	onFrame(function()
		local anyOn = ESP.role or ESP.tracer or ESP.box or ESP.dist
		if not anyOn then
			if wasOn then
				wasOn = false
				for _, rec in pairs(recs) do hideRec(rec) end
			end
			return
		end
		wasOn = true
		local cam = workspace.CurrentCamera
		if not cam then return end
		local now = os.clock()
		if now - lastRole > 0.2 then
			lastRole = now
			for _, p in ipairs(Players:GetPlayers()) do roles[p] = roleOf(p) end
		end
		local vp = cam.ViewportSize
		local origin = Vector2.new(vp.X / 2, 0) -- กลางจอด้านบน
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= LocalPlayer then
				local rec = recs[p]
				if not rec then
					rec = mkRec()
					recs[p] = rec
				end
				local ch = p.Character
				local hum = ch and ch:FindFirstChildOfClass("Humanoid")
				local root = ch and ch:FindFirstChild("HumanoidRootPart")
				local head = ch and ch:FindFirstChild("Head")
				if hum and root and head and hum.Health > 0 then
					local role = roles[p] or "innocent"
					local col = ROLE_COLOR[role]
					if ESP.role then
						local h = ensureHl(rec, ch)
						h.FillColor = col
						h.OutlineColor = col
						h.Enabled = true
					elseif rec.hl then
						rec.hl.Enabled = false
					end
					local hp = cam:WorldToViewportPoint(head.Position)
					local topP = cam:WorldToViewportPoint(head.Position + Vector3.new(0, 1, 0))
					local feetP = cam:WorldToViewportPoint(root.Position - Vector3.new(0, 3, 0))
					if hp.Z > 0 and topP.Z > 0 and feetP.Z > 0 then
						if ESP.tracer then
							rec.line.BackgroundColor3 = col
							setLine(rec.line, origin, Vector2.new(hp.X, hp.Y), 1.5)
							rec.line.Visible = true
						else
							rec.line.Visible = false
						end
						local h = feetP.Y - topP.Y
						if ESP.box and h > 4 then
							local w = h * 0.55
							local x, y = hp.X - w / 2, topP.Y
							rec.box.Position = UDim2.fromOffset(x, y)
							rec.box.Size = UDim2.fromOffset(w, h)
							rec.boxStroke.Color = col
							rec.box.Visible = true
							-- แถบเลือดข้างกรอบ (ซ้าย) + ตัวเลข
							local ratio = math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1)
							rec.hpBg.Position = UDim2.fromOffset(x - 6, y)
							rec.hpBg.Size = UDim2.fromOffset(3, h)
							rec.hpFill.Size = UDim2.fromScale(1, ratio)
							rec.hpFill.BackgroundColor3 = Color3.fromRGB(255, 60, 60):Lerp(Color3.fromRGB(70, 255, 90), ratio)
							rec.hpBg.Visible = true
							rec.hpText.Position = UDim2.fromOffset(x - 42, y + h / 2 - 6)
							rec.hpText.Size = UDim2.fromOffset(32, 12)
							rec.hpText.Text = tostring(math.ceil(hum.Health))
							rec.hpText.Visible = true
						else
							rec.box.Visible = false
							rec.hpBg.Visible = false
							rec.hpText.Visible = false
						end
						if ESP.role or ESP.dist then
							local lines = {p.DisplayName}
							if ESP.role then lines[#lines + 1] = roleName(role) end
							if ESP.dist then
								local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
								local from = myRoot and myRoot.Position or cam.CFrame.Position
								lines[#lines + 1] = string.format("%d studs", math.floor((root.Position - from).Magnitude + 0.5))
							end
							local hgt = #lines * 15 + 2
							rec.name.Position = UDim2.fromOffset(hp.X - 80, topP.Y - hgt - 2)
							rec.name.Size = UDim2.fromOffset(160, hgt)
							rec.name.TextColor3 = ESP.role and col or WHITE
							rec.name.Text = table.concat(lines, "\n")
							rec.name.Visible = true
						else
							rec.name.Visible = false
						end
					else
						rec.line.Visible = false
						rec.box.Visible = false
						rec.hpBg.Visible = false
						rec.hpText.Visible = false
						rec.name.Visible = false
					end
				else
					hideRec(rec)
				end
			end
		end
	end)
	-- ---------- X-ray: ทำให้ของในแมพโปร่งใส (เห็นเฉพาะในเครื่องเรา) ----------
	local xrayOn = false
	local xrayTok = 0
	local xrayOrig = setmetatable({}, {__mode = "k"})
	local XRAY_T = 0.65
	local function xrayRestore()
		for o, t in pairs(xrayOrig) do
			if o.Parent then pcall(function() o.Transparency = t end) end
		end
		xrayOrig = setmetatable({}, {__mode = "k"})
	end
	local function xrayScan()
		local cc = findCoinContainer()
		local map = cc and cc.Parent
		if not map then return end
		local n = 0
		for _, d in ipairs(map:GetDescendants()) do
			if not xrayOn then return end
			if (d:IsA("BasePart") or d:IsA("Decal") or d:IsA("Texture")) and xrayOrig[d] == nil and d.Transparency < XRAY_T and not cc:IsAncestorOf(d) then
				xrayOrig[d] = d.Transparency
				d.Transparency = XRAY_T
			end
			n = n + 1
			if n % 400 == 0 then task.wait() end
		end
	end
	local connRem = Players.PlayerRemoving:Connect(function(p)
		local rec = recs[p]
		if rec then
			destroyRec(rec)
			recs[p] = nil
		end
		roles[p] = nil
	end)
	onCleanup(function()
		xrayOn = false
		xrayTok = xrayTok + 1
		xrayRestore()
		connRem:Disconnect()
		for _, rec in pairs(recs) do destroyRec(rec) end
		espGui:Destroy()
	end)

	K.section("// ESP", "// ESP")
	K.status(
		'<font color="rgb(255,60,60)">ฆาตกร = แดง</font>   <font color="rgb(70,140,255)">นายอำเภอ = น้ำเงิน</font>   <font color="rgb(70,220,100)">คนธรรมดา = เขียว</font>',
		'<font color="rgb(255,60,60)">Murderer = red</font>   <font color="rgb(70,140,255)">Sheriff = blue</font>   <font color="rgb(70,220,100)">Innocent = green</font>'
	)
	K.toggle("ดูบทบาท (ชื่อ + บทบาท + สีทั้งตัว)", "Role view (name + role + full-body color)", false, function(v) ESP.role = v end)
	K.toggle("แสดงระยะห่าง (กี่ studs)", "Show distance (studs)", false, function(v) ESP.dist = v end)
	K.toggle("เส้นลากไปหัวผู้เล่น (จากกลางจอด้านบน)", "Tracers to heads (from top-center)", false, function(v) ESP.tracer = v end)
	K.toggle("กรอบรอบตัว + เลือดข้างกรอบ", "Box + health beside box", false, function(v) ESP.box = v end)
	K.toggle("X-ray (ทุกอย่างในแมพโปร่งใส)", "X-ray (see through the map)", false, function(v)
		xrayOn = v
		xrayTok = xrayTok + 1
		if not v then
			xrayRestore()
			return
		end
		local my = xrayTok
		task.spawn(function()
			while xrayOn and xrayTok == my and gui.Parent do
				pcall(xrayScan)
				task.wait(2)
			end
		end)
	end)
	-- ---------- กล่องแจ้งบทบาท + คนตาย (ขวาล่าง) แล้วหายไปเอง ----------
	local NOTE = {on = true, kill = true, avatar = true, roleColor = true, scale = 1, dur = 6, opacity = 0.1}
	local noteGui = new("ScreenGui", {Name = "GUINO1_NOTE", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 98, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}, nil)
	local okN = pcall(function() noteGui.Parent = gethui() end)
	if not okN or not noteGui.Parent then noteGui.Parent = LocalPlayer:WaitForChild("PlayerGui") end
	-- วางเหนือปุ่มกระโดดมุมขวาล่าง ไม่ให้บังนิ้ว
	local panel = new("Frame", {AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -150), Size = UDim2.fromOffset(244, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, BorderSizePixel = 0}, noteGui)
	local pScale = new("UIScale", {Scale = NOTE.scale}, panel)
	new("UIListLayout", {FillDirection = Enum.FillDirection.Vertical, HorizontalAlignment = Enum.HorizontalAlignment.Right, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6)}, panel)
	local noteSeq, killShown = 0, 0

	local function pushNote(card, secs)
		noteSeq = noteSeq + 1
		card.LayoutOrder = noteSeq
		card.Parent = panel
		tw(card, 0.25, {GroupTransparency = 0})
		task.delay(secs, function()
			if not card.Parent then return end
			tw(card, 0.35, {GroupTransparency = 1})
			task.delay(0.4, function() card:Destroy() end)
		end)
	end
	local function noteCard(h)
		local card = new("CanvasGroup", {Size = UDim2.fromOffset(240, h), BackgroundColor3 = Color3.fromRGB(16, 16, 18), BackgroundTransparency = NOTE.opacity, BorderSizePixel = 0, GroupTransparency = 1}, nil)
		corner(card, 12)
		return card
	end
	-- list = {{role, player}, ...}
	local function showRoles(list, preview)
		if #list == 0 then return end
		local card = noteCard(30 + #list * 36)
		local edge = NOTE.roleColor and ROLE_COLOR[list[1][1]] or ACCENT
		stroke(card, edge, 0.3, 1.5)
		new("TextLabel", {Position = UDim2.fromOffset(12, 6), Size = UDim2.fromOffset(216, 16), BackgroundTransparency = 1, Font = TITLE_FONT, TextSize = 10, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left,
			Text = preview and ((lang == "TH") and "🎭 ตัวอย่างกล่องแจ้งเตือน" or "🎭 Notice preview") or ((lang == "TH") and "🎭 บทบาทรอบนี้" or "🎭 Roles this round")}, card)
		for i, it in ipairs(list) do
			local y = 26 + (i - 1) * 36
			local col = ROLE_COLOR[it[1]]
			local bar = new("Frame", {Position = UDim2.fromOffset(8, y), Size = UDim2.fromOffset(4, 30), BackgroundColor3 = col, BorderSizePixel = 0}, card)
			corner(bar, 2)
			local x = 20
			if NOTE.avatar then
				local av = new("ImageLabel", {Position = UDim2.fromOffset(20, y), Size = UDim2.fromOffset(30, 30), BackgroundColor3 = Color3.fromRGB(30, 30, 30), BorderSizePixel = 0, Image = "rbxthumb://type=AvatarHeadShot&id=" .. it[2].UserId .. "&w=150&h=150"}, card)
				corner(av, 8)
				x = 58
			end
			new("TextLabel", {Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(228 - x, 14), BackgroundTransparency = 1, Font = TITLE_FONT, TextSize = 10, TextColor3 = col, TextXAlignment = Enum.TextXAlignment.Left, Text = roleName(it[1])}, card)
			new("TextLabel", {Position = UDim2.fromOffset(x, y + 14), Size = UDim2.fromOffset(228 - x, 16), BackgroundTransparency = 1, Font = HUD_FONT, TextSize = 13, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = it[2].DisplayName}, card)
		end
		pushNote(card, NOTE.dur)
	end
	local function showKill(pl, role)
		if killShown >= 4 then return end
		killShown = killShown + 1
		local col = ROLE_COLOR[role or "innocent"]
		local card = noteCard(34)
		stroke(card, NOTE.roleColor and col or ACCENT, 0.4, 1.2)
		new("TextLabel", {Position = UDim2.fromOffset(12, 0), Size = UDim2.fromOffset(216, 34), BackgroundTransparency = 1, Font = HUD_FONT, TextSize = 13, TextColor3 = col, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
			Text = "💀 " .. pl.DisplayName .. " (" .. roleName(role or "innocent") .. ((lang == "TH") and ") ตายแล้ว" or ") died")}, card)
		local secs = math.min(NOTE.dur, 5)
		pushNote(card, secs)
		task.delay(secs + 0.5, function() killShown = math.max(0, killShown - 1) end)
	end

	-- ตรวจบทบาททุก 0.6 วิ ประกาศเมื่อคนเป็นฆาตกร/นายอำเภอเปลี่ยน และนิ่งแล้วอย่างน้อย 1.2 วิ (กันกระพริบ)
	local noteTok = 0
	local seenRole = setmetatable({}, {__mode = "k"})
	local noteConns = {}
	local function watchKill(pl)
		if pl == LocalPlayer then return end
		local function hook(ch)
			local hum = ch:WaitForChild("Humanoid", 5)
			if not hum then return end
			noteConns[#noteConns + 1] = hum.Died:Connect(function()
				if NOTE.on and NOTE.kill then pcall(showKill, pl, seenRole[pl] or roleOf(pl)) end
			end)
		end
		if pl.Character then task.spawn(hook, pl.Character) end
		noteConns[#noteConns + 1] = pl.CharacterAdded:Connect(function(ch) task.spawn(hook, ch) end)
	end
	for _, p in ipairs(Players:GetPlayers()) do watchKill(p) end
	noteConns[#noteConns + 1] = Players.PlayerAdded:Connect(watchKill)
	task.spawn(function()
		local lastKey, pendKey, pendT, emptyT = "", nil, 0, nil
		local lastM, lastS = nil, nil
		local wasRound = false
		while noteTok == 0 and gui.Parent do
			local murder, sheriff
			for _, p in ipairs(Players:GetPlayers()) do
				local ch = p.Character
				local h = ch and ch:FindFirstChildOfClass("Humanoid")
				local r = roleOf(p)
				if h and h.Health > 0 then seenRole[p] = r end
				if r == "murder" and not murder then murder = p end
				if r == "sheriff" and not sheriff then sheriff = p end
			end
			local now = os.clock()
			local inRound = findCoinContainer() ~= nil
			if inRound and not wasRound then lastKey = "" lastM, lastS = nil, nil end -- เริ่มรอบใหม่ ประกาศใหม่ได้
			wasRound = inRound
			local key = (murder and murder.Name or "") .. "|" .. (sheriff and sheriff.Name or "")
			if key == "|" then
				emptyT = emptyT or now
				if now - emptyT > 8 then lastKey = "" lastM, lastS = nil, nil end
				pendKey = nil
			else
				emptyT = nil
				if key ~= lastKey then
					if key ~= pendKey then
						pendKey, pendT = key, now
					elseif now - pendT >= 1.2 then
						-- มีแค่คนที่หายไป (ฆาตกร/นายอำเภอตาย) ไม่มีคนใหม่ = ไม่ต้องประกาศบทบาทซ้ำ
						local mn, sn = murder and murder.Name, sheriff and sheriff.Name
						local onlyLost = lastKey ~= "" and (mn == nil or mn == lastM) and (sn == nil or sn == lastS)
						lastKey, pendKey = key, nil
						if not onlyLost then lastM, lastS = mn, sn end
						if NOTE.on and not onlyLost then
							local list = {}
							if murder then list[#list + 1] = {"murder", murder} end
							if sheriff then list[#list + 1] = {"sheriff", sheriff} end
							pcall(showRoles, list, false)
						end
					end
				end
			end
			task.wait(0.6)
		end
	end)
	onCleanup(function()
		noteTok = noteTok + 1
		for _, c in ipairs(noteConns) do pcall(function() c:Disconnect() end) end
		noteGui:Destroy()
	end)

	K.section("// กล่องแจ้งเตือน (ขวาล่าง)", "// NOTICE BOX (bottom-right)")
	K.toggle("แจ้งบทบาทตอนเริ่มรอบ (ใครเป็นฆาตกร/นายอำเภอ)", "Announce roles at round start", true, function(v) NOTE.on = v end)
	K.toggle("แจ้งเตือนคนตาย", "Kill notices", true, function(v) NOTE.kill = v end)
	K.toggle("แสดงรูปหัวผู้เล่น", "Show player avatars", true, function(v) NOTE.avatar = v end)
	K.toggle("กรอบสีตามบทบาท (ปิด = สีตามธีม)", "Role-colored border (off = theme color)", true, function(v) NOTE.roleColor = v end)
	K.slider("ขนาดกล่อง", "Box size", 0.7, 1.8, NOTE.scale, function(v) return string.format("%.2fx", v) end, function(v)
		NOTE.scale = v
		pScale.Scale = v
	end)
	K.slider("เวลาที่แสดง (วินาที)", "Display time (s)", 2, 15, NOTE.dur, function(v) return string.format("%.0f s", v) end, function(v) NOTE.dur = v end)
	K.slider("ความทึบพื้นหลัง", "Background opacity", 0, 0.8, NOTE.opacity, function(v) return string.format("%.0f%%", (1 - v) * 100) end, function(v) NOTE.opacity = v end)
	K.buttons({
		{"ทดสอบกล่อง", "Preview box", function()
			local list = {{"murder", LocalPlayer}}
			local o = others()[1]
			list[#list + 1] = {"sheriff", o or LocalPlayer}
			showRoles(list, true)
			showKill(o or LocalPlayer, "innocent")
		end},
	})
	K.status("บทบาทอ่านจากข้อมูลของเกม (GetPlayerData) ถ้าอ่านไม่ได้จะใช้ไอเทมแทน (มีมีด = ฆาตกร, มีปืน = นายอำเภอ) ชื่อรีโมทยังไม่ได้ยืนยันกับเกมจริง ถ้า ESP ยังไม่ขึ้นบทบาททันที ให้ส่งชื่อรีโมทใน ReplicatedStorage มาแก้",
		"Roles are read from the game's own data (GetPlayerData); if that fails, items are used (knife = murderer, gun = sheriff). Remote name not verified against the live game; if roles still do not show instantly, send the remote names in ReplicatedStorage", 70)
end

-- ===================== ฟลิ้ง =====================
local function buildFling()
	local K = makeKit(Pages.fling)
	local busy = false
	local token = 0
	local touchTok = 0
	local dur = 4
	local setStatus = K.status("พร้อม", "Ready")

	-- จุดศูนย์กลางแมพ ใช้กำหนดทิศ "ออกนอกแมพ" (ถ้าไม่มีแมพใช้จุดที่เรายืนอยู่)
	local function mapCenter()
		local cc = findCoinContainer()
		local map = cc and cc.Parent
		if map and map:IsA("Model") then
			local ok, cf = pcall(function() return map:GetPivot() end)
			if ok then return cf.Position end
		end
		return nil
	end

	-- ตรวจว่าเกมอยู่ระหว่างรอบ (มีแมพที่โหลดแล้ว) หรือยังอยู่ล็อบบี้
	local function isMidRound()
		local cc = findCoinContainer()
		return cc ~= nil and cc.Parent ~= nil
	end

	-- ตำแหน่งล่าสุดที่เคยเห็นผู้เล่นแต่ละคน (เก็บตอนเขาโหลดอยู่ในเครื่องเรา) ไว้ใช้ตอนเขาไกลจนหายไปจากเครื่องเรา
	local seen = {}
	task.spawn(function()
		while gui.Parent do
			for _, p in ipairs(others()) do
				local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				if r then seen[p] = r.Position end
			end
			task.wait(0.5)
		end
	end)

	-- เข้าไปหาเป้าหมาย: ถ้าเขาไกล (เราอยู่ล็อบบี้ เขาอยู่ในแมพ) วาร์ปไปข้างตัวเขาก่อน
	-- ถ้าเครื่องเรายังไม่โหลดตัวเขา ไปรอที่จุดที่คาดว่าเขาอยู่ (ที่เคยเห็น / กลางแมพ) แล้วขอให้เกมโหลดพื้นที่
	local function approach(target)
		local _, _, root = myParts()
		if not root then return nil end
		local troot, thum = playerRoot(target)
		if not troot then
			local guess = seen[target] or mapCenter()
			if not guess then return nil end
			pcall(function() LocalPlayer:RequestStreamAroundAsync(guess) end)
			local w0 = os.clock()
			while not troot and os.clock() - w0 < 3.5 do
				root.AssemblyLinearVelocity = Vector3.zero
				root.CFrame = CFrame.new(guess + Vector3.new(0, 15, 0)) -- ลอยรอ ไม่ให้ตกลงเหว
				task.wait(0.1)
				troot, thum = playerRoot(target)
			end
			if not troot then return nil end
		end
		-- ทุกครั้งที่กดฟลิ้ง: วาร์ปไปห่างเป้าหมาย ~60 studs ก่อน ให้เกมโหลดตัวเขา/พื้นที่รอบๆ แล้วค่อยเข้าไปติดตัว
		do
			local away = troot.Position + Vector3.new(60, 5, 0)
			pcall(function() LocalPlayer:RequestStreamAroundAsync(away) end)
			for _ = 1, 3 do
				if not root.Parent then break end
				root.AssemblyLinearVelocity = Vector3.zero
				root.AssemblyAngularVelocity = Vector3.zero
				root.CFrame = CFrame.new(away)
				RunService.Heartbeat:Wait()
			end
			task.wait(0.35)
			local r2, h2 = playerRoot(target)
			if not r2 then return nil end
			troot, thum = r2, h2
		end
		-- วาร์ปไปติดตัวเป้าหมายก่อนทุกครั้ง (ไม่ว่าใกล้หรือไกล) แล้วรอให้ฟิสิกส์/การซิงก์นิ่ง ฟลิ้งจะได้ไม่พลาด
		if (troot.Position - root.Position).Magnitude > 4 then
			for _ = 1, 3 do
				if not (root.Parent and troot.Parent) then break end
				root.AssemblyLinearVelocity = Vector3.zero
				root.AssemblyAngularVelocity = Vector3.zero
				root.CFrame = troot.CFrame * CFrame.new(0, 0, 2)
				RunService.Heartbeat:Wait()
			end
			task.wait(0.2)
			troot, thum = playerRoot(target) -- อ่านตัวเป้าหมายใหม่หลังวาร์ป (ตำแหน่งอาจอัปเดต)
			if not troot then return nil end
		end
		return troot, thum
	end

	-- คืนค่า "out" ถ้าเป้าหมายกระเด็นออกนอกแมพ, "dead" ถ้าตาย, "time" ถ้าหมดเวลา, false ถ้าเริ่มไม่ได้
	-- วิธีทำ: วางตัวเราทับตัวเป้าหมายสลับหลายตำแหน่ง หมุนตัวต่อเนื่อง (+100° ต่อก้าว ครบ 360° ทุก ~3.6 ก้าว)
	-- ตั้งความเร็วเชิงเส้น/เชิงมุมสูงมาก + BodyThrust แล้วให้ฟิสิกส์ชนส่งเป้าหมายกระเด็น
	local function flingOne(target, seconds, rt)
		local ch, hum, root = myParts()
		if not (ch and hum and root) or hum.Health <= 0 then return false end
		local home = root.CFrame
		local troot, thum = approach(target)
		if not troot then
			-- ไม่เจอตัวเป้าหมายแม้ไปรอที่จุดที่คาดว่าเขาอยู่แล้ว: กลับที่เดิม
			if root.Parent then
				root.AssemblyLinearVelocity = Vector3.zero
				root.CFrame = home
			end
			return "far"
		end
		local startPos = troot.Position
		local result = "time"
		local cam = workspace.CurrentCamera
		local oldFall = workspace.FallenPartsDestroyHeight
		pcall(function() workspace.FallenPartsDestroyHeight = 0 / 0 end) -- กันตัวเราโดนลบตอนโดนเหวี่ยง
		if cam then pcall(function() cam.CameraSubject = thum end) end -- กล้องตามเป้าหมาย ไม่หมุนตามเรา

		Shared.flinging = true
		-- ล็อบบี้มักแยกกลุ่มชน (CollisionGroup) ของคนในล็อบบี้กับคนที่กำลังเล่นไว้ไม่ให้ชนกัน
		-- จับกลุ่มชนจริงของเป้าหมายแล้วตั้งตัวเราให้อยู่กลุ่มเดียวกัน + เปิดให้กลุ่มนั้นชนกันเองชั่วคราว
		local targetGroup = nil
		for _, p in ipairs(target.Character and target.Character:GetChildren() or {}) do
			if p:IsA("BasePart") then targetGroup = p.CollisionGroup break end
		end
		local groupTouched, groupWasCollidable = false, true
		if targetGroup then
			local ok1, was = pcall(function() return PhysicsService:CollisionGroupsAreCollidable(targetGroup, targetGroup) end)
			if ok1 then
				groupWasCollidable = was
				if not was then
					groupTouched = pcall(function() PhysicsService:CollisionGroupSetCollidable(targetGroup, targetGroup, true) end)
				end
			end
		end
		local bodyParts, savedCol = {}, {}
		for _, p in ipairs(ch:GetChildren()) do
			if p:IsA("BasePart") then
				bodyParts[#bodyParts + 1] = p
				savedCol[p] = {p.CollisionGroup, p.CanCollide}
				pcall(function() p.CollisionGroup = targetGroup or "Default" end)
			end
		end
		local saved = {}
		for _, p in ipairs(ch:GetDescendants()) do
			if p:IsA("BasePart") then
				saved[#saved + 1] = {p, p.CustomPhysicalProperties}
				p.CustomPhysicalProperties = PhysicalProperties.new(100, 0.3, 0.5)
			end
		end
		-- ล็อกความเร็วตัวเราให้นิ่ง (BodyThrust เดิมผลักตัวเราลอยฟ้าเองและหลุดจากเป้าหมาย)
		-- ความเร็วที่ตั้งทุกเฟรมจะยังส่งแรงชนไปที่เป้าหมายตอนสัมผัสกัน แต่ตัวเราไม่ปลิวตาม
		local thrust = Instance.new("BodyVelocity")
		thrust.Name = "GUINO1_Lock"
		thrust.Velocity = Vector3.zero
		thrust.MaxForce = Vector3.new(9e9, 9e9, 9e9)
		thrust.P = 1e5
		thrust.Parent = root

		local offsets = {
			Vector3.new(0, 1.5, 0), Vector3.new(0, -1.5, 0),
			Vector3.new(2.25, 1.5, -2.25), Vector3.new(-2.25, -1.5, 2.25),
		}
		local angle, oi = 0, 0
		local maxMove = 0 -- ระยะที่เป้าหมายขยับจากจุดเริ่มสูงสุด ใช้ตรวจว่าฟลิ้งติดจริงไหม
		local t0 = os.clock()
		pcall(function()
			while os.clock() - t0 < seconds and token == rt and gui.Parent do
				if not (root.Parent and troot.Parent) then break end
				if thum.Health <= 0 then result = "dead" break end
				local mv = (troot.Position - startPos).Magnitude
				if mv > maxMove then maxMove = mv end
				local flyDist = isMidRound() and 600 or 180  -- ล็อบบี้กระเด็นน้อยกว่าในแมพ
				if (troot.Position - startPos).Magnitude > flyDist or troot.Position.Y < oldFall + 5 then
					result = "out"
					break
				end
				for _, bp in ipairs(bodyParts) do
					if bp.Parent then bp.CanCollide = true end
				end
				angle = angle + 100
				oi = oi % #offsets + 1
				local tv = troot.AssemblyLinearVelocity
				-- นำหน้าเป้าหมายแค่นิดเดียว (เดิมนำหน้า ~13-20 studs ทำให้หมุนอยู่หน้าเป้าหมายไม่โดนตัว)
				local lead = (tv.Magnitude < 60) and (Vector3.new(tv.X, 0, tv.Z) * 0.06) or Vector3.zero
				if lead.Magnitude > 1.5 then lead = lead.Unit * 1.5 end
				-- ตีซ้ำ 2 รอบต่อเฟรม (ก่อนฟิสิกส์ + หลังฟิสิกส์) เพิ่มโอกาสสัมผัสตัวเป้าหมาย โดยเฉพาะตอนเขาอยู่ไกล/ซิงก์ช้า
				local function hit()
					if not (root.Parent and troot.Parent) then return end
					root.CFrame = CFrame.new(troot.Position) * CFrame.new(offsets[oi] + lead) * CFrame.Angles(math.rad(angle), math.rad(angle * 0.5), 0)
					root.AssemblyLinearVelocity = Vector3.new(9e7, 9e8, 9e7)
					root.AssemblyAngularVelocity = Vector3.new(9e8, 9e8, 9e8)
				end
				hit()
				RunService.Stepped:Wait()
				hit()
				RunService.Heartbeat:Wait()
			end
		end)

		if result == "time" and maxMove < 6 then result = "blocked" end -- เวลาหมดแล้วเป้าหมายแทบไม่ขยับ = การชนไม่ถูกนับ
		thrust:Destroy()
		for p, sc in pairs(savedCol) do
			if p.Parent then
				pcall(function() p.CollisionGroup = sc[1] end)
				p.CanCollide = sc[2]
			end
		end
		Shared.flinging = false
		if groupTouched and not groupWasCollidable then
			pcall(function() PhysicsService:CollisionGroupSetCollidable(targetGroup, targetGroup, false) end) -- คืนค่าตามเดิมเป๊ะๆ ตามที่อ่านได้ก่อนเริ่ม
		end
		for _, sv in ipairs(saved) do
			if sv[1].Parent then sv[1].CustomPhysicalProperties = sv[2] end
		end
		if cam and hum.Parent then pcall(function() cam.CameraSubject = hum end) end
		if root.Parent then
			for _ = 1, 10 do
				root.AssemblyLinearVelocity = Vector3.zero
				root.AssemblyAngularVelocity = Vector3.zero
				root.CFrame = home * CFrame.new(0, 0.5, 0)
				RunService.Heartbeat:Wait()
			end
		end
		pcall(function() workspace.FallenPartsDestroyHeight = oldFall end)
		return result
	end

	local function run(list)
		if busy then
			toast("กำลังฟลิ้งอยู่ กดหยุดก่อน", "Fling in progress, press stop first")
			return
		end
		if #list == 0 then
			toast("ไม่พบเป้าหมาย", "No target found")
			return
		end
		busy = true
		local rt = token
		task.spawn(function()
			local lastRes = nil
			pcall(function()
				for i, p in ipairs(list) do
					if token ~= rt or not gui.Parent then break end
					setStatus(string.format("กำลังฟลิ้ง %s (%d/%d)", esc(p.DisplayName), i, #list), string.format("Flinging %s (%d/%d)", esc(p.DisplayName), i, #list))
					lastRes = flingOne(p, dur, rt)
					task.wait(0.15)
				end
			end)
			busy = false
			if lastRes == "out" then
				setStatus("เสร็จแล้ว: เป้าหมายกระเด็นออกนอกแมพ", "Done: target launched out of the map")
				-- notification card ขวาล่าง แสดงรูปหัว + ชื่อ
				local lastTarget = list[#list]
				pcall(function()
					local nsg = new("ScreenGui", {Name = "GUINO1_FlingToast", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 99, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}, nil)
					local okH2 = pcall(function() nsg.Parent = gethui() end)
					if not okH2 or not nsg.Parent then nsg.Parent = LocalPlayer:WaitForChild("PlayerGui") end
					local card = new("Frame", {AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 260, 1, -80), Size = UDim2.fromOffset(226, 58), BackgroundColor3 = Color3.fromRGB(18, 18, 18), BackgroundTransparency = 0.08, BorderSizePixel = 0, ZIndex = 10}, nsg)
					corner(card, 12)
					local cStroke = stroke(card, ACCENT, 0.3, 1.5)
					onAccent(function(c) cStroke.Color = c end)
					local av = new("ImageLabel", {Position = UDim2.fromOffset(8, 9), Size = UDim2.fromOffset(40, 40), BackgroundColor3 = Color3.fromRGB(30, 30, 30), Image = "rbxthumb://type=AvatarHeadShot&id=" .. (lastTarget and tostring(lastTarget.UserId) or "0") .. "&w=150&h=150", ZIndex = 11}, card)
					corner(av, 10)
					local titleL = new("TextLabel", {Position = UDim2.fromOffset(56, 7), Size = UDim2.fromOffset(164, 16), BackgroundTransparency = 1, Font = TITLE_FONT, TextSize = 11, TextColor3 = ACCENT, TextXAlignment = Enum.TextXAlignment.Left, Text = "✅ ฟลิ้งสำเร็จ", ZIndex = 11}, card)
					onAccent(function(c) titleL.TextColor3 = c end)
					new("TextLabel", {Position = UDim2.fromOffset(56, 25), Size = UDim2.fromOffset(164, 24), BackgroundTransparency = 1, Font = HUD_FONT, TextSize = 12, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = lastTarget and lastTarget.DisplayName or "?", ZIndex = 11}, card)
					-- slide in
					tw(card, 0.28, {Position = UDim2.new(1, -16, 1, -80)}, Enum.EasingStyle.Back)
					task.delay(3.5, function()
						tw(card, 0.3, {Position = UDim2.new(1, 260, 1, -80), BackgroundTransparency = 1})
						task.delay(0.35, function() nsg:Destroy() end)
					end)
				end)
			elseif lastRes == "dead" then
				setStatus("เสร็จแล้ว: เป้าหมายตาย", "Done: target died")
			elseif lastRes == "blocked" then
				setStatus("ฟลิ้งไม่ติด: เป้าหมายไม่ขยับเลยตลอดเวลา น่าจะเพราะเกมแยกกลุ่มชนคนล็อบบี้กับคนที่กำลังเล่น เครื่องเขาเลยไม่นับการชนกับเรา ซึ่งแก้จากเครื่องเราไม่ได้ ลองกดอีกครั้งตอนเริ่มรอบหรือเมื่อเราอยู่ในแมพ",
					"Fling had no effect: the target never moved. The game likely separates lobby and in-round collision groups, so their client ignores contact with us and that cannot be changed from our client. Try again once the round starts or while you are in the map")
			elseif lastRes == "far" then
				setStatus("หาตัวเป้าหมายไม่เจอ: เขาอยู่ไกลและเครื่องเรายังไม่โหลดตัวเขา (ลองกดซ้ำ หรือรอให้รอบเริ่มก่อน)", "Target not found: they are far away and not loaded on our client (retry, or wait for the round to start)")
			elseif lastRes == false then
				setStatus("ฟลิ้งไม่ได้: เราหรือเป้าหมายยังไม่มีตัวละครที่มีชีวิต", "Cannot fling: you or the target has no live character")
			else
				setStatus("หมดเวลาแล้ว (เป้าหมายอาจยังอยู่ในแมพ ลองเพิ่มเวลาหรือกดซ้ำ)", "Time is up (target may still be in the map: raise the time or retry)")
			end
		end)
	end

	K.section("// ฟลิ้งผู้เล่น (หมุน 360° เหวี่ยงออกนอกแมพ)", "// FLING (360° spin, launch out of the map)")
	K.buttons({
		{"ฟลิ้งฆาตกร", "Fling murderer", function()
			local p = findRolePlayer("murder")
			run(p and {p} or {})
		end},
		{"ฟลิ้งนายอำเภอ", "Fling sheriff", function()
			local p = findRolePlayer("sheriff")
			run(p and {p} or {})
		end},
	})
	K.buttons({
		{"ฟลิ้งทุกคน", "Fling everyone", function() run(others()) end},
		{"หยุด", "Stop", function()
			token = token + 1
			setStatus("หยุดแล้ว", "Stopped")
		end},
	})
	K.slider("เวลาต่อคน (วินาที)", "Time per player (s)", 2, 10, dur, function(v) return string.format("%.1f s", v) end, function(v) dur = v end)

	-- รายชื่อผู้เล่น: รูปหัวตัวละคร + ชื่อ (สีตามบทบาท) + ปุ่มฟลิ้งข้างๆ
	K.section("// เลือกผู้เล่น", "// PICK A PLAYER")
	local list = K.container()
	local prow = {}
	local function addRow(p)
		if prow[p] then return end
		local card = mkCard(list, 44, p.UserId % 1000000)
		local av = new("ImageLabel", {Position = UDim2.fromOffset(8, 5), Size = UDim2.fromOffset(34, 34), BackgroundColor3 = Color3.fromRGB(30, 30, 30), Image = "rbxthumb://type=AvatarHeadShot&id=" .. p.UserId .. "&w=150&h=150", ZIndex = 6}, card)
		corner(av, 10)
		local nm = mkLabel(card, 50, 0, 240, 44, "", 12, WHITE, Enum.Font.GothamBold)
		nm.TextYAlignment = Enum.TextYAlignment.Center
		nm.RichText = true
		local b = new("TextButton", {Position = UDim2.fromOffset(306, 8), Size = UDim2.fromOffset(70, 28), BackgroundColor3 = Color3.fromRGB(32, 32, 32), BackgroundTransparency = 0.15, Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = WHITE, AutoButtonColor = false, ZIndex = 6}, card)
		corner(b, 8)
		stroke(b, Color3.fromRGB(110, 110, 110), 0.4, 1)
		fxFlat(b, Color3.fromRGB(58, 58, 58))
		tr(b, "ฟลิ้ง", "Fling")
		b.MouseButton1Click:Connect(function()
			sfx("click", nil, 1.6)
			run({p})
		end)
		prow[p] = {card = card, nm = nm}
	end
	local function refreshNames()
		for p, r in pairs(prow) do
			r.nm.Text = string.format('<font color="%s">%s</font>\n<font color="rgb(150,150,150)">@%s</font>', rgbTag(ROLE_COLOR[roleOf(p)]), esc(p.DisplayName), esc(p.Name))
		end
	end
	for _, p in ipairs(others()) do addRow(p) end
	refreshNames()
	onSample(refreshNames)
	local c1 = Players.PlayerAdded:Connect(function(p)
		if p ~= LocalPlayer then
			addRow(p)
			refreshNames()
		end
	end)
	local c2 = Players.PlayerRemoving:Connect(function(p)
		local r = prow[p]
		if r then
			r.card:Destroy()
			prow[p] = nil
		end
	end)
	onCleanup(function()
		c1:Disconnect()
		c2:Disconnect()
	end)

	K.section("// ตัวฟลิ้งเดินชน", "// WALK FLING")
	K.toggle("เดินชนใครแล้วคนนั้นกระเด็น", "Walk into players to fling them", false, function(v)
		touchTok = touchTok + 1
		if not v then return end
		local my = touchTok
		task.spawn(function()
			while touchTok == my and gui.Parent do
				local _, hum, root = myParts()
				if root and hum and hum.Health > 0 then
					pcall(function()
						local vel = root.AssemblyLinearVelocity
						root.AssemblyLinearVelocity = vel * 10000 + Vector3.new(0, 10000, 0)
						RunService.RenderStepped:Wait()
						root.AssemblyLinearVelocity = vel
						RunService.Stepped:Wait()
						root.AssemblyLinearVelocity = vel + Vector3.new(0, 0.1, 0)
					end)
				else
					RunService.Heartbeat:Wait()
				end
			end
		end)
	end)
	onCleanup(function()
		touchTok = touchTok + 1
		token = token + 1
	end)
end

-- ===================== วาร์ป =====================
local function buildWarp()
	local K = makeKit(Pages.warp)
	local saved = nil
	local gunBusy = false
	local grabTok, pullTok = 0, 0

	local function toPlayer(p)
		if not p then
			toast("ไม่พบผู้เล่น", "Player not found")
			return
		end
		local troot = playerRoot(p)
		if not troot then
			toast("ผู้เล่นนั้นยังไม่มีตัวละคร", "That player has no character")
			return
		end
		if not warpCF(CFrame.new(troot.Position + Vector3.new(0, 3, 0))) then
			toast("ตัวละครเราไม่พร้อม", "Your character isn't ready")
		end
	end

	-- ---------- ปืนที่ตก ----------
	local function findGunDrop() return workspace:FindFirstChild(CFG.GUNDROP, true) end
	local function gunPart(d)
		if not d then return nil end
		return d:IsA("BasePart") and d or d:FindFirstChildWhichIsA("BasePart", true)
	end

	-- วาร์ปไปที่ปืน แตะจนได้ปืน (สูงสุด 2 วินาที) แล้ววาร์ปกลับตำแหน่งเดิม
	local function grabAndReturn()
		if gunBusy then return end
		local d = findGunDrop()
		local pos = d and instPos(d)
		if not pos then
			toast("ไม่มีปืนตกอยู่", "No dropped gun")
			return
		end
		if hasTool(LocalPlayer, CFG.GUN_TOOL) then
			toast("มีปืนอยู่แล้ว", "You already have a gun")
			return
		end
		local _, hum, root = myParts()
		if not (hum and root) or hum.Health <= 0 then return end
		gunBusy = true
		local home = root.CFrame
		task.spawn(function()
			pcall(function()
				warpCF(CFrame.new(pos + Vector3.new(0, 2, 0)))
				local part = gunPart(d)
				local t0 = os.clock()
				while os.clock() - t0 < 2 and gui.Parent do
					if fti and part and part.Parent then
						pcall(fti, root, part, 0)
						pcall(fti, root, part, 1)
					end
					if hasTool(LocalPlayer, CFG.GUN_TOOL) or not findGunDrop() then break end
					task.wait(0.1)
				end
			end)
			warpCF(home)
			gunBusy = false
		end)
	end

	-- ดูดปืนเข้าตัว: ย้ายปืนมาที่ตัวเราแล้วแตะ (ไม่ต้องวาร์ป) ผลฝั่งเซิร์ฟเวอร์ขึ้นกับเกม ยังไม่ได้ทดสอบกับเกมจริง
	local function pullGun()
		local part = gunPart(findGunDrop())
		local _, hum, root = myParts()
		if not (part and root and hum) or hum.Health <= 0 then return false end
		part.CFrame = root.CFrame
		if fti then
			pcall(fti, root, part, 0)
			pcall(fti, root, part, 1)
		end
		return true
	end
	local function canTakeGun()
		return not hasTool(LocalPlayer, CFG.GUN_TOOL) and not hasTool(LocalPlayer, CFG.KNIFE_TOOL)
	end

	K.section("// วาร์ปหาบทบาท", "// WARP TO ROLE")
	K.buttons({
		{"วาร์ปไปหาฆาตกร", "Warp to murderer", function() toPlayer(findRolePlayer("murder")) end},
		{"วาร์ปไปหานายอำเภอ", "Warp to sheriff", function() toPlayer(findRolePlayer("sheriff")) end},
	})

	K.section("// ปืนที่ตก", "// DROPPED GUN")
	K.buttons({
		{"วาร์ปไปเก็บปืน แล้วกลับที่เดิม", "Warp to gun, then return", grabAndReturn},
		{"ดูดปืนเข้าตัว", "Pull gun to me", function()
			if not findGunDrop() then toast("ไม่มีปืนตกอยู่", "No dropped gun") return end
			if not pullGun() then toast("ดูดปืนไม่ได้", "Could not pull the gun") end
		end},
	})
	K.toggle("วาร์ปไปเก็บปืนอัตโนมัติเมื่อปืนตก (แล้วกลับที่เดิม)", "Auto warp-grab when gun drops (then return)", false, function(v)
		grabTok = grabTok + 1
		if not v then return end
		local my = grabTok
		task.spawn(function()
			while grabTok == my and gui.Parent do
				if not gunBusy and findGunDrop() and canTakeGun() then grabAndReturn() end
				task.wait(0.3)
			end
		end)
	end)
	K.toggle("ดูดปืนเข้าตัวทันทีเมื่อปืนตก", "Auto pull gun the moment it drops", false, function(v)
		pullTok = pullTok + 1
		if not v then return end
		local my = pullTok
		task.spawn(function()
			while pullTok == my and gui.Parent do
				if not gunBusy and findGunDrop() and canTakeGun() then pullGun() end
				task.wait(0.1)
			end
		end)
	end)
	onCleanup(function()
		grabTok = grabTok + 1
		pullTok = pullTok + 1
	end)

	K.section("// จุดวาร์ป", "// LOCATIONS")
	K.buttons({
		{"บันทึกตำแหน่ง", "Save position", function()
			local _, _, root = myParts()
			if root then
				saved = root.CFrame
				toast("บันทึกตำแหน่งแล้ว", "Position saved")
			end
		end},
		{"กลับตำแหน่งที่บันทึก", "Return to saved", function()
			if not saved then
				toast("ยังไม่ได้บันทึกตำแหน่ง", "No saved position")
			else
				warpCF(saved)
			end
		end},
	})
	K.buttons({
		{"ไปล็อบบี้", "Go to lobby", function()
			local lobby = workspace:FindFirstChild("Lobby")
			local s = lobby and lobby:FindFirstChildWhichIsA("SpawnLocation", true)
			if not s then s = workspace:FindFirstChildWhichIsA("SpawnLocation", true) end
			if s then
				warpCF(CFrame.new(s.Position + Vector3.new(0, 4, 0)))
			else
				toast("หาจุดเกิดล็อบบี้ไม่เจอ", "Lobby spawn not found")
			end
		end},
		{"ไปแมพ", "Go to map", function()
			local cc = findCoinContainer()
			local map = cc and cc.Parent
			local spawns = map and map:FindFirstChild("Spawns")
			local pts = {}
			if spawns then
				for _, o in ipairs(spawns:GetChildren()) do
					if o:IsA("BasePart") then pts[#pts + 1] = o end
				end
			end
			if #pts > 0 then
				warpCF(CFrame.new(pts[math.random(1, #pts)].Position + Vector3.new(0, 4, 0)))
			else
				toast("ยังไม่มีแมพ หรือหาจุดเกิดไม่เจอ", "No map yet or no spawn found")
			end
		end},
	})

	-- รายชื่อผู้เล่นในแมพ: รูปหัวตัวละคร + ชื่อ (สีตามบทบาท) + ปุ่มวาร์ปหา
	K.section("// ผู้เล่นในแมพ", "// PLAYERS IN MAP")
	local list = K.container()
	local prow = {}
	local function addRow(p)
		if prow[p] then return end
		local card = mkCard(list, 44, p.UserId % 1000000)
		local av = new("ImageLabel", {Position = UDim2.fromOffset(8, 5), Size = UDim2.fromOffset(34, 34), BackgroundColor3 = Color3.fromRGB(30, 30, 30), Image = "rbxthumb://type=AvatarHeadShot&id=" .. p.UserId .. "&w=150&h=150", ZIndex = 6}, card)
		corner(av, 10)
		local nm = mkLabel(card, 50, 0, 240, 44, "", 12, WHITE, Enum.Font.GothamBold)
		nm.TextYAlignment = Enum.TextYAlignment.Center
		nm.RichText = true
		local b = new("TextButton", {Position = UDim2.fromOffset(296, 8), Size = UDim2.fromOffset(80, 28), BackgroundColor3 = Color3.fromRGB(32, 32, 32), BackgroundTransparency = 0.15, Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = WHITE, AutoButtonColor = false, ZIndex = 6}, card)
		corner(b, 8)
		stroke(b, Color3.fromRGB(110, 110, 110), 0.4, 1)
		fxFlat(b, Color3.fromRGB(58, 58, 58))
		tr(b, "วาร์ปไปหา", "Warp to")
		b.MouseButton1Click:Connect(function()
			sfx("click", nil, 1.6)
			toPlayer(p)
		end)
		prow[p] = {card = card, nm = nm}
	end
	local function refreshNames()
		for p, r in pairs(prow) do
			r.nm.Text = string.format('<font color="%s">%s</font>\n<font color="rgb(150,150,150)">@%s</font>', rgbTag(ROLE_COLOR[roleOf(p)]), esc(p.DisplayName), esc(p.Name))
		end
	end
	for _, p in ipairs(others()) do addRow(p) end
	refreshNames()
	onSample(refreshNames)
	local c1 = Players.PlayerAdded:Connect(function(p)
		if p ~= LocalPlayer then
			addRow(p)
			refreshNames()
		end
	end)
	local c2 = Players.PlayerRemoving:Connect(function(p)
		local r = prow[p]
		if r then
			r.card:Destroy()
			prow[p] = nil
		end
	end)
	-- ===== โหวตแมพ: แผงรูปแมพ แตะอันไหนก็วาร์ปไปยืนบนแท่นโหวตอันนั้น =====
	-- อ้างอิงโครงสร้างจากดัมพ์ Workspace: VoteIcons.VotePadN (รูป/ชื่อ/คะแนน), VotePadN.Pad (แท่นที่ยืน), VotePads.DetectorN
	local voteGui, voteTok = nil, 0
	local function padInfo(i)
		local icons = workspace:FindFirstChild("VoteIcons", true)
		local lob = icons and icons.Parent
		local ic = icons and icons:FindFirstChild("VotePad" .. i)
		local pm = lob and lob:FindFirstChild("VotePad" .. i)
		local pad = pm and pm:FindFirstChild("Pad")
		local vps = lob and lob:FindFirstChild("VotePads")
		local det = vps and vps:FindFirstChild("Detector" .. i)
		return ic, pad, det
	end
	local function goVote(i)
		if findCoinContainer() then
			toast("กำลังเล่นรอบอยู่ โหวตไม่ได้", "A round is running, cannot vote")
			return
		end
		local _, hum, root = myParts()
		if not (hum and root) or hum.Health <= 0 then return end
		local _, pad, det = padInfo(i)
		if not (pad and pad:IsA("BasePart")) then
			toast("ไม่พบแท่นโหวต", "Vote pad not found")
			return
		end
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = pad.CFrame * CFrame.new(0, pad.Size.Y / 2 + 3, 0)
		if fti and det and det:IsA("BasePart") then
			pcall(fti, root, det, 0)
			pcall(fti, root, det, 1)
		end
		toast("ไปโหวตแมพที่ " .. i, "Voting for map " .. i)
	end
	local function setVotePanel(v)
		voteTok = voteTok + 1
		if voteGui then voteGui:Destroy() voteGui = nil end
		if not v then return end
		local my = voteTok
		voteGui = new("ScreenGui", {Name = "GUINO1_VOTE", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 52, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}, nil)
		local okV = pcall(function() voteGui.Parent = gethui() end)
		if not okV or not voteGui.Parent then voteGui.Parent = LocalPlayer:WaitForChild("PlayerGui") end
		local bar = new("Frame", {AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -90), Size = UDim2.fromOffset(372, 118), BackgroundColor3 = Color3.fromRGB(16, 16, 20), BackgroundTransparency = 0.15, BorderSizePixel = 0, Visible = false, ZIndex = 10}, voteGui)
		corner(bar, 12)
		stroke(bar, ACCENT, 0.3, 1.5)
		local cards = {}
		for i = 1, 3 do
			local b = new("ImageButton", {Position = UDim2.fromOffset(8 + (i - 1) * 120, 8), Size = UDim2.fromOffset(116, 76), BackgroundColor3 = Color3.fromRGB(30, 30, 30), ScaleType = Enum.ScaleType.Crop, AutoButtonColor = true, ZIndex = 11}, bar)
			corner(b, 8)
			local nm = new("TextLabel", {Position = UDim2.fromOffset(8 + (i - 1) * 120, 86), Size = UDim2.fromOffset(116, 14), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = WHITE, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 11}, bar)
			local vt = new("TextLabel", {Position = UDim2.fromOffset(8 + (i - 1) * 120, 100), Size = UDim2.fromOffset(116, 14), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = ACCENT, ZIndex = 11}, bar)
			b.MouseButton1Click:Connect(function()
				sfx("click", nil, 1.6)
				goVote(i)
			end)
			cards[i] = {img = b, nm = nm, vt = vt}
		end
		task.spawn(function()
			while voteTok == my and voteGui and voteGui.Parent do
				local icons = workspace:FindFirstChild("VoteIcons", true)
				bar.Visible = (icons ~= nil) and (findCoinContainer() == nil)
				if bar.Visible then
					for i, c in ipairs(cards) do
						local ic = padInfo(i)
						local surf = ic and ic:FindFirstChild("Surface")
						local bg = surf and surf:FindFirstChild("Background")
						if bg and bg:IsA("ImageLabel") and c.img.Image ~= bg.Image then c.img.Image = bg.Image end
						local mi = ic and ic:FindFirstChild("MapInfo")
						local ms = mi and mi:FindFirstChild("Surface")
						local fr = ms and ms:FindFirstChild("Frame")
						local mn = fr and fr:FindFirstChild("MapName")
						c.nm.Text = (mn and mn:IsA("TextLabel") and mn.Text ~= "") and mn.Text or ("Map " .. i)
						local vv = ic and ic:FindFirstChild("Votes")
						c.vt.Text = (vv and vv:IsA("IntValue")) and ("🗳 " .. tostring(vv.Value)) or ""
					end
				end
				task.wait(0.3)
			end
		end)
	end
	K.section("// โหวตแมพ", "// MAP VOTE")
	K.toggle("🗳️ แผงโหวตแมพ (แตะรูปแมพ = ไปยืนโหวตอันนั้น)", "🗳️ Map vote panel (tap a map = go vote)", false, setVotePanel)
	onCleanup(function()
		voteTok = voteTok + 1
		if voteGui then voteGui:Destroy() voteGui = nil end
	end)

	onCleanup(function()
		c1:Disconnect()
		c2:Disconnect()
	end)
end

-- ===================== ฆาตกร =====================
local function getTool(name)
	local ch = LocalPlayer.Character
	local t = ch and ch:FindFirstChild(name)
	if t then return t, true end
	local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
	t = bp and bp:FindFirstChild(name)
	return t, false
end
local function equipTool(name)
	local tool, equipped = getTool(name)
	if not tool then return nil end
	if not equipped then
		local _, hum = myParts()
		if hum then hum:EquipTool(tool) end
	end
	return tool
end

-- ===== ตัวช่วยปา/ยิงใส่เป้าหมาย (ใช้ร่วมกันระหว่างหมวดฆาตกรกับนายอำเภอ) =====
-- ชื่อรีโมทของมีด/ปืนยังไม่ได้ยืนยันกับเกมจริง จึงไล่ชื่อที่พบบ่อยตามลำดับ
-- ถ้าไม่ได้ผล: กดปุ่ม "รูปแบบคำสั่ง" เพื่อสลับอาร์กิวเมนต์ หรือกด "รายงานรีโมท" แล้วส่งชื่อจริงมาแก้
local Aim = {}
local KNIFE_REMOTES = {"KnifeThrown", "Throw", "ThrowKnife", "Thrown", "KnifeThrow"}
local GUN_REMOTES = {"Shoot", "Fire", "ShootGun", "GunShoot", "Shot"}

-- คนใกล้สุดที่ยังมีชีวิต: คืน root, humanoid, player, ระยะ
function Aim.nearest()
	local _, hum, myRoot = myParts()
	if not (hum and myRoot) or hum.Health <= 0 then return nil end
	local bestP, bestR, bestH, bd = nil, nil, nil, math.huge
	for _, p in ipairs(others()) do
		local r, h = playerRoot(p)
		if r then
			local d = (r.Position - myRoot.Position).Magnitude
			if d < bd then bestP, bestR, bestH, bd = p, r, h, d end
		end
	end
	if not bestP then return nil end
	return bestR, bestH, bestP, bd
end

-- ระยะนำเป้าหมาย: ความเร็วเป้าหมาย x (ระยะ/ความเร็วกระสุน + ปิง) ถ้ายืนพื้นไม่เอาแกน Y
function Aim.predict(tr, tp, dist, speed)
	local v = tr.AssemblyLinearVelocity
	local hum = tp and tp.Character and tp.Character:FindFirstChildOfClass("Humanoid")
	if hum and hum.FloorMaterial ~= Enum.Material.Air then v = Vector3.new(v.X, 0, v.Z) end
	local ping = 0
	pcall(function() ping = LocalPlayer:GetNetworkPing() end)
	return v * math.clamp(dist / speed + ping, 0, 0.8)
end

-- มีใครที่ไม่ใช่ฆาตกรขวางเส้นยิง origin -> aim ไหม (คนดี/นายอำเภอคนอื่น)
function Aim.blockedByInnocent(origin, aim, except)
	local seg = aim - origin
	local len2 = seg:Dot(seg)
	if len2 < 1 then return false end
	for _, p in ipairs(others()) do
		if p ~= except and roleOf(p) ~= "murder" then
			local r = playerRoot(p)
			if r then
				local c = r.Position + Vector3.new(0, 1, 0)
				local t = (c - origin):Dot(seg) / len2
				if t > 0 and t < 1 and (origin + seg * t - c).Magnitude < 3.2 then return true end
			end
		end
	end
	return false
end

function Aim.findRemote(tool, names)
	local all = tool:GetDescendants()
	for _, n in ipairs(names) do
		for _, d in ipairs(all) do
			if d.Name == n and (d:IsA("RemoteEvent") or d:IsA("RemoteFunction")) then
				return d
			end
		end
	end
	return nil
end

-- รูปแบบอาร์กิวเมนต์ (สลับได้ด้วยปุ่ม): 1 = CFrame,CFrame  2 = CFrame,Vector3  3 = Vector3
function Aim.args(origin, aim)
	local cf = CFrame.new(origin, aim)
	if Shared.shape == 2 then return {cf, aim} end
	if Shared.shape == 3 then return {aim} end
	return {cf, CFrame.new(aim)}
end

-- ส่งคำสั่งปา/ยิงไปที่ aim คืน (สำเร็จไหม, ชื่อวิธีที่ใช้) ผลจริงขึ้นกับเซิร์ฟเวอร์
function Aim.fire(tool, kind, origin, aim)
	if kind == "gun" then
		-- ปืนจริงของเกมยิงผ่าน ShootGun (ค่าเดียวกับที่ปุ่มยิงปกติส่ง: 1, ตำแหน่ง, โทเคน) ชื่อ/โทเคนยังไม่ได้ยืนยันกับเวอร์ชันล่าสุด
		for _, d in ipairs(tool:GetDescendants()) do
			if d.Name == "ShootGun" then
				if d:IsA("RemoteFunction") then
					task.spawn(function() pcall(function() d:InvokeServer(1, aim, "AH2") end) end)
					return true, "ShootGun"
				elseif d:IsA("RemoteEvent") then
					local ok = pcall(function() d:FireServer(1, aim, "AH2") end)
					return ok, "ShootGun"
				end
			end
		end
	end
	local remote = Aim.findRemote(tool, (kind == "gun") and GUN_REMOTES or KNIFE_REMOTES)
	if remote then
		local args = Aim.args(origin, aim)
		if remote:IsA("RemoteEvent") then
			local ok = pcall(function() remote:FireServer(table.unpack(args)) end)
			return ok, remote.Name
		end
		task.spawn(function() pcall(function() remote:InvokeServer(table.unpack(args)) end) end)
		return true, remote.Name
	end
	if kind == "gun" then
		-- ปืนรุ่นใหม่ของเกมใช้ CreateBeam.RemoteFunction (ค่าโทเคน "AH2" ยังไม่ได้ยืนยัน)
		for _, d in ipairs(tool:GetDescendants()) do
			if d:IsA("RemoteFunction") and d.Parent and d.Parent.Name == "CreateBeam" then
				task.spawn(function() pcall(function() d:InvokeServer(1, aim, "AH2") end) end)
				return true, "CreateBeam"
			end
		end
	end
	-- ไม่เจอรีโมท: ล็อคกล้องใส่เป้าชั่วคราวแล้วสั่ง Activate เหมือนกดปกติ
	local bind = "GUINO1_AimOnce"
	pcall(function() RunService:UnbindFromRenderStep(bind) end)
	pcall(function()
		RunService:BindToRenderStep(bind, Enum.RenderPriority.Camera.Value + 1, function()
			local cam = workspace.CurrentCamera
			if cam then cam.CFrame = CFrame.lookAt(cam.CFrame.Position, aim) end
		end)
	end)
	task.wait(0.1)
	local ok = pcall(function() tool:Activate() end)
	task.delay(0.35, function() pcall(function() RunService:UnbindFromRenderStep(bind) end) end)
	return ok, "Activate"
end

-- รายงานรีโมท/สคริปต์ใต้มีดและปืนที่ถืออยู่ (ใช้คัดลอกส่งมาให้แก้ชื่อให้ตรงเกม)
function Aim.report()
	local lines = {}
	for _, nm in ipairs({CFG.KNIFE_TOOL, CFG.GUN_TOOL}) do
		local t = getTool(nm)
		if t then
			lines[#lines + 1] = nm .. " (" .. t.ClassName .. ")"
			for _, d in ipairs(t:GetDescendants()) do
				if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") or d:IsA("BindableEvent") or d:IsA("LocalScript") or d:IsA("Script") then
					lines[#lines + 1] = "  " .. d.ClassName .. " " .. d.Name .. "  <- " .. (d.Parent and d.Parent.Name or "?")
				end
			end
		end
	end
	if #lines == 0 then return nil end
	return table.concat(lines, "\n")
end

local function buildMurder()
	local K = makeKit(Pages.murder)
	local busy = false

	-- แทงด้วยการสัมผัส Handle ของมีดกับตัวเป้าหมาย (ผลขึ้นกับสคริปต์ฝั่งเซิร์ฟเวอร์ของเกม ยังไม่ได้ทดสอบกับเกมจริง)
	local function stab(victim)
		local tool = equipTool(CFG.KNIFE_TOOL)
		if not tool then return false end
		local handle = tool:FindFirstChild("Handle")
		local vroot = playerRoot(victim)
		if not (handle and vroot) then return false end
		pcall(function() tool:Activate() end)
		if fti then
			pcall(fti, handle, vroot, 0)
			pcall(fti, handle, vroot, 1)
		end
		return true
	end

	local setRole = K.status("-", "-")
	onSample(function()
		local r = roleOf(LocalPlayer)
		local c = rgbTag(ROLE_COLOR[r])
		setRole('บทบาทของฉัน: <font color="' .. c .. '">' .. ROLE_NAME[r][1] .. "</font>", 'My role: <font color="' .. c .. '">' .. ROLE_NAME[r][2] .. "</font>")
	end)

	K.section("// ฆาตกร", "// MURDERER")
	K.buttons({
		{"ถือมีด", "Equip knife", function()
			if not equipTool(CFG.KNIFE_TOOL) then toast("ไม่มีมีดในตัว (ต้องเป็นฆาตกร)", "No knife (you must be the murderer)") end
		end},
		{"ฆ่าคนใกล้สุด", "Kill nearest", function()
			local _, hum, root = myParts()
			if not (hum and root) or hum.Health <= 0 then return end
			local best, bd = nil, math.huge
			for _, p in ipairs(others()) do
				local r = playerRoot(p)
				if r then
					local d = (r.Position - root.Position).Magnitude
					if d < bd then best, bd = p, d end
				end
			end
			if not best then toast("ไม่มีเป้าหมาย", "No targets") return end
			local home = root.CFrame
			if not busy then
				busy = true
				task.spawn(function()
					pcall(function()
						equipTool(CFG.KNIFE_TOOL)
						task.wait(0.25)
						local vr = playerRoot(best)
						if vr then warpCF(vr.CFrame * CFrame.new(0, 0, 2)) end
						task.wait(0.1)
						stab(best)
						task.wait(0.2)
						warpCF(home)
					end)
					busy = false
				end)
			end
		end},
		{"ฆ่าทุกคน", "Kill all", function()
			if busy then toast("กำลังทำงานอยู่", "Already running") return end
			local _, hum, root = myParts()
			if not (hum and root) or hum.Health <= 0 then return end
			if not equipTool(CFG.KNIFE_TOOL) then toast("ไม่มีมีดในตัว (ต้องเป็นฆาตกร)", "No knife (you must be the murderer)") return end
			busy = true
			local home = root.CFrame
			task.spawn(function()
				pcall(function()
					task.wait(0.25)
					for _, p in ipairs(others()) do
						if not gui.Parent then break end
						local vr = playerRoot(p)
						if vr then
							warpCF(vr.CFrame * CFrame.new(0, 0, 2))
							task.wait(0.1)
							stab(p)
							task.wait(0.2)
						end
					end
				end)
				warpCF(home)
				busy = false
			end)
		end},
	})

	-- ---------- ปามีดใส่คนใกล้สุด + ปุ่มลอย ----------
	-- ปามีดเรียก RemoteEvent ชื่อ "Throw" ใต้มีด (ถ้าไม่มีจะใช้ Activate แทน)
	-- รูปแบบอาร์กิวเมนต์ของ Throw ยังไม่ได้ยืนยันกับเกมจริง
	-- ปิดทะลุเป็นค่าเริ่มต้น: ทะลุคือส่งจุดปล่อยไปติดตัวเป้า เซิร์ฟเวอร์มักปฏิเสธเพราะไกลจากมือเรา
	local pierce = false
	local lastThrow = 0
	local function throwAtNearest(silent)
		silent = (silent == true)
		if os.clock() - lastThrow < 0.35 then return end
		local tool = equipTool(CFG.KNIFE_TOOL)
		if not tool then
			if not silent then toast("ไม่มีมีดในตัว (ต้องเป็นฆาตกร)", "No knife (you must be the murderer)") end
			return
		end
		-- รอให้มีดอยู่ในมือจริงก่อนปา
		local t0 = os.clock()
		while not (LocalPlayer.Character and LocalPlayer.Character:FindFirstChild(CFG.KNIFE_TOOL)) and os.clock() - t0 < 0.6 do
			task.wait(0.03)
		end
		tool = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild(CFG.KNIFE_TOOL)
		if not tool then return end
		local tr, _, tp, bd = Aim.nearest()
		if not tr then
			if not silent then toast("ไม่มีเป้าหมาย", "No targets") end
			return
		end
		local _, hum, root = myParts()
		if not (hum and root) or hum.Health <= 0 then return end
		lastThrow = os.clock()
		local aim = tr.Position + Aim.predict(tr, tp, bd, 100)
		local dir = aim - root.Position
		dir = (dir.Magnitude > 0.1) and dir.Unit or root.CFrame.LookVector
		local origin = root.Position + Vector3.new(0, 1, 0)
		if pierce then
			origin = aim - dir * 3 -- จุดปล่อยติดเป้าหมาย ไม่มีกำแพงคั่นระหว่างทาง
		end
		local ok, how = Aim.fire(tool, "knife", origin, aim)
		if ok then
			if Shared.onThrow then pcall(Shared.onThrow, root.Position + Vector3.new(0, 1, 0), aim, tp) end
			if not silent then
				toast("ปามีดใส่ " .. tp.DisplayName .. " (" .. how .. ")", "Threw at " .. tp.DisplayName .. " (" .. how .. ")")
			end
		end
	end

	local fgui = nil
	local function setFloatBtn(v)
		if fgui then fgui:Destroy() fgui = nil end
		if not v then return end
		fgui = new("ScreenGui", {Name = "GUINO1_KNIFEBTN", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 50, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}, nil)
		local okH = pcall(function() fgui.Parent = gethui() end)
		if not okH or not fgui.Parent then fgui.Parent = LocalPlayer:WaitForChild("PlayerGui") end
		local b = new("TextButton", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(62, 62), BackgroundColor3 = Color3.fromRGB(16, 16, 20), BackgroundTransparency = 0.05, Text = "🔪", TextSize = 30, Font = Enum.Font.GothamBold, TextColor3 = WHITE, AutoButtonColor = false, ZIndex = 10}, fgui)
		corner(b, 1000) -- ปุ่มกลม
		stroke(b, Color3.fromRGB(255, 70, 70), 0.15, 2)
		glow(b, 2, 140) -- แสงวิ่งรอบขอบแบบธีม ให้ดูพรีเมียมขึ้น
		b.MouseButton1Click:Connect(function()
			sfx("click", nil, 1.6)
			ripple(b, b.AbsoluteSize.X, b.AbsoluteSize.Y, 10)
			tw(b, 0.08, {Size = UDim2.fromOffset(54, 54)})
			task.delay(0.08, function() if b.Parent then tw(b, 0.12, {Size = UDim2.fromOffset(62, 62)}, Enum.EasingStyle.Back) end end)
			task.spawn(throwAtNearest)
		end)
	end

	K.section("// ปามีด", "// KNIFE THROW")
	K.toggle("ปุ่มลอย 🔪 (ขวาจอ) กดแล้วปามีดใส่คนใกล้สุด", "Floating 🔪 button (right side): throw at nearest", false, setFloatBtn)
	K.toggle("ปามีดทะลุ (ปล่อยมีดติดตัวเป้า เซิร์ฟเวอร์อาจปฏิเสธ)", "Pierce throw (release at target; server may reject)", false, function(v) pierce = v end)
	K.buttons({
		{"ปามีดใส่คนใกล้สุดเลย", "Throw at nearest now", function() task.spawn(throwAtNearest) end},
	})
	K.buttons({
		{"รูปแบบคำสั่ง: " .. Shared.shape, "Arg shape: " .. Shared.shape, function(b)
			Shared.shape = (Shared.shape % 3) + 1
			b.Text = ((lang == "TH") and "รูปแบบคำสั่ง: " or "Arg shape: ") .. Shared.shape
			toast("ใช้รูปแบบคำสั่ง " .. Shared.shape .. " (มีดและปืนใช้ร่วมกัน)", "Arg shape " .. Shared.shape .. " (shared by knife and gun)")
		end},
		{"รายงานรีโมท (คัดลอก)", "Remote report (copy)", function()
			local rpt = Aim.report()
			if rpt then
				copyToast(rpt, "คัดลอกรายงานรีโมทแล้ว ส่งมาให้ดูได้", "Remote report copied")
			else
				toast("ต้องมีมีดหรือปืนในตัวก่อน", "You need the knife or gun first")
			end
		end},
	})

	-- ออโต้ปามีดต่อเนื่อง
	local autoPierceTok = 0
	K.toggle("ออโต้ปามีด (ปาต่อเนื่องใส่คนใกล้สุด)", "Auto throw (continuous, nearest target)", false, function(v)
		autoPierceTok = autoPierceTok + 1
		if not v then return end
		local my = autoPierceTok
		task.spawn(function()
			while autoPierceTok == my and gui.Parent do
				pcall(throwAtNearest, true)
				task.wait(0.4)
			end
		end)
	end)

	K.status("ปามีด: หาคนใกล้สุดแล้วส่งคำสั่งผ่านรีโมทของมีด (ไล่ชื่อ KnifeThrown / Throw ...) ถ้าไม่เจอรีโมทจะเล็งกล้องแล้วสั่ง Activate ถ้ายังไม่ปา ลองกดปุ่ม รูปแบบคำสั่ง สลับ 1-2-3 หรือกด รายงานรีโมท แล้วส่งข้อความที่คัดลอกมาให้แก้ ผลจริงขึ้นกับเซิร์ฟเวอร์ ยังไม่ได้ทดสอบกับเกมจริง", "Throw: picks the nearest player and fires the knife's remote (tries KnifeThrown / Throw ...). With no remote it aims the camera and calls Activate. If nothing is thrown, cycle the arg shape 1-2-3 or copy the remote report and send it over. The server decides the result. Not tested against the live game", 72)
	onCleanup(function()
		autoPierceTok = autoPierceTok + 1
		if fgui then fgui:Destroy() fgui = nil end
	end)
end

-- ===================== นายอำเภอ =====================
local function buildSheriff()
	local K = makeKit(Pages.sheriff)
	local busy = false
	local autoTok = 0
	local aimOn = false
	local aimRate = 12 -- ความเร็วล็อค (ต่อวินาที) ยิ่งมากยิ่งล็อคเร็ว
	local AIM_NAME = "GUINO1_AimLock"

	local function findGunDrop() return workspace:FindFirstChild(CFG.GUNDROP, true) end
	local function grabGun()
		if busy then return end
		local d = findGunDrop()
		local pos = d and instPos(d)
		if not pos then
			toast("ไม่มีปืนตกอยู่", "No dropped gun")
			return
		end
		local _, hum, root = myParts()
		if not (hum and root) or hum.Health <= 0 then return end
		busy = true
		local home = root.CFrame
		task.spawn(function()
			pcall(function()
				warpCF(CFrame.new(pos + Vector3.new(0, 2, 0)))
				local part = d:IsA("BasePart") and d or d:FindFirstChildWhichIsA("BasePart", true)
				if fti and part then
					pcall(fti, root, part, 0)
					pcall(fti, root, part, 1)
				end
				task.wait(0.4)
				warpCF(home)
			end)
			busy = false
		end)
	end

	-- ---------- ยิงใส่ฆาตกร (ปุ่มลอย 🔫 + ออโต้ยิง) ----------
	local autoShootTok = 0
	local shootFgui = nil
	local lastShot = 0

	local function waitHeld(name, maxT)
		local t0 = os.clock()
		while os.clock() - t0 < maxT do
			local ch = LocalPlayer.Character
			local t = ch and ch:FindFirstChild(name)
			if t then return t end
			task.wait(0.03)
		end
		return nil
	end

	local onlyMurder = false -- ปิด = ยิงคนใกล้สุด / เปิด = ยิงเฉพาะฆาตกร
	local safeShoot = true   -- เปิด = ยิงเฉพาะฆาตกร ไม่มีวันยิงคนดี (ทับค่า onlyMurder)
	local silentAim = true   -- เล็งนำเป้าหมายที่ขยับ (คำนวณจากความเร็ว + ปิง) ไม่หมุนกล้อง
	local wallbang = false   -- ปล่อยกระสุนจากจุดติดตัวเป้าหมาย ไม่มีกำแพงคั่น (เซิร์ฟเวอร์อาจปฏิเสธ)

	-- ยิงหนึ่งนัด คืน true ถ้าส่งคำสั่งยิงแล้ว (ผลจริงขึ้นกับเซิร์ฟเวอร์)
	local function shootNearest(silent)
		if os.clock() - lastShot < 0.3 then return false end
		local _, myHum, myRoot = myParts()
		if not (myHum and myRoot) or myHum.Health <= 0 then return false end
		if not equipTool(CFG.GUN_TOOL) then
			if not silent then toast("ไม่มีปืนในตัว", "No gun in inventory") end
			return false
		end
		local tool = waitHeld(CFG.GUN_TOOL, 0.6) -- รอให้ปืนอยู่ในมือจริงก่อนยิง
		if not tool then return false end
		local tr, tp
		if onlyMurder or safeShoot then
			local m = findRolePlayer("murder")
			if m then tr = playerRoot(m) tp = m end
		else
			local r, _, p = Aim.nearest()
			tr, tp = r, p
		end
		if not (tr and tp) then
			if not silent then toast("ไม่มีเป้าหมาย", "No target") end
			return false
		end
		lastShot = os.clock()
		local head = tp.Character and tp.Character:FindFirstChild("Head")
		local aim = (head and head.Position) or (tr.Position + Vector3.new(0, 1.5, 0))
		local origin = myRoot.Position + Vector3.new(0, 1.5, 0)
		if silentAim then aim = aim + Aim.predict(tr, tp, (aim - origin).Magnitude, 200) end
		if wallbang then
			local d = aim - origin
			if d.Magnitude > 4 then origin = aim - d.Unit * 3 end -- จุดปล่อยติดเป้า ไม่มีกำแพงคั่น
		end
		-- ห้ามยิงถ้ามีคนที่ไม่ใช่ฆาตกรยืนขวางเส้นยิง (กันกระสุนโดนคนดี)
		if safeShoot and Aim.blockedByInnocent(origin, aim, tp) then
			lastShot = 0
			if not silent then toast("มีคนดีขวางเส้นยิง ไม่ยิง", "Innocent in the line of fire, not shooting") end
			return false
		end
		if not silentAim then
			pcall(function() myRoot.CFrame = CFrame.lookAt(myRoot.Position, Vector3.new(aim.X, myRoot.Position.Y, aim.Z)) end)
		end
		local ok, how = Aim.fire(tool, "gun", origin, aim)
		if ok then
			if Shared.onShoot then pcall(Shared.onShoot, origin, aim, tp) end
			if not silent then
				toast("ยิงใส่ " .. tp.DisplayName .. " (" .. how .. ")", "Shot at " .. tp.DisplayName .. " (" .. how .. ")")
			end
		end
		return ok
	end

	local function setShootBtn(v)
		if shootFgui then shootFgui:Destroy() shootFgui = nil end
		if not v then return end
		shootFgui = new("ScreenGui", {Name = "GUINO1_SHOOTBTN", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 51, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}, nil)
		local okSH = pcall(function() shootFgui.Parent = gethui() end)
		if not okSH or not shootFgui.Parent then shootFgui.Parent = LocalPlayer:WaitForChild("PlayerGui") end
		local sb = new("TextButton", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -90, 0.5, 0), Size = UDim2.fromOffset(62, 62), BackgroundColor3 = Color3.fromRGB(16, 16, 20), BackgroundTransparency = 0.05, Text = "🔫", TextSize = 30, Font = Enum.Font.GothamBold, TextColor3 = WHITE, AutoButtonColor = false, ZIndex = 10}, shootFgui)
		corner(sb, 1000) -- ปุ่มกลม
		stroke(sb, Color3.fromRGB(80, 180, 255), 0.15, 2)
		glow(sb, 2, 140)
		sb.MouseButton1Click:Connect(function()
			sfx("click", nil, 1.6)
			ripple(sb, sb.AbsoluteSize.X, sb.AbsoluteSize.Y, 10)
			tw(sb, 0.08, {Size = UDim2.fromOffset(54, 54)})
			task.delay(0.08, function() if sb.Parent then tw(sb, 0.12, {Size = UDim2.fromOffset(62, 62)}, Enum.EasingStyle.Back) end end)
			task.spawn(shootNearest)
		end)
	end

	K.section("// ยิงฆาตกร", "// SHOOT MURDERER")
	K.toggle("ปุ่มลอย 🔫 (ขวาจอ) กดแล้วยิงฆาตกร", "Floating 🔫 button: shoot the murderer", false, setShootBtn)
	K.toggle("ยิงอัตโนมัติ (ยิงเฉพาะฆาตกร)", "Auto shoot (murderer only)", false, function(v)
		autoShootTok = autoShootTok + 1
		if not v then return end
		local my = autoShootTok
		task.spawn(function()
			while autoShootTok == my and gui.Parent do
				pcall(shootNearest, true)
				task.wait(0.5)
			end
		end)
	end)

	onCleanup(function()
		autoTok = autoTok + 1
		autoShootTok = autoShootTok + 1
		if shootFgui then shootFgui:Destroy() shootFgui = nil end
		pcall(function() RunService:UnbindFromRenderStep(AIM_NAME) end)
	end)
end

-- ===================== ฟาร์ม =====================
local function buildFarm()
	local K = makeKit(Pages.farm)
	local speed = 20          -- ความเร็วเริ่มต้นของฟาร์มลอย (studs/วินาที)
	local capN = 40           -- จำนวนเหรียญที่จะเก็บต่อรอบของฟาร์มเร็ว (ปรับตามความจุกระเป๋าของเรา)
	local warpDelay = 0.45    -- หน่วงระหว่างวาร์ปแต่ละเหรียญของฟาร์มเร็ว (ยิ่งช้ายิ่งเสี่ยงน้อย)
	local noclipOn = true
	local floatHeld = false
	local floatFarmOn = false
	local fastTok = 0
	local fastBusy = false

	local function coinList()
		local out = {}
		local cc = findCoinContainer()
		if cc then
			for _, c in ipairs(cc:GetDescendants()) do
				if c.Name == CFG.COIN and c:IsA("BasePart") then out[#out + 1] = c end
			end
		end
		return out
	end
	local col = makeCollector(coinList, function() return speed end, 1.0)

	local setInfo = K.status("-", "-")
	local fastInfo = nil
	onSample(function()
		if fastInfo then
			setInfo(fastInfo[1], fastInfo[2])
			return
		end
		setInfo(
			string.format("ไปถึงเหรียญแล้ว %d  •  เหรียญที่เห็นตอนนี้ %d", col.count, col.seen()),
			string.format("Reached %d coins  •  Coins visible now %d", col.count, col.seen())
		)
	end)

	local function holdOn()
		if noclipOn and not floatHeld then
			Float.acquire()
			floatHeld = true
		end
	end
	local function holdOff()
		if floatHeld then
			Float.release()
			floatHeld = false
		end
	end

	-- ---------- ป้องกันการโดนเตะ (เปิดไว้เป็นค่าเริ่มต้น) ----------
	K.section("// ป้องกันการโดนเตะ", "// KICK PROTECTION")
	local setGuard = K.status("", "", 48)
	local function refreshGuard()
		local th, en = Guard.text()
		setGuard(th, en)
	end
	Guard.setOn(true)
	K.toggle("ป้องกันการโดนเตะ", "Kick protection", true, function(v)
		Guard.setOn(v)
		refreshGuard()
	end)
	refreshGuard()

	-- ---------- ฟาร์มลอยเก็บเหรียญ ----------
	K.section("// ฟาร์มเหรียญ (ลอยไปเก็บ ทะลุทุกอย่าง)", "// COIN FARM (float to coins, noclip)")
	K.toggle("ฟาร์มเหรียญอัตโนมัติ", "Auto coin farm", false, function(v)
		floatFarmOn = v
		Guard.farm = v or fastBusy
		if v then
			fastInfo = nil
			if fastBusy then
				fastTok = fastTok + 1 -- หยุดฟาร์มเร็วก่อน
			end
			holdOn()
			col.start()
		else
			col.stop()
			if not fastBusy then holdOff() end
		end
	end)
	K.toggle("ทะลุทุกอย่างตอนลอยเก็บเหรียญ", "Noclip while collecting", true, function(v)
		noclipOn = v
		if not v then
			holdOff()
		elseif floatFarmOn or fastBusy then
			holdOn()
		end
	end)
	K.slider("ความเร็วเคลื่อนที่ (studs/วินาที)", "Move speed (studs/s)", 10, 120, speed, function(v) return string.format("%d", math.floor(v + 0.5)) end, function(v) speed = v end)
	K.buttons({
		{"รีเซ็ตตัวนับ", "Reset counter", function() col.resetCount() fastInfo = nil end},
	})

	-- ---------- ฟาร์มเร็ว: วาร์ปเก็บเหรียญจนครบแล้วหยุด ----------
	K.section("// ฟาร์มเร็ว (วาร์ปเก็บจนครบ)", "// FAST FARM (warp until full)")
	K.slider("จำนวนเหรียญที่จะเก็บ", "Coins to collect", 5, 60, capN, function(v) return string.format("%d", math.floor(v + 0.5)) end, function(v) capN = math.floor(v + 0.5) end)
	K.slider("หน่วงระหว่างเหรียญ (วินาที)", "Delay between coins (s)", 0.2, 1.2, warpDelay, function(v) return string.format("%.2f s", v) end, function(v) warpDelay = v end)

	local fastToggle = nil
	local function stopFast()
		fastTok = fastTok + 1
	end
	local function startFast()
		local _, hum0, root0 = myParts()
		if not (hum0 and root0) or hum0.Health <= 0 then
			toast("ตัวละครยังไม่พร้อม", "Character not ready")
			if fastToggle then fastToggle.set(false) end
			return
		end
		if #coinList() == 0 then
			toast("ยังไม่มีเหรียญในแมพ (รอรอบเริ่มก่อน)", "No coins in the map yet (wait for a round)")
			if fastToggle then fastToggle.set(false) end
			return
		end
		-- ฟาร์มลอยกับฟาร์มเร็วไม่รันพร้อมกัน
		col.stop()
		floatFarmOn = false
		fastBusy = true
		Guard.farm = true
		fastTok = fastTok + 1
		local my = fastTok
		Guard.setOn(true)
		refreshGuard()
		holdOn()
		local home = root0.CFrame
		task.spawn(function()
			local touched, goneN, evN = 0, 0, 0
			local why = "full"
			-- นับจากเหตุการณ์ของเกมถ้ามี (ReplicatedStorage.Insight.CoinCollected) ไม่งั้นนับจากเหรียญที่หายไปจากแมพ
			local evConn = nil
			pcall(function()
				local ins = game:GetService("ReplicatedStorage"):FindFirstChild("Insight")
				local be = ins and ins:FindFirstChild("CoinCollected")
				if be and be:IsA("BindableEvent") then
					evConn = be.Event:Connect(function() evN = evN + 1 end)
				end
			end)
			local function collected() return math.max(evN, goneN) end
			local function show()
				fastInfo = {
					string.format("ฟาร์มเร็ว: เก็บได้ %d/%d เหรียญ (แตะแล้ว %d)", collected(), capN, touched),
					string.format("Fast farm: collected %d/%d coins (touched %d)", collected(), capN, touched),
				}
				setInfo(fastInfo[1], fastInfo[2])
			end
			show()
			pcall(function()
				local seen = setmetatable({}, {__mode = "k"})
				while true do
					if fastTok ~= my or not gui.Parent then why = "stop" break end
					if collected() >= capN then why = "full" break end
					if touched >= capN + 20 then why = "limit" break end
					local _, hum, root = myParts()
					if not (root and hum and hum.Health > 0) then why = "dead" break end
					local best, bd = nil, math.huge
					for _, c in ipairs(coinList()) do
						if c.Parent and not seen[c] then
							local d = (c.Position - root.Position).Magnitude
							if d < bd then best, bd = c, d end
						end
					end
					if not best then why = "empty" break end
					seen[best] = true
					root.AssemblyLinearVelocity = Vector3.zero
					root.CFrame = CFrame.new(best.Position)
					if fti then
						pcall(fti, root, best, 0)
						pcall(fti, root, best, 1)
					end
					touched = touched + 1
					task.wait(warpDelay)
					if not best.Parent or not best:IsDescendantOf(workspace) then goneN = goneN + 1 end
					show()
				end
			end)
			if evConn then evConn:Disconnect() end
			-- กลับที่เดิม (ถ้ายังมีชีวิต) แล้วคืนสถานะ
			local _, hum, root = myParts()
			if root and hum and hum.Health > 0 then
				root.AssemblyLinearVelocity = Vector3.zero
				root.CFrame = home
			end
			if not floatFarmOn then holdOff() end
			fastBusy = false
			Guard.farm = floatFarmOn
			if fastToggle then fastToggle.set(false) end
			local msg = {
				full = {"ฟาร์มเร็วเสร็จ: เก็บครบ %d เหรียญ", "Fast farm done: collected %d coins"},
				limit = {"ฟาร์มเร็วหยุด: แตะเกินกำหนดแล้วแต่นับได้ %d (ยอดนับอาจไม่ตรง ลองลดจำนวนเหรียญ)", "Fast farm stopped: touch limit reached, counted %d (count may be off)"},
				empty = {"ฟาร์มเร็วหยุด: ไม่มีเหรียญเหลือในแมพ (เก็บได้ %d)", "Fast farm stopped: no coins left (collected %d)"},
				stop = {"ปิดฟาร์มเร็วแล้ว (เก็บได้ %d)", "Fast farm off (collected %d)"},
				dead = {"ฟาร์มเร็วหยุด: ตัวละครตาย (เก็บได้ %d)", "Fast farm stopped: character died (collected %d)"},
			}
			local m = msg[why] or msg.full
			fastInfo = {string.format(m[1], collected()), string.format(m[2], collected())}
			setInfo(fastInfo[1], fastInfo[2])
		end)
	end
	fastToggle = K.toggle("ฟาร์มเร็ว (วาร์ปเก็บจนครบแล้วปิดเอง)", "Fast farm (warp until full, then turns off)", false, function(v)
		if v then
			if fastBusy then return end
			startFast()
		else
			stopFast()
		end
	end)
	K.status("เปิดแล้วจะโชว์ว่าเก็บได้กี่เหรียญ ถ้าความจุกระเป๋าไม่ใช่ 40 ให้ปรับสไลเดอร์ เก็บครบแล้วสวิตช์ปิดเอง และพากลับจุดเดิม", "Shows how many coins were collected. If your bag is not 40, adjust the slider. When full it switches off and returns you to the start point", 48)
	K.status("ต้องมีรอบเล่นที่แมพโหลดแล้ว (หาเหรียญจากโฟลเดอร์ " .. CFG.COIN_CONTAINER .. ")", "Needs a round with a loaded map (coins are read from the " .. CFG.COIN_CONTAINER .. " folder)", 34)

	onCleanup(function()
		fastTok = fastTok + 1
		Guard.farm = false
		col.stop()
		holdOff()
	end)
end

-- ===================== อีเวนท์ =====================
local function buildEvent()
	local K = makeKit(Pages.event)
	local speed = 60
	local pattern = "Candy" -- ค่าเริ่มต้นเป็นแค่ชื่อที่เดา ใช้ปุ่มสแกนเพื่อดูชื่อจริงของไอเทมอีเวนท์ในแมพแล้วแก้ช่องกรอก

	local function isOtherCharPart(o)
		local m = o:FindFirstAncestorOfClass("Model")
		return m ~= nil and Players:GetPlayerFromCharacter(m) ~= nil
	end

	local col = makeCollector(function()
		local out = {}
		local pat = pattern:lower()
		if pat == "" then return out end
		for _, o in ipairs(workspace:GetDescendants()) do
			if o:IsA("BasePart") and o.Name:lower():find(pat, 1, true) and not isOtherCharPart(o) then
				out[#out + 1] = o
			end
		end
		return out
	end, function() return speed end, 2.5)

	local setInfo = K.status("-", "-")
	onSample(function()
		setInfo(
			string.format("ไปถึงแล้ว %d  •  ไอเทมที่เห็นตอนนี้ %d", col.count, col.seen()),
			string.format("Reached %d  •  Items visible now %d", col.count, col.seen())
		)
	end)

	K.section("// เก็บไอเทมอีเวนท์", "// EVENT COLLECTOR")
	K.input("ชื่อไอเทมที่จะเก็บ (ตรงบางส่วนก็ได้)", "Item name to collect (partial match ok)", pattern, "Candy", function(txt)
		pattern = (txt or ""):gsub("^%s+", ""):gsub("%s+$", "")
	end)
	K.toggle("เก็บอัตโนมัติ", "Auto collect", false, function(v)
		if v then col.start() else col.stop() end
	end)
	K.slider("ความเร็วเคลื่อนที่ (studs/วินาที)", "Move speed (studs/s)", 20, 120, speed, function(v) return string.format("%d", math.floor(v + 0.5)) end, function(v) speed = v end)

	local setScan = K.status("กด สแกน เพื่อดูชื่อวัตถุที่แตะแล้วเกิดผลในแมพ", "Press Scan to list touchable objects in the map", 46)
	K.buttons({
		{"สแกนชื่อไอเทม", "Scan item names", function()
			local counts = {}
			for _, o in ipairs(workspace:GetDescendants()) do
				if o:IsA("BasePart") and o:FindFirstChildOfClass("TouchInterest") and not isOtherCharPart(o) then
					counts[o.Name] = (counts[o.Name] or 0) + 1
				end
			end
			local arr = {}
			for n, c in pairs(counts) do arr[#arr + 1] = {n, c} end
			table.sort(arr, function(a, b) return a[2] > b[2] end)
			if #arr == 0 then
				setScan("ไม่พบวัตถุที่มี TouchInterest", "No parts with TouchInterest found")
				return
			end
			local parts = {}
			for i = 1, math.min(6, #arr) do parts[i] = esc(arr[i][1]) .. " x" .. arr[i][2] end
			local s = table.concat(parts, ", ")
			setScan("พบ: " .. s, "Found: " .. s)
		end},
		{"รีเซ็ตตัวนับ", "Reset counter", function() col.resetCount() end},
	})
end

-- ===================== เพลง =====================
local function buildMusic()
	local K = makeKit(Pages.music)
	local snd = SoundService:FindFirstChild("GUINO1_Music")
	if not snd then snd = new("Sound", {Name = "GUINO1_Music", Volume = 0.5, Looped = false}, SoundService) end
	local playTok = 0
	local setStatus = K.status("ยังไม่ได้เลือกเพลง", "No track selected")

	-- เพลงที่ให้มา (ไอดีเสียง)
	local PLAYLIST = {
		"84944985070181", "87570666848900", "82746224492420", "71393805905055",
		"75688616622595", "135609653444873", "93699644879957", "110398343528156",
		"138863509657081", "115440201770223", "128048502331483", "135321902579514",
		"131465489873214",
	}
	local curIdx = nil      -- ตำแหน่งในลิสต์ที่กำลังเล่น (nil = เล่นจากช่องกรอกไอดี)
	local autoNext = true
	local failStreak = 0
	local names = {}
	local rows = {}

	local function label(i)
		return string.format("%d. %s", i, names[i] or PLAYLIST[i])
	end
	local function refreshRows()
		for i, r in ipairs(rows) do
			r.Text = ((i == curIdx) and "> " or "") .. label(i)
			r.TextColor3 = (i == curIdx) and ACCENT or WHITE
		end
	end

	K.section("// เครื่องเล่นเพลง (ได้ยินแค่เรา)", "// MUSIC PLAYER (only you hear it)")
	local tb = K.input("ไอดีเพลง (ตัวเลข หรือ rbxassetid://...)", "Audio ID (number or rbxassetid://...)", "", "123456789", function() end)

	local playId
	local function nextTrack(d)
		local n = #PLAYLIST
		if n == 0 then return end
		local i = curIdx or ((d > 0) and 0 or (n + 1))
		i = ((i - 1 + d) % n) + 1
		playId(PLAYLIST[i], i)
	end

	function playId(id, idx)
		playTok = playTok + 1
		local my = playTok
		curIdx = idx
		refreshRows()
		snd:Stop()
		snd.SoundId = "rbxassetid://" .. id
		snd.TimePosition = 0
		snd:Play()
		setStatus("กำลังโหลด " .. id .. " ...", "Loading " .. id .. " ...")
		task.spawn(function()
			local name = names[idx or 0] or id
			if not names[idx or 0] then
				pcall(function()
					local info = game:GetService("MarketplaceService"):GetProductInfo(tonumber(id))
					if info and info.Name then name = info.Name end
				end)
				if idx then
					names[idx] = name
					refreshRows()
				end
			end
			local t0 = os.clock()
			while my == playTok and not snd.IsLoaded and os.clock() - t0 < 6 do task.wait(0.2) end
			if my ~= playTok then return end
			if snd.IsLoaded and snd.TimeLength > 0 then
				failStreak = 0
				local pos = idx and string.format(" (%d/%d)", idx, #PLAYLIST) or ""
				setStatus("กำลังเล่น: " .. esc(name) .. pos, "Playing: " .. esc(name) .. pos)
			else
				setStatus("โหลดเสียงไม่ได้ (ไอดีผิด หรือเสียงนี้เล่นไม่ได้)", "Could not load audio (bad ID or not playable)")
				-- เพลงในลิสต์เสีย: ข้ามไปเพลงถัดไป (ไม่เกินจำนวนเพลง กันวนไม่รู้จบ)
				if idx and autoNext then
					failStreak = failStreak + 1
					if failStreak < #PLAYLIST then
						task.wait(0.5)
						if my == playTok then nextTrack(1) end
					end
				end
			end
		end)
	end

	local function playFromBox()
		local id = tostring(tb.Text or ""):match("%d+")
		if not id then
			toast("ใส่ไอดีเพลงเป็นตัวเลขก่อน", "Enter a numeric audio ID first")
			return
		end
		failStreak = 0
		local idx = table.find(PLAYLIST, id)
		playId(id, idx)
	end

	K.buttons({
		{"เล่นไอดีนี้", "Play this ID", playFromBox},
		{"หยุดชั่วคราว/เล่นต่อ", "Pause/Resume", function()
			if snd.IsPaused then snd:Resume() elseif snd.IsPlaying then snd:Pause() end
		end},
	})
	K.buttons({
		{"ย้อนกลับ", "Previous", function()
			failStreak = 0
			nextTrack(-1)
		end},
		{"ถัดไป", "Next", function()
			failStreak = 0
			nextTrack(1)
		end},
		{"ปิดเพลง", "Stop", function()
			playTok = playTok + 1
			curIdx = nil
			snd:Stop()
			refreshRows()
			setStatus("ปิดเพลงแล้ว", "Stopped")
		end},
	})
	K.slider("ความดัง", "Volume", 0, 1, snd.Volume, function(v) return math.floor(v * 100 + 0.5) .. "%" end, function(v) snd.Volume = v end)
	K.slider("ความเร็วเพลง", "Playback speed", 0.5, 2, 1, function(v) return string.format("x%.2f", v) end, function(v) snd.PlaybackSpeed = v end)
	K.toggle("เล่นวนเพลงเดิม", "Loop current track", snd.Looped, function(v) snd.Looped = v end)
	K.toggle("จบเพลงแล้วเล่นถัดไปอัตโนมัติ", "Auto-play next when a track ends", true, function(v) autoNext = v end)

	-- รายการเพลงที่ให้มา: แตะเพื่อเล่น
	K.section("// เพลงที่ให้มา", "// PLAYLIST")
	local box = K.container()
	for i, id in ipairs(PLAYLIST) do
		local card = mkCard(box, 36, i)
		local lb = new("TextLabel", {Position = UDim2.fromOffset(10, 0), Size = UDim2.fromOffset(290, 36), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = label(i), ZIndex = 6}, card)
		rows[i] = lb
		local b = new("TextButton", {Position = UDim2.fromOffset(306, 5), Size = UDim2.fromOffset(70, 26), BackgroundColor3 = Color3.fromRGB(32, 32, 32), BackgroundTransparency = 0.15, Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = WHITE, AutoButtonColor = false, ZIndex = 6}, card)
		corner(b, 8)
		stroke(b, Color3.fromRGB(110, 110, 110), 0.4, 1)
		fxFlat(b, Color3.fromRGB(58, 58, 58))
		tr(b, "เล่น", "Play")
		b.MouseButton1Click:Connect(function()
			sfx("click", nil, 1.6)
			failStreak = 0
			tb.Text = id
			playId(id, i)
		end)
	end

	-- ดึงชื่อเพลงมาโชว์ในรายการทีละเพลง (ไม่บล็อกหน้าจอ)
	task.spawn(function()
		for i, id in ipairs(PLAYLIST) do
			if not gui.Parent then return end
			pcall(function()
				local info = game:GetService("MarketplaceService"):GetProductInfo(tonumber(id))
				if info and info.Name then names[i] = info.Name end
			end)
			refreshRows()
			task.wait(0.15)
		end
	end)

	local endedConn = snd.Ended:Connect(function()
		if autoNext and curIdx and not snd.Looped then
			failStreak = 0
			nextTrack(1)
		end
	end)
	onCleanup(function()
		endedConn:Disconnect()
		playTok = playTok + 1
		snd:Destroy()
	end)
end

-- ===================== ของตกแต่ง (เห็นเฉพาะในเครื่องเรา) =====================
local function buildDecor()
	local K = makeKit(Pages.decor)
	local legOnly = false
	local trailOn, auraOn = false, false
	local origColor = setmetatable({}, {__mode = "k"})
	local origMat = setmetatable({}, {__mode = "k"})
	local extras = {}

	-- ---------- หัวหาย / ขาหาย (ซ่อนเฉพาะในเครื่องเรา) ----------
	local hideHead, hideLegs = false, false
	local origTrans = setmetatable({}, {__mode = "k"})
	local HEAD_ATT = {HatAttachment = true, HairAttachment = true, FaceFrontAttachment = true, FaceCenterAttachment = true}
	local LEG_ATT = {RightFootAttachment = true} -- เฉพาะขาขวา
	local LEG_NAMES = {
		LeftUpperLeg = true, LeftLowerLeg = true, LeftFoot = true,
		RightUpperLeg = true, RightLowerLeg = true, RightFoot = true,
		["Left Leg"] = true, ["Right Leg"] = true, -- R6
	}
	local function setT(part, t)
		if origTrans[part] == nil then origTrans[part] = part.Transparency end
		if part.Transparency ~= t then part.Transparency = t end
	end
	local function accAttachedTo(acc, set)
		local h = acc:FindFirstChild("Handle")
		if not (h and h:IsA("BasePart")) then return nil end
		for _, a in ipairs(h:GetChildren()) do
			if a:IsA("Attachment") and set[a.Name] then return h end
		end
		return nil
	end
	local function applyHide()
		local ch = LocalPlayer.Character
		if not ch then return end
		local head = ch:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			setT(head, hideHead and 1 or (origTrans[head] or 0))
			for _, d in ipairs(head:GetChildren()) do
				if d:IsA("Decal") or d:IsA("Texture") then
					if origTrans[d] == nil then origTrans[d] = d.Transparency end
					d.Transparency = hideHead and 1 or origTrans[d]
				end
			end
		end
		for _, o in ipairs(ch:GetChildren()) do
			if o:IsA("BasePart") and isLegName(o.Name, "right") then
				setT(o, hideLegs and 1 or (origTrans[o] or 0))
			elseif o:IsA("Accessory") then
				local hh = accAttachedTo(o, HEAD_ATT)
				if hh then setT(hh, hideHead and 1 or (origTrans[hh] or 0)) end
				local hl = accAttachedTo(o, LEG_ATT)
				if hl then setT(hl, hideLegs and 1 or (origTrans[hl] or 0)) end
			end
		end
	end
	local hideConn
	local function syncHide()
		if (hideHead or hideLegs) and not hideConn then
			hideConn = RunService.Heartbeat:Connect(function() pcall(applyHide) end)
		elseif not (hideHead or hideLegs) then
			if hideConn then hideConn:Disconnect() hideConn = nil end
			pcall(applyHide) -- คืนค่าเดิมให้ครบหนึ่งรอบ
		end
	end

	local function bodyParts()
		local out = {}
		local ch = LocalPlayer.Character
		if not ch then return out end
		for _, p in ipairs(ch:GetChildren()) do
			if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
				if not legOnly or p.Name:find("Leg") or p.Name:find("Foot") then out[#out + 1] = p end
			end
		end
		return out
	end
	local function paint(color)
		for _, p in ipairs(bodyParts()) do
			if origColor[p] == nil then origColor[p] = p.Color end
			p.Color = color
		end
	end
	local function setMat(mat)
		for _, p in ipairs(bodyParts()) do
			if origMat[p] == nil then origMat[p] = p.Material end
			p.Material = mat
		end
	end
	local function resetLook()
		for p, c in pairs(origColor) do
			if p.Parent then p.Color = c end
		end
		for p, m in pairs(origMat) do
			if p.Parent then p.Material = m end
		end
		origColor = setmetatable({}, {__mode = "k"})
		origMat = setmetatable({}, {__mode = "k"})
	end

	local function rainbow()
		local keys = {}
		for i = 0, 6 do keys[#keys + 1] = ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6, 0.85, 1)) end
		return ColorSequence.new(keys)
	end
	local function clearExtras()
		for _, o in ipairs(extras) do pcall(function() o:Destroy() end) end
		extras = {}
	end
	local function applyExtras()
		clearExtras()
		local _, _, root = myParts()
		if not root then return end
		if trailOn then
			local a0 = Instance.new("Attachment")
			a0.Name = "GUINO1_T0"
			a0.Position = Vector3.new(0, 1.2, 0)
			a0.Parent = root
			local a1 = Instance.new("Attachment")
			a1.Name = "GUINO1_T1"
			a1.Position = Vector3.new(0, -1.2, 0)
			a1.Parent = root
			local trail = Instance.new("Trail")
			trail.Name = "GUINO1_Trail"
			trail.Attachment0 = a0
			trail.Attachment1 = a1
			trail.Lifetime = 0.7
			trail.LightEmission = 1
			trail.Color = rainbow()
			trail.Transparency = NumberSequence.new(0.1, 1)
			trail.Parent = root
			extras[#extras + 1] = a0
			extras[#extras + 1] = a1
			extras[#extras + 1] = trail
		end
		if auraOn then
			local pe = Instance.new("ParticleEmitter")
			pe.Name = "GUINO1_Aura"
			pe.Rate = 25
			pe.Lifetime = NumberRange.new(0.8, 1.4)
			pe.Speed = NumberRange.new(1, 3)
			pe.SpreadAngle = Vector2.new(180, 180)
			pe.LightEmission = 1
			pe.Size = NumberSequence.new(0.6, 0)
			pe.Color = rainbow()
			pe.Parent = root
			extras[#extras + 1] = pe
		end
	end
	local connChar = LocalPlayer.CharacterAdded:Connect(function()
		task.wait(1)
		if trailOn or auraOn then applyExtras() end
	end)
	onCleanup(function()
		connChar:Disconnect()
		clearExtras()
		hideHead, hideLegs = false, false
		if hideConn then hideConn:Disconnect() hideConn = nil end
		pcall(applyHide)
	end)

	K.status("การตกแต่งนี้เห็นเฉพาะในเครื่องเรา คนอื่นไม่เห็น", "These cosmetics are local: only you can see them", 34)

	K.section("// ซ่อนส่วนของตัว", "// HIDE BODY PARTS")
	K.toggle("หัวหาย (ซ่อนหัว + หมวก/ผม/หน้า)", "Headless (hide head + hats/hair/face)", false, function(v)
		hideHead = v
		syncHide()
	end)
	K.toggle("ขาหายข้างขวา (ซ่อนเฉพาะขาขวา)", "Legless right only (hide right leg)", false, function(v)
		hideLegs = v
		syncHide()
	end)

	K.section("// สีตัวละคร", "// BODY COLOR")
	K.toggle("ย้อมเฉพาะขา", "Legs only", false, function(v) legOnly = v end)
	K.buttons({
		{"แดง", "Red", function() paint(Color3.fromRGB(255, 50, 50)) end},
		{"น้ำเงิน", "Blue", function() paint(Color3.fromRGB(50, 120, 255)) end},
		{"เขียว", "Green", function() paint(Color3.fromRGB(50, 220, 90)) end},
		{"ทอง", "Gold", function() paint(Color3.fromRGB(255, 200, 60)) end},
	})
	K.buttons({
		{"ชมพู", "Pink", function() paint(Color3.fromRGB(255, 120, 200)) end},
		{"ม่วง", "Purple", function() paint(Color3.fromRGB(165, 110, 255)) end},
		{"ขาว", "White", function() paint(Color3.fromRGB(240, 240, 240)) end},
		{"ดำ", "Black", function() paint(Color3.fromRGB(20, 20, 20)) end},
	})

	K.section("// วัสดุ", "// MATERIAL")
	K.buttons({
		{"นีออน", "Neon", function() setMat(Enum.Material.Neon) end},
		{"กระจก", "Glass", function() setMat(Enum.Material.Glass) end},
		{"โฟร์สฟิลด์", "ForceField", function() setMat(Enum.Material.ForceField) end},
		{"คืนค่าเดิม", "Reset look", function() resetLook() end},
	})

	K.section("// เอฟเฟกต์", "// EFFECTS")
	K.toggle("รอยลากสีรุ้งตามตัว", "Rainbow trail", false, function(v)
		trailOn = v
		applyExtras()
	end)
	K.toggle("ออร่าประกายรอบตัว", "Sparkle aura", false, function(v)
		auraOn = v
		applyExtras()
	end)
	K.buttons({
		{"ถอดหมวก/อุปกรณ์ตกแต่งทั้งหมด", "Remove all accessories", function()
			local ch = LocalPlayer.Character
			if not ch then return end
			for _, o in ipairs(ch:GetChildren()) do
				if o:IsA("Accessory") then o:Destroy() end
			end
		end},
	})

	-- ---------- ป้ายชื่อเหนือหัว + ติ๊กถูกแดง (เห็นเฉพาะในเครื่องเรา) ----------
	-- เวอร์ชันเก่าแก้ Humanoid.DisplayName แล้วต่อท้ายด้วยตัวอักษรไอคอน (U+E000) ซึ่งขึ้นหรือไม่ขึ้นอยู่กับฟอนต์ เลยไม่ขึ้นจริง
	-- เวอร์ชันนี้วาดป้ายเองด้วย BillboardGui: ชื่อจริง (LocalPlayer.DisplayName) + ติ๊กถูกที่วาดจากกรอบ ไม่พึ่งฟอนต์/อิโมจิ
	-- เปิดติ๊กถูก = มีติ๊กฟ้าต่อท้ายชื่อ (ถ้ายังไม่เปิดป้ายชื่อ ติ๊กจะเปิดป้ายให้เอง)
	-- ตารางผู้เล่น (CoreGui) ใช้วิธีหา TextLabel ที่ข้อความตรงกับชื่อเรา แล้วแปะติ๊กฟ้าต่อท้าย
	local VB_BLUE = Color3.fromRGB(0, 132, 255) -- ฟ้าเดียวกับติ๊ก Verified ของ Roblox
	local vbNameOn, vbCheckOn = false, false
	local vbGlyph = true -- true = ไอคอน Verified จริงของ Roblox (ตัวอักษร U+E000 ที่ Roblox วาดให้) / false = ติ๊กที่วาดเองจากกรอบ
	local VB_GLYPH = utf8.char(0xE000)
	local okF, bf = pcall(function() return Enum.Font.BuilderSans end)
	local VB_FONT = okF and bf or Enum.Font.GothamBold
	local vbTok = 0
	local vbTag -- BillboardGui ป้ายชื่อเหนือหัว
	local vbHumOrig = setmetatable({}, {__mode = "k"})     -- Humanoid -> DisplayDistanceType เดิม
	local vbListTouched = setmetatable({}, {__mode = "k"}) -- TextLabel ในตารางผู้เล่น -> {color = สีเดิม, badge = กรอบติ๊ก}

	-- เส้นตรงจาก (x1,y1) ไป (x2,y2) ในกรอบ parent
	local function vbLine(parent, x1, y1, x2, y2, th, col, z)
		local dx, dy = x2 - x1, y2 - y1
		local f = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2),
			Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy), th),
			Rotation = math.deg(math.atan2(dy, dx)),
			BackgroundColor3 = col,
			BorderSizePixel = 0,
			ZIndex = z or 1,
		}, parent)
		corner(f, th / 2)
		return f
	end
	-- ติ๊กถูกกลมขนาด sz x sz: วงกลมสี col + เครื่องหมายถูกสีขาว (วาดจากเส้น ออกแบบบนกริด 18x18 แล้วสเกล)
	local function vbBadge(parent, sz, col, z)
		local b = new("Frame", {Size = UDim2.fromOffset(sz, sz), BackgroundColor3 = col, BorderSizePixel = 0, ZIndex = z or 1}, parent)
		corner(b, sz / 2)
		local k = sz / 18
		local th = math.max(2, 2.4 * k)
		vbLine(b, 4.8 * k, 9.4 * k, 7.8 * k, 12.4 * k, th, WHITE, (z or 1) + 1)
		vbLine(b, 7.8 * k, 12.4 * k, 13.4 * k, 5.8 * k, th, WHITE, (z or 1) + 1)
		return b
	end

	local function vbBuildTag(head)
		local g = new("BillboardGui", {
			Name = "GUINO1_NAMETAG",
			Adornee = head,
			AlwaysOnTop = true,
			LightInfluence = 0,
			Size = UDim2.fromOffset(260, 34),
			StudsOffsetWorldSpace = Vector3.new(0, 2.4, 0),
			MaxDistance = 100000,
		}, head)
		local rowF = new("Frame", {Name = "R", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1}, g)
		new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 4),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}, rowF)
		new("TextLabel", {
			Name = "N", LayoutOrder = 1,
			Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 20,
			TextColor3 = WHITE, TextStrokeColor3 = Color3.new(0, 0, 0), TextStrokeTransparency = 0.15,
			Text = LocalPlayer.DisplayName,
		}, rowF)
		-- ไอคอนจริงของ Roblox (ตัวอักษร) กับติ๊กที่วาดเอง: โชว์อย่างใดอย่างหนึ่งตามสวิตช์
		new("TextLabel", {
			Name = "G", LayoutOrder = 2,
			Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1, Font = VB_FONT, TextSize = 22,
			TextColor3 = WHITE, Text = VB_GLYPH, Visible = false,
		}, rowF)
		local holder = new("Frame", {Name = "H", LayoutOrder = 3, Size = UDim2.fromOffset(22, 30), BackgroundTransparency = 1, Visible = false}, rowF)
		local bd = vbBadge(holder, 22, VB_BLUE, 2)
		bd.AnchorPoint = Vector2.new(0.5, 0.5)
		bd.Position = UDim2.fromScale(0.5, 0.5)
		return g
	end

	local function vbShowing() return vbNameOn or vbCheckOn end

	local function vbRestoreTag()
		if vbTag then vbTag:Destroy() vbTag = nil end
		for h, t in pairs(vbHumOrig) do
			if h.Parent then pcall(function() h.DisplayDistanceType = t end) end
		end
		vbHumOrig = setmetatable({}, {__mode = "k"})
	end

	local function vbApplyTag()
		local ch, hum = myParts()
		local head = ch and ch:FindFirstChild("Head")
		if not (vbShowing() and head and head:IsA("BasePart")) then
			if vbTag then vbTag:Destroy() vbTag = nil end
			return
		end
		if not (vbTag and vbTag.Parent and vbTag.Adornee == head) then
			if vbTag then vbTag:Destroy() end
			vbTag = vbBuildTag(head)
		end
		local rowF = vbTag:FindFirstChild("R")
		local nm = rowF and rowF:FindFirstChild("N")
		local gl = rowF and rowF:FindFirstChild("G")
		local holder = rowF and rowF:FindFirstChild("H")
		if not (nm and gl and holder) then return end
		nm.Text = LocalPlayer.DisplayName
		nm.TextColor3 = WHITE
		gl.Visible = vbCheckOn and vbGlyph
		holder.Visible = vbCheckOn and not vbGlyph
		-- ซ่อนป้ายชื่อมาตรฐานของเกม (ถ้ามี) กันชื่อซ้อนกัน 2 ป้าย แล้วคืนค่าตอนปิด
		if hum and hum.DisplayDistanceType ~= Enum.HumanoidDisplayDistanceType.None then
			if vbHumOrig[hum] == nil then vbHumOrig[hum] = hum.DisplayDistanceType end
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end

	-- ข้ามป้ายของสคริปต์เราเอง (เมนู / กล่องฆ่า / กล่องแจ้ง error) ตอนสแกน CoreGui
	local function vbOwnGui(d)
		local sg = d:FindFirstAncestorOfClass("ScreenGui")
		return sg ~= nil and (sg == gui or string.sub(sg.Name, 1, 6) == "GUINO1")
	end
	local function vbDropRec(lb, rec)
		if rec.box then pcall(function() rec.box:Destroy() end) end
		vbListTouched[lb] = nil
	end
	local function vbRestoreList()
		for lb, rec in pairs(vbListTouched) do vbDropRec(lb, rec) end
		vbListTouched = setmetatable({}, {__mode = "k"})
	end
	-- ความกว้างข้อความจริง (พิกเซล): ใช้ค่ามากสุดระหว่าง TextBounds กับ TextService เพราะบางแถวของ UI ตารางรายงานค่าเล็กเกินจริง
	local function vbTextW(d)
		local w = d.TextBounds.X
		pcall(function()
			local prm = Instance.new("GetTextBoundsParams")
			prm.Text = d.Text
			prm.Font = d.FontFace
			prm.Size = d.TextSize
			prm.Width = 10000
			local v = game:GetService("TextService"):GetTextBoundsAsync(prm)
			if v.X > w then w = v.X end
		end)
		return w
	end
	local function vbMakeBox(d)
		local box = new("Frame", {Name = "GUINO1_VB", AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(18, 18), BackgroundTransparency = 1, ZIndex = d.ZIndex + 1}, d)
		local gl = new("TextLabel", {Name = "G", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = VB_FONT, TextSize = 18, TextColor3 = WHITE, Text = VB_GLYPH, ZIndex = d.ZIndex + 1}, box)
		local dr = vbBadge(box, 18, VB_BLUE, d.ZIndex + 1)
		return {box = box, glyph = gl, drawn = dr}
	end
	-- วางติ๊กต่อท้ายชื่อ: ต้องนับระยะขอบซ้าย (UIPadding) ของแถวด้วย ไม่งั้นติ๊กไปทับตัวหนังสือ
	local function vbPlaceBox(d, rec)
		local w = d.AbsoluteSize.X
		local textW = vbTextW(d)
		local x
		if d.TextXAlignment == Enum.TextXAlignment.Center then
			x = (w + textW) / 2 + 4
		else
			local pad = d:FindFirstChildOfClass("UIPadding")
			x = textW + 4 + (pad and pad.PaddingLeft.Offset or 0)
		end
		-- ไม่จำกัดให้อยู่ในกรอบป้าย: ป้ายชื่อบางแถวกว้างเท่าตัวหนังสือพอดี ถ้าจำกัดติ๊กจะถูกดึงกลับมาทับชื่อ
		rec.box.Position = UDim2.new(0, x, 0.5, 0)
		rec.glyph.Visible = vbGlyph
		rec.drawn.Visible = not vbGlyph
	end
	local function vbApplyList()
		local okC, core = pcall(game.GetService, game, "CoreGui")
		if not okC or not core then return end
		local ok, desc = pcall(function() return core:GetDescendants() end)
		if not ok then return end
		local w1, w2 = LocalPlayer.DisplayName, LocalPlayer.Name
		for _, d in ipairs(desc) do
			if d:IsA("TextLabel") and not vbOwnGui(d) then
				local rec = vbListTouched[d]
				local match = (d.Text == w1 or d.Text == w2)
				if rec and not match then
					vbDropRec(d, rec) -- ตารางรีเฟรชแล้วป้ายนี้ไม่ใช่ชื่อเราแล้ว
				elseif match then
					if not rec then
						rec = vbMakeBox(d)
						vbListTouched[d] = rec
					end
					pcall(vbPlaceBox, d, rec)
				end
			end
		end
	end

	-- เริ่ม/หยุดลูปอัปเดต (นับรุ่นด้วย vbTok ลูปเก่าจะจบเองเมื่อสวิตช์เปลี่ยน)
	local function vbSync()
		vbTok = vbTok + 1
		if not vbShowing() then
			vbRestoreTag()
			vbRestoreList()
			return
		end
		if not vbCheckOn then vbRestoreList() end
		local my = vbTok
		task.spawn(function()
			local n = 0
			while vbTok == my and gui.Parent do
				pcall(vbApplyTag)
				if vbCheckOn and n % 2 == 0 then pcall(vbApplyList) end
				n = n + 1
				task.wait(0.4)
			end
		end)
	end

	K.section("// ป้ายชื่อเหนือหัว", "// NAME TAG")
	K.toggle("👤 แสดงชื่อเหนือหัวเรา (เหมือนชื่อคนอื่น)", "👤 Show my name above my head (like others')", false, function(v)
		vbNameOn = v
		vbSync()
	end)
	K.toggle("✔️ ติ๊กถูกฟ้า Roblox ข้างชื่อเรา (เห็นคนเดียว)", "✔️ Blue Roblox verified check next to my name (only you see it)", false, function(v)
		vbCheckOn = v
		vbSync()
	end)
	K.toggle("ใช้ไอคอน Roblox จริง (ถ้าขึ้นเป็นกล่องสี่เหลี่ยมให้ปิด)", "Use the real Roblox icon (turn off if it shows as a box)", true, function(v)
		vbGlyph = v
	end)
	K.status("ป้ายเหนือหัวสร้างขึ้นเองในเครื่องเรา ใช้ชื่อจริงของเรา (DisplayName) ติ๊กใช้ไอคอน Verified จริงของ Roblox (ตัวอักษร U+E000) ถ้าตัวรัน/ฟอนต์ไม่รองรับให้ปิดสวิตช์ด้านบนเพื่อใช้ติ๊กที่วาดเอง ส่วนตารางผู้เล่นมุมขวาบนใช้วิธีค้นหา TextLabel ใน CoreGui แล้วแปะติ๊กต่อท้ายชื่อ ถ้าตัวรันบล็อกการแก้ CoreGui หรือ Roblox เปลี่ยนโครงสร้างตาราง ติ๊กในตารางอาจไม่ขึ้น (ป้ายเหนือหัวยังใช้ได้) คนอื่นไม่เห็นทั้งสองจุด ยังไม่ได้ทดสอบกับเกมจริง",
		"The overhead tag is built locally with your real DisplayName; the check uses Roblox's own verified icon (glyph U+E000); if your executor/font cannot render it, turn the switch above off to use a hand-drawn check. The top-right player list is patched by finding its TextLabel in CoreGui and attaching the check after the name. If your executor blocks CoreGui edits or Roblox changes that UI, the list check may not show (the overhead tag still works). Others never see either. Not tested live", 80)
	onCleanup(function()
		vbNameOn, vbCheckOn = false, false
		vbTok = vbTok + 1
		vbRestoreTag()
		vbRestoreList()
	end)

	-- ---------- กล่องแจ้งเตือนการฆ่า (kill feed) ----------
	-- ทุกการฆ่าขึ้นกล่องแบบเดียวกันหมด ไม่ว่าใครฆ่าใคร (รวมที่เราฆ่า / เราโดนฆ่า / วาร์ปฆ่า / ยิงออโต้)
	-- วิธีตรวจ: Humanoid.Died + บทบาทจากไอเทม (มีด = ฆาตกร, ปืน = นายอำเภอ) แล้วเลือกคนที่ใกล้เหยื่อที่สุด
	-- นี่คือการเดาจากข้อมูลฝั่งเรา ไม่ใช่ข้อมูลจากเซิร์ฟเวอร์ ปามีดไกลมากอาจโชว์ผิดคนได้
	local kfOn, kfFx, kfSnd = false, true, true
	local KF_ACC = Color3.fromRGB(240, 240, 240) -- สีเน้นหลัก (ขาว)
	-- ตั้งค่ากล่อง (ปรับได้ในส่วน "ปรับแต่งกล่อง" ด้านล่าง และบันทึกลงไฟล์ตั้งค่า)
	local KFS = PERSIST.kf or {}
	local kfSize = math.clamp(tonumber(KFS.size) or 1, 0.6, 1.8)   -- ขนาดทั้งกล่อง (เท่า)
	local kfTop = math.clamp(tonumber(KFS.top) or 62, 10, 400)     -- ระยะจากขอบบนจอ (px)
	local kfDur = math.clamp(tonumber(KFS.dur) or 3.5, 1.5, 8)     -- เวลาที่กล่องอยู่บนจอ (วินาที)
	local kfBgT = math.clamp(tonumber(KFS.bgT) or 0, 0, 0.9)       -- ความโปร่งของพื้นหลัง (0 = ทึบ)
	local kfAccMode = (type(KFS.acc) == "string") and KFS.acc or "white"
	local kfNames, kfCut, kfFig = KFS.names ~= false, KFS.cut ~= false, KFS.fig ~= false
	local KF_COLORS = {white = Color3.fromRGB(240, 240, 240), red = Color3.fromRGB(255, 70, 70), gold = Color3.fromRGB(255, 200, 70)}
	local function kfPickAcc()
		if kfAccMode == "theme" then return ACCENT end
		return KF_COLORS[kfAccMode] or KF_COLORS.white
	end
	KF_ACC = kfPickAcc()
	onAccent(function()
		if kfAccMode == "theme" then KF_ACC = ACCENT end
	end)
	local kfScaleObj
	local function kfSave()
		PERSIST.kf = {size = kfSize, top = kfTop, dur = kfDur, bgT = kfBgT, acc = kfAccMode, names = kfNames, cut = kfCut, fig = kfFig}
		saveSettings()
	end
	local KF_DIM = Color3.fromRGB(135, 135, 135) -- สีรอง (เทา) ใช้กับเหยื่อ
	local KF_MAXDIST = 400      -- ไกลกว่านี้ไม่นับว่าเป็นคนฆ่า (studs)
	local KF_MAXCARDS = 1 -- ป้ายใหม่ทับป้ายเก่าทันที (ป้ายเก่าหายเลย)
	local kfGui, kfList
	local kfSnap, kfLast = {}, {}
	local kfConns, kfTok, kfOrder = {}, 0, 0
	local kfCards = {}
	local kfAlive = {}
	local kfDeath -- ประกาศล่วงหน้า (กำหนดค่าด้านล่าง)
	local kfHooked = setmetatable({}, {__mode = "k"})

	local function kfEnsure()
		if kfGui and kfGui.Parent then return end
		kfGui = new("ScreenGui", {Name = "GUINO1_KILLFEED", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 60, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}, nil)
		local okH = pcall(function() kfGui.Parent = gethui() end)
		if not okH or not kfGui.Parent then kfGui.Parent = LocalPlayer:WaitForChild("PlayerGui") end
		kfList = new("Frame", {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, kfTop), Size = UDim2.fromOffset(330, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1}, kfGui)
		new("UIListLayout", {Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder}, kfList)
		kfScaleObj = new("UIScale", {Scale = kfSize}, kfList)
	end
	local function kfLayout()
		if kfList and kfList.Parent then kfList.Position = UDim2.new(0.5, 0, 0, kfTop) end
		if kfScaleObj then kfScaleObj.Scale = kfSize end
	end

	-- เส้นตรงจาก (x1,y1) ไป (x2,y2) ใช้วาดตัวสติ๊กแมน
	local function kfLine(parent, x1, y1, x2, y2, th, col, z)
		local dx, dy = x2 - x1, y2 - y1
		local len = math.sqrt(dx * dx + dy * dy)
		local f = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2),
			Size = UDim2.fromOffset(len, th),
			Rotation = math.deg(math.atan2(dy, dx)),
			BackgroundColor3 = col,
			BorderSizePixel = 0,
			ZIndex = z or 53,
		}, parent)
		corner(f, th / 2)
		return f
	end

	-- ไอคอนปืน/มีดสีขาววาดจากกรอบ (แทนอิโมจิสี) ช่องวาดประมาณ 16x12
	local function kfIcon(parent, isGun, col, z)
		if isGun then
			kfLine(parent, 1, 4, 14, 4, 3, col, z)  -- ตัวปืน/ลำกล้อง
			kfLine(parent, 4, 5, 3, 11, 3, col, z)  -- ด้ามปืน
		else
			kfLine(parent, 2, 11, 6, 7, 3, col, z)  -- ด้ามมีด
			kfLine(parent, 6, 7, 15, 1, 2, col, z)  -- ใบมีด
		end
	end

	-- เส้นขาวฟาดทั้งจอ (มีแถบดำรองข้างล่างให้เห็นชัดแม้พื้นหลังสว่าง)
	local function kfSlash()
		kfEnsure()
		local rot = (math.random(0, 1) == 0) and -14 or 14
		local function bar(th, col, z)
			local ln = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.38), Size = UDim2.new(0, 0, 0, th), Rotation = rot, BackgroundColor3 = col, BorderSizePixel = 0, ZIndex = z}, kfGui)
			corner(ln, 3)
			new("UIGradient", {Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1)})}, ln)
			tw(ln, 0.18, {Size = UDim2.new(1.4, 0, 0, th)}, Enum.EasingStyle.Quint)
			task.delay(0.25, function() tw(ln, 0.35, {BackgroundTransparency = 1}) end)
			task.delay(0.75, function() ln:Destroy() end)
		end
		bar(11, Color3.new(0, 0, 0), 79)
		bar(4, KF_ACC, 80)
	end

	-- กล่องแจ้งเตือน (ธีมขาวดำ): โปรไฟล์คนฆ่า + ตัวสติ๊กแมนถือปืน/มีด + เส้นขาว + โปรไฟล์เหยื่อ (มืดลง ชื่อขีดฆ่า)
	local function kfShow(killer, victim, kind)
		kfEnsure()
		local isGun = (kind == "gun")
		kfOrder = kfOrder + 1

		-- จำกัดจำนวนกล่องบนจอ
		while #kfCards >= KF_MAXCARDS do
			local old = table.remove(kfCards, 1)
			if old and old.Parent then old:Destroy() end
		end

		local card = new("CanvasGroup", {Size = UDim2.fromOffset(330, 80), BackgroundColor3 = Color3.fromRGB(10, 10, 10), BackgroundTransparency = 0.04, BorderSizePixel = 0, GroupTransparency = 1, LayoutOrder = kfOrder, ZIndex = 50}, kfList)
		kfCards[#kfCards + 1] = card
		-- ตั้งเวลาลบทันทีที่สร้างกล่อง (ก่อนโค้ดส่วนอื่น) ต่อให้ส่วนหลังพัง กล่องก็ไม่ค้างจอ
		local function dropCard()
			local idx = table.find(kfCards, card)
			if idx then table.remove(kfCards, idx) end
			if card.Parent then card:Destroy() end
		end
		task.delay(kfDur, function()
			if not card.Parent then return end
			pcall(tw, card, 0.3, {GroupTransparency = 1})
			task.delay(0.35, dropCard)
		end)
		task.delay(kfDur + 1.5, dropCard) -- กันค้างสำรอง
		corner(card, 3)
		-- ไล่เฉดดำทำบนกรอบพื้นหลังลูกเท่านั้น (UIGradient บน CanvasGroup จะย้อมทุกอย่างในกล่องจนมองไม่เห็นรูป/ตัวหนังสือ)
		local kbg = new("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = kfBgT, BorderSizePixel = 0, ZIndex = 50}, card)
		corner(kbg, 3)
		new("UIGradient", {Color = ColorSequence.new(Color3.fromRGB(42, 42, 42), Color3.fromRGB(0, 0, 0)), Rotation = 90}, kbg)
		new("Frame", {Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = KF_ACC, BorderSizePixel = 0, ZIndex = 53}, card)
		new("Frame", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = KF_ACC, BorderSizePixel = 0, ZIndex = 53}, card)
		local pop = new("UIScale", {Scale = 0.82}, card)
		tw(pop, 0.22, {Scale = 1}, Enum.EasingStyle.Back)
		stroke(card, KF_ACC, 0.3, 1.5)
		tw(card, 0.2, {GroupTransparency = 0})

		local function head(uid, x)
			local img = new("ImageLabel", {Position = UDim2.fromOffset(x, 8), Size = UDim2.fromOffset(46, 46), BackgroundColor3 = Color3.fromRGB(30, 30, 30), Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(uid) .. "&w=150&h=150", ZIndex = 52}, card)
			corner(img, 3)
			stroke(img, WHITE, 0.2, 1.5)
			return img
		end
		local function nameLbl(txt, x, col)
			return new("TextLabel", {Position = UDim2.fromOffset(x, 57), Size = UDim2.fromOffset(62, 16), BackgroundTransparency = 1, Font = HUD_FONT, TextSize = 11, TextColor3 = col, RichText = true, Text = txt, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 52}, card)
		end
		head(killer.UserId, 8)
		local vImg = head(victim.UserId, 276)
		if kfNames then
			nameLbl(esc(killer.DisplayName), 0, WHITE)
			nameLbl("<s>" .. esc(victim.DisplayName) .. "</s>", 268, KF_DIM)
		end

		-- ป้ายบอกวิธีฆ่า ตรงกลางด้านล่าง: ไอคอนขาววาดจากกรอบ + ข้อความ (ไม่ใช้อิโมจิสี)
		local tagRow = new("Frame", {Position = UDim2.fromOffset(70, 57), Size = UDim2.fromOffset(190, 16), BackgroundTransparency = 1, ZIndex = 52}, card)
		new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder}, tagRow)
		local tagIcon = new("Frame", {Size = UDim2.fromOffset(16, 12), BackgroundTransparency = 1, LayoutOrder = 1, ZIndex = 52}, tagRow)
		kfIcon(tagIcon, isGun, KF_ACC, 52)
		new("TextLabel", {AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 16), LayoutOrder = 2, BackgroundTransparency = 1, Font = TITLE_FONT, TextSize = 10, TextColor3 = KF_ACC,
			Text = isGun and ((lang == "TH") and "ยิง" or "SHOT") or ((lang == "TH") and "แทง" or "STABBED"), ZIndex = 52}, tagRow)

		if kfFig then
		-- ตัวสติ๊กแมน (ช่องวาด 200x46) ยืนซ้าย ถืออาวุธชี้ไปทางเหยื่อ
		local holder = new("Frame", {Position = UDim2.fromOffset(66, 8), Size = UDim2.fromOffset(200, 46), BackgroundTransparency = 1, ZIndex = 52}, card)
		local headC = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(14, 9), Size = UDim2.fromOffset(10, 10), BackgroundTransparency = 1, ZIndex = 53}, holder)
		corner(headC, 5)
		stroke(headC, WHITE, 0, 2)
		kfLine(holder, 14, 14, 14, 30, 2, WHITE)  -- ลำตัว
		kfLine(holder, 14, 30, 7, 44, 2, WHITE)   -- ขา
		kfLine(holder, 14, 30, 21, 44, 2, WHITE)
		kfLine(holder, 14, 18, 8, 26, 2, WHITE)   -- แขนหลัง
		kfLine(holder, 14, 18, 32, 20, 2, WHITE)  -- แขนที่ถืออาวุธ
		if isGun then
			kfLine(holder, 32, 20, 46, 20, 3, Color3.fromRGB(190, 190, 190)) -- ลำกล้อง
			kfLine(holder, 34, 20, 33, 28, 3, Color3.fromRGB(190, 190, 190)) -- ด้ามปืน
		else
			kfLine(holder, 32, 20, 29, 23, 3, Color3.fromRGB(120, 120, 120))  -- ด้ามมีด
			kfLine(holder, 33, 20, 50, 11, 2, Color3.fromRGB(235, 235, 235))  -- ใบมีด
		end

		-- เส้นแดงพุ่งจากอาวุธไปหาเหยื่อ
		local trail = new("Frame", {AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(isGun and 48 or 52, isGun and 20 or 12), Size = UDim2.fromOffset(0, 2), BackgroundColor3 = KF_ACC, BorderSizePixel = 0, ZIndex = 53}, holder)
		new("UIGradient", {Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 0.3)})}, trail)
		tw(trail, 0.22, {Size = UDim2.fromOffset(148, 2)}, Enum.EasingStyle.Quint)

		-- ประกายปากกระบอกปืน
		if isGun then
			local flash = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(48, 20), Size = UDim2.fromOffset(4, 4), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 54}, holder)
			corner(flash, 5)
			tw(flash, 0.12, {Size = UDim2.fromOffset(14, 14)})
			task.delay(0.12, function() tw(flash, 0.15, {BackgroundTransparency = 1}) end)
		end
		end

		if kfCut then
		-- เหยื่อ: ขึ้นสีแดง + ขีดฟาดทับรูป + สั่นนิดหนึ่ง
		task.delay(0.2, function()
			if not vImg.Parent then return end
			tw(vImg, 0.15, {ImageColor3 = Color3.fromRGB(55, 55, 55)})
			local cut = kfLine(card, 272, 58, 326, 6, 3, KF_ACC, 55)
			cut.BackgroundTransparency = 1
			tw(cut, 0.12, {BackgroundTransparency = 0})
			for i = 1, 4 do
				if not vImg.Parent then return end
				vImg.Position = UDim2.fromOffset(276 + ((i % 2 == 0) and 3 or -3), 8)
				task.wait(0.04)
			end
			if vImg.Parent then vImg.Position = UDim2.fromOffset(276, 8) end
		end)
		end

		if kfSnd then pcall(sfx, isGun and "gun" or "stab") end
		if kfFx then pcall(kfSlash) end
	end

	-- ---------- ตรวจจับว่าใครฆ่าใคร ----------
	local function kfInfo(p)
		local ch = p.Character
		local root = ch and ch:FindFirstChild("HumanoidRootPart")
		local held = ch ~= nil and (ch:FindFirstChild(CFG.KNIFE_TOOL) ~= nil or ch:FindFirstChild(CFG.GUN_TOOL) ~= nil)
		return {role = roleOf(p), pos = root and root.Position, held = held}
	end
	-- เก็บภาพสถานะตอนยังมีชีวิตเท่านั้น เพื่อให้ยังรู้บทบาท/ตำแหน่งหลังตายแล้วไอเทมหาย
	local function kfSample()
		for _, p in ipairs(Players:GetPlayers()) do
			local c = p.Character
			local hum = c and c:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				kfSnap[p] = kfInfo(p)
				kfAlive[p] = true
			elseif kfAlive[p] then
				-- เคยมีชีวิต ตอนนี้ตายแล้ว: จับการตายจากการโพลด้วย เผื่อ Humanoid.Died ไม่ยิง
				kfAlive[p] = false
				kfDeath(p)
			end
		end
	end
	local function kfResolve(victim)
		local vs = kfSnap[victim]
		local vrole = vs and vs.role or "innocent"
		local vpos = vs and vs.pos
		local best, bestKind, bestScore
		for _, p in ipairs(Players:GetPlayers()) do
			local s2 = kfSnap[p]
			if p ~= victim and s2 and (s2.role == "murder" or s2.role == "sheriff") then
				local kind = (s2.role == "murder") and "knife" or "gun"
				-- ฆาตกรโดนมีดไม่ได้ / นายอำเภอโดนปืนไม่ได้ (ในตรรกะที่เรามี)
				if not (vrole == "murder" and kind == "knife") and not (vrole == "sheriff" and kind == "gun") then
					local d = (vpos and s2.pos) and (vpos - s2.pos).Magnitude or math.huge
					if d <= KF_MAXDIST then
						local score = d - (s2.held and 15 or 0)
						if not bestScore or score < bestScore then best, bestKind, bestScore = p, kind, score end
					end
				end
			end
		end
		return best, bestKind
	end
	kfDeath = function(victim)
		if not kfOn then return end
		local now = os.clock()
		if kfLast[victim] and now - kfLast[victim] < 1.5 then return end
		kfLast[victim] = now
		local killer, kind = kfResolve(victim)
		if killer then pcall(kfShow, killer, victim, kind) end
	end
	local function kfBind(p, ch)
		if kfHooked[ch] then return end
		kfHooked[ch] = true
		task.spawn(function()
			local hum = ch:WaitForChild("Humanoid", 5)
			if hum then hum.Died:Connect(function() kfAlive[p] = false kfDeath(p) end) end
		end)
	end
	local function kfHook(p)
		if p.Character then kfBind(p, p.Character) end
		kfConns[#kfConns + 1] = p.CharacterAdded:Connect(function(ch) kfBind(p, ch) end)
	end
	local function kfSet(v)
		kfOn = v
		kfTok = kfTok + 1
		for _, c in ipairs(kfConns) do c:Disconnect() end
		kfConns = {}
		table.clear(kfAlive)
		if not v then return end
		local my = kfTok
		for _, p in ipairs(Players:GetPlayers()) do kfHook(p) end
		kfConns[#kfConns + 1] = Players.PlayerAdded:Connect(kfHook)
		kfConns[#kfConns + 1] = Players.PlayerRemoving:Connect(function(p)
			kfSnap[p] = nil
			kfLast[p] = nil
			kfAlive[p] = nil
		end)
		task.spawn(function()
			while kfTok == my and gui.Parent do
				pcall(kfSample)
				task.wait(0.1)
			end
		end)
	end
	local function kfPreview(kind)
		local victim = others()[1] or LocalPlayer
		kfShow(LocalPlayer, victim, kind)
	end
	onCleanup(function()
		kfSet(false)
		if kfGui then kfGui:Destroy() kfGui = nil end
	end)

	K.section("// กล่องแจ้งเตือนการฆ่า", "// KILL FEED")
	K.toggle("โชว์กล่องทุกครั้งที่มีคนโดนฆ่า (ทุกคน รวมเรา)", "Show a box on every kill (everyone, incl. you)", false, kfSet)
	K.toggle("เส้นขาวฟาดจอ", "White slash across the screen", true, function(v) kfFx = v end)
	K.toggle("เสียงยิง / แทง", "Shot / stab sound", true, function(v) kfSnd = v end)
	-- ปุ่มตัวอย่างพร้อมไอคอนขาววาดจากกรอบ (แทนอิโมจิสี)
	do
		local pbox = K.container()
		local pr = mkCard(pbox, 36, 1)
		local function pbtn(x, th, en, isGun)
			local b = new("TextButton", {Position = UDim2.fromOffset(x, 5), Size = UDim2.fromOffset(180, 26), BackgroundColor3 = Color3.fromRGB(32, 32, 32), BackgroundTransparency = 0.15, Text = "", AutoButtonColor = false, ZIndex = 5}, pr)
			corner(b, 8)
			stroke(b, Color3.fromRGB(110, 110, 110), 0.4, 1)
			fxFlat(b, Color3.fromRGB(58, 58, 58))
			local row = new("Frame", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 6}, b)
			new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, row)
			local ic = new("Frame", {Size = UDim2.fromOffset(16, 12), BackgroundTransparency = 1, LayoutOrder = 1, ZIndex = 6}, row)
			kfIcon(ic, isGun, WHITE, 6)
			local lb = new("TextLabel", {AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 26), LayoutOrder = 2, BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = WHITE, ZIndex = 6}, row)
			tr(lb, th, en)
			b.MouseButton1Click:Connect(function()
				sfx("click", nil, 1.6)
				kfPreview(isGun and "gun" or "knife")
			end)
		end
		pbtn(8, "ตัวอย่าง: ยิง", "Preview: shot", true)
		pbtn(196, "ตัวอย่าง: แทง", "Preview: stab", false)
	end
	K.section("// ปรับแต่งกล่อง", "// CUSTOMIZE BOX")
	K.slider("ขนาดกล่อง", "Box size", 0.6, 1.8, kfSize, function(v) return string.format("%.2fx", v) end, function(v)
		kfSize = v
		kfLayout()
		kfSave()
	end)
	K.slider("ตำแหน่งจากขอบบนจอ", "Distance from top", 10, 400, kfTop, function(v) return string.format("%.0f px", v) end, function(v)
		kfTop = v
		kfLayout()
		kfSave()
	end)
	K.slider("เวลาที่แสดง (วินาที)", "Display time (s)", 1.5, 8, kfDur, function(v) return string.format("%.1f s", v) end, function(v)
		kfDur = v
		kfSave()
	end)
	K.slider("ความทึบพื้นหลัง", "Background opacity", 0, 0.9, kfBgT, function(v) return string.format("%.0f%%", (1 - v) * 100) end, function(v)
		kfBgT = v
		kfSave()
	end)
	local function kfSetAcc(mode)
		kfAccMode = mode
		KF_ACC = kfPickAcc()
		kfSave()
		toast("เปลี่ยนสีกล่องแล้ว", "Box color changed")
	end
	K.buttons({
		{"สี: ขาว", "Color: White", function() kfSetAcc("white") end},
		{"สี: ธีม", "Color: Theme", function() kfSetAcc("theme") end},
		{"สี: แดง", "Color: Red", function() kfSetAcc("red") end},
		{"สี: ทอง", "Color: Gold", function() kfSetAcc("gold") end},
	})
	K.toggle("แสดงชื่อใต้รูป", "Show names under avatars", kfNames, function(v) kfNames = v kfSave() end)
	K.toggle("ขีดฟาดเหยื่อ + รูปสั่น", "Slash + shake on the victim", kfCut, function(v) kfCut = v kfSave() end)
	K.toggle("ตัวสติ๊กแมนถืออาวุธ + เส้นพุ่ง", "Stick figure with weapon + trail", kfFig, function(v) kfFig = v kfSave() end)
	K.status("คนฆ่าเดาจากไอเทม (มีด/ปืน) + ระยะใกล้เหยื่อ ไม่ใช่ข้อมูลจากเซิร์ฟเวอร์ ยังไม่ได้ทดสอบกับเกมจริง เสียงตามปุ่มเสียงในหน้า ตั้งค่า",
		"Killer is guessed from tools (knife/gun) + distance to the victim, not server data. Not tested in the live game. Sound follows the Settings sound switch", 48)

end

-- ===================== ผู้เล่น (เดินทะลุ / กระโดดไม่จำกัด / ล่องหน) =====================
local function buildPlayer()
	local K = makeKit(Pages.player)

	-- เดินทะลุทุกอย่าง: ปิด CanCollide ของทุกชิ้นส่วนตัวละครทุกเฟรม (ฟลิ้งทำงานอยู่จะหยุดชั่วคราว)
	local noclipOn = false
	local ncConn
	local ncOrig = setmetatable({}, {__mode = "k"})
	local function ncRestore()
		for p, c in pairs(ncOrig) do
			if p.Parent then p.CanCollide = c end
		end
		ncOrig = setmetatable({}, {__mode = "k"})
	end
	local function setNoclip(v)
		noclipOn = v
		if ncConn then ncConn:Disconnect() ncConn = nil end
		if not v then
			ncRestore()
			return
		end
		ncConn = RunService.Stepped:Connect(function()
			if Shared.flinging then return end
			local ch = LocalPlayer.Character
			if not ch then return end
			for _, p in ipairs(ch:GetDescendants()) do
				if p:IsA("BasePart") then
					if ncOrig[p] == nil then ncOrig[p] = p.CanCollide end
					if p.CanCollide then p.CanCollide = false end
				end
			end
		end)
	end

	-- กระโดดไม่จำกัด: ทุกครั้งที่กดกระโดดกลางอากาศ ให้เปลี่ยนสถานะเป็นกระโดดอีกครั้ง
	local ijConn
	local function setInfJump(v)
		if ijConn then ijConn:Disconnect() ijConn = nil end
		if not v then return end
		ijConn = UIS.JumpRequest:Connect(function()
			local _, hum = myParts()
			if hum and hum.Health > 0 then
				pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)
			end
		end)
	end

	-- ล่องหน (เฉพาะในเครื่องเรา): ทำให้ทุกชิ้นส่วนของตัวละครโปร่งใสเต็มที่
	local invisOn = false
	local ivConn
	local ivOrig = setmetatable({}, {__mode = "k"})
	local function ivApply()
		local ch = LocalPlayer.Character
		if not ch then return end
		for _, o in ipairs(ch:GetDescendants()) do
			if (o:IsA("BasePart") or o:IsA("Decal") or o:IsA("Texture")) and o.Name ~= "HumanoidRootPart" then
				if ivOrig[o] == nil then ivOrig[o] = o.Transparency end
				if o.Transparency ~= 1 then o.Transparency = 1 end
			end
		end
	end
	local function ivRestore()
		for o, t in pairs(ivOrig) do
			if o.Parent then o.Transparency = t end
		end
		ivOrig = setmetatable({}, {__mode = "k"})
	end
	local function setInvis(v)
		invisOn = v
		if ivConn then ivConn:Disconnect() ivConn = nil end
		if not v then
			ivRestore()
			return
		end
		ivConn = RunService.Heartbeat:Connect(function() pcall(ivApply) end)
	end

	-- กันโดนฟลิ้ง: (1) ปิดการชนของตัวผู้เล่นคนอื่นในเครื่องเรา (2) ถ้าความเร็วตัวเราพุ่งผิดปกติ ล้างความเร็วแล้วดึงกลับจุดปลอดภัยล่าสุด
	local afOn = false
	local afStep, afBeat
	local afSafe
	local afOrig = setmetatable({}, {__mode = "k"})
	local function afRestore()
		for part, c in pairs(afOrig) do
			if part.Parent then part.CanCollide = c end
		end
		afOrig = setmetatable({}, {__mode = "k"})
	end
	local function setAntiFling(v)
		afOn = v
		if afStep then afStep:Disconnect() afStep = nil end
		if afBeat then afBeat:Disconnect() afBeat = nil end
		afSafe = nil
		if not v then
			afRestore()
			return
		end
		afStep = RunService.Stepped:Connect(function()
			for _, pl in ipairs(Players:GetPlayers()) do
				if pl ~= LocalPlayer and pl.Character then
					for _, part in ipairs(pl.Character:GetChildren()) do
						if part:IsA("BasePart") and part.CanCollide then
							if afOrig[part] == nil then afOrig[part] = true end
							part.CanCollide = false
						end
					end
				end
			end
		end)
		afBeat = RunService.Heartbeat:Connect(function()
			if Shared.flinging then return end -- เรากำลังฟลิ้งเอง ไม่ยุ่ง
			local _, hum, root = myParts()
			if not (hum and root) or hum.Health <= 0 then return end
			local lin, ang = root.AssemblyLinearVelocity.Magnitude, root.AssemblyAngularVelocity.Magnitude
			-- สปีดปกติ/วิ่งเร็วที่ตั้งเอง/ตกจากที่สูงไม่เกินนี้ ส่วนโดนฟลิ้งจะเป็นหลักร้อยถึงหลักล้าน
			if lin > 250 or ang > 60 then
				root.AssemblyLinearVelocity = Vector3.zero
				root.AssemblyAngularVelocity = Vector3.zero
				if afSafe then root.CFrame = afSafe end
			elseif lin < 60 then
				afSafe = root.CFrame
			end
		end)
	end
	onCleanup(function()
		if afStep then afStep:Disconnect() end
		if afBeat then afBeat:Disconnect() end
		afRestore()
	end)

	K.section("// ผู้เล่น", "// PLAYER")
	K.toggle("🛡️ กันโดนฟลิ้ง (ปิดการชนคนอื่น + กันกระเด็น)", "🛡️ Anti-fling (no collision with others + velocity guard)", false, setAntiFling)
	K.toggle("เดินทะลุทุกอย่าง (กำแพง/ของในแมพ)", "Walk through everything (noclip)", false, setNoclip)
	K.toggle("กระโดดไม่จำกัด (กดกระโดดกลางอากาศได้เรื่อยๆ)", "Infinite jump", false, setInfJump)
	K.toggle("ล่องหน (เห็นเฉพาะในเครื่องเรา)", "Invisible (client-side only)", false, setInvis)

	-- ---------- ปรับสปีดวิ่ง (เปิดแล้วมีแถบลากสปีด สูงสุด 1000) ----------
	local fmtInt = function(v) return string.format("%d", math.floor(v + 0.5)) end
	local walkOn, walkVal, origWalk = false, 100, nil
	local wsConn, wsRow
	K.section("// สปีด / บิน / กระโดด", "// SPEED / FLY / JUMP")
	K.toggle("ปรับสปีดวิ่ง", "Walk speed", false, function(v)
		walkOn = v
		if wsRow then wsRow.Visible = v end
		if wsConn then wsConn:Disconnect() wsConn = nil end
		local _, hum = myParts()
		if v then
			origWalk = origWalk or (hum and hum.WalkSpeed) or 16
			wsConn = RunService.Heartbeat:Connect(function()
				local _, h = myParts()
				if h and h.WalkSpeed ~= walkVal then h.WalkSpeed = walkVal end
			end)
		else
			if hum then hum.WalkSpeed = origWalk or 16 end
			origWalk = nil
		end
	end)
	wsRow = K.slider("สปีดวิ่ง", "Walk speed value", 16, 1000, walkVal, fmtInt, function(x) walkVal = math.floor(x + 0.5) end)
	wsRow.Visible = false

	-- ---------- บิน (เปิดแล้วมีแถบลากสปีด สูงสุด 1000) ควบคุมด้วยการเดินปกติในเกม ----------
	-- ปุ่มเดิน/จอยสติ๊กเดิมของเกม = ทิศ เดินไปข้างหน้า = บินไปทางที่กล้องมอง (ก้ม/เงยกล้องเพื่อขึ้น/ลง)
	local flyOn, flySpeed = false, 100
	local flyConn, flyBV, flyRow
	local function flyClean()
		if flyConn then flyConn:Disconnect() flyConn = nil end
		if flyBV then flyBV:Destroy() flyBV = nil end
	end
	K.toggle("บิน", "Fly", false, function(v)
		flyOn = v
		if flyRow then flyRow.Visible = v end
		flyClean()
		if not v then return end
		flyConn = RunService.RenderStepped:Connect(function()
			local _, hum, root = myParts()
			local cam = workspace.CurrentCamera
			if not (hum and root and cam) or hum.Health <= 0 then return end
			if not flyBV or flyBV.Parent ~= root then
				if flyBV then flyBV:Destroy() end
				flyBV = Instance.new("BodyVelocity")
				flyBV.Name = "GUINO1_Fly"
				flyBV.MaxForce = Vector3.new(9e9, 9e9, 9e9)
				flyBV.Velocity = Vector3.zero
				flyBV.Parent = root
			end
			local md = hum.MoveDirection
			local vel = Vector3.zero
			if md.Magnitude > 0.05 then
				local look = cam.CFrame.LookVector
				local flat = Vector3.new(look.X, 0, look.Z)
				flat = (flat.Magnitude > 0.01) and flat.Unit or Vector3.new(0, 0, -1)
				local right = flat:Cross(Vector3.yAxis)
				vel = (look * md:Dot(flat) + cam.CFrame.RightVector * md:Dot(right)) * flySpeed
			end
			flyBV.Velocity = vel
		end)
	end)
	flyRow = K.slider("สปีดบิน", "Fly speed", 10, 1000, flySpeed, fmtInt, function(x) flySpeed = math.floor(x + 0.5) end)
	flyRow.Visible = false

	-- ---------- ปรับกระโดดสูง ----------
	local jumpOn, jumpVal, origJump = false, 120, nil
	local jmpConn, jmpRow
	K.toggle("ปรับกระโดดสูง", "Jump height", false, function(v)
		jumpOn = v
		if jmpRow then jmpRow.Visible = v end
		if jmpConn then jmpConn:Disconnect() jmpConn = nil end
		local _, hum = myParts()
		if v then
			if hum and not origJump then origJump = {hum.UseJumpPower, hum.JumpPower} end
			jmpConn = RunService.Heartbeat:Connect(function()
				local _, h = myParts()
				if h then
					if not h.UseJumpPower then h.UseJumpPower = true end
					if h.JumpPower ~= jumpVal then h.JumpPower = jumpVal end
				end
			end)
		else
			if hum and origJump then
				hum.UseJumpPower = origJump[1]
				hum.JumpPower = origJump[2]
			end
			origJump = nil
		end
	end)
	jmpRow = K.slider("แรงกระโดด", "Jump power", 50, 500, jumpVal, fmtInt, function(x) jumpVal = math.floor(x + 0.5) end)
	jmpRow.Visible = false

	K.status("ล่องหนให้คนอื่นมองไม่เห็นด้วยทำไม่ได้จริง: Transparency ที่เราตั้งจากฝั่งเราไม่ถูกส่งไปเซิร์ฟเวอร์หรือเครื่องคนอื่นเลย (เป็นสถาปัตยกรรมเครือข่ายของ Roblox เอง ไม่ใช่ข้อจำกัดเฉพาะเกมนี้) เลยทำได้แค่ภาพในเครื่องเราเท่านั้น เดินทะลุจะหยุดชั่วคราวตอนฟลิ้งทำงาน ยังไม่ได้ทดสอบกับเกมจริง", "Invisible-to-others genuinely cannot be done this way: a Transparency change from our own client never replicates to the server or other clients (Roblox's networking model, not a limitation of this game specifically), so only your own view changes. Noclip pauses while a fling runs. Not tested live", 80)

	onCleanup(function()
		setNoclip(false)
		setInfJump(false)
		setInvis(false)
		if wsConn then wsConn:Disconnect() wsConn = nil end
		local _, hum = myParts()
		if hum and walkOn then hum.WalkSpeed = origWalk or 16 end
		if jmpConn then jmpConn:Disconnect() jmpConn = nil end
		if hum and jumpOn and origJump then
			hum.UseJumpPower = origJump[1]
			hum.JumpPower = origJump[2]
		end
		flyClean()
	end)
end

-- ===================== เอฟเฟคอาวุธ (มีด / ปืน) =====================
-- ภาพเอฟเฟคทั้งหมดสร้างในเครื่องเรา (Part / Highlight ที่เซิร์ฟเวอร์ไม่รู้จัก) คนอื่นไม่เห็น
-- และไม่เปลี่ยนผลจริงของเกม: ใครโดนยิง/โดนแทงยังเป็นไปตามเซิร์ฟเวอร์ ส่วนนี้เป็นแค่ภาพ
local function buildFx()
	local K = makeKit(Pages.fx)
	local knifeFx, knifeBoom, gunBolt, gunHole, gunSuck, deathFx = true, true, true, true, true, true
	local knifeBolt, heldGlow = true, true -- สายฟ้ารอบมีดที่ถืออยู่ / แสงเรืองรอบมีดและปืนที่ถืออยู่
	local knifePat = "knife,dagger" -- คำในชื่อวัตถุมีดที่ถูกปา คั่นด้วยคอมมา (ยังไม่ได้ยืนยันกับเกมจริง แก้ได้ในช่องกรอกด้านล่าง)
	local knifePats = {"knife", "dagger"}
	local function nameIsKnife(nm)
		nm = string.lower(nm)
		for _, k in ipairs(knifePats) do
			if string.find(nm, k, 1, true) then return true end
		end
		return false
	end
	local BLACK = Color3.new(0, 0, 0)
	-- หามีด/ปืนที่ติดตัวเราอยู่ (ไม่ได้ถือ) จากชื่อที่มีคำว่า word ใต้ตัวละคร (ไม่นับของใน Tool) แคช 0.5 วิ
	local bodyCache = {}
	local function bodyItem(ch, word)
		if not ch then return nil end
		local c = bodyCache[word]
		if c and c.ch == ch and os.clock() - c.t < 0.5 then
			if c.part and c.part.Parent then return c.part end
			if not c.part then return nil end
		end
		local found
		-- ของจริงจากดัมพ์: ตัวละครมี ObjectValue DisplayRefKnife / DisplayRefGun ชี้ไปที่ชิ้นส่วนใน Workspace.WeaponDisplays (ไม่ได้อยู่ใต้ตัวละคร)
		local ref = ch:FindFirstChild(word == "knife" and "DisplayRefKnife" or "DisplayRefGun")
		local rv = ref and ref:IsA("ObjectValue") and ref.Value
		if rv then
			found = rv:IsA("BasePart") and rv or rv:FindFirstChildWhichIsA("BasePart", true)
		end
		if found then
			bodyCache[word] = {ch = ch, t = os.clock(), part = found}
			return found
		end
		for _, d in ipairs(ch:GetDescendants()) do
			if (d:IsA("BasePart") or d:IsA("Model")) and string.find(string.lower(d.Name), word, 1, true) and not d:FindFirstAncestorWhichIsA("Tool") then
				found = d:IsA("BasePart") and d or d:FindFirstChildWhichIsA("BasePart", true)
				if found then break end
			end
		end
		bodyCache[word] = {ch = ch, t = os.clock(), part = found}
		return found
	end

	local folder
	local fxList = {}
	local loopConn, addConn
	local gunConn = setmetatable({}, {__mode = "k"})  -- Tool ปืน -> การเชื่อมต่อ Activated
	local suckFx = setmetatable({}, {__mode = "k"})   -- ตัวละครที่โดนหลุมดำ -> Highlight
	local tracked = setmetatable({}, {__mode = "k"})  -- วัตถุมีดที่ตามอยู่แล้ว
	local muzzle        -- {part, sw} หลุมดำเล็กที่หัวปืน
	local gunRig        -- สายฟ้ารอบปืน
	local gunClock = 0

	local function ensureFolder()
		if folder and folder.Parent then return end
		folder = Instance.new("Folder")
		folder.Name = "GUINO1_FX"
		folder.Parent = workspace.CurrentCamera or workspace
	end
	local function mkPart(size, col, mat, ball)
		ensureFolder()
		local p = new("Part", {
			Size = size, Color = col, Material = mat,
			Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
			CastShadow = false, Massless = true,
			TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth,
		}, folder)
		if ball then p.Shape = Enum.PartType.Ball end
		return p
	end
	local function kill(o)
		if o then pcall(function() o:Destroy() end) end
	end
	local function rndDir()
		local v = Vector3.new(math.random() * 2 - 1, math.random() * 2 - 1, math.random() * 2 - 1)
		if v.Magnitude < 0.1 then v = Vector3.yAxis end
		return v.Unit
	end
	local function addFx(fn) fxList[#fxList + 1] = fn end

	-- ชุดสายฟ้า: พูลท่อน Neon บาง ๆ ใช้ซ้ำได้ (ไม่สร้างใหม่ทุกครั้ง)
	local function newRig(maxSeg, th)
		local rig = {segs = {}, max = maxSeg}
		function rig.seg(i)
			local s = rig.segs[i]
			if not (s and s.Parent) then
				s = mkPart(Vector3.new(th, th, 1), WHITE, Enum.Material.Neon)
				rig.segs[i] = s
			end
			return s
		end
		function rig.hideFrom(used)
			for i = used + 1, rig.max do
				local s = rig.segs[i]
				if s and s.Parent then s.Transparency = 1 end
			end
		end
		-- เส้นหยักจาก a ไป b แบ่งเป็น n ท่อน jagK = ความหยักเทียบกับความยาว คืนจำนวนท่อนที่ใช้สะสม
		function rig.bolt(a, b, used, n, jagK)
			local dir = b - a
			local len = dir.Magnitude
			if len < 0.2 then return used end
			local fwd = dir.Unit
			local side = fwd:Cross(Vector3.yAxis)
			if side.Magnitude < 0.05 then side = fwd:Cross(Vector3.xAxis) end
			side = side.Unit
			local up = fwd:Cross(side)
			local jag = len * jagK
			local prev = a
			for k = 1, n do
				if used >= rig.max then return used end
				local nxt = b
				if k < n then
					nxt = a + dir * (k / n)
						+ side * ((math.random() - 0.5) * 2 * jag)
						+ up * ((math.random() - 0.5) * 2 * jag)
				end
				local d = (nxt - prev).Magnitude
				if d > 0.001 then
					used = used + 1
					local s = rig.seg(used)
					s.Size = Vector3.new(th, th, d)
					s.CFrame = CFrame.lookAt(prev, nxt) * CFrame.new(0, 0, -d / 2)
					s.Transparency = 0
				end
				prev = nxt
			end
			return used
		end
		function rig.destroy()
			for _, s in pairs(rig.segs) do kill(s) end
			rig.segs = {}
		end
		return rig
	end
	-- สายฟ้าสั้น ๆ แลบรอบชิ้นส่วน part
	local function zapAround(rig, part, n)
		local c = part.Position
		local rad = math.max(part.Size.Magnitude * 0.5, 0.8)
		local used = 0
		for _ = 1, n do
			local p0 = c + rndDir() * rad * 0.5
			local p1 = p0 + rndDir() * (1 + math.random() * 1.6)
			used = rig.bolt(p0, p1, used, 4, 0.3)
		end
		rig.hideFrom(used)
	end

	-- เศษแสงวนเป็นเกลียวเข้าหาจุดศูนย์กลาง (ใช้กับหลุมดำ/ลูกบอลดำ)
	local function makeSwirl(getCenter, R0, n)
		local sw = {parts = {}}
		for i = 1, n do
			sw.parts[i] = mkPart(Vector3.new(0.14, 0.14, 0.5), WHITE, Enum.Material.Neon)
		end
		function sw.update(t)
			local c = getCenter()
			for i, p in ipairs(sw.parts) do
				local ph = (t * 0.9 + i / n) % 1
				local r = R0 * (1 - ph)
				local ang = ph * 9 + i * 2.4
				local pos = c + Vector3.new(math.cos(ang) * r, math.sin(ang * 0.7) * r * 0.35, math.sin(ang) * r)
				local a2 = ang + 0.3
				local nxt = c + Vector3.new(math.cos(a2) * r, math.sin(a2 * 0.7) * r * 0.35, math.sin(a2) * r)
				if (nxt - pos).Magnitude > 0.01 then
					p.CFrame = CFrame.lookAt(pos, nxt)
				else
					p.CFrame = CFrame.new(pos)
				end
				p.Transparency = ph * 0.7
			end
		end
		function sw.destroy()
			for _, p in ipairs(sw.parts) do kill(p) end
			sw.parts = {}
		end
		return sw
	end

	-- ระเบิด: ลูกบอลแสงขาว/ส้มขยายแล้วจาง + สายฟ้าพุ่งรอบทิศ + แฟลช
	local function boom(pos)
		local function ball(s0, s1, col, t, tr0)
			local b = mkPart(Vector3.one * s0, col, Enum.Material.Neon, true)
			b.Position = pos
			b.Transparency = tr0
			tw(b, t, {Size = Vector3.one * s1, Transparency = 1})
			task.delay(t + 0.05, function() kill(b) end)
		end
		ball(1, 16, WHITE, 0.35, 0.1)
		ball(0.6, 10, Color3.fromRGB(255, 170, 60), 0.45, 0.2)
		local rig = newRig(48, 0.2)
		local used = 0
		for _ = 1, 9 do
			used = rig.bolt(pos, pos + rndDir() * (5 + math.random() * 5), used, 5, 0.25)
		end
		rig.hideFrom(used)
		task.delay(0.15, function() rig.destroy() end)
		local anchor = mkPart(Vector3.one * 0.2, WHITE, Enum.Material.Neon)
		anchor.Position = pos
		anchor.Transparency = 1
		local light = new("PointLight", {Color = WHITE, Brightness = 10, Range = 30}, anchor)
		tw(light, 0.4, {Brightness = 0})
		task.delay(0.5, function() kill(anchor) end)
	end
	-- ระเบิดย่อมสีดำตอนลูกบอลดำชนของ
	local function implode(pos)
		local b = mkPart(Vector3.one * 0.6, BLACK, Enum.Material.SmoothPlastic, true)
		b.Position = pos
		tw(b, 0.35, {Size = Vector3.one * 3.5, Transparency = 1})
		task.delay(0.4, function() kill(b) end)
		local r = mkPart(Vector3.one * 0.4, WHITE, Enum.Material.Neon, true)
		r.Position = pos
		r.Transparency = 0.3
		tw(r, 0.3, {Size = Vector3.one * 6, Transparency = 1})
		task.delay(0.35, function() kill(r) end)
	end

	-- ระเบิดซ้ำจุดเดียวภายใน 0.6 วิ นับเป็นครั้งเดียว (มีดบินถึง + คนตาย + ตรวจใกล้ตัว)
	local lastBoomT, lastBoomPos = 0, Vector3.zero
	local function boomOnce(pos)
		if os.clock() - lastBoomT < 0.6 and (pos - lastBoomPos).Magnitude < 10 then return end
		lastBoomT, lastBoomPos = os.clock(), pos
		boom(pos)
	end
	-- ประวัติตำแหน่งมีดที่บินอยู่ล่าสุด ใช้เดาว่าคนที่ตายโดนมีดหรือไม่
	local knifeHist = {}
	local function noteKnife(pos)
		knifeHist[#knifeHist + 1] = {pos, os.clock()}
		if #knifeHist > 40 then table.remove(knifeHist, 1) end
	end
	local function knifeNear(pos)
		local now = os.clock()
		for i = #knifeHist, 1, -1 do
			local h = knifeHist[i]
			if now - h[2] > 1.5 then break end
			if (h[1] - pos).Magnitude < 10 then return true end
		end
		return false
	end

	local function ownerOf(inst)
		local a = inst
		while a and a ~= workspace do
			local p = Players:GetPlayerFromCharacter(a)
			if p then return p end
			a = a.Parent
		end
		return nil
	end
	-- ผู้เล่นอื่น (ไม่รวมเรา) ที่ HumanoidRootPart อยู่ในรัศมี r จากจุด pos (ไม่เช็คเลือด เพราะคนโดนฆ่าแล้วเลือดเป็น 0)
	local function nearPlayer(pos, r)
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= LocalPlayer then
				local rt = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				if rt and (rt.Position - pos).Magnitude <= r then return p, rt end
			end
		end
		return nil
	end

	-- โดนหลุมดำ: ตัวละครดำปี๋ (Highlight สีดำทึบ) + หลุมดำโตที่กลางตัว + เศษแสงวนเข้า แล้วค่อยจางหาย
	local suckT = setmetatable({}, {__mode = "k"})
	local function suck(pl)
		local ch = pl.Character
		local root = ch and ch:FindFirstChild("HumanoidRootPart")
		if not root then return end
		if suckT[pl] and os.clock() - suckT[pl] < 1.5 then return end -- เรียกซ้ำใกล้กัน นับครั้งเดียว
		suckT[pl] = os.clock()
		kill(suckFx[ch])
		local hl = new("Highlight", {
			Name = "GUINO1_BLACKHOLE", Adornee = ch, FillColor = BLACK, FillTransparency = 1,
			OutlineColor = Color3.fromRGB(230, 230, 230), OutlineTransparency = 0.2,
			DepthMode = Enum.HighlightDepthMode.Occluded,
		}, ch)
		suckFx[ch] = hl
		tw(hl, 0.6, {FillTransparency = 0})
		local hole = mkPart(Vector3.one * 0.5, BLACK, Enum.Material.SmoothPlastic, true)
		new("Highlight", {Adornee = hole, FillColor = BLACK, FillTransparency = 0, OutlineColor = WHITE, OutlineTransparency = 0.15, DepthMode = Enum.HighlightDepthMode.Occluded}, hole)
		local sw = makeSwirl(function() return root.Position + Vector3.new(0, 0.5, 0) end, 7, 14)
		local t0 = os.clock()
		local function cleanup()
			kill(hole)
			sw.destroy()
		end
		addFx(function()
			local t = os.clock() - t0
			if not (root.Parent and hole.Parent) or t > 2.7 then
				cleanup()
				return false
			end
			local s
			if t < 2.2 then
				s = 0.5 + 3.5 * math.min(1, t / 0.5)
			else
				s = math.max(0.05, 4 * (1 - (t - 2.2) / 0.5))
			end
			hole.Size = Vector3.one * s
			hole.CFrame = CFrame.new(root.Position + Vector3.new(0, 0.5, 0))
			sw.update(t)
			return true
		end)
		task.delay(5, function()
			if hl.Parent then
				tw(hl, 0.6, {FillTransparency = 1})
				task.delay(0.65, function() kill(hl) end)
			end
		end)
		-- ตัวดำแล้วค่อย ๆ หายไปจากสายตาเรา (เฉพาะฝั่งเรา) ถ้าไม่ได้ตายจริงจะกลับมาเห็นเองใน 7 วิ
		task.delay(1.1, function()
			if not ch.Parent then return end
			local saved = {}
			for _, d in ipairs(ch:GetDescendants()) do
				if d:IsA("BasePart") or d:IsA("Decal") or d:IsA("Texture") then
					saved[d] = d.Transparency
					tw(d, 0.7, {Transparency = 1})
				end
			end
			task.delay(0.8, function() kill(hl) end)
			task.delay(7, function()
				local hum = ch:FindFirstChildOfClass("Humanoid")
				if hum and hum.Health > 0 then
					for d, v in pairs(saved) do
						if d.Parent then d.Transparency = v end
					end
				end
			end)
		end)
	end

	-- ทิศเล็ง: ไปทางตำแหน่งเมาส์/นิ้วที่ชี้ ถ้าไม่ได้ชี้ที่วัตถุใดใช้ทิศที่กล้องมอง
	local function aimDir(from)
		local pos
		pcall(function()
			local m = LocalPlayer:GetMouse()
			if m.Target then pos = m.Hit.Position end
		end)
		if pos then
			local d = pos - from
			if d.Magnitude > 1 then return d.Unit end
		end
		local cam = workspace.CurrentCamera
		return cam and cam.CFrame.LookVector or Vector3.zAxis
	end
	-- หัวปืน = กึ่งกลางด้ามปืนยื่นไปตามทิศเล็งเท่าครึ่งความยาวด้านที่ยาวที่สุด (ไม่ได้อ่านตำแหน่งปากกระบอกจากโมเดลจริง)
	local function muzzlePos(handle)
		local aim = aimDir(handle.Position)
		local s = handle.Size
		local len = math.max(s.X, s.Y, s.Z)
		return handle.Position + aim * (len / 2 + 0.5), aim
	end

	-- ลูกบอลดำพุ่งออกจากหัวปืน: ไล่เช็คทางด้วย Raycast ทุกเฟรม ชนตัวผู้เล่น = หลุมดำดูด
	-- เฝ้าดูเป้าหมายไม่เกิน window วินาที ถ้าเลือดลดจาก h0 หรือตาย = โดนจริง แล้วเรียก onHit
	local function watchHit(pl, h0, window, onHit)
		local hum = pl and pl.Character and pl.Character:FindFirstChildOfClass("Humanoid")
		if not hum then return end
		local t0 = os.clock()
		addFx(function()
			if hum.Health <= 0 or hum.Health < h0 - 0.01 then
				pcall(onHit)
				return false
			end
			return os.clock() - t0 <= window
		end)
	end
	local function launchOrb(pos, dir, forceTarget, destPos, h0)
		local orb = mkPart(Vector3.one * 1.1, BLACK, Enum.Material.SmoothPlastic, true)
		orb.Position = pos
		new("Highlight", {Adornee = orb, FillColor = BLACK, FillTransparency = 0, OutlineColor = WHITE, OutlineTransparency = 0.1, DepthMode = Enum.HighlightDepthMode.AlwaysOnTop}, orb)
		local a0 = new("Attachment", {Position = Vector3.new(0, 0.5, 0)}, orb)
		local a1 = new("Attachment", {Position = Vector3.new(0, -0.5, 0)}, orb)
		new("Trail", {
			Attachment0 = a0, Attachment1 = a1, Lifetime = 0.3, LightEmission = 0.6,
			Color = ColorSequence.new(Color3.fromRGB(235, 235, 235), BLACK),
			Transparency = NumberSequence.new(0.1, 1),
		}, orb)
		local sw = makeSwirl(function() return orb.Position end, 1.4, 5)
		local ignore = {folder}
		if LocalPlayer.Character then ignore[#ignore + 1] = LocalPlayer.Character end
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = ignore
		local speed, maxDist = 240, 500
		if forceTarget and destPos then speed, maxDist = 120, (destPos - pos).Magnitude end
		local travelled, t0 = 0, os.clock()
		local cur = pos
		local function cleanup()
			kill(orb)
			sw.destroy()
		end
		addFx(function(dt)
			local step = speed * dt
			if forceTarget then
				-- ยิงใส่เป้าที่เลือก: ลูกดำตามตัวเป้าหมายแบบเรียลไทม์ (เป้าขยับก็โดนเสมอ) โดนแล้ว = ถือว่าโดนกระสุน (ภาพในเครื่องเรา)
				local tch = forceTarget.Character
				local troot = tch and tch:FindFirstChild("HumanoidRootPart")
				local dest = troot and (troot.Position + Vector3.new(0, 1.5, 0)) or destPos
				local to = dest - cur
				if to.Magnitude <= math.max(step, 1.5) or os.clock() - t0 > 4 then
					orb.CFrame = CFrame.new(dest)
					if gunSuck then pcall(suck, forceTarget) end
					implode(dest)
					cleanup()
					return false
				end
				cur = cur + to.Unit * step
				orb.CFrame = CFrame.new(cur)
				sw.update(os.clock() - t0)
				return true
			end
			-- ข้ามชิ้นส่วนที่มองไม่เห็น (โปร่งใสเกือบหมด ที่ไม่ใช่ตัวผู้เล่น) เช่น กำแพงล่องหน
			local res
			for _ = 1, 4 do
				res = workspace:Raycast(cur, dir * step, rp)
				if res and res.Instance.Transparency >= 0.95 and not ownerOf(res.Instance) then
					ignore[#ignore + 1] = res.Instance
					rp.FilterDescendantsInstances = ignore
					res = nil
				else
					break
				end
			end
			if res then
				local pl = ownerOf(res.Instance)
				if pl and pl ~= LocalPlayer and gunSuck then
					local ph = pl.Character and pl.Character:FindFirstChildOfClass("Humanoid")
					if ph then pcall(suck, pl) end -- ลูกดำโดนตัวใคร = ถือว่าโดนกระสุน
				end
				implode(res.Position)
				cleanup()
				return false
			end
			cur = cur + dir * step
			travelled = travelled + step
			orb.CFrame = CFrame.new(cur)
			sw.update(os.clock() - t0)
			if travelled > maxDist then
				cleanup()
				return false
			end
			return true
		end)
	end
	local function fireOrb()
		local ch = LocalPlayer.Character
		local tool = ch and ch:FindFirstChild(CFG.GUN_TOOL)
		local handle = tool and tool:FindFirstChild("Handle")
		if not (handle and handle:IsA("BasePart")) then return end
		-- หลุมดำที่หัวปืนพองขึ้นนิดหนึ่งก่อนปล่อยลูกบอลดำ
		if muzzle and muzzle.part.Parent then
			tw(muzzle.part, 0.1, {Size = Vector3.one * 1.6})
			task.delay(0.14, function()
				if muzzle and muzzle.part.Parent then tw(muzzle.part, 0.15, {Size = Vector3.one * 0.7}) end
			end)
		end
		task.delay(0.1, function()
			if not handle.Parent then return end
			local mz, aim = muzzlePos(handle)
			pcall(launchOrb, mz, aim)
		end)
	end

	local function killMuzzle()
		if muzzle then
			muzzle.sw.destroy()
			kill(muzzle.part)
			muzzle = nil
		end
	end
	-- ดูแลปืนที่เราถืออยู่: สายฟ้ารอบปืน + หลุมดำที่หัวปืน + ผูกการยิง (Tool.Activated)
	local function gunTick(dt)
		local ch = LocalPlayer.Character
		local tool = ch and ch:FindFirstChild(CFG.GUN_TOOL)
		local handle = tool and tool:IsA("Tool") and tool:FindFirstChild("Handle")
		if not (handle and handle:IsA("BasePart")) then
			killMuzzle()
			-- ปืนที่ติดตัวแต่ไม่ได้ถือ: ยังให้สายฟ้ารอบปืนที่ตัวเรา
			local holster = gunBolt and bodyItem(ch, "gun") or nil
			if holster then
				gunClock = gunClock + dt
				if gunClock >= 0.06 then
					gunClock = 0
					gunRig = gunRig or newRig(30, 0.1)
					zapAround(gunRig, holster, 3)
				end
			elseif gunRig then
				gunRig.destroy()
				gunRig = nil
			end
			return
		end
		if not gunConn[tool] then
			gunConn[tool] = tool.Activated:Connect(function()
				if gunHole then pcall(fireOrb) end
			end)
		end
		if gunBolt then
			gunClock = gunClock + dt
			if gunClock >= 0.06 then
				gunClock = 0
				gunRig = gunRig or newRig(30, 0.1)
				zapAround(gunRig, handle, 3)
			end
		elseif gunRig then
			gunRig.destroy()
			gunRig = nil
		end
		if gunHole then
			local mz = muzzlePos(handle)
			if not (muzzle and muzzle.part.Parent) then
				killMuzzle()
				local part = mkPart(Vector3.one * 0.7, BLACK, Enum.Material.SmoothPlastic, true)
				new("Highlight", {Adornee = part, FillColor = BLACK, FillTransparency = 0, OutlineColor = WHITE, OutlineTransparency = 0.15, DepthMode = Enum.HighlightDepthMode.AlwaysOnTop}, part)
				muzzle = {part = part, sw = makeSwirl(function() return part.Position end, 1.5, 6)}
			end
			muzzle.part.CFrame = CFrame.new(mz)
			muzzle.sw.update(os.clock())
		else
			killMuzzle()
		end
	end

	-- ตามมีดที่ถูกปา: สายฟ้าขาวรอบมีด + แสง + รอยลาก / โดนตัวคนอื่นแล้วระเบิด
	local function trackKnife(inst)
		local part = inst:IsA("BasePart") and inst or (inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true))
		if not part then return end
		local rig = newRig(40, 0.1)
		local extras = {}
		if knifeFx then
			extras[#extras + 1] = new("PointLight", {Color = WHITE, Brightness = 4, Range = 16}, part)
			local a0 = new("Attachment", {Position = Vector3.new(0, 0.4, 0)}, part)
			local a1 = new("Attachment", {Position = Vector3.new(0, -0.4, 0)}, part)
			extras[#extras + 1] = a0
			extras[#extras + 1] = a1
			extras[#extras + 1] = new("Trail", {
				Attachment0 = a0, Attachment1 = a1, Lifetime = 0.35, LightEmission = 1,
				Color = ColorSequence.new(WHITE), Transparency = NumberSequence.new(0.1, 1),
			}, part)
		end
		local t0, pos0, last = os.clock(), part.Position, part.Position
		local zapClock, still = 0, 0
		local function cleanup()
			rig.destroy()
			for _, e in ipairs(extras) do kill(e) end
		end
		addFx(function(dt)
			if not part:IsDescendantOf(workspace) then
				-- มีดถูกลบ (เช่นปักโดนตัวแล้วหายไป): ถ้าอยู่ใกล้ตัวผู้เล่นให้ระเบิดตรงจุดสุดท้าย
				if knifeBoom and nearPlayer(last, 9) then boomOnce(last) end
				cleanup()
				return false
			end
			local now = os.clock()
			local cur = part.Position
			if (cur - last).Magnitude < 0.05 then still = still + dt else still = 0 end
			last = cur
			if (cur - pos0).Magnitude > 2 then noteKnife(cur) end
			-- ของนิ่ง ๆ ที่ชื่อบังเอิญมีคำว่า knife (ของตกแต่งในแมพ/มีดที่ปักแล้ว) ไม่ใช่มีดที่กำลังบิน
			if (now - t0 > 0.25 and (cur - pos0).Magnitude < 2) or still > 0.6 or now - t0 > 8 then
				cleanup()
				return false
			end
			if knifeBoom and nearPlayer(cur, 4) then
				boomOnce(cur)
				cleanup()
				return false
			end
			if knifeFx then
				zapClock = zapClock + dt
				if zapClock >= 0.05 then
					zapClock = 0
					zapAround(rig, part, 4)
				end
			end
			return true
		end)
	end
	local function onAdded(inst)
		if not (knifeFx or knifeBoom or deathFx) then return end
		if not (inst:IsA("BasePart") or inst:IsA("Model")) then return end
		if not nameIsKnife(inst.Name) then return end
		if folder and inst:IsDescendantOf(folder) then return end
		if tracked[inst] or ownerOf(inst) or inst:FindFirstAncestorOfClass("Backpack") then return end
		local par = inst.Parent
		if inst:IsA("BasePart") and par and par:IsA("Model") and par ~= workspace
			and nameIsKnife(par.Name) then
			return -- ชิ้นส่วนในโมเดลมีดที่ตามอยู่แล้ว
		end
		tracked[inst] = true
		task.defer(function() pcall(trackKnife, inst) end)
	end

	-- มีดที่เราปาเอง: วาดมีดขาวเรืองแสงบินไปหาเป้า (ภาพในเครื่องเรา) ถึงแล้วระเบิด
	local ownShot = setmetatable({}, {__mode = "k"}) -- ผู้เล่นที่เราเพิ่งปา/ยิงใส่ -> {kind, t}
	local function flyKnife(from, to, tp)
		if not (knifeFx or knifeBoom) then return end
		local dist = (to - from).Magnitude
		if dist < 1 then return end
		local dir = (to - from).Unit
		local th = tp and tp.Character and tp.Character:FindFirstChildOfClass("Humanoid")
		local h0 = th and th.Health or 100
		local blade = mkPart(Vector3.new(0.3, 0.3, 2.4), WHITE, Enum.Material.Neon)
		blade.CFrame = CFrame.lookAt(from, from + dir)
		local rig = newRig(40, 0.1)
		if knifeFx then
			new("PointLight", {Color = WHITE, Brightness = 6, Range = 18}, blade)
			local a0 = new("Attachment", {Position = Vector3.new(0, 0.6, 0)}, blade)
			local a1 = new("Attachment", {Position = Vector3.new(0, -0.6, 0)}, blade)
			new("Trail", {
				Attachment0 = a0, Attachment1 = a1, Lifetime = 0.4, LightEmission = 1,
				Color = ColorSequence.new(WHITE), Transparency = NumberSequence.new(0.1, 1),
			}, blade)
		end
		local speed, travelled, zap = 140, 0, 0
		addFx(function(dt)
			travelled = travelled + speed * dt
			local cur = from + dir * math.min(travelled, dist)
			blade.CFrame = CFrame.lookAt(cur, cur + dir) * CFrame.Angles(0, 0, travelled * 0.4)
			noteKnife(cur)
			if knifeFx then
				zap = zap + dt
				if zap >= 0.05 then
					zap = 0
					zapAround(rig, blade, 4)
				end
			end
			if travelled >= dist then
				-- ระเบิดเฉพาะตอนปาโดนจริง (เลือดลดหรือตาย) ถ้าพลาดมีดก็แค่หายไป
				if knifeBoom and tp then
					watchHit(tp, h0, 1.0, function()
						local r = tp.Character and tp.Character:FindFirstChild("HumanoidRootPart")
						boomOnce(r and r.Position or cur)
					end)
				end
				rig.destroy()
				kill(blade)
				return false
			end
			return true
		end)
	end
	Shared.onThrow = function(from, to, tp)
		if tp then ownShot[tp] = {kind = "knife", t = os.clock()} end
		flyKnife(from, to, tp)
	end

	-- ปืนที่เรายิงเอง (ปุ่มลอย/ออโต้): ลูกบอลดำออกจากหัวปืนไปหาเป้า
	Shared.onShoot = function(origin, aim, tp)
		if tp then ownShot[tp] = {kind = "gun", t = os.clock()} end
		if not (gunHole or gunSuck) then return end
		local d = aim - origin
		if d.Magnitude < 1 then return end
		local from = origin
		if muzzle and muzzle.part.Parent then
			from = muzzle.part.Position -- ลูกดำพุ่งออกจากลูกบอลดำที่หัวปืน
			tw(muzzle.part, 0.1, {Size = Vector3.one * 1.6})
			task.delay(0.14, function()
				if muzzle and muzzle.part.Parent then tw(muzzle.part, 0.15, {Size = Vector3.one * 0.7}) end
			end)
		else
			local ch = LocalPlayer.Character
			local tool = ch and ch:FindFirstChild(CFG.GUN_TOOL)
			local handle = tool and tool:FindFirstChild("Handle")
			if handle and handle:IsA("BasePart") then
				local len = math.max(handle.Size.X, handle.Size.Y, handle.Size.Z)
				from = handle.Position + d.Unit * (len / 2 + 0.5)
			end
		end
		if (aim - from).Magnitude < 1 then return end
		local th = tp and tp.Character and tp.Character:FindFirstChildOfClass("Humanoid")
		pcall(launchOrb, from, (aim - from).Unit, tp, aim, th and th.Health or 100)
	end

	-- คนอื่นตาย: ตายใกล้มีดที่เพิ่งบิน = ระเบิด / ฆาตกรตาย (โดนปืน) = หลุมดำดูดแล้วหาย / อื่น ๆ = ระเบิด
	-- เป็นการเดาจากบทบาทกับมีดที่บินอยู่ ไม่ได้อ่านสาเหตุจริงจากเกม
	local roleCache = setmetatable({}, {__mode = "k"})
	local deathConns = {}
	local playerAddedConn
	local function watchPlayer(pl)
		if pl == LocalPlayer then return end
		local function hook(ch)
			local hum = ch:WaitForChild("Humanoid", 5)
			if not hum then return end
			deathConns[#deathConns + 1] = hum.Died:Connect(function()
				if not deathFx then return end
				local r = ch:FindFirstChild("HumanoidRootPart") or ch.PrimaryPart
				if not r then return end
				local pos = r.Position
				local o = ownShot[pl]
				if o and os.clock() - o.t < 3 then
					-- เราเพิ่งปา/ยิงใส่คนนี้เอง: ใช้ชนิดที่เราใช้
					if o.kind == "gun" then suck(pl) else boomOnce(pos) end
				elseif knifeNear(pos) or roleCache[pl] ~= "murder" then
					boomOnce(pos)
				else
					suck(pl)
				end
			end)
		end
		if pl.Character then task.spawn(hook, pl.Character) end
		deathConns[#deathConns + 1] = pl.CharacterAdded:Connect(function(ch) task.spawn(hook, ch) end)
	end
	for _, p in ipairs(Players:GetPlayers()) do watchPlayer(p) end
	playerAddedConn = Players.PlayerAdded:Connect(watchPlayer)

	-- เอฟเฟคที่ติดกับมีด/ปืนที่เราถืออยู่: แสงเรือง + (มีด) สายฟ้ารอบมีด
	local heldObj, heldRig, heldClock = nil, nil, 0
	local function clearGlow()
		if heldObj then
			kill(heldObj.hl)
			kill(heldObj.light)
			heldObj = nil
		end
	end
	local function clearHeld()
		clearGlow()
		if heldRig then
			heldRig.destroy()
			heldRig = nil
		end
	end
	local function heldTick(dt)
		local ch = LocalPlayer.Character
		local knife = ch and ch:FindFirstChild(CFG.KNIFE_TOOL)
		local gun = ch and ch:FindFirstChild(CFG.GUN_TOOL)
		local tool = (knife and knife:IsA("Tool") and knife) or (gun and gun:IsA("Tool") and gun) or nil
		local handle = tool and tool:FindFirstChild("Handle")
		local isKnife = (tool ~= nil and tool == knife)
		-- ไม่ได้ถือในมือ: หาของที่ติดตัวเราอยู่ (มีด/ปืนที่เก็บไว้ข้างตัว) จากชื่อ Knife/Gun ที่อยู่ใต้ตัวละคร
		-- ชื่อโมเดลที่เกมใช้ติดตัว (เช่น KnifeDisplay / GunDisplay) ยังไม่ได้ยืนยันกับเกมจริง จึงเทียบจากคำในชื่อ
		if not (handle and handle:IsA("BasePart")) and ch then
			local kp = bodyItem(ch, "knife")
			local gp = (not kp) and bodyItem(ch, "gun") or nil
			if kp then handle, isKnife = kp, true elseif gp then handle, isKnife = gp, false end
		end
		if not (handle and handle:IsA("BasePart")) then
			clearHeld()
			return
		end
		if heldGlow then
			if not (heldObj and heldObj.handle == handle and heldObj.hl.Parent) then
				clearGlow()
				local hl = new("Highlight", {
					Adornee = handle, FillColor = isKnife and WHITE or BLACK, FillTransparency = isKnife and 0.75 or 0.35,
					OutlineColor = WHITE, OutlineTransparency = 0.1, DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
				}, handle)
				local light = new("PointLight", {Color = WHITE, Brightness = 3, Range = 12}, handle)
				heldObj = {handle = handle, hl = hl, light = light}
			end
		else
			clearGlow()
		end
		if isKnife and knifeBolt then
			heldClock = heldClock + dt
			if heldClock >= 0.06 then
				heldClock = 0
				heldRig = heldRig or newRig(30, 0.1)
				zapAround(heldRig, handle, 3)
			end
		elseif heldRig then
			heldRig.destroy()
			heldRig = nil
		end
	end

	local roleClock = 0
	local function loop(dt)
		local i = 1
		while i <= #fxList do
			local ok, alive = pcall(fxList[i], dt)
			if ok and alive then i = i + 1 else table.remove(fxList, i) end
		end
		if gunBolt or gunHole or muzzle or gunRig then pcall(gunTick, dt) end
		pcall(heldTick, dt)
		roleClock = roleClock + dt
		if roleClock >= 0.3 then
			roleClock = 0
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= LocalPlayer then
					local ch = p.Character
					local h = ch and ch:FindFirstChildOfClass("Humanoid")
					if h and h.Health > 0 then roleCache[p] = roleOf(p) end
				end
			end
		end
	end
	loopConn = RunService.Heartbeat:Connect(loop)
	addConn = workspace.DescendantAdded:Connect(onAdded)

	K.section("// เอฟเฟคมีด", "// KNIFE EFFECTS")
	K.toggle("🔪⚡ สายฟ้ารอบมีดที่ถืออยู่", "🔪⚡ Lightning around the held knife", true, function(v) knifeBolt = v end)
	K.toggle("✨ แสงเรืองรอบมีด/ปืนที่ถืออยู่", "✨ Glow around the held knife/gun", true, function(v) heldGlow = v end)
	K.toggle("🔪⚡ มีดปา: สายฟ้าขาวรอบมีด + แสง", "🔪⚡ Thrown knife: white lightning + light", true, function(v) knifeFx = v end)
	K.toggle("💥 มีดปาโดนตัวแล้วระเบิด (โดนจริงเท่านั้น)", "💥 Thrown knife blasts on a real hit only", true, function(v) knifeBoom = v end)
	K.input("🔪 คำในชื่อมีดที่ปา (คั่นด้วยคอมมา)", "🔪 Thrown knife name text (comma separated)", knifePat, "knife,dagger", function(t)
		local list = {}
		for w in string.gmatch(string.lower(t), "[^,]+") do
			w = w:match("^%s*(.-)%s*$")
			if w ~= "" then list[#list + 1] = w end
		end
		if #list > 0 then
			knifePats = list
			knifePat = table.concat(list, ",")
		end
	end)
	K.section("// เอฟเฟคปืน", "// GUN EFFECTS")
	K.toggle("🔫⚡ สายฟ้ารอบปืน (ตอนถือปืน)", "🔫⚡ Lightning around the gun (while held)", true, function(v) gunBolt = v end)
	K.toggle("⚫ ลูกบอลดำที่หัวปืน (พุ่งออกไปตอนยิง)", "⚫ Black orb at the muzzle (fires out when you shoot)", true, function(v) gunHole = v end)
	K.toggle("🌑 ยิงโดนจริง = หลุมดำดูด ตัวดำแล้วหายไป", "🌑 Real hit = black hole, turns black, vanishes", true, function(v) gunSuck = v end)
	K.section("// คนโดนฆ่า", "// KILLS")
	K.toggle("💀 มีคนตาย: โดนมีด = ระเบิด / โดนปืน = หลุมดำดูดแล้วหาย", "💀 On a kill: knife = blast / gun = black hole, vanish", true, function(v) deathFx = v end)
	K.buttons({
		{"ตัวอย่าง 💥 ระเบิด", "Preview 💥 blast", function()
			local _, _, root = myParts()
			local cam = workspace.CurrentCamera
			if root and cam then boom(root.Position + cam.CFrame.LookVector * 14) end
		end},
		{"ตัวอย่าง ⚫ ลูกบอลดำ", "Preview ⚫ black orb", function()
			local _, _, root = myParts()
			local cam = workspace.CurrentCamera
			if root and cam then
				local look = cam.CFrame.LookVector
				pcall(launchOrb, root.Position + look * 2 + Vector3.new(0, 1.5, 0), look)
			end
		end},
	})
	K.buttons({
		{"ตัวอย่าง 🕳️ ดูดคนใกล้สุด", "Preview 🕳️ suck nearest", function()
			local _, _, pl = Aim.nearest()
			if pl then suck(pl) else toast("ไม่มีเป้าหมาย", "No targets") end
		end},
	})
	K.status("ทุกอย่างเป็นภาพในเครื่องเราเท่านั้น คนอื่นไม่เห็น และไม่เปลี่ยนผลจริงของเกม ตอนถือมีด/ปืนจะมีแสงเรืองและสายฟ้า (มีด) ที่ตัวของ ตอนกดปามีด/ยิงจากหมวดฆาตกร/นายอำเภอ มีดขาวหรือลูกบอลดำจะพุ่งไปหาเป้า ระเบิดและหลุมดำจะเกิดเฉพาะเมื่อโดนจริง (เลือดเป้าหมายลดหรือตายภายใน 1 วิ หลังถึงตัว) ถ้าไม่ตายจริงตัวที่ถูกดูดจะกลับมาเห็นใน 7 วิ มีดของคนอื่นตรวจจากวัตถุที่เกิดใหม่ในแมพซึ่งชื่อมีคำที่กรอกไว้ คนตายเดาจากบทบาทกับมีดที่เพิ่งบิน ยังไม่ได้ทดสอบกับเกมจริง ใช้ปุ่มตัวอย่างลองดูภาพก่อนได้",
		"Visuals only, on your client: others cannot see them and they do not change what the game does. A held knife/gun gets a glow (and lightning for the knife). When you tap the throw/shoot buttons, a white knife or black orb flies to the target; the blast and black hole fire only on a real hit (target health drops or they die within 1s of arrival); if they did not really die they reappear after 7s. Other players' knives are detected by name text. Kill cause is a guess from roles and recent knives. Not tested live. Use the preview buttons first", 150)

	onCleanup(function()
		Shared.onThrow, Shared.onShoot = nil, nil
		clearHeld()
		if playerAddedConn then playerAddedConn:Disconnect() end
		for _, c in ipairs(deathConns) do pcall(function() c:Disconnect() end) end
		if loopConn then loopConn:Disconnect() end
		if addConn then addConn:Disconnect() end
		for _, c in pairs(gunConn) do pcall(function() c:Disconnect() end) end
		for _, hl in pairs(suckFx) do kill(hl) end
		killMuzzle()
		if gunRig then gunRig.destroy() end
		fxList = {}
		if folder then kill(folder) end
	end)
end

-- ===================== อนิเมชั่น / ท่าเต้น =====================
-- ไอดีแพ็กทั้งหมดมาจากเอกสารทางการของ Roblox (create.roblox.com/docs/animation/using) ใช้กับตัวละคร R15
-- เลือกแพ็กเดียว = เปลี่ยนครบ ยืน/เดิน/วิ่ง/กระโดด/ตก/ปีน โดยแก้ AnimationId ในสคริปต์ Animate ของตัวละครแล้วรีโหลดสคริปต์นั้น
-- ช่อง "วิ่ง": Animate มาตรฐานใช้ท่าเดินทุกความเร็ว และยังไม่เห็นซอร์ส Animate ของเกมนี้
-- เลยเล่นท่าวิ่งของแพ็กเองเป็นแทร็กแยกเมื่อความเร็วเกินค่าที่ตั้ง (ปรับได้ด้วยสไลเดอร์)
local function buildAnim()
	local K = makeKit(Pages.anim)

	local function pack(th, en, idle1, idle2, walk, run, jump, fall, climb)
		return {th, en, idle = {tostring(idle1), tostring(idle2)}, walk = tostring(walk), run = tostring(run), jump = tostring(jump), fall = tostring(fall), climb = tostring(climb)}
	end
	-- แพ็กที่ผู้ใช้เลือกมา (ไอดีครบทั้งชุดตามเอกสาร Roblox)
	local MY_PACKS = {
		pack("ลอยตัว (Levitation)", "Levitation", 616006778, 616008087, 616013216, 616010382, 616008936, 616005863, 616003713),
		pack("แวมไพร์ (Vampire)", "Vampire", 1083445855, 1083450166, 1083473930, 1083462077, 1083455352, 1083443587, 1083439238),
		pack("มนุษย์หมาป่า (Werewolf)", "Werewolf", 1083195517, 1083214717, 1083178339, 1083216690, 1083218792, 1083189019, 1083182000),
		pack("นินจา (Ninja)", "Ninja", 656117400, 656118341, 656121766, 656118852, 656117878, 656115606, 656114359),
		pack("ซูเปอร์ฮีโร่ (Superhero)", "Superhero", 616111295, 616113536, 616122287, 616117076, 616115533, 616108001, 616104706),
		pack("สไตล์นายแบบ (Stylish)", "Stylish", 616136790, 616138447, 616146177, 616140816, 616139451, 616134815, 616133594),
	}
	-- แพ็กทางการของ Roblox ที่เหลือ (อยู่ท้ายหน้า มีปุ่มก่อนหน้า/ถัดไป)
	local RB_PACKS = {
		pack("นักบินอวกาศ (Astronaut)", "Astronaut", 891621366, 891633237, 891636393, 891636393, 891627522, 891617961, 891609353),
		pack("บับบลี้ (Bubbly)", "Bubbly", 910004836, 910009958, 910034870, 910025107, 910016857, 910001910, 909997997),
		pack("การ์ตูน (Cartoony)", "Cartoony", 742637544, 742638445, 742640026, 742638842, 742637942, 742637151, 742636889),
		pack("ผู้เฒ่า (Elder)", "Elder", 845397899, 845400520, 845403856, 845386501, 845398858, 845396048, 845392038),
		pack("อัศวิน (Knight)", "Knight", 657595757, 657568135, 657552124, 657564596, 658409194, 657600338, 658360781),
		pack("จอมเวทย์ (Mage)", "Mage", 707742142, 707855907, 707897309, 707861613, 707853694, 707829716, 707826056),
		pack("โจรสลัด (Pirate)", "Pirate", 750781874, 750782770, 750785693, 750783738, 750782230, 750780242, 750779899),
		pack("หุ่นยนต์ (Robot)", "Robot", 616088211, 616089559, 616095330, 616091570, 616090535, 616087089, 616086039),
		pack("Rthro", "Rthro", 2510197257, 2510196951, 2510202577, 2510198475, 2510197830, 2510195892, 2510192778),
		pack("ของเล่น (Toy)", "Toy", 782841498, 782845736, 782843345, 782842708, 782847020, 782846423, 782843869),
		pack("ซอมบี้ (Zombie)", "Zombie", 616158929, 616160636, 616168032, 616163682, 616161997, 616157476, 616156119),
	}
	-- ตำแหน่งของ Animation ใต้สคริปต์ Animate (โครงสร้างจากไฟล์ Workspace ที่ส่งมา)
	local SLOT_PATHS = {
		idle1 = {"idle", "Animation1"}, idle2 = {"idle", "Animation2"},
		walk = {"walk", "WalkAnim"}, run = {"run", "RunAnim"}, jump = {"jump", "JumpAnim"},
		fall = {"fall", "FallAnim"}, climb = {"climb", "ClimbAnim"},
	}
	local function packId(p, key)
		if key == "idle1" then return p.idle[1] end
		if key == "idle2" then return p.idle[2] end
		return p[key]
	end

	-- {ชื่อไทย, ชื่ออังกฤษ, ไอดี} (ตัดท่าที่เล่นไม่ได้ออกแล้ว: BLACKPINK, KATSEYE, Lady Gaga, Man City, Cool Dance UGC)
	local DANCES = {
		{"Stray Kids - MANIAC", "Stray Kids - MANIAC", "15609995579"},
		{"Fashion Roadkill (เดินแบบรันเวย์)", "Fashion Roadkill (runway walk)", "14352340648"},
		{"Sturdy / East Coast Dance", "Sturdy / East Coast Dance", "14548619594"},
		{"Backflip (ตีลังกากลับหลัง)", "Backflip", "15693621070"},
		{"Quiet Waves / Zombie (ไอดีเดียวกัน)", "Quiet Waves / Zombie (same id)", "10714392151"},
		{"Line Dance", "Line Dance", "10714383856"},
		{"Secret Handshake Dance", "Secret Handshake Dance", "14548621256"},
		{"Floss Dance (แกว่งแขน)", "Floss Dance", "10714340543"},
		{"Dance Goofy (โยกตัวกวนๆ)", "Dance Goofy", "120452122477461"},
		{"Happy Dance Emote (จังหวะสนุก)", "Happy Dance Emote", "128940169811943"},
		{"Wall Lean (ยืนพิงกำแพง)", "Wall Lean", "114388371896974"},
		{"Cool Sitting Pose (นั่งไขว่ห้าง)", "Cool Sitting Pose", "13188649135858"},
		{"Prayer Movement (ประสานมือสไตล์อนิเมะ)", "Prayer Movement", "93009184159377"},
		{"Hero Landing (ลงพื้นซูเปอร์ฮีโร่)", "Hero Landing", "10714369624"},
		{"Air Guitar (ดีดกีตาร์อากาศ)", "Air Guitar", "10714061964"},
		{"Dab (ท่าแด็บ)", "Dab", "10714066964"},
		{"Sleep / Faint (แกล้งสลบ)", "Sleep / Faint", "10714360164"},
		{"Take The L (เยาะเย้ย)", "Take The L", "10714360343"},
		{"T Pose (ยืนกางแขน)", "T Pose", "10714389988"},
		{"Heisman Pose (โพสหลบ)", "Heisman Pose", "10714369325"},
		{"Fancy Feet (สับขาไว)", "Fancy Feet", "10714076981"},
		{"Idol / K-Pop Style Dance", "Idol / K-Pop Style Dance", "10714372526"},
	}

	local active = nil      -- แพ็กที่ใช้อยู่ (nil = ค่าเดิมของเกม)
	local orig = setmetatable({}, {__mode = "k"}) -- Animation -> AnimationId เดิม
	local runSpeed = 18     -- studs/s: เร็วกว่านี้ = ใช้ท่าวิ่งของแพ็ก
	local danceIdx, danceTrack = 0, nil
	local runTrack, runAnimator, runId, runFailT = nil, nil, nil, 0
	local dds = {}

	local function refreshAll()
		for _, d in ipairs(dds) do d.refresh() end
	end

	-- เขียนแพ็กที่เลือกลง Animate แล้วรีโหลด (คืน true ถ้าเจอสคริปต์ Animate)
	local function applyAll(ch)
		local an = ch and ch:FindFirstChild("Animate")
		if not an then return false end
		for key, pth in pairs(SLOT_PATHS) do
			local f = an:FindFirstChild(pth[1])
			local inst = f and f:FindFirstChild(pth[2])
			if inst and inst:IsA("Animation") then
				if orig[inst] == nil then orig[inst] = inst.AnimationId end
				if active then
					inst.AnimationId = "rbxassetid://" .. packId(active, key)
				else
					inst.AnimationId = orig[inst]
				end
			end
		end
		local hum = ch:FindFirstChildOfClass("Humanoid")
		local animator = hum and hum:FindFirstChildOfClass("Animator")
		an.Disabled = true
		if animator then
			for _, t in ipairs(animator:GetPlayingAnimationTracks()) do
				if t ~= danceTrack and t ~= runTrack then pcall(function() t:Stop(0.1) end) end
			end
		end
		an.Disabled = false
		return true
	end

	local function dropRun()
		if runTrack then
			local t = runTrack
			runTrack = nil
			pcall(function() t:Stop(0.1) t:Destroy() end)
		end
	end
	local function setPack(p)
		active = p
		dropRun()
		local ok = applyAll(LocalPlayer.Character)
		if not ok then
			toast("ยังไม่เจอสคริปต์ Animate ของตัวละคร", "Character Animate script not found")
		elseif p then
			toast("ใช้แพ็ก: " .. p[1], "Pack: " .. p[2])
		else
			toast("คืนค่าเดิมของเกมแล้ว", "Back to game default")
		end
		refreshAll()
	end

	-- ---------- ท่าเต้น ----------
	local setDanceStatus = K.status("ไม่ได้เต้นอยู่", "Not dancing", 28)
	local function stopDance()
		if danceTrack then
			local t = danceTrack
			danceTrack = nil
			pcall(function() t:Stop(0.2) t:Destroy() end)
		end
		danceIdx = 0
		setDanceStatus("ไม่ได้เต้นอยู่", "Not dancing")
		refreshAll()
	end
	local function playDance(i)
		if #DANCES == 0 then return end
		i = ((i - 1) % #DANCES) + 1
		local _, hum = myParts()
		local animator = hum and hum.Health > 0 and hum:FindFirstChildOfClass("Animator")
		if not animator then toast("ไม่มีตัวละครที่มีชีวิต", "No living character") return end
		if danceTrack then
			local t = danceTrack
			danceTrack = nil
			pcall(function() t:Stop(0.15) t:Destroy() end)
		end
		local d = DANCES[i]
		local a = Instance.new("Animation")
		a.AnimationId = "rbxassetid://" .. d[3]
		local ok, track = pcall(function() return animator:LoadAnimation(a) end)
		if not ok or not track then
			toast("โหลดท่านี้ไม่ได้", "Could not load this dance")
			return
		end
		track.Priority = Enum.AnimationPriority.Action4
		track.Looped = true
		track:Play(0.2)
		danceTrack, danceIdx = track, i
		setDanceStatus(string.format("กำลังเต้น: <b>%d. %s</b>", i, esc(d[1])), string.format("Dancing: <b>%d. %s</b>", i, esc(d[2])))
		refreshAll()
		-- ท่าที่โหลดไม่ขึ้นจะมีความยาว 0 ตลอด (เช่นไอดีที่เกมนี้เล่นไม่ได้)
		task.spawn(function()
			local t0 = os.clock()
			while danceTrack == track and track.Length == 0 and os.clock() - t0 < 4 do task.wait(0.1) end
			if danceTrack == track and track.Length == 0 then
				toast("ท่านี้ไม่ขึ้น (ไอดีอาจเล่นในเกมนี้ไม่ได้)", "This dance did not load (id may not play in this game)")
			end
		end)
	end

	-- ---------- ตัวเลือกแบบกด ^ ----------
	-- list = ตารางรายการ {th, en, ...} / getSel คืนลำดับที่เลือก (0 = ไม่เลือก) / onPick(idx) idx=0 คือแถวแรก (ค่าเดิม/ไม่เลือก)
	local function dropdown(th, en, list, defTh, defEn, getSel, onPick)
		local box = K.container()
		local head = mkCard(box, 40, 1)
		local ttl = mkLabel(head, 12, 0, 118, 40, "", 13)
		ttl.TextYAlignment = Enum.TextYAlignment.Center
		tr(ttl, th, en)
		local curLb = mkLabel(head, 128, 0, 212, 40, "", 12, GRAY, HUD_FONT, Enum.TextXAlignment.Right)
		curLb.TextYAlignment = Enum.TextYAlignment.Center
		local curE = tr(curLb, defTh, defEn)
		local arrow = new("TextButton", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(30, 26), BackgroundColor3 = Color3.fromRGB(32, 32, 32), BackgroundTransparency = 0.15, Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = WHITE, Text = "^", AutoButtonColor = false, ZIndex = 5}, head)
		corner(arrow, 8)
		stroke(arrow, Color3.fromRGB(110, 110, 110), 0.4, 1)
		fxFlat(arrow, Color3.fromRGB(58, 58, 58))
		local listF = new("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Visible = false, LayoutOrder = 2, ZIndex = 4}, box)
		new("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, listF)
		new("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10)}, listF)
		local rows = {}
		local D = {}
		function D.refresh()
			local sel = getSel()
			for _, r in ipairs(rows) do
				local on = (r.idx == sel)
				r.b.BackgroundColor3 = on and ACCENT or Color3.fromRGB(26, 26, 26)
				r.b.TextColor3 = on and onAccentText(ACCENT) or WHITE
			end
			if sel > 0 and list[sel] then
				curE.th, curE.en = sel .. ". " .. list[sel][1], sel .. ". " .. list[sel][2]
			else
				curE.th, curE.en = defTh, defEn
			end
			applyOne(curE)
		end
		function D.rebuild()
			for _, r in ipairs(rows) do r.b:Destroy() end
			rows = {}
			local function add(idx, nth, nen)
				local b = new("TextButton", {Size = UDim2.new(1, 0, 0, 30), LayoutOrder = idx, BackgroundColor3 = Color3.fromRGB(26, 26, 26), BackgroundTransparency = 0.15, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, AutoButtonColor = false, ZIndex = 5}, listF)
				corner(b, 8)
				stroke(b, Color3.fromRGB(110, 110, 110), 0.5, 1)
				new("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 8)}, b)
				tr(b, nth, nen)
				b.MouseButton1Click:Connect(function()
					sfx("click", nil, 1.6)
					onPick(idx)
					refreshAll()
				end)
				rows[#rows + 1] = {idx = idx, b = b}
			end
			add(0, defTh, defEn)
			for i, it in ipairs(list) do add(i, i .. ". " .. it[1], i .. ". " .. it[2]) end
			D.refresh()
		end
		local open = false
		arrow.MouseButton1Click:Connect(function()
			sfx("click", nil, 1.5)
			open = not open
			listF.Visible = open
			arrow.Text = open and "v" or "^"
		end)
		onAccent(function() D.refresh() end)
		dds[#dds + 1] = D
		D.rebuild()
		return D
	end

	local function selOf(list)
		return function()
			for i, p in ipairs(list) do
				if p == active then return i end
			end
			return 0
		end
	end

	-- ---------- หน้าจอ: แพ็กอนิเมชั่น ----------
	K.section("// แพ็กอนิเมชั่น (กด ^ เลือกอันเดียว ใช้ครบชุด)", "// ANIMATION PACKS (tap ^, one pick = full set)")
	dropdown("แพ็ก", "Pack", MY_PACKS, "ค่าเดิมของเกม", "Game default", selOf(MY_PACKS),
		function(idx) setPack(MY_PACKS[idx]) end)
	K.slider("วิ่งเมื่อเร็วกว่า (studs/วิ)", "Run when faster than (studs/s)", 10, 60, runSpeed,
		function(v) return string.format("%.0f", v) end,
		function(v) runSpeed = v end)
	K.buttons({
		{"↺ คืนค่าเดิมของเกม", "↺ Back to game default", function() setPack(nil) end},
	})

	-- ---------- หน้าจอ: ท่าเต้น ----------
	K.section("// ท่าเต้น", "// DANCES")
	local danceDD = dropdown("ท่าเต้น", "Dance", DANCES, "— ยังไม่เลือก (หยุด) —", "— none (stop) —",
		function() return danceIdx end,
		function(idx) if idx == 0 then stopDance() else playDance(idx) end end)
	K.buttons({
		{"◀ ก่อนหน้า", "◀ Previous", function()
			playDance((danceIdx == 0) and #DANCES or danceIdx - 1)
		end},
		{"หยุด", "Stop", function() stopDance() end},
		{"ถัดไป ▶", "Next ▶", function()
			playDance((danceIdx == 0) and 1 or danceIdx + 1)
		end},
	})

	-- ---------- ปุ่มเลขท่าเต้น: ย้ายตำแหน่งได้ ถูกใจกดล็อก (บันทึกไว้ในไฟล์ตั้งค่า) ----------
	K.section("// ปุ่มเลขท่าเต้น (แตะ = เล่น+เลือก)", "// DANCE NUMBER BUTTONS (tap = play + select)")
	local FS = PERSIST.favs or {}
	local order, locked = {}, {}
	do
		local seen = {}
		for _, v in ipairs(type(FS.order) == "table" and FS.order or {}) do
			v = tonumber(v)
			if v and DANCES[v] and not seen[v] then
				seen[v] = true
				order[#order + 1] = v
			end
		end
		for i = 1, #DANCES do
			if not seen[i] then order[#order + 1] = i end
		end
		for _, v in ipairs(type(FS.locked) == "table" and FS.locked or {}) do
			v = tonumber(v)
			if v and DANCES[v] then locked[v] = true end
		end
	end
	local function favSave()
		local lk = {}
		for i in pairs(locked) do lk[#lk + 1] = i end
		table.sort(lk)
		PERSIST.favs = {order = order, locked = lk}
		saveSettings()
	end
	local favSel = nil
	local setFavStatus = K.status("แตะเลขเพื่อเล่นและเลือกปุ่ม แล้วใช้ ◀ ▶ ย้าย หรือกดล็อกเมื่อถูกใจ", "Tap a number to play and select it, then use ◀ ▶ to move or lock your favorites", 34)
	local favBox = K.container()
	local grid = new("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 1, ZIndex = 4}, favBox)
	new("UIGridLayout", {CellSize = UDim2.fromOffset(40, 30), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Left}, grid)
	new("UIPadding", {PaddingLeft = UDim.new(0, 4), PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 2)}, grid)
	local favBtns = {}
	local function updateFavStatus()
		if favSel and DANCES[favSel] then
			local d = DANCES[favSel]
			local lk = locked[favSel]
			setFavStatus(string.format("เลือกปุ่ม %d: %s%s", favSel, esc(d[1]), lk and " (ล็อกแล้ว)" or ""),
				string.format("Selected %d: %s%s", favSel, esc(d[2]), lk and " (locked)" or ""))
		else
			setFavStatus("แตะเลขเพื่อเล่นและเลือกปุ่ม แล้วใช้ ◀ ▶ ย้าย หรือกดล็อกเมื่อถูกใจ", "Tap a number to play and select it, then use ◀ ▶ to move or lock your favorites")
		end
	end
	local function favRebuild()
		for _, b in ipairs(favBtns) do b:Destroy() end
		favBtns = {}
		for pos, di in ipairs(order) do
			local isLocked = locked[di] == true
			local isSel = (favSel == di)
			local isPlay = (danceIdx == di)
			local b = new("TextButton", {LayoutOrder = pos, BackgroundColor3 = isLocked and ACCENT or (isPlay and Color3.fromRGB(80, 80, 80) or Color3.fromRGB(30, 30, 30)), BackgroundTransparency = 0.1, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = isLocked and onAccentText(ACCENT) or WHITE, Text = tostring(di), AutoButtonColor = false, ZIndex = 5}, grid)
			corner(b, 8)
			stroke(b, isSel and WHITE or Color3.fromRGB(110, 110, 110), isSel and 0 or 0.5, isSel and 2 or 1)
			b.MouseButton1Click:Connect(function()
				sfx("click", nil, 1.6)
				favSel = di
				playDance(di)
			end)
			favBtns[#favBtns + 1] = b
		end
		updateFavStatus()
	end
	dds[#dds + 1] = {refresh = favRebuild, rebuild = favRebuild}
	onAccent(function() favRebuild() end)
	local function favMove(dir)
		if not favSel then toast("เลือกปุ่มก่อน (แตะเลข)", "Select a button first (tap a number)") return end
		if locked[favSel] then toast("ปุ่มนี้ล็อกอยู่ ปลดล็อกก่อนถึงจะย้ายได้", "Locked: unlock it before moving") return end
		local pos = table.find(order, favSel)
		if not pos then return end
		local target = pos + dir
		while order[target] and locked[order[target]] do target = target + dir end -- ข้ามปุ่มที่ล็อกไว้
		if not order[target] then return end
		order[pos], order[target] = order[target], order[pos]
		favSave()
		favRebuild()
	end
	K.buttons({
		{"◀ ย้ายซ้าย", "◀ Move left", function() favMove(-1) end},
		{"ล็อก / ปลดล็อก", "Lock / Unlock", function()
			if not favSel then toast("เลือกปุ่มก่อน (แตะเลข)", "Select a button first (tap a number)") return end
			if locked[favSel] then locked[favSel] = nil else locked[favSel] = true end
			favSave()
			favRebuild()
		end},
		{"ย้ายขวา ▶", "Move right ▶", function() favMove(1) end},
	})

	-- ---------- เพิ่มท่าเต้นเอง (ลงในรายการ + ปุ่มเลข) ----------
	K.section("// เพิ่มท่าเต้นเอง", "// ADD YOUR OWN DANCE")
	local nameBox = K.input("ชื่อ (ที่จะแสดงในรายการ)", "Name (shown in the list)", "", "My dance", function() end)
	local idBox = K.input("ไอดี (ตัวเลข)", "ID (number)", "", "123456789", function() end)
	K.buttons({
		{"+ เพิ่มท่าเต้น", "+ Add dance", function()
			local id = string.match(idBox.Text, "%d+")
			if not id then toast("ไอดีต้องเป็นตัวเลข", "ID must be a number") return end
			local name = string.match(nameBox.Text, "^%s*(.-)%s*$")
			if name == "" then name = id end
			DANCES[#DANCES + 1] = {name, name, id}
			order[#order + 1] = #DANCES
			danceDD.rebuild()
			favSave()
			favRebuild()
			toast("เพิ่มแล้ว: " .. name, "Added: " .. name)
		end},
	})
	K.status("ท่าเต้นเล่นวนจนกดหยุดหรือตาย ท่าที่เล่นไม่ได้ในเกมนี้จะมีข้อความแจ้ง ไอดีท่าเต้นเป็น R15 ท่าเต้นที่เพิ่มเองอยู่ถึงรันสคริปต์ใหม่ แต่ลำดับ/ล็อกของปุ่มเลขบันทึกไว้ ยังไม่ได้ทดสอบกับเกมจริง",
		"Dances loop until you press Stop or die. A notice shows if one will not play in this game. IDs are R15. Added dances last until the script is re-run; button order and locks are saved. Not tested live.", 76)

	-- ---------- ท้ายสุด: แอนิเมชั่นของ Roblox (ชุดทางการ) ----------
	K.section("// แอนิเมชั่นของ Roblox (ชุดทางการ)", "// ROBLOX OFFICIAL PACKS")
	dropdown("แพ็ก Roblox", "Roblox pack", RB_PACKS, "ค่าเดิมของเกม", "Game default", selOf(RB_PACKS),
		function(idx) setPack(RB_PACKS[idx]) end)
	K.buttons({
		{"◀ ก่อนหน้า", "◀ Previous", function()
			local cur = selOf(RB_PACKS)()
			setPack(RB_PACKS[(cur == 0) and #RB_PACKS or ((cur - 2) % #RB_PACKS) + 1])
		end},
		{"↺ ค่าเดิม", "↺ Default", function() setPack(nil) end},
		{"ถัดไป ▶", "Next ▶", function()
			local cur = selOf(RB_PACKS)()
			setPack(RB_PACKS[(cur % #RB_PACKS) + 1])
		end},
	})
	K.status("ไอดีทุกชุดมาจากเอกสารทางการของ Roblox ครบ ยืน/เดิน/วิ่ง/กระโดด/ตก/ปีน ตายแล้วเกิดใหม่จะใส่ชุดที่เลือกไว้ให้เอง ไม่ได้ทดสอบกับเกมจริง ถ้าเกมนี้ใช้สคริปต์เคลื่อนไหวของตัวเอง ท่าบางอย่างอาจไม่เปลี่ยน",
		"All IDs come from Roblox's official docs: idle/walk/run/jump/fall/climb. The picked set is re-applied after respawn. Not tested live. If the game uses its own movement script, some poses may not change.", 62)

	-- ---------- ท่าวิ่ง: แทร็กแยกเมื่อความเร็วเกินค่าที่ตั้ง ----------
	local stopFrame = onFrame(function()
		local pickId = active and active.run
		if not pickId then
			if runTrack then dropRun() end
			return
		end
		local _, hum, root = myParts()
		local animator = hum and hum.Health > 0 and hum:FindFirstChildOfClass("Animator")
		if not (animator and root) then
			if runTrack then dropRun() end
			return
		end
		if runTrack and (runAnimator ~= animator or runId ~= pickId) then dropRun() end
		local v = root.AssemblyLinearVelocity
		local speed = Vector3.new(v.X, 0, v.Z).Magnitude
		local want = (not danceTrack) and speed > runSpeed and hum.MoveDirection.Magnitude > 0 and hum.FloorMaterial ~= Enum.Material.Air
		if want then
			if not runTrack then
				if os.clock() < runFailT then return end
				local a = Instance.new("Animation")
				a.AnimationId = "rbxassetid://" .. pickId
				local ok, t = pcall(function() return animator:LoadAnimation(a) end)
				if not ok or not t then
					runFailT = os.clock() + 5
					return
				end
				t.Priority = Enum.AnimationPriority.Movement
				t.Looped = true
				runTrack, runAnimator, runId = t, animator, pickId
			end
			if not runTrack.IsPlaying then runTrack:Play(0.2) end
		elseif runTrack and runTrack.IsPlaying then
			runTrack:Stop(0.2)
		end
	end)

	-- เกิดใหม่: ท่าเต้นหาย ใส่แพ็กที่เลือกไว้ให้ใหม่
	local charConn = LocalPlayer.CharacterAdded:Connect(function(ch)
		danceTrack, danceIdx, runTrack = nil, 0, nil
		setDanceStatus("ไม่ได้เต้นอยู่", "Not dancing")
		refreshAll()
		task.spawn(function()
			local an = ch:WaitForChild("Animate", 10)
			local hum = ch:WaitForChild("Humanoid", 10)
			if not (an and hum) then return end
			task.wait(0.5)
			if ch.Parent and active then pcall(applyAll, ch) end
		end)
	end)

	onCleanup(function()
		charConn:Disconnect()
		stopFrame()
		active = nil
		pcall(applyAll, LocalPlayer.Character)
		dropRun()
		if danceTrack then
			local t = danceTrack
			danceTrack = nil
			pcall(function() t:Stop(0.1) t:Destroy() end)
		end
	end)
end


guard("esp", buildEsp)
guard("fling", buildFling)
guard("warp", buildWarp)
guard("murder", buildMurder)
guard("sheriff", buildSheriff)
guard("farm", buildFarm)
guard("event", buildEvent)
guard("music", buildMusic)
guard("decor", buildDecor)
guard("player", buildPlayer)
guard("fx", buildFx)
guard("anim", buildAnim)

-- เปิดฟังก์ชันที่บันทึกไว้ (เฉพาะเมื่อเปิดตัวเลือกออโต้ไว้ ไม่งั้นรันใหม่ = ปิดหมด)
if AUTO_TOGGLES then
	task.spawn(function()
		task.wait(0.5)
		for key in pairs(SAVED_TOGGLES) do
			local e = TogReg[key]
			if e then pcall(e.apply, true) end
		end
	end)
end

end
guard("games", __games)

end

local __ok, __err = xpcall(__main, function(e) return tostring(e) .. "\n" .. debug.traceback("", 2) end)
if not __ok then showError("main", __err) end
