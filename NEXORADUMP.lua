--[[
	NEXORA HUB - Key System (Monochrome)
	สคริปต์ไฟล์เดียว รันผ่าน executor ได้เลย (รวมทุกส่วนแล้ว)
	- ธีมขาวดำ 2 แบบ (Obsidian / Snow) เปลี่ยนสีแบบ tween
	- ปุ่มธงชาติไทย / อังกฤษ สลับภาษาได้ (จำค่าไว้ใน NexoraHub/lang.txt)
	- ไอคอน Lucide (zap / key-round / globe / message-circle-text) ฝังเป็น PNG ในสคริปต์
	  ต้องการ writefile + getcustomasset ถ้า executor ไม่รองรับจะใช้ตัวอักษรแทนอัตโนมัติ
]]

local Players            = game:GetService("Players")
local TweenService       = game:GetService("TweenService")
local HttpService        = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local UserInputService   = game:GetService("UserInputService")
local player = Players.LocalPlayer

-- ════════ ตั้งค่า ════════
local CONFIG = {
	SHOP_API     = "https://nexora-shop.aten131012.workers.dev",
	PRODUCT_NO   = "", -- เลขสินค้าที่เปิดสคริปต์นี้ได้ เช่น "1001" (ว่าง = ไม่รับคีย์ NEX-SHOP)
	NAME         = "NEXORA HUB",
	LOGO_ID      = "rbxassetid://76668825582999",
	API          = "https://nexorakeyapi.aten131012.workers.dev",
	KEY_URL      = "https://nexorashop.aten131012.workers.dev/",
	WEBSITE_URL  = "https://nexorakey.aten131012.workers.dev/",
	DISCORD_URL  = "https://discord.gg/vHRMNpDsQ4",
	DISCORD_CODE = "vHRMNpDsQ4",
	SCRIPT_URL   = "https://raw.githubusercontent.com/aten131012-dot/nexora/refs/heads/main/Dump.lua",
	REFRESH_SEC  = 60, -- รีเฟรชจำนวนคนในดิสทุกกี่วินาที
}
-- เกมที่รองรับ ใส่ PlaceId = true เช่น [1234567890] = true
local SUPPORTED = {}

local FOLDER    = "NexoraHub"
local LANG_FILE = FOLDER .. "/lang.txt"

local THEMES = {
	{ name = "Obsidian",
	  bg = Color3.fromRGB(24, 24, 24), bg2 = Color3.fromRGB(8, 8, 8), panel = Color3.fromRGB(34, 34, 34),
	  input = Color3.fromRGB(15, 15, 15), line = Color3.fromRGB(66, 66, 66), accent = Color3.fromRGB(242, 242, 242),
	  accentText = Color3.fromRGB(12, 12, 12), text = Color3.fromRGB(255, 255, 255), sub = Color3.fromRGB(150, 150, 150) },
	{ name = "Snow",
	  bg = Color3.fromRGB(246, 246, 246), bg2 = Color3.fromRGB(222, 222, 222), panel = Color3.fromRGB(255, 255, 255),
	  input = Color3.fromRGB(236, 236, 236), line = Color3.fromRGB(190, 190, 190), accent = Color3.fromRGB(16, 16, 16),
	  accentText = Color3.fromRGB(255, 255, 255), text = Color3.fromRGB(14, 14, 14), sub = Color3.fromRGB(112, 112, 112) },
}
local themeIndex = 1
local WHITE = Color3.new(1, 1, 1)

local httpRequest = (syn and syn.request) or (http and http.request) or http_request or request

local HWID
do
	local ok, id = false, nil
	if gethwid then ok, id = pcall(gethwid) end
	if not (ok and id and id ~= "") then
		ok, id = pcall(function() return game:GetService("RbxAnalyticsService"):GetClientId() end)
	end
	HWID = (ok and id and id ~= "") and tostring(id) or tostring(player.UserId)
end

-- ════════ จำคีย์ + ข้ามหน้าใส่คีย์ถ้ายังไม่หมดอายุ ════════
-- แยกไฟล์คีย์ตามสคริปต์ ไม่ให้สคริปต์ตัวหนึ่งไปใช้/นับคีย์ของอีกตัว
local KEY_FILE      = FOLDER .. "/key_dump.txt"
local OFFLINE_GRACE = 6 * 3600 -- ไฟล์คีย์แบบเก่า (ไม่มีวันหมดอายุ): ถ้าเพิ่งตรวจผ่านภายในกี่วินาที ให้ข้ามหน้าใส่คีย์ได้
-- true  = เข้าเร็วสุด: ถ้าคีย์ที่จำไว้ยังไม่หมดอายุ จะรันสคริปต์ทันที แล้วตรวจคีย์กับเซิร์ฟเวอร์เบื้องหลัง
--         (ข้อแลกเปลี่ยน: คีย์ที่ถูกเพิกถอนจะรันผ่านได้อีก 1 รอบ แล้วไฟล์คีย์จะถูกลบ)
-- false = ตรวจคีย์กับเซิร์ฟเวอร์ให้ผ่านก่อนค่อยรัน (ช้ากว่านิดหน่อย แต่เข้มกว่า)
local FAST_START = true

-- ไฟล์เก็บ 3 บรรทัด: คีย์ / เวลา (os.time) ที่ตรวจผ่านล่าสุด / เวลาหมดอายุของคีย์ (0 = ถาวร)
local function saveKey(k, exp)
	if not writefile then
		warn("[NEXORA KEY] executor ไม่รองรับ writefile จึงจำคีย์ไม่ได้")
		return
	end
	local okW, errW = pcall(function()
		if makefolder and not (isfolder and isfolder(FOLDER)) then makefolder(FOLDER) end
		writefile(KEY_FILE, k .. "\n" .. tostring(os.time()) .. (type(exp) == "number" and ("\n" .. tostring(math.floor(exp))) or ""))
	end)
	if not okW then warn("[NEXORA KEY] เขียนไฟล์คีย์ไม่สำเร็จ:", errW) end
end

local function clearKey()
	pcall(function()
		if isfile and isfile(KEY_FILE) then
			if delfile then delfile(KEY_FILE) elseif writefile then writefile(KEY_FILE, "") end
		end
	end)
end

-- คืน key, lastOk (os.time ที่ตรวจผ่านล่าสุด), exp (เวลาหมดอายุของคีย์ 0 = ถาวร / nil ถ้าเป็นไฟล์แบบเก่า)
local function loadKey()
	local k, lastOk, exp
	pcall(function()
		if isfile and readfile and isfile(KEY_FILE) then
			local raw = readfile(KEY_FILE)
			k = raw:match("^%s*(%S+)")
			lastOk = tonumber(raw:match("^%s*%S+%s+(%d+)"))
			exp = tonumber(raw:match("^%s*%S+%s+%d+%s+(%d+)"))
		end
	end)
	if k == "" then k = nil end
	return k, lastOk, exp
end

-- คืน "valid" | "invalid" (เซิร์ฟเวอร์ยืนยันชัดเจนว่าคีย์หมดอายุ/ผิด/ผูกเครื่องอื่น)
--      | "error" (เน็ต/เซิร์ฟเวอร์มีปัญหา หรือคำตอบไม่ชัดเจน -> ห้ามลบคีย์)
-- คีย์ NEX-SHOP ตรวจกับร้าน ส่วนคีย์ NEXORA ตรวจกับระบบคีย์หลัก
-- คีย์ NEX-SHOP รองรับทุกสินค้า: ส่งเลขสินค้าที่อยู่ในตัวคีย์เอง (NEX-SHOP-<เลขสินค้า>-...)
local function productOf(k)
	return tostring(k):upper():match("^NEX%-SHOP%-(%d+)%-") or ""
end
local function checkUrl(k)
	if tostring(k):upper():sub(1, 9) == "NEX-SHOP-" then
		return CONFIG.SHOP_API .. "/api/key/check"
	end
	return CONFIG.API .. "/api/validate"
end

local function quickCheck(k)
	if not httpRequest then return "error", "nohttp" end
	local why = "error"
	for attempt = 1, 2 do
		local done, ok, res = false, false, nil
		task.spawn(function()
			ok, res = pcall(httpRequest, {
				Url = checkUrl(k),
				Method = "POST",
				Headers = { ["Content-Type"] = "application/json" },
				Body = HttpService:JSONEncode({ key = k, hwid = HWID, product = productOf(k) }),
			})
			done = true
		end)
		local t0 = os.clock()
		while not done and os.clock() - t0 < 8 do task.wait(0.1) end

		if done and ok and type(res) == "table" then
			local code = res.StatusCode or 0
			local ok2, d = pcall(function() return HttpService:JSONDecode(res.Body) end)
			local data = (ok2 and type(d) == "table") and d or nil
			local failed = data and (data.error or data.valid == false or data.success == false or data.ok == false)

			if code == 200 and not failed then return "valid", nil, data end

			local e = data and data.error
			if e == "invalid_key" or e == "expired" or e == "hwid_mismatch" then
				return "invalid", e
			end
			if code == 200 and failed and not e then return "invalid", "rejected" end

			-- 429 / 5xx / 4xx ที่ไม่รู้ที่มา (เช่น Cloudflare บล็อก) = ไม่ใช่คีย์หมดอายุ
			why = "http " .. tostring(code) .. " " .. tostring(res.Body or ""):sub(1, 120)
			if code ~= 0 and code ~= 429 and code < 500 then break end -- 4xx ลองซ้ำไปก็เหมือนเดิม
		else
			why = "no response"
		end
		if attempt == 1 then task.wait(1.5) end
	end
	return "error", why
end


-- ════════ คีย์อยู่ได้ตามที่ซื้อ: หมดอายุ/ถูกปิดระหว่างเล่น = หยุด ════════
CONFIG.CHECK_SEC = 300      -- ตรวจกับเซิร์ฟเวอร์ซ้ำทุก 5 นาที
CONFIG.KICK = true          -- false = แค่เตือน ไม่เตะออกจากเกม
local function expireStop()
	local env = (getgenv and getgenv()) or _G
	env.NEXORA_ACTIVE = false -- สคริปต์หลักใช้ค่านี้หยุดลูปได้
	clearKey()
	local msg = "NEXORA HUB: คีย์หมดอายุหรือใช้ไม่ได้แล้ว"
	if CONFIG.KICK then player:Kick(msg) else warn(msg) end
end
local function startWatch(key)
	if CONFIG.watching or not key then return end
	CONFIG.watching = true
	local env = (getgenv and getgenv()) or _G
	env.NEXORA_ACTIVE = true
	task.spawn(function()
		local expires, nextCheck = nil, 0
		while true do
			-- ถึงเวลาตรวจ หรือถึงเวลาหมดอายุ: ให้เซิร์ฟเวอร์เป็นคนตัดสิน (นาฬิกาเครื่องเชื่อไม่ได้)
			if os.clock() >= nextCheck or (expires and expires > 0 and os.time() >= expires) then
				nextCheck = os.clock() + CONFIG.CHECK_SEC
				local r, _, info = quickCheck(key)
				if r == "invalid" then return expireStop() end
				if r == "valid" and info then
					expires = tonumber(info.expires)
					if expires and expires > 0 and os.time() >= expires then expires = nil end
				end
			end
			task.wait(10)
		end
	end)
end

-- ดาวน์โหลดสคริปต์หลักล่วงหน้า ขนานกับการตรวจคีย์ (เดิมรอตรวจคีย์เสร็จก่อนค่อยโหลด = ช้าเป็น 2 เท่า)
local function fetchScript()
	local okG, body = pcall(function() return game:HttpGet(CONFIG.SCRIPT_URL) end)
	if okG and type(body) == "string" and #body > 0 then return body end
	if httpRequest then
		local okQ, res = pcall(httpRequest, { Url = CONFIG.SCRIPT_URL, Method = "GET" })
		if okQ and type(res) == "table" and res.StatusCode == 200 and type(res.Body) == "string" and #res.Body > 0 then
			return res.Body
		end
	end
	return nil
end

local prefetch = { started = false, done = false, src = nil }
local function startPrefetch()
	if prefetch.started then return end
	prefetch.started = true
	task.spawn(function()
		prefetch.src = fetchScript()
		prefetch.done = true
	end)
end
local function getScript()
	startPrefetch()
	local t0 = os.clock()
	while not prefetch.done and os.clock() - t0 < 20 do task.wait(0.05) end
	return prefetch.src or fetchScript() -- ถ้าโหลดล่วงหน้าพลาด ลองอีกรอบตรง ๆ
end

do
	local saved, lastOk, savedExp = loadKey()
	if saved then
		startPrefetch()
		local now = os.time()
		-- จากที่จำไว้ คีย์น่าจะยังไม่หมดอายุไหม (คีย์ถาวร = 0 / ไฟล์แบบเก่าดูจากเวลาที่ตรวจผ่านล่าสุด)
		local trusted
		if savedExp then
			trusted = (savedExp == 0) or (now < savedExp)
		else
			trusted = (lastOk ~= nil) and (now - lastOk) >= 0 and (now - lastOk) < OFFLINE_GRACE
		end
		local fast = FAST_START and trusted

		local r, why, info
		if fast then
			r = "valid" -- รันทันที ไม่รอผลตรวจ
			task.spawn(function() -- ตรวจจริงเบื้องหลัง
				local rr, ww, ii = quickCheck(saved)
				if rr == "valid" then
					saveKey(saved, (ii and tonumber(ii.expires)) or savedExp)
					startWatch(saved)
				elseif rr == "invalid" then
					warn("[NEXORA KEY] คีย์ใช้ไม่ได้แล้ว (ตรวจเบื้องหลัง):", ww)
					expireStop()
					pcall(function()
						game:GetService("StarterGui"):SetCore("SendNotification", {
							Title = "NEXORA HUB",
							Text = "คีย์หมดอายุหรือใช้ไม่ได้แล้ว รอบหน้าต้องใส่คีย์ใหม่",
							Duration = 8,
						})
					end)
				else
					warn("[NEXORA KEY] ตรวจคีย์เบื้องหลังไม่ได้ชั่วคราว:", ww)
				end
			end)
		else
			r, why, info = quickCheck(saved)
			if r == "error" then
				warn("[NEXORA KEY] ตรวจคีย์ไม่ได้ชั่วคราว:", why)
				-- เซิร์ฟเวอร์ตอบไม่ได้: ถ้าคีย์น่าจะยังไม่หมดอายุ ให้ผ่านไปก่อน
				if trusted then r = "valid" end
			end
		end

		if r == "valid" then
			local src = getScript()
			if src then
				if not fast then
					saveKey(saved, (info and tonumber(info.expires)) or savedExp) -- ต่ออายุเวลาตรวจผ่านล่าสุด + จำวันหมดอายุ
					startWatch(saved)
				end
				local fn, cerr = loadstring(src)
				if fn then
					local okR, errR = pcall(fn)
					if not okR then warn("NEXORA run:", errR) end
				else
					warn("NEXORA compile:", cerr)
				end
				return -- รันสคริปต์เลย ไม่ขึ้นหน้าใส่คีย์
			end
			warn("[NEXORA KEY] คีย์ผ่าน แต่โหลดสคริปต์หลักไม่ได้ (เช็ก SCRIPT_URL)")
			-- โหลดสคริปต์หลักไม่ได้ → ตกลงไปขึ้นหน้าใส่คีย์ตามปกติ (คีย์ยังอยู่ในไฟล์)
		elseif r == "invalid" then
			warn("[NEXORA KEY] คีย์ใช้ไม่ได้แล้ว:", why)
			clearKey() -- เซิร์ฟเวอร์ยืนยันว่าหมดอายุ/ผิด/ผูกเครื่องอื่น → ลบทิ้ง
		end
		-- r == "error" → เก็บคีย์ไว้ แล้วขึ้นหน้าใส่คีย์ชั่วคราว
	elseif not (isfile and readfile and writefile) then
		warn("[NEXORA KEY] executor ไม่รองรับ isfile/readfile/writefile จึงจำคีย์ไม่ได้ ต้องใส่คีย์ทุกครั้ง")
	end
end

-- ════════ ภาษา ════════
local LANG = "th"
pcall(function()
	if isfile and readfile and isfile(LANG_FILE) then
		local v = readfile(LANG_FILE)
		if v == "th" or v == "en" then LANG = v end
	end
end)

local STR = {
	th = {
		subtitle = "ระบบคีย์", license = "คีย์สำหรับใช้งาน", placeholder = "วางคีย์ของคุณที่นี่",
		btn_submit = "ตรวจสอบคีย์", btn_checking = "กำลังตรวจสอบ...", btn_verified = "ยืนยันแล้ว", btn_getkey = "รับคีย์",
		detected = "เกมที่ตรวจพบ", executor = "ตัวรัน", status = "สถานะ",
		st_required = "ต้องใช้คีย์", st_checking = "กำลังตรวจสอบ...", st_verified = "ยืนยันแล้ว",
		game_loading = "กำลังโหลด...", game_unknown = "ไม่ทราบชื่อเกม",
		game_unsupported = "ไม่อยู่ในรายการ", game_supported = "รองรับ",
		welcome = "ยินดีต้อนรับกลับ", online = "ออนไลน์", offline = "ออฟไลน์", website = "เว็บไซต์",
		hint_ready = "วางคีย์ แล้วกดตรวจสอบ", hint_checking = "กำลังติดต่อเซิร์ฟเวอร์...",
		hint_ok = "ยืนยันสำเร็จ กำลังโหลดสคริปต์", hint_fail = "ตรวจสอบไม่ผ่าน ลองใหม่อีกครั้ง",
		t_empty = "ยังไม่ได้ใส่คีย์", m_empty = "วางคีย์ในช่องก่อนนะ",
		t_ok = "คีย์ถูกต้อง", m_ok = "กำลังโหลดสคริปต์...",
		t_keycopy = "คัดลอกลิงก์คีย์แล้ว", t_disccopy = "คัดลอกลิงก์ Discord แล้ว", t_webcopy = "คัดลอกลิงก์เว็บแล้ว",
		m_copied = "ลิงก์อยู่ในคลิปบอร์ดแล้ว", t_copyfail = "คัดลอกไม่สำเร็จ", m_copyfail = "ไม่รองรับคลิปบอร์ด",
		t_theme = "ธีม: ", m_theme = "เปลี่ยนธีมแล้ว", t_lang = "ภาษา: ไทย", m_lang = "เปลี่ยนภาษาแล้ว",
		e_key_t = "คีย์ไม่ถูกต้อง", e_key_m = "ไม่พบคีย์นี้ในระบบ",
		e_dev_t = "อุปกรณ์ไม่ตรงกัน", e_dev_m = "คีย์ผูกกับอุปกรณ์อื่นอยู่",
		e_exp_t = "คีย์หมดอายุ", e_exp_m = "กรุณาขอคีย์ใหม่",
		e_srv_t = "เซิร์ฟเวอร์ผิดพลาด", e_srv_m = "ลองใหม่อีกครั้งในอีกสักครู่",
		e_http_t = "ไม่รองรับ", e_http_m = "executor ไม่มี HTTP request",
	},
	en = {
		subtitle = "Key System", license = "License key", placeholder = "Paste your key here",
		btn_submit = "Verify key", btn_checking = "Checking...", btn_verified = "Verified", btn_getkey = "Get a key",
		detected = "Detected game", executor = "Executor", status = "Status",
		st_required = "Key required", st_checking = "Checking...", st_verified = "Verified",
		game_loading = "Loading...", game_unknown = "Unknown game",
		game_unsupported = "Not in our list", game_supported = "Supported",
		welcome = "Welcome Back", online = "Online", offline = "Offline", website = "Website",
		hint_ready = "Paste your key, then verify.", hint_checking = "Contacting server...",
		hint_ok = "Verified. Loading script...", hint_fail = "Verification failed. Try again.",
		t_empty = "Empty key", m_empty = "Paste your key in the box first.",
		t_ok = "Key accepted", m_ok = "Loading script...",
		t_keycopy = "Key link copied", t_disccopy = "Discord link copied", t_webcopy = "Website link copied",
		m_copied = "The link is in your clipboard.", t_copyfail = "Copy failed", m_copyfail = "Clipboard not supported.",
		t_theme = "Theme: ", m_theme = "Theme applied.", t_lang = "Language: English", m_lang = "Language changed.",
		e_key_t = "Invalid key", e_key_m = "This key does not exist.",
		e_dev_t = "Device mismatch", e_dev_m = "Key is bound to another device.",
		e_exp_t = "Key expired", e_exp_m = "Get a new key.",
		e_srv_t = "Server error", e_srv_m = "Try again in a moment.",
		e_http_t = "Unsupported", e_http_m = "Executor has no HTTP request.",
	},
}
local function T(k) return STR[LANG][k] or STR.en[k] or k end

-- ════════ ไอคอน (PNG ฝังในสคริปต์) ════════
local ICON_DATA = {
	zap = "iVBORw0KGgoAAAANSUhEUgAAACgAAAAoBAMAAAB+0KVeAAAAMFBMVEUAAAD///////////////////////////////8AAAAAAAAAAAAAAAAAAAAAAAAAAABOBIVFAAAAEHRSTlMA/UsNMpSrcdMAAAAAAAAATH+2oAAAAT9JREFUeNqFk8FKAzEURU+STrVYal+h0IUw476LblwWZud2vkDwD5T+mT+iK3fi7FoUSkDF1raOiySdjArNanLnJO/ddwkcWJezv5oWKdyXqsVzS/LifteghU3+S0xp9ymborZ0MrKmmKLKPhYAE0A4fZsnTw0yRZUVW2JRW3qY0KCuQcZMY1FbemB9nWBGBsD1yG9NKG0xz+YjOp6iSlB8iYxmnnQg+gjYPb470oFsc4B1ARqMpQfAnYgMmYCC9ola7vtIupVFw4arurkzCjBwnAzWIunCN7NaoCDpArReXSRqCRq+IdR2dtGwu7iJJx25v5UJaJEsHnI/eahBH0frvvoMdvekQkU3enHMNJSuj3dW1mYrNW9klFPWYJi/DH0kEVlRxaD+z4yPmF18oxO3BU3XbuAyyv95BNmhZ/IDE3xQAkaS3EcAAAAASUVORK5CYII=",
	key = "iVBORw0KGgoAAAANSUhEUgAAACgAAAAoBAMAAAB+0KVeAAAAMFBMVEUAAAD///////////////////////////////8AAAAAAAAAAAAAAAAAAAAAAAAAAABOBIVFAAAAEHRSTlMA/UwvEZCv0m0AAAAAAAAAMlhCkgAAAXpJREFUeNqFkj1LA0EQhp/dXBKLYDIGLURCbEQIaJRgnUYb0wQLISIYFFu1slEwYG/jD0jlH7C1uMpSUtiKqSQWiVeJ+HGx2PvYBMFtZnj23Xd2dgf+WAkrd9YO33pj+2siIlujbENEROQA0JFPycTbquVZdqmnZ5eefmr3cZETOQBoyUzsmJJps9mUi8izxCYA3y9cR7BM1yR3qMhSpoFEcx+aEmKd1X1I53hl3lvWYbe7wGejAUW6joEKD0jdAG5uL1AOAfhq7AC0nfB4DvCvgGonbNOfeHwPLqI+FqNCfvQIKTeAtagLx/WDPOkyF55mGMAauhPAM2omSYqU4z+pmqwueYAKzoJI3rx88oVCD1aejyr3UOhZQh1/XOjobBu2b25A3dV9khk4fcgWzu3SKhAFqyV5QMmlPRkiRUBJMUY6geqyfpKzdXqID5k2WEqls0MPATWwlCakpwb2oJrwOTKsDigZH2+tbZcQfh8DZEagglWPyQ7/rl+yN0xwu+zctwAAAABJRU5ErkJggg==",
	globe = "iVBORw0KGgoAAAANSUhEUgAAACgAAAAoBAMAAAB+0KVeAAAAMFBMVEUAAAD///////////////////////////////8AAAAAAAAAAAAAAAAAAAAAAAAAAABOBIVFAAAAEHRSTlMA/cQPLm+vkE4AAAAAAAAAyheMWAAAAchJREFUeNp90j1rFUEUgOFnZ3djGnEHoiIqxsJGRBcbBUHvlTSKwtVG8AvzD/wJ/hn7FGJ9VbBeRaKF6A0KKggZJJiPm5u12MQgilMcZt4zwxzOefnHyn9v5s5Off0zV9yMMcYTve6UdexoAuXJIQTI73XM+G39G15cUCIb2Pi8A6cbxTHloP3RM3m0/fv1UXm4TVVKS69uvWtWCBRDt5ueo68Vk0XrXQX9uF8eDzAfazfiDIGRO4ItRmY9FQimUzk0cZeXGpuDcU9ua9pHdTKS7RmvtllaS8El95iVaAUWrQgqQ6qyYTLI2JTJra9/ZCn8xPEPa9pDq6tBysm1UKupWyHfbanhdiYr9mYVy1mFNkXadKbItMt0gWWowr9mVLT+ep7kcUYX6MeafqzD9pgK6EGlCZMqY2ICjYYqE9TjmqqDJflCLkhmqduaPLUEreCZFyQDSi2nXBMEeW1oxJZNeTISul5PecIFDxSpHAo0HpsIzGpc7epQxPjQfOwV8aBzMfbI2boyWjzxLY2PpXZj7t2eN502T4y/HLByxvz9Bed3VOw3uxJ/37Hu+YMdNnXkb2mz07vS2vzUh5mObd9Efnnf+8Z/1i/4q5//0qUPCQAAAABJRU5ErkJggg==",
	chat = "iVBORw0KGgoAAAANSUhEUgAAACgAAAAoBAMAAAB+0KVeAAAAMFBMVEUAAAD///////////////////////////////8AAAAAAAAAAAAAAAAAAAAAAAAAAABOBIVFAAAAEHRSTlMA/cYRSS5uro0AAAAAAAAAqzOfPAAAAbtJREFUeNp9kjFrU1EUx3/33ncTWqPJaQ2Jg9KAiBRKn0KKICUvk1BEKwUVBFE6ODmEOrp0dulH8BuYXYQsbqW8ItoWHJ5bQBsymHaQ5Drcl6RPimc6/P7n3MP9nwPnhJlk9bu57j/a05qI3FjPsG0REZGKpwrAvt1J1Xw1Hr/ZaMPWzP5aIx7aXioHIlXf91IkSmFTqmH6dksu+8yKvBhPzIn4nttj1XfNg4aH3J/CzwSgsAXVo14EcJ9ge6fRVuRn9bG55OuWO9xKiolmkdcTBxL4ygBNSJuhH69CGGKAWiXrTWsOY5weZOBM96bWjLKVJQgcCnj10ZONdyQsqNwF18cW0jLVQ5WW9Xk70iMM/HnsnZdNCAEr5WxZU9b1yG9kGhFt466cnmbgj9FAE7kQ0xIR2QKwfYdB9aPYHAB8OQGs1Seab3RwAP5razwjwAHD60VQP4+BsJMAeVk4MyaQCmgWic7AVQqgKdGfsjsxS6mp00OrSRkwHOV/rzxZLR8C5nnMUgIquGgefAC1sRc/uvqe+e+AmljpT7GbWgdU0mOy1YlVc5uYeyIib8b+Y5q/YqAu13Zj/hN/AdcXZHixAh7EAAAAAElFTkSuQmCC",
	moon = "iVBORw0KGgoAAAANSUhEUgAAACgAAAAoBAMAAAB+0KVeAAAAMFBMVEUAAAD///////////////////////////////8AAAAAAAAAAAAAAAAAAAAAAAAAAABOBIVFAAAAEHRSTlMA/RDMro9qTDEAAAAAAAAAicnH/QAAAWNJREFUeNqtkrtOAlEURdecGcCEQg5grCRDiBUN2JNAYewMjSXEwg+AxA+wMHYWdpbG+AF2/oCFhTF0VsrExjeglcYBLGYG5tZ6m5Os7H2zzwP+9Oywyk62chtBKyjJskfixYTJNOC8RlAApAwwxoBFDwfaxO2yiJN7tt8MZRFJ3+NgwAI1b8qXkTP1bg9GknKf4kqfgscU17C32QSLkdFpNQckNBNXimcDVpA4ggl8wJ+NBhCmTIBJxe8Y0AWocxqALRdwtA6QUO0AdLWJRBP9cTnbg/0TwIEw4Sfjo3X/MPjTwgPgrg7XPSCDzBNehI26WKDRchZafav0fT4EaOTis6jmQaAyqc+h4wWd2Zqdw6JWQMDBmvklQ2hraHPm1qVwRw9chlKpsRLCPuPlAHZ7DCJTSXXDBdlVXZvfUqOHuEw8gosIUj2ujqbD4QhpXcWWl2yoqua3jfuEg5uP0jH/8n4BgtZQCXRabOcAAAAASUVORK5CYII=",
	sun = "iVBORw0KGgoAAAANSUhEUgAAACgAAAAoBAMAAAB+0KVeAAAAMFBMVEUAAAD///////////////////////////////8AAAAAAAAAAAAAAAAAAAAAAAAAAABOBIVFAAAAEHRSTlMA/gvOLrJqS44AAAAAAAAAOezfdwAAAVJJREFUeNqFkz9LA0EQxX/ZnCiikMklYCPZ/DFpBHNJY6McQnoDIY2dkNqYT+CfT+I3ObGzErHPFYKdShSCch4Wt5fkMCZbvR32vZk3MwsLj9JTOEFn4wlMT9DX2/jvS63m0GflAWswvddcEzy40UAmBaj1JxPUYRa42wWKfqxXlnzMbksj1nXEjZAltjb0cKR8qBxBqAv+pIQB6lpkX1PTs6Wdi4jkzCVlxDYB2PNmHRWwHNtllDB2KRewJlsJs5IHVFu0ofeaXVRUmkbTa3bBEhF3VbIARelbIuJGiX5inYeIHnRKLS9kBeAYP+iUWp554USJ7ETn68EVVL10YnAf4/uT3Pd74WWpzaAOkPZmNV1uB1DboDJ1WbZ11GTlNPhvHHMHp4BDtuOte+TZBH31Gm/dUIeGs3oK4NgA1X6i+e388q1bEMyk5qz3585w4Uf5BXm6QmmiZqTYAAAAAElFTkSuQmCC",
	x = "iVBORw0KGgoAAAANSUhEUgAAACgAAAAoBAMAAAB+0KVeAAAAMFBMVEUAAAD///////////////////8AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAACZvacIAAAAEHRSTlMA/xTXiLAAAAAAAAAAAAAAkLcWhQAAALtJREFUeNrV0r8KwjAQgPGPc3Kwg6Ngm4JDn0LB91/0BZoWwa1/gnNwSO7aPkIzlY8fPXIEdnRuz+2XAFxfLjU5vS0SzynWHos9nQOQgtJi6xKtvQwWY6BzIAWVX/6ZqEIdFOicQQ5p7NyMl+NX4rSSxEBnUCVzM04KVRIDBi1ujkYpyNdaxdqL0w1olIIqGBWDQ2tUDPpoVFjWY1QM2rJy1PUoFYAyXyYG+tWgtEfa1aDPI986/u57epp/LzxLPBu8gxcAAAAASUVORK5CYII=",
	flag_en = "iVBORw0KGgoAAAANSUhEUgAAACgAAAAoCAMAAAC7IEhfAAAASFBMVEXIEC79+PkAAAAAIGiptMzPS2IAFGNAWI6/x9nJM00AIGihrMeHjrc5UYm+U22wuNEAIGkAAIChYYGPnbykkq2eYXmdXYTrvscp5518AAAAGHRSTlP//gD8+PsT///9lKUqn+ZeZgJNYqUqPP9FlnL3AAAA+ElEQVR42q3V2RLCIAwF0NyyKAXrrv//p6YgLSjV1PE+ZYbz0KFJoK5K8INxRM4MPtQnVNS21wA9A+jeNqHtlaqhUgWlgr3DglLpGnCSCVqllqBSdobZtWGSEe4+w12GHtvNMtxscUkwgJPoO2QGQ6cINZDpK0yMyIzwZIBMa5gZmXtgyOVEUUJkxoVmiDoVnNPRXgb35GXQkyFRDDkZdHL4//z/G8XXI75w8S8UN0Xs26mdmpBPB4ZhYq3GfdLbOApDZu1RQOzbEV4zWxouIKRxvXwbV792AXTHj7A/rl9S8rXHObTh4efVvGLZx5y1c+Pz4Zw+1ycPh+wLzRSO1UUAAAAASUVORK5CYII=",
	flag_th = "iVBORw0KGgoAAAANSUhEUgAAACgAAAAoCAMAAAC7IEhfAAAASFBMVEWlECxhU2zbsrukGDDPiZfw6+98c4mlGC+QaHm9XG3VoKs4NVOkGTCqVVWAgIBEP1zduMAtKkrz9PcAAACkGDBvbYO/YnOkGDAE7PCSAAAAGHRSTlMY8c3MLf/8XmXPm/+uBgL/3P//AP3//5DhCdbhAAAAw0lEQVR42sXV6QqDMBAE4DFR493qps37v2k96tVqMgil80fBj4C4O0J2gXGVtlZXzuDjyfbe9WaNdjiEcPYrGwoP21H43SqnC7Q9jcYK6/zpSV4vUHXeqBkWXSDFBOMkBJN4hKoLRg0wDrvhSMidgP2RkPRBJBVkLZUMEQejH8AbCznXlihZ+Me3piH9CemhYOZ2GrPwJrwHl14FfrnodeULQBp/pTSbkrKe4Ert9THHzlyu5iN6Uvbzj2EsX73/JYjIC5JBbfS86LTBAAAAAElFTkSuQmCC",
}

local FALLBACK = { zap = "⚡", key = "🔑", globe = "🌐", chat = "💬", moon = "☾", sun = "☀", x = "✕" }
local ICON = {}
do
	local getAsset = getcustomasset or getsynasset
	local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	local lookup = {}
	for i = 1, 64 do lookup[B64:byte(i)] = i - 1 end
	local function decode(s)
		local out, n, buf, bits = {}, 0, 0, 0
		for i = 1, #s do
			local v = lookup[s:byte(i)]
			if v then
				buf = buf * 64 + v
				bits = bits + 6
				if bits >= 8 then
					bits = bits - 8
					local byte = math.floor(buf / 2 ^ bits)
					buf = buf % 2 ^ bits
					n = n + 1
					out[n] = string.char(byte)
				end
			end
		end
		return table.concat(out)
	end
	if getAsset and writefile then
		pcall(function()
			if makefolder and not (isfolder and isfolder(FOLDER)) then makefolder(FOLDER) end
		end)
		for name, data in pairs(ICON_DATA) do
			pcall(function()
				local path = FOLDER .. "/" .. name .. "_v2.png"
				if not (isfile and isfile(path)) then writefile(path, decode(data)) end
				local asset = getAsset(path)
				if asset and asset ~= "" then ICON[name] = asset end
			end)
		end
	end
end

-- ════════ HELPERS ════════
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function round(o, r) return new("UICorner", { CornerRadius = r or UDim.new(0.5, 0) }, o) end
local function stroke(o, col, th, tr)
	return new("UIStroke", { Color = col, Thickness = th or 1, Transparency = tr or 0 }, o)
end
local function tw(o, t, p, style, dir)
	local tween = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), p)
	tween:Play()
	return tween
end
local function copy(text)
	return (pcall(function() setclipboard(text) end))
end

-- ผูกสีกับธีม: เปลี่ยนธีมแล้วสีเปลี่ยนตาม (tween)
local bindings = {}
local function bind(obj, prop, key)
	table.insert(bindings, { obj, prop, key })
	obj[prop] = THEMES[themeIndex][key]
end

-- ข้อความที่เปลี่ยนตามภาษา
local localized = {}
local function reg(obj, key, prop)
	table.insert(localized, { obj, key, prop or "Text" })
	obj[prop or "Text"] = T(key)
end

local function txt(parent, o)
	local l = new("TextLabel", {
		Size = o.size, Position = o.pos, BackgroundTransparency = 1, Text = o.text or "",
		Font = o.font or Enum.Font.Gotham, TextSize = o.ts or 11,
		TextXAlignment = o.align or Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd, RichText = o.rich or false,
	}, parent)
	if o.col then bind(l, "TextColor3", o.col) end
	if o.key then reg(l, o.key) end
	return l
end

local function icon(parent, name, size, pos, colKey)
	local o
	if ICON[name] then
		o = new("ImageLabel", {
			Size = UDim2.fromOffset(size, size), Position = pos or UDim2.new(), BackgroundTransparency = 1,
			Image = ICON[name], ScaleType = Enum.ScaleType.Fit,
		}, parent)
		if colKey then bind(o, "ImageColor3", colKey) end
	else
		o = new("TextLabel", {
			Size = UDim2.fromOffset(size, size), Position = pos or UDim2.new(), BackgroundTransparency = 1,
			Text = FALLBACK[name] or "•", TextSize = size - 2, Font = Enum.Font.GothamBold,
		}, parent)
		if colKey then bind(o, "TextColor3", colKey) end
	end
	return o
end
local function setIcon(o, name)
	if o:IsA("ImageLabel") then
		if ICON[name] then o.Image = ICON[name] end
	else
		o.Text = FALLBACK[name] or "•"
	end
end

local function pressFx(b)
	local sc = new("UIScale", {}, b)
	b.MouseButton1Down:Connect(function() tw(sc, 0.08, { Scale = 0.96 }) end)
	b.MouseButton1Up:Connect(function() tw(sc, 0.12, { Scale = 1 }, Enum.EasingStyle.Back) end)
	b.MouseLeave:Connect(function() tw(sc, 0.1, { Scale = 1 }) end)
end
local function hoverBg(b, over, rest)
	b.MouseEnter:Connect(function() tw(b, 0.12, { BackgroundTransparency = over }) end)
	b.MouseLeave:Connect(function() tw(b, 0.12, { BackgroundTransparency = rest }) end)
end
local function hoverStroke(b)
	local s = b:FindFirstChildOfClass("UIStroke")
	if not s then return end
	b.MouseEnter:Connect(function() tw(s, 0.12, { Transparency = 0 }) end)
	b.MouseLeave:Connect(function() tw(s, 0.12, { Transparency = 0.3 }) end)
end

-- ลบอันเก่าถ้ารันซ้ำ
local GUI_NAME = "NexoraKeyMono"
do
	local roots = {}
	local ok, h = pcall(function() return gethui and gethui() end)
	if ok and typeof(h) == "Instance" then table.insert(roots, h) end
	pcall(function() table.insert(roots, game:GetService("CoreGui")) end)
	table.insert(roots, player:WaitForChild("PlayerGui"))
	for _, r in ipairs(roots) do
		local old = r:FindFirstChild(GUI_NAME)
		if old then pcall(function() old:Destroy() end) end
	end
end

-- ════════ ROOT ════════
local Gui = new("ScreenGui", {
	Name = GUI_NAME, ResetOnSpawn = false, IgnoreGuiInset = true,
	DisplayOrder = 999, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
do
	local ok, hui = pcall(function() return gethui and gethui() end)
	if ok and typeof(hui) == "Instance" then
		Gui.Parent = hui
	else
		local okC = pcall(function() Gui.Parent = game:GetService("CoreGui") end)
		if not (okC and Gui.Parent) then Gui.Parent = player:WaitForChild("PlayerGui") end
	end
end

local conns = {}
local isOpen = true
local W, H = 520, 280
local Stage = new("Frame", {
	Size = UDim2.fromOffset(0, 0), AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1,
}, Gui)
local StageScale = new("UIScale", {}, Stage)
local baseScale = 1
local function fit()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local vp = cam.ViewportSize
	baseScale = math.clamp(math.min(vp.X * 0.95 / (W + 40), vp.Y * 0.92 / (H + 30)), 0.45, 1.2)
	if isOpen then StageScale.Scale = baseScale end
end
fit()
StageScale.Scale = baseScale * 0.82
if workspace.CurrentCamera then
	table.insert(conns, workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit))
end

-- ════════ การ์ดหลัก (CanvasGroup เพื่อ fade ทั้งก้อน) ════════
local Card = new("CanvasGroup", {
	Name = "Card", Size = UDim2.fromOffset(150, 96), AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromOffset(0, 0), BackgroundTransparency = 1, BorderSizePixel = 0, GroupTransparency = 1,
}, Stage)
round(Card, UDim.new(0, 16))
bind(stroke(Card, WHITE, 1.2, 0.2), "Color", "line")
-- พื้นหลังไล่สีต้องอยู่ใน Frame แยก (UIGradient บน CanvasGroup จะคูณสีทั้งก้อนจนทุกอย่างดำ)
local CardBG = new("Frame", { Name = "BG", Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 0 }, Card)
round(CardBG, UDim.new(0, 16))
local CardGrad = new("UIGradient", { Rotation = 90 }, CardBG)
CardGrad.Color = ColorSequence.new(THEMES[1].bg, THEMES[1].bg2)

local refreshDynamic -- กำหนดทีหลัง (อัปเดตข้อความที่เปลี่ยนตามสถานะ/ภาษา/ธีม)

local function applyTheme(i, animate)
	local old = THEMES[themeIndex]
	themeIndex = i
	local Th = THEMES[i]
	local info = TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, b in ipairs(bindings) do
		if animate then
			TweenService:Create(b[1], info, { [b[2]] = Th[b[3]] }):Play()
		else
			b[1][b[2]] = Th[b[3]]
		end
	end
	if animate then
		local nv = new("NumberValue", { Value = 0 })
		local c
		c = nv.Changed:Connect(function(v)
			CardGrad.Color = ColorSequence.new(old.bg:Lerp(Th.bg, v), old.bg2:Lerp(Th.bg2, v))
		end)
		TweenService:Create(nv, info, { Value = 1 }):Play()
		task.delay(0.45, function()
			c:Disconnect()
			nv:Destroy()
			CardGrad.Color = ColorSequence.new(Th.bg, Th.bg2)
		end)
	else
		CardGrad.Color = ColorSequence.new(Th.bg, Th.bg2)
	end
	if refreshDynamic then refreshDynamic() end
end

-- ── ซ้าย: โลโก้ + ใส่คีย์ ──
new("ImageLabel", {
	Size = UDim2.fromOffset(30, 30), Position = UDim2.fromOffset(18, 16), BackgroundTransparency = 1,
	Image = CONFIG.LOGO_ID, ScaleType = Enum.ScaleType.Fit,
}, Card)
txt(Card, { size = UDim2.fromOffset(200, 18), pos = UDim2.fromOffset(56, 14), text = CONFIG.NAME,
	font = Enum.Font.GothamBold, ts = 15, col = "text" })
txt(Card, { size = UDim2.fromOffset(200, 14), pos = UDim2.fromOffset(56, 33), key = "subtitle", ts = 10, col = "sub" })

txt(Card, { size = UDim2.fromOffset(200, 14), pos = UDim2.fromOffset(18, 66), key = "license", ts = 10, col = "sub" })

local IWrap = new("Frame", { Size = UDim2.fromOffset(270, 36), Position = UDim2.fromOffset(18, 84), BorderSizePixel = 0 }, Card)
round(IWrap, UDim.new(0, 9))
bind(IWrap, "BackgroundColor3", "input")
local IStroke = stroke(IWrap, WHITE, 1, 0.1)
bind(IStroke, "Color", "line")
icon(IWrap, "key", 15, UDim2.fromOffset(10, 10.5), "sub")
local KeyInput = new("TextBox", {
	Size = UDim2.new(1, -40, 1, 0), Position = UDim2.fromOffset(32, 0), BackgroundTransparency = 1,
	Text = "", Font = Enum.Font.Gotham, TextSize = 12,
	ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left,
}, IWrap)
reg(KeyInput, "placeholder", "PlaceholderText")
bind(KeyInput, "TextColor3", "text")
bind(KeyInput, "PlaceholderColor3", "sub")
KeyInput.Focused:Connect(function() tw(IStroke, 0.15, { Thickness = 1.6, Transparency = 0 }) end)
KeyInput.FocusLost:Connect(function() tw(IStroke, 0.15, { Thickness = 1, Transparency = 0.1 }) end)

-- ปุ่มแบบ ไอคอน + ข้อความ จัดกึ่งกลาง
local function makeBtn(x, y, w, h, iconName, bgKey, fgKey)
	local b = new("TextButton", {
		Size = UDim2.fromOffset(w, h), Position = UDim2.fromOffset(x, y), Text = "",
		AutoButtonColor = false, BorderSizePixel = 0,
	}, Card)
	round(b, UDim.new(0, 9))
	bind(b, "BackgroundColor3", bgKey)
	local row = new("Frame", {
		BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, h),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	}, b)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder,
	}, row)
	local ic = icon(row, iconName, 14, nil, fgKey)
	ic.LayoutOrder = 1
	local lb = new("TextLabel", {
		BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, h),
		Font = Enum.Font.GothamBold, TextSize = 12, LayoutOrder = 2,
	}, row)
	bind(lb, "TextColor3", fgKey)
	pressFx(b)
	hoverBg(b, 0.14, 0)
	return b, lb, ic
end

local SubmitBtn, SubmitLabel = makeBtn(18, 130, 131, 34, "zap", "accent", "accentText")
local GetKeyBtn, GetKeyLabel = makeBtn(157, 130, 131, 34, "key", "panel", "text")
bind(stroke(GetKeyBtn, WHITE, 1, 0.1), "Color", "line")
reg(GetKeyLabel, "btn_getkey")

-- แถบโหลด + ข้อความสถานะใต้ปุ่ม
local BarTrack = new("Frame", { Size = UDim2.fromOffset(270, 3), Position = UDim2.fromOffset(18, 176), BorderSizePixel = 0, ClipsDescendants = true }, Card)
round(BarTrack)
bind(BarTrack, "BackgroundColor3", "input")
local BarSeg = new("Frame", { Size = UDim2.new(0, 90, 1, 0), Position = UDim2.fromOffset(-90, 0), BorderSizePixel = 0, Visible = false }, BarTrack)
round(BarSeg)
bind(BarSeg, "BackgroundColor3", "accent")
local HintLbl = txt(Card, { size = UDim2.fromOffset(270, 14), pos = UDim2.fromOffset(18, 186), text = "", ts = 10, col = "sub" })

-- Welcome Back
local Sep = new("Frame", { Size = UDim2.fromOffset(270, 1), Position = UDim2.fromOffset(18, 222), BorderSizePixel = 0, BackgroundTransparency = 0.5 }, Card)
bind(Sep, "BackgroundColor3", "line")
local Avatar = new("ImageLabel", {
	Size = UDim2.fromOffset(32, 32), Position = UDim2.fromOffset(18, 234), BorderSizePixel = 0, Image = "",
}, Card)
round(Avatar)
bind(Avatar, "BackgroundColor3", "input")
txt(Card, { size = UDim2.fromOffset(200, 13), pos = UDim2.fromOffset(58, 234), key = "welcome", ts = 10, col = "sub" })
txt(Card, { size = UDim2.fromOffset(200, 16), pos = UDim2.fromOffset(58, 248), text = player.DisplayName,
	font = Enum.Font.GothamBold, ts = 13, col = "text" })

-- เส้นแบ่ง
local Div = new("Frame", { Size = UDim2.fromOffset(1, H - 32), Position = UDim2.fromOffset(304, 16), BorderSizePixel = 0, BackgroundTransparency = 0.5 }, Card)
bind(Div, "BackgroundColor3", "line")

-- ── ขวา ──
txt(Card, { size = UDim2.fromOffset(70, 12), pos = UDim2.fromOffset(320, 16), key = "detected", ts = 10, col = "sub" })

-- ปุ่มธงชาติ
local function flagBtn(x, code)
	local b = new("TextButton", {
		Size = UDim2.fromOffset(20, 20), Position = UDim2.fromOffset(x, 11), Text = "",
		AutoButtonColor = false, BackgroundTransparency = 1,
	}, Card)
	local face
	if ICON["flag_" .. code] then
		face = new("ImageLabel", {
			Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = ICON["flag_" .. code], ScaleType = Enum.ScaleType.Fit,
		}, b)
	else
		face = new("TextLabel", {
			Size = UDim2.fromScale(1, 1), Text = string.upper(code), Font = Enum.Font.GothamBold, TextSize = 9,
		}, b)
		round(face)
		bind(face, "BackgroundColor3", "panel")
		bind(face, "TextColor3", "text")
	end
	local ring = new("Frame", { Size = UDim2.new(1, 6, 1, 6), Position = UDim2.fromOffset(-3, -3), BackgroundTransparency = 1 }, b)
	round(ring)
	local rs = stroke(ring, WHITE, 1.5, 1)
	bind(rs, "Color", "text")
	pressFx(b)
	return b, face, rs
end
local FlagTH, FaceTH, RingTH = flagBtn(394, "th")
local FlagEN, FaceEN, RingEN = flagBtn(418, "en")
local function setLangVisual()
	for code, parts in pairs({ th = { FaceTH, RingTH }, en = { FaceEN, RingEN } }) do
		local face, ring = parts[1], parts[2]
		local active = (code == LANG)
		local prop = face:IsA("ImageLabel") and "ImageTransparency" or "TextTransparency"
		tw(face, 0.25, { [prop] = active and 0 or 0.6 })
		tw(ring, 0.25, { Transparency = active and 0 or 1 })
	end
end

-- ปุ่มธีม / ปิด
local function iconBtn(x, name, colKey)
	local b = new("TextButton", {
		Size = UDim2.fromOffset(22, 22), Position = UDim2.fromOffset(x, 10), BackgroundTransparency = 1,
		Text = "", AutoButtonColor = false,
	}, Card)
	local ic = icon(b, name, 14, UDim2.fromOffset(4, 4), colKey)
	pressFx(b)
	b.MouseEnter:Connect(function() tw(ic, 0.12, { [ic:IsA("ImageLabel") and "ImageTransparency" or "TextTransparency"] = 0.35 }) end)
	b.MouseLeave:Connect(function() tw(ic, 0.12, { [ic:IsA("ImageLabel") and "ImageTransparency" or "TextTransparency"] = 0 }) end)
	return b, ic
end
local ThemeBtn, ThemeIcon = iconBtn(W - 64, "moon", "text")
local CloseBtn = iconBtn(W - 38, "x", "sub")

local function panel(x, y, w, h)
	local f = new("TextButton", { Size = UDim2.fromOffset(w, h), Position = UDim2.fromOffset(x, y), BorderSizePixel = 0, Text = "", AutoButtonColor = false }, Card)
	round(f, UDim.new(0, 9))
	bind(f, "BackgroundColor3", "panel")
	bind(stroke(f, WHITE, 1, 0.3), "Color", "line")
	hoverStroke(f)
	return f
end

-- การ์ดเกม
local GameCard = panel(320, 34, 182, 44)
GameCard.Active = false
local GameThumb = new("ImageLabel", {
	Size = UDim2.fromOffset(32, 32), Position = UDim2.fromOffset(6, 6), BorderSizePixel = 0,
	Image = string.format("rbxthumb://type=GameIcon&id=%d&w=150&h=150", game.GameId), ScaleType = Enum.ScaleType.Crop,
}, GameCard)
round(GameThumb, UDim.new(0, 6))
bind(GameThumb, "BackgroundColor3", "input")
local GameName = txt(GameCard, { size = UDim2.fromOffset(134, 15), pos = UDim2.fromOffset(44, 6), text = "",
	font = Enum.Font.GothamBold, ts = 11, col = "text" })
local GameSub = txt(GameCard, { size = UDim2.fromOffset(134, 14), pos = UDim2.fromOffset(44, 23), text = "", ts = 10 })

-- Executor / Status
txt(Card, { size = UDim2.fromOffset(80, 14), pos = UDim2.fromOffset(320, 86), key = "executor", ts = 10, col = "sub" })
local ExecVal = txt(Card, { size = UDim2.fromOffset(100, 14), pos = UDim2.fromOffset(402, 86), text = "Unknown",
	font = Enum.Font.GothamMedium, ts = 10, align = Enum.TextXAlignment.Right, col = "text" })
txt(Card, { size = UDim2.fromOffset(80, 14), pos = UDim2.fromOffset(320, 102), key = "status", ts = 10, col = "sub" })
local StatusVal = txt(Card, { size = UDim2.fromOffset(100, 14), pos = UDim2.fromOffset(402, 102), text = "",
	font = Enum.Font.GothamMedium, ts = 10, align = Enum.TextXAlignment.Right })

-- การ์ด Discord (กดแล้วคัดลอกลิงก์) + จำนวนคนออนไลน์
local DiscordCard = panel(320, 124, 182, 60)
local DiscBox = new("Frame", { Size = UDim2.fromOffset(24, 24), Position = UDim2.fromOffset(8, 7), BorderSizePixel = 0 }, DiscordCard)
round(DiscBox, UDim.new(0, 6))
bind(DiscBox, "BackgroundColor3", "input")
icon(DiscBox, "chat", 14, UDim2.fromOffset(5, 5), "text")
local DiscName = txt(DiscordCard, { size = UDim2.fromOffset(136, 13), pos = UDim2.fromOffset(38, 7), text = "Discord",
	font = Enum.Font.GothamBold, ts = 11, col = "text" })
txt(DiscordCard, { size = UDim2.fromOffset(136, 11), pos = UDim2.fromOffset(38, 21),
	text = (CONFIG.DISCORD_URL:gsub("^https?://", "")), ts = 9, col = "sub" })
local OnlineLbl = txt(DiscordCard, { size = UDim2.fromOffset(82, 14), pos = UDim2.fromOffset(10, 40),
	text = "", ts = 9, rich = true, col = "sub" })
local OfflineLbl = txt(DiscordCard, { size = UDim2.fromOffset(84, 14), pos = UDim2.fromOffset(94, 40),
	text = "", ts = 9, rich = true, col = "sub" })
OnlineLbl.TextTruncate = Enum.TextTruncate.None
OfflineLbl.TextTruncate = Enum.TextTruncate.None

-- การ์ด Website
local WebsiteCard = panel(320, 192, 182, 38)
local WebBox = icon(WebsiteCard, "globe", 16, UDim2.fromOffset(10, 11), "text")
txt(WebsiteCard, { size = UDim2.fromOffset(140, 13), pos = UDim2.fromOffset(36, 6), key = "website",
	font = Enum.Font.GothamBold, ts = 11, col = "text" })
txt(WebsiteCard, { size = UDim2.fromOffset(140, 11), pos = UDim2.fromOffset(36, 21),
	text = (CONFIG.WEBSITE_URL:gsub("^https?://", ""):gsub("/$", "")), ts = 9, col = "sub" })
pressFx(DiscordCard); pressFx(WebsiteCard)

-- ── หน้าโหลดตอนเปิด: โลโก้เล็กๆ ก่อน → ขยายเป็นการ์ดใหญ่ + โลโก้หมุน → เผยหน้าตา ──
local Overlay = new("CanvasGroup", { Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, ZIndex = 50, Active = true }, Card)
round(Overlay, UDim.new(0, 16))
bind(Overlay, "BackgroundColor3", "bg")
local OLogo = new("ImageLabel", {
	Size = UDim2.fromOffset(40, 40), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	BackgroundTransparency = 1, Image = CONFIG.LOGO_ID, ScaleType = Enum.ScaleType.Fit, ZIndex = 51,
}, Overlay)
local OLogoScale = new("UIScale", {}, OLogo)
local Spin = new("Frame", {
	Size = UDim2.fromOffset(26, 26), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 34),
	BackgroundTransparency = 1, ZIndex = 51,
}, Overlay)
round(Spin)
local SpinStroke = stroke(Spin, WHITE, 2.5, 1) -- เริ่มโปร่งใส แล้วค่อยโผล่ตอนการ์ดขยาย
bind(SpinStroke, "Color", "text")
new("UIGradient", {
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0),
		NumberSequenceKeypoint.new(0.31, 1), NumberSequenceKeypoint.new(1, 1),
	}),
}, SpinStroke)

applyTheme(1)

-- ════════ แจ้งเตือนมุมขวาล่าง (ลอยขึ้น + จาง + แถบเวลา) ════════
local TOAST_W, TOAST_H = 214, 48
local TOAST_X, TOAST_Y = W / 2 + 8, H / 2 + 6
local TOAST_LIFE = 2.8
local toasts = {}
local function layoutToasts()
	for i, t in ipairs(toasts) do
		tw(t, 0.25, { Position = UDim2.fromOffset(TOAST_X, TOAST_Y - (i - 1) * (TOAST_H + 6)) }, Enum.EasingStyle.Quint)
	end
end
local GLYPH = { ok = "✓", err = "✕", warn = "!", info = "i" }
local function toast(kind, title, msg)
	local Th = THEMES[themeIndex]
	local f = new("CanvasGroup", {
		Size = UDim2.fromOffset(TOAST_W, TOAST_H), AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromOffset(TOAST_X, TOAST_Y + 22), BackgroundColor3 = Th.accent,
		BorderSizePixel = 0, ZIndex = 60, GroupTransparency = 1,
	}, Stage)
	round(f, UDim.new(0, 10))
	local badge = new("Frame", {
		Size = UDim2.fromOffset(24, 24), Position = UDim2.fromOffset(9, 12), BackgroundColor3 = Th.accentText,
		BorderSizePixel = 0, ZIndex = 61,
	}, f)
	round(badge)
	new("TextLabel", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = GLYPH[kind] or GLYPH.info, TextSize = 13,
		Font = Enum.Font.GothamBold, TextColor3 = Th.accent, ZIndex = 62,
	}, badge)
	new("TextLabel", {
		Size = UDim2.new(1, -52, 0, 16), Position = UDim2.fromOffset(42, 8), BackgroundTransparency = 1,
		Text = title, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = Th.accentText,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 61,
	}, f)
	new("TextLabel", {
		Size = UDim2.new(1, -52, 0, 14), Position = UDim2.fromOffset(42, 25), BackgroundTransparency = 1,
		Text = msg, Font = Enum.Font.Gotham, TextSize = 10, TextColor3 = Th.accentText, TextTransparency = 0.25,
		TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 61,
	}, f)
	local life = new("Frame", {
		Size = UDim2.new(1, 0, 0, 2), Position = UDim2.new(0, 0, 1, -2), BackgroundColor3 = Th.accentText,
		BackgroundTransparency = 0.6, BorderSizePixel = 0, ZIndex = 61,
	}, f)
	table.insert(toasts, 1, f)
	if #toasts > 3 then
		local old = table.remove(toasts)
		old:Destroy()
	end
	layoutToasts()
	tw(f, 0.25, { GroupTransparency = 0 })
	tw(life, TOAST_LIFE, { Size = UDim2.new(0, 0, 0, 2) }, Enum.EasingStyle.Linear)
	task.delay(TOAST_LIFE, function()
		local idx = table.find(toasts, f)
		if idx then table.remove(toasts, idx) end
		layoutToasts()
		if f.Parent then
			tw(f, 0.25, { GroupTransparency = 1, Position = UDim2.fromOffset(TOAST_X + 30, f.Position.Y.Offset) })
			task.delay(0.3, function() f:Destroy() end)
		end
	end)
end

-- ════════ ข้อมูลเกม / executor / รูปโปรไฟล์ ════════
STR.th.hint_bad = "คีย์ไม่ถูกต้อง ตรวจสอบแล้วลองใหม่"
STR.en.hint_bad = "Invalid key. Check it and try again."

local gameNameText, gameNameFailed = nil, false
do -- ใช้ชื่อแมพจาก game.Name ทันที ไม่ต้องรอ GetProductInfo
	local n = game.Name
	if type(n) == "string" and n ~= "" and n ~= "Game" then gameNameText = n end
end
local gameKey = "game_unsupported"
local statusKey, submitKey, hintKey = "st_required", "btn_submit", "hint_ready"
local discOnline, discTotal = nil, nil

local function fmt(n)
	local r = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,")
	r = r:reverse():gsub("^,", "")
	return r
end

refreshDynamic = function()
	local Th = THEMES[themeIndex]
	local green = themeIndex == 1 and "#3DDC84" or "#1E9E4A"
	local offC = themeIndex == 1 and "#7A7A7A" or "#A0A0A0"
	OnlineLbl.Text = string.format('<font color="%s">● <b>%s</b> %s</font>', green, discOnline and fmt(discOnline) or "—", T("online"))
	OfflineLbl.Text = string.format('<font color="%s">●</font> <b>%s</b> %s', offC,
		(discOnline and discTotal) and fmt(math.max(0, discTotal - discOnline)) or "—", T("offline"))
	StatusVal.Text = T(statusKey)
	StatusVal.TextColor3 = (statusKey == "st_required") and Th.sub or Th.text
	GameSub.Text = T(gameKey)
	GameSub.TextColor3 = (gameKey == "game_supported") and Th.text or Th.sub
	GameName.Text = gameNameText or (gameNameFailed and T("game_unknown")) or T("game_loading")
	SubmitLabel.Text = T(submitKey)
	HintLbl.Text = T(hintKey)
	HintLbl.TextColor3 = (hintKey == "hint_bad") and Color3.fromRGB(235, 80, 80) or Th.sub
	for _, e in ipairs(localized) do e[1][e[3]] = T(e[2]) end
end
refreshDynamic()

do
	local ok, name = pcall(function() return identifyexecutor() end)
	ExecVal.Text = (ok and name) and tostring(name) or "Unknown"
end
if SUPPORTED[game.PlaceId] then gameKey = "game_supported" end
refreshDynamic()

task.spawn(function()
	local ok, info = pcall(function() return MarketplaceService:GetProductInfo(game.PlaceId) end)
	if ok and info and info.Name then
		gameNameText = info.Name
	elseif not gameNameText then
		gameNameFailed = true
	end
	refreshDynamic()
end)
task.spawn(function()
	local ok, img = pcall(function()
		return Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
	end)
	if ok and img then Avatar.Image = img end
end)

-- จำนวนคนในดิส (Discord invite API ไม่ต้องใช้ webhook/โทเค็น)
local function fetchDiscord()
	if not httpRequest then return end
	local ok, res = pcall(httpRequest, {
		Url = "https://discord.com/api/v10/invites/" .. CONFIG.DISCORD_CODE .. "?with_counts=true",
		Method = "GET",
	})
	if not ok or type(res) ~= "table" or res.StatusCode ~= 200 then return end
	local ok2, d = pcall(function() return HttpService:JSONDecode(res.Body) end)
	if not ok2 or type(d) ~= "table" then return end
	return d.guild and d.guild.name, d.approximate_presence_count, d.approximate_member_count
end
task.spawn(function()
	while Gui.Parent do
		local name, online, total = fetchDiscord()
		if online and total then
			if name then DiscName.Text = name end
			discOnline, discTotal = online, total
			refreshDynamic()
			task.wait(CONFIG.REFRESH_SEC)
		else
			task.wait(3) -- ยังไม่ติด ลองใหม่เร็ว ๆ
		end
	end
end)

-- ════════ ตรวจคีย์ ════════
local ERR_MAP = { hwid_mismatch = "device", invalid_key = "key", expired = "expired", missing_fields = "key" }
local MSG = {
	key     = { "e_key_t", "e_key_m" },
	device  = { "e_dev_t", "e_dev_m" },
	expired = { "e_exp_t", "e_exp_m" },
	server  = { "e_srv_t", "e_srv_m" },
	nohttp  = { "e_http_t", "e_http_m" },
}

local function checkKey(k)
	if not httpRequest then return false, "nohttp" end

	local done, ok, res = false, false, nil
	task.spawn(function()
		ok, res = pcall(httpRequest, {
			Url = checkUrl(k),
			Method = "POST",
			Headers = { ["Content-Type"] = "application/json" },
			Body = HttpService:JSONEncode({ key = k, hwid = HWID, product = productOf(k) }),
		})
		done = true
	end)

	local t0 = os.clock()
	while not done and os.clock() - t0 < 10 do task.wait(0.1) end
	if not done then return false, "server" end
	if not ok or type(res) ~= "table" then return false, "server" end

	local code = res.StatusCode or 0
	if code == 0 or code == 429 or code >= 500 then return false, "server" end

	warn("[NEXORA KEY] ผลตรวจ:", ok and res and res.StatusCode, ok and res and tostring(res.Body):sub(1, 160))
	local ok2, d = pcall(function() return HttpService:JSONDecode(res.Body) end)
	local data = (ok2 and type(d) == "table") and d or nil

	if code == 200 then
		-- 200 แต่ body บอกว่าไม่ผ่าน ก็ถือว่าคีย์ผิด
		if data and (data.error or data.valid == false or data.success == false or data.ok == false) then
			return false, ERR_MAP[data.error] or "key"
		end
		return true, nil, data
	end
	-- 4xx อื่น ๆ ทั้งหมด = คีย์ไม่ถูกต้อง (หรือ error ที่แมปไว้)
	return false, (data and ERR_MAP[data.error]) or "key"
end

local function runScript()
	local src = getScript()
	if not src then warn("NEXORA: โหลดสคริปต์หลักไม่ได้ (เช็ก SCRIPT_URL)", CONFIG.SCRIPT_URL) return end
	local fn, cerr = loadstring(src)
	if not fn then warn("NEXORA compile:", cerr) return end
	local okR, errR = pcall(fn)
	if not okR then warn("NEXORA run:", errR) end
end

-- ════════ แอนิเมชันเปิด/ย่อ/ปิด ════════
-- ย่อเป็นปุ่มโลโก้ลอย (ลากได้ กดเพื่อเปิดกลับ)
local Mini = new("Frame", {
	Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(16, 64), BorderSizePixel = 0, Visible = false,
	AnchorPoint = Vector2.new(0, 0),
}, Gui)
round(Mini, UDim.new(0, 12))
bind(Mini, "BackgroundColor3", "panel")
bind(stroke(Mini, WHITE, 1.2, 0.1), "Color", "line")
local MiniScale = new("UIScale", { Scale = 0 }, Mini)
new("ImageLabel", {
	Size = UDim2.fromOffset(28, 28), Position = UDim2.fromOffset(8, 8), BackgroundTransparency = 1,
	Image = CONFIG.LOGO_ID, ScaleType = Enum.ScaleType.Fit,
}, Mini)

local function minimize()
	if not isOpen then return end
	isOpen = false
	tw(Card, 0.28, { GroupTransparency = 1 })
	tw(StageScale, 0.3, { Scale = baseScale * 0.55 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	task.delay(0.32, function() if not isOpen then Stage.Visible = false end end)
	Mini.Visible = true
	MiniScale.Scale = 0
	tw(MiniScale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
end
local function restore()
	if isOpen then return end
	isOpen = true
	Stage.Visible = true
	StageScale.Scale = baseScale * 0.8
	Card.GroupTransparency = 1
	tw(Card, 0.3, { GroupTransparency = 0 })
	tw(StageScale, 0.45, { Scale = baseScale }, Enum.EasingStyle.Back)
	tw(MiniScale, 0.2, { Scale = 0 })
	task.delay(0.22, function() if isOpen then Mini.Visible = false end end)
end

do
	local dragging, moved, startInput, startPos = false, false, nil, nil
	Mini.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging, moved = true, false
			startInput, startPos = input.Position, Mini.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
					if not moved then restore() end
				end
			end)
		end
	end)
	table.insert(conns, UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local d = input.Position - startInput
			if d.Magnitude > 6 then moved = true end
			if moved then
				Mini.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
			end
		end
	end))
end

-- ปิดจริง (หลังคีย์ผ่าน): ขยายนิดแล้วจางหาย
local function destroyUI()
	tw(Card, 0.35, { GroupTransparency = 1 })
	tw(StageScale, 0.35, { Scale = baseScale * 1.08 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.wait(0.4)
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	Gui:Destroy()
end

-- ════════ ตรวจคีย์ + แอนิเมชันสถานะ ════════
local barTween
local function startBar()
	BarSeg.Visible = true
	BarSeg.Size = UDim2.new(0, 90, 1, 0)
	BarSeg.Position = UDim2.fromOffset(-90, 0)
	barTween = TweenService:Create(BarSeg,
		TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1), { Position = UDim2.fromOffset(270, 0) })
	barTween:Play()
end
local function stopBar(full)
	if barTween then barTween:Cancel() barTween = nil end
	if full then
		BarSeg.Position = UDim2.fromOffset(0, 0)
		BarSeg.Size = UDim2.new(0, 0, 1, 0)
		tw(BarSeg, 0.35, { Size = UDim2.new(1, 0, 1, 0) }, Enum.EasingStyle.Quint)
	else
		BarSeg.Visible = false
	end
end

local function shake(o)
	local base = o.Position
	for _, dx in ipairs({ 7, -7, 5, -5, 2, 0 }) do
		tw(o, 0.04, { Position = UDim2.new(base.X.Scale, base.X.Offset + dx, base.Y.Scale, base.Y.Offset) })
		task.wait(0.045)
	end
end

local busy = false
local function submit()
	if busy then return end
	local k = (KeyInput.Text:gsub("%s+", ""))
	if k == "" then
		toast("warn", T("t_empty"), T("m_empty"))
		task.spawn(shake, IWrap)
		return
	end
	busy = true
	submitKey, statusKey, hintKey = "btn_checking", "st_checking", "hint_checking"
	refreshDynamic()
	startBar()
	startPrefetch() -- โหลดสคริปต์หลักไปพร้อมกับตรวจคีย์

	local valid, why, info = checkKey(k)
	if valid then
		saveKey(k, info and tonumber(info.expires))
		startWatch(k)
		stopBar(true)
		submitKey, statusKey, hintKey = "btn_verified", "st_verified", "hint_ok"
		refreshDynamic()
		toast("ok", T("t_ok"), T("m_ok"))
		task.wait(0.9)
		destroyUI() -- รอหน้าคีย์หายสนิทก่อน
		task.spawn(runScript) -- สคริปต์ที่โหลดล่วงหน้าไว้แล้วจะรันต่อทันที
	else
		stopBar(false)
		submitKey, statusKey = "btn_submit", "st_required"
		hintKey = (why == "key") and "hint_bad" or "hint_fail"
		refreshDynamic()
		local m = MSG[why] or MSG.key
		toast("err", T(m[1]), T(m[2]))
		task.spawn(shake, IWrap)
		busy = false
	end
end

-- ════════ ปุ่มต่างๆ ════════
SubmitBtn.MouseButton1Click:Connect(submit)
KeyInput.FocusLost:Connect(function(enter) if enter then submit() end end)

local function copyToast(url, titleKey)
	if copy(url) then
		toast("ok", T(titleKey), T("m_copied"))
	else
		toast("warn", T("t_copyfail"), T("m_copyfail"))
	end
end

GetKeyBtn.MouseButton1Click:Connect(function() copyToast(CONFIG.KEY_URL, "t_keycopy") end)

DiscordCard.MouseButton1Click:Connect(function()
	if httpRequest then -- ลองสั่งแอป Discord ให้เปิดคำเชิญเอง (ไม่ได้ทุกเครื่อง)
		task.spawn(function()
			pcall(httpRequest, {
				Url = "http://127.0.0.1:6463/rpc?v=1", Method = "POST",
				Headers = { ["Content-Type"] = "application/json", ["Origin"] = "https://discord.com" },
				Body = HttpService:JSONEncode({ cmd = "INVITE_BROWSER", args = { code = CONFIG.DISCORD_CODE }, nonce = HttpService:GenerateGUID(false) }),
			})
		end)
	end
	copyToast(CONFIG.DISCORD_URL, "t_disccopy")
end)

WebsiteCard.MouseButton1Click:Connect(function() copyToast(CONFIG.WEBSITE_URL, "t_webcopy") end)

-- ธีม: tween สีทั้งหมด + ไอคอนหมุนสลับ
local themeBusy = false
ThemeBtn.MouseButton1Click:Connect(function()
	if themeBusy then return end
	themeBusy = true
	local nextIndex = themeIndex % #THEMES + 1
	tw(ThemeIcon, 0.15, { Rotation = 90 })
	applyTheme(nextIndex, true)
	task.wait(0.15)
	setIcon(ThemeIcon, nextIndex == 1 and "moon" or "sun")
	ThemeIcon.Rotation = -90
	tw(ThemeIcon, 0.2, { Rotation = 0 }, Enum.EasingStyle.Back)
	toast("info", T("t_theme") .. THEMES[themeIndex].name, T("m_theme"))
	task.wait(0.3)
	themeBusy = false
end)

-- ภาษา: ข้อความจางออก -> เปลี่ยน -> จางเข้า
local fadeLabels = {}
for _, e in ipairs(localized) do
	if e[3] == "Text" then table.insert(fadeLabels, e[1]) end
end
for _, l in ipairs({ StatusVal, GameSub, GameName, SubmitLabel, HintLbl, OnlineLbl, OfflineLbl }) do
	table.insert(fadeLabels, l)
end

local langBusy = false
local function setLang(code)
	if code == LANG or langBusy then return end
	langBusy = true
	LANG = code
	pcall(function()
		if writefile then
			if makefolder and not (isfolder and isfolder(FOLDER)) then makefolder(FOLDER) end
			writefile(LANG_FILE, code)
		end
	end)
	setLangVisual()
	for _, l in ipairs(fadeLabels) do tw(l, 0.12, { TextTransparency = 1 }) end
	task.wait(0.14)
	refreshDynamic()
	for _, l in ipairs(fadeLabels) do tw(l, 0.2, { TextTransparency = 0 }) end
	toast("info", T("t_lang"), T("m_lang"))
	task.wait(0.2)
	langBusy = false
end
FlagTH.MouseButton1Click:Connect(function() setLang("th") end)
FlagEN.MouseButton1Click:Connect(function() setLang("en") end)
setLangVisual()

CloseBtn.MouseButton1Click:Connect(minimize)

-- ════════ INTRO: โลโก้เล็กๆ → ขยายเป็นการ์ดใหญ่ + โลโก้หมุน → เผยหน้าตา ════════
TweenService:Create(OLogoScale, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.1 }):Play()
TweenService:Create(Spin, TweenInfo.new(0.9, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = 360 }):Play()
tw(Card, 0.3, { GroupTransparency = 0 })
tw(StageScale, 0.45, { Scale = baseScale }, Enum.EasingStyle.Back)
task.delay(0.9, function() -- ขยายเป็นการ์ดใหญ่ พร้อมโผล่วงหมุน
	tw(Card, 0.55, { Size = UDim2.fromOffset(W, H) }, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut)
	tw(OLogo, 0.55, { Position = UDim2.new(0.5, 0, 0.5, -18) }, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut)
	task.delay(0.35, function() tw(SpinStroke, 0.3, { Transparency = 0 }) end)
end)
task.delay(2.7, function() -- เผยหน้าตาจริง
	tw(OLogoScale, 0.4, { Scale = 1.5 })
	tw(Overlay, 0.4, { GroupTransparency = 1 })
	task.delay(0.45, function() if Overlay.Parent then Overlay.Visible = false end end)
end)
