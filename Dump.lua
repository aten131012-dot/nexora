--[[
	Premium Hub UI  (single file, Luau, client side)

	Flow when the script runs:
	  1. Loading screen: small logo square with a 1 - 100% counter and a music clip
	  2. Loading clip (intro1/2/3.pack by the chosen graphics level), then FPS boost
	  3. Main window: sidebar, search, pages (Home and Settings pinned at the bottom)
	     Settings holds Location, Language (English / Thai), Graphics, Performance, Window and more.
	     The logo button at the top right of the screen shows / hides the window.

	Add your own features in the section marked  ADD YOUR TABS HERE  (inside buildMain).
	API:  tab = Hub:AddTab(name, optionalIconAssetId)
	      sec = tab:Section(title, startOpen)
	      sec:Label(text) / :Toggle{} / :Button{} / :Slider{} / :Dropdown{} / :Input{} / :Frame(height)
	      Hub:SetLanguage("en" | "th") / Hub:GetLanguage()
	      Hub:AddTranslations("th", {["My Button"] = "..."})  -- translate your own features
	      Hub:Translate(text, ...)                            -- for messages you set yourself
	      Hub:Notify(text, ...)                               -- small toast at the top of the screen
	      Any UI text that has a translation is switched automatically.
]]

-- =============================== CONFIG ===============================
local CONFIG = {
	HubName = "NEXORA Hub",                       -- shown next to the logo and on the loading screen
	Version = "v1.0.0",
	LogoId = "rbxassetid://76668825582999", -- top-left logo
	LogoImageScale = 0.8,                  -- picture size inside the logo slots (1 = fills the slot, lower = smaller picture)
	Subtitle = "Premium",                  -- small text next to the version chip
	DiscordInvite = "https://discord.gg/vHRMNpDsQ4", -- purple Discord button (top of the sidebar): copies this link and tries to open it
	Theme = "mono",                      -- "violet" (premium purple tint) or "mono" (the original black / white look)
	Language = "th",                       -- default language ("en" or "th"); a saved choice wins
	RememberLanguage = true,               -- false = every run starts in CONFIG.Language
	SettingsFile = "PJHub_settings.json",  -- where the chosen language is saved (executor file system)
	-- Icons: Lucide (lucide.dev). Roblox cannot draw SVG, so each icon is fetched as a white PNG
	-- (Iconify SVG -> wsrv.nl PNG), cached once via the executor, and tinted by the UI.
	-- Any value may also be a full PNG URL or an "rbxassetid://..." id. Failed icons fall back to a letter badge.
	Icons = {
		["Music"] = "music", ["Import Music"] = "download", ["Players"] = "users", ["Avatar"] = "circle-user-round",
		["Kid Mode"] = "baby", ["Tools"] = "wrench", ["Home"] = "house", ["Protection"] = "shield",
		["Chat & Spam"] = "message-square", ["Character & Warp"] = "navigation", ["House"] = "house",
		["Vehicles"] = "car", ["Settings"] = "settings", ["Credits"] = "award", ["Minimize"] = "minimize-2",
		["FPS"] = "gauge", ["Ping"] = "wifi", ["Time"] = "timer", ["Boost"] = "zap", ["Copy"] = "copy", ["Reset"] = "rotate-ccw",
		["Player"] = "user", ["Explorer"] = "boxes", ["Script Search"] = "search", ["Remotes"] = "radio-tower", ["Dumper"] = "file-braces", ["Guide"] = "book-open",
		["Copy ID"] = "id-card", ["Copy Name"] = "at-sign", ["Rejoin"] = "refresh-cw", ["Hop"] = "shuffle", ["Respawn"] = "user-x",
	},
	DefaultIcon = "layout-grid",           -- used by tabs that have no icon of their own

	BatteryFps = 30,                       -- frame cap while FPS Boost is on (battery saver)
	DefaultQuality = "Low",                -- "Low" / "Medium" / "High": the startup selection window is gone; Settings can still change it
	ToggleKey = Enum.KeyCode.RightShift,   -- show / hide the window (PC)
	GuiName = "gui",
}

-- =============================== SERVICES ===============================
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")

-- Logo preload: start downloading the logo the instant the script runs (before the game-loaded wait),
-- so it is already in the image cache when the loading screen, window and dock button show it.
task.spawn(function()
	pcall(function()
		local probe = Instance.new("ImageLabel")
		probe.Image = CONFIG.LogoId
		game:GetService("ContentProvider"):PreloadAsync({probe})
		probe:Destroy()
	end)
end)

if not game:IsLoaded() then game.Loaded:Wait() end
local LocalPlayer = Players.LocalPlayer

-- =============================== THEME ===============================
local PALETTES = {
	-- original black / white look
	mono = {
		bg = Color3.fromRGB(6, 6, 6), panel = Color3.fromRGB(12, 12, 12), card = Color3.fromRGB(18, 18, 18),
		card2 = Color3.fromRGB(28, 28, 28), card3 = Color3.fromRGB(46, 46, 46), line = Color3.fromRGB(85, 85, 85),
		off = Color3.fromRGB(60, 60, 60), text = Color3.fromRGB(242, 242, 242), muted = Color3.fromRGB(174, 174, 174),
		accent = Color3.fromRGB(215, 215, 215), accent2 = Color3.fromRGB(255, 255, 255), accentSoft = Color3.fromRGB(40, 40, 40),
		bad = Color3.fromRGB(255, 255, 255), purple = Color3.fromRGB(215, 215, 215),
	},
	-- premium: deep midnight with violet light
	violet = {
		bg = Color3.fromRGB(7, 7, 12), panel = Color3.fromRGB(13, 12, 20), card = Color3.fromRGB(20, 18, 30),
		card2 = Color3.fromRGB(31, 28, 46), card3 = Color3.fromRGB(50, 45, 76), line = Color3.fromRGB(92, 84, 140),
		off = Color3.fromRGB(62, 58, 88), text = Color3.fromRGB(245, 243, 255), muted = Color3.fromRGB(166, 160, 196),
		accent = Color3.fromRGB(178, 150, 255), accent2 = Color3.fromRGB(236, 228, 255), accentSoft = Color3.fromRGB(44, 36, 78),
		bad = Color3.fromRGB(255, 255, 255), purple = Color3.fromRGB(150, 110, 255),
	},
}
local C = {}
for k, v in pairs(PALETTES[CONFIG.Theme] or PALETTES.violet) do C[k] = v end
C.discord, C.discord2 = Color3.fromRGB(235, 235, 235), Color3.fromRGB(170, 170, 170) -- the purple Discord button (both themes)
local F = {reg = Enum.Font.Gotham, med = Enum.Font.GothamMedium, bold = Enum.Font.GothamBold}

-- Graphics presets. speed = animation duration multiplier, ease / pop = easing styles,
-- from = window scale when it flies out of the logo (nil = simple slide), rise = page slide distance,
-- stagger = delay between section cards, drag = drag / slider smoothing time.
local QUALITY = {
	Low = {loadTime = 1.6, speed = 0.45, ease = Enum.EasingStyle.Quad, pop = Enum.EasingStyle.Quad, from = nil, rise = 6, stagger = 0, drag = 0,
		shadow = false, blur = 0, particles = 0, shimmer = 0, glow = false,
		desc = "Fastest. Short, light animations with no effects."},
	Medium = {loadTime = 2, speed = 1, ease = Enum.EasingStyle.Quint, pop = Enum.EasingStyle.Quint, from = 0.4, rise = 14, stagger = 0.035, drag = 0.07,
		shadow = true, blur = 0, particles = 0, shimmer = 4.5, glow = false,
		desc = "Balanced. Soft animations, shadows and logo shine."},
	High = {loadTime = 2.4, speed = 1.25, ease = Enum.EasingStyle.Quint, pop = Enum.EasingStyle.Back, from = 0.15, rise = 24, stagger = 0.06, drag = 0.1,
		shadow = true, blur = 12, particles = 0, shimmer = 2.4, glow = true,
		desc = "Richest. Blur, glow and stronger motion."},
}
local ORDER = {"Low", "Medium", "High"}

local State = {
	quality = QUALITY[CONFIG.DefaultQuality] and CONFIG.DefaultQuality or "Medium",
	reduceMotion = true,
	uiScale = 1,
	sizePreset = "Medium",
	presets = {Small = {580, 420}, Medium = {680, 470}, Large = {860, 580}},
	fpsBoost = true,
	fpsLevel = "Low", -- every run starts at maximum anti-lag
	uiOpen = false,
	device = "PC",
	shadows = {},
	listeners = {},
}

-- =============================== SAVED SETTINGS ===============================
local function readSettings()
	local ok, data = pcall(function()
		if not isfile(CONFIG.SettingsFile) then return nil end
		return HttpService:JSONDecode(readfile(CONFIG.SettingsFile))
	end)
	return (ok and type(data) == "table") and data or {}
end

-- keeps any other saved keys; silently does nothing without file access (the choice then lasts one run)
local function saveSetting(key, value)
	return (pcall(function() -- true when the file was written
		local data = readSettings()
		data[key] = value
		writefile(CONFIG.SettingsFile, HttpService:JSONEncode(data))
	end))
end

-- Restore persistent interface and performance preferences before building the UI.
do
	local saved = readSettings()
	local scale = tonumber(saved.uiScale)
	if scale then State.uiScale = math.clamp(scale, 0.8, 1.2) end
	if saved.sizePreset == "Auto" or State.presets[saved.sizePreset] then
		State.sizePreset = saved.sizePreset
	end
end

-- every Toggle (unless created with NoSave = true) is listed here so "Save Enabled Features" can store it
-- and "Auto Load" can switch it back on. The toggle's Name is the key, so keep names unique.
local ToggleRegistry = {}



-- =============================== LOCATION (IP based) ===============================
-- Asks a public IP geolocation service where you are (country, province, city, time zone, coordinates).
-- The window clock follows the time zone found here; without HTTP access the device clock is used.
local Geo = {data = nil, failed = false, listeners = {}}

local function geoRequest(url)
	local req = (typeof(request) == "function" and request) or (typeof(http_request) == "function" and http_request) or (syn and syn.request)
	if req then
		local res = req({Url = url, Method = "GET"})
		if res and (res.StatusCode == nil or res.StatusCode == 200) then return res.Body end
		error("HTTP " .. tostring(res and res.StatusCode))
	end
	return game:HttpGet(url)
end

local function numOrNil(v) return tonumber(v) end
local function parseOffset(str) -- "+0700" / "+07:00" -> seconds
	if type(str) ~= "string" then return nil end
	local sg, h, m = string.match(str, "^([+-])(%d%d):?(%d%d)$")
	if not sg then return nil end
	return (tonumber(h) * 3600 + tonumber(m) * 60) * (sg == "-" and -1 or 1)
end

-- Every service guesses from the IP address and they disagree, so several are asked at once and the answer
-- most of them agree on is used.
local GEO_SOURCES = {
	{url = "https://ipwho.is/", parse = function(d)
		if d.success == false or type(d.latitude) ~= "number" then return nil end
		local tz = type(d.timezone) == "table" and d.timezone or {}
		return {country = d.country, code = d.country_code, region = d.region, city = d.city, lat = d.latitude, lon = d.longitude, tzId = tz.id, offset = tz.offset}
	end},
	{url = "http://ip-api.com/json/?fields=status,country,countryCode,regionName,city,lat,lon,timezone,offset", parse = function(d)
		if d.status ~= "success" or type(d.lat) ~= "number" then return nil end
		return {country = d.country, code = d.countryCode, region = d.regionName, city = d.city, lat = d.lat, lon = d.lon, tzId = d.timezone, offset = d.offset}
	end},
	{url = "https://ipapi.co/json/", parse = function(d)
		if d.error or not numOrNil(d.latitude) then return nil end
		return {country = d.country_name, code = d.country_code, region = d.region, city = d.city, lat = numOrNil(d.latitude), lon = numOrNil(d.longitude), tzId = d.timezone, offset = parseOffset(d.utc_offset)}
	end},
	{url = "https://get.geojs.io/v1/ip/geo.json", parse = function(d)
		if not numOrNil(d.latitude) then return nil end
		return {country = d.country, code = d.country_code, region = d.region, city = d.city, lat = numOrNil(d.latitude), lon = numOrNil(d.longitude), tzId = d.timezone}
	end},
	{url = "https://ipinfo.io/json", parse = function(d)
		local la, lo = string.match(tostring(d.loc), "^(-?[%d%.]+),(-?[%d%.]+)$")
		if not la then return nil end
		return {code = d.country, region = d.region, city = d.city, lat = tonumber(la), lon = tonumber(lo), tzId = d.timezone}
	end},
	{url = "https://api.bigdatacloud.net/data/reverse-geocode-client?localityLanguage=en", parse = function(d)
		if not numOrNil(d.latitude) then return nil end
		return {country = d.countryName, code = d.countryCode, region = d.principalSubdivision, city = d.city or d.locality, lat = numOrNil(d.latitude), lon = numOrNil(d.longitude)}
	end},
	{url = "https://api.ip.sb/geoip", parse = function(d)
		if not numOrNil(d.latitude) then return nil end
		return {country = d.country, code = d.country_code, region = d.region, city = d.city, lat = numOrNil(d.latitude), lon = numOrNil(d.longitude), tzId = d.timezone, offset = tonumber(d.offset)}
	end},
	{url = "https://freeipapi.com/api/json", parse = function(d)
		if not numOrNil(d.latitude) then return nil end
		return {country = d.countryName, code = d.countryCode, region = d.regionName, city = d.cityName, lat = numOrNil(d.latitude), lon = numOrNil(d.longitude)}
	end},
}

-- Thai names. Province and country come from built-in tables (always work); the city / district comes from
-- BigDataCloud's free reverse geocoder in Thai when it can be reached.
local THAI_PROVINCES, THAI_COUNTRIES = {}, {}
local function geoKey(str) return (string.lower(tostring(str or "")):gsub("changwat", ""):gsub("province", ""):gsub("[^%a]", "")) end
for pair in string.gmatch("Amnat Charoen|อำนาจเจริญ;Ang Thong|อ่างทอง;Bangkok|กรุงเทพมหานคร;Krung Thep Maha Nakhon|กรุงเทพมหานคร;Bangkok Metropolis|กรุงเทพมหานคร;Bueng Kan|บึงกาฬ;Buriram|บุรีรัมย์;Chachoengsao|ฉะเชิงเทรา;Chai Nat|ชัยนาท;Chaiyaphum|ชัยภูมิ;Chanthaburi|จันทบุรี;Chiang Mai|เชียงใหม่;Chiang Rai|เชียงราย;Chonburi|ชลบุรี;Chumphon|ชุมพร;Kalasin|กาฬสินธุ์;Kamphaeng Phet|กำแพงเพชร;Kanchanaburi|กาญจนบุรี;Khon Kaen|ขอนแก่น;Krabi|กระบี่;Lampang|ลำปาง;Lamphun|ลำพูน;Loei|เลย;Lopburi|ลพบุรี;Mae Hong Son|แม่ฮ่องสอน;Maha Sarakham|มหาสารคาม;Mukdahan|มุกดาหาร;Nakhon Nayok|นครนายก;Nakhon Pathom|นครปฐม;Nakhon Phanom|นครพนม;Nakhon Ratchasima|นครราชสีมา;Nakhon Sawan|นครสวรรค์;Nakhon Si Thammarat|นครศรีธรรมราช;Nan|น่าน;Narathiwat|นราธิวาส;Nong Bua Lamphu|หนองบัวลำภู;Nong Khai|หนองคาย;Nonthaburi|นนทบุรี;Pathum Thani|ปทุมธานี;Pattani|ปัตตานี;Phang Nga|พังงา;Phatthalung|พัทลุง;Phayao|พะเยา;Phetchabun|เพชรบูรณ์;Phetchaburi|เพชรบุรี;Phichit|พิจิตร;Phitsanulok|พิษณุโลก;Phra Nakhon Si Ayutthaya|พระนครศรีอยุธยา;Ayutthaya|พระนครศรีอยุธยา;Phrae|แพร่;Phuket|ภูเก็ต;Prachinburi|ปราจีนบุรี;Prachuap Khiri Khan|ประจวบคีรีขันธ์;Ranong|ระนอง;Ratchaburi|ราชบุรี;Rayong|ระยอง;Roi Et|ร้อยเอ็ด;Sa Kaeo|สระแก้ว;Sakon Nakhon|สกลนคร;Samut Prakan|สมุทรปราการ;Samut Sakhon|สมุทรสาคร;Samut Songkhram|สมุทรสงคราม;Saraburi|สระบุรี;Satun|สตูล;Sing Buri|สิงห์บุรี;Sisaket|ศรีสะเกษ;Songkhla|สงขลา;Sukhothai|สุโขทัย;Suphan Buri|สุพรรณบุรี;Surat Thani|สุราษฎร์ธานี;Surin|สุรินทร์;Tak|ตาก;Trang|ตรัง;Trat|ตราด;Ubon Ratchathani|อุบลราชธานี;Udon Thani|อุดรธานี;Uthai Thani|อุทัยธานี;Uttaradit|อุตรดิตถ์;Yala|ยะลา;Yasothon|ยโสธร", "[^;]+") do
	local en, th = string.match(pair, "^(.-)|(.+)$")
	if en then THAI_PROVINCES[geoKey(en)] = th end
end
for pair in string.gmatch("TH|ไทย;US|สหรัฐอเมริกา;GB|สหราชอาณาจักร;JP|ญี่ปุ่น;CN|จีน;KR|เกาหลีใต้;SG|สิงคโปร์;MY|มาเลเซีย;ID|อินโดนีเซีย;VN|เวียดนาม;PH|ฟิลิปปินส์;LA|ลาว;KH|กัมพูชา;MM|เมียนมา;IN|อินเดีย;AU|ออสเตรเลีย;NZ|นิวซีแลนด์;CA|แคนาดา;DE|เยอรมนี;FR|ฝรั่งเศส;IT|อิตาลี;ES|สเปน;RU|รัสเซีย;BR|บราซิล;MX|เม็กซิโก;AE|สหรัฐอาหรับเอมิเรตส์;SA|ซาอุดีอาระเบีย;TR|ตุรกี;NL|เนเธอร์แลนด์;SE|สวีเดน;NO|นอร์เวย์;FI|ฟินแลนด์;DK|เดนมาร์ก;CH|สวิตเซอร์แลนด์;TW|ไต้หวัน;HK|ฮ่องกง;MO|มาเก๊า;PK|ปากีสถาน;BD|บังกลาเทศ;LK|ศรีลังกา;NP|เนปาล;EG|อียิปต์;ZA|แอฟริกาใต้;AR|อาร์เจนตินา;PL|โปแลนด์;UA|ยูเครน;PT|โปรตุเกส;IE|ไอร์แลนด์;IL|อิสราเอล;BE|เบลเยียม;AT|ออสเตรีย;CZ|เช็กเกีย;GR|กรีซ;CL|ชิลี;CO|โคลอมเบีย;PE|เปรู;NG|ไนจีเรีย;KE|เคนยา;BN|บรูไน;MV|มัลดีฟส์;QA|กาตาร์;KW|คูเวต;IR|อิหร่าน;IQ|อิรัก", "[^;]+") do
	local code, th = string.match(pair, "^(.-)|(.+)$")
	if code then THAI_COUNTRIES[code] = th end
end

local function nonEmpty(v) return (type(v) == "string" and v ~= "") and v or nil end

local function fetchThai(g)
	local th = {}
	local ok, r = pcall(function()
		local url = string.format("https://api.bigdatacloud.net/data/reverse-geocode-client?latitude=%.5f&longitude=%.5f&localityLanguage=th", g.lat, g.lon)
		return HttpService:JSONDecode(geoRequest(url))
	end)
	if ok and type(r) == "table" then
		th.country = nonEmpty(r.countryName)
		th.region = nonEmpty(r.principalSubdivision)
		th.city = nonEmpty(r.city) or nonEmpty(r.locality)
	end
	if th.region then th.region = (th.region:gsub("^จังหวัด", "")) end
	th.country = THAI_COUNTRIES[g.code or ""] or th.country
	if g.code == "TH" then th.region = THAI_PROVINCES[geoKey(g.region)] or th.region end
	g.th = th
end

local function notifyGeo()
	for fn in pairs(Geo.listeners) do pcall(fn) end
end

local function mostCommon(values) -- values: list of strings; returns the one repeated most (first wins a tie)
	local count, best, bestN = {}, nil, 0
	for _, v in ipairs(values) do
		count[v] = (count[v] or 0) + 1
	end
	for _, v in ipairs(values) do
		if count[v] > bestN then best, bestN = v, count[v] end
	end
	return best
end

local function consensus(list)
	-- 1) country: the code most services report
	local codes = {}
	for _, r in ipairs(list) do if r.code then codes[#codes + 1] = r.code end end
	local code = mostCommon(codes)
	local inCountry = {}
	for _, r in ipairs(list) do
		if not code or r.code == code then inCountry[#inCountry + 1] = r end
	end
	-- 2) province / region: the one most of them agree on
	local keys = {}
	for _, r in ipairs(inCountry) do
		local k = geoKey(r.region)
		if k ~= "" then keys[#keys + 1] = k end
	end
	local winner = mostCommon(keys)
	local group = {}
	for _, r in ipairs(inCountry) do
		if not winner or geoKey(r.region) == winner then group[#group + 1] = r end
	end
	-- 3) city among those, coordinates averaged over those
	local cities = {}
	local latSum, lonSum = 0, 0
	for _, r in ipairs(group) do
		if nonEmpty(r.city) then cities[#cities + 1] = r.city end
		latSum += r.lat
		lonSum += r.lon
	end
	local city = mostCommon(cities)
	local out = {code = code, lat = latSum / #group, lon = lonSum / #group, city = city, votes = #group, asked = #list}
	for _, r in ipairs(group) do
		out.country = out.country or r.country
		out.region = out.region or r.region
		out.tzId = out.tzId or r.tzId
	end
	for _, r in ipairs(list) do -- time zone offset: the first service that knows it
		out.country = out.country or r.country
		out.tzId = out.tzId or r.tzId
		if type(r.offset) == "number" then out.offset = out.offset or r.offset end
	end
	return out
end

local function fetchGeo()
	local results, pending = {}, #GEO_SOURCES
	for idx, src in ipairs(GEO_SOURCES) do
		task.spawn(function()
			local ok, r = pcall(function()
				return src.parse(HttpService:JSONDecode(geoRequest(src.url)))
			end)
			if ok and r then results[idx] = r end
			pending -= 1
		end)
	end
	local started = os.clock()
	while pending > 0 and os.clock() - started < 8 do task.wait(0.1) end
	local list = {}
	for idx = 1, #GEO_SOURCES do
		if results[idx] then list[#list + 1] = results[idx] end
	end
	Geo.data = (#list > 0) and consensus(list) or nil
	Geo.failed = (Geo.data == nil)
	if Geo.data then pcall(fetchThai, Geo.data) end
	notifyGeo()
end

-- current time in the country found above (UTC + its offset); falls back to this device's clock
function Geo.now()
	local offset = Geo.data and Geo.data.offset
	if type(offset) == "number" then return os.date("!*t", os.time() + offset) end
	return os.date("*t")
end


-- =============================== LOCALIZATION ===============================
-- The English text is the key. Text without a translation is shown unchanged.
local LANGUAGES = {{code = "th", name = "ไทย"}, {code = "en", name = "English"}}
local TRANSLATIONS = {
	en = {},
	th = {
		-- navigation and pages
		["Home"] = "หน้าหลัก",
		["Settings"] = "ตั้งค่า",
		["Tap the logo at the top right to hide or show this window. Use the search box to find an option."] =
			"แตะโลโก้ที่มุมขวาบน เพื่อซ่อนหรือแสดงหน้าต่างนี้ ใช้ช่องค้นหา เพื่อหาตัวเลือก",
		["Status"] = "สถานะ",
		["Device"] = "อุปกรณ์",
		["Mobile"] = "มือถือ",
		["PC"] = "พีซี",
		["Graphics"] = "กราฟิก",
		["Premium"] = "พรีเมียม",
		-- v2 additions
		["Main Menu"] = "เมนูหลัก",
		["Copy My ID"] = "คัดลอกไอดีของฉัน",
		["Copy Username"] = "คัดลอกชื่อผู้ใช้",
		["Rejoin"] = "เข้าเซิร์ฟเวอร์เดิม",
		["Server Hop"] = "ย้ายเซิร์ฟเวอร์",
		["Reset Character"] = "รีเซ็ตตัวละคร",
		["Done!"] = "เรียบร้อย!",
		["Unavailable"] = "ใช้ไม่ได้",
		["My Info"] = "ข้อมูลของฉัน",
		["Username"] = "ชื่อผู้ใช้",
		["Display Name"] = "ชื่อที่แสดง",
		["User ID"] = "ไอดีผู้ใช้",
		["Account Age"] = "อายุบัญชี",
		["Place ID"] = "ไอดีแมพ",
		["Server ID"] = "ไอดีเซิร์ฟเวอร์",
		["Tap a row to copy it."] = "แตะแถวเพื่อคัดลอก",
		["%d days"] = "%d วัน",
		["Copy"] = "คัดลอก",
		["ID copied!"] = "คัดลอกไอดีแล้ว",
		["Username copied!"] = "คัดลอกชื่อผู้ใช้แล้ว",
		["Server ID copied!"] = "คัดลอกไอดีเซิร์ฟเวอร์แล้ว",
		["Discord link copied!"] = "คัดลอกลิงก์ Discord แล้ว",
		["Discord link is not set"] = "ยังไม่ได้ตั้งลิงก์ Discord",
		["Show FPS / Ping Overlay"] = "แสดง FPS / ปิง บนหน้าจอ",
		["Shows a small FPS and ping counter at the top of the screen."] = "แสดงตัวเลข FPS และปิงเล็กๆ ที่ด้านบนของหน้าจอ",
		["FPS Cap"] = "จำกัด FPS",
		["FPS Cap: %s"] = "จำกัด FPS: %s",
		["Not changed"] = "ไม่เปลี่ยน",
		["Unlimited"] = "ไม่จำกัด",
		["Not supported by your executor"] = "ตัวรันของคุณไม่รองรับ",
		["Window Transparency"] = "ความโปร่งใสของหน้าต่าง",
		-- settings
		["Language"] = "ภาษา",
		["Choose the interface language."] = "เลือกภาษาที่ใช้แสดงผล",
		["Graphics Quality"] = "คุณภาพกราฟิก",
		["Low"] = "ต่ำ",
		["Medium"] = "ปานกลาง",
		["High"] = "สูง",
		["Reduce Motion"] = "ลดการเคลื่อนไหว",
		["Turns off non-essential animations."] = "ปิดภาพเคลื่อนไหวที่ไม่จำเป็น",
		["Interface Scale"] = "ขนาดหน้าจอเมนู",
		["Performance"] = "ประสิทธิภาพ",
		["FPS Boost"] = "เพิ่ม FPS",
		["Reduces game effects. Stronger on lower graphics levels. Turn off to restore."] =
			"ลดเอฟเฟกต์ในเกม ยิ่งตั้งกราฟิกต่ำ ยิ่งลดมาก ปิดเพื่อคืนค่าเดิม",
		["Window"] = "หน้าต่าง",
		["Reset Window & Logo Position"] = "รีเซ็ตตำแหน่งหน้าต่างและโลโก้",
		["Toggle key: %s  |  Search: Ctrl + K"] = "ปุ่มเปิด/ปิด: %s  |  ค้นหา: Ctrl + K",
		["Credits"] = "เครดิต",
		-- home dashboard
		["Good morning"] = "สวัสดีตอนเช้า",
		["Good afternoon"] = "สวัสดีตอนบ่าย",
		["Good evening"] = "สวัสดีตอนเย็น",
		["Good night"] = "สวัสดียามดึก",
		["Live Stats"] = "สถิติสด",
		["Ping"] = "ปิง",
		["Players"] = "ผู้เล่น",
		["Session"] = "เวลาใช้งาน",
		["FPS history"] = "กราฟ FPS ย้อนหลัง",
		["Average %d   Lowest %d"] = "เฉลี่ย %d   ต่ำสุด %d",
		["Quick Actions"] = "ทางลัด",
		["FPS Boost: On"] = "เพิ่ม FPS: เปิด",
		["FPS Boost: Off"] = "เพิ่ม FPS: ปิด",
		["Copy Server ID"] = "คัดลอกรหัส เซิร์ฟเวอร์",
		["Copied!"] = "คัดลอกแล้ว",
		["Copy unavailable"] = "คัดลอกไม่ได้",
		["Reset Position"] = "รีเซ็ตตำแหน่ง",
		["Hide GUI"] = "ซ่อน GUI",
		["Open Settings"] = "เปิดการตั้งค่า",
		["On"] = "เปิด",
		["Off"] = "ปิด",
		["How to use"] = "วิธีใช้งาน",
		-- loading screen
		["Preparing the interface"] = "กำลังเตรียมหน้าเมนู",
		["Measuring FPS"] = "กำลังวัดค่า FPS",
		["Almost ready"] = "ใกล้เสร็จแล้ว",
		["Ready"] = "พร้อมใช้งาน",
		["Graphics: %s"] = "กราฟิก: %s",
		-- search
		["Search..."] = "ค้นหา...",
		["No results found"] = "ไม่พบผลลัพธ์",
		-- graphics quality window
		["Select UI Graphics Quality"] = "เลือกคุณภาพกราฟิก UI",
		["Choose how the interface looks and animates."] = "เลือกรูปแบบการแสดงผลและภาพเคลื่อนไหว",
		["Fastest. Short, light animations with no effects."] = "เร็วที่สุด ภาพเคลื่อนไหวสั้นและเบา ไม่มีเอฟเฟกต์",
		["Balanced. Soft animations, shadows and logo shine."] = "สมดุล ภาพเคลื่อนไหวนุ่มนวล มีเงา และแสงที่โลโก้",
		["Richest. Blur, glow and stronger motion."] = "สวยที่สุด มีเบลอ แสงเรือง และการเคลื่อนไหวที่ชัดขึ้น",
		["You can change this later in Settings."] = "เปลี่ยนได้ภายหลังในเมนูตั้งค่า",
		["Continue"] = "ดำเนินการต่อ",
		-- loading
		["Loading"] = "กำลังโหลด",
		["Boosting FPS"] = "กำลังเพิ่ม FPS",
		["FPS %d > %d"] = "FPS %d > %d",
		["FPS (boost on)"] = "FPS (เปิดบูสต์แล้ว)",
		-- loading screen
		["Initializing"] = "กำลังเริ่มต้น",
		["Loading modules"] = "กำลังโหลดโมดูล",
		["Building interface"] = "กำลังสร้างหน้าต่าง",
		["Applying settings"] = "กำลังตั้งค่า",
		-- server tools / saved features
		["Server"] = "เซิร์ฟเวอร์",
		["Utilities"] = "เครื่องมือ",
		["Menu Size"] = "ขนาดเมนู",
		["Window Size"] = "ขนาดหน้าต่าง",
		["PC only. Medium suits most screens."] = "เฉพาะ PC ขนาดกลางเหมาะกับจอส่วนใหญ่",
		["Small"] = "เล็ก",
		["Large"] = "ใหญ่",
		["Auto"] = "อัตโนมัติ",
		["Reset Size"] = "รีเซ็ตขนาด",
		["Back to Medium at 1.00 scale."] = "กลับเป็นขนาดกลาง สเกล 1.00",
		["Saved Features"] = "ฟีเจอร์ที่บันทึก",
		["Rejoin Server"] = "เข้าเซิร์ฟเวอร์เดิมอีกครั้ง",
		["Leaves and joins this same server again. If you are alone, a new server is used."] = "ออกแล้วเข้าเซิร์ฟเวอร์เดิมอีกครั้ง ถ้าอยู่คนเดียวจะเข้าเซิร์ฟเวอร์ใหม่แทน",
		["Random Server"] = "สุ่มเข้าเซิร์ฟเวอร์ใหม่",
		["Joins a random public server that is not full."] = "เข้าเซิร์ฟเวอร์สาธารณะที่ยังไม่เต็มแบบสุ่ม",
		["Low Population Server"] = "เซิร์ฟเวอร์คนน้อย (0-1 คน)",
		["Looks for a public server with 0-1 players. Roblox only lists servers that already have someone in them."] = "ค้นหาเซิร์ฟเวอร์สาธารณะที่มี 0-1 คน Roblox แสดงเฉพาะเซิร์ฟเวอร์ที่มีคนอยู่แล้ว",
		["Searching..."] = "กำลังค้นหา...",
		["Teleporting..."] = "กำลังย้ายเซิร์ฟเวอร์...",
		["Rejoining..."] = "กำลังเข้าใหม่...",
		["Search failed"] = "ค้นหาไม่สำเร็จ",
		["Teleport failed"] = "ย้ายเซิร์ฟเวอร์ไม่สำเร็จ",
		["No other server found"] = "ไม่พบเซิร์ฟเวอร์อื่น",
		["No server with 0-1 players found"] = "ไม่พบเซิร์ฟเวอร์ที่มี 0-1 คน",
		["Anti AFK"] = "กันหลุดเมื่อ AFK",
		["Stops Roblox from kicking you for being idle."] = "ป้องกันโดนเตะเพราะไม่ได้ขยับ",
		["Auto Rejoin"] = "เข้าเกมใหม่อัตโนมัติ",
		["Rejoins automatically when you are disconnected or kicked."] = "เข้าเกมใหม่เองเมื่อหลุดหรือโดนเตะ",
		["Copy Place ID"] = "คัดลอก Place ID",
		["Copy Join Link"] = "คัดลอกลิงก์เข้าเซิร์ฟเวอร์",
		["Saves every switch that is on right now. Needs an executor with file access."] = "บันทึกสวิตช์ทั้งหมดที่เปิดอยู่ตอนนี้ ต้องใช้ executor ที่เข้าถึงไฟล์ได้",
		["Save Enabled Features"] = "บันทึกฟีเจอร์ที่เปิดอยู่",
		["Saved!"] = "บันทึกแล้ว",
		["Save failed"] = "บันทึกไม่สำเร็จ",
		["Auto Load Saved Features"] = "เปิดฟีเจอร์ที่บันทึกอัตโนมัติ",
		["Turns the saved switches on automatically every time the script runs."] = "เปิดสวิตช์ที่บันทึกไว้ให้เองทุกครั้งที่รันสคริปต์",
		["Clear Saved Features"] = "ล้างค่าที่บันทึก",
		["Cleared!"] = "ล้างแล้ว",
		["Refresh Location"] = "ค้นหาตำแหน่งใหม่",
		["Show FPS Overlay"] = "แสดง FPS บนหน้าจอ",
		["Shows a small FPS counter at the top of the screen."] = "แสดงตัวเลข FPS เล็กๆ ที่ด้านบนของหน้าจอ",
		["Turn Off All Features"] = "ปิดฟังก์ชันทั้งหมด",
		["Switches off every feature that is on right now."] = "ปิดทุกฟังก์ชันที่เปิดอยู่ตอนนี้",
		["%d features turned off"] = "ปิดไปแล้ว %d ฟังก์ชัน",
		["Nothing is on"] = "ไม่มีฟังก์ชันที่เปิดอยู่",
		["Raises the frame-rate limit up to 1000 (needs an executor with setfpscap). The FPS you really get still depends on your device."] = "ปรับเพดาน FPS ได้สูงสุด 1000 (ต้องใช้ executor ที่รองรับ setfpscap) FPS ที่ได้จริงยังขึ้นกับเครื่องของคุณ",
		["Smooth Mode (Keeps Visuals)"] = "โหมดลื่น (คงภาพสวย)",
		["Turns off particle effects only when they are far from you. Everything near you stays exactly the same."] = "ปิดเอฟเฟกต์อนุภาคเฉพาะที่อยู่ไกลจากคุณ ของที่อยู่ใกล้ยังสวยเหมือนเดิม",
		["Effect Distance"] = "ระยะแสดงเอฟเฟกต์",
		["Effects farther than this many studs are switched off in Smooth Mode."] = "เอฟเฟกต์ที่ไกลกว่าระยะนี้ (สตั๊ด) จะถูกปิดในโหมดลื่น",
		["Camera & Visuals"] = "กล้องและภาพ",
		["Field of View"] = "มุมมองกล้อง (FOV)",
		["Custom FOV"] = "เปิด/ปิด FOV กำหนดเอง",
		["Max Zoom Distance"] = "ระยะซูมสูงสุด",
		["Fullbright"] = "สว่างเต็มที่",
		["Makes the whole map bright. Turn off to restore."] = "ทำให้ทั้งแมพสว่าง ปิดเพื่อคืนค่าเดิม",
		["Remove Fog"] = "ลบหมอก",
		["Clears the distance fog. Turn off to restore."] = "ลบหมอกระยะไกล ปิดเพื่อคืนค่าเดิม",
		["Toggle Key"] = "ปุ่มเปิด/ปิดเมนู",
		["Key that shows or hides this window (PC)."] = "ปุ่มที่ใช้แสดงหรือซ่อนหน้าต่าง (PC)",
		["Notifications"] = "การแจ้งเตือน",
		["Small pop-up messages at the top of the screen."] = "ข้อความเด้งเล็กๆ ที่ด้านบนจอ",
		["Search: Ctrl + K"] = "ค้นหา: Ctrl + K",
		["Copy Job ID"] = "คัดลอก Job ID",
		["Reset Saved Settings"] = "รีเซ็ตค่าที่บันทึกไว้",
		["Forgets the saved switches, FPS cap and toggle key."] = "ลบสวิตช์ที่บันทึก เพดาน FPS และปุ่มเปิดเมนู",
		["Tap x again to close and remove the hub"] = "แตะ × อีกครั้งเพื่อปิดและลบเมนู",
		-- device picker / device settings
		["Choose your device"] = "เลือกอุปกรณ์ของคุณ",
		["The interface will be sized to fit your choice."] = "ขนาดหน้าจอเมนูจะปรับให้พอดีกับที่คุณเลือก",
		["Larger window with a sidebar."] = "หน้าต่างใหญ่ มีแถบเมนูด้านข้าง",
		["Compact layout for touch screens."] = "จัดวางกะทัดรัด เหมาะกับจอสัมผัส",
		["Detected"] = "ตรวจพบ",
		["Auto-select this next time"] = "เลือกอันนี้อัตโนมัติในครั้งต่อไป",
		["If this is on, the next run skips this screen. You can change or turn it off in Settings."] = "ถ้าเปิดไว้ ครั้งต่อไปจะข้ามหน้านี้ ไปเปลี่ยนหรือปิดได้ที่ตั้งค่า",
		["Device Mode"] = "โหมดอุปกรณ์",
		["Resizes the interface for your device. Applies right away."] = "ปรับขนาดเมนูให้พอดีกับอุปกรณ์ มีผลทันที",
		["Auto Select Device"] = "เลือกอุปกรณ์อัตโนมัติ",
		["Skips the device selection screen on the next run and uses the mode above."] = "ข้ามหน้าเลือกอุปกรณ์ในครั้งต่อไป และใช้โหมดด้านบน",
		["If Auto Select Device is on, the next run skips the selection screen. Turn it off here to choose again."] = "ถ้าเปิดเลือกอัตโนมัติไว้ ครั้งต่อไปจะข้ามหน้าเลือกอุปกรณ์ ปิดที่นี่เพื่อเลือกใหม่",
		["Auto device: %s - change or turn it off in Settings"] = "อุปกรณ์อัตโนมัติ: %s - เปลี่ยนหรือปิดได้ที่ตั้งค่า",
		-- location / globe
		["My Location"] = "ตำแหน่งของฉัน",
		["Globe"] = "ลูกโลก",
		["Locate Me"] = "ไปที่จุดที่ฉันอยู่",
		["Drag the globe to rotate it."] = "ลากที่ลูกโลกเพื่อหมุน",
		["Country"] = "ประเทศ",
		["Province / Region"] = "จังหวัด / ภูมิภาค",
		["City"] = "เมือง",
		["Time Zone"] = "เขตเวลา",
		["UTC Offset"] = "ส่วนต่างเวลา UTC",
		["Local Time"] = "เวลาท้องถิ่น",
		["Coordinates"] = "พิกัด",
		["Locating..."] = "กำลังค้นหาตำแหน่ง...",
		["Location unavailable"] = "ไม่สามารถระบุตำแหน่งได้",
		["Location is estimated from your IP address, so it can be off by a city or two."] = "ตำแหน่งประมาณจาก IP ของคุณ อาจคลาดเคลื่อนได้ในระดับเมือง",
	},
}

local I18n = {lang = "en", bound = {}, listeners = {}}
do
	local saved = CONFIG.RememberLanguage and readSettings().language or nil
	if TRANSLATIONS[saved] then
		I18n.lang = saved
	elseif TRANSLATIONS[CONFIG.Language] then
		I18n.lang = CONFIG.Language
	end
end

-- translate; extra arguments fill %s / %d placeholders
local function tr(source, ...)
	if source == nil then return "" end
	local out = TRANSLATIONS[I18n.lang][source] or source
	if select("#", ...) > 0 then
		local ok, formatted = pcall(string.format, out, ...)
		if ok then return formatted end
	end
	return out
end

-- Sets obj[prop] to translated text and keeps it up to date when the language changes.
-- source = English text (with optional format arguments) or a function returning the final string.
local function localize(obj, prop, source, ...)
	local args = table.pack(...)
	local render = type(source) == "function" and source or function()
		return tr(source, table.unpack(args, 1, args.n))
	end
	local props = I18n.bound[obj]
	if not props then
		props = {}
		I18n.bound[obj] = props
		obj.Destroying:Once(function() I18n.bound[obj] = nil end)
	end
	local value = render()
	props[prop] = {render = render, last = value}
	obj[prop] = value
	return obj
end

local function refreshLanguage()
	for obj, props in pairs(I18n.bound) do
		for prop, rec in pairs(props) do
			if obj[prop] == rec.last then
				rec.last = rec.render()
				obj[prop] = rec.last
			else
				props[prop] = nil -- a script wrote its own text here: leave it alone
			end
		end
	end
end

local function setLanguage(code)
	if not TRANSLATIONS[code] then return false end
	if code ~= I18n.lang then
		I18n.lang = code
		saveSetting("language", code)
		refreshLanguage()
		for fn in pairs(I18n.listeners) do pcall(fn, code) end
	end
	return true
end

-- true if the lowercase query is found in the English or the translated version of any string
local function textMatches(sources, q)
	for _, str in ipairs(sources) do
		if string.find(string.lower(str), q, 1, true) or string.find(string.lower(tr(str)), q, 1, true) then
			return true
		end
	end
	return false
end

-- =============================== HELPERS ===============================
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props or {}) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end

local function corner(parent, r)
	return new("UICorner", {CornerRadius = UDim.new(0, r)}, parent)
end

local function stroke(parent, color, transparency, thickness)
	return new("UIStroke", {Color = color, Transparency = transparency or 0, Thickness = thickness or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, parent)
end

local function gradient(parent, c0, c1, rotation)
	return new("UIGradient", {Color = ColorSequence.new(c0, c1), Rotation = rotation or 0}, parent)
end

-- p: text, ts (text size), color, font, pos, size, align, yalign, wrap
local function text(parent, p)
	return new("TextLabel", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Font = p.font or F.med,
		TextSize = p.ts or 13,
		TextColor3 = p.color or C.text,
		Text = p.text or "",
		TextXAlignment = p.align or Enum.TextXAlignment.Left,
		TextYAlignment = p.yalign or Enum.TextYAlignment.Center,
		TextWrapped = p.wrap or false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = p.pos or UDim2.new(),
		Size = p.size or UDim2.fromScale(1, 1),
	}, parent)
end

-- text() that follows the selected language
local function ltext(parent, source, p)
	return localize(text(parent, p), "Text", source)
end

-- small flags drawn with plain frames: no emoji font or download needed, and nothing is rotated
local function makeFlag(parent, code, pos)
	local W, H = 30, 18
	local flag = new("Frame", {Name = "Flag_" .. code, Position = pos, Size = UDim2.fromOffset(W, H), BackgroundColor3 = Color3.fromRGB(1, 33, 105), BorderSizePixel = 0}, parent)
	local white, red = Color3.fromRGB(255, 255, 255), Color3.fromRGB(200, 16, 46)
	local function block(x, y, w, h, color)
		new("Frame", {Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = color, BorderSizePixel = 0}, flag)
	end
	if code == "th" then
		local thaiRed, thaiBlue = Color3.fromRGB(165, 25, 49), Color3.fromRGB(45, 42, 74)
		block(0, 0, W, 3, thaiRed)
		block(0, 3, W, 3, white)
		block(0, 6, W, 6, thaiBlue)
		block(0, 12, W, 3, white)
		block(0, 15, W, 3, thaiRed)
	else -- Union Jack, drawn row by row as horizontal runs
		local diagonal = math.sqrt(W * W + H * H)
		local function colorAt(x, y)
			local dx, dy = math.abs(x - W / 2), math.abs(y - H / 2)
			if dx < 2 or dy < 2 then return red end
			if dx < 3 or dy < 3 then return white end
			local d = math.min(math.abs(H * x - W * y), math.abs(H * x + W * y - W * H)) / diagonal
			if d < 0.8 then return red end
			if d < 2 then return white end
			return nil -- blue background
		end
		for y = 0, H - 1 do
			local start, color = 0, colorAt(0.5, y + 0.5)
			for x = 1, W do
				local nextColor = nil
				if x < W then nextColor = colorAt(x + 0.5, y + 0.5) end
				if x == W or nextColor ~= color then
					if color then block(start, y, x - start, 1, color) end
					start, color = x, nextColor
				end
			end
		end
	end
	stroke(flag, C.line, 0.4, 1)
	return flag
end

-- real length of a tween under the current graphics settings
local function duration(t)
	if State.reduceMotion then return 0 end
	return t * QUALITY[State.quality].speed
end

-- every UI animation goes through here, so the graphics level controls how soft or strong it feels
local function tw(obj, t, props, style, dir)
	local q = QUALITY[State.quality]
	if style == Enum.EasingStyle.Back then style = q.pop end
	local tween = TweenService:Create(obj, TweenInfo.new(duration(t), style or q.ease, dir or Enum.EasingDirection.Out), props)
	tween:Play()
	return tween
end

local function makeChevron(parent, pos)
	local box = new("Frame", {Position = pos, Size = UDim2.fromOffset(14, 14), BackgroundTransparency = 1, BorderSizePixel = 0}, parent)
	for _, a in ipairs({{4, 45}, {10, -45}}) do
		new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(a[1], 8), Size = UDim2.fromOffset(8, 2), Rotation = a[2], BackgroundColor3 = C.muted, BorderSizePixel = 0}, box)
	end
	return box
end

-- plus / minus open indicator. Nothing is rotated, so scrolling areas clip it correctly.
local function makeToggleMark(parent, pos, open)
	local box = new("Frame", {Position = pos, Size = UDim2.fromOffset(14, 14), BackgroundTransparency = 1, BorderSizePixel = 0}, parent)
	local function bar(size)
		return new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = size, BackgroundColor3 = C.muted, BorderSizePixel = 0}, box)
	end
	bar(UDim2.fromOffset(10, 2))
	local upright = bar(open and UDim2.fromOffset(2, 0) or UDim2.fromOffset(2, 10))
	return function(v)
		tw(upright, 0.2, {Size = v and UDim2.fromOffset(2, 0) or UDim2.fromOffset(2, 10)})
	end
end

-- Icons: Lucide PNGs (CONFIG.Icons) are downloaded once and cached; a letter badge shows until then.
local IconCache, IconPending = {}, {}

local function isPng(data)
	return type(data) == "string" and string.sub(data, 1, 4) == "\137PNG"
end

local function resolveIcon(spec)
	if type(spec) == "number" then return "rbxassetid://" .. spec end
	if type(spec) ~= "string" or spec == "" then return nil end
	if string.find(spec, "^[%a]+://") then return spec end
	-- a bare Lucide name
	local svg = "https://api.iconify.design/lucide/" .. spec .. ".svg?color=%23ffffff&width=96&height=96"
	return "https://wsrv.nl/?output=png&w=96&h=96&url=" .. HttpService:UrlEncode(svg)
end

-- the file name depends on the URL, so changing an icon never reuses the old cached picture
local function iconPath(url)
	local hash = 0
	for i = 1, #url do hash = (hash * 31 + string.byte(url, i)) % 2147483647 end
	return "PJHubL_" .. hash .. ".png"
end

local function fetchIcon(url)
	if string.find(url, "^rbxasset") or string.find(url, "^rbxthumb") then return url end
	local path = iconPath(url)
	if not (isfile(path) and isPng(readfile(path))) then
		local req = request or http_request or (syn and syn.request)
		local body = req({Url = url, Method = "GET"}).Body
		assert(isPng(body), "icon download failed") -- never cache an error page
		writefile(path, body)
	end
	return getcustomasset(path)
end

local function loadIcon(spec, cb)
	local url = resolveIcon(spec)
	if not url then return end
	if IconCache[url] then return cb(IconCache[url]) end
	if IconPending[url] then -- the sidebar and header share one download
		table.insert(IconPending[url], cb)
		return
	end
	IconPending[url] = {cb}
	task.spawn(function()
		local ok, asset = pcall(fetchIcon, url)
		local waiting = IconPending[url]
		IconPending[url] = nil
		if ok and asset then
			IconCache[url] = asset
			for _, fn in ipairs(waiting) do pcall(fn, asset) end
		end
	end)
end

local function makeIcon(parent, name, pos, size, override)
	local root = new("Frame", {Position = pos, Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, BorderSizePixel = 0}, parent)
	local badge = new("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.accentSoft, BorderSizePixel = 0}, root)
	corner(badge, math.floor(size * 0.32))
	local letter = text(badge, {text = string.upper(string.match(name, "^" .. utf8.charpattern) or "?"), ts = math.floor(size * 0.46), font = F.bold, color = C.accent2, align = Enum.TextXAlignment.Center})
	local img = new("ImageLabel", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.78, 0.78), BackgroundTransparency = 1, ImageTransparency = 1, ImageColor3 = C.muted, ScaleType = Enum.ScaleType.Fit}, root)
	local ic = {root = root, badge = badge, letter = letter, img = img, on = false}
	loadIcon(override or CONFIG.Icons[name] or CONFIG.DefaultIcon, function(a)
		img.Image = a
		ic.loaded = true
		tw(img, 0.25, {ImageTransparency = 0, ImageColor3 = ic.on and C.accent2 or C.muted})
		tw(badge, 0.25, {BackgroundTransparency = 1})
		tw(letter, 0.25, {TextTransparency = 1})
	end)
	return ic
end

local function detectDevice()
	if UIS.TouchEnabled and not UIS.KeyboardEnabled then return "Mobile" end
	return "PC"
end

-- =============================== FPS BOOST ===============================
-- Visual changes on this client only. Every changed value is remembered and restored when turned off.
-- High = lightest boost, Medium = also shadows and glow effects, Low = also particles and trails.
local Boost = {level = nil, saved = {}, conn = nil, run = 0, capped = false, oldCap = nil}

local function boostSet(obj, prop, value)
	pcall(function()
		local old = obj[prop]
		if old == value then return end
		local rec = Boost.saved[obj]
		if not rec then
			rec = {}
			Boost.saved[obj] = rec
			obj.Destroying:Once(function() Boost.saved[obj] = nil end)
		end
		if rec[prop] == nil then rec[prop] = old end
		obj[prop] = value
	end)
end

local function set3D(on)
	pcall(function() RunService:Set3dRenderingEnabled(on) end)
end

local function stopBoost()
	Boost.run += 1
	Boost.level = nil
	if Boost.conn then
		Boost.conn:Disconnect()
		Boost.conn = nil
	end
	for obj, rec in pairs(Boost.saved) do
		for prop, value in pairs(rec) do pcall(function() obj[prop] = value end) end
	end
	Boost.saved = {}
	if Boost.capped then pcall(function() setfpscap(Boost.oldCap or 60) end) end
	Boost.capped = false
	if Boost.oldQuality then
		pcall(function() settings().Rendering.QualityLevel = Boost.oldQuality end)
		Boost.oldQuality = nil
	end
end

-- raises (or sets) the frame-rate limit. Needs an executor with setfpscap; the fast flag is a second route used by FPS unlockers.
local function applyFpsCap(n)
	local ok = false
	if typeof(setfpscap) == "function" then
		ok = pcall(setfpscap, n)
	end
	if typeof(setfflag) == "function" then
		pcall(setfflag, "DFIntTaskSchedulerTargetFps", tostring(n))
		ok = true
	end
	return ok
end

-- Maximum level. Original values stay in Boost.saved, so turning it off restores them
-- and the dumper writes the originals instead of the lowered ones.
local function lighten(obj)
	if obj:IsA("BasePart") then
		if obj:IsA("Terrain") then return end
		boostSet(obj, "CastShadow", false)
		boostSet(obj, "Material", Enum.Material.SmoothPlastic)
		boostSet(obj, "Reflectance", 0)
		if obj:IsA("MeshPart") then boostSet(obj, "TextureID", "") end
	elseif obj:IsA("Decal") then -- also covers Texture
		boostSet(obj, "Transparency", 1)
	elseif obj:IsA("SpecialMesh") then
		boostSet(obj, "TextureId", "")
	elseif obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") or obj:IsA("Smoke") or obj:IsA("Fire")
		or obj:IsA("Sparkles") or obj:IsA("Light") or obj:IsA("Clouds") then
		boostSet(obj, "Enabled", false)
	elseif obj:IsA("Explosion") then
		boostSet(obj, "Visible", false)
	end
end

local function startBoost(level)
	if Boost.level == level then return end
	stopBoost()
	Boost.level = level
	local run = Boost.run
	pcall(function() -- battery saver: cap the frame rate
		if typeof(setfpscap) ~= "function" then return end
		if typeof(getfpscap) == "function" then Boost.oldCap = getfpscap() end
		applyFpsCap(State.fpsCap or CONFIG.BatteryFps)
		Boost.capped = true
	end)
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if terrain then
		boostSet(terrain, "WaterWaveSize", 0)
		boostSet(terrain, "WaterWaveSpeed", 0)
		boostSet(terrain, "WaterReflectance", 0)
		boostSet(terrain, "WaterTransparency", 1)
	end
	for _, e in ipairs(Lighting:GetDescendants()) do
		if e:IsA("PostEffect") and e.Name ~= "PJ_UIBlur" then
			local heavy = e:IsA("BloomEffect") or e:IsA("BlurEffect")
			if level ~= "High" or not heavy then boostSet(e, "Enabled", false) end
		elseif e:IsA("Atmosphere") and level == "Low" then
			boostSet(e, "Density", 0)
		end
	end
	if level ~= "High" then boostSet(Lighting, "GlobalShadows", false) end
	if level == "Low" then
		pcall(function()
			Boost.oldQuality = settings().Rendering.QualityLevel
			settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
		end)
		Boost.conn = workspace.DescendantAdded:Connect(lighten)
		task.spawn(function() -- a few milliseconds per frame, so large maps do not freeze
			local last = os.clock()
			for _, obj in ipairs(workspace:GetDescendants()) do
				if run ~= Boost.run then return end
				lighten(obj)
				if os.clock() - last >= 0.008 then
					task.wait()
					last = os.clock()
				end
			end
		end)
	end
end

-- =============================== GUI ROOT + CLEANUP ===============================
local function candidateParents()
	local list = {}
	pcall(function()
		if typeof(gethui) == "function" then list[#list + 1] = gethui() end
	end)
	pcall(function() list[#list + 1] = game:GetService("CoreGui") end)
	pcall(function() list[#list + 1] = LocalPlayer:WaitForChild("PlayerGui", 5) end)
	return list
end

local function mountGui()
	local parents = candidateParents()
	for _, p in ipairs(parents) do
		pcall(function()
			local old = p:FindFirstChild(CONFIG.GuiName)
			if old then old:Destroy() end
		end)
	end
	local old = Lighting:FindFirstChild("PJ_UIBlur")
	if old then old:Destroy() end

	local g = Instance.new("ScreenGui")
	g.Name = CONFIG.GuiName
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.DisplayOrder = 999
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	for _, p in ipairs(parents) do
		local ok = pcall(function() g.Parent = p end)
		if ok and g.Parent then return g end
	end
	g.Parent = LocalPlayer:WaitForChild("PlayerGui")
	return g
end

local Gui = mountGui()
local Alive = true
local conns = {}

local function bind(signal, fn)
	local c = signal:Connect(fn)
	conns[#conns + 1] = c
	return c
end

local function destroyAll()
	if not Alive then return end
	Alive = false
	stopBoost()
	set3D(true)
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	conns = {}
	local b = Lighting:FindFirstChild("PJ_UIBlur")
	if b then b:Destroy() end
	Gui:Destroy()
end

Gui.Destroying:Connect(destroyAll) -- also cleans up when the script is run again

-- Background blur (High only). One shared effect, removed on destroy.
local function setBlur(on)
	if not Alive then return end
	local size = on and QUALITY[State.quality].blur or 0
	local b = Lighting:FindFirstChild("PJ_UIBlur")
	if not b and size > 0 then
		b = new("BlurEffect", {Name = "PJ_UIBlur", Size = 0}, Lighting)
	end
	if b then tw(b, 0.35, {Size = size}) end
end

local function applyQuality(name)
	if not QUALITY[name] then return end
	State.quality = name
	local fx = QUALITY[name]
	for _, s in ipairs(State.shadows) do s.f.Visible = fx.shadow end
	setBlur(State.uiOpen)
	for _, fn in ipairs(State.listeners) do pcall(fn, name) end
end

-- Smooth dragging. Only the finger / mouse that started the drag can move the target.
-- opts.start() = start position, opts.clamp(p) = keep on screen, opts.moved(p) = new position
-- Returns a function telling whether the last press turned into a drag.
local function makeDraggable(handle, target, opts)
	local active, startPoint, startPos, moved = nil, nil, nil, false
	bind(handle.InputBegan, function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			active, moved = i, false
			startPoint = i.Position
			startPos = opts.start and opts.start() or target.Position
			local c
			c = i.Changed:Connect(function()
				if i.UserInputState == Enum.UserInputState.End then
					if active == i then active = nil end
					c:Disconnect()
				end
			end)
		end
	end)
	bind(UIS.InputChanged, function(i)
		if not active then return end
		local mouse = active.UserInputType == Enum.UserInputType.MouseButton1 and i.UserInputType == Enum.UserInputType.MouseMovement
		if not (mouse or i == active) then return end
		local d = i.Position - startPoint
		if not moved and d.Magnitude < 6 then return end
		moved = true
		local p = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		if opts.clamp then p = opts.clamp(p) end
		tw(target, QUALITY[State.quality].drag, {Position = p}, Enum.EasingStyle.Quad)
		if opts.moved then opts.moved(p) end
	end)
	return function() return moved end
end

-- =============================== LANGUAGE BUTTONS ===============================
-- one flag button per language, used by the first window and by Settings
local function addLanguageButtons(holder, cellSize, gap, showNames)
	new("UIGridLayout", {CellSize = cellSize, CellPadding = UDim2.fromOffset(gap, 0), FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder}, holder)
	local choices = {}
	local function paint()
		for code, c in pairs(choices) do
			local on = (code == I18n.lang) -- the selected one gets the accent outline
			tw(c.btn, 0.15, {BackgroundColor3 = on and C.accentSoft or C.card})
			tw(c.stroke, 0.15, {Color = on and C.accent or C.line, Transparency = on and 0 or 0.6})
			if c.label then tw(c.label, 0.15, {TextColor3 = on and C.accent2 or C.muted}) end
		end
	end
	for i, info in ipairs(LANGUAGES) do
		local btn = new("TextButton", {Name = "Language_" .. info.code, BackgroundColor3 = C.card, BackgroundTransparency = 0.15, AutoButtonColor = false, Text = "", BorderSizePixel = 0, LayoutOrder = i}, holder)
		corner(btn, showNames and 13 or 10)
		local choice = {btn = btn, stroke = stroke(btn, C.line, 0.6, 1.5)}
		makeFlag(btn, info.code, showNames and UDim2.new(0, 12, 0.5, -9) or UDim2.new(0.5, -15, 0.5, -9))
		if showNames then -- each language is always written in its own script
			choice.label = text(btn, {text = info.name, ts = 13, font = F.bold, pos = UDim2.fromOffset(52, 0), size = UDim2.new(1, -58, 1, 0)})
		end
		choices[info.code] = choice
		btn.Activated:Connect(function() setLanguage(info.code) end)
	end
	paint()
	I18n.listeners[paint] = true
	holder.Destroying:Once(function() I18n.listeners[paint] = nil end)
end

-- the Thai / English flag switch shown at the bottom right of every window
local function addLanguageSwitch(parent, position, w, h)
	w, h = w or 46, h or 36
	local holder = new("Frame", {Name = "LanguageSwitch", AnchorPoint = Vector2.new(1, 1), Position = position, Size = UDim2.fromOffset(w * 2 + 4, h), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 20}, parent)
	addLanguageButtons(holder, UDim2.fromOffset(w, h), 4, false)
	return holder
end

-- =============================== PAGE / SECTION COMPONENTS ===============================
local Page = {}
Page.__index = Page

function Page:SetColumns(n)
	self.single = (n == 1)
	self.Right.Visible = not self.single
	self.Left.Size = self.single and UDim2.new(1, 0, 0, 0) or UDim2.new(0.5, -6, 0, 0)
	for _, el in ipairs(self.Elements) do
		el.Frame.Parent = (self.single or el.Col == 1) and self.Left or self.Right
	end
end

-- Section card. Wide windows lay sections out in two columns (balanced by estimated height),
-- narrow windows fall back to one column. Optional 3rd argument forces column 1 or 2.
function Page:Section(title, startOpen, column)
	local page = self
	if startOpen == nil then startOpen = true end
	local rec = {Title = title, Items = {}, Order = #page.Elements + 1}
	local pending = {}
	local M = State.device == "Mobile"
	local FH = M and 50 or 44
	rec.Col = column or ((page.colH[1] <= page.colH[2]) and 1 or 2)
	page.colH[rec.Col] += 58
	local order = 0
	local function nextOrder()
		order += 1
		return order
	end
	local function addKey(...) -- searchable strings (matched in English and the current language)
		pending = {}
		for _, str in ipairs({...}) do
			if str ~= "" then pending[#pending + 1] = str end
		end
	end
	local function est(n)
		page.colH[rec.Col] += n
	end

	local card = new("Frame", {Name = "Section", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C.panel, BackgroundTransparency = 0.2, BorderSizePixel = 0, LayoutOrder = rec.Order}, (page.single or rec.Col == 1) and page.Left or page.Right)
	corner(card, 18)
	stroke(card, C.line, 0.72, 1)
	new("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, card)
	new("UIPadding", {PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 12), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8)}, card)
	rec.Frame = card
	page.Elements[#page.Elements + 1] = rec

	local head = new("TextButton", {Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = C.card2, BackgroundTransparency = 1, AutoButtonColor = false, Text = "", BorderSizePixel = 0, LayoutOrder = 0}, card)
	corner(head, 12)
	ltext(head, title, {ts = 14, font = F.bold, pos = UDim2.fromOffset(8, 0), size = UDim2.new(1, -42, 1, 0)})
	local setMark = makeToggleMark(head, UDim2.new(1, -30, 0.5, -7), startOpen)

	local body = new("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, BorderSizePixel = 0, LayoutOrder = 1, Visible = startOpen}, card)
	new("UIListLayout", {Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder}, body)
	new("UIPadding", {PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6)}, body)

	local open = startOpen
	rec.Body = body
	rec.IsOpen = function() return open end
	if not M then -- hover states can stick on touch screens
		head.MouseEnter:Connect(function() tw(head, 0.12, {BackgroundTransparency = 0.5}) end)
		head.MouseLeave:Connect(function() tw(head, 0.12, {BackgroundTransparency = 1}) end)
	end
	head.MouseButton1Click:Connect(function()
		open = not open
		body.Visible = open
		setMark(open)
	end)

	-- one control = a column: [control] then an optional muted description underneath
	local function row()
		local r = new("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, BorderSizePixel = 0, LayoutOrder = nextOrder()}, body)
		new("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, r)
		rec.Items[#rec.Items + 1] = {f = r, k = pending}
		return r
	end
	local function desc(r, str)
		if not str or str == "" then return end
		local d = ltext(r, str, {ts = 12, color = C.muted, wrap = true, yalign = Enum.TextYAlignment.Top, size = UDim2.new(1, 0, 0, 0)})
		d.AutomaticSize = Enum.AutomaticSize.Y
		d.TextTruncate = Enum.TextTruncate.None
		d.LayoutOrder = 20
		est(16)
	end

	local sec = {}

	function sec:SetOrder(n) -- fixes the card position inside its column
		rec.Order = n
		card.LayoutOrder = n
	end

	function sec:IsOpen() return open end

	function sec:Frame(h, ...) -- optional extra strings make the frame searchable
		est(h)
		local f = new("Frame", {Size = UDim2.new(1, 0, 0, h), BackgroundTransparency = 1, BorderSizePixel = 0, LayoutOrder = nextOrder()}, body)
		if select("#", ...) > 0 then
			addKey(...)
			rec.Items[#rec.Items + 1] = {f = f, k = pending}
		end
		return f
	end

	function sec:Label(str, ...) -- extra arguments fill %s placeholders
		addKey(str)
		est(32)
		local l = text(body, {ts = 13, color = C.muted, wrap = true, yalign = Enum.TextYAlignment.Top, size = UDim2.new(1, 0, 0, 0)})
		localize(l, "Text", str, ...)
		l.AutomaticSize = Enum.AutomaticSize.Y
		l.TextTruncate = Enum.TextTruncate.None
		l.LayoutOrder = nextOrder()
		rec.Items[#rec.Items + 1] = {f = l, k = pending}
		return l
	end

	function sec:Toggle(o)
		addKey(o.Name, o.Description or "")
		est(o.Description and 56 or 34)
		local r = row()
		local top = new("Frame", {Size = UDim2.new(1, 0, 0, M and 36 or 28), BackgroundTransparency = 1, BorderSizePixel = 0, LayoutOrder = 1}, r)
		ltext(top, o.Name, {ts = 13, font = F.bold, size = UDim2.new(1, -64, 1, 0)})
		local track = new("TextButton", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(48, 26), BackgroundColor3 = C.off, AutoButtonColor = false, Text = "", BorderSizePixel = 0}, top)
		corner(track, 13)
		local tStroke = stroke(track, C.line, 0.6, 1)
		local knob = new("Frame", {AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0), Size = UDim2.fromOffset(20, 20), BackgroundColor3 = Color3.fromRGB(205, 205, 205), BorderSizePixel = 0}, track)
		corner(knob, 10)
		local state = o.Default == true
		local function render(anim)
			local t = anim and 0.2 or 0
			tw(track, t, {BackgroundColor3 = state and C.accent or C.off})
			tw(tStroke, t, {Color = state and C.accent2 or C.line, Transparency = state and 0.35 or 0.6})
			tw(knob, t, {Position = state and UDim2.new(1, -23, 0.5, 0) or UDim2.new(0, 3, 0.5, 0), BackgroundColor3 = state and C.bg or Color3.fromRGB(205, 205, 205)}, Enum.EasingStyle.Back)
		end
		render(false)
		track.MouseButton1Click:Connect(function()
			state = not state
			render(true)
			if o.Callback then task.spawn(o.Callback, state) end
		end)
		desc(r, o.Description)
		local api = {}
		function api:Set(v)
			state = v and true or false
			render(true)
		end
		function api:Get() return state end
		function api:Apply(v) -- sets the switch AND runs its callback (Set alone only moves the switch)
			v = v and true or false
			api:Set(v)
			if o.Callback then task.spawn(o.Callback, v) end
		end
		if not o.NoSave then ToggleRegistry[#ToggleRegistry + 1] = {name = o.Name, api = api} end
		return api
	end

	function sec:Button(o)
		addKey(o.Name, o.Description or "")
		est(o.Description and 66 or 44)
		local r = row()
		local b = new("TextButton", {Size = UDim2.new(1, 0, 0, FH), BackgroundColor3 = C.card, BackgroundTransparency = 0.15, AutoButtonColor = false, Text = "", TextWrapped = true, Font = F.bold, TextSize = 13, TextColor3 = C.text, BorderSizePixel = 0, LayoutOrder = 1}, r)
		localize(b, "Text", o.Name)
		corner(b, 13)
		local bs = stroke(b, C.line, 0.55, 1)
		b.MouseEnter:Connect(function()
			tw(b, 0.12, {BackgroundColor3 = C.card2, BackgroundTransparency = 0})
			tw(bs, 0.12, {Color = C.accent2, Transparency = 0.4})
		end)
		b.MouseLeave:Connect(function()
			tw(b, 0.12, {BackgroundColor3 = C.card, BackgroundTransparency = 0.15})
			tw(bs, 0.12, {Color = C.line, Transparency = 0.55})
		end)
		local bScale = new("UIScale", {Scale = 1}, b)
		b.MouseButton1Down:Connect(function()
			tw(b, 0.08, {BackgroundColor3 = C.accentSoft})
			tw(bScale, 0.08, {Scale = 0.98})
		end)
		b.MouseButton1Up:Connect(function()
			tw(b, 0.12, {BackgroundColor3 = C.card2})
			tw(bScale, 0.18, {Scale = 1}, Enum.EasingStyle.Back)
		end)
		b.MouseButton1Click:Connect(function()
			if o.Callback then task.spawn(o.Callback) end
		end)
		desc(r, o.Description)
		return b
	end

	function sec:Slider(o)
		addKey(o.Name, o.Description or "")
		est(o.Description and 70 or 50)
		local min, max, step = o.Min or 0, o.Max or 100, o.Step or 1
		local decimals = (step % 1 ~= 0) and 2 or 0
		local val = math.clamp(o.Default or min, min, max)
		local r = row()
		local top = new("Frame", {Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, BorderSizePixel = 0, LayoutOrder = 1}, r)
		ltext(top, o.Name, {ts = 13, font = F.bold, size = UDim2.new(1, -90, 1, 0)})
		local valLbl = text(top, {text = "", ts = 12, color = C.muted, align = Enum.TextXAlignment.Right, pos = UDim2.new(1, -80, 0, 0), size = UDim2.fromOffset(80, 20)})
		local hit = new("TextButton", {Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1, AutoButtonColor = false, Text = "", BorderSizePixel = 0, LayoutOrder = 2}, r)
		local track = new("Frame", {AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = C.off, BorderSizePixel = 0}, hit)
		corner(track, 3)
		local fill = new("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0}, track)
		corner(fill, 3)
		gradient(fill, C.accent, C.accent2, 0)
		local knob = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0}, fill)
		corner(knob, 8)
		stroke(knob, C.bg, 0, 2)

		local function render()
			local f = (max > min) and (val - min) / (max - min) or 0
			tw(fill, QUALITY[State.quality].drag, {Size = UDim2.fromScale(math.clamp(f, 0, 1), 1)}, Enum.EasingStyle.Quad)
			if o.Format then
				local okF, s = pcall(o.Format, val)
				valLbl.Text = okF and tostring(s) or tostring(val)
			else
				valLbl.Text = string.format("%." .. decimals .. "f", val) .. (o.Suffix or "")
			end
		end
		local function setFromX(x)
			local f = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
			local v = min + (max - min) * f
			v = math.floor(v / step + 0.5) * step
			val = math.clamp(v, min, max)
			render()
			if o.Live and o.Callback then task.spawn(o.Callback, val) end -- Live = true: also fire while dragging
		end
		render()

		local dragging = false
		hit.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				page.Frame.ScrollingEnabled = false
				setFromX(i.Position.X)
			end
		end)
		bind(UIS.InputChanged, function(i)
			if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
				setFromX(i.Position.X)
			end
		end)
		bind(UIS.InputEnded, function(i)
			if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
				dragging = false
				page.Frame.ScrollingEnabled = true
				if o.Callback then task.spawn(o.Callback, val) end -- fires on release
			end
		end)
		desc(r, o.Description)
		local api = {Frame = r}
		function api:Set(v)
			val = math.clamp(v, min, max)
			render()
		end
		function api:Get() return val end
		return api
	end

	function sec:Dropdown(o) -- options are shown translated; Callback / Get return the original values
		addKey(o.Name, o.Description or "", table.unpack(o.Options))
		est(o.Description and 92 or 70)
		local r = row()
		local lbl = ltext(r, o.Name, {ts = 13, font = F.bold, size = UDim2.new(1, 0, 0, 18)})
		lbl.LayoutOrder = 0
		local field = new("TextButton", {Size = UDim2.new(1, 0, 0, FH), BackgroundColor3 = C.bg, BackgroundTransparency = 0.1, AutoButtonColor = false, Text = "", BorderSizePixel = 0, LayoutOrder = 1}, r)
		corner(field, 13)
		local fs = stroke(field, C.line, 0.6, 1)
		local selected = o.Default or (not o.Placeholder and o.Options[1]) or nil
		local valueLbl = ltext(field, selected or o.Placeholder or "", {ts = 13, color = selected and C.text or C.muted, pos = UDim2.fromOffset(16, 0), size = UDim2.new(1, -48, 1, 0)})
		local setMark = makeToggleMark(field, UDim2.new(1, -30, 0.5, -7), false)
		local list = new("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C.bg, BackgroundTransparency = 0.1, BorderSizePixel = 0, Visible = false, LayoutOrder = 2}, r)
		corner(list, 13)
		stroke(list, C.line, 0.6, 1)
		new("UIListLayout", {SortOrder = Enum.SortOrder.LayoutOrder}, list)
		new("UIPadding", {PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4)}, list)

		local buttons = {}
		local function paint()
			for name, b in pairs(buttons) do
				local on = (name == selected)
				tw(b, 0.15, {BackgroundTransparency = on and 0.8 or 1, TextColor3 = on and C.accent2 or C.text})
			end
		end
		local open = false
		local function setOpen(v)
			open = v
			list.Visible = v
			if v then
				list.BackgroundTransparency = 1
				tw(list, 0.18, {BackgroundTransparency = 0.1})
				for _, b in pairs(buttons) do
					b.TextTransparency = 1
					tw(b, 0.22, {TextTransparency = 0})
				end
			end
			setMark(v)
			tw(fs, 0.15, {Color = v and C.accent or C.line, Transparency = v and 0.2 or 0.6})
		end
		for idx, opt in ipairs(o.Options) do
			local ob = new("TextButton", {Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = C.accent, BackgroundTransparency = 1, AutoButtonColor = false, Text = "", Font = F.med, TextSize = 13, TextColor3 = C.text, BorderSizePixel = 0, LayoutOrder = idx}, list)
			localize(ob, "Text", opt)
			corner(ob, 9)
			buttons[opt] = ob
			ob.MouseButton1Click:Connect(function()
				selected = opt
				localize(valueLbl, "Text", opt)
				valueLbl.TextColor3 = C.text
				paint()
				setOpen(false)
				if o.Callback then task.spawn(o.Callback, opt) end
			end)
		end
		paint()
		field.MouseButton1Click:Connect(function() setOpen(not open) end)
		desc(r, o.Description)
		local api = {}
		function api:Set(v)
			selected = v
			localize(valueLbl, "Text", v)
			valueLbl.TextColor3 = C.text
			paint()
		end
		function api:Get() return selected end
		return api
	end

	function sec:Input(o)
		addKey(o.Name, o.Description or "")
		est(o.Description and 92 or 70)
		local r = row()
		local lbl = ltext(r, o.Name, {ts = 13, font = F.bold, size = UDim2.new(1, 0, 0, 18)})
		lbl.LayoutOrder = 0
		local box = new("TextBox", {Size = UDim2.new(1, 0, 0, FH), BackgroundColor3 = C.bg, BackgroundTransparency = 0.1, Font = F.med, TextSize = 13, TextColor3 = C.text, PlaceholderColor3 = C.muted, Text = o.Default or "", ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0, LayoutOrder = 1}, r)
		localize(box, "PlaceholderText", o.Placeholder or "")
		corner(box, 13)
		local st = stroke(box, C.line, 0.6, 1)
		new("UIPadding", {PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16)}, box)
		box.Focused:Connect(function() tw(st, 0.15, {Color = C.accent, Transparency = 0}) end)
		box.FocusLost:Connect(function()
			tw(st, 0.15, {Color = C.line, Transparency = 0.6})
			if o.Callback then task.spawn(o.Callback, box.Text) end
		end)
		desc(r, o.Description)
		return box
	end

	return sec
end

-- =============================== MAIN WINDOW ===============================
local function buildMain()
	local Hub = {Ready = false}
	local pages, tabCount = {}, 0
	local current, query, isOpen = nil, "", false
	local headerIcon
	local restPos = UDim2.fromScale(0.5, 0.5) -- where the open window sits
	local animToken = 0
	local mobile = State.device == "Mobile"
	local tabH = mobile and 50 or 44
	local narrow, expanded, mainW, titleHidden = false, false, 500, false
	local headerH = mobile and 58 or 68
	-- toast at the top of the screen (Hub:Notify) + clipboard helper that confirms with a toast
	local toastNow, toastToken = nil, 0
	local function toast(color, msg, ...) -- color = nil: normal toast, otherwise a warning in that colour
		if not Alive or (State.muteToasts and not color) then return end
		toastToken += 1
		local token = toastToken
		if toastNow then toastNow:Destroy() end
		local f = new("Frame", {Name = "Toast", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -60), Size = UDim2.fromOffset(0, 40), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = C.card, BackgroundTransparency = 0.04, BorderSizePixel = 0, ZIndex = 60}, Gui)
		toastNow = f
		corner(f, 20)
		stroke(f, color or C.purple, color and 0 or 0.2, 1.5)
		new("UISizeConstraint", {MaxSize = Vector2.new(math.max(Gui.AbsoluteSize.X - 24, 200), 40)}, f)
		new("UIPadding", {PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18)}, f)
		local l = text(f, {text = tr(msg, ...), ts = 13, font = F.bold, color = color, size = UDim2.fromOffset(0, 40)})
		l.AutomaticSize = Enum.AutomaticSize.X
		l.ZIndex = 61
		tw(f, 0.35, {Position = UDim2.new(0.5, 0, 0, 54)}, Enum.EasingStyle.Back)
		task.delay(color and 4.5 or 2.2, function()
			if not Alive or token ~= toastToken or not f.Parent then return end
			tw(f, 0.25, {Position = UDim2.new(0.5, 0, 0, -60)}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			task.delay(0.3, function() if f.Parent then f:Destroy() end end)
		end)
	end
	local function notify(msg, ...) toast(nil, msg, ...) end
	local function copyValue(str, okMsg)
		local ok = pcall(function()
			local fn = setclipboard or toclipboard
			fn(str)
		end)
		notify(ok and (okMsg or "Copied!") or "Copy unavailable")
		return ok
	end

	-- root + shadow + body -----------------------------------------------------------
	local win = new("Frame", {Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(760, 470), BackgroundTransparency = 1, Visible = false}, Gui)
	local userScale = new("UIScale", {Scale = State.uiScale}, win)

	for _, s in ipairs({{28, 10, 0.9, 30}, {12, 4, 0.8, 24}}) do
		local f = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, s[2]), Size = UDim2.new(1, s[1], 1, s[1]), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 0, Visible = QUALITY[State.quality].shadow}, win)
		corner(f, s[4])
		State.shadows[#State.shadows + 1] = {f = f, t = s[3]}
	end

	local body = new("Frame", {Name = "Body", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.bg, BackgroundTransparency = 0.08, BorderSizePixel = 0, ClipsDescendants = true, Active = true, ZIndex = 1}, win)
	corner(body, 26)
	local bodyStroke = stroke(body, C.line, 0.6, 1)
	local bodyShine = new("UIGradient", {Color = ColorSequence.new({ColorSequenceKeypoint.new(0, C.line), ColorSequenceKeypoint.new(0.5, C.accent2), ColorSequenceKeypoint.new(1, C.line)}), Enabled = false}, bodyStroke)
	-- faint white haze across the top of the window
	local haze = new("Frame", {Size = UDim2.new(1, 0, 0, 220), BackgroundColor3 = C.accent, BackgroundTransparency = 0, BorderSizePixel = 0, ZIndex = 0}, body)
	new("UIGradient", {Rotation = 90, Transparency = NumberSequence.new(0.93, 1)}, haze)
	corner(haze, 26)
	-- soft light in the bottom-right corner
	local glow2 = new("Frame", {AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Size = UDim2.fromOffset(420, 260), BackgroundColor3 = C.purple, BorderSizePixel = 0, ZIndex = 0}, body)
	new("UIGradient", {Rotation = 135, Transparency = NumberSequence.new(1, 0.9)}, glow2)
	corner(glow2, 26)

	-- sidebar ---------------------------------------------------------------------
	local isCompact, twoColumns = false, false
	local side = new("Frame", {Name = "Side", Size = UDim2.new(0, 232, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0}, body)
	-- sidebar background: rounded on the left, square on the right
	local sideClip = new("Frame", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 0}, side)
	corner(new("Frame", {Size = UDim2.new(1, 26, 1, 0), BackgroundColor3 = C.panel, BackgroundTransparency = 0.2, BorderSizePixel = 0}, sideClip), 26)
	new("Frame", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = C.line, BackgroundTransparency = 0.75, BorderSizePixel = 0}, side)
	local brandLogo = new("ImageLabel", {Position = UDim2.fromOffset(16, 16), Size = UDim2.fromOffset(38, 38), BackgroundColor3 = C.card, Image = "", BorderSizePixel = 0}, side)
	new("ImageLabel", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(CONFIG.LogoImageScale, CONFIG.LogoImageScale), BackgroundTransparency = 1, Image = CONFIG.LogoId, ScaleType = Enum.ScaleType.Fit, BorderSizePixel = 0}, brandLogo)
	corner(brandLogo, 11)
	stroke(brandLogo, C.accent, 0.5, 1.5)
	local brandName = text(side, {text = CONFIG.HubName, ts = 17, font = F.bold, color = C.accent2, pos = UDim2.fromOffset(64, 14), size = UDim2.new(1, -70, 0, 22)})
	local brandChip = new("Frame", {Position = UDim2.fromOffset(64, 38), Size = UDim2.fromOffset(52, 17), BackgroundColor3 = C.accentSoft, BorderSizePixel = 0}, side)
	corner(brandChip, 8)
	text(brandChip, {text = CONFIG.Version, ts = 10, font = F.bold, color = C.accent2, align = Enum.TextXAlignment.Center})
	local brandSub = ltext(side, CONFIG.Subtitle, {ts = 10, color = C.muted, pos = UDim2.fromOffset(122, 38), size = UDim2.fromOffset(100, 17)})
	local navTop = 66

	-- only this area scrolls. Its 4px right margin holds the scroll bar so it never covers a button.
	local tabsFrame = new("ScrollingFrame", {Name = "Nav", Position = UDim2.fromOffset(8, navTop), Size = UDim2.new(1, -12, 1, -(navTop + 80)), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = C.line, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y}, side)
	new("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, tabsFrame)
	new("UIPadding", {PaddingRight = UDim.new(0, 4)}, tabsFrame)

	-- Settings lives here, outside the scroll area, pinned to the bottom of the sidebar
	local footer = new("Frame", {Name = "Footer", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -8), Size = UDim2.new(1, -16, 0, tabH), BackgroundTransparency = 1, BorderSizePixel = 0}, side)
	new("Frame", {Name = "Divider", Position = UDim2.fromOffset(4, -6), Size = UDim2.new(1, -8, 0, 1), BackgroundColor3 = C.line, BackgroundTransparency = 0.75, BorderSizePixel = 0}, footer)
	local footerSpace = tabH + 19 -- bottom margin + button + gap around the divider

	-- user card: avatar + online dot, plan badge, thin progress bar (Hub:SetBadge)
	local userCard = new("Frame", {Name = "UserCard", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -footerSpace), Size = UDim2.new(1, -16, 0, 64), BackgroundColor3 = C.card, BackgroundTransparency = 0.2, BorderSizePixel = 0}, side)
	corner(userCard, 16)
	local userStroke = stroke(userCard, C.line, 0.6, 1)
	local avatar = new("ImageLabel", {Position = UDim2.fromOffset(10, 13), Size = UDim2.fromOffset(38, 38), BackgroundColor3 = C.card2, Image = "rbxthumb://type=AvatarHeadShot&id=" .. LocalPlayer.UserId .. "&w=150&h=150", BorderSizePixel = 0}, userCard)
	corner(avatar, 19)
	local dot = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(32, 32), Size = UDim2.fromOffset(11, 11), BackgroundColor3 = Color3.fromRGB(255, 255, 255), BorderSizePixel = 0}, avatar)
	corner(dot, 6)
	stroke(dot, C.panel, 0, 2)
	local userInfo = new("Frame", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0}, userCard)
	local badge = new("Frame", {Position = UDim2.fromOffset(58, 8), Size = UDim2.fromOffset(0, 20), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = C.accentSoft, BorderSizePixel = 0}, userInfo)
	corner(badge, 10)
	stroke(badge, C.accent, 0.5, 1)
	local badgeLbl = ltext(badge, "Premium", {ts = 11, font = F.bold, color = C.accent2, align = Enum.TextXAlignment.Center, size = UDim2.fromOffset(0, 20)})
	badgeLbl.AutomaticSize = Enum.AutomaticSize.X
	new("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10)}, badgeLbl)
	text(userInfo, {text = LocalPlayer.DisplayName, ts = 12, color = C.muted, pos = UDim2.fromOffset(58, 31), size = UDim2.new(1, -90, 0, 14)})
	local barTrack = new("Frame", {Position = UDim2.fromOffset(58, 50), Size = UDim2.new(1, -90, 0, 4), BackgroundColor3 = C.card3, BorderSizePixel = 0}, userInfo)
	corner(barTrack, 2)
	local barFill = new("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0}, barTrack)
	corner(barFill, 2)
	gradient(barFill, C.accent, C.accent2, 0)
	barTrack.Visible = false -- shown once Hub:SetBadge gives it a value

	-- main area -------------------------------------------------------------------
	local main = new("Frame", {Name = "Main", Position = UDim2.fromOffset(232, 0), Size = UDim2.new(1, -232, 1, 0), BackgroundTransparency = 1}, body)
	local header = new("Frame", {Name = "Header", Size = UDim2.new(1, 0, 0, headerH), BackgroundTransparency = 1, Active = true}, main)
	local pageTitle = text(header, {text = "", ts = 21, font = F.bold, pos = UDim2.fromOffset(62, 0), size = UDim2.new(1, -400, 1, 0)})

	-- the only window control: minimize (top-right)
	local btnW = 40
	local minBtn = new("TextButton", {Name = "Minimize", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -(18 + btnW + 8), 0.5, 0), Size = UDim2.fromOffset(btnW, btnW), BackgroundColor3 = C.card2, BackgroundTransparency = 0.5, AutoButtonColor = false, Text = "", BorderSizePixel = 0}, header)
	corner(minBtn, 12)
	local minStroke = stroke(minBtn, C.line, 0.75, 1)
	local minBar = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(14, 2), BackgroundColor3 = C.text, BorderSizePixel = 0}, minBtn)
	corner(minBar, 1)
	local minImg = new("ImageLabel", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(18, 18), BackgroundTransparency = 1, ImageColor3 = C.text, Visible = false}, minBtn)
	loadIcon(CONFIG.Icons.Minimize, function(a)
		minImg.Image = a
		minImg.Visible = true
		minBar.Visible = false
	end)
	local minScale = new("UIScale", {Scale = 1}, minBtn)
	minBtn.MouseEnter:Connect(function()
		tw(minBtn, 0.12, {BackgroundTransparency = 0.1})
		tw(minStroke, 0.12, {Color = C.accent2, Transparency = 0.35})
		tw(minBar, 0.15, {Size = UDim2.fromOffset(18, 2), BackgroundColor3 = C.accent2})
	end)
	minBtn.MouseLeave:Connect(function()
		tw(minBtn, 0.12, {BackgroundTransparency = 0.5})
		tw(minStroke, 0.12, {Color = C.line, Transparency = 0.75})
		tw(minBar, 0.15, {Size = UDim2.fromOffset(14, 2), BackgroundColor3 = C.text})
	end)
	minBtn.MouseButton1Down:Connect(function() tw(minScale, 0.08, {Scale = 0.9}) end)
	minBtn.MouseButton1Up:Connect(function() tw(minScale, 0.15, {Scale = 1}, Enum.EasingStyle.Back) end)

	do -- own scope (200 locals limit)
		-- close (x): removes the whole hub; the first tap arms it (turns red), the second one confirms
		local closeBtn = new("TextButton", {Name = "Close", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -18, 0.5, 0), Size = UDim2.fromOffset(btnW, btnW), BackgroundColor3 = C.card2, BackgroundTransparency = 0.5, AutoButtonColor = false, Text = "", BorderSizePixel = 0}, header)
		corner(closeBtn, 12)
		local closeStroke = stroke(closeBtn, C.line, 0.75, 1)
		local closeBars = {}
		for _, rot in ipairs({45, -45}) do
			local bar = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(18, 2), Rotation = rot, BackgroundColor3 = C.text, BorderSizePixel = 0}, closeBtn)
			corner(bar, 1)
			closeBars[#closeBars + 1] = bar
		end
		local closeScale = new("UIScale", {Scale = 1}, closeBtn)
		local closeArmed, closeToken = false, 0
		local CLOSE_RED = Color3.fromRGB(255, 72, 72)
		local function closeLook(hot)
			tw(closeBtn, 0.12, {BackgroundColor3 = hot and CLOSE_RED or C.card2, BackgroundTransparency = hot and 0.55 or 0.5})
			tw(closeStroke, 0.12, {Color = hot and CLOSE_RED or C.line, Transparency = hot and 0.1 or 0.75})
			for _, b in ipairs(closeBars) do tw(b, 0.12, {BackgroundColor3 = hot and CLOSE_RED or C.text}) end
		end
		closeBtn.MouseEnter:Connect(function() closeLook(true) end)
		closeBtn.MouseLeave:Connect(function()
			if not closeArmed then closeLook(false) end
		end)
		closeBtn.MouseButton1Down:Connect(function() tw(closeScale, 0.08, {Scale = 0.9}) end)
		closeBtn.MouseButton1Up:Connect(function() tw(closeScale, 0.15, {Scale = 1}, Enum.EasingStyle.Back) end)
		closeBtn.MouseButton1Click:Connect(function()
			if closeArmed then
				destroyAll()
				return
			end
			closeArmed = true
			closeToken += 1
			local token = closeToken
			closeLook(true)
			notify("Tap x again to close and remove the hub")
			task.delay(2.5, function()
				if Alive and closeToken == token then
					closeArmed = false
					closeLook(false)
				end
			end)
		end)
	end

	-- search: magnifier icon, clear button, Ctrl+K hint, focus animation ---------------
	local searchRight = 18 + btnW + 8 + btnW + 12
	local searchWrap = new("Frame", {Name = "Search", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -searchRight, 0.5, 0), Size = UDim2.fromOffset(260, 40), BackgroundColor3 = C.card, BackgroundTransparency = 0.1, BorderSizePixel = 0, ClipsDescendants = true}, header)
	corner(searchWrap, 12)
	local searchStroke = stroke(searchWrap, C.line, 0.65, 1)
	local ring = new("Frame", {Position = UDim2.fromOffset(14, 13), Size = UDim2.fromOffset(12, 12), BackgroundTransparency = 1, BorderSizePixel = 0}, searchWrap)
	corner(ring, 6)
	local ringStroke = stroke(ring, C.muted, 0, 1.6)
	local handle = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(27, 26), Size = UDim2.fromOffset(6, 2), Rotation = 45, BackgroundColor3 = C.muted, BorderSizePixel = 0}, searchWrap)
	local searchBox = new("TextBox", {Position = UDim2.fromOffset(40, 0), Size = UDim2.new(1, -104, 1, 0), BackgroundTransparency = 1, Font = F.med, TextSize = 13, TextColor3 = C.text, PlaceholderColor3 = C.muted, Text = "", ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, BorderSizePixel = 0}, searchWrap)
	localize(searchBox, "PlaceholderText", "Search...")
	local searchHit = new("TextButton", {Size = UDim2.fromOffset(40, 40), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 3}, searchWrap)
	local hint = new("Frame", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(48, 20), BackgroundColor3 = C.card2, BorderSizePixel = 0}, searchWrap)
	corner(hint, 7)
	text(hint, {text = "Ctrl K", ts = 10, font = F.bold, color = C.muted, align = Enum.TextXAlignment.Center})
	local clearBtn = new("TextButton", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -9, 0.5, 0), Size = UDim2.fromOffset(24, 24), BackgroundColor3 = C.card3, BackgroundTransparency = 0.3, Text = "", AutoButtonColor = false, Visible = false, BorderSizePixel = 0, ZIndex = 3}, searchWrap)
	corner(clearBtn, 12)
	for _, r in ipairs({45, -45}) do
		new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(10, 2), Rotation = r, BackgroundColor3 = C.text, BorderSizePixel = 0}, clearBtn)
	end
	local clearScale = new("UIScale", {Scale = 1}, clearBtn)
	clearBtn.MouseEnter:Connect(function() tw(clearBtn, 0.12, {BackgroundColor3 = C.line, BackgroundTransparency = 0}) end)
	clearBtn.MouseLeave:Connect(function() tw(clearBtn, 0.12, {BackgroundColor3 = C.card3, BackgroundTransparency = 0.3}) end)

	local DISCORD_W = 108 -- icon + the word "Discord"; shrinks to the icon alone on narrow windows
	local discordBtn, discordLabel, ambient = nil, nil, {}
	do -- own scope: a Lua function may hold at most 200 local variables
		-- Discord mascot: sits left of the search button, copies the invite, dances while the window is open
		-- and disappears while the search box is open.
		local function openDiscord()
			local link = CONFIG.DiscordInvite
			if type(link) ~= "string" or link == "" then
				notify("Discord link is not set")
				return
			end
			local copied = pcall(function()
				local fn = setclipboard or toclipboard
				fn(link)
			end)
			-- also try to open the invite in the Discord desktop app (works when Discord is running)
			task.spawn(function()
				local req = (typeof(request) == "function" and request) or (typeof(http_request) == "function" and http_request) or (syn and syn.request)
				local code = string.match(link, "discord%.gg/(%w+)") or string.match(link, "discord%.com/invite/(%w+)")
				if req and code then
					pcall(function()
						req({Url = "http://127.0.0.1:6463/rpc?v=1", Method = "POST", Headers = {["Content-Type"] = "application/json", Origin = "https://discord.com"},
							Body = HttpService:JSONEncode({cmd = "INVITE_BROWSER", args = {code = code}, nonce = HttpService:GenerateGUID(false)})})
					end)
				end
			end)
			notify(copied and "Discord link copied!" or "Copy unavailable")
		end
		discordBtn = new("TextButton", {Name = "Discord", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -(searchRight + 48), 0.5, 0), Size = UDim2.fromOffset(DISCORD_W, 40), BackgroundColor3 = C.card, BackgroundTransparency = 0.1, AutoButtonColor = false, Text = "", BorderSizePixel = 0}, header)
		corner(discordBtn, 12)
		local discordStroke = stroke(discordBtn, C.line, 0.65, 1)
		local discordScale = new("UIScale", {Scale = 1}, discordBtn)
		local rig = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 21, 0.5, 0), Size = UDim2.fromOffset(28, 24), BackgroundTransparency = 1, BorderSizePixel = 0}, discordBtn)
		discordLabel = text(discordBtn, {text = "Discord", ts = 14, font = F.bold, pos = UDim2.fromOffset(40, 0), size = UDim2.new(1, -46, 1, 0)})
		local rigScale = new("UIScale", {Scale = 1}, rig) -- squash and stretch while hopping
		local rigBase = rig.Position
		local function part(x, y, w, h, color, radius, anchor, trans)
			local f = new("Frame", {AnchorPoint = anchor or Vector2.new(0, 0), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = color, BackgroundTransparency = trans or 0, BorderSizePixel = 0}, rig)
			corner(f, radius)
			return f
		end
		local earL = part(3, 1, 8, 9, C.accent2, 4) -- the two little "horns" of the Discord shape
		local earR = part(17, 1, 8, 9, C.accent2, 4)
		earL.Rotation, earR.Rotation = -18, 18
		part(0, 4, 28, 20, C.accent2, 9) -- head
		part(3, 18, 5, 3, Color3.fromRGB(150, 150, 150), 2, nil, 0.3) -- cheeks
		part(20, 18, 5, 3, Color3.fromRGB(150, 150, 150), 2, nil, 0.3)
		local eyeL = part(10, 13, 4, 7, C.bg, 2, Vector2.new(0.5, 0.5))
		local eyeR = part(18, 13, 4, 7, C.bg, 2, Vector2.new(0.5, 0.5))
		part(11, 19, 6, 2, C.bg, 1) -- smile

		-- dance: a small per-frame loop (runs only while the window is open and the button is shown), so it does not
		-- depend on tween objects staying alive: hop with squash and stretch, sway, flapping ears and a blink
		local danceT, posed, eyeH = 0, false, 7
		local function restPose()
			rig.Position, rig.Rotation, rigScale.Scale = rigBase, 0, 1
			earL.Rotation, earR.Rotation = -18, 18
			eyeL.Size, eyeR.Size = UDim2.fromOffset(4, 7), UDim2.fromOffset(4, 7)
			eyeH = 7
		end
		bind(RunService.Heartbeat, function(dt)
			if not isOpen or not discordBtn.Visible or State.reduceMotion then
				if posed then
					posed = false
					restPose()
				end
				return
			end
			posed = true
			danceT += dt
			local hop = math.abs(math.sin(danceT * 9))
			rig.Position = rigBase - UDim2.fromOffset(0, math.floor(hop * 5 + 0.5))
			rigScale.Scale = 1 + 0.1 * hop
			rig.Rotation = math.sin(danceT * 4.5) * 10
			local flap = math.sin(danceT * 14) * 20
			earL.Rotation, earR.Rotation = -18 - flap, 18 + flap
			local h = (danceT % 2.4 < 0.14) and 1 or 7 -- blink
			if h ~= eyeH then
				eyeH = h
				eyeL.Size, eyeR.Size = UDim2.fromOffset(4, h), UDim2.fromOffset(4, h)
			end
		end)

		discordBtn.MouseEnter:Connect(function()
			tw(discordStroke, 0.12, {Color = C.accent2, Transparency = 0.2})
			tw(discordScale, 0.15, {Scale = 1.08}, Enum.EasingStyle.Back)
		end)
		discordBtn.MouseLeave:Connect(function()
			tw(discordStroke, 0.12, {Color = C.line, Transparency = 0.65})
			tw(discordScale, 0.15, {Scale = 1})
		end)
		discordBtn.MouseButton1Down:Connect(function() tw(discordScale, 0.08, {Scale = 0.92}) end)
		discordBtn.MouseButton1Up:Connect(function() tw(discordScale, 0.15, {Scale = 1}, Enum.EasingStyle.Back) end)
		discordBtn.Activated:Connect(openDiscord)
	end
	local function layoutSearch()
		local w = expanded and math.clamp(mainW - searchRight - 20, 40, 260) or 40
		titleHidden = expanded and mainW < 440
		local showDiscord = (not expanded) and mainW >= 300 -- the mascot hides while searching
		local showLabel = mainW >= 500
		local dW = showLabel and DISCORD_W or 42
		discordLabel.Visible = showLabel
		discordBtn.Size = UDim2.fromOffset(dW, 40)
		discordBtn.Visible = showDiscord
		pageTitle.Visible = not titleHidden
		if headerIcon then headerIcon.root.Visible = not titleHidden end
		pageTitle.Size = UDim2.new(1, -(62 + w + searchRight + 16 + (showDiscord and (dW + 8) or 0)), 1, 0)
		tw(searchWrap, 0.25, {Size = UDim2.fromOffset(w, 40)})
		searchBox.Visible = expanded
		hint.Visible = expanded and w >= 200 and not mobile and searchBox.Text == "" and not searchBox:IsFocused()
	end
	local function updateHints()
		local has = searchBox.Text ~= ""
		if has and not clearBtn.Visible then
			clearBtn.Visible = true
			clearScale.Scale = 0.4
			tw(clearScale, 0.2, {Scale = 1}, Enum.EasingStyle.Back)
		elseif not has then
			clearBtn.Visible = false
		end
		hint.Visible = (searchWrap.Size.X.Offset >= 200) and not mobile and not has and not searchBox:IsFocused()
	end
	searchBox.Focused:Connect(function()
		tw(searchStroke, 0.18, {Color = C.accent, Transparency = 0, Thickness = 1.5})
		tw(searchWrap, 0.18, {BackgroundColor3 = C.card2})
		tw(ringStroke, 0.18, {Color = C.accent2})
		tw(handle, 0.18, {BackgroundColor3 = C.accent2})
		hint.Visible = false
	end)
	searchBox.FocusLost:Connect(function()
		tw(searchStroke, 0.18, {Color = C.line, Transparency = 0.65, Thickness = 1})
		tw(searchWrap, 0.18, {BackgroundColor3 = C.card})
		tw(ringStroke, 0.18, {Color = C.muted})
		tw(handle, 0.18, {BackgroundColor3 = C.muted})
		if searchBox.Text == "" then
			expanded = false
			layoutSearch()
		end
		updateHints()
	end)
	searchHit.MouseButton1Click:Connect(function()
		if not expanded then
			expanded = true
			layoutSearch()
		end
		searchBox:CaptureFocus()
	end)
	clearBtn.MouseButton1Click:Connect(function()
		searchBox.Text = ""
		searchBox:CaptureFocus()
	end)

	local content = new("Frame", {Name = "Content", Position = UDim2.fromOffset(18, headerH), Size = UDim2.new(1, -36, 1, -(headerH + 44)), BackgroundTransparency = 1, ClipsDescendants = true}, main)
	local noRes = ltext(content, "No results found", {ts = 15, font = F.med, color = C.muted, align = Enum.TextXAlignment.Center})
	noRes.Visible = false
	-- bottom bar (the 44 px under the content): version on the left, Hide GUI, then the TH / EN switch
	new("Frame", {Name = "BottomLine", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 18, 1, -44), Size = UDim2.new(1, -36, 0, 1), BackgroundColor3 = C.line, BackgroundTransparency = 0.8, BorderSizePixel = 0}, main)
	local bottomVer = text(main, {Name = "Version", text = CONFIG.HubName .. "  " .. CONFIG.Version, ts = 11, font = F.med, color = C.muted, pos = UDim2.new(0, 20, 1, -38), size = UDim2.fromOffset(170, 30)})
	addLanguageSwitch(main, UDim2.new(1, -18, 1, -8), 40, 30)
	local hideBtn = new("TextButton", {Name = "HideGUI", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -(18 + 84 + 10), 1, -8), Size = UDim2.fromOffset(mobile and 108 or 100, 30), BackgroundColor3 = C.card, BackgroundTransparency = 0.15, AutoButtonColor = false, Text = "", BorderSizePixel = 0, ZIndex = 20}, main)
	corner(hideBtn, 10)
	local hideStroke = stroke(hideBtn, C.line, 0.55, 1)
	local hideScale = new("UIScale", {Scale = 1}, hideBtn)
	local hideIcon = makeIcon(hideBtn, "Minimize", UDim2.new(0, 8, 0.5, -10), 20)
	hideIcon.root.ZIndex = 21
	ltext(hideBtn, "Hide GUI", {ts = 12, font = F.bold, pos = UDim2.fromOffset(34, 0), size = UDim2.new(1, -38, 1, 0)}).ZIndex = 21
	if not mobile then
		hideBtn.MouseEnter:Connect(function()
			tw(hideBtn, 0.12, {BackgroundTransparency = 0.02})
			tw(hideStroke, 0.12, {Color = C.accent2, Transparency = 0.35})
			tw(hideIcon.img, 0.12, {ImageColor3 = C.accent2})
		end)
		hideBtn.MouseLeave:Connect(function()
			tw(hideBtn, 0.12, {BackgroundTransparency = 0.15})
			tw(hideStroke, 0.12, {Color = C.line, Transparency = 0.55})
			tw(hideIcon.img, 0.12, {ImageColor3 = C.muted})
		end)
	end
	hideBtn.MouseButton1Down:Connect(function() tw(hideScale, 0.08, {Scale = 0.94}) end)
	hideBtn.MouseButton1Up:Connect(function() tw(hideScale, 0.15, {Scale = 1}, Enum.EasingStyle.Back) end)
	hideBtn.Activated:Connect(function() Hub:Close() end)

	-- logo button: always at the top right (PC and mobile), shows / hides the window, draggable
	local logoSize = mobile and 48 or 52
	local logoHome = UDim2.new(1, -(12 + logoSize / 2), 0, 12 + logoSize / 2)
	local dock = new("ImageButton", {Name = "Dock", AnchorPoint = Vector2.new(0.5, 0.5), Position = logoHome, Size = UDim2.fromOffset(logoSize, logoSize), BackgroundColor3 = C.panel, BackgroundTransparency = 0.1, Image = "", AutoButtonColor = false, Visible = false, BorderSizePixel = 0, ZIndex = 3}, Gui)
	new("ImageLabel", {Name = "LogoImg", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(CONFIG.LogoImageScale, CONFIG.LogoImageScale), BackgroundTransparency = 1, Image = CONFIG.LogoId, ScaleType = Enum.ScaleType.Fit, BorderSizePixel = 0, ZIndex = 3}, dock)
	corner(dock, 16)
	local dockStroke = stroke(dock, C.accent2, 0.3, 1.5)
	local dockShine = new("UIGradient", {Color = ColorSequence.new({ColorSequenceKeypoint.new(0, C.line), ColorSequenceKeypoint.new(0.5, C.accent2), ColorSequenceKeypoint.new(1, C.line)}), Enabled = false}, dockStroke)
	local dockScale = new("UIScale", {Scale = 1}, dock)
	dock.MouseEnter:Connect(function() tw(dockScale, 0.15, {Scale = 1.08}, Enum.EasingStyle.Back) end)
	dock.MouseLeave:Connect(function() tw(dockScale, 0.15, {Scale = 1}) end)

	-- ambient effects (engine tweens only, nothing runs per frame in Lua) -------------
	local dockFx, windowFx = {}, {}
	local function clearFx(list)
		for _, item in ipairs(list) do
			if item.tween then item.tween:Cancel() end
			if item.obj then item.obj:Destroy() end
			if item.off then item.off() end
		end
		table.clear(list)
	end
	local function loop(list, obj, info, props, extra)
		local t = TweenService:Create(obj, info, props)
		t:Play()
		extra = extra or {}
		extra.tween = t
		list[#list + 1] = extra
	end
	local function spin(list, grad, seconds)
		grad.Rotation = 0
		grad.Enabled = true
		loop(list, grad, TweenInfo.new(seconds, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1), {Rotation = 360}, {off = function() grad.Enabled = false end})
	end
	local function refreshLogoFx()
		clearFx(dockFx)
		local q = QUALITY[State.quality]
		if State.reduceMotion then return end
		if q.shimmer > 0 then spin(dockFx, dockShine, q.shimmer) end
		if q.glow then -- pulse ring around the logo
			local ringF = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0}, dock)
			corner(ringF, 18)
			local rs = stroke(ringF, C.accent2, 0.3, 2)
			local info = TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, -1)
			loop(dockFx, ringF, info, {Size = UDim2.fromScale(1.45, 1.45)}, {obj = ringF})
			loop(dockFx, rs, info, {Transparency = 1})
		end
	end
	local function setWindowFx(on)
		clearFx(windowFx)
		bodyStroke.Color = C.line
		for _, f in ipairs(ambient) do f(on and not State.reduceMotion) end
		local q = QUALITY[State.quality]
		if not on or State.reduceMotion then return end
		if q.glow then
			bodyStroke.Color = C.accent2
			spin(windowFx, bodyShine, 6)
		end
		for _ = 1, q.particles do
			local x, size = 0.04 + math.random() * 0.92, math.random(2, 4)
			local p = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 1.05), Size = UDim2.fromOffset(size, size), BackgroundColor3 = C.accent2, BackgroundTransparency = 0.6 + math.random() * 0.25, BorderSizePixel = 0, ZIndex = 0}, body)
			corner(p, 4)
			loop(windowFx, p, TweenInfo.new(6 + math.random() * 5, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1, false, math.random() * 4), {Position = UDim2.fromScale(x + (math.random() - 0.5) * 0.08, -0.05)}, {obj = p})
		end
	end

	-- layout / responsiveness ------------------------------------------------------
	local groupLabels = {}
	local function clampWindow(p)
		local vp = Gui.AbsoluteSize
		local mx, my = math.max(vp.X / 2 - 90, 0), math.max(vp.Y / 2 - 40, 0)
		return UDim2.new(0.5, math.clamp(p.X.Offset, -mx, mx), 0.5, math.clamp(p.Y.Offset, -my, my))
	end
	-- stacks nav (scrolls) > user card > Settings without overlap. On very short windows the
	-- user card is hidden so that navigation and Settings stay usable.
	local function layoutSidebar(height)
		local cardSpace = 72 -- card + gap
		local showCard = height - navTop - footerSpace - cardSpace >= tabH * 2 + 4
		userCard.Visible = showCard
		tabsFrame.Size = UDim2.new(1, -12, 1, -(navTop + footerSpace + (showCard and cardSpace or 0)))
	end

	local function layoutTab(p, compact, two)
		p.Label.Visible = not compact
		-- centred when the sidebar is collapsed
		p.IconObj.root.Position = compact and UDim2.new(0.5, -14, 0.5, -14) or UDim2.new(0, 12, 0.5, -14)
		p:SetColumns(two and 2 or 1)
	end

	local function clampLogo(p)
		local vp = Gui.AbsoluteSize
		local h = logoSize / 2 + 4
		local x = math.clamp(vp.X * p.X.Scale + p.X.Offset, h, math.max(vp.X - h, h))
		local y = math.clamp(vp.Y * p.Y.Scale + p.Y.Offset, h, math.max(vp.Y - h, h))
		return UDim2.new(1, x - vp.X, 0, y) -- stays anchored to the right edge
	end

	function Hub:Relayout()
		local vp = Gui.AbsoluteSize
		local sc = State.uiScale
		if isOpen then tw(userScale, 0.25, {Scale = sc}) else userScale.Scale = sc end
		local availW, availH = vp.X / sc - 24, vp.Y / sc - 24
		local W, H
		if State.device == "Mobile" then
			W, H = math.min(availW, 740), math.min(availH, 480)
		elseif State.presets[State.sizePreset] then
			W, H = table.unpack(State.presets[State.sizePreset])
		else
			W = math.clamp(vp.X * 0.74 / sc, 720, 1100)
			H = math.clamp(math.min(W / 1.39, vp.Y * 0.88 / sc), 460, 800) -- reference aspect ratio
		end
		W, H = math.max(260, math.min(W, availW)), math.max(240, math.min(H, availH))
		-- on short screens, leave room so the window never covers the logo button
		local reserve = logoSize + 24
		if (vp.Y - H * sc) / 2 < reserve then
			W = math.max(260, math.min(W, (vp.X - reserve * 2) / sc))
		end
		local compact = W < 560
		isCompact = compact
		local sideW = compact and 64 or ((State.device == "Mobile" or W < 820) and 196 or 232)
		win.Size = UDim2.fromOffset(W, H)
		side.Size = UDim2.new(0, sideW, 1, 0)
		main.Position = UDim2.fromOffset(sideW, 0)
		main.Size = UDim2.new(1, -sideW, 1, 0)
		brandName.Visible = not compact
		brandChip.Visible = not compact
		brandSub.Visible = not compact
		userInfo.Visible = not compact
		for _, g in ipairs(groupLabels) do g.Visible = not compact end
		brandLogo.Position = compact and UDim2.new(0.5, -19, 0, 16) or UDim2.fromOffset(16, 16)
		avatar.Position = compact and UDim2.new(0.5, -19, 0.5, -19) or UDim2.fromOffset(10, 13)
		local contentW = W - sideW - 36
		local two = contentW >= 600 -- wide window: two columns of section cards
		layoutSidebar(H)
		twoColumns = two
		if pages.Home and pages.Home.OnLayout then pages.Home.OnLayout(contentW) end
		for _, p in pairs(pages) do layoutTab(p, compact, two) end
		mainW = W - sideW
		narrow = mainW < 520
		if mainW >= 420 then -- bottom bar: shorten, then drop the version text so it never overlaps the buttons
			bottomVer.Visible, bottomVer.Text = true, CONFIG.HubName .. "  " .. CONFIG.Version
		elseif mainW >= 330 then
			bottomVer.Visible, bottomVer.Text = true, CONFIG.Version
		else
			bottomVer.Visible = false
		end
		layoutSearch()
		restPos = clampWindow(restPos)
		if isOpen then win.Position = restPos end
		dock.Position = clampLogo(dock.Position)
	end

	function Hub:ResetPosition()
		restPos = UDim2.fromScale(0.5, 0.5)
		tw(win, 0.35, {Position = restPos})
		tw(dock, 0.35, {Position = logoHome})
	end

	-- plan badge in the user card, e.g. Hub:SetBadge("5d 12h", 0.4)  (fraction 0-1 fills the bar)
	function Hub:SetBadge(str, fraction)
		if str then localize(badgeLbl, "Text", str) end
		if fraction then barTrack.Visible = true; tw(barFill, 0.4, {Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)}) end
	end

	makeDraggable(header, win, {
		start = function() return restPos end,
		clamp = clampWindow,
		moved = function(p) restPos = p end,
	})
	local logoDragged = makeDraggable(dock, dock, {clamp = clampLogo})

	-- real-time search: matches section titles and individual controls ------------------
	local function applyFilter()
		if not current then return end
		local q = string.lower(query)
		if current.Hero then current.Hero.Visible = (q == "") end
		local any = (q == "")
		for _, el in ipairs(current.Elements) do
			if q == "" then
				el.Frame.Visible = true
				el.Body.Visible = el.IsOpen()
				for _, it in ipairs(el.Items) do it.f.Visible = true end
			else
				local secHit = textMatches({el.Title}, q)
				local hit = secHit
				for _, it in ipairs(el.Items) do
					local m = secHit or textMatches(it.k, q)
					it.f.Visible = m
					hit = hit or m
				end
				el.Frame.Visible = hit
				el.Body.Visible = hit
				any = any or hit
			end
		end
		noRes.Visible = not any
	end
	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		query = searchBox.Text
		updateHints()
		applyFilter()
	end)

	-- tabs ----------------------------------------------------------------------------
	local function paintIcon(ic, on)
		tw(ic.badge, 0.18, {BackgroundColor3 = on and C.accent or C.accentSoft})
		tw(ic.letter, 0.18, {TextColor3 = on and C.bg or C.accent2})
		ic.on = on
		tw(ic.img, 0.18, {ImageColor3 = on and C.accent2 or C.muted})
	end

	local ALIASES = {Credits = "Settings"} -- Credits is now a section inside Settings
	function Hub:Select(name)
		local page = pages[name] or pages[ALIASES[name]]
		if not page then return end
		current = page
		for _, p in pairs(pages) do
			local on = (p == page)
			p.Frame.Visible = on
			tw(p.Button, 0.18, {BackgroundTransparency = on and 0.05 or 1})
			tw(p.Bar, 0.18, {BackgroundTransparency = on and 0 or 1, Size = on and UDim2.fromOffset(3, 22) or UDim2.fromOffset(3, 6)})
			tw(p.Label, 0.18, {TextColor3 = on and C.text or C.muted})
			p.Label.Font = on and F.bold or F.med
			paintIcon(p.IconObj, on)
		end
		localize(pageTitle, "Text", page.Name)
		pageTitle.TextTransparency = 1
		tw(pageTitle, 0.25, {TextTransparency = 0})
		if headerIcon then headerIcon.root.Visible = false end
		headerIcon = page.HeaderIcon
		paintIcon(headerIcon, true)
		headerIcon.root.Visible = not titleHidden
		applyFilter()
		if page.OnShow then page.OnShow() end
		page.Frame.CanvasPosition = Vector2.new(0, 0)
		local q = QUALITY[State.quality]
		page.Frame.Position = UDim2.fromOffset(0, q.rise)
		tw(page.Frame, 0.3, {Position = UDim2.fromOffset(0, 0)})
		-- staggered card fade-in (Medium and High)
		for i, el in ipairs(page.Elements) do
			local f = el.Frame
			if q.stagger > 0 and not State.reduceMotion then
				f.BackgroundTransparency = 1
				task.delay(q.stagger * i, function()
					if f.Parent then tw(f, 0.3, {BackgroundTransparency = 0.2}) end
				end)
			else
				f.BackgroundTransparency = 0.2
			end
		end
	end

	-- small muted heading between groups of tabs, e.g. Hub:AddGroup("Features")
	function Hub:AddGroup(name)
		tabCount = tabCount + 1
		local l = text(tabsFrame, {ts = 10, font = F.bold, color = C.muted, size = UDim2.new(1, 0, 0, 26)})
		localize(l, "Text", function() return string.upper(tr(name)) end)
		l.LayoutOrder = tabCount
		new("UIPadding", {PaddingLeft = UDim.new(0, 12), PaddingTop = UDim.new(0, 6)}, l)
		l.Visible = not isCompact
		groupLabels[#groupLabels + 1] = l
	end

	function Hub:AddTab(name, icon)
		local pinned = (name == "Settings") -- pinned below the scroll area
		if pinned and pages[name] then return pages[name] end
		tabCount = tabCount + 1
		local page = setmetatable({Name = name, Elements = {}, colH = {0, 0}, single = false}, Page)
		page.Frame = new("ScrollingFrame", {Name = name, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = C.accent, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y, Visible = false}, content)
		new("UIPadding", {PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 3), PaddingRight = UDim.new(0, 9)}, page.Frame)
		page.Cols = new("Frame", {Name = "Cols", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, BorderSizePixel = 0}, page.Frame)
		new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder}, page.Cols)
		local function column(n)
			local f = new("Frame", {Name = "Col" .. n, Size = UDim2.new(0.5, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, BorderSizePixel = 0, LayoutOrder = n}, page.Cols)
			new("UIListLayout", {Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder}, f)
			return f
		end
		page.Left, page.Right = column(1), column(2)

		local btn = new("TextButton", {Name = name, Size = UDim2.new(1, 0, 0, tabH), BackgroundColor3 = C.accentSoft, BackgroundTransparency = 1, AutoButtonColor = false, Text = "", BorderSizePixel = 0, LayoutOrder = tabCount}, pinned and footer or tabsFrame)
		corner(btn, 13)
		local bar = new("Frame", {AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(3, 6), BackgroundColor3 = C.accent2, BackgroundTransparency = 1, BorderSizePixel = 0}, btn)
		corner(bar, 2)
		page.IconObj = makeIcon(btn, name, UDim2.new(0, 12, 0.5, -14), 28, icon)
		paintIcon(page.IconObj, false)
		local lbl = ltext(btn, name, {ts = 13, font = F.med, color = C.muted, pos = UDim2.fromOffset(50, 0), size = UDim2.new(1, -54, 1, 0)})
		page.Button, page.Bar, page.Label = btn, bar, lbl
		page.HeaderIcon = makeIcon(header, name, UDim2.fromOffset(22, (headerH - 32) / 2), 32, icon)
		page.HeaderIcon.root.Visible = false
		btn.MouseEnter:Connect(function()
			if current ~= page and not mobile then
				tw(btn, 0.12, {BackgroundTransparency = 0.88})
				tw(lbl, 0.12, {TextColor3 = C.text})
				tw(page.IconObj.img, 0.12, {ImageColor3 = C.text})
			end
		end)
		btn.MouseLeave:Connect(function()
			if current ~= page then
				tw(btn, 0.12, {BackgroundTransparency = 1})
				tw(lbl, 0.12, {TextColor3 = C.muted})
				tw(page.IconObj.img, 0.12, {ImageColor3 = C.muted})
			end
		end)
		btn.MouseButton1Click:Connect(function()
			Hub:Select(name)
		end)
		pages[name] = page
		layoutTab(page, isCompact, twoColumns) -- also correct for tabs added after startup
		return page
	end

	-- open / minimize ---------------------------------------------------------------
	-- centre of the logo button, used as the start / end point of the window animation
	local function logoPoint()
		local p = dock.AbsolutePosition + dock.AbsoluteSize / 2 - Gui.AbsolutePosition
		return UDim2.fromOffset(p.X, p.Y)
	end

	function Hub:Open()
		if isOpen then return end
		isOpen = true
		State.uiOpen = true
		dock.Visible = true
		animToken += 1
		local q = QUALITY[State.quality]
		if not win.Visible then
			if q.from then
				win.Position = logoPoint()
				userScale.Scale = State.uiScale * q.from
			else
				win.Position = restPos + UDim2.fromOffset(0, 10)
				userScale.Scale = State.uiScale
			end
			win.Visible = true
		end
		tw(win, 0.36, {Position = restPos}, q.pop)
		tw(userScale, 0.36, {Scale = State.uiScale}, q.pop)
		-- A hidden window collapses its automatic canvas, which throws the scroll position back to the top.
		-- Put the page back where it was once the canvas has its size again.
		local want, page = Hub.SavedScroll, current
		if want and want.Y > 0 and page then
			local f = page.Frame
			task.spawn(function()
				for _ = 1, 60 do
					if not Alive or not isOpen or current ~= page then return end
					if f.AbsoluteCanvasSize.Y > want.Y then
						f.CanvasPosition = want
						task.wait(0.15) -- sections may still be settling: check once more
						if Alive and isOpen and current == page and f.CanvasPosition.Y < want.Y - 1 then f.CanvasPosition = want end
						return
					end
					task.wait()
				end
			end)
		end
		for _, s in ipairs(State.shadows) do tw(s.f, 0.36, {BackgroundTransparency = s.t}) end
		setBlur(true)
		setWindowFx(true)
	end

	function Hub:Close()
		if not isOpen then return end
		isOpen = false
		State.uiOpen = false
		animToken += 1
		local token = animToken
		local q = QUALITY[State.quality]
		local goal = q.from and logoPoint() or (restPos + UDim2.fromOffset(0, 10))
		local t = q.from and 0.28 or 0.2
		if current then Hub.SavedScroll = current.Frame.CanvasPosition end
		setWindowFx(false)
		tw(win, t, {Position = goal}, q.ease, Enum.EasingDirection.In)
		tw(userScale, t, {Scale = State.uiScale * (q.from or 1)}, q.ease, Enum.EasingDirection.In)
		for _, s in ipairs(State.shadows) do tw(s.f, t * 0.7, {BackgroundTransparency = 1}) end
		setBlur(false)
		task.delay(duration(t), function()
			if token ~= animToken or not Alive then return end
			win.Visible = false
			if q.from then -- the logo "catches" the window
				dockScale.Scale = q.glow and 1.3 or 1.15
				tw(dockScale, 0.3, {Scale = 1}, Enum.EasingStyle.Back)
			end
		end)
	end

	-- language -------------------------------------------------------------------
	function Hub:GetLanguage() return I18n.lang end
	function Hub:SetLanguage(code) return setLanguage(code) end
	function Hub:AddTranslations(code, map)
		if not TRANSLATIONS[code] then return false end
		for source, translated in pairs(map) do TRANSLATIONS[code][source] = translated end
		refreshLanguage()
		applyFilter()
		return true
	end
	function Hub:Translate(source, ...) return tr(source, ...) end
	function Hub:Notify(msg, ...) notify(msg, ...) end
	function Hub:Warn(msg, ...) toast(Color3.fromRGB(255, 72, 72), msg, ...) end -- red toast
	I18n.listeners[applyFilter] = true

	function Hub:IsOpen() return isOpen end
	function Hub:Destroy() destroyAll() end

	minBtn.MouseButton1Click:Connect(function() Hub:Close() end)

	dock.Activated:Connect(function()
		if not Hub.Ready or logoDragged() then return end -- ignore the release that ends a drag
		if isOpen then Hub:Close() else Hub:Open() end
	end)
	State.listeners[#State.listeners + 1] = function()
		refreshLogoFx()
		setWindowFx(isOpen)
	end
	bind(UIS.InputBegan, function(i, gp)
		if not Hub.Ready then return end
		-- Ctrl + K: open the window if needed and focus the search box
		if i.KeyCode == Enum.KeyCode.K and (UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.RightControl)) then
			if not isOpen then Hub:Open() end
			if not expanded then
				expanded = true
				layoutSearch()
			end
			local prev = searchBox.Text
			task.spawn(function()
				searchBox:CaptureFocus()
				RunService.RenderStepped:Wait()
				if searchBox.Text ~= prev then -- drop the "k" that the shortcut may type
					searchBox.Text = prev
					searchBox.CursorPosition = #prev + 1
				end
			end)
			return
		end
		if gp then return end
		if i.KeyCode == CONFIG.ToggleKey then
			if isOpen then Hub:Close() else Hub:Open() end
		end
	end)
	bind(Gui:GetPropertyChangedSignal("AbsoluteSize"), function() Hub:Relayout() end)

	-- ============================ ADD YOUR TABS HERE ============================
	-- Home dashboard ----------------------------------------------------------
	local setBoost -- shared by the Home quick action and the Settings toggle
	local perfToggle
	local function buildHome()
		local home = Hub:AddTab("Home")
		local startedAt = os.time()
		local fps, history = nil, {}

		-- full-width banner above the section columns
		new("UIListLayout", {Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder}, home.Frame)
		home.Cols.LayoutOrder = 2
		local hero = new("Frame", {Name = "Hero", Size = UDim2.new(1, 0, 0, 108), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.05, BorderSizePixel = 0, ClipsDescendants = true, LayoutOrder = 1}, home.Frame)
		corner(hero, 18)
		gradient(hero, C.card2, C.panel, 20)
		stroke(hero, C.line, 0.55, 1)
		-- soft violet light behind the avatar
		local heroGlow = new("Frame", {Position = UDim2.fromOffset(20, -80), Size = UDim2.fromOffset(240, 240), BackgroundColor3 = C.purple, BackgroundTransparency = 0.9, BorderSizePixel = 0}, hero)
		corner(heroGlow, 120)
		-- thin highlight along the top edge
		local topLine = new("Frame", {Position = UDim2.fromOffset(24, 0), Size = UDim2.new(1, -48, 0, 1), BackgroundColor3 = C.accent2, BorderSizePixel = 0}, hero)
		new("UIGradient", {Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.55), NumberSequenceKeypoint.new(1, 1)})}, topLine)
		home.Hero = hero
		local face = new("ImageLabel", {Position = UDim2.fromOffset(16, 24), Size = UDim2.fromOffset(60, 60), BackgroundColor3 = C.bg, Image = "rbxthumb://type=AvatarHeadShot&id=" .. LocalPlayer.UserId .. "&w=150&h=150", BorderSizePixel = 0}, hero)
		corner(face, 30)
		local faceStroke = stroke(face, C.accent2, 0.35, 1.5)
		local faceGrad = new("UIGradient", {Color = ColorSequence.new({ColorSequenceKeypoint.new(0, C.purple), ColorSequenceKeypoint.new(0.5, C.accent2), ColorSequenceKeypoint.new(1, C.purple)}), Enabled = false}, faceStroke)
		local faceTween
		ambient[#ambient + 1] = function(on) -- rotating light on the avatar ring while the window is open
			if faceTween then faceTween:Cancel() faceTween = nil end
			faceGrad.Enabled = on
			if on then
				faceGrad.Rotation = 0
				faceTween = TweenService:Create(faceGrad, TweenInfo.new(4, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1), {Rotation = 360})
				faceTween:Play()
			end
		end
		local greet = text(hero, {ts = 13, color = C.accent, pos = UDim2.fromOffset(90, 10), size = UDim2.new(1, -98, 0, 20)})
		local who = text(hero, {text = LocalPlayer.DisplayName, ts = 22, font = F.bold, color = C.accent2, pos = UDim2.fromOffset(90, 30), size = UDim2.new(1, -98, 0, 28)})
		local handleLbl = text(hero, {text = "@" .. LocalPlayer.Name, ts = 12, color = C.muted, pos = UDim2.fromOffset(90, 56), size = UDim2.new(1, -98, 0, 18)})
		-- copy-my-ID pill under the username
		local idPill = new("TextButton", {Name = "CopyID", Position = UDim2.fromOffset(90, 78), Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = C.accentSoft, BackgroundTransparency = 0.1, AutoButtonColor = false, Text = "", BorderSizePixel = 0}, hero)
		corner(idPill, 11)
		local idStroke = stroke(idPill, C.purple, 0.45, 1)
		new("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10)}, idPill)
		local idLbl = text(idPill, {ts = 11, font = F.bold, color = C.accent2, align = Enum.TextXAlignment.Center, size = UDim2.fromOffset(0, 22)})
		idLbl.AutomaticSize = Enum.AutomaticSize.X
		local idState, idRun = "Copy", 0
		local function drawPill()
			localize(idLbl, "Text", function() return "ID " .. LocalPlayer.UserId .. "  •  " .. tr(idState) end)
		end
		drawPill()
		idPill.MouseEnter:Connect(function() tw(idStroke, 0.12, {Transparency = 0.05}) end)
		idPill.MouseLeave:Connect(function() tw(idStroke, 0.12, {Transparency = 0.45}) end)
		idPill.Activated:Connect(function()
			local ok = copyValue(tostring(LocalPlayer.UserId), "ID copied!")
			idRun += 1
			local run = idRun
			idState = ok and "Copied!" or "Copy unavailable"
			drawPill()
			task.delay(1.5, function()
				if Alive and run == idRun then
					idState = "Copy"
					drawPill()
				end
			end)
		end)
		local clock = text(hero, {ts = 28, font = F.bold, align = Enum.TextXAlignment.Right, pos = UDim2.new(1, -156, 0, 22), size = UDim2.fromOffset(140, 34)})
		local today = text(hero, {ts = 12, color = C.muted, align = Enum.TextXAlignment.Right, pos = UDim2.new(1, -156, 0, 59), size = UDim2.fromOffset(140, 20)})
		local sep = new("Frame", {Position = UDim2.new(1, -170, 0, 28), Size = UDim2.fromOffset(1, 52), BackgroundColor3 = C.line, BackgroundTransparency = 0.7, BorderSizePixel = 0}, hero)
		local grids = {} -- 4 across when there is room, otherwise 2 x 2
		local function cellSize(columns, height)
			-- Roblox offsets are whole numbers: round the gap UP, or the last cell wraps to a new row
			return UDim2.new(1 / columns, -math.ceil(8 * (columns - 1) / columns) - 1, 0, height)
		end
		local function grid(parent, columns, height)
			return new("UIGridLayout", {CellSize = cellSize(columns, height), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder}, parent)
		end
		home.OnLayout = function(width)
			local wide = width >= 400
			clock.Visible, today.Visible, sep.Visible = wide, wide, wide
			local room = wide and -254 or -98
			greet.Size = UDim2.new(1, room, 0, 20)
			who.Size = UDim2.new(1, room, 0, 28)
			handleLbl.Size = UDim2.new(1, room, 0, 18)
			local columnWidth = width >= 600 and (width - 12) / 2 or width
			local columns = columnWidth >= 440 and 4 or 2
			for _, g in ipairs(grids) do
				local rows = math.ceil((g.count or 4) / columns)
				g.layout.CellSize = cellSize(columns, g.height)
				g.frame.Size = UDim2.new(1, 0, 0, rows * g.height + (rows - 1) * 8)
			end
		end

		-- live stats: four tiles and an FPS graph
		local stats = home:Section("Live Stats", true, 1)
		local tiles = stats:Frame(140, "FPS", "FPS Cap", "Players", "Session")
		grids[#grids + 1] = {frame = tiles, layout = grid(tiles, 2, 66), height = 66}
		local function tile(order, iconName, title)
			local t = new("Frame", {BackgroundColor3 = C.card2, BackgroundTransparency = 0.4, BorderSizePixel = 0, LayoutOrder = order}, tiles)
			corner(t, 13)
			stroke(t, C.line, 0.75, 1)
			makeIcon(t, iconName, UDim2.fromOffset(10, 9), 22)
			ltext(t, title, {ts = 12, color = C.muted, pos = UDim2.fromOffset(38, 9), size = UDim2.new(1, -44, 0, 22)})
			return text(t, {text = "-", ts = 20, font = F.bold, pos = UDim2.fromOffset(12, 36), size = UDim2.new(1, -18, 0, 24)})
		end
		local fpsValue = tile(1, "FPS", "FPS")
		local capValue = tile(2, "Boost", "FPS Cap")
		local playerValue = tile(3, "Players", "Players")
		local timeValue = tile(4, "Time", "Session")

		local graph = stats:Frame(104, "FPS history")
		local graphCard = new("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.card2, BackgroundTransparency = 0.4, BorderSizePixel = 0}, graph)
		corner(graphCard, 13)
		stroke(graphCard, C.line, 0.75, 1)
		ltext(graphCard, "FPS history", {ts = 12, color = C.muted, pos = UDim2.fromOffset(12, 6), size = UDim2.new(0.5, -12, 0, 20)})
		local summary = text(graphCard, {ts = 12, font = F.bold, align = Enum.TextXAlignment.Right, pos = UDim2.new(0.5, 0, 0, 6), size = UDim2.new(0.5, -12, 0, 20)})
		local plot = new("Frame", {Position = UDim2.fromOffset(12, 32), Size = UDim2.new(1, -24, 1, -42), BackgroundTransparency = 1, BorderSizePixel = 0}, graphCard)
		for _, y in ipairs({0, 0.5}) do -- two faint guide lines
			new("Frame", {Position = UDim2.fromScale(0, y), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = C.line, BackgroundTransparency = 0.85, BorderSizePixel = 0}, plot)
		end
		local SAMPLES, bars = 30, {}
		for i = 1, SAMPLES do -- older bars are fainter, the newest one is solid
			bars[i] = new("Frame", {Name = "Bar", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale((i - 1) / SAMPLES, 1), Size = UDim2.new(1 / SAMPLES, -2, 0, 3), BackgroundColor3 = C.card3, BackgroundTransparency = 0.55 - 0.55 * (i / SAMPLES), BorderSizePixel = 0}, plot)
			corner(bars[i], 2)
		end
		local function drawSummary()
			if #history == 0 then
				summary.Text = ""
				return
			end
			local total, low = 0, math.huge
			for _, v in ipairs(history) do
				total, low = total + v, math.min(low, v)
			end
			summary.Text = tr("Average %d   Lowest %d", math.floor(total / #history + 0.5), low)
		end
		local function drawGraph() -- sizes are set directly: no tweens for data that changes constantly
			local peak = 1
			for _, v in ipairs(history) do peak = math.max(peak, v) end
			for i = 1, SAMPLES do
				local v = history[#history - SAMPLES + i]
				bars[i].Size = v and UDim2.new(1 / SAMPLES, -2, math.clamp(v / peak, 0.08, 1), 0) or UDim2.new(1 / SAMPLES, -2, 0, 3)
				bars[i].BackgroundColor3 = v and (i == SAMPLES and C.accent2 or C.accent) or C.card3
			end
			drawSummary()
		end

		-- quick actions
		local quick = home:Section("Quick Actions", true, 2)
		local actions = quick:Frame(320, "FPS Boost", "Copy My ID", "Copy Username", "Copy Server ID", "Rejoin", "Server Hop", "Reset Character", "Reset Position")
		grids[#grids + 1] = {frame = actions, layout = grid(actions, 2, 74), height = 74, count = 8}
		-- Each button: hover, press scale and a status dot (flashes when used). Returns the label and a
		-- function that sets the resting dot state for commands that have an on / off state.
		local function action(order, iconName, label, fn)
			local b = new("TextButton", {Name = "Action_" .. iconName, BackgroundColor3 = C.card, BackgroundTransparency = 0.15, AutoButtonColor = false, Text = "", BorderSizePixel = 0, LayoutOrder = order}, actions)
			corner(b, 13)
			local st = stroke(b, C.line, 0.55, 1)
			local press = new("UIScale", {Scale = 1}, b)
			local dot = new("Frame", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = C.accent2, BackgroundTransparency = 0.8, BorderSizePixel = 0}, b)
			corner(dot, 3)
			local rest = 0.8
			makeIcon(b, iconName, UDim2.new(0.5, -13, 0, 10), 26)
			local l = ltext(b, label, {ts = 12, font = F.bold, wrap = true, align = Enum.TextXAlignment.Center, pos = UDim2.fromOffset(4, 40), size = UDim2.new(1, -8, 0, 28)})
			if not mobile then
				b.MouseEnter:Connect(function()
					tw(st, 0.12, {Color = C.accent2, Transparency = 0.35})
					tw(b, 0.12, {BackgroundTransparency = 0.02})
				end)
				b.MouseLeave:Connect(function()
					tw(st, 0.12, {Color = C.line, Transparency = 0.55})
					tw(b, 0.12, {BackgroundTransparency = 0.15})
				end)
			end
			local function release() tw(press, 0.18, {Scale = 1}, Enum.EasingStyle.Back) end
			b.MouseButton1Down:Connect(function() tw(press, 0.08, {Scale = 0.95}) end)
			b.MouseButton1Up:Connect(release)
			b.MouseLeave:Connect(release)
			b.Activated:Connect(function()
				fn(l)
				dot.BackgroundTransparency = 0 -- flash, then settle back to the resting state
				tw(dot, 0.7, {BackgroundTransparency = rest})
			end)
			return l, function(on)
				rest = on and 0.05 or 0.8
				tw(dot, 0.2, {BackgroundTransparency = rest})
			end
		end
		local boostLabel, boostDotSet = action(1, "Boost", State.fpsBoost and "FPS Boost: On" or "FPS Boost: Off", function() setBoost(not State.fpsBoost) end)
		boostDotSet(State.fpsBoost)
		-- brief text change on a button label, then back to its normal text
		local flashRuns = {}
		local function flashLabel(l, base, msg)
			flashRuns[l] = (flashRuns[l] or 0) + 1
			local run = flashRuns[l]
			localize(l, "Text", msg)
			task.delay(1.5, function()
				if Alive and flashRuns[l] == run then localize(l, "Text", base) end
			end)
		end
		action(2, "Copy ID", "Copy My ID", function(l)
			local ok = copyValue(tostring(LocalPlayer.UserId), "ID copied!")
			flashLabel(l, "Copy My ID", ok and "Copied!" or "Copy unavailable")
		end)
		action(3, "Copy Name", "Copy Username", function(l)
			local ok = copyValue(LocalPlayer.Name, "Username copied!")
			flashLabel(l, "Copy Username", ok and "Copied!" or "Copy unavailable")
		end)
		action(4, "Copy", "Copy Server ID", function(l)
			local ok = game.JobId ~= nil and game.JobId ~= "" and copyValue(game.JobId, "Server ID copied!")
			flashLabel(l, "Copy Server ID", ok and "Copied!" or "Copy unavailable")
		end)
		action(5, "Rejoin", "Rejoin", function(l)
			flashLabel(l, "Rejoin", "Rejoining...")
			local ok = pcall(function()
				if #Players:GetPlayers() <= 1 then
					TeleportService:Teleport(game.PlaceId, LocalPlayer)
				else
					TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
				end
			end)
			if not ok then flashLabel(l, "Rejoin", "Teleport failed") end
		end)
		action(6, "Hop", "Server Hop", function(l)
			if Hub.HopRandom then
				flashLabel(l, "Server Hop", "Searching...")
				Hub.HopRandom() -- defined together with the Server section in Settings
			end
		end)
		action(7, "Respawn", "Reset Character", function(l)
			local char = LocalPlayer.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum then hum.Health = 0 end
			flashLabel(l, "Reset Character", hum and "Done!" or "Unavailable")
		end)
		action(8, "Reset", "Reset Position", function() Hub:ResetPosition() end)

		local statusSec = home:Section("Status", true, 2)
		local statusRow = statusSec:Frame(56, "Device", "Graphics", "FPS Boost")
		grid(statusRow, 3, 56)
		local function chip(order, title, value)
			local c = new("Frame", {BackgroundColor3 = C.card2, BackgroundTransparency = 0.4, BorderSizePixel = 0, LayoutOrder = order}, statusRow)
			corner(c, 12)
			ltext(c, title, {ts = 11, color = C.muted, pos = UDim2.fromOffset(10, 6), size = UDim2.new(1, -14, 0, 18)})
			return ltext(c, value, {ts = 14, font = F.bold, pos = UDim2.fromOffset(10, 28), size = UDim2.new(1, -14, 0, 20)})
		end
		chip(1, "Device", State.device)
		local qualityChip = chip(2, "Graphics", State.quality)
		local boostChip = chip(3, "FPS Boost", State.fpsBoost and "On" or "Off")
		State.listeners[#State.listeners + 1] = function(q) localize(qualityChip, "Text", q) end

		setBoost = function(v)
			State.fpsBoost = v
			if v then startBoost(State.fpsLevel) else stopBoost() end
			if perfToggle then perfToggle:Set(v) end
			boostDotSet(v)
			localize(boostLabel, "Text", v and "FPS Boost: On" or "FPS Boost: Off")
			localize(boostChip, "Text", v and "On" or "Off")
		end

		local howto = home:Section("How to use", true, 1)
		howto:Label("Tap the logo at the top right to hide or show this window. Use the search box to find an option.")
		-- My Info: tap a row to copy its value
		local infoRows = {
			{"Username", function() return LocalPlayer.Name end},
			{"Display Name", function() return LocalPlayer.DisplayName end},
			{"User ID", function() return tostring(LocalPlayer.UserId) end},
			{"Account Age", function() return tr("%d days", LocalPlayer.AccountAge) end, function() return tostring(LocalPlayer.AccountAge) end},
			{"Place ID", function() return tostring(game.PlaceId) end},
			{"Server ID", function() local j = game.JobId; return j ~= "" and (string.sub(j, 1, 8) .. "...") or "-" end, function() return game.JobId end},
		}
		local infoSec = home:Section("My Info", true, 1)
		infoSec:Label("Tap a row to copy it.")
		local ROW, GAP = 34, 6
		local infoFrame = infoSec:Frame(#infoRows * (ROW + GAP) - GAP, "Username", "Display Name", "User ID", "Account Age", "Place ID", "Server ID")
		local infoValues = {}
		local function refreshInfo()
			for i, r in ipairs(infoRows) do infoValues[i].Text = r[2]() end
		end
		for i, r in ipairs(infoRows) do
			local b = new("TextButton", {Position = UDim2.fromOffset(0, (i - 1) * (ROW + GAP)), Size = UDim2.new(1, 0, 0, ROW), BackgroundColor3 = C.card2, BackgroundTransparency = 0.4, AutoButtonColor = false, Text = "", BorderSizePixel = 0}, infoFrame)
			corner(b, 12)
			local st = stroke(b, C.line, 0.75, 1)
			ltext(b, r[1], {ts = 12, color = C.muted, pos = UDim2.fromOffset(12, 0), size = UDim2.new(0.42, -12, 1, 0)})
			infoValues[i] = text(b, {ts = 12, font = F.bold, align = Enum.TextXAlignment.Right, pos = UDim2.new(0.42, 0, 0, 0), size = UDim2.new(0.58, -38, 1, 0)})
			makeIcon(b, "Copy", UDim2.new(1, -28, 0.5, -9), 18)
			if not mobile then
				b.MouseEnter:Connect(function() tw(st, 0.12, {Color = C.accent2, Transparency = 0.4}) end)
				b.MouseLeave:Connect(function() tw(st, 0.12, {Color = C.line, Transparency = 0.75}) end)
			end
			b.Activated:Connect(function()
				local value = (r[3] or r[2])()
				if value == "" or value == "-" then
					notify("Unavailable")
				else
					copyValue(value, "Copied!")
				end
			end)
		end
		refreshInfo()
		I18n.listeners[refreshInfo] = true
		hero.Destroying:Once(function() I18n.listeners[refreshInfo] = nil end)

		-- live text (not translation keys, so it is redrawn here and on language change)
		local DAYS = {th = {"อา.", "จ.", "อ.", "พ.", "พฤ.", "ศ.", "ส."}, en = {"Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"}}
		local MONTHS = {th = {"ม.ค.", "ก.พ.", "มี.ค.", "เม.ย.", "พ.ค.", "มิ.ย.", "ก.ค.", "ส.ค.", "ก.ย.", "ต.ค.", "พ.ย.", "ธ.ค."},
			en = {"Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"}}
		local function refresh()
			local d = Geo.now() -- time in the country you are in (falls back to the device clock)
			local h = d.hour
			greet.Text = tr((h >= 5 and h < 12) and "Good morning" or (h >= 12 and h < 17) and "Good afternoon" or (h >= 17 and h < 22) and "Good evening" or "Good night")
			clock.Text = string.format("%02d:%02d", h, d.min)
			local lang = I18n.lang
			local year = lang == "th" and d.year + 543 or d.year -- Thai calendar uses the Buddhist year
			today.Text = DAYS[lang][d.wday] .. " " .. d.day .. " " .. MONTHS[lang][d.month] .. " " .. year
			local up = os.time() - startedAt
			timeValue.Text = string.format("%02d:%02d:%02d", math.floor(up / 3600), math.floor(up / 60) % 60, up % 60)
			fpsValue.Text = fps and tostring(fps) or "-"
			local cap = State.fpsCap or (Boost.capped and CONFIG.BatteryFps) or nil
			capValue.Text = cap and tostring(cap) or "-"
			playerValue.Text = #Players:GetPlayers() .. " / " .. Players.MaxPlayers
			drawSummary()
		end
		I18n.listeners[refresh] = true
		hero.Destroying:Once(function() I18n.listeners[refresh] = nil end)
		home.OnShow = refresh
		refresh()

		local acc, n = 0, 0
		bind(RunService.Heartbeat, function(dt)
			acc = acc + dt
			n = n + 1
			if acc >= 0.5 then
				if isOpen and current == home then -- no work while Home is not visible
					fps = math.floor(n / acc + 0.5)
					history[#history + 1] = fps
					if #history > SAMPLES then table.remove(history, 1) end
					refresh()
					drawGraph()
				end
				acc, n = 0, 0
			end
		end)
	end
	buildHome()

	-- ============================ DUMP TOOLS: Player / Explorer / Script Search / Remotes / Dumper ============================
	do
	local DUMP_DIR = "NEXORA-DUMP"
	local function has(f) return typeof(f) == "function" end
	local function safeName(s) return (tostring(s):gsub('[<>:"/\\|%?%*%c]', "_")) end
	local mapCache
	local function mapName() -- the map's real title, or the place id when it cannot be read
		if mapCache then return mapCache end
		local ok, info = pcall(function() return game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId) end)
		if ok and info and info.Name then
			mapCache = safeName(info.Name)
			return mapCache
		end
		return tostring(game.PlaceId)
	end
	local function ensureDir()
		if has(isfolder) and has(makefolder) and not isfolder(DUMP_DIR) then pcall(makefolder, DUMP_DIR) end
	end
	local function writeOut(name, data) -- returns ok, path-or-error
		if not has(writefile) then return false, "this executor has no writefile" end
		ensureDir()
		name = name:gsub("^Dump_", function() return "DUMP-" .. mapName() .. "-" end)
		local path = DUMP_DIR .. "/" .. name
		local ok, err = pcall(writefile, path, data)
		return ok, ok and path or tostring(err)
	end
	local function copyText(s)
		if has(setclipboard) then pcall(setclipboard, tostring(s)); return true end
		return false
	end
	local function nameOf(i) local ok, n = pcall(function() return i.Name end) return ok and tostring(n) or "?" end
	local function kids(i) local ok, c = pcall(i.GetChildren, i) return ok and c or {} end
	local function fullName(i) local ok, n = pcall(i.GetFullName, i) return ok and n or nameOf(i) end
	-- Safety: pacing keeps big dumps from freezing the game (a long freeze is the usual reason for a disconnect),
	-- and the optional kick guard blocks Kick() calls made by the game's own scripts.
	local Safety = {antiKick = false, hooked = false, blocked = 0, budget = 0.1, decompDelay = 0, last = os.clock()}
	local function T(source, ...) return Hub:Translate(source, ...) end
	local function setSpeed(level)
		if level == "Fast" then Safety.budget, Safety.decompDelay = 0.1, 0
		elseif level == "Normal" then Safety.budget, Safety.decompDelay = 0.012, 0.02
		else Safety.budget, Safety.decompDelay = 0.004, 0.06 end
	end
	local function pace() -- call inside long loops: gives the game a frame whenever the time budget is used up
		if os.clock() - Safety.last >= Safety.budget then
			task.wait()
			Safety.last = os.clock()
		end
	end
	local function installKickHook()
		if Safety.hooked then return true end
		if not (has(hookmetamethod) and has(getnamecallmethod)) then return false, "this executor has no hookmetamethod" end
		local old
		local canCheck = has(checkcaller)
		local function onBlocked(reason)
			Safety.blocked += 1
			Hub:Warn("Kick blocked: %s", tostring(reason or "no reason given"))
		end
		local function handler(self, ...)
			local m = getnamecallmethod()
			if Safety.antiKick and m == "Kick" and self == LocalPlayer and not (canCheck and checkcaller()) then
				task.defer(onBlocked, (...))
				return
			end
			return old(self, ...)
		end
		local ok, err = pcall(function()
			old = hookmetamethod(game, "__namecall", has(newcclosure) and newcclosure(handler) or handler)
		end)
		if not ok then return false, tostring(err) end
		if has(hookfunction) then -- also catches Player.Kick(Player) style calls
			pcall(function()
				local oldKick
				local function kickHandler(self, ...)
					if Safety.antiKick and self == LocalPlayer then
						task.defer(onBlocked, (...))
						return
					end
					return oldKick(self, ...)
				end
				oldKick = hookfunction(LocalPlayer.Kick, has(newcclosure) and newcclosure(kickHandler) or kickHandler)
			end)
		end
		Safety.hooked = true
		return true
	end
	local function setAntiKick(on) -- true when the state was applied
		if on then
			local ok, err = installKickHook()
			if not ok then Hub:Warn("%s", T(err)) return false end
		end
		Safety.antiKick = on
		return true
	end
	local decompCache = {} -- filled by prefetch() while a dump runs
	local codeCache, inflight = {}, {} -- identical bytecode is decompiled only once
	-- resumes as soon as decompile returns, instead of checking once per frame
	local function rawDecompile(scr, timeout)
		local caller = coroutine.running()
		local finished, waiting, result, good = false, false, nil, false
		local function done(r, ok)
			if finished then return end
			finished, result, good = true, r, ok
			if waiting then task.spawn(caller) end
		end
		task.spawn(function()
			local ok, r = pcall(decompile, scr)
			done(ok and tostring(r) or ("-- decompile failed: " .. tostring(r)), ok)
		end)
		if not finished then
			local timer = task.delay(timeout, done, "-- decompile timed out", false)
			waiting = true
			coroutine.yield()
			pcall(task.cancel, timer)
		end
		return result, good
	end
	local function decomp(scr, timeout) -- decompiled source, or a comment line explaining why not
		if not has(decompile) then return "-- this executor has no decompile" end
		if decompCache[scr] then return decompCache[scr] end
		-- server scripts have no bytecode on the client: skip instead of waiting for a timeout
		if scr.ClassName == "Script" and scr.RunContext ~= Enum.RunContext.Client then
			return "-- server script: its code is not sent to the client"
		end
		local file -- result saved from an earlier run or another map
		if has(getscripthash) and has(isfile) and has(readfile) and has(writefile) then
			local ok, hash = pcall(getscripthash, scr)
			if ok and type(hash) == "string" and hash ~= "" then
				file = DUMP_DIR .. "/cache/" .. safeName(hash) .. ".txt"
				local found, text = pcall(function() return isfile(file) and readfile(file) or nil end)
				if found and text and text ~= "" then return text end
			end
		end
		local key
		if has(getscriptbytecode) then
			local ok, code = pcall(getscriptbytecode, scr)
			if ok and type(code) == "string" and code ~= "" then key = code end
		end
		if key then
			while inflight[key] do task.wait() end
			if codeCache[key] then return codeCache[key] end
			inflight[key] = true
		end
		local result, good = rawDecompile(scr, math.min(timeout or 6, 6))
		if good and file then
			ensureDir()
			if has(isfolder) and has(makefolder) and not isfolder(DUMP_DIR .. "/cache") then pcall(makefolder, DUMP_DIR .. "/cache") end
			pcall(writefile, file, result)
		end
		if key then
			if good then codeCache[key] = result end
			inflight[key] = nil
		end
		if Safety.decompDelay > 0 then task.wait(Safety.decompDelay) end -- breathing room between scripts
		return result
	end

	-- Lua expression that finds the instance again
	local function pathOf(inst)
		local parts, cur = {}, inst
		while cur and cur ~= game do
			table.insert(parts, 1, cur)
			cur = cur.Parent
		end
		if cur ~= game then return "nil --[[" .. nameOf(inst) .. "]]" end
		if #parts == 0 then return "game" end
		local first, s = parts[1], nil
		if pcall(game.GetService, game, first.ClassName) then
			s = string.format("game:GetService(%q)", first.ClassName)
		else
			s = string.format("game[%q]", first.Name)
		end
		for i = 2, #parts do
			local n = parts[i].Name
			if n:match("^[%a_][%w_]*$") then s ..= "." .. n else s ..= string.format("[%q]", n) end
		end
		return s
	end

	-- value -> Lua literal (nil when the type is not supported)
	local function lit(v)
		local t = typeof(v)
		if t == "string" then return string.format("%q", v)
		elseif t == "number" then
			if v ~= v then return "0/0" elseif v == math.huge then return "math.huge" elseif v == -math.huge then return "-math.huge" end
			return tostring(v)
		elseif t == "boolean" then return tostring(v)
		elseif t == "Vector3" then return string.format("Vector3.new(%s, %s, %s)", v.X, v.Y, v.Z)
		elseif t == "Vector2" then return string.format("Vector2.new(%s, %s)", v.X, v.Y)
		elseif t == "CFrame" then return "CFrame.new(" .. table.concat({v:GetComponents()}, ", ") .. ")"
		elseif t == "Color3" then return string.format("Color3.new(%s, %s, %s)", v.R, v.G, v.B)
		elseif t == "UDim2" then return string.format("UDim2.new(%s, %s, %s, %s)", v.X.Scale, v.X.Offset, v.Y.Scale, v.Y.Offset)
		elseif t == "UDim" then return string.format("UDim.new(%s, %s)", v.Scale, v.Offset)
		elseif t == "BrickColor" then return string.format("BrickColor.new(%q)", v.Name)
		elseif t == "EnumItem" then return tostring(v)
		end
		return nil
	end

	-- remote arguments -> readable Lua
	local function ser(v, d, seen)
		d = d or 0
		local t = typeof(v)
		if t == "table" then
			if d > 4 then return "{--[[depth]]}" end
			seen = seen or {}
			if seen[v] then return "{--[[cyclic]]}" end
			seen[v] = true
			local parts, n, arrayLen = {}, 0, #v
			for i = 1, arrayLen do
				parts[#parts + 1] = ser(v[i], d + 1, seen)
				if i >= 60 then parts[#parts + 1] = "--[[...]]" break end
			end
			for k, val in pairs(v) do
				if not (type(k) == "number" and k >= 1 and k <= arrayLen and k % 1 == 0) then
					n += 1
					if n > 40 then parts[#parts + 1] = "--[[...]]" break end
					local ks = (type(k) == "string" and k:match("^[%a_][%w_]*$")) and k or ("[" .. ser(k, d + 1, seen) .. "]")
					parts[#parts + 1] = ks .. " = " .. ser(val, d + 1, seen)
				end
			end
			seen[v] = nil
			return "{" .. table.concat(parts, ", ") .. "}"
		elseif t == "Instance" then return pathOf(v)
		elseif t == "nil" then return "nil"
		elseif t == "function" then return "function() end --[[function]]" end
		return lit(v) or ("nil --[[" .. t .. ": " .. tostring(v) .. "]]")
	end

	-- scrolling list of tappable rows (Explorer tree, search results, remote feed)
	local function makeList(frame)
		local sf = new("ScrollingFrame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.bg, BackgroundTransparency = 0.15, BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = C.accent, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y}, frame)
		corner(sf, 10)
		stroke(sf, C.line, 0.6, 1)
		new("UIListLayout", {SortOrder = Enum.SortOrder.LayoutOrder}, sf)
		local api = {Frame = sf, rows = {}, n = 0}
		function api.clear()
			for _, r in ipairs(api.rows) do r:Destroy() end
			table.clear(api.rows)
			api.n = 0
		end
		-- txt, onClick, indent (levels), color, newestFirst, onArrow, arrowText
		function api.add(txt, onClick, indent, color, top, onArrow, arrowText)
			api.n += 1
			local pad = 8 + (indent or 0) * 14
			local b = new("TextButton", {Size = UDim2.new(1, 0, 0, 22), BackgroundColor3 = C.accent, BackgroundTransparency = 1, AutoButtonColor = false, Text = txt, Font = F.med, TextSize = 12, TextColor3 = color or C.text, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, BorderSizePixel = 0, LayoutOrder = top and -api.n or api.n}, sf)
			new("UIPadding", {PaddingLeft = UDim.new(0, onArrow and pad + 20 or pad), PaddingRight = UDim.new(0, 6)}, b)
			b.MouseEnter:Connect(function() b.BackgroundTransparency = 0.88 end)
			b.MouseLeave:Connect(function() b.BackgroundTransparency = 1 end)
			if onClick then b.MouseButton1Click:Connect(onClick) end
			if onArrow then
				local a = new("TextButton", {Position = UDim2.fromOffset(-20, 0), Size = UDim2.fromOffset(18, 22), BackgroundTransparency = 1, AutoButtonColor = false, Text = arrowText or "+", Font = F.bold, TextSize = 13, TextColor3 = C.muted, BorderSizePixel = 0}, b)
				a.MouseButton1Click:Connect(onArrow)
			end
			api.rows[#api.rows + 1] = b
			return b
		end
		function api.trim(max)
			while #api.rows > max do
				table.remove(api.rows, 1):Destroy()
			end
		end
		return api
	end

	local function statusLine(sec) -- one-line text the code can update
		local f = sec:Frame(24)
		local l = text(f, {text = "", ts = 12, color = C.muted, size = UDim2.new(1, 0, 1, 0)})
		return function(s, ...) l.Text = T(tostring(s), ...) end -- translated, %s / %d filled from the extra arguments
	end

	local function nilInstances()
		if not has(getnilinstances) then return nil, "this executor has no getnilinstances" end
		local ok, r = pcall(getnilinstances)
		if not ok or type(r) ~= "table" then return nil, tostring(r) end
		return r
	end

	local Mouse = LocalPlayer:GetMouse()
	local function hum() local c = LocalPlayer.Character return c and c:FindFirstChildOfClass("Humanoid") end
	local function root() local c = LocalPlayer.Character return c and c:FindFirstChild("HumanoidRootPart") end

	Hub:AddGroup("Tools")

	-- Player ------------------------------------------------------------------
	do
		local tab = Hub:AddTab("Player")
		local move = tab:Section("Movement", true, 1)
		local charSec = tab:Section("Character", true, 2)

		-- Fly
		local fly = {speed = 60}
		local flyConn, bv, bg
		local function stopFly()
			if flyConn then flyConn:Disconnect() flyConn = nil end
			if bv then bv:Destroy() bv = nil end
			if bg then bg:Destroy() bg = nil end
			local h = hum()
			if h then h.PlatformStand = false end
		end
		local function startFly()
			stopFly()
			local r = root()
			if not r then return end
			bv = Instance.new("BodyVelocity")
			bv.MaxForce = Vector3.new(1e9, 1e9, 1e9)
			bv.Velocity = Vector3.zero
			bv.Parent = r
			bg = Instance.new("BodyGyro")
			bg.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
			bg.P = 9e4
			bg.CFrame = r.CFrame
			bg.Parent = r
			flyConn = RunService.RenderStepped:Connect(function()
				local rr, h, cam = root(), hum(), workspace.CurrentCamera
				if not (rr and h and cam and bv and bg) then return end
				h.PlatformStand = true
				local look, right = cam.CFrame.LookVector, cam.CFrame.RightVector
				local dir = Vector3.zero
				if UIS:IsKeyDown(Enum.KeyCode.W) then dir += look end
				if UIS:IsKeyDown(Enum.KeyCode.S) then dir -= look end
				if UIS:IsKeyDown(Enum.KeyCode.D) then dir += right end
				if UIS:IsKeyDown(Enum.KeyCode.A) then dir -= right end
				if UIS:IsKeyDown(Enum.KeyCode.E) or UIS:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.yAxis end
				if UIS:IsKeyDown(Enum.KeyCode.Q) or UIS:IsKeyDown(Enum.KeyCode.LeftControl) then dir -= Vector3.yAxis end
				if dir.Magnitude == 0 then -- touch / gamepad: the thumbstick follows the camera, so pushing forward also climbs
					local md = h.MoveDirection
					if md.Magnitude > 0 then
						local flat = Vector3.new(look.X, 0, look.Z)
						local fwd = flat.Magnitude > 0 and md:Dot(flat.Unit) or 0
						dir = md + Vector3.yAxis * (look.Y * math.max(fwd, 0))
					end
				end
				bv.Velocity = dir.Magnitude > 0 and dir.Unit * fly.speed or Vector3.zero
				bg.CFrame = cam.CFrame
			end)
		end
		local flyToggle = move:Toggle({Name = "Fly", Description = "PC: W A S D, E / Space up, Q / Ctrl down. Mobile: the stick, pushing forward climbs toward where you look.", Default = false, Callback = function(on)
			fly.on = on
			if on then startFly() else stopFly() end
		end})
		move:Slider({Name = "Fly Speed", Description = "How fast you fly. A bigger number is faster.", Min = 10, Max = 300, Step = 5, Default = fly.speed, Callback = function(v) fly.speed = v end})
		bind(LocalPlayer.CharacterAdded, function()
			if fly.on then task.wait(0.5) startFly() end
		end)

		-- Walk speed / jump power (re-applied every frame because many games reset them)
		local walk = {on = false, speed = 32}
		local jump = {on = false, power = 80}
		move:Toggle({Name = "Walk Speed", Description = "Applies the speed below.", Default = false, Callback = function(on)
			walk.on = on
			if not on then local h = hum() if h then h.WalkSpeed = 16 end end
		end})
		move:Slider({Name = "Speed", Description = "Your running speed. The normal game speed is 16.", Min = 16, Max = 500, Step = 2, Default = walk.speed, Callback = function(v) walk.speed = v end})
		move:Toggle({Name = "Jump Power", Description = "Applies the jump power below.", Default = false, Callback = function(on)
			jump.on = on
			if not on then local h = hum() if h then h.UseJumpPower = true h.JumpPower = 50 end end
		end})
		move:Slider({Name = "Jump", Description = "How high you jump. The normal game value is 50.", Min = 50, Max = 500, Step = 5, Default = jump.power, Callback = function(v) jump.power = v end})
		bind(RunService.Heartbeat, function()
			local h = hum()
			if not h then return end
			if walk.on and h.WalkSpeed ~= walk.speed then h.WalkSpeed = walk.speed end
			if jump.on then
				if not h.UseJumpPower then h.UseJumpPower = true end
				if h.JumpPower ~= jump.power then h.JumpPower = jump.power end
			end
		end)

		-- Infinite jump
		local infJump = false
		move:Toggle({Name = "Infinite Jump", Description = "Jump again in the air as many times as you like.", Default = false, Callback = function(on) infJump = on end})
		bind(UIS.JumpRequest, function()
			if infJump then
				local h = hum()
				if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
			end
		end)

		-- Noclip
		local noclip = false
		charSec:Toggle({Name = "Noclip", Description = "Walk through walls.", Default = false, Callback = function(on) noclip = on end})
		bind(RunService.Stepped, function()
			if not noclip then return end
			local c = LocalPlayer.Character
			if not c then return end
			for _, p in ipairs(c:GetDescendants()) do
				if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
			end
		end)

		-- Click teleport
		local clickTp = false
		charSec:Toggle({Name = "Click TP", Description = "PC: Ctrl + click. Mobile: tap the world.", Default = false, Callback = function(on) clickTp = on end})
		bind(UIS.InputBegan, function(input, gp)
			if not clickTp or gp then return end
			local t = input.UserInputType
			local ctrl = UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.RightControl)
			if not ((t == Enum.UserInputType.MouseButton1 and ctrl) or t == Enum.UserInputType.Touch) then return end
			local cam, r = workspace.CurrentCamera, root()
			if not (cam and r) then return end
			local ray = cam:ScreenPointToRay(input.Position.X, input.Position.Y)
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = {LocalPlayer.Character}
			local hit = workspace:Raycast(ray.Origin, ray.Direction * 3000, params)
			if hit then r.CFrame = CFrame.new(hit.Position + Vector3.new(0, 3, 0)) end
		end)

		charSec:Button({Name = "Reset Character", Description = "Respawns your character. Use it when you are stuck.", Callback = function()
			local h = hum()
			if h then h.Health = 0 end
		end})
		charSec:Label("Fullbright, Field of View, Anti AFK, Rejoin, Server Hop and Copy Join Link are already in Settings.")

		Gui.Destroying:Connect(function()
			noclip, infJump, clickTp = false, false, false
			stopFly()
		end)
	end

	-- Explorer ----------------------------------------------------------------
	do
		local tab = Hub:AddTab("Explorer")
		local treeSec = tab:Section("Object Explorer", true, 1)
		local selSec = tab:Section("Selection", true, 2)
		local hiddenSec = tab:Section("Hidden Instances", true, 2)

		local expanded, selected, filter = {}, nil, ""
		local detail
		local treeList
		local refresh

		local function describe(i)
			if not i then return T("Nothing selected. Tap a row, or use Pick Mode.") end
			local lines = {T("Name") .. ": " .. nameOf(i), T("Class") .. ": " .. i.ClassName, T("Path") .. ": " .. fullName(i), T("Children") .. ": " .. #kids(i)}
			pcall(function()
				if i:IsA("BasePart") then
					local p, s = i.Position, i.Size
					lines[#lines + 1] = string.format(T("Position") .. ": %.1f, %.1f, %.1f", p.X, p.Y, p.Z)
					lines[#lines + 1] = string.format(T("Size") .. ": %.1f, %.1f, %.1f", s.X, s.Y, s.Z)
				elseif i:IsA("Model") then
					local p = i:GetPivot().Position
					lines[#lines + 1] = string.format(T("Pivot") .. ": %.1f, %.1f, %.1f", p.X, p.Y, p.Z)
				elseif i:IsA("ValueBase") then
					lines[#lines + 1] = T("Value") .. ": " .. tostring(i.Value)
				elseif i:IsA("LuaSourceContainer") then
					lines[#lines + 1] = T("Script: tap Decompile & Copy")
				end
			end)
			return table.concat(lines, "\n")
		end

		local function select_(inst, reveal)
			selected = inst
			if detail then detail.Text = describe(inst) end
			if reveal and inst then
				local a = inst.Parent
				while a and a ~= game do expanded[a] = true a = a.Parent end
				filter = ""
				refresh()
			end
		end

		refresh = function()
			local sf = treeList.Frame
			local keep = sf.CanvasPosition
			treeList.clear()
			local count = 0
			local function rowText(i) return "[" .. i.ClassName .. "]  " .. nameOf(i) end
			local function addNode(inst, depth)
				if count >= 800 then return end
				count += 1
				local ks = kids(inst)
				local open = expanded[inst] == true
				local color = (selected == inst) and C.accent2 or nil
				treeList.add(rowText(inst), function() select_(inst) refresh() end, depth, color, false, #ks > 0 and function()
					expanded[inst] = not open
					refresh()
				end or nil, open and "-" or "+")
				if open then
					for _, c in ipairs(ks) do addNode(c, depth + 1) end
				end
			end
			if filter ~= "" then
				local q = filter:lower()
				local shown = 0
				for _, d in ipairs(game:GetDescendants()) do
					if nameOf(d):lower():find(q, 1, true) then
						shown += 1
						treeList.add(fullName(d), function() select_(d, true) end, 0, selected == d and C.accent2 or nil)
						if shown >= 300 then break end
					end
				end
			else
				for _, s in ipairs(game:GetChildren()) do addNode(s, 0) end
			end
			task.defer(function() sf.CanvasPosition = keep end)
		end

		local treeFrame = treeSec:Frame(360, "Object Explorer", "Explorer", "Tree")
		treeList = makeList(treeFrame)
		treeSec:Input({Name = "Filter", Description = "Type part of a name to list every matching object. Leave it empty to see the normal tree.", Placeholder = "Name contains... (empty = tree)", Callback = function(t)
			filter = (t or ""):gsub("^%s+", ""):gsub("%s+$", "")
			refresh()
		end})
		treeSec:Button({Name = "Refresh Tree", Description = "Reloads the list after the game changed.", Callback = function() refresh() end})
		treeSec:Button({Name = "Collapse All", Description = "Closes every folder you opened.", Callback = function() expanded = {} refresh() end})

		-- Pick mode: the next tap in the world selects the part under it
		local pickOn = false
		selSec:Toggle({Name = "Pick Mode", Description = "Tap a part in the game to find it in the tree.", Default = false, NoSave = true, Callback = function(on) pickOn = on end})
		bind(UIS.InputBegan, function(input, gp)
			if not pickOn or gp then return end
			local t = input.UserInputType
			if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then return end
			local target = Mouse.Target
			if target then select_(target, true) Hub:Notify("Selected %s", nameOf(target)) end
		end)

		local detailFrame = selSec:Frame(112, "Selection")
		detail = text(detailFrame, {text = describe(nil), ts = 12, color = C.muted, wrap = true, yalign = Enum.TextYAlignment.Top, size = UDim2.fromScale(1, 1)})
		detail.TextTruncate = Enum.TextTruncate.AtEnd

		selSec:Button({Name = "Copy Path", Description = "Copies the code that finds this object again.", Callback = function()
			if selected then copyText(pathOf(selected)) Hub:Notify("Copied") end
		end})
		selSec:Button({Name = "Copy Name", Description = "Copies only the name of the object.", Callback = function()
			if selected then copyText(nameOf(selected)) Hub:Notify("Copied") end
		end})
		selSec:Button({Name = "Teleport To", Description = "Moves you to the selected part or model.", Callback = function()
			local r = root()
			if not (selected and r) then return end
			local ok, cf = pcall(function()
				if selected:IsA("BasePart") then return selected.CFrame end
				if selected:IsA("Model") then return selected:GetPivot() end
			end)
			if ok and cf then r.CFrame = cf + Vector3.new(0, 4, 0) else Hub:Warn("Select a part or model first") end
		end})
		selSec:Button({Name = "Decompile & Copy", Description = "Turns the selected script back into readable code and copies it.", Callback = function()
			if not (selected and selected:IsA("LuaSourceContainer")) then Hub:Warn("Select a script first") return end
			local src = decomp(selected, 15)
			if copyText(src) then Hub:Notify("Source copied") else Hub:Warn("This executor has no setclipboard") end
		end})
		selSec:Button({Name = "Select Parent", Description = "Selects the folder or model that holds this object.", Callback = function()
			if selected and selected.Parent and selected.Parent ~= game then select_(selected.Parent, true) end
		end})
		selSec:Button({Name = "Select My Character", Description = "Jumps to your own character in the tree.", Callback = function()
			if LocalPlayer.Character then select_(LocalPlayer.Character, true) end
		end})
		selSec:Button({Name = "Delete Selected", Description = "Removes the object on your side only.", Callback = function()
			if selected then
				local s = selected
				select_(nil)
				pcall(s.Destroy, s)
				refresh()
			end
		end})

		-- Hidden (nil parented) instances
		local hiddenInfo = statusLine(hiddenSec)
		local nilList
		local function scanNil()
			local list, err = nilInstances()
			if not list then hiddenInfo(err) return end
			local scripts, remotes = 0, 0
			for _, i in ipairs(list) do
				if typeof(i) == "Instance" then
					if i:IsA("LuaSourceContainer") then scripts += 1 end
					if i:IsA("RemoteEvent") or i:IsA("RemoteFunction") then remotes += 1 end
				end
			end
			nilList = list
			hiddenInfo("Total %d  |  Scripts %d  |  Remotes %d", #list, scripts, remotes)
		end
		hiddenSec:Button({Name = "Scan Nil Instances", Description = "Looks for objects that exist but are hidden outside the normal tree.", Callback = scanNil})
		hiddenSec:Button({Name = "Save Nil List", Description = "Writes the list of hidden objects to a file in the NEXORA-DUMP folder.", Callback = function()
			if not nilList then scanNil() end
			if not nilList then return end
			local out = {}
			for _, i in ipairs(nilList) do
				if typeof(i) == "Instance" then out[#out + 1] = i.ClassName .. "  |  " .. nameOf(i) end
			end
			local ok, p = writeOut("Dump_Nil.txt", table.concat(out, "\n"))
			if ok then Hub:Notify("Saved: %s", p) else Hub:Warn("%s", p) end
		end})

		refresh()
	end

	-- Script Search -----------------------------------------------------------
	do
		local tab = Hub:AddTab("Script Search")
		local idxSec = tab:Section("Index", true, 1)
		local optSec = tab:Section("Options", true, 1)
		local findSec = tab:Section("Find", true, 2)

		local index = {scripts = {}, lines = 0, building = false}
		local opts = {modules = true, case = false, word = false}
		local setInfo = statusLine(idxSec)
		setInfo("Index is empty. Tap Build Index.")

		local coreGui
		pcall(function() coreGui = game:GetService("CoreGui") end)
		local function collectScripts()
			local seen, list = {}, {}
			local function add(s)
				if typeof(s) ~= "Instance" or seen[s] then return end
				seen[s] = true
				if not s:IsA("LuaSourceContainer") then return end
				if s:IsA("ModuleScript") and not opts.modules then return end
				if coreGui and s:IsDescendantOf(coreGui) then return end
				if s:IsDescendantOf(Gui) then return end
				list[#list + 1] = s
			end
			if has(getscripts) then pcall(function() for _, s in ipairs(getscripts()) do add(s) end end) end
			if has(getloadedmodules) and opts.modules then pcall(function() for _, s in ipairs(getloadedmodules()) do add(s) end end) end
			pcall(function() for _, s in ipairs(game:GetDescendants()) do add(s) end end)
			return list
		end

		local function buildIndex()
			if index.building then return end
			index.building = true
			local list = collectScripts()
			index.scripts, index.lines = {}, 0
			for i, s in ipairs(list) do
				if not Alive then break end
				pace()
				local src = decomp(s, 8)
				local lines = {}
				for line in (src .. "\n"):gmatch("(.-)\r?\n") do lines[#lines + 1] = line end
				index.scripts[#index.scripts + 1] = {inst = s, path = fullName(s), lines = lines}
				index.lines += #lines
				if i % 3 == 0 then
					setInfo("Indexing %d / %d ...", i, #list)
					task.wait()
				end
			end
			index.building = false
			setInfo("Scripts %d  |  Lines %d", #index.scripts, index.lines)
			Hub:Notify("Index ready")
		end

		idxSec:Button({Name = "Build Index", Description = "Decompiles every script and module so you can search them.", Callback = buildIndex})
		idxSec:Button({Name = "Clear Index", Description = "Forgets the index to free memory.", Callback = function()
			index.scripts, index.lines = {}, 0
			setInfo("Index is empty. Tap Build Index.")
		end})
		optSec:Toggle({Name = "Include Modules", Description = "Also search inside ModuleScripts.", Default = true, NoSave = true, Callback = function(on) opts.modules = on end})
		optSec:Toggle({Name = "Case Sensitive", Description = "On: A and a count as different letters.", Default = false, NoSave = true, Callback = function(on) opts.case = on end})
		optSec:Toggle({Name = "Whole Word", Description = "On: only match the complete word, not part of a longer word.", Default = false, NoSave = true, Callback = function(on) opts.word = on end})

		local resFrame = findSec:Frame(320, "Results")
		local results = makeList(resFrame)
		local resultInfo = statusLine(findSec)
		local picked -- last tapped result

		local function runSearch(q)
			results.clear()
			if q == "" then resultInfo("Type something to search.") return end
			if #index.scripts == 0 then resultInfo("Index is empty. Build the index first.") return end
			local needle = opts.case and q or q:lower()
			local pattern = opts.word and ("%f[%w_]" .. needle:gsub("%p", "%%%0") .. "%f[^%w_]") or nil
			local found = 0
			for _, sc in ipairs(index.scripts) do
				for ln, line in ipairs(sc.lines) do
					local hay = opts.case and line or line:lower()
					local hit = pattern and hay:find(pattern) or (not pattern and hay:find(needle, 1, true))
					if hit then
						found += 1
						local snippet = line:gsub("^%s+", "")
						results.add(string.format("%s:%d   %s", sc.path, ln, snippet), function()
							picked = sc
							copyText(string.format("%s:%d\n%s", sc.path, ln, line))
							Hub:Notify("Line copied")
						end)
						if found >= 300 then break end
					end
				end
				if found >= 300 then break end
			end
			if found >= 300 then resultInfo("300+ matches (showing the first 300)") else resultInfo("%d matches", found) end
		end
		findSec:Input({Name = "Search", Description = "Type a word, then confirm. Tap a result to copy that line.", Placeholder = "Text to find in scripts...", Callback = runSearch})
		findSec:Button({Name = "Copy Script Source", Description = "Copies the whole script of the last result you tapped.", Callback = function()
			if picked and copyText(table.concat(picked.lines, "\n")) then Hub:Notify("Source copied") else Hub:Warn("Tap a result first") end
		end})
	end

	-- Remotes -----------------------------------------------------------------
	do
		local tab = Hub:AddTab("Remotes")
		local spySec = tab:Section("Remote Spy", true, 1)
		local filterSec = tab:Section("Filters", true, 1)
		local scopeSec = tab:Section("Recording Scope", true, 1)
		local feedSec = tab:Section("Live Feed", true, 2)
		local pickSec = tab:Section("Selected Call", true, 2)

		local spy = {on = false, inbound = false, max = 150, ignore = {}, only = "", events = true, functions = true, count = 0}
		local info = statusLine(spySec)
		info("Spy is off.")
		local feed
		local selected -- {remote, args, code}

		local function capture(self, method, args, dir)
			local ok = pcall(function()
				if not (spy.on and Alive) then return end
				local isFn = self.ClassName == "RemoteFunction"
				if isFn and not spy.functions then return end
				if not isFn and not spy.events then return end
				local name = self.Name
				local low = name:lower()
				if spy.ignore[low] then return end
				if spy.only ~= "" and not low:find(spy.only, 1, true) then return end
				local parts = {}
				for i = 1, args.n do parts[i] = ser(args[i]) end
				local argText = table.concat(parts, ", ")
				local code = (method == "OnClientEvent") and string.format("-- incoming  %s.OnClientEvent\n-- args: %s", pathOf(self), argText) or string.format("%s:%s(%s)", pathOf(self), method, argText)
				spy.count += 1
				info("Captured %d", spy.count)
				local entry = {remote = self, args = args, method = method, code = code}
				local row = string.format("[%s] %s  (%s)", dir, name, #argText > 90 and argText:sub(1, 90) .. "..." or argText)
				feed.add(row, function()
					selected = entry
					copyText(code)
					Hub:Notify("Call copied")
				end, 0, dir == "In" and C.muted or nil, true)
				feed.trim(spy.max)
			end)
			return ok
		end

		-- outbound: __namecall hook (installed once, only logs while the spy is on)
		local hooked = false
		local function installHook()
			if hooked then return true end
			if not (has(hookmetamethod) and has(getnamecallmethod)) then return false, "this executor has no hookmetamethod" end
			local old
			local canCheck = has(checkcaller)
			local function handler(self, ...)
				local m = getnamecallmethod()
				if spy.on and (m == "FireServer" or m == "InvokeServer") and typeof(self) == "Instance" and not (canCheck and checkcaller()) then
					task.defer(capture, self, m, table.pack(...), "Out")
				end
				return old(self, ...)
			end
			local ok, err = pcall(function()
				old = hookmetamethod(game, "__namecall", has(newcclosure) and newcclosure(handler) or handler)
			end)
			if not ok then return false, tostring(err) end
			hooked = true
			return true
		end

		-- inbound: OnClientEvent connections
		local inConns, inSeen = {}, {}
		local function watchRemote(r)
			if inSeen[r] or not r:IsA("RemoteEvent") then return end
			inSeen[r] = true
			local ok, c = pcall(function()
				return r.OnClientEvent:Connect(function(...)
					if spy.on and spy.inbound then capture(r, "OnClientEvent", table.pack(...), "In") end
				end)
			end)
			if ok then inConns[#inConns + 1] = c end
		end
		local function setInbound(on)
			spy.inbound = on
			if on then
				for _, d in ipairs(game:GetDescendants()) do
					if d:IsA("RemoteEvent") then watchRemote(d) end
				end
				if not inConns.added then
					inConns.added = game.DescendantAdded:Connect(function(d)
						if spy.inbound and d:IsA("RemoteEvent") then watchRemote(d) end
					end)
				end
			end
		end

		spySec:Toggle({Name = "Remote Spy", Description = "Logs every FireServer / InvokeServer this game makes.", Default = false, NoSave = true, Callback = function(on)
			if on then
				local ok, err = installHook()
				if not ok then Hub:Warn("%s", T(err)) info(err) spy.on = false return end
				spy.on = true
				info("Spy is on.")
			else
				spy.on = false
				info("Spy is off. Captured %d", spy.count)
			end
		end})
		spySec:Toggle({Name = "Incoming Remotes", Description = "Also logs what the server sends to you (OnClientEvent).", Default = false, NoSave = true, Callback = setInbound})

		scopeSec:Toggle({Name = "Remote Events", Description = "Log RemoteEvents: one-way messages to the server.", Default = true, NoSave = true, Callback = function(on) spy.events = on end})
		scopeSec:Toggle({Name = "Remote Functions", Description = "Log RemoteFunctions: calls that wait for an answer.", Default = true, NoSave = true, Callback = function(on) spy.functions = on end})

		filterSec:Input({Name = "Ignore Names", Description = "Names to skip, separated by commas. Use it to hide remotes that spam the feed.", Placeholder = "name1, name2, ...", Callback = function(t)
			spy.ignore = {}
			for n in (t or ""):gmatch("[^,]+") do
				n = n:gsub("^%s+", ""):gsub("%s+$", "")
				if n ~= "" then spy.ignore[n:lower()] = true end
			end
		end})
		filterSec:Input({Name = "Only Name", Description = "Show only remotes whose name contains this text.", Placeholder = "name contains... (empty = all)", Callback = function(t)
			spy.only = ((t or ""):gsub("^%s+", ""):gsub("%s+$", "")):lower()
		end})
		filterSec:Slider({Name = "Max Logs", Description = "How many lines the feed keeps. Older lines are removed.", Min = 20, Max = 500, Step = 10, Default = spy.max, Callback = function(v) spy.max = v if feed then feed.trim(v) end end})

		local feedFrame = feedSec:Frame(320, "Live Feed")
		feed = makeList(feedFrame)
		feedSec:Button({Name = "Clear Feed", Description = "Empties the feed and the counter.", Callback = function() feed.clear() spy.count = 0 info(spy.on and "Spy is on." or "Spy is off.") end})
		feedSec:Button({Name = "Copy Feed", Description = "Copies every line of the feed.", Callback = function()
			local out = {}
			for _, r in ipairs(feed.rows) do out[#out + 1] = r.Text end
			if copyText(table.concat(out, "\n")) then Hub:Notify("Feed copied") end
		end})
		feedSec:Button({Name = "Save Feed To File", Description = "Writes the feed to a file in the NEXORA-DUMP folder.", Callback = function()
			local out = {}
			for _, r in ipairs(feed.rows) do out[#out + 1] = r.Text end
			local ok, p = writeOut("Dump_RemoteSpy.txt", table.concat(out, "\n"))
			if ok then Hub:Notify("Saved: %s", p) else Hub:Warn("%s", p) end
		end})

		pickSec:Label("Tap a row in the feed: its call code is copied and selected here.")
		pickSec:Button({Name = "Copy Call Code", Description = "Copies the code of the call you tapped in the feed.", Callback = function()
			if selected and copyText(selected.code) then Hub:Notify("Copied") else Hub:Warn("Tap a feed row first") end
		end})
		pickSec:Button({Name = "Replay Call", Description = "Sends the selected outgoing call again.", Callback = function()
			if not selected or (selected.method ~= "FireServer" and selected.method ~= "InvokeServer") then Hub:Warn("Select an outgoing call first") return end
			local r, a = selected.remote, selected.args
			task.spawn(function()
				local ok, err = pcall(function()
					if selected.method == "FireServer" then r:FireServer(table.unpack(a, 1, a.n))
					else r:InvokeServer(table.unpack(a, 1, a.n)) end
				end)
				if not ok then Hub:Warn("%s", tostring(err)) end
			end)
		end})

		Gui.Destroying:Connect(function()
			spy.on, spy.inbound = false, false
			for k, c in pairs(inConns) do pcall(function() c:Disconnect() end) end
		end)
	end

	-- Dumper ------------------------------------------------------------------
	do
		local tab = Hub:AddTab("Dumper")
		local setSec = tab:Section("Dump Settings", true, 1)
		local rootSec = tab:Section("Dump Roots", true, 1)
		local runSec = tab:Section("Dump", true, 2)
		
		local ROOTS = {"Workspace", "ReplicatedStorage", "ReplicatedFirst", "StarterGui", "StarterPack", "StarterPlayer", "Lighting", "SoundService", "Teams", "Players", "TextChatService", "Chat"}
		local ROOT_DESC = {
			Players = "All players and their characters. It is big, so keep it off unless you need it.",
		}
		local rootOn = {Workspace = true, ReplicatedStorage = true, ReplicatedFirst = true, StarterGui = true, StarterPack = true, StarterPlayer = true}
		local mode = "Decompile Scripts"

		local setStatus = statusLine(runSec)
		setStatus("Ready. Everything is saved in the NEXORA-DUMP folder of your executor workspace.")

		local protect = true
		local kickToggle
		setSec:Dropdown({Name = "Dump Speed", Description = "Safe is slower but keeps your game from freezing. A long freeze is the usual reason you get disconnected during a dump. Fast is quicker but can freeze the game.", Options = {"Safe", "Normal", "Fast"}, Default = "Fast", Callback = function(v) setSpeed(v) end})
		setSec:Toggle({Name = "Protect While Dumping", Description = "Blocks the game's own Kick while a dump is running, then puts Anti-Kick back how it was.", Default = true, NoSave = true, Callback = function(on) protect = on end})
		kickToggle = setSec:Toggle({Name = "Anti-Kick", Description = "Blocks kicks sent by the game's scripts on your side. It cannot stop the server from removing you.", Default = false, NoSave = true, Callback = function(on)
			if not setAntiKick(on) and on then kickToggle:Set(false) end
		end})
		setSec:Dropdown({Name = "Mode", Description = "Source Only: structure without script code. Decompile Scripts: structure plus decompiled sources.", Options = {"Source Only", "Decompile Scripts"}, Default = mode, Callback = function(v) mode = v end})
		rootSec:Label("Switch on the parts of the game you want.")
		for _, r in ipairs(ROOTS) do
			rootSec:Toggle({Name = r, Description = ROOT_DESC[r], Default = rootOn[r] == true, NoSave = true, Callback = function(on) rootOn[r] = on end})
		end

		-- "ReplicatedStorage.Job" style path -> instance (nil when it does not exist)
		local function resolvePath(p)
			local cur, first = game, true
			for part in p:gmatch("[^%.]+") do
				part = part:gsub("^%s+", ""):gsub("%s+$", "")
				if first then
					local ok, svc = pcall(game.GetService, game, part)
					cur = (ok and svc) or game:FindFirstChild(part)
					first = false
				else
					cur = cur and cur:FindFirstChild(part)
				end
				if not cur then return nil end
			end
			return cur ~= game and cur or nil
		end
		
		local function activeRoots()
			local picked = {}
			for _, n in ipairs(ROOTS) do
				if rootOn[n] then
					local inst
					if n:find(".", 1, true) then
						inst = resolvePath(n)
					else
						local ok, svc = pcall(game.GetService, game, n)
						inst = ok and svc or nil
					end
					if inst then picked[#picked + 1] = inst end
				end
			end
			local out = {} -- skip a folder that already sits inside another selected root
			for _, a in ipairs(picked) do
				local inside = false
				for _, b in ipairs(picked) do
					if a ~= b and a:IsDescendantOf(b) then inside = true break end
				end
				if not inside then out[#out + 1] = a end
			end
			return out
		end

		-- properties worth saving, by class
		local COMMON_GUI = {"Position", "Size", "AnchorPoint", "BackgroundColor3", "BackgroundTransparency", "BorderSizePixel", "Visible", "ZIndex", "LayoutOrder"}
		local PROPS = {
			{"BasePart", {"Anchored", "CanCollide", "CanTouch", "CanQuery", "Massless", "Transparency", "Reflectance", "Color", "Material", "Size", "CFrame"}},
			{"Part", {"Shape"}},
			{"MeshPart", {"MeshId", "TextureID"}},
			{"SpecialMesh", {"MeshId", "TextureId", "Scale", "Offset", "MeshType"}},
			{"Decal", {"Texture", "Face", "Transparency", "Color3"}},
			{"Light", {"Brightness", "Color", "Range", "Enabled"}},
			{"Sound", {"SoundId", "Volume", "Looped", "PlaybackSpeed"}},
			{"ValueBase", {"Value"}},
			{"Humanoid", {"WalkSpeed", "JumpPower", "MaxHealth", "Health", "DisplayName"}},
			{"GuiObject", COMMON_GUI},
			{"TextLabel", {"Text", "TextColor3", "TextSize", "Font"}},
			{"TextButton", {"Text", "TextColor3", "TextSize", "Font"}},
			{"TextBox", {"Text", "TextColor3", "TextSize", "Font", "PlaceholderText"}},
			{"ImageLabel", {"Image", "ImageColor3", "ImageTransparency"}},
			{"ImageButton", {"Image", "ImageColor3", "ImageTransparency"}},
			{"ScreenGui", {"ResetOnSpawn", "Enabled"}},
			{"ProximityPrompt", {"ActionText", "ObjectText", "HoldDuration", "MaxActivationDistance"}},
			{"ClickDetector", {"MaxActivationDistance"}},
			{"Attachment", {"CFrame"}},
			{"BaseScript", {"Disabled"}},
		}

		local function longBracket(s)
			local lvl = 0
			while s:find("]" .. string.rep("=", lvl) .. "]", 1, true) do lvl += 1 end
			local eq = string.rep("=", lvl)
			return "[" .. eq .. "[" .. s .. "]" .. eq .. "]"
		end

		local classProps = {} -- property list per class, worked out once
		local function propsFor(inst)
			local class = inst.ClassName
			local list = classProps[class]
			if not list then
				list = {}
				for _, entry in ipairs(PROPS) do
					if inst:IsA(entry[1]) then
						for _, prop in ipairs(entry[2]) do list[#list + 1] = prop end
					end
				end
				classProps[class] = list
			end
			return list
		end

		-- rebuilds the roots as one Lua script that recreates them under workspace.Dump
		local function dumpStructure(roots, withSource)
			local buf = {
				"-- Dump of " .. tostring(game.PlaceId) .. " (" .. tostring(game.Name) .. ")",
				"-- Recreates the selected roots as Folders under workspace.Dump. Script sources are written as Source assignments (they only apply where Source can be set).",
				"local I = {}",
				"local function mk(i, class, name, parent)",
				"\tlocal ok, o = pcall(Instance.new, class)",
				"\tif not ok then o = Instance.new('Folder'); o:SetAttribute('OriginalClass', class) end",
				"\to.Name = name; I[i] = o; o.Parent = I[parent]",
				"end",
				"local function p(i, k, v) pcall(function() I[i][k] = v end) end",
				"I[0] = Instance.new('Folder'); I[0].Name = 'Dump'; I[0].Parent = workspace",
			}
			local count = 0
			local function emit(inst, parentIdx)
				if inst == workspace.CurrentCamera then return end
				if inst:IsA("Model") and Players:GetPlayerFromCharacter(inst) then return end
				count += 1
				local idx = count
				buf[#buf + 1] = string.format("mk(%d, %q, %q, %d)", idx, inst.ClassName, inst.Name, parentIdx)
				local original = Boost.saved[inst] -- values from before anti-lag changed them
				for _, prop in ipairs(propsFor(inst)) do
					local ok, v = true, original and original[prop]
					if v == nil then ok, v = pcall(function() return inst[prop] end) end
					local l = ok and lit(v)
					if l then buf[#buf + 1] = string.format("p(%d, %q, %s)", idx, prop, l) end
				end
				if withSource and inst:IsA("LuaSourceContainer") then
					buf[#buf + 1] = string.format("p(%d, \"Source\", %s)", idx, longBracket(decomp(inst, 10)))
				end
				if count % 300 == 0 then setStatus("Reading instances: %d", count) end
				pace()
				for _, c in ipairs(kids(inst)) do emit(c, idx) end
			end
			for _, r in ipairs(roots) do
				count += 1
				local idx = count
				buf[#buf + 1] = string.format("mk(%d, \"Folder\", %q, 0)", idx, r.Name)
				for _, c in ipairs(kids(r)) do emit(c, idx) end
			end
			return table.concat(buf, "\n"), count
		end

		local function prefetch(roots) -- decompile 64 scripts at a time before the file is written
			local list = {}
			for _, r in ipairs(roots) do
				for _, d in ipairs(r:GetDescendants()) do
					if d:IsA("LuaSourceContainer") then list[#list + 1] = d end
					pace()
				end
			end
			local nextIndex, done, running = 0, 0, math.min(64, #list)
			for _ = 1, running do
				task.spawn(function()
					while Alive and nextIndex < #list do
						nextIndex += 1
						local scr = list[nextIndex]
						decompCache[scr] = decomp(scr, 10)
						done += 1
						pace()
					end
					running -= 1
				end)
			end
			while Alive and running > 0 do
				setStatus("Scripts: %d", done)
				task.wait(0.2)
			end
		end

		local busy = false
		local function job(fn)
			if busy then Hub:Warn("A dump is already running") return end
			busy = true
			local prevKick = Safety.antiKick
			if protect then setAntiKick(true) end
			Safety.last = os.clock()
			setStatus("Dumping...")
			set3D(false) -- no 3D drawing while dumping: saves battery and gives the dump the CPU
			local oldCap
			if has(setfpscap) then
				oldCap = (has(getfpscap) and getfpscap()) or State.fpsCap or (Boost.capped and CONFIG.BatteryFps) or 60
				pcall(setfpscap, 240) -- short frames while dumping, so each yield costs less
			end
			local ok, a, b = pcall(fn)
			set3D(not State.blackScreen)
			if oldCap then pcall(setfpscap, oldCap) end
			table.clear(decompCache)
			table.clear(codeCache)
			busy = false
			if protect then Safety.antiKick = prevKick end
			if ok and a then
				setStatus("Dump complete: %s", tostring(b))
				Hub:Notify("Dump complete")
			else
				local msg = T(ok and tostring(b) or tostring(a))
				setStatus("Failed: %s", msg)
				Hub:Warn("Failed: %s", msg)
			end
		end

		runSec:Button({Name = "Dump", Description = "Everything from the ticked roots, saved as one file.", Callback = function()
			job(function()
				local roots = activeRoots()
				if #roots == 0 then return false, "No dump root selected" end
				if mode == "Decompile Scripts" then prefetch(roots) end
				local data = dumpStructure(roots, mode == "Decompile Scripts")
				return writeOut("DUMP-" .. mapName() .. ".lua", data)
			end)
		end})

		-- Source tools: what is usually needed before a game script can be fixed
		local srcSec = tab:Section("Source Tools", true, 2)
		Hub:AddTranslations("th", {
			["Source Tools"] = "ดัมรวมไฟล์เดียว", ["Dump Everything"] = "ดัมทั้งเกมรวมไฟล์เดียว",
		})

		local function everyRoot()
			local out = {}
			for _, n in ipairs(ROOTS) do
				local ok, svc = pcall(game.GetService, game, n)
				if ok and svc then out[#out + 1] = svc end
			end
			return out
		end

		-- every object in the roots, plus hidden / running ones when the executor can list them
		local function collect(wanted)
			local out, seen = {}, {}
			local function add(obj)
				local ok, yes = pcall(wanted, obj)
				if ok and yes and not seen[obj] then seen[obj] = true; out[#out + 1] = obj end
			end
			for _, root in ipairs(everyRoot()) do
				for _, d in ipairs(root:GetDescendants()) do add(d); pace() end
			end
			for _, getter in ipairs({getnilinstances, getloadedmodules, getrunningscripts}) do
				if has(getter) then
					local ok, list = pcall(getter)
					if ok then for _, d in ipairs(list) do add(d); pace() end end
				end
			end
			return out
		end

		-- Hide the world on this client only and give the character a floor. Nothing is destroyed or
		-- reparented, so the dump still contains everything. Returns a function that undoes it.
		local function quietWorld()
			local hidden, conn = {}, nil
			local function hide(d)
				if d:IsA("BasePart") and not d:IsA("Terrain") then
					hidden[d] = d.LocalTransparencyModifier
					d.LocalTransparencyModifier = 1
				end
			end
			for _, d in ipairs(workspace:GetDescendants()) do hide(d); pace() end
			conn = workspace.DescendantAdded:Connect(hide)

			local floor
			local char = game:GetService("Players").LocalPlayer.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if root and hum then
				floor = Instance.new("Part")
				floor.Name = "NEXORA_Floor"
				floor.Anchored = true
				floor.Size = Vector3.new(60, 1, 60)
				floor.Color = Color3.fromRGB(40, 40, 40)
				floor.CFrame = CFrame.new(root.Position - Vector3.new(0, hum.HipHeight + root.Size.Y / 2 + 0.5, 0))
				floor.Parent = workspace
				floor.LocalTransparencyModifier = 0
			end

			return function()
				conn:Disconnect()
				for part, value in pairs(hidden) do part.LocalTransparencyModifier = value end
				if floor then floor:Destroy() end
			end
		end

		srcSec:Button({Name = "Dump Everything", Callback = function()
			job(function()
				local restore = quietWorld()
				local done, ok, result = pcall(function()
				local roots = everyRoot()
				prefetch(roots)
				local structure = dumpStructure(roots, true)

				setStatus("Reading remotes...")
				local remotes = {}
				for _, r in ipairs(collect(function(o) return o:IsA("RemoteEvent") or o:IsA("RemoteFunction") or o:IsA("UnreliableRemoteEvent") end)) do
					remotes[#remotes + 1] = "-- " .. r.ClassName .. "  " .. fullName(r)
				end
				table.sort(remotes)

				-- scripts outside the roots (hidden, unparented or only running) are not in the structure part
				local extra = {}
				for _, scr in ipairs(collect(function(o) return o:IsA("LocalScript") or o:IsA("ModuleScript") end)) do
					if not Alive then break end
					local inside = false
					for _, root in ipairs(roots) do
						if scr:IsDescendantOf(root) then inside = true break end
					end
					if not inside then
						local code = decomp(scr, 10)
						local close = "]"
						while code:find(close .. "]", 1, true) do close = close .. "=" end
						local eq = close:sub(2)
						extra[#extra + 1] = "\n-- ===== " .. scr.ClassName .. " " .. fullName(scr) .. " =====\n--[" .. eq .. "[\n" .. code .. "\n]" .. eq .. "]"
						pace()
					end
				end

				local data = "-- ===== REMOTES =====\n" .. table.concat(remotes, "\n")
					.. "\n\n-- ===== HIDDEN SCRIPTS =====" .. table.concat(extra, "\n")
					.. "\n\n-- ===== GAME =====\n" .. structure
				return writeOut("DUMP-ALL-" .. mapName() .. ".lua", data)
				end)
				restore() -- bring the world back, even after an error
				if not done then return false, tostring(ok) end
				return ok, result
			end)
		end})
	end


	-- Guide -------------------------------------------------------------------
	do
		local tab = Hub:AddTab("Guide")

		-- small hand-drawn illustrations (plain frames, no downloads)
		local function mock(sec, h, draw)
			local f = sec:Frame(h)
			local holder = new("Frame", {Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.bg, BackgroundTransparency = 0.15, BorderSizePixel = 0}, f)
			corner(holder, 12)
			stroke(holder, C.line, 0.6, 1)
			draw(holder)
		end
		local function chip(parent, pos, size, label, hot)
			local b = new("Frame", {Position = pos, Size = size, BackgroundColor3 = hot and C.accent or C.card2, BorderSizePixel = 0}, parent)
			corner(b, 8)
			stroke(b, hot and C.accent2 or C.line, hot and 0 or 0.6, hot and 1.5 or 1)
			if label then ltext(b, label, {ts = 12, font = F.bold, color = hot and C.bg or C.text, align = Enum.TextXAlignment.Center, size = UDim2.fromScale(1, 1)}) end
			return b
		end
		local function note(parent, label, pos, size)
			return ltext(parent, label, {ts = 12, color = C.muted, wrap = true, pos = pos, size = size, yalign = Enum.TextYAlignment.Top})
		end
		local function row(parent, y, indent, label, hot)
			local b = new("Frame", {Position = UDim2.new(0, 8, 0, y), Size = UDim2.new(1, -16, 0, 24), BackgroundColor3 = hot and C.accent or C.card2, BackgroundTransparency = hot and 0.1 or 0.5, BorderSizePixel = 0}, parent)
			corner(b, 6)
			text(b, {text = label, ts = 12, color = hot and C.bg or C.text, pos = UDim2.fromOffset(10 + indent * 16, 0), size = UDim2.new(1, -16 - indent * 16, 1, 0)})
		end
		local function arrow(parent, x, y)
			text(parent, {text = ">>", ts = 14, font = F.bold, color = C.muted, align = Enum.TextXAlignment.Center, pos = UDim2.new(x, 0, 0, y), size = UDim2.new(0.08, 0, 0, 40)})
		end

		local start = tab:Section("Start Here", true, 1)
		start:Label("1. Tap the logo at the top right to show or hide this window.")
		start:Label("2. Pick a tab on the left. Every option has a short explanation under its name.")
		start:Label("3. Everything you save goes to the NEXORA-DUMP folder inside your executor workspace folder.")
		start:Label("4. A feature only works if your executor supports it. If one is missing, a message tells you which.")

		local pl = tab:Section("How To: Player", true, 2)
		pl:Label("1. Turn on Fly.")
		pl:Label("2. Move with the keys below, or with the stick on a phone.")
		mock(pl, 124, function(p)
			chip(p, UDim2.fromOffset(52, 10), UDim2.fromOffset(36, 36), "W", true)
			chip(p, UDim2.fromOffset(12, 52), UDim2.fromOffset(36, 36), "A")
			chip(p, UDim2.fromOffset(52, 52), UDim2.fromOffset(36, 36), "S")
			chip(p, UDim2.fromOffset(92, 52), UDim2.fromOffset(36, 36), "D")
			chip(p, UDim2.new(0, 150, 0, 10), UDim2.new(1, -160, 0, 36), "E / Space = Up")
			chip(p, UDim2.new(0, 150, 0, 52), UDim2.new(1, -160, 0, 36), "Q / Ctrl = Down")
			note(p, "Hold a key to move. Let go to hover.", UDim2.fromOffset(12, 96), UDim2.new(1, -24, 0, 20))
		end)
		pl:Label("3. Drag Fly Speed to change how fast you go.")
		pl:Label("Walk Speed and Jump Power: turn the switch on, then drag the slider. Games may reset your speed, so it is set again every frame.")
		pl:Label("Click TP: turn it on, then Ctrl + click (PC) or tap (phone) a spot to teleport there.")
		pl:Label("Noclip lets you walk through walls. Turn it off if you fall through the floor.")

		local ex = tab:Section("How To: Explorer", true, 1)
		ex:Label("The Explorer lists every object in the game like folders.")
		mock(ex, 150, function(p)
			row(p, 8, 0, "-  [Workspace]")
			row(p, 36, 1, "+  [Model]  House")
			row(p, 64, 1, "-  [Model]  Tree")
			row(p, 92, 2, "[Part]  Trunk", true)
			note(p, "Tap + to open and - to close. Tap the name to select it.", UDim2.fromOffset(12, 122), UDim2.new(1, -24, 0, 20))
		end)
		ex:Label("Filter: type part of a name to find an object fast.")
		ex:Label("Pick Mode: turn it on, then tap a part in the game. The list jumps to it.")
		ex:Label("With something selected, use the buttons on the right to copy its path, teleport to it, or read a script.")

		local ss = tab:Section("How To: Script Search", true, 2)
		ss:Label("1. Tap Build Index. Every script is turned into readable code. This can take a while.")
		ss:Label("2. Type a word in Search and confirm.")
		ss:Label("3. Tap a result to copy that line. Copy Script Source copies the whole script.")
		ss:Label("You only need to build the index once per game.")

		local rm = tab:Section("How To: Remotes", true, 1)
		rm:Label("A remote is how the game talks to the server (buying, attacking, collecting...). Remote Spy shows those messages.")
		rm:Label("1. Turn on Remote Spy, then do the action in the game.")
		mock(rm, 140, function(p)
			row(p, 8, 0, "[Out] BuyItem  (\"Sword\", 1)", true)
			row(p, 36, 0, "[Out] Ping  ()")
			row(p, 64, 0, "[In] Update  (...)")
			note(p, "Tap a line to copy its code. Replay Call sends it again.", UDim2.fromOffset(12, 96), UDim2.new(1, -24, 0, 36))
		end)
		rm:Label("2. A new line appears in Live Feed. Tap it to copy the code.")
		rm:Label("3. Replay Call sends the same message again.")
		rm:Label("Too many lines? Put noisy names in Ignore Names, or type a name in Only Name.")

		local dm = tab:Section("How To: Dumper", true, 2)
		dm:Label("Tick the roots you want, then tap Dump. One file is saved in the NEXORA-DUMP folder.")

		local kk = tab:Section("How To: Not Getting Kicked", true, 1)
		kk:Label("A big dump can freeze the game for a few seconds. If it freezes too long, Roblox disconnects you. Some games also kick on their own.")
		mock(kk, 100, function(p)
			chip(p, UDim2.new(0.03, 0, 0, 12), UDim2.new(0.30, 0, 0, 40), "Game: Kick()")
			arrow(p, 0.33, 12)
			chip(p, UDim2.new(0.42, 0, 0, 12), UDim2.new(0.26, 0, 0, 40), "Anti-Kick", true)
			arrow(p, 0.68, 12)
			chip(p, UDim2.new(0.77, 0, 0, 12), UDim2.new(0.20, 0, 0, 40), "Blocked")
			note(p, "Anti-Kick stops kick calls made by the game's own scripts.", UDim2.fromOffset(12, 62), UDim2.new(1, -24, 0, 32))
		end)
		kk:Label("1. Keep Dump Speed on Safe. It gives the game a short break every frame.")
		kk:Label("2. Keep Protect While Dumping on. It blocks the game's own Kick while the dump runs.")
		kk:Label("3. Switch on only a few Dump Roots at a time instead of everything at once.")
		kk:Label("Anti-Kick cannot stop the server from removing you. If the server disconnects you, only a lighter dump helps.")

		local fx = tab:Section("How To: Fix Problems", true, 2)
		fx:Label("Nothing was saved: your executor has no writefile. Try another executor.")
		fx:Label("Scripts look empty: your executor has no decompile, or the script took too long.")
		fx:Label("Remote Spy will not turn on: your executor has no hookmetamethod.")
		fx:Label("A message appears in red: read it, it names the missing feature.")
	end

	-- Thai texts for the new tabs ----------------------------------------------
	Hub:AddTranslations("th", {
		["Tools"] = "เครื่องมือ",
		["Everything from the ticked roots, saved as one file."] = "ดัมพ์จากส่วนที่ติ๊ก รวมเป็นไฟล์เดียว",
		["Tick the roots you want, then tap Dump. One file is saved in the NEXORA-DUMP folder."] = "ติ๊กส่วนที่ต้องการ แล้วกดดัมพ์ จะได้ไฟล์เดียวในโฟลเดอร์ NEXORA-DUMP",
		["Nothing was dumped"] = "ไม่มีอะไรถูกดัมพ์",
		["Dump Everything Ticked"] = "ดัมพ์ทุกอันที่ติ๊ก",
		["Runs every ticked item in one go."] = "กดครั้งเดียว ทำทุกอันที่ติ๊กไว้",
		["Nothing is ticked"] = "ยังไม่ได้ติ๊กอะไร",
		["Player"] = "ผู้เล่น",
		["Explorer"] = "สำรวจแมพ",
		["Script Search"] = "ค้นหาสคริปต์",
		["Remotes"] = "ดักรีโมท",
		["Dumper"] = "ดัมพ์ไฟล์",
		["Guide"] = "วิธีใช้",
		["Movement"] = "การเคลื่อนที่",
		["Character"] = "ตัวละคร",
		["Object Explorer"] = "รายการวัตถุในเกม",
		["Selection"] = "ที่เลือกอยู่",
		["Hidden Instances"] = "วัตถุที่ซ่อนอยู่",
		["Index"] = "ดัชนีสคริปต์",
		["Options"] = "ตัวเลือก",
		["Find"] = "ค้นหา",
		["Remote Spy"] = "ดักรีโมท",
		["Filters"] = "ตัวกรอง",
		["Recording Scope"] = "ชนิดที่จะบันทึก",
		["Live Feed"] = "ข้อมูลสด",
		["Selected Call"] = "คอลที่เลือก",
		["Dump Settings"] = "ตั้งค่าการดัมพ์",
		["File names"] = "ชื่อไฟล์",
		["Dump Roots"] = "ส่วนของเกมที่จะดัมพ์",
		["Dump"] = "ดัมพ์",
		["Map"] = "แมพ",
		["Fly"] = "บิน",
		["Fly Speed"] = "ความเร็วบิน",
		["Walk Speed"] = "ปรับความเร็ววิ่ง",
		["Speed"] = "ความเร็ว",
		["Jump Power"] = "ปรับแรงกระโดด",
		["Jump"] = "แรงกระโดด",
		["Infinite Jump"] = "กระโดดกลางอากาศ",
		["Noclip"] = "เดินทะลุกำแพง",
		["Click TP"] = "คลิกแล้ววาร์ป",
		["Reset Character"] = "รีเซ็ตตัวละคร",
		["Filter"] = "กรองชื่อ",
		["Refresh Tree"] = "โหลดรายการใหม่",
		["Collapse All"] = "ปิดทุกโฟลเดอร์",
		["Pick Mode"] = "โหมดจิ้มเลือก",
		["Copy Path"] = "คัดลอกพาธ",
		["Copy Name"] = "คัดลอกชื่อ",
		["Teleport To"] = "วาร์ปไปหา",
		["Decompile & Copy"] = "ถอดโค้ดแล้วคัดลอก",
		["Select Parent"] = "เลือกตัวแม่",
		["Select My Character"] = "เลือกตัวละครของฉัน",
		["Delete Selected"] = "ลบที่เลือก",
		["Scan Nil Instances"] = "สแกนวัตถุที่ซ่อน",
		["Save Nil List"] = "บันทึกรายการที่ซ่อน",
		["Build Index"] = "สร้างดัชนี",
		["Clear Index"] = "ล้างดัชนี",
		["Include Modules"] = "รวมโมดูลด้วย",
		["Case Sensitive"] = "แยกตัวพิมพ์เล็กใหญ่",
		["Whole Word"] = "ตรงทั้งคำ",
		["Search"] = "ค้นหา",
		["Copy Script Source"] = "คัดลอกโค้ดทั้งสคริปต์",
		["Incoming Remotes"] = "ดักข้อมูลขาเข้า",
		["Remote Events"] = "Remote Events (ส่งทางเดียว)",
		["Remote Functions"] = "Remote Functions (รอคำตอบ)",
		["Ignore Names"] = "ชื่อที่ไม่ต้องการ",
		["Only Name"] = "เฉพาะชื่อนี้",
		["Max Logs"] = "จำนวนบรรทัดสูงสุด",
		["Clear Feed"] = "ล้างข้อมูล",
		["Copy Feed"] = "คัดลอกข้อมูล",
		["Save Feed To File"] = "บันทึกข้อมูลเป็นไฟล์",
		["Copy Call Code"] = "คัดลอกโค้ดคอล",
		["Replay Call"] = "ส่งซ้ำ",
		["Dump Speed"] = "ความเร็วในการดัมพ์",
		["Black Screen Saver"] = "จอดำประหยัดแบต",
		["Stops drawing the 3D world to save the most battery. The menu stays visible."] = "หยุดวาดโลก 3D เพื่อประหยัดแบตสูงสุด เมนูยังมองเห็นอยู่",
		["Protect While Dumping"] = "กันเตะระหว่างดัมพ์",
		["Anti-Kick"] = "กันเตะ",
		["Mode"] = "โหมด",
		["Dump Selected"] = "ดัมพ์ส่วนที่เลือก",
		["Dump Whole Game"] = "ดัมพ์ทั้งเกม",
		["Dump Scripts"] = "ดัมพ์สคริปต์",
		["Dump Remotes"] = "ดัมพ์รีโมท",
		["Dump Client"] = "ดัมพ์ฝั่งเรา",
		["Dump Nil"] = "ดัมพ์วัตถุที่ซ่อน",
		["Map Format"] = "รูปแบบไฟล์แมพ",
		["Dump Map"] = "ดัมพ์แมพ",
		["Main File"] = "ไฟล์หลัก",
		["Script File"] = "ไฟล์สคริปต์",
		["Client File"] = "ไฟล์ฝั่งเรา",
		["Map File"] = "ไฟล์แมพ",
		["Safe"] = "ปลอดภัย",
		["Normal"] = "ปกติ",
		["Fast"] = "เร็ว",
		["Source Only"] = "โครงสร้างอย่างเดียว",
		["Decompile Scripts"] = "ถอดโค้ดสคริปต์ด้วย",
		["Full Save"] = "เซฟทั้งเกม",
		["Tree Text"] = "ข้อความแบบต้นไม้",
		["PC: W A S D, E / Space up, Q / Ctrl down. Mobile: the stick, pushing forward climbs toward where you look."] = "คอม: W A S D เดิน, E หรือ Space ขึ้น, Q หรือ Ctrl ลง มือถือ: ใช้จอยซ้าย ดันไปข้างหน้าจะลอยขึ้นตามทิศที่กล้องมอง",
		["How fast you fly. A bigger number is faster."] = "บินเร็วแค่ไหน ตัวเลขยิ่งมากยิ่งเร็ว",
		["Applies the speed below."] = "เปิดแล้วจะใช้ความเร็วตามแถบด้านล่าง",
		["Your running speed. The normal game speed is 16."] = "ความเร็วในการวิ่ง ค่าปกติของเกมคือ 16",
		["Applies the jump power below."] = "เปิดแล้วจะใช้แรงกระโดดตามแถบด้านล่าง",
		["How high you jump. The normal game value is 50."] = "กระโดดได้สูงแค่ไหน ค่าปกติของเกมคือ 50",
		["Jump again in the air as many times as you like."] = "กดกระโดดซ้ำกลางอากาศได้ไม่จำกัด",
		["Walk through walls."] = "เดินทะลุกำแพงและสิ่งของได้",
		["PC: Ctrl + click. Mobile: tap the world."] = "คอม: กด Ctrl ค้างแล้วคลิก มือถือ: แตะที่พื้นในเกม แล้วจะวาร์ปไปจุดนั้น",
		["Respawns your character. Use it when you are stuck."] = "ทำให้ตัวละครเกิดใหม่ ใช้ตอนติดอยู่ที่ไหนสักแห่ง",
		["Type part of a name to list every matching object. Leave it empty to see the normal tree."] = "พิมพ์ส่วนหนึ่งของชื่อ เพื่อดูวัตถุที่ชื่อตรงกัน ปล่อยว่างเพื่อดูรายการปกติ",
		["Reloads the list after the game changed."] = "โหลดรายการใหม่ ใช้เมื่อในเกมมีของเปลี่ยนไป",
		["Closes every folder you opened."] = "ปิดโฟลเดอร์ทั้งหมดที่เปิดไว้",
		["Tap a part in the game to find it in the tree."] = "แตะชิ้นส่วนในเกม แล้วรายการจะพาไปหาชิ้นนั้น",
		["Copies the code that finds this object again."] = "คัดลอกโค้ดที่ใช้หาวัตถุนี้ ไปวางในสคริปต์ได้เลย",
		["Copies only the name of the object."] = "คัดลอกเฉพาะชื่อของวัตถุ",
		["Moves you to the selected part or model."] = "พาตัวเราไปยังชิ้นส่วนหรือโมเดลที่เลือก",
		["Turns the selected script back into readable code and copies it."] = "แปลงสคริปต์ที่เลือกกลับเป็นโค้ดที่อ่านได้ แล้วคัดลอกให้",
		["Selects the folder or model that holds this object."] = "เลือกโฟลเดอร์หรือโมเดลที่ครอบวัตถุนี้อยู่",
		["Jumps to your own character in the tree."] = "ข้ามไปหาตัวละครของเราในรายการ",
		["Removes the object on your side only."] = "ลบวัตถุออกเฉพาะบนจอของเรา คนอื่นยังเห็นอยู่",
		["Looks for objects that exist but are hidden outside the normal tree."] = "หาวัตถุที่มีอยู่แต่ซ่อนอยู่นอกรายการปกติ",
		["Writes the list of hidden objects to a file in the NEXORA-DUMP folder."] = "บันทึกรายการวัตถุที่ซ่อนเป็นไฟล์ในโฟลเดอร์ NEXORA-DUMP",
		["Decompiles every script and module so you can search them."] = "แปลงทุกสคริปต์และโมดูลเป็นโค้ดที่อ่านได้ เพื่อให้ค้นหาได้ (ใช้เวลาสักพัก)",
		["Forgets the index to free memory."] = "ล้างดัชนีเพื่อคืนหน่วยความจำ",
		["Also search inside ModuleScripts."] = "ค้นหาในโมดูลสคริปต์ด้วย",
		["On: A and a count as different letters."] = "เปิด: A กับ a ถือว่าเป็นคนละตัว",
		["On: only match the complete word, not part of a longer word."] = "เปิด: ต้องตรงทั้งคำ ไม่นับคำที่ยาวกว่าและมีคำนี้อยู่ข้างใน",
		["Type a word, then confirm. Tap a result to copy that line."] = "พิมพ์คำที่ต้องการแล้วกดยืนยัน แตะผลลัพธ์เพื่อคัดลอกบรรทัดนั้น",
		["Copies the whole script of the last result you tapped."] = "คัดลอกโค้ดทั้งสคริปต์ของผลลัพธ์ที่แตะล่าสุด",
		["Logs every FireServer / InvokeServer this game makes."] = "บันทึกทุกครั้งที่เกมส่งข้อมูลไปหาเซิร์ฟเวอร์ (FireServer / InvokeServer)",
		["Also logs what the server sends to you (OnClientEvent)."] = "บันทึกสิ่งที่เซิร์ฟเวอร์ส่งมาหาเราด้วย (OnClientEvent)",
		["Log RemoteEvents: one-way messages to the server."] = "บันทึก RemoteEvent คือข้อความที่ส่งไปทางเดียว",
		["Log RemoteFunctions: calls that wait for an answer."] = "บันทึก RemoteFunction คือการเรียกที่ต้องรอคำตอบกลับ",
		["Names to skip, separated by commas. Use it to hide remotes that spam the feed."] = "ชื่อที่ไม่อยากเห็น คั่นด้วยเครื่องหมายจุลภาค ใช้ซ่อนรีโมทที่ส่งรัวจนรก",
		["Show only remotes whose name contains this text."] = "แสดงเฉพาะรีโมทที่ชื่อมีข้อความนี้",
		["How many lines the feed keeps. Older lines are removed."] = "ฟีดเก็บกี่บรรทัด บรรทัดเก่าจะถูกลบ",
		["Empties the feed and the counter."] = "ล้างฟีดและตัวนับ",
		["Copies every line of the feed."] = "คัดลอกทุกบรรทัดในฟีด",
		["Writes the feed to a file in the NEXORA-DUMP folder."] = "บันทึกฟีดเป็นไฟล์ในโฟลเดอร์ NEXORA-DUMP",
		["Copies the code of the call you tapped in the feed."] = "คัดลอกโค้ดของคอลที่เราแตะในฟีด",
		["Sends the selected outgoing call again."] = "ส่งคอลขาออกที่เลือกซ้ำอีกครั้ง",
		["Safe is slower but keeps your game from freezing. A long freeze is the usual reason you get disconnected during a dump. Fast is quicker but can freeze the game."] = "ปลอดภัย: ช้าลงแต่เกมไม่ค้าง การค้างนาน ๆ คือสาเหตุหลักที่หลุดหรือโดนตัดการเชื่อมต่อตอนดัมพ์ เร็ว: ไวกว่าแต่เกมอาจค้าง",
		["Blocks the game's own Kick while a dump is running, then puts Anti-Kick back how it was."] = "บล็อกคำสั่งเตะของเกมระหว่างที่ดัมพ์อยู่ พอดัมพ์เสร็จจะคืนค่ากันเตะเหมือนเดิม",
		["Blocks kicks sent by the game's scripts on your side. It cannot stop the server from removing you."] = "บล็อกคำสั่งเตะที่สคริปต์ของเกมสั่งบนเครื่องเรา แต่กันไม่ได้ถ้าเซิร์ฟเวอร์ตัดเราเอง",
		["Source Only: structure without script code. Decompile Scripts: structure plus decompiled sources."] = "โครงสร้างอย่างเดียว: ไม่มีโค้ดสคริปต์ ถอดโค้ดสคริปต์ด้วย: มีโค้ดที่ถอดมาด้วย",
		["Name of the saved file. You do not need to type .lua or .txt."] = "ชื่อไฟล์ที่จะบันทึก ไม่ต้องพิมพ์ .lua หรือ .txt",
		["Rebuilds the roots you switched on as a Lua script."] = "สร้างส่วนที่เปิดสวิตช์ไว้กลับมาเป็นสคริปต์ Lua",
		["Ignores the roots and saves the whole game as an .rbxl file you can open in Studio. Big games take a long time and may freeze the game, so keep Dump Speed on Safe."] = "ไม่สนใจส่วนที่เลือก เซฟทั้งเกมเป็นไฟล์ .rbxl เปิดใน Studio ได้ เกมใหญ่ใช้เวลานานและอาจทำให้เกมค้าง ควรตั้งความเร็วเป็นปลอดภัย",
		["All scripts of the selected roots in one file."] = "สคริปต์ทั้งหมดของส่วนที่เลือก รวมในไฟล์เดียว",
		["Every remote of the selected roots, as a Lua table."] = "รีโมททั้งหมดของส่วนที่เลือก เป็นตาราง Lua",
		["Your character, backpack, PlayerGui and PlayerScripts."] = "ตัวละคร กระเป๋า PlayerGui และ PlayerScripts ของเรา",
		["Instances that exist without a parent."] = "วัตถุที่มีอยู่แต่ไม่มีที่อยู่ (ไม่มีตัวแม่)",
		["Tree Text is easy to read. JSON is for other programs."] = "ข้อความแบบต้นไม้อ่านง่าย ส่วน JSON เหมาะกับโปรแกรมอื่น",
		["Workspace as a tree with positions."] = "แมพ (Workspace) เป็นต้นไม้พร้อมตำแหน่ง",
		["Name contains... (empty = tree)"] = "ชื่อมีคำว่า... (ว่าง = ดูรายการปกติ)",
		["Text to find in scripts..."] = "ข้อความที่จะหาในสคริปต์...",
		["name1, name2, ..."] = "ชื่อ1, ชื่อ2, ...",
		["name contains... (empty = all)"] = "ชื่อมีคำว่า... (ว่าง = ทั้งหมด)",
		["Fullbright, Field of View, Anti AFK, Rejoin, Server Hop and Copy Join Link are already in Settings."] = "แสงสว่างเต็ม, มุมมองกล้อง, กันหลุดตอน AFK, เข้าเซิร์ฟเดิม, ย้ายเซิร์ฟ และคัดลอกลิงก์เข้าเกม มีอยู่ในหน้าตั้งค่าแล้ว",
		["Tap a row in the feed: its call code is copied and selected here."] = "แตะแถวในฟีด โค้ดของคอลนั้นจะถูกคัดลอกและมาเลือกไว้ตรงนี้",
		["Switch on the parts of the game you want. Dump Selected, Dump Scripts and Dump Remotes only read these."] = "เปิดสวิตช์ส่วนของเกมที่ต้องการ ปุ่มดัมพ์ส่วนที่เลือก ดัมพ์สคริปต์ และดัมพ์รีโมท จะอ่านเฉพาะส่วนที่เปิดไว้",
		["Kick blocked: %s"] = "บล็อกการเตะแล้ว: %s",
		["no reason given"] = "ไม่ได้ระบุเหตุผล",
		["Selected %s"] = "เลือกแล้ว: %s",
		["Copied"] = "คัดลอกแล้ว",
		["Select a part or model first"] = "เลือกชิ้นส่วนหรือโมเดลก่อน",
		["Select a script first"] = "เลือกสคริปต์ก่อน",
		["Source copied"] = "คัดลอกโค้ดแล้ว",
		["This executor has no setclipboard"] = "ตัวรันนี้ไม่มี setclipboard",
		["Saved: %s"] = "บันทึกแล้ว: %s",
		["Index ready"] = "ดัชนีพร้อมแล้ว",
		["Line copied"] = "คัดลอกบรรทัดแล้ว",
		["Tap a result first"] = "แตะผลลัพธ์ก่อน",
		["Call copied"] = "คัดลอกคอลแล้ว",
		["Feed copied"] = "คัดลอกฟีดแล้ว",
		["Tap a feed row first"] = "แตะแถวในฟีดก่อน",
		["Select an outgoing call first"] = "เลือกคอลขาออกก่อน",
		["A dump is already running"] = "กำลังดัมพ์อยู่แล้ว",
		["Dump complete"] = "ดัมพ์เสร็จแล้ว",
		["Failed: %s"] = "ไม่สำเร็จ: %s",
		["Total %d  |  Scripts %d  |  Remotes %d"] = "ทั้งหมด %d  |  สคริปต์ %d  |  รีโมท %d",
		["Index is empty. Tap Build Index."] = "ยังไม่มีดัชนี กดสร้างดัชนีก่อน",
		["Indexing %d / %d ..."] = "กำลังทำดัชนี %d / %d ...",
		["Scripts %d  |  Lines %d"] = "สคริปต์ %d  |  บรรทัด %d",
		["Type something to search."] = "พิมพ์คำที่จะค้นหา",
		["Index is empty. Build the index first."] = "ยังไม่มีดัชนี สร้างดัชนีก่อน",
		["300+ matches (showing the first 300)"] = "เจอมากกว่า 300 รายการ (แสดง 300 แรก)",
		["%d matches"] = "เจอ %d รายการ",
		["Spy is off."] = "ปิดการดักอยู่",
		["Captured %d"] = "ดักได้ %d",
		["Spy is on."] = "กำลังดักอยู่",
		["Spy is off. Captured %d"] = "ปิดการดักแล้ว ดักได้ %d",
		["Ready. Everything is saved in the NEXORA-DUMP folder of your executor workspace."] = "พร้อมแล้ว ไฟล์ทั้งหมดจะอยู่ในโฟลเดอร์ NEXORA-DUMP ของ workspace ตัวรัน",
		["Reading instances: %d"] = "กำลังอ่านวัตถุ: %d",
		["Dumping..."] = "กำลังดัมพ์...",
		["Dump complete: %s"] = "ดัมพ์เสร็จแล้ว: %s",
		["Scripts: %d"] = "สคริปต์: %d",
		["Map: %d"] = "แมพ: %d",
		["Nothing selected. Tap a row, or use Pick Mode."] = "ยังไม่ได้เลือกอะไร แตะแถวในรายการ หรือใช้โหมดจิ้มเลือก",
		["Name"] = "ชื่อ",
		["Class"] = "ชนิด",
		["Path"] = "พาธ",
		["Children"] = "ลูก",
		["Position"] = "ตำแหน่ง",
		["Size"] = "ขนาด",
		["Pivot"] = "จุดหมุน",
		["Value"] = "ค่า",
		["Script: tap Decompile & Copy"] = "สคริปต์: กดถอดโค้ดแล้วคัดลอก",
		["this executor has no writefile"] = "ตัวรันนี้ไม่มี writefile (บันทึกไฟล์ไม่ได้)",
		["this executor has no hookmetamethod"] = "ตัวรันนี้ไม่มี hookmetamethod",
		["this executor has no getnilinstances"] = "ตัวรันนี้ไม่มี getnilinstances",
		["full-game save is not supported here"] = "ตัวรันนี้เซฟทั้งเกมไม่ได้",
		["No dump root selected"] = "ยังไม่ได้เลือกส่วนที่จะดัมพ์",
		["Start Here"] = "เริ่มตรงนี้",
		["How To: Player"] = "วิธีใช้: ผู้เล่น",
		["How To: Explorer"] = "วิธีใช้: สำรวจแมพ",
		["How To: Script Search"] = "วิธีใช้: ค้นหาสคริปต์",
		["How To: Remotes"] = "วิธีใช้: ดักรีโมท",
		["How To: Dumper"] = "วิธีใช้: ดัมพ์ไฟล์",
		["How To: Not Getting Kicked"] = "วิธีใช้: ไม่ให้โดนเตะ",
		["How To: Fix Problems"] = "วิธีใช้: แก้ปัญหา",
		["1. Tap the logo at the top right to show or hide this window."] = "1. แตะโลโก้มุมขวาบนเพื่อเปิดหรือปิดหน้าต่างนี้",
		["2. Pick a tab on the left. Every option has a short explanation under its name."] = "2. เลือกแท็บทางซ้าย ทุกตัวเลือกมีคำอธิบายสั้น ๆ อยู่ใต้ชื่อ",
		["3. Everything you save goes to the NEXORA-DUMP folder inside your executor workspace folder."] = "3. ไฟล์ที่บันทึกทั้งหมดจะอยู่ในโฟลเดอร์ NEXORA-DUMP ภายในโฟลเดอร์ workspace ของตัวรัน",
		["4. A feature only works if your executor supports it. If one is missing, a message tells you which."] = "4. ฟีเจอร์จะใช้ได้ก็ต่อเมื่อตัวรันรองรับ ถ้าขาดอะไร จะมีข้อความบอกว่าขาดอะไร",
		["1. Turn on Fly."] = "1. เปิดสวิตช์บิน",
		["2. Move with the keys below, or with the stick on a phone."] = "2. เคลื่อนที่ด้วยปุ่มในภาพด้านล่าง หรือใช้จอยบนมือถือ",
		["E / Space = Up"] = "E / Space = ขึ้น",
		["Q / Ctrl = Down"] = "Q / Ctrl = ลง",
		["Hold a key to move. Let go to hover."] = "กดค้างเพื่อเคลื่อนที่ ปล่อยแล้วจะลอยนิ่ง",
		["3. Drag Fly Speed to change how fast you go."] = "3. ลากแถบความเร็วบินเพื่อปรับว่าจะบินเร็วแค่ไหน",
		["Walk Speed and Jump Power: turn the switch on, then drag the slider. Games may reset your speed, so it is set again every frame."] = "ความเร็ววิ่งและแรงกระโดด: เปิดสวิตช์ แล้วลากแถบ บางเกมรีเซ็ตค่ากลับ จึงตั้งซ้ำให้ทุกเฟรม",
		["Click TP: turn it on, then Ctrl + click (PC) or tap (phone) a spot to teleport there."] = "คลิกแล้ววาร์ป: เปิดสวิตช์ แล้วกด Ctrl + คลิก (คอม) หรือแตะ (มือถือ) ที่จุดที่อยากไป",
		["Noclip lets you walk through walls. Turn it off if you fall through the floor."] = "เดินทะลุกำแพงช่วยให้ทะลุสิ่งของได้ ถ้าตกพื้นให้ปิดสวิตช์นี้",
		["The Explorer lists every object in the game like folders."] = "สำรวจแมพจะแสดงทุกวัตถุในเกมเหมือนโฟลเดอร์",
		["Tap + to open and - to close. Tap the name to select it."] = "แตะ + เพื่อเปิด และ - เพื่อปิด แตะที่ชื่อเพื่อเลือก",
		["Filter: type part of a name to find an object fast."] = "กรองชื่อ: พิมพ์ส่วนหนึ่งของชื่อ เพื่อหาวัตถุได้เร็ว",
		["Pick Mode: turn it on, then tap a part in the game. The list jumps to it."] = "โหมดจิ้มเลือก: เปิดสวิตช์ แล้วแตะชิ้นส่วนในเกม รายการจะพาไปหาชิ้นนั้น",
		["With something selected, use the buttons on the right to copy its path, teleport to it, or read a script."] = "เมื่อเลือกอะไรไว้ ใช้ปุ่มด้านขวาเพื่อคัดลอกพาธ วาร์ปไปหา หรืออ่านสคริปต์",
		["1. Tap Build Index. Every script is turned into readable code. This can take a while."] = "1. กดสร้างดัชนี ทุกสคริปต์จะถูกแปลงเป็นโค้ดที่อ่านได้ อาจใช้เวลาสักพัก",
		["2. Type a word in Search and confirm."] = "2. พิมพ์คำในช่องค้นหาแล้วกดยืนยัน",
		["3. Tap a result to copy that line. Copy Script Source copies the whole script."] = "3. แตะผลลัพธ์เพื่อคัดลอกบรรทัดนั้น ปุ่มคัดลอกโค้ดทั้งสคริปต์จะคัดลอกทั้งไฟล์",
		["You only need to build the index once per game."] = "สร้างดัชนีแค่ครั้งเดียวต่อเกมก็พอ",
		["A remote is how the game talks to the server (buying, attacking, collecting...). Remote Spy shows those messages."] = "รีโมทคือช่องทางที่เกมใช้คุยกับเซิร์ฟเวอร์ (ซื้อของ โจมตี เก็บของ ฯลฯ) ตัวดักรีโมทจะโชว์ข้อความเหล่านั้น",
		["1. Turn on Remote Spy, then do the action in the game."] = "1. เปิดดักรีโมท แล้วลองทำสิ่งนั้นในเกม",
		["Tap a line to copy its code. Replay Call sends it again."] = "แตะบรรทัดเพื่อคัดลอกโค้ด ปุ่มส่งซ้ำจะส่งอีกครั้ง",
		["2. A new line appears in Live Feed. Tap it to copy the code."] = "2. จะมีบรรทัดใหม่โผล่ในข้อมูลสด แตะเพื่อคัดลอกโค้ด",
		["3. Replay Call sends the same message again."] = "3. ปุ่มส่งซ้ำจะส่งข้อความเดิมอีกครั้ง",
		["Too many lines? Put noisy names in Ignore Names, or type a name in Only Name."] = "บรรทัดเยอะเกินไป? ใส่ชื่อที่รัวไว้ในช่องชื่อที่ไม่ต้องการ หรือพิมพ์ชื่อในช่องเฉพาะชื่อนี้",
		["1. In Dump Roots, switch on the parts of the game you want."] = "1. ในส่วนที่จะดัมพ์ เปิดสวิตช์ส่วนของเกมที่ต้องการ",
		["2. Pick a Mode. Source Only is the fastest. Decompile Scripts also saves the code."] = "2. เลือกโหมด โครงสร้างอย่างเดียวเร็วที่สุด ถอดโค้ดสคริปต์ด้วยจะบันทึกโค้ดมาด้วย",
		["3. Tap a Dump button and watch the status line for progress."] = "3. กดปุ่มดัมพ์ แล้วดูบรรทัดสถานะเพื่อดูความคืบหน้า",
		["Dump button"] = "ปุ่มดัมพ์",
		["NEXORA-DUMP folder"] = "โฟลเดอร์ NEXORA-DUMP",
		["Your file"] = "ไฟล์ของเรา",
		["The file appears in the NEXORA-DUMP folder of your executor workspace."] = "ไฟล์จะอยู่ในโฟลเดอร์ NEXORA-DUMP ของ workspace ตัวรัน",
		["4. Dump Whole Game saves an .rbxl file you can open in Roblox Studio. It is the slowest one."] = "4. ดัมพ์ทั้งเกมจะได้ไฟล์ .rbxl เปิดใน Roblox Studio ได้ แต่ช้าที่สุด",
		["A big dump can freeze the game for a few seconds. If it freezes too long, Roblox disconnects you. Some games also kick on their own."] = "การดัมพ์ก้อนใหญ่อาจทำให้เกมค้างไปหลายวินาที ถ้าค้างนานเกิน Roblox จะตัดการเชื่อมต่อ และบางเกมก็เตะเองด้วย",
		["Game: Kick()"] = "เกม: Kick()",
		["Blocked"] = "ถูกบล็อก",
		["Anti-Kick stops kick calls made by the game's own scripts."] = "กันเตะจะหยุดคำสั่งเตะที่สคริปต์ของเกมสั่งเอง",
		["1. Keep Dump Speed on Safe. It gives the game a short break every frame."] = "1. ตั้งความเร็วในการดัมพ์เป็นปลอดภัย เกมจะได้พักสั้น ๆ ทุกเฟรม",
		["2. Keep Protect While Dumping on. It blocks the game's own Kick while the dump runs."] = "2. เปิดกันเตะระหว่างดัมพ์ไว้ มันจะบล็อกคำสั่งเตะของเกมขณะดัมพ์",
		["3. Switch on only a few Dump Roots at a time instead of everything at once."] = "3. เปิดส่วนที่จะดัมพ์ทีละไม่กี่ส่วน อย่าเปิดทั้งหมดพร้อมกัน",
		["Anti-Kick cannot stop the server from removing you. If the server disconnects you, only a lighter dump helps."] = "กันเตะหยุดเซิร์ฟเวอร์ตัดเราไม่ได้ ถ้าเซิร์ฟเวอร์ตัดการเชื่อมต่อ ต้องดัมพ์ให้เบาลงเท่านั้นถึงจะช่วย",
		["Nothing was saved: your executor has no writefile. Try another executor."] = "ไม่มีไฟล์ถูกบันทึก: ตัวรันไม่มี writefile ลองเปลี่ยนตัวรัน",
		["Scripts look empty: your executor has no decompile, or the script took too long."] = "สคริปต์ว่างเปล่า: ตัวรันไม่มี decompile หรือสคริปต์ใช้เวลานานเกินไป",
		["Remote Spy will not turn on: your executor has no hookmetamethod."] = "ดักรีโมทเปิดไม่ได้: ตัวรันไม่มี hookmetamethod",
		["A message appears in red: read it, it names the missing feature."] = "มีข้อความสีแดงขึ้น: อ่านดู มันจะบอกว่าขาดฟีเจอร์อะไร",
		["Dump One Folder"] = "ดัมพ์โฟลเดอร์เดียว",
		["Dump ReplicatedStorage.Job"] = "ดัมพ์ ReplicatedStorage.Job",
		["Dumps the Job folder of ReplicatedStorage, with every object inside it. Scripts include their code in Decompile Scripts mode."] = "ดัมพ์โฟลเดอร์ Job ใน ReplicatedStorage พร้อมทุกอย่างข้างใน ถ้าเลือกโหมดถอดโค้ดสคริปต์ด้วย สคริปต์จะมีโค้ดมาด้วย",
		["Folder Path"] = "พาธโฟลเดอร์",
		["Any folder, written with dots. Example: ReplicatedStorage.Job or Workspace.Map."] = "โฟลเดอร์ไหนก็ได้ เขียนคั่นด้วยจุด เช่น ReplicatedStorage.Job หรือ Workspace.Map",
		["Dump This Folder"] = "ดัมพ์โฟลเดอร์นี้",
		["Dumps the folder written in Folder Path."] = "ดัมพ์โฟลเดอร์ที่พิมพ์ไว้ในช่องพาธโฟลเดอร์",
		["Path not found"] = "ไม่พบพาธนี้ ตรวจชื่อและตัวพิมพ์ใหญ่เล็ก",
		["Custom Folder"] = "โฟลเดอร์ที่กำหนดเอง",
		["Only the Job folder inside ReplicatedStorage. Handy when you do not need the rest of ReplicatedStorage."] = "เฉพาะโฟลเดอร์ Job ใน ReplicatedStorage เหมาะเวลาไม่อยากดัมพ์ส่วนอื่นของ ReplicatedStorage",
		["All players and their characters. It is big, so keep it off unless you need it."] = "ผู้เล่นทุกคนและตัวละครของเขา ก้อนใหญ่ ถ้าไม่จำเป็นให้ปิดไว้",
		["Uses the path typed in Folder Path (card Dump One Folder)."] = "ใช้พาธที่พิมพ์ไว้ในช่องพาธโฟลเดอร์ (การ์ดดัมพ์โฟลเดอร์เดียว)",
	})
	end



	-- Settings (pinned) -------------------------------------------------------
	local settings = Hub:AddTab("Settings")
	do -- own scope (200 locals limit)
		-- My Location: black / white globe you can drag, with a marker on your position and the details below ---
		-- Stylised dot map: one row per 10 degrees of latitude (85N ... 85S), {first, last} columns of 10 degree cells from 180W.
		-- Real land map: 981 dots on an even (Fibonacci) lattice, kept where a hand-traced coastline polygon says "land".
		-- Flat list of {latitude, longitude} pairs in tenths of a degree.
		local LAND_DOTS = {
			815, -449, 805, -773, 799, -248, 790, -573, 781, -897, 776, -372, 761, -1021, 757, -496, 747, -295, 745, 1080, 731, -419, 730, 956,
			722, -219, 721, 1156, 720, -1069, 716, -543, 715, 832, 712, 1357, 711, -868, 708, -343, 707, 1032, 702, 708, 701, -1517, 699, 1233,
			695, -467, 694, 908, 693, -1317, 691, 1434, 688, -266, 687, 1109, 685, 259, 684, 1634, 682, 784, 681, -1441, 679, 1310, 678, -915,
			678, 460, 677, -1765, 676, -390, 675, 985, 674, -1240, 672, 1510, 671, -715, 671, 660, 670, -1565, 668, 1186, 667, -1039, 666, 336,
			665, 1711, 665, -514, 664, 861, 663, -1364, 661, 1386, 660, 536, 657, 1062, 656, -1163, 655, 212, 655, 1587, 654, -638, 653, 737,
			652, -1488, 651, 1262, 650, -963, 649, 412, 647, -437, 647, 938, 646, -1287, 644, 1463, 643, 613, 642, -1612, 640, 1138, 640, -1087,
			639, 288, 638, 1664, 637, 814, 636, -1411, 634, 1339, 633, 489, 631, 1014, 630, -1211, 629, 164, 628, 1540, 627, 690, 626, -1535,
			625, 1215, 624, -1010, 623, 365, 622, -485, 621, 890, 620, -1335, 619, 1416, 617, 566, 615, 1091, 615, -1134, 614, 241, 613, 1616,
			612, 766, 611, -1459, 610, 1292, 608, 442, 606, 967, 606, -1258, 605, 117, 604, 1492, 604, -733, 603, 642, 602, -1583, 601, 1168,
			600, -1057, 599, 318, 597, 843, 597, -1382, 595, 1368, 594, 518, 592, 1044, 592, -1181, 590, -656, 589, 719, 587, 1244, 586, -981,
			586, 394, 584, 920, 583, -1305, 582, 70, 581, 595, 579, 1120, 578, -1105, 577, 270, 575, 796, 574, -54, 574, 1321, 573, -904,
			572, 471, 570, 996, 570, -1229, 569, 146, 568, -703, 567, 672, 566, 1197, 565, -1028, 564, 347, 563, 872, 559, 548, 558, 1073,
			557, -1152, 556, 223, 556, 1598, 555, -627, 555, 748, 553, 1273, 552, -951, 552, 424, 550, 949, 549, -1276, 548, -751, 547, 624,
			545, 1149, 545, -1075, 544, 300, 542, 825, 541, -25, 541, 1350, 540, -875, 540, 500, 538, 1025, 537, -1199, 537, 176, 536, -674,
			535, 701, 533, 1226, 533, -999, 532, 376, 530, 901, 529, 52, 529, 1427, 528, 577, 526, 1102, 525, -1123, 525, 252, 524, -598,
			523, 777, 522, -72, 522, 1303, 521, -922, 520, 453, 519, 978, 518, -1247, 518, 128, 517, -722, 516, 653, 514, 1179, 514, -1046,
			513, 329, 512, 854, 511, 4, 510, 1379, 510, -846, 509, 530, 508, 1055, 507, -1170, 506, 205, 505, -645, 505, 730, 503, 1255,
			503, -970, 502, 406, 501, 931, 500, 81, 499, -769, 498, 606, 496, 1131, 496, -1094, 495, 282, 494, -568, 494, 807, 492, 1332,
			492, -893, 491, 482, 490, 1007, 489, -1218, 489, 158, 488, -692, 487, 683, 486, 1208, 485, -1017, 485, 358, 483, 883, 482, 34,
			481, -816, 481, 559, 479, 1084, 479, -1141, 478, 234, 477, 759, 475, 1285, 475, -940, 474, 435, 473, 960, 472, 110, 471, -740,
			470, 635, 469, 1161, 468, -1064, 468, 311, 466, 836, 465, -14, 465, 1361, 462, 1037, 462, -1188, 461, 187, 460, -663, 460, 712,
			458, 1237, 458, -988, 457, 387, 456, 913, 455, 63, 454, -787, 454, 588, 452, 1113, 452, -1112, 451, 263, 450, 789, 448, 1314,
			448, -911, 447, 464, 446, 989, 445, -1236, 444, -710, 444, 665, 442, 1190, 442, -1035, 440, 865, 439, 15, 437, 541, 436, 1066,
			436, -1159, 435, 216, 434, 741, 432, 1267, 432, -958, 431, 417, 430, 942, 428, -758, 428, 617, 426, 1143, 426, -1082, 424, 818,
			423, -32, 422, -882, 420, 1019, 420, -1206, 418, 694, 417, 1219, 416, -1006, 415, 895, 413, -805, 412, 570, 411, 1095, 411, -1130,
			410, 245, 409, 771, 408, -79, 407, -929, 407, 446, 405, 971, 403, 647, 402, 1172, 401, -1053, 401, 322, 399, 847, 399, -3,
			398, -852, 396, 1048, 396, -1177, 394, 723, 392, -976, 392, 399, 390, 924, 389, -776, 388, 599, 387, 1124, 386, -1100, 386, 275,
			385, 800, 384, -50, 383, -900, 383, 475, 381, 1000, 381, -1224, 380, 151, 379, 676, 377, -1024, 377, 351, 376, 876, 374, 1402,
			374, -823, 374, 552, 372, 1077, 372, -1148, 371, 227, 370, 752, 369, 1278, 368, -947, 368, 428, 367, 953, 366, 103, 365, 628,
			363, 1154, 363, -1071, 361, 829, 360, -871, 359, 505, 358, 1030, 358, -1195, 356, 705, 354, -995, 354, 381, 353, 906, 352, 56,
			351, -794, 351, 581, 349, 1106, 349, -1119, 347, 782, 346, -918, 345, 457, 344, 982, 342, 658, 341, 1183, 340, -1042, 339, 858,
			338, 9, 337, -841, 337, 534, 335, 1059, 335, -1166, 333, 734, 332, -965, 331, 410, 330, 935, 329, 85, 328, 610, 327, 1136,
			327, -1089, 325, 811, 324, -39, 323, -889, 323, 486, 322, 1012, 320, 687, 319, 1212, 318, -1013, 318, 362, 317, 888, 316, 38,
			315, -812, 315, 563, 314, 1088, 313, 238, 312, 764, 311, -86, 310, -936, 310, 439, 308, 964, 308, 114, 306, 640, 305, 1165,
			305, -1060, 304, 315, 303, 840, 303, -10, 301, 516, 300, 1041, 299, 191, 298, 716, 297, -983, 296, 392, 295, 917, 294, 67,
			293, 592, 292, 1118, 292, -1107, 291, 268, 290, 793, 289, -57, 288, 468, 287, 994, 286, 144, 285, 669, 284, 1194, 284, -1031,
			282, 870, 281, 20, 280, 545, 279, 1070, 278, 220, 277, 746, 276, -104, 275, 421, 274, 946, 273, 96, 272, 622, 271, 1147,
			271, -1078, 270, 297, 269, 822, 268, -28, 266, 1023, 265, 173, 264, 698, 263, -1001, 262, 374, 261, 899, 260, 49, 260, -801,
			258, 1099, 258, -1125, 257, 250, 256, 775, 256, -75, 254, 450, 253, 975, 253, 126, 250, 1176, 250, -1049, 250, 326, 249, 851,
			248, 2, 246, 1052, 245, 202, 244, 727, 243, -122, 242, 403, 241, 928, 240, 78, 238, 1129, 237, 279, 236, 804, 235, -46,
			234, 480, 233, 1005, 232, 155, 230, 1205, 230, -1020, 229, 356, 228, 881, 228, 31, 227, -819, 226, 556, 225, 1081, 225, 232,
			224, 757, 223, -93, 222, 432, 221, 957, 220, 108, 217, 308, 216, 833, 215, -16, 214, 509, 213, 1034, 212, 184, 211, 709,
			210, -140, 210, -990, 208, 60, 206, 585, 205, 261, 204, 786, 203, -64, 202, 461, 201, 987, 200, 137, 198, -1038, 197, 337,
			195, 13, 194, 538, 193, 213, 191, 739, 191, -111, 190, -961, 190, 414, 188, 89, 185, 290, 184, 815, 183, -35, 183, -884,
			182, 491, 181, 1016, 180, 166, 179, -159, 178, 1217, 178, -1008, 178, 367, 176, 42, 173, 243, 172, 768, 171, -82, 171, -932,
			170, 443, 169, 969, 168, 119, 166, 319, 164, -5, 163, 520, 162, 1045, 161, 195, 159, -129, 156, 71, 154, 272, 153, 797,
			152, -53, 151, -902, 151, 473, 150, 998, 149, 148, 146, 349, 145, 24, 143, 1074, 142, 225, 141, 750, 140, -100, 137, 101,
			135, 301, 133, -23, 132, -873, 131, 1027, 130, 177, 128, -147, 127, 378, 126, 53, 123, 254, 122, 779, 121, -71, 118, 130,
			118, -720, 116, 331, 114, 6, 113, -844, 112, 1056, 111, 207, 109, -118, 108, 407, 107, 83, 104, 283, 102, -41, 101, 484,
			99, 159, 99, -691, 97, 360, 95, 35, 92, 236, 92, -614, 91, -89, 90, 436, 88, 112, 87, -738, 85, 312, 83, -12,
			81, 188, 80, -661, 79, 1239, 78, 389, 76, 64, 76, -785, 74, 265, 72, -60, 71, 466, 69, 141, 68, -709, 66, 342,
			65, 17, 62, 218, 61, -632, 59, 418, 58, 94, 57, -756, 55, 294, 54, -556, 53, -30, 51, 1020, 50, 170, 50, -680,
			48, 371, 43, 247, 43, -603, 41, 448, 40, 973, 39, 123, 38, -727, 37, 1173, 36, 324, 36, -526, 32, 200, 31, -650,
			29, 400, 27, -774, 25, 1126, 25, 276, 24, -574, 21, 1002, 20, 152, 20, -698, 18, 353, 13, 229, 13, -621, 11, 430,
			9, 105, 8, -745, 7, 1155, 6, 306, 6, -544, 3, 1031, 2, 182, 1, -668, -1, 382, -3, -792, -5, 1108, -5, 258,
			-6, -592, -10, 134, -10, -716, -12, 335, -13, -515, -17, 211, -17, -639, -22, -763, -23, 1137, -24, 287, -24, -562, -26, 1338,
			-28, 163, -29, -686, -30, 1214, -31, 364, -32, -486, -33, 1415, -35, 240, -36, -610, -39, -409, -40, 116, -40, -734, -42, 317,
			-43, -533, -44, 1367, -46, 1043, -47, 193, -47, -657, -50, -457, -51, 1444, -52, -781, -54, 269, -55, -581, -57, -380, -58, 145,
			-59, -705, -61, 346, -62, -504, -63, 1396, -65, 1072, -65, 222, -66, -628, -69, -427, -70, 1473, -70, -752, -72, 299, -73, -551,
			-76, -351, -77, 175, -78, -675, -80, 375, -80, -475, -82, 1426, -84, 251, -85, -599, -87, -398, -89, -723, -91, 328, -92, -522,
			-96, 204, -96, -646, -99, -445, -101, -770, -103, 281, -104, -569, -106, -369, -107, 157, -108, -693, -110, 357, -111, -493, -115, 233,
			-115, -617, -118, -416, -120, -741, -122, 310, -122, -540, -124, 1360, -126, 186, -127, -664, -129, 386, -130, -463, -133, 262, -134, -587,
			-136, 1313, -138, 138, -139, -711, -141, 339, -141, -511, -145, 215, -146, -635, -147, 1266, -149, -434, -153, 292, -153, -558, -155, 1342,
			-155, 492, -157, 168, -158, -682, -160, 368, -161, -482, -162, 1419, -165, 244, -165, -606, -167, 1295, -167, 445, -168, -405, -169, 120,
			-172, 321, -173, -529, -174, 1371, -177, 197, -177, -653, -179, 1247, -180, -452, -181, 1448, -184, 274, -185, -576, -186, 1324, -187, 474,
			-189, 150, -189, -700, -191, 350, -192, -500, -194, 1401, -196, 226, -197, -624, -198, 1277, -200, -423, -201, 1477, -204, 303, -204, -547,
			-206, 1353, -208, 179, -209, -671, -210, 1229, -212, -470, -213, 1430, -216, 256, -217, -594, -218, 1306, -219, 456, -223, 1182, -224, 332,
			-224, -518, -226, 1383, -228, 208, -229, -642, -230, 1259, -232, -441, -233, 1459, -236, 285, -237, -565, -238, 1335, -241, 161, -241, -689,
			-243, 1211, -244, -488, -246, 1412, -249, 237, -249, -612, -251, 1288, -254, 1489, -256, 1164, -256, 314, -257, -536, -259, 1365, -261, 190,
			-262, -660, -263, 1241, -266, 1441, -269, 267, -270, -583, -271, 1317, -274, 1518, -275, -707, -276, 1193, -278, -507, -279, 1394, -282, 219,
			-283, -631, -284, 1270, -287, 1470, -290, 296, -291, -554, -292, 1346, -295, 172, -296, -678, -297, 1222, -301, 1423, -303, 249, -304, -601,
			-306, 1299, -309, 1500, -311, 1175, -312, -525, -314, 1376, -317, 201, -317, -649, -319, 1252, -322, 1452, -325, 278, -326, -572, -331, -696,
			-333, 1204, -336, 1405, -339, 231, -340, -619, -344, 1482, -353, -667, -358, 1434, -362, -590, -368, -714, -377, -637, -382, 1464, -391, -685,
			-406, -732, -415, -656, -431, -703, -434, 1723, -450, 1675, -457, -674, -474, -721, -502, -692, -520, -739, -638, -575, -665, -622, -669, 1278,
			-671, 428, -673, 954, -678, 629, -680, 1154, -685, 830, -688, 1355, -689, 505, -692, 1030, -695, 1556, -696, -669, -697, 706, -700, 1231,
			-702, 381, -705, 906, -707, 57, -708, 1432, -710, 582, -713, 1107, -715, 257, -716, 1632, -719, 782, -721, -67, -722, 1308, -724, 458,
			-727, 983, -730, 133, -731, 1508, -732, -717, -733, 658, -736, -191, -737, 1184, -738, -1041, -739, 334, -740, 1709, -743, 859, -745, 9,
			-747, 1384, -748, -841, -749, 534, -753, 1060, -755, -1165, -756, 210, -757, 1585, -759, -640, -760, 735, -761, -1490, -763, -115, -764, 1260,
			-766, -965, -767, 410, -772, 936, -773, -1289, -775, 86, -776, 1461, -778, -764, -779, 611, -781, -1614, -783, -239, -784, 1136, -786, -1089,
			-788, 286, -790, 1661, -791, -563, -793, 812, -795, -1413, -797, -38, -799, 1337, -801, -888, -803, 487, -805, -1738, -807, -363, -809, 1012,
			-811, -1213, -813, 162, -815, 1538, -818, -687, -820, 688, -823, -1537, -825, -162, -828, 1213, -830, -1012, -833, 363, -836, 1738, -839, -487,
			-843, 888, -846, -1337, -850, 38, -854, 1414, -858, -811, -863, 564, -869, -1661, -876, -286, -886, 1089,
		}
		local locSec = settings:Section("My Location", false, 1)
		locSec:SetOrder(10)
		local GLOBE, DOT = 190, 4
		local R = GLOBE / 2 - 5
		local RS = R / GLOBE
		local globeFrame = locSec:Frame(GLOBE + 8, "Globe", "My Location")
		local sphere = new("Frame", {Name = "Globe", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 4), Size = UDim2.fromOffset(GLOBE, GLOBE), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0}, globeFrame)
		corner(sphere, GLOBE / 2)
		gradient(sphere, Color3.fromRGB(38, 38, 38), Color3.fromRGB(0, 0, 0), 45)
		stroke(sphere, C.text, 0.1, 2)

		-- The ~1000 land dots are NOT created while the script loads (that made start-up slow). They are made in small
		-- batches the first time the Settings page is on screen, so the globe fills in over a fraction of a second.
		local points, dotsBuilt = {}, 0
		local dotsTotal = #LAND_DOTS // 2
		local function addDots(count)
			for _ = 1, count do
				if dotsBuilt >= dotsTotal then return end
				dotsBuilt += 1
				local i = dotsBuilt * 2 - 1
				local lat, lon = math.rad(LAND_DOTS[i] / 10), math.rad(LAND_DOTS[i + 1] / 10)
				local f = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(DOT, DOT), BackgroundColor3 = C.text, BorderSizePixel = 0, Visible = false}, sphere)
				points[#points + 1] = {f = f, x = math.cos(lat) * math.sin(lon), y = math.sin(lat), z = math.cos(lat) * math.cos(lon)}
			end
		end

		-- "you are here" marker: white dot with a black outline and a pulsing ring
		local marker = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(34, 34), BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, ZIndex = 3}, sphere)
		local pulse = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(10, 10), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 3}, marker)
		corner(pulse, 20)
		local pulseStroke = stroke(pulse, Color3.new(1, 1, 1), 0, 2)
		local core = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(10, 10), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 4}, marker)
		corner(core, 5)
		stroke(core, Color3.new(0, 0, 0), 0, 2)
		local pulseInfo = TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, -1)
		TweenService:Create(pulse, pulseInfo, {Size = UDim2.fromOffset(34, 34)}):Play()
		TweenService:Create(pulseStroke, pulseInfo, {Transparency = 1}):Play()

		local yaw, pitch = 0, 0.3
		local targetYaw, targetPitch, focusing = 0, 0.3, false
		local mk -- unit vector of the person's position on the sphere
		local dragging, lastPos = nil, nil

		local drawnYaw, drawnPitch, forceDraw = nil, nil, true
		local function wrapPi(a) return (a + math.pi) % (2 * math.pi) - math.pi end
		local function draw()
			local cyw, syw, cp, sp = math.cos(yaw), math.sin(yaw), math.cos(pitch), math.sin(pitch)
			for _, p in ipairs(points) do
				local x1 = p.x * cyw + p.z * syw
				local z1 = -p.x * syw + p.z * cyw
				local y2 = p.y * cp - z1 * sp
				local z2 = p.y * sp + z1 * cp
				local f = p.f
				if z2 > 0.04 then -- front half only; dots shrink and fade towards the edge
					f.Position = UDim2.fromScale(0.5 + x1 * RS, 0.5 - y2 * RS)
					local s = math.max(2, math.floor(DOT * (0.55 + 0.45 * z2) + 0.5))
					f.Size = UDim2.fromOffset(s, s)
					f.BackgroundTransparency = 0.65 * (1 - z2)
					f.Visible = true
				elseif f.Visible then
					f.Visible = false
				end
			end
			if mk then
				local x1 = mk.x * cyw + mk.z * syw
				local z1 = -mk.x * syw + mk.z * cyw
				local y2 = mk.y * cp - z1 * sp
				local z2 = mk.y * sp + z1 * cp
				if z2 > 0.04 then
					marker.Position = UDim2.fromScale(0.5 + x1 * RS, 0.5 - y2 * RS)
					marker.Visible = true
				else
					marker.Visible = false
				end
			end
		end

		-- turn the globe so the person's position faces the viewer
		local function focus()
			if not Geo.data then return end
			targetYaw = -math.rad(Geo.data.lon)
			targetPitch = math.clamp(math.rad(Geo.data.lat), -1.0, 1.0)
			focusing = true
		end

		local hit = new("TextButton", {Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 10}, sphere)
		hit.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
				dragging, lastPos, focusing = i, i.Position, false
				settings.Frame.ScrollingEnabled = false -- the page must not scroll while the globe is dragged
			end
		end)
		bind(UIS.InputChanged, function(i)
			if not dragging then return end
			if i.UserInputType == Enum.UserInputType.MouseMovement or i == dragging then
				local d = i.Position - lastPos
				lastPos = i.Position
				yaw += d.X * 0.012
				pitch = math.clamp(pitch + d.Y * 0.012, -1.3, 1.3)
			end
		end)
		bind(UIS.InputEnded, function(i)
			if dragging and (i == dragging or i.UserInputType == Enum.UserInputType.MouseButton1) then
				dragging = nil
				settings.Frame.ScrollingEnabled = true
			end
		end)

		local refreshLoc -- defined below, used by the refresh button
		locSec:Button({Name = "Locate Me", Callback = focus})
		locSec:Button({Name = "Refresh Location", Callback = function()
			Geo.data, Geo.failed = nil, false
			refreshLoc()
			task.spawn(fetchGeo)
		end})
		locSec:Label("Drag the globe to rotate it.")
		local ROWH, ROWGAP = 30, 4
		local locKeys = {"Country", "Province / Region", "City", "Time Zone", "UTC Offset", "Local Time", "Coordinates"}
		local locFrame = locSec:Frame(#locKeys * (ROWH + ROWGAP) - ROWGAP, table.unpack(locKeys))
		local locValues = {}
		for i, key in ipairs(locKeys) do
			local r = new("Frame", {Position = UDim2.fromOffset(0, (i - 1) * (ROWH + ROWGAP)), Size = UDim2.new(1, 0, 0, ROWH), BackgroundColor3 = C.card2, BackgroundTransparency = 0.4, BorderSizePixel = 0}, locFrame)
			corner(r, 12)
			stroke(r, C.line, 0.75, 1)
			ltext(r, key, {ts = 12, color = C.muted, pos = UDim2.fromOffset(12, 0), size = UDim2.new(0.4, -12, 1, 0)})
			locValues[i] = text(r, {ts = 12, font = F.bold, align = Enum.TextXAlignment.Right, pos = UDim2.new(0.4, 0, 0, 0), size = UDim2.new(0.6, -12, 1, 0)})
		end
		locSec:Label("Location is estimated from your IP address, so it can be off by a city or two.")

		local function fmtOffset(secs)
			local sign = secs < 0 and "-" or "+"
			secs = math.abs(secs)
			local h, m = math.floor(secs / 3600), math.floor(secs % 3600 / 60)
			return string.format("UTC%s%d%s", sign, h, m > 0 and string.format(":%02d", m) or "")
		end
		local function geoText(field)
			local g = Geo.data
			if not g then return nil end
			if I18n.lang == "th" and g.th and g.th[field] then return g.th[field] end
			local v = g[field]
			if field == "region" and v then v = (v:gsub("^Changwat ", ""):gsub(" Province$", "")) end
			return v
		end
		function refreshLoc()
			local g = Geo.data
			local now = Geo.now()
			local clockText = string.format("%02d:%02d:%02d", now.hour, now.min, now.sec)
			if not g then
				for _, v in ipairs(locValues) do v.Text = "-" end
				locValues[1].Text = Geo.failed and tr("Location unavailable") or tr("Locating...")
				locValues[6].Text = clockText
				return
			end
			locValues[1].Text = (geoText("country") or "-") .. (g.code and (" (" .. g.code .. ")") or "")
			locValues[2].Text = geoText("region") or "-"
			locValues[3].Text = geoText("city") or "-"
			locValues[4].Text = g.tzId or "-"
			locValues[5].Text = type(g.offset) == "number" and fmtOffset(g.offset) or "-"
			locValues[6].Text = clockText
			locValues[7].Text = string.format("%.3f, %.3f", g.lat, g.lon)
		end
		local function onGeo()
			local g = Geo.data
			if g then
				local la, lo = math.rad(g.lat), math.rad(g.lon)
				mk = {x = math.cos(la) * math.sin(lo), y = math.sin(la), z = math.cos(la) * math.cos(lo)}
				forceDraw = true
				focus()
			end
			refreshLoc()
		end
		Geo.listeners[onGeo] = true
		I18n.listeners[refreshLoc] = true
		settings.OnShow = refreshLoc
		if Geo.data or Geo.failed then onGeo() else refreshLoc() end

		local locAcc = 0
		bind(RunService.Heartbeat, function(dt)
			if not isOpen or current ~= settings or not locSec:IsOpen() then return end -- no work while the globe is not on screen
			if dragging then
				-- the finger / mouse drives it
			elseif focusing then
				local dy, dp = wrapPi(targetYaw - yaw), targetPitch - pitch
				local k = math.min(1, dt * 5)
				yaw += dy * k
				pitch += dp * k
				if math.abs(dy) < 0.004 and math.abs(dp) < 0.004 then focusing = false end
			elseif not Geo.data then
				yaw += dt * 0.4 -- idle spin until the position is known
			end
			if dotsBuilt < dotsTotal then -- keep filling the globe, 80 dots per frame
				addDots(80)
				forceDraw = true
			end
			if forceDraw or yaw ~= drawnYaw or pitch ~= drawnPitch then
				drawnYaw, drawnPitch, forceDraw = yaw, pitch, false
				draw()
			end
			locAcc += dt
			if locAcc >= 0.5 then
				locAcc = 0
				refreshLoc()
			end
		end)
	end

	local flashTokens = {}
	local function flashButton(btn, base, msg, hold)
		local token = (flashTokens[btn] or 0) + 1
		flashTokens[btn] = token
		localize(btn, "Text", msg)
		if hold then return end
		task.delay(2, function()
			if Alive and flashTokens[btn] == token then localize(btn, "Text", base) end
		end)
	end

	local langSec = settings:Section("Language", true, 1)
	langSec:SetOrder(3)
	langSec:Label("Choose the interface language.")
	local langRow = langSec:Frame(tabH)
	addLanguageButtons(langRow, UDim2.new(0.5, -5, 1, 0), 8, true)

	local gfx = settings:Section("Graphics", true, 2)
	gfx:SetOrder(2)
	gfx:Dropdown({Name = "Graphics Quality", Options = ORDER, Default = State.quality, Callback = function(v) applyQuality(v) end})
	gfx:Toggle({Name = "Reduce Motion", Description = "Turns off non-essential animations.", Default = State.reduceMotion, Callback = function(v)
		State.reduceMotion = v
		applyQuality(State.quality)
	end})
	do -- menu size: preset + fine scale, saved automatically
		local sizeSec = settings:Section("Menu Size", true, 1)
		sizeSec:SetOrder(1)
		local function save()
			local a = saveSetting("sizePreset", State.sizePreset)
			local b = saveSetting("uiScale", State.uiScale)
			return a and b
		end
		local function choose(v)
			State.sizePreset = v
			Hub:Relayout()
			save()
		end
		local presetDrop = sizeSec:Dropdown({Name = "Window Size", Description = "PC only. Medium suits most screens.", Options = {"Small", "Medium", "Large", "Auto"}, Default = State.sizePreset, Callback = choose})
		local scaleSlider = sizeSec:Slider({Name = "Interface Scale", Min = 0.8, Max = 1.2, Step = 0.05, Default = State.uiScale, Callback = function(v)
			State.uiScale = v
			Hub:Relayout()
			save()
		end})
		local resetSizeBtn
		resetSizeBtn = sizeSec:Button({Name = "Reset Size", Description = "Back to Medium at 1.00 scale.", Callback = function()
			State.sizePreset, State.uiScale = "Medium", 1
			scaleSlider:Set(1)
			presetDrop:Set("Medium")
			Hub:Relayout()
			flashButton(resetSizeBtn, "Reset Size", save() and "Saved!" or "Save failed")
		end})
	end
	local perf = settings:Section("Performance", true, 1)
	perf:SetOrder(4)
	perf:Dropdown({Name = "FPS Boost Level", Options = {"Low", "Medium", "High"}, Default = State.fpsLevel, Callback = function(v)
		State.fpsLevel = v
		saveSetting("fpsLevel", v)
		if State.fpsBoost then startBoost(v) end
	end})
	perfToggle = perf:Toggle({Name = "FPS Boost", Description = "Reduces visual effects. Low is strongest, High keeps more effects.", Default = State.fpsBoost, Callback = function(v) setBoost(v) end})
	State.listeners[#State.listeners + 1] = function(q)
		if Boost.level then startBoost(State.fpsLevel) end
	end
	perf:Toggle({Name = "Black Screen Saver", Description = "Stops drawing the 3D world to save the most battery. The menu stays visible.", Default = false, Callback = function(v)
		State.blackScreen = v
		set3D(not v)
	end})
	do -- Smooth Mode: switches off particle effects only when they are far away; near ones are left untouched
		local EFFECT_CLASSES = {"ParticleEmitter", "Trail", "Beam", "Fire", "Smoke", "Sparkles"}
		local cullRun, cullAdd, cullRemove = 0, nil, nil
		local farDistance = 300
		local effects, hidden = {}, {} -- effects[obj] = true ; hidden[obj] = true when this mode turned it off
		local function isEffect(o)
			for _, c in ipairs(EFFECT_CLASSES) do
				if o:IsA(c) then return true end
			end
			return false
		end
		local function effectPosition(e)
			local par = e.Parent
			if par and par:IsA("Attachment") then return par.WorldPosition end
			if par and par:IsA("BasePart") then return par.Position end
			return nil
		end
		local function restoreAll()
			for e in pairs(hidden) do
				if e.Parent then pcall(function() e.Enabled = true end) end
			end
			table.clear(hidden)
			table.clear(effects)
		end
		perf:Toggle({Name = "Smooth Mode (Keeps Visuals)", Description = "Turns off particle effects only when they are far from you. Everything near you stays exactly the same.", Default = false, Callback = function(on)
			cullRun += 1
			local run = cullRun
			if cullAdd then cullAdd:Disconnect() cullAdd = nil end
			if cullRemove then cullRemove:Disconnect() cullRemove = nil end
			if not on then
				restoreAll()
				return
			end
			task.spawn(function()
				local n = 0
				for _, o in ipairs(workspace:GetDescendants()) do -- one pass, in chunks so it never freezes the game
					if cullRun ~= run or not Alive then return end
					if isEffect(o) then effects[o] = true end
					n += 1
					if n % 1500 == 0 then task.wait() end
				end
				cullAdd = bind(workspace.DescendantAdded, function(o)
					if isEffect(o) then effects[o] = true end
				end)
				cullRemove = bind(workspace.DescendantRemoving, function(o)
					effects[o], hidden[o] = nil, nil
				end)
				while Alive and cullRun == run do
					local cam = workspace.CurrentCamera
					if cam then
						local camPos = cam.CFrame.Position
						for e in pairs(effects) do
							local pos = effectPosition(e)
							if pos then
								local far = (pos - camPos).Magnitude > farDistance
								if far and e.Enabled then
									hidden[e] = true
									e.Enabled = false
								elseif not far and hidden[e] then
									hidden[e] = nil
									e.Enabled = true
								end
							end
						end
					end
					task.wait(1)
				end
			end)
		end})
		perf:Slider({Name = "Effect Distance", Description = "Effects farther than this many studs are switched off in Smooth Mode.", Min = 100, Max = 1000, Step = 50, Default = farDistance, Callback = function(v) farDistance = v end})
	end
	local windowSec = settings:Section("Window", true, 2)
	windowSec:SetOrder(5)
	windowSec:Button({Name = "Reset Window & Logo Position", Callback = function()
		Hub:ResetPosition()
	end})
	windowSec:Slider({Name = "Window Transparency", Min = 0, Max = 0.5, Step = 0.02, Default = 0.08, Callback = function(v) body.BackgroundTransparency = v end})
	do -- toggle key + notifications
		local keys = {"RightShift", "RightControl", "LeftAlt", "Insert", "Home", "End", "Delete", "K", "M", "F6"}
		local savedKey = readSettings().toggleKey
		if type(savedKey) == "string" and Enum.KeyCode[savedKey] then CONFIG.ToggleKey = Enum.KeyCode[savedKey] end
		windowSec:Dropdown({Name = "Toggle Key", Description = "Key that shows or hides this window (PC).", Options = keys, Default = CONFIG.ToggleKey.Name, Callback = function(v)
			if Enum.KeyCode[v] then
				CONFIG.ToggleKey = Enum.KeyCode[v]
				saveSetting("toggleKey", v)
			end
		end})
		windowSec:Toggle({Name = "Notifications", Description = "Small pop-up messages at the top of the screen.", Default = true, NoSave = true, Callback = function(v)
			State.muteToasts = not v
		end})
		windowSec:Label("Search: Ctrl + K")
	end
	do -- Camera & Visuals
		local camSec = settings:Section("Camera & Visuals", false, 1)
		camSec:SetOrder(6)
		local cam0 = workspace.CurrentCamera
		local defaultFov = cam0 and math.floor(cam0.FieldOfView + 0.5) or 70
		local origFov = cam0 and cam0.FieldOfView or 70 -- the game's own FOV, restored when the toggle goes off
		local fovOn, sliderFov = false, math.clamp(defaultFov, 40, 120)
		camSec:Toggle({Name = "Custom FOV", Description = "On: use the slider below. Off: go back to the game's own field of view.", Default = false, NoSave = true, Callback = function(on)
			fovOn = on
			local cam = workspace.CurrentCamera
			if cam then cam.FieldOfView = on and sliderFov or origFov end
		end})
		camSec:Slider({Name = "Field of View", Min = 40, Max = 120, Step = 1, Default = sliderFov, Callback = function(v)
			sliderFov = v
			local cam = workspace.CurrentCamera
			if fovOn and cam then cam.FieldOfView = v end
		end})
		local fovAcc = 0
		bind(RunService.Heartbeat, function(dt)
			if not fovOn then return end
			fovAcc += dt
			if fovAcc < 0.5 then return end
			fovAcc = 0
			local cam = workspace.CurrentCamera
			if cam and math.abs(cam.FieldOfView - sliderFov) > 0.5 then cam.FieldOfView = sliderFov end -- some games reset it
		end)
		camSec:Slider({Name = "Max Zoom Distance", Min = 20, Max = 1000, Step = 10, Default = math.clamp(math.floor(LocalPlayer.CameraMaxZoomDistance + 0.5), 20, 1000), Callback = function(v)
			pcall(function() LocalPlayer.CameraMaxZoomDistance = v end)
		end})
		local lightSaved
		camSec:Toggle({Name = "Fullbright", Description = "Makes the whole map bright. Turn off to restore.", Default = false, Callback = function(on)
			if on then
				lightSaved = lightSaved or {Brightness = Lighting.Brightness, ClockTime = Lighting.ClockTime, GlobalShadows = Lighting.GlobalShadows, OutdoorAmbient = Lighting.OutdoorAmbient, Ambient = Lighting.Ambient}
				Lighting.Brightness = 2
				Lighting.ClockTime = 14
				Lighting.GlobalShadows = false
				Lighting.OutdoorAmbient = Color3.fromRGB(150, 150, 150)
				Lighting.Ambient = Color3.fromRGB(150, 150, 150)
			elseif lightSaved then
				for prop, value in pairs(lightSaved) do pcall(function() Lighting[prop] = value end) end
				lightSaved = nil
			end
		end})
		local fogSaved
		camSec:Toggle({Name = "Remove Fog", Description = "Clears the distance fog. Turn off to restore.", Default = false, Callback = function(on)
			if on then
				fogSaved = fogSaved or {FogEnd = Lighting.FogEnd, FogStart = Lighting.FogStart}
				Lighting.FogEnd = 1000000
				Lighting.FogStart = 0
				for _, e in ipairs(Lighting:GetChildren()) do
					if e:IsA("Atmosphere") then
						fogSaved[e] = e.Density
						e.Density = 0
					end
				end
			elseif fogSaved then
				for key, value in pairs(fogSaved) do
					if typeof(key) == "string" then
						pcall(function() Lighting[key] = value end)
					elseif key.Parent then
						pcall(function() key.Density = value end)
					end
				end
				fogSaved = nil
			end
		end})
	end

	-- Server ------------------------------------------------------------------------
	-- shows a short message on a button, then restores its normal text (hold = keep the message)

	local function httpGet(url)
		local req = (typeof(request) == "function" and request) or (typeof(http_request) == "function" and http_request) or (syn and syn.request)
		if req then
			local res = req({Url = url, Method = "GET"})
			if res and (res.StatusCode == nil or res.StatusCode == 200) then return res.Body end
			error("HTTP " .. tostring(res and res.StatusCode))
		end
		return game:HttpGet(url)
	end

	-- public servers of this place, fewest players first. Retries on 429 and falls back to a proxy host when roblox.com is blocked
	local HOSTS = {"games.roblox.com", "games.roproxy.com"}
	local function fetchServers(cursor)
		local lastErr = "request failed"
		for _, host in ipairs(HOSTS) do
			for attempt = 1, 3 do
				local url = string.format("https://%s/v1/games/%d/servers/Public?sortOrder=Asc&excludeFullGames=true&limit=100%s", host, game.PlaceId, cursor and ("&cursor=" .. cursor) or "")
				local ok, body = pcall(httpGet, url)
				if ok then
					local okJ, data = pcall(function() return HttpService:JSONDecode(body) end)
					if okJ and type(data) == "table" and type(data.data) == "table" then return data end
					lastErr = "bad response"
					break
				end
				lastErr = tostring(body)
				if not string.find(lastErr, "429", 1, true) then break end
				task.wait(1.5 * attempt)
			end
		end
		error(lastErr)
	end
	local function listServers(pages)
		local out, cursor = {}, nil
		for i = 1, pages do
			local data = fetchServers(cursor)
			for _, sv in ipairs(data.data) do out[#out + 1] = sv end
			cursor = data.nextPageCursor
			if not cursor then break end
			task.wait(0.4)
		end
		return out
	end
	local function joinable(sv)
		return sv.id ~= game.JobId and type(sv.playing) == "number" and type(sv.maxPlayers) == "number" and sv.playing < sv.maxPlayers
	end
	local function shuffle(t)
		for i = #t, 2, -1 do
			local j = math.random(i)
			t[i], t[j] = t[j], t[i]
		end
		return t
	end
	-- each finder returns a list of server ids to try in order (the next one is used if a teleport fails)
	local function findRandom()
		local pool = {}
		for _, sv in ipairs(listServers(3)) do
			if joinable(sv) then pool[#pool + 1] = sv.id end
		end
		local ids = shuffle(pool)
		return {table.unpack(ids, 1, math.min(#ids, 8))}
	end
	local function findLow()
		-- list is sorted fewest-first: stop as soon as a page reaches servers with 2+ players
		local ones, zeros = {}, {}
		local cursor
		for _ = 1, 6 do
			local data = fetchServers(cursor)
			local reachedMore = false
			for _, sv in ipairs(data.data) do
				if type(sv.playing) == "number" then
					if sv.playing > 1 then
						reachedMore = true
					elseif joinable(sv) then
						if sv.playing == 1 then ones[#ones + 1] = sv.id else zeros[#zeros + 1] = sv.id end
					end
				end
			end
			cursor = data.nextPageCursor
			if reachedMore or not cursor then break end
			task.wait(0.4)
		end
		-- 1-player servers first (0-player ones are often already shutting down), then the empty ones
		local ids = shuffle(ones)
		for _, id in ipairs(shuffle(zeros)) do ids[#ids + 1] = id end
		return {table.unpack(ids, 1, math.min(#ids, 8))}
	end

	local busy, active = false, nil -- one server action at a time
	local function finish(btn, base, msg)
		busy = false
		flashButton(btn, base, msg)
	end
	local function tryNext()
		if not (busy and active) then return end
		local id = table.remove(active.queue, 1)
		if not id then return finish(active.btn, active.base, "Teleport failed") end
		flashButton(active.btn, active.base, "Teleporting...", true)
		local sent = pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, id, LocalPlayer) end)
		if not sent then return tryNext() end
		local mine = active
		task.delay(15, function() -- still here: this server did not take us, try the next one
			if Alive and busy and active == mine then tryNext() end
		end)
	end
	local function runSearch(btn, base, find, noneMsg)
		if busy then return end
		busy, active = true, {btn = btn, base = base, queue = {}}
		flashButton(btn, base, "Searching...", true)
		task.spawn(function()
			local ok, ids = pcall(find)
			if not Alive then return end
			if not ok then
				warn("[NEXORA] server search failed: " .. tostring(ids))
				return finish(btn, base, "Search failed")
			end
			if type(ids) == "string" then ids = {ids} end
			if type(ids) ~= "table" or #ids == 0 then return finish(btn, base, noneMsg) end
			active.queue = ids
			tryNext()
		end)
	end
	bind(TeleportService.TeleportInitFailed, function()
		if busy and active then tryNext() end -- full / closed / restricted server: go to the next candidate
	end)

	local serverSec = settings:Section("Server", false, 1)
	serverSec:SetOrder(9)
	local rejoinBtn, hopBtn, lowBtn
	rejoinBtn = serverSec:Button({Name = "Rejoin Server", Description = "Leaves and joins this same server again. If you are alone, a new server is used.", Callback = function()
		if busy then return end
		flashButton(rejoinBtn, "Rejoin Server", "Rejoining...", true)
		local ok = pcall(function()
			if #Players:GetPlayers() <= 1 then
				TeleportService:Teleport(game.PlaceId, LocalPlayer)
			else
				TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
			end
		end)
		if not ok then flashButton(rejoinBtn, "Rejoin Server", "Teleport failed") end
	end})
	hopBtn = serverSec:Button({Name = "Random Server", Description = "Joins a random public server that is not full.", Callback = function()
		runSearch(hopBtn, "Random Server", findRandom, "No other server found")
	end})
	function Hub.HopRandom() runSearch(hopBtn, "Random Server", findRandom, "No other server found") end -- used by the Home quick action
	lowBtn = serverSec:Button({Name = "Low Population Server", Description = "Looks for a public server with 0-1 players. Roblox only lists servers that already have someone in them.", Callback = function()
		runSearch(lowBtn, "Low Population Server", findLow, "No server with 0-1 players found")
	end})

	-- Utilities ---------------------------------------------------------------------
	local utilSec = settings:Section("Utilities", true, 2)
	utilSec:SetOrder(7)
	local afkConn
	utilSec:Toggle({Name = "Anti AFK", Description = "Stops Roblox from kicking you for being idle.", Default = false, Callback = function(on)
		if afkConn then afkConn:Disconnect() afkConn = nil end
		if on then
			afkConn = bind(LocalPlayer.Idled, function()
				pcall(function()
					local vu = game:GetService("VirtualUser")
					vu:CaptureController()
					vu:ClickButton2(Vector2.new())
				end)
			end)
		end
	end})
	local rejoinConn, rejoinRun = nil, 0
	utilSec:Toggle({Name = "Auto Rejoin", Description = "Rejoins automatically when you are disconnected or kicked.", Default = false, Callback = function(on)
		rejoinRun += 1
		local run = rejoinRun
		if rejoinConn then rejoinConn:Disconnect() rejoinConn = nil end
		if not on then return end
		task.spawn(function()
			local ok, overlay = pcall(function()
				return game:GetService("CoreGui"):WaitForChild("RobloxPromptGui", 10):WaitForChild("promptOverlay", 10)
			end)
			if not Alive or run ~= rejoinRun or not ok or not overlay then return end
			rejoinConn = bind(overlay.ChildAdded, function(child)
				if child.Name == "ErrorPrompt" then
					task.wait(1.5)
					pcall(function() TeleportService:Teleport(game.PlaceId, LocalPlayer) end)
				end
			end)
		end)
	end})
	local function copyText(btn, base, str)
		local ok = pcall(function() setclipboard(str) end)
		flashButton(btn, base, ok and "Copied!" or "Copy unavailable")
	end
	local copyPlaceBtn, copyLinkBtn
	copyPlaceBtn = utilSec:Button({Name = "Copy Place ID", Callback = function()
		copyText(copyPlaceBtn, "Copy Place ID", tostring(game.PlaceId))
	end})
	copyLinkBtn = utilSec:Button({Name = "Copy Join Link", Callback = function()
		copyText(copyLinkBtn, "Copy Join Link", string.format("roblox://experiences/start?placeId=%d&gameInstanceId=%s", game.PlaceId, game.JobId))
	end})
	do
		local copyJobBtn
		copyJobBtn = utilSec:Button({Name = "Copy Job ID", Callback = function()
			copyText(copyJobBtn, "Copy Job ID", tostring(game.JobId))
		end})
	end

	-- FPS overlay + FPS cap --------------------------------------------------------------
	local hud, hudConn
	local function setHud(on)
		if hudConn then hudConn:Disconnect() hudConn = nil end
		if hud then hud:Destroy() hud = nil end
		if not on then return end
		hud = new("Frame", {Name = "StatsHud", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = C.panel, BackgroundTransparency = 0.15, BorderSizePixel = 0, ZIndex = 40}, Gui)
		corner(hud, 14)
		stroke(hud, C.purple, 0.5, 1)
		new("UIPadding", {PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12)}, hud)
		local lbl = text(hud, {text = "FPS -", ts = 13, font = F.bold, size = UDim2.fromOffset(0, 28)})
		lbl.AutomaticSize = Enum.AutomaticSize.X
		lbl.ZIndex = 41
		local acc, n = 0, 0
		hudConn = bind(RunService.Heartbeat, function(dt)
			acc, n = acc + dt, n + 1
			if acc >= 0.5 then
				lbl.Text = "FPS " .. math.floor(n / acc + 0.5)
				acc, n = 0, 0
			end
		end)
	end
	utilSec:Toggle({Name = "Show FPS Overlay", Description = "Shows a small FPS counter at the top of the screen.", Default = false, Callback = setHud})
	do -- FPS cap slider (up to 1000)
		local savedCap = tonumber(readSettings().fpsCap)
		local capToken = 0
		if savedCap and not State.fpsBoost then
			State.fpsCap = math.clamp(savedCap, 30, 1000)
			applyFpsCap(State.fpsCap)
		end
		utilSec:Slider({Name = "FPS Cap", Description = "Raises the frame-rate limit up to 1000 (needs an executor with setfpscap). The FPS you really get still depends on your device.", Min = 30, Max = 1000, Step = 10, Default = State.fpsCap or (State.fpsBoost and CONFIG.BatteryFps or 60), Callback = function(v)
			v = math.floor(v + 0.5)
			State.fpsCap = v
			if not applyFpsCap(v) then
				notify("Not supported by your executor")
				return
			end
			capToken += 1
			local token = capToken
			task.delay(0.6, function() -- save once the slider stops moving
				if Alive and token == capToken then saveSetting("fpsCap", v) end
			end)
		end})
	end
	-- Saved features ------------------------------------------------------------------
	local saveSec = settings:Section("Saved Features", true, 2)
	saveSec:SetOrder(8)
	do
		saveSec:Button({Name = "Turn Off All Features", Description = "Switches off every feature that is on right now.", Callback = function()
			local count = 0
			for _, r in ipairs(ToggleRegistry) do
				if r.api:Get() then
					count += 1
					pcall(function() r.api:Apply(false) end)
				end
			end
			if count > 0 then notify("%d features turned off", count) else notify("Nothing is on") end
		end})
	end
	saveSec:Label("Saves every switch that is on right now. Needs an executor with file access.")
	local saveBtn, clearBtn
	saveBtn = saveSec:Button({Name = "Save Enabled Features", Callback = function()
		local states = {}
		for _, r in ipairs(ToggleRegistry) do states[r.name] = r.api:Get() end
		flashButton(saveBtn, "Save Enabled Features", saveSetting("toggles", states) and "Saved!" or "Save failed")
	end})
	saveSec:Toggle({Name = "Auto Load Saved Features", Description = "Turns the saved switches on automatically every time the script runs.", Default = readSettings().autoLoad == true, NoSave = true, Callback = function(v)
		saveSetting("autoLoad", v)
	end})
	clearBtn = saveSec:Button({Name = "Clear Saved Features", Callback = function()
		flashButton(clearBtn, "Clear Saved Features", saveSetting("toggles", nil) and "Cleared!" or "Save failed")
	end})
	do
		local resetBtn
		resetBtn = saveSec:Button({Name = "Reset Saved Settings", Description = "Forgets the saved switches, FPS cap and toggle key.", Callback = function()
			local ok = true
			for _, key in ipairs({"toggles", "autoLoad", "fpsCap", "fpsLevel", "uiScale", "sizePreset", "toggleKey"}) do
				ok = saveSetting(key, nil) and ok
			end
			flashButton(resetBtn, "Reset Saved Settings", ok and "Cleared!" or "Save failed")
		end})
	end

	-- =========================================================================

	-- Auto Load: switch the saved features back on (Apply also runs each feature's callback)
	local saved = readSettings()
	if saved.autoLoad == true and type(saved.toggles) == "table" then
		for _, r in ipairs(ToggleRegistry) do
			local v = saved.toggles[r.name]
			if type(v) == "boolean" and v ~= r.api:Get() then r.api:Apply(v) end
		end
	end

	Hub:Select("Home")
	Hub:Relayout()
	return Hub
end

-- =============================== START ===============================
State.device = detectDevice()
local built, hub = pcall(buildMain)
if not built then
	warn("[PremiumHub] failed to build the interface: " .. tostring(hub))
	destroyAll()
	return
end
applyQuality(State.quality)
if State.fpsBoost then startBoost(State.fpsLevel) end
hub.Ready = true
hub:Open()
task.spawn(fetchGeo) -- country / time zone lookup, started after loading so it never slows start-up
pcall(function()
	if typeof(getgenv) == "function" then getgenv().PremiumHub = hub end
end)
