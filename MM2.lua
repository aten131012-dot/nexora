--[[
	Premium Hub UI  (single file, Luau, client side)

	Flow when the script runs:
	  1. Loading screen: small logo square with a 1 - 100% counter and a music clip
	  2. Loading clip (intro1/2/3.pack by the chosen graphics level), then FPS boost
	  3. Main window: sidebar, search, pages (Home, and Settings pinned at the bottom)
	     Settings holds Location, Language (English / Thai), Graphics, Performance, Window and more.
	     The logo button at the top right of the screen shows / hides the window.

	Add your own features in the section marked  ADD YOUR TABS HERE  (inside buildMain).
	The Murder Mystery 2 tabs (ESP, Fling, Warp, Murderer, Sheriff, Farm, Event, Music, Decor, Player, Effects,
	Animation) come from buildGames; Slider also accepts Format = function(v) and Live = true.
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
	LogoId = "rbxassetid://86383017875768", -- top-left logo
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
		["Copy ID"] = "id-card", ["Copy Name"] = "at-sign", ["Rejoin"] = "refresh-cw", ["Hop"] = "shuffle", ["Respawn"] = "user-x",
		["ESP"] = "eye", ["Fling"] = "tornado", ["Warp"] = "map-pin", ["Murderer"] = "skull", ["Sheriff"] = "crosshair", ["Skin"] = "swords", ["Farm"] = "coins",
		["Event"] = "gift", ["Decor"] = "shirt", ["Player"] = "person-standing", ["Effects"] = "sparkles", ["Animation"] = "drama",
	},
	DefaultIcon = "layout-grid",           -- used by tabs that have no icon of their own

	DefaultQuality = "Medium",             -- "Low" / "Medium" / "High": the startup selection window is gone; Settings can still change it
	-- Loading screen: a black box with CONFIG.LogoId, the 1 - 100% counter and a progress bar, plus one music file.
	-- Put the mp3 in the executor workspace folder. Missing file = no music (a warning is printed), the screen still works.
	LoadingMusic = "loading.mp3",
	LoadingMusicVolume = 0.5,              -- 0 = silent
	LoadingTime = 5,                       -- seconds the counter takes to go from 1 to 100 (a shorter music clip loops until then)

	ToggleKey = Enum.KeyCode.RightShift,   -- show / hide the window (PC)
	GuiName = "PJ_PremiumHub",
}

-- =============================== SERVICES ===============================
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")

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
	reduceMotion = false,
	uiScale = 1,
	fpsBoost = true,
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

local function lighten(obj)
	if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Smoke") or obj:IsA("Fire") or obj:IsA("Sparkles") then
		boostSet(obj, "Enabled", false)
	end
end

local function startBoost(level)
	if Boost.level == level then return end
	stopBoost()
	Boost.level = level
	local run = Boost.run
	pcall(function() -- raise the FPS cap if the executor supports it
		if typeof(setfpscap) ~= "function" then return end
		if typeof(getfpscap) == "function" then Boost.oldCap = getfpscap() end
		applyFpsCap(math.max(1000, State.fpsCap or 0))
		Boost.capped = true
	end)
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if terrain then
		boostSet(terrain, "WaterWaveSize", 0)
		boostSet(terrain, "WaterWaveSpeed", 0)
		boostSet(terrain, "WaterReflectance", 0)
	end
	for _, e in ipairs(Lighting:GetDescendants()) do
		local light = e:IsA("SunRaysEffect") or e:IsA("DepthOfFieldEffect")
		local heavy = e:IsA("BloomEffect") or (e:IsA("BlurEffect") and e.Name ~= "PJ_UIBlur")
		if light or (heavy and level ~= "High") then boostSet(e, "Enabled", false) end
	end
	if level ~= "High" then boostSet(Lighting, "GlobalShadows", false) end
	if level == "Low" then
		Boost.conn = workspace.DescendantAdded:Connect(lighten)
		task.spawn(function() -- in batches, so large maps do not freeze
			for i, obj in ipairs(workspace:GetDescendants()) do
				if run ~= Boost.run then return end
				lighten(obj)
				if i % 1000 == 0 then task.wait() end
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

-- =============================== GAME TABS (Murder Mystery 2) ===============================
-- Ported from GUINO1 / MM21.lua. The game logic (ESP, fling, warp, murderer, sheriff, farm, event,
-- music, decor, player, effects, animation) is copied as-is. Only the thin compatibility layer
-- (K.* rows, tr, toast, onFrame, onSample, onCleanup, Pages) is new: it builds every row with this
-- hub's own Section components, so the look, language switch, search and saved switches all work.
local function buildGames(Hub)
	local SoundService = game:GetService("SoundService")
	local PhysicsService = game:GetService("PhysicsService")
	local WHITE = Color3.new(1, 1, 1)
	local GRAY = Color3.fromRGB(180, 180, 180)
	local HUD_FONT, TITLE_FONT = Enum.Font.GothamBold, Enum.Font.GothamBold
	local ACCENT = C.accent
	local gui = Gui -- only used as the "hub is still alive" check and as the own-GUI marker
	local SOUND_ON, MASTER_VOL = true, 0.5

	-- language: the ported code compares lang with "TH" / "EN"
	local lang = (I18n.lang == "th") and "TH" or "EN"
	I18n.listeners[function(code) lang = (code == "th") and "TH" or "EN" end] = true
	local function pick(th, en) return (I18n.lang == "th") and th or (en or th) end

	-- UIStroke with the defaults of the original script (Border mode, 0.5 transparency)
	local function stroke(o, c, t, th)
		return new("UIStroke", {Color = c, Transparency = t or 0.5, Thickness = th or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, o)
	end
	-- the theme of this hub is fixed per run, so accent callbacks only need to run once
	local function onAccent(fn) fn(ACCENT) end
	local function onAccentText(c)
		return (0.299 * c.R + 0.587 * c.G + 0.114 * c.B > 0.6) and Color3.fromRGB(10, 10, 10) or WHITE
	end

	-- toast: Thai / English pair -> the hub's top toast
	local function toast(th, en) Hub:Notify(pick(th, en)) end
	local function copyToast(s, th, en)
		local ok = pcall(function() (setclipboard or toclipboard)(s) end)
		if ok then toast(th, en) else toast("เครื่องนี้ไม่รองรับการคัดลอก", "Copy not supported here") end
	end

	-- tr(obj, th, en): bilingual text that follows the hub language. Returns an entry whose th / en can be edited,
	-- then applyOne(entry) refreshes the text.
	local function tr(obj, th, en)
		local e = {o = obj, th = th, en = en}
		localize(obj, "Text", function() return pick(e.th, e.en) end)
		return e
	end
	local function applyOne(e)
		localize(e.o, "Text", function() return pick(e.th, e.en) end)
	end

	-- cleanup: runs when the hub is destroyed (also when the script is run again)
	local cleanups = {}
	local function onCleanup(fn) cleanups[#cleanups + 1] = fn end
	Gui.Destroying:Connect(function()
		for _, fn in ipairs(cleanups) do pcall(fn) end
	end)

	-- one shared Heartbeat loop: fn(t, dt)
	local frameFns = {}
	local T0 = os.clock()
	local function onFrame(fn)
		frameFns[fn] = true
		return function() frameFns[fn] = nil end
	end
	bind(RunService.Heartbeat, function(dt)
		local t = os.clock() - T0
		for fn in pairs(frameFns) do
			local ok, err = pcall(fn, t, dt)
			if not ok then
				frameFns[fn] = nil
				warn("[NEXORA] frame callback stopped: " .. tostring(err))
			end
		end
	end)

	-- status refresh every 0.25 s, only while the window is open
	local sampleCbs = {}
	local function onSample(cb) sampleCbs[#sampleCbs + 1] = cb end
	task.spawn(function()
		while Alive do
			task.wait(0.25)
			if Hub:IsOpen() then
				for _, cb in ipairs(sampleCbs) do pcall(cb) end
			end
		end
	end)

	-- sound effects
	local SFX = {
		click = {"rbxasset://sounds/electronicpingshort.wav", 0.5, 1.2},
		note = {"rbxasset://sounds/electronicpingshort.wav", 0.45, 1.0},
		tick = {"rbxasset://sounds/electronicpingshort.wav", 0.25, 1.4},
		whoosh = {"rbxasset://sounds/swordslash.wav", 0.35, 1.0},
		boom = {"rbxasset://sounds/impact_explosion_03.mp3", 0.3, 0.9},
		gun = {"rbxasset://sounds/impact_explosion_03.mp3", 0.6, 2.4}, -- เสียงยิง (แทนด้วย rbxassetid://ไอดีเสียงปืนของคุณได้)
		stab = {"rbxasset://sounds/swordslash.wav", 0.7, 0.9},         -- เสียงแทง
	}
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

	-- glow around a frame (rotating comet stroke)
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
	onFrame(function(t)
		for _, s in ipairs(spinners) do s.g.Rotation = (t * s.speed) % 360 end
	end)

	-- small UI helpers
	local function ripple(parent, bw, bh, z)
		local f = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(4, 4), BackgroundColor3 = WHITE, BackgroundTransparency = 0.4, BorderSizePixel = 0, ClipsDescendants = false, ZIndex = (z or 5) + 1}, parent)
		corner(f, 100)
		tw(f, 0.4, {Size = UDim2.fromOffset(bw * 1.6, bh * 1.6), BackgroundTransparency = 1})
		task.delay(0.42, function() f:Destroy() end)
	end
	-- ปุ่มลอยขาวดำ: ใช้ไอคอนเดียวกับหมวดหมู่ (CONFIG.Icons[iconName]) + เอฟเฟค hover / กด / ริปเปิล / หมุนไอคอน / แสงวิ่งรอบขอบ
	-- black-glass floating button (style taken from the RVX script): icon on top, label under it, draggable.
	-- label/imageId optional (text-only when no image); yScale = vertical row (0.5 = middle of the screen)
	local function mkFloatBtn(parent, xOff, iconName, onTap, label, imageId, yScale)
		local b = new("TextButton", {Name = "GlassBtn", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, xOff, yScale or 0.5, 0), Size = UDim2.fromOffset(68, 72),
			BackgroundColor3 = Color3.fromRGB(5, 5, 7), BackgroundTransparency = 0.05, Text = "", AutoButtonColor = false, Active = true, ZIndex = 10}, parent)
		pcall(function() b.Draggable = true end)
		corner(b, 15)
		local st = stroke(b, Color3.fromRGB(220, 220, 225), 0.78, 1)
		new("UIGradient", {Rotation = 90, Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(28, 28, 31)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(9, 9, 11)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(3, 3, 4)),
		})}, b)
		local clip = new("Frame", {Name = "LightClip", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ClipsDescendants = true, ZIndex = 11}, b)
		corner(clip, 15)
		local light = new("Frame", {Name = "DiagonalLight", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.88, BorderSizePixel = 0,
			Position = UDim2.new(-0.35, 0, -0.25, 0), Size = UDim2.new(0.65, 0, 1.6, 0), Rotation = 35, ZIndex = 11}, clip)
		corner(light, 1000)
		new("UIGradient", {Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 1)})}, light)
		local icon
		if imageId then
			local img = tostring(imageId)
			icon = new("ImageLabel", {Name = "Icon", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 9), Size = UDim2.fromOffset(35, 35),
				Image = img:find("://") and img or ("rbxassetid://" .. img), ScaleType = Enum.ScaleType.Fit, ImageColor3 = Color3.fromRGB(245, 245, 245), ZIndex = 12}, b)
		end
		new("TextLabel", {Name = "Label", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, imageId and -7 or -29),
			Size = UDim2.new(1, -6, 0, 14), Font = Enum.Font.GothamBold, Text = label or tostring(iconName or ""), TextColor3 = Color3.fromRGB(245, 245, 245), TextSize = 9, ZIndex = 12}, b)
		b.MouseButton1Down:Connect(function()
			tw(b, 0.12, {BackgroundTransparency = 0.22})
			tw(st, 0.12, {Transparency = 0.35})
			if icon then tw(icon, 0.12, {ImageColor3 = Color3.fromRGB(200, 200, 200)}) end
		end)
		b.MouseButton1Up:Connect(function()
			tw(b, 0.18, {BackgroundTransparency = 0.05})
			tw(st, 0.18, {Transparency = 0.78})
			if icon then tw(icon, 0.18, {ImageColor3 = Color3.fromRGB(245, 245, 245)}) end
		end)
		b.MouseButton1Click:Connect(function()
			sfx("click", nil, 1.6)
			onTap()
		end)
		return b
	end
	local function mkLabel(parent, x, y, w, h, text, size, color, font, align)
		return new("TextLabel", {Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1, Text = text or "", TextSize = size or 12, TextColor3 = color or WHITE, Font = font or Enum.Font.GothamBold, TextXAlignment = align or Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5}, parent)
	end
	local function fxFlat(btn, hoverColor)
		local rest = btn.BackgroundColor3
		btn.MouseEnter:Connect(function() tw(btn, 0.12, {BackgroundColor3 = hoverColor}) end)
		btn.MouseLeave:Connect(function() tw(btn, 0.12, {BackgroundColor3 = rest}) end)
		btn.MouseButton1Down:Connect(function() tw(btn, 0.08, {BackgroundTransparency = 0.5}) end)
		btn.MouseButton1Up:Connect(function() tw(btn, 0.12, {BackgroundTransparency = 0.15}) end)
	end
	local function mkCard(parent, h, order)
		local f = new("Frame", {Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = C.card, BackgroundTransparency = 0.15, BorderSizePixel = 0, LayoutOrder = order, ZIndex = 4}, parent)
		corner(f, 12)
		stroke(f, C.line, 0.6, 1)
		return f
	end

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


	-- ---------- saved values (kill feed layout, dance number buttons) ----------
	local PERSIST
	do
		local s = readSettings()
		PERSIST = {favs = (type(s.favs) == "table") and s.favs or nil, kf = (type(s.kf) == "table") and s.kf or nil}
	end
	local saveQueued = false
	local function saveSettings()
		if saveQueued then return end
		saveQueued = true
		task.delay(0.6, function()
			saveQueued = false
			if PERSIST.favs ~= nil then saveSetting("favs", PERSIST.favs) end
			if PERSIST.kf ~= nil then saveSetting("kf", PERSIST.kf) end
		end)
	end

	-- crash guard: one broken tab never takes the others down
	local function guard(where, fn)
		local ok, err = xpcall(fn, function(e) return tostring(e) .. "\n" .. debug.traceback("", 2) end)
		if not ok then
			warn("[NEXORA] " .. tostring(where) .. " failed to load:\n" .. tostring(err))
			Hub:Warn("%s tab failed to load", tostring(where))
		end
		return ok
	end

	-- ---------- tabs ----------
	-- the English name is the tab title (and its icon key in CONFIG.Icons); the Thai name is registered as its translation
	local TABS = {
		esp = {"ESP", "ESP"}, fling = {"Fling", "ฟลิ้ง"}, warp = {"Warp", "วาร์ป"}, murder = {"Murderer", "ฆาตกร"},
		sheriff = {"Sheriff", "นายอำเภอ"}, skin = {"Skin", "สกิน"}, farm = {"Farm", "ฟาร์ม"}, event = {"Event", "อีเวนท์"}, music = {"Music", "เพลง"},
		decor = {"Decor", "ของตกแต่ง"}, player = {"Player", "ผู้เล่น"}, fx = {"Effects", "เอฟเฟค"}, anim = {"Animation", "อนิเมชั่น"},
	}
	for _, t in pairs(TABS) do TRANSLATIONS.th[t[1]] = t[2] end
	local Pages = setmetatable({}, {__index = function(t, id)
		local tab = Hub:AddTab(TABS[id][1])
		rawset(t, id, tab)
		return tab
	end})

	-- registers the Thai text as the translation of the English source and returns the English source
	local function addTr(th, en)
		en = en or th
		if th and th ~= "" and th ~= en then TRANSLATIONS.th[en] = th end
		return en
	end
	-- "// FLING (spin ...)" -> "Fling (spin ...)": drops the marker and title-cases a long all-caps head
	local function nice(s)
		s = (tostring(s):gsub("^//%s*", ""))
		local head, rest = s:match("^([^%(]*)(.*)$")
		if #head > 4 and head:upper() == head and head:lower() ~= head then
			head = (head:lower():gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end))
		end
		return head .. rest
	end

	-- ---------- row kit: the K.* API of the original script, built with this hub's Section components ----------
	local usedToggle = {}
	local function makeKit(P)
		local K = {}
		local sec
		local function cur()
			if not sec then sec = P:Section(P.Name, true) end
			return sec
		end
		local M = State.device == "Mobile"
		local FH = M and 50 or 44

		local function styleButton(b)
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
		end

		-- startOpen = false: the card starts collapsed and opens when its header is clicked (default: open)
		function K.section(th, en, startOpen)
			local title = nice(en or th)
			TRANSLATIONS.th[title] = nice(th or en)
			sec = P:Section(title, startOpen ~= false)
		end

		-- dropdown row: options are plain strings (shown translated), cb(optionString)
		function K.dropdown(th, en, options, default, cb)
			return cur():Dropdown({Name = addTr(th, en), Options = options, Default = default, Callback = cb})
		end

		-- text row (RichText allowed). Returns a function that sets new Thai / English text.
		function K.status(th, en)
			local l = cur():Label(addTr(th, en))
			l.RichText = true
			return function(nth, nen)
				localize(l, "Text", function() return pick(nth, nen) end)
			end
		end

		function K.toggle(th, en, init, cb)
			local name = addTr(th, en)
			if usedToggle[name] then -- switch names are the save keys, so they must be unique
				name = name .. " (" .. P.Name .. ")"
				TRANSLATIONS.th[name] = (th or en) .. " (" .. (TRANSLATIONS.th[P.Name] or P.Name) .. ")"
			end
			usedToggle[name] = true
			local api = cur():Toggle({Name = name, Default = init == true, Callback = cb})
			return {set = function(v) api:Set(v) end, api = api}
		end

		-- fmt(v) formats the shown value, cb(v) runs while dragging (like the original)
		function K.slider(th, en, minV, maxV, init, fmt, cb)
			local range = maxV - minV
			local step = (range <= 2) and 0.01 or ((range <= 20) and 0.1 or 1)
			local api = cur():Slider({
				Name = addTr(th, en), Min = minV, Max = maxV, Step = step, Default = init,
				Format = fmt, Live = true,
				Callback = function(v) cb(v) end,
			})
			return setmetatable({}, { -- the row can be hidden: row.Visible = false
				__index = api,
				__newindex = function(_, k, v)
					if k == "Visible" and api.Frame then api.Frame.Visible = v end
				end,
			})
		end

		-- a row of equal-width buttons: items = {{th, en, fn(button)}, ...}
		function K.buttons(items)
			local n = #items
			local f = cur():Frame(FH)
			new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, f)
			for i, it in ipairs(items) do
				local b = new("TextButton", {
					LayoutOrder = i, Size = UDim2.new(1 / n, -6 * (n - 1) / n, 1, 0), BackgroundColor3 = C.card, BackgroundTransparency = 0.15,
					AutoButtonColor = false, Text = "", TextWrapped = true, Font = F.bold, TextSize = 12, TextColor3 = C.text, BorderSizePixel = 0,
				}, f)
				localize(b, "Text", addTr(it[1], it[2]))
				styleButton(b)
				b.MouseButton1Click:Connect(function()
					sfx("click", nil, 1.6)
					task.spawn(it[3], b)
				end)
			end
			return f
		end

		function K.input(th, en, init, placeholder, cb)
			local box = cur():Input({Name = addTr(th, en), Placeholder = placeholder, Callback = cb})
			if init and init ~= "" then box.Text = init end
			return box
		end

		-- player picker: < name > REF  (name is coloured by role)
		function K.picker()
			local f = cur():Frame(40)
			local sel = nil
			local lbl = new("TextLabel", {
				Position = UDim2.fromOffset(40, 0), Size = UDim2.new(1, -96, 1, 0), BackgroundTransparency = 1, Font = F.bold, TextSize = 12,
				TextColor3 = WHITE, RichText = true, TextTruncate = Enum.TextTruncate.AtEnd,
			}, f)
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
			local function small(pos, anchor, w, label, fn)
				local b = new("TextButton", {
					AnchorPoint = Vector2.new(anchor, 0.5), Position = pos, Size = UDim2.fromOffset(w, 32), BackgroundColor3 = C.card, BackgroundTransparency = 0.15,
					AutoButtonColor = false, Text = label, Font = F.bold, TextSize = 12, TextColor3 = C.text, BorderSizePixel = 0,
				}, f)
				styleButton(b)
				b.MouseButton1Click:Connect(function()
					sfx("click", nil, 1.6)
					fn()
				end)
			end
			small(UDim2.new(0, 0, 0.5, 0), 0, 34, "<", function() step(-1) end)
			small(UDim2.new(1, -48, 0.5, 0), 1, 34, ">", function() step(1) end)
			small(UDim2.new(1, 0, 0.5, 0), 1, 44, "REF", render)
			onSample(render)
			render()
			return {get = function() return sel end}
		end

		-- empty frame that grows with its content, for rows the ported code builds itself
		function K.container()
			local f = cur():Frame(10)
			f.Size = UDim2.new(1, 0, 0, 0)
			f.AutomaticSize = Enum.AutomaticSize.Y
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
					if root and hum and hum.Health > 0 and not (C.gate and C.gate()) then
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

		-- จุดนี้อยู่ในล็อบบี้ (โมเดล RegularLobby ใน Workspace จากดัมพ์) หรือไม่ ใช้เลือกระยะ "กระเด็นออก" ให้ถูกที่
		local function inLobby(pos)
			local l = workspace:FindFirstChild("RegularLobby")
			if not (l and l:IsA("Model")) then return false end
			local ok, cf, size = pcall(function() return l:GetBoundingBox() end)
			if not ok then return false end
			local rel = cf:PointToObjectSpace(pos)
			return math.abs(rel.X) <= size.X / 2 + 10 and math.abs(rel.Y) <= size.Y / 2 + 40 and math.abs(rel.Z) <= size.Z / 2 + 10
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
			local flyDist = inLobby(startPos) and 180 or 600 -- เป้าหมายอยู่ล็อบบี้: กระเด็นเกิน 180 = ออกนอกล็อบบี้ / ในแมพ: 600
			local result = "time"
			local cam = workspace.CurrentCamera
			local oldFall = workspace.FallenPartsDestroyHeight
			pcall(function() workspace.FallenPartsDestroyHeight = 0 / 0 end) -- กันตัวเราโดนลบตอนโดนเหวี่ยง
			if cam then pcall(function() cam.CameraSubject = thum end) end -- กล้องตามเป้าหมาย ไม่หมุนตามเรา

			Shared.flinging = true
			-- ล็อบบี้มักแยกกลุ่มชน (CollisionGroup) ของคนในล็อบบี้กับคนที่กำลังเล่นไว้ไม่ให้ชนกัน
			-- จับกลุ่มชนจริงของเป้าหมายแล้วตั้งตัวเราให้อยู่กลุ่มเดียวกัน + เปิดให้กลุ่มนั้นชนกันเองชั่วคราว
			-- จับกลุ่มชนของ "ทุกชิ้น" ของเป้าหมาย (แยกตามชื่อชิ้นส่วน) ตั้งชิ้นส่วนของเราให้อยู่กลุ่มเดียวกัน
			-- แล้วเปิดให้ทุกกลุ่มนั้นชนกันเองชั่วคราว (จำค่าเดิมไว้คืนให้ครบ)
			local groupOfName, targetGroup, touchedGroups = {}, nil, {}
			for _, p in ipairs(target.Character and target.Character:GetDescendants() or {}) do
				if p:IsA("BasePart") then
					groupOfName[p.Name] = p.CollisionGroup
					targetGroup = targetGroup or p.CollisionGroup
				end
			end
			local seenG = {}
			for _, g in pairs(groupOfName) do
				if not seenG[g] then
					seenG[g] = true
					local ok1, was = pcall(function() return PhysicsService:CollisionGroupsAreCollidable(g, g) end)
					if ok1 and not was and pcall(function() PhysicsService:CollisionGroupSetCollidable(g, g, true) end) then
						touchedGroups[#touchedGroups + 1] = g
					end
				end
			end
			local bodyParts, savedCol = {}, {}
			for _, p in ipairs(ch:GetChildren()) do
				if p:IsA("BasePart") then
					bodyParts[#bodyParts + 1] = p
					savedCol[p] = {p.CollisionGroup, p.CanCollide}
					pcall(function() p.CollisionGroup = groupOfName[p.Name] or targetGroup or "Default" end)
				end
			end
			-- ปิดการควบคุมของ Humanoid ระหว่างฟลิ้ง (กันท่าเดิน/ยืน/นั่งมาสู้กับความเร็วที่เราตั้ง)
			local oldPS = hum.PlatformStand
			pcall(function()
				hum.Sit = false
				hum.PlatformStand = true
				hum:ChangeState(Enum.HumanoidStateType.Physics)
			end)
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
			local mode = 1
			local modeStep = math.clamp(seconds / 3, 0.5, 1.2) -- เวลาต่อโหมด: ลองครบ 3 โหมดภายในเวลาที่ตั้ง
			local maxMove = 0 -- ระยะที่เป้าหมายขยับจากจุดเริ่มสูงสุด ใช้ตรวจว่าฟลิ้งติดจริงไหม
			local t0 = os.clock()
			pcall(function()
				while os.clock() - t0 < seconds and token == rt and gui.Parent do
					if not (root.Parent and troot.Parent) then break end
					if thum.Health <= 0 then result = "dead" break end
					local mv = (troot.Position - startPos).Magnitude
					if mv > maxMove then maxMove = mv end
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
					-- โหมดตี: 1 = หมุนทะลุตัว (เดิม) / 2 = พุ่งชนจากหลายทิศด้วยความเร็วปานกลาง / 3 = กระโดดเหยียบจากด้านบน
					-- ถ้าเป้าหมายยังไม่ขยับ จะสลับโหมดทุก ~1 วิ (วนครบ 3 โหมด) ถ้าขยับแล้วจะค้างโหมดที่ได้ผล
					if maxMove < 6 then mode = (math.floor((os.clock() - t0) / modeStep) % 3) + 1 end
					local function hit()
						if not (root.Parent and troot.Parent) then return end
						local tp = troot.Position
						if mode == 1 then
							root.CFrame = CFrame.new(tp) * CFrame.new(offsets[oi] + lead) * CFrame.Angles(math.rad(angle), math.rad(angle * 0.5), 0)
							root.AssemblyLinearVelocity = Vector3.new(9e7, 9e8, 9e7)
							root.AssemblyAngularVelocity = Vector3.new(9e8, 9e8, 9e8)
						elseif mode == 2 then
							local dir = CFrame.Angles(0, math.rad(angle), 0).LookVector
							root.CFrame = CFrame.new(tp - dir * 2.2 + Vector3.new(0, 0.5, 0), tp)
							root.AssemblyLinearVelocity = dir * 4e4 + Vector3.new(0, 2e3, 0)
							root.AssemblyAngularVelocity = Vector3.new(0, 2e4, 0)
						else
							root.CFrame = CFrame.new(tp + Vector3.new(0, 2.6, 0)) * CFrame.Angles(0, math.rad(angle), 0)
							root.AssemblyLinearVelocity = Vector3.new(0, -4e4, 0)
							root.AssemblyAngularVelocity = Vector3.new(1e4, 2e4, 1e4)
						end
					end
					hit()
					RunService.Stepped:Wait()
					hit()
					RunService.Heartbeat:Wait()
				end
			end)

			if result == "time" and maxMove < 6 then result = "blocked" end -- ลองครบ 3 โหมดแล้วเป้าหมายยังไม่ขยับ -- เวลาหมดแล้วเป้าหมายแทบไม่ขยับ = การชนไม่ถูกนับ
			thrust:Destroy()
			for p, sc in pairs(savedCol) do
				if p.Parent then
					pcall(function() p.CollisionGroup = sc[1] end)
					p.CanCollide = sc[2]
				end
			end
			Shared.flinging = false
			for _, g in ipairs(touchedGroups) do
				pcall(function() PhysicsService:CollisionGroupSetCollidable(g, g, false) end) -- คืนเฉพาะกลุ่มที่เราเปิดเอง ตามค่าที่อ่านได้ก่อนเริ่ม
			end
			pcall(function()
				hum.PlatformStand = oldPS
				hum:ChangeState(Enum.HumanoidStateType.GettingUp)
			end)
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
					setStatus("ฟลิ้งไม่ติด: ลองครบ 3 โหมดแล้วเป้าหมายไม่ขยับเลย น่าจะเพราะเครื่องเขาไม่นับการชนกับเรา (เช่นเป็นผีหรืออยู่กลุ่มชนที่ปิดการชนไว้) ซึ่งแก้จากเครื่องเราไม่ได้ ลองเพิ่มเวลาต่อคน หรือเปลี่ยนเป้าหมาย",
						"Fling had no effect: all 3 modes were tried and the target never moved. Their client probably ignores contact with us (ghost / collision group turned off), which cannot be changed from our client. Raise the time per player (4s or more) or pick another target")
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
			nm.Size = UDim2.new(1, -136, 0, 44)
			local b = new("TextButton", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(70, 28), BackgroundColor3 = Color3.fromRGB(32, 32, 32), BackgroundTransparency = 0.15, Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = WHITE, AutoButtonColor = false, ZIndex = 6}, card)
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

		K.section("// กันโดนฟลิ้ง", "// ANTI FLING")
		K.toggle("กันโดนฟลิ้ง (ปิดการชนคนอื่น + กันกระเด็น)", "Anti-fling (no collision with others + velocity guard)", false, function(v) if Shared.antiFling then Shared.antiFling(v) end end)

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
		local gdCache, gdAt = nil, 0
		local function findGunDrop() -- cached: a recursive FindFirstChild over the whole workspace every 0.1 s was a big lag source
			if gdCache and gdCache.Parent then return gdCache end
			if os.clock() - gdAt < 0.6 then return nil end
			gdAt = os.clock()
			gdCache = workspace:FindFirstChild(CFG.GUNDROP, true)
			return gdCache
		end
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

		-- ดูดปืน: ปืนบินมาหาเราเอง ตัวเราไม่ขยับเลย (ไม่วาร์ป)
		-- ปืนถูกตรึงทีละเฟรมตอนบิน (ความเร็วศูนย์ ไม่ตกทะลุพื้น) ไม่แตะการชนของตัวเรา แล้วแตะตัวเราจนได้ปืนหรือหมดเวลา
		-- ถ้าหมดเวลาโดยไม่ได้ปืน: ส่งปืนกลับที่เดิมก่อนค่อยคืนการชน (กันปืนจมตัวแล้วดันเราลอย) ผลฝั่งเซิร์ฟเวอร์ขึ้นกับเกม ยังไม่ได้ทดสอบ
		local pulling = false
		local function pullGun()
			if pulling then return true end
			local d = findGunDrop()
			local part = gunPart(d)
			local _, hum, root = myParts()
			if not (d and part and root and hum) or hum.Health <= 0 then return false end
			pulling = true
			local isModel = d:IsA("Model")
			local homePivot = isModel and d:GetPivot() or part.CFrame
			local saved = {}
			local function collect(x)
				if x:IsA("BasePart") then saved[x] = x.CanCollide end
			end
			collect(d)
			for _, x in ipairs(d:GetDescendants()) do collect(x) end
			for x in pairs(saved) do x.CanCollide = false end
			local function place(cf)
				if isModel then d:PivotTo(cf) else part.CFrame = cf end
				for x in pairs(saved) do
					if x.Parent then
						x.AssemblyLinearVelocity = Vector3.zero
						x.AssemblyAngularVelocity = Vector3.zero
					end
				end
			end
			local t0, lastTouch, conn = os.clock(), 0, nil
			local function finish(gotIt)
				if conn then conn:Disconnect() conn = nil end
				if not gotIt and d.Parent then place(homePivot) end
				for x, c in pairs(saved) do
					if x.Parent then x.CanCollide = c end
				end
				pulling = false
			end
			conn = RunService.Heartbeat:Connect(function(dt)
				local _, h2, r2 = myParts()
				if hasTool(LocalPlayer, CFG.GUN_TOOL) or not part.Parent or not d.Parent then return finish(true) end
				if not (h2 and r2) or h2.Health <= 0 or os.clock() - t0 > 2.5 then return finish(false) end
				local cur = isModel and d:GetPivot() or part.CFrame
				local goal = r2.Position
				local dist = (goal - cur.Position).Magnitude
				local alpha = 1 - (0.6 ^ (dt * 60)) -- same pull speed at any frame rate
				local pos = (dist < 2.5) and goal or cur.Position:Lerp(goal, alpha)
				place(CFrame.new(pos) * cur.Rotation)
				if fti and dist < 6 and os.clock() - lastTouch > 0.1 then
					lastTouch = os.clock()
					pcall(fti, r2, part, 0)
					pcall(fti, r2, part, 1)
				end
			end)
			return true
		end
Shared.pull = pullGun -- hotkey (see Imported)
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
			nm.Size = UDim2.new(1, -146, 0, 44)
			local b = new("TextButton", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(80, 28), BackgroundColor3 = Color3.fromRGB(32, 32, 32), BackgroundTransparency = 0.15, Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = WHITE, AutoButtonColor = false, ZIndex = 6}, card)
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
		K.toggle("แผงโหวตแมพ (แตะรูปแมพ = ไปยืนโหวตอันนั้น)", "Map vote panel (tap a map = go vote)", false, setVotePanel)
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

	-- ===== เล็งปามีดให้แม่นขึ้น (ใช้เฉพาะปุ่มปามีด ปืนยังใช้ Aim.predict เดิม) =====
	-- 1) ความเร็วเป้าหมายคิดจากตำแหน่งจริงย้อนหลัง ~0.2 วิ (AssemblyLinearVelocity ของผู้เล่นอื่นมักนิ่ง/กระตุก)
	-- 2) หาจุดดักหน้าแบบวนซ้ำ (เป้าขยับระหว่างมีดบิน) + ชดเชยปิง + ตกพื้นตามแรงโน้มถ่วงถ้าเป้าลอยอยู่
	-- 3) เลือกคนใกล้สุดที่ไม่มีกำแพงบัง (มีดชนกำแพงเลยดูเหมือนพลาด) ถ้าถูกบังหมดค่อยเอาใกล้สุดตามเดิม
	-- 4) วัดความเร็วมีดจริงจากมีดที่เกมสร้างหลังเราปา (ถ้าเปิดไว้) ค่าเริ่มต้น 100 สตั๊ด/วิยังไม่ได้ยืนยันกับเกมจริง
	Aim.knife = {speed = 100, auto = true, measured = nil, lead = 0, losFirst = true, cooldown = 2.5} -- cooldown 2.5 วิ = ค่าเดา ยังไม่ได้ยืนยันกับเกม ปรับได้ที่สไลเดอร์
	local posHist = setmetatable({}, {__mode = "k"}) -- player -> { {t, position}, ... }
	local lastHist = 0
	onFrame(function(t)
		if t - lastHist < 0.04 then return end -- 25 samples/s is plenty for a 0.2 s velocity window
		lastHist = t
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= LocalPlayer then
				local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				if r then
					local h = posHist[p]
					if not h then h = {} posHist[p] = h end
					h[#h + 1] = {t, r.Position}
					while #h > 2 and t - h[1][1] > 0.3 do table.remove(h, 1) end
				else
					posHist[p] = nil
				end
			end
		end
	end)

	local function histVelocity(tr, tp)
		local h = tp and posHist[tp]
		if h and #h >= 3 then
			local b = h[#h]
			local a = h[1]
			for i = #h - 1, 1, -1 do
				if b[1] - h[i][1] <= 0.2 then a = h[i] else break end
			end
			local dt = b[1] - a[1]
			if dt >= 0.08 then
				local v = (b[2] - a[2]) / dt
				if v.Magnitude < 120 then return v end -- เกินนี้คือวาร์ป/เกิดใหม่ ไม่ใช่การเดิน
			end
		end
		return tr.AssemblyLinearVelocity
	end

	local function losParams()
		local list = {}
		for _, p in ipairs(Players:GetPlayers()) do
			if p.Character then list[#list + 1] = p.Character end
		end
		if workspace.CurrentCamera then list[#list + 1] = workspace.CurrentCamera end
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = list
		rp.IgnoreWater = true
		return rp
	end

	-- เส้น from -> to ไม่มีของที่ชนได้ขวางไหม (ข้ามชิ้นที่ CanCollide = false)
	function Aim.clear(from, to, rp)
		rp = rp or losParams()
		local pos = from
		for _ = 1, 6 do
			local res = workspace:Raycast(pos, to - pos, rp)
			if not res then return true end
			if res.Instance.CanCollide then return false end
			local step = (to - pos).Unit * 0.05
			pos = res.Position + step
			if (to - pos).Magnitude < 0.2 then return true end
		end
		return true
	end

	-- คืน root, humanoid, player, ระยะ ของเป้าที่จะปา
	function Aim.pickKnifeTarget(origin)
		local _, hum, myRoot = myParts()
		if not (hum and myRoot) or hum.Health <= 0 then return nil end
		local list = {}
		for _, p in ipairs(others()) do
			local r, h = playerRoot(p)
			if r then list[#list + 1] = {p = p, r = r, h = h, d = (r.Position - myRoot.Position).Magnitude} end
		end
		if #list == 0 then return nil end
		table.sort(list, function(a, b) return a.d < b.d end)
		if Aim.knife.losFirst then
			local rp = losParams()
			for _, e in ipairs(list) do
				if Aim.clear(origin, e.r.Position, rp) then return e.r, e.h, e.p, e.d end
			end
		end
		local e = list[1]
		return e.r, e.h, e.p, e.d
	end

	-- จุดที่ต้องปาใส่ = ตำแหน่งเป้า ณ ตอนมีดไปถึง คืน aim, เวลาบิน, ความเร็วที่ใช้
	function Aim.knifeLead(tr, tp, origin)
		local cfg = Aim.knife
		local speed = math.max((cfg.auto and cfg.measured) or cfg.speed, 20)
		local v = histVelocity(tr, tp)
		local hum = tp and tp.Character and tp.Character:FindFirstChildOfClass("Humanoid")
		local grounded = hum ~= nil and hum.FloorMaterial ~= Enum.Material.Air
		if grounded then v = Vector3.new(v.X, 0, v.Z) end
		if v.Magnitude > 60 then v = v.Unit * 60 end
		local ping = 0
		pcall(function() ping = LocalPlayer:GetNetworkPing() end)
		local extra = ping + cfg.lead
		local pos, g = tr.Position, workspace.Gravity
		local function at(t)
			local p = pos + v * t
			if not grounded then p = p - Vector3.new(0, 0.5 * g * t * t, 0) end
			return p
		end
		local t = (pos - origin).Magnitude / speed
		for _ = 1, 4 do
			t = math.clamp((at(t) - origin).Magnitude / speed + extra, 0, 0.9)
		end
		local aim = at(t)
		if not grounded then -- ไม่ให้จุดเล็งจมพื้นตอนเป้ากำลังตก
			local hit = workspace:Raycast(pos, Vector3.new(0, -100, 0), losParams())
			if hit and aim.Y < hit.Position.Y + 2.5 then aim = Vector3.new(aim.X, hit.Position.Y + 2.5, aim.Z) end
		end
		return aim, t, speed
	end

	-- ===== เล็งปืนให้แม่น =====
	-- ปืนเป็นแบบยิงโดนทันที (ไม่มีเวลากระสุนบิน) เลยนำเป้าแค่ช่วงปิง + หน่วงการแสดงผล ไม่บวก ระยะ/ความเร็วกระสุน เหมือนของเดิม
	-- ความเร็วเป้าใช้ตำแหน่งจริงย้อนหลัง (histVelocity) ไม่ใช้ AssemblyLinearVelocity ที่นิ่ง/กระตุก เล็งกลางลำตัวเพราะโดนง่ายกว่าหัวตอนเป้าขยับ
	-- (ข้อสมมติเรื่องยิงโดนทันทีและช่วงหน่วง 0.05 วิ ยังไม่ได้ยืนยันกับเกมจริง ปรับความแรงได้ที่สไลเดอร์)
	Aim.gun = {lead = 1, extra = 0.05}
	function Aim.gunPoint(tr, tp)
		local ch = tp and tp.Character
		local part = ch and (ch:FindFirstChild("UpperTorso") or ch:FindFirstChild("Torso"))
		return (part and part.Position) or (tr.Position + Vector3.new(0, 0.5, 0))
	end
	-- คืน (จุดเล็งที่นำแล้ว, จุดกลางลำตัวตอนนี้)
	function Aim.gunLead(tr, tp)
		local base = Aim.gunPoint(tr, tp)
		local v = histVelocity(tr, tp)
		local hum = tp and tp.Character and tp.Character:FindFirstChildOfClass("Humanoid")
		local grounded = hum ~= nil and hum.FloorMaterial ~= Enum.Material.Air
		if grounded then v = Vector3.new(v.X, 0, v.Z) end
		if v.Magnitude > 45 then v = v.Unit * 45 end
		local ping = 0
		pcall(function() ping = LocalPlayer:GetNetworkPing() end)
		local t = math.clamp((ping + Aim.gun.extra) * Aim.gun.lead, 0, 0.5)
		local aim = base + v * t
		if not grounded then aim = aim - Vector3.new(0, 0.5 * workspace.Gravity * t * t, 0) end
		return aim, base
	end

	-- หลังปา: จับมีดที่เกมสร้างขึ้นมาในช่วง 0.9 วิ แล้ววัดความเร็วจริงเก็บเป็นค่าเฉลี่ย
	local function inAnyCharacter(inst)
		local a = inst
		while a and a ~= workspace do
			if Players:GetPlayerFromCharacter(a) then return true end
			a = a.Parent
		end
		return false
	end
	local function looksKnife(nm)
		if Shared.isKnifeName and Shared.isKnifeName(nm) then return true end
		nm = string.lower(nm)
		return string.find(nm, "knife", 1, true) ~= nil or string.find(nm, "dagger", 1, true) ~= nil
	end
	function Aim.calibrate()
		local sentAt = os.clock()
		local conn
		local function stop()
			if conn then conn:Disconnect() conn = nil end
		end
		conn = workspace.DescendantAdded:Connect(function(d)
			if os.clock() - sentAt > 0.9 or not d:IsA("BasePart") then return end
			if not (looksKnife(d.Name) or (d.Parent and d.Parent ~= workspace and looksKnife(d.Parent.Name))) then return end
			if inAnyCharacter(d) or d:FindFirstAncestorOfClass("Backpack") or d:FindFirstAncestorOfClass("Tool") then return end
			if workspace.CurrentCamera and d:IsDescendantOf(workspace.CurrentCamera) then return end
			stop()
			task.spawn(function()
				local p0, t0 = d.Position, os.clock()
				task.wait(0.12)
				if not d.Parent then return end
				local sp = (d.Position - p0).Magnitude / math.max(os.clock() - t0, 0.001)
				if sp > 40 and sp < 400 then -- นอกช่วงนี้คือของนิ่ง/วาร์ป ไม่ใช่มีดบิน
					local cfg = Aim.knife
					cfg.measured = cfg.measured and (cfg.measured * 0.6 + sp * 0.4) or sp
				end
			end)
		end)
		task.delay(0.9, stop)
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
		K.section("// ฆ่านายอำเภอ", "// KILL SHERIFF")
		K.buttons({{"ฆ่านายอำเภอ (ดึงมาหน้าเรา)", "Kill sheriff (pull in front of you)", function() if Shared.killSheriff then Shared.killSheriff() end end}})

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
			-- คูลดาวน์เท่ามีดจริง: อ่านจาก Attribute/ค่าตัวเลขใต้มีด (Cooldown/Delay) ถ้ามี ไม่งั้นใช้ค่าจากสไลเดอร์
			local cd = Aim.knife.cooldown
			local held = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild(CFG.KNIFE_TOOL)
			if held then
				for _, nm in ipairs({"Cooldown", "ThrowCooldown", "Delay"}) do
					local a = held:GetAttribute(nm)
					local v = held:FindFirstChild(nm, true)
					if type(a) == "number" and a > 0 then cd = a break end
					if v and v:IsA("NumberValue") and v.Value > 0 then cd = v.Value break end
				end
			end
			if os.clock() - lastThrow < cd then
				-- กดซ้ำระหว่างคูลดาวน์: ไม่ปา แต่บอกว่าต้องรออีกกี่วินาที (ออโต้ปาเงียบ ๆ ไม่เด้ง)
				if not silent then
					local left = cd - (os.clock() - lastThrow)
					toast(string.format("คูลดาวน์ รออีก %.1f วิ", left), string.format("Cooldown: %.1f s left", left))
				end
				return
			end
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
			local _, hum, root = myParts()
			if not (hum and root) or hum.Health <= 0 then return end
			local handOrigin = root.Position + Vector3.new(0, 1, 0)
			local tr, _, tp = Aim.pickKnifeTarget(handOrigin)
			if not tr then
				if not silent then toast("ไม่มีเป้าหมาย", "No targets") end
				return
			end
			lastThrow = os.clock()
			local aim = Aim.knifeLead(tr, tp, handOrigin) -- จุดที่เป้าจะอยู่ตอนมีดไปถึง
			local dir = aim - root.Position
			dir = (dir.Magnitude > 0.1) and dir.Unit or root.CFrame.LookVector
			local origin = handOrigin
			if pierce then
				origin = aim - dir * 3 -- จุดปล่อยติดเป้าหมาย ไม่มีกำแพงคั่นระหว่างทาง
			end
Shared.lastThrowAt = os.clock() -- สกินมีดใช้ดูว่ามีดที่เพิ่งโผล่เป็นของเรา
			if Shared.knifeSkin then pcall(Shared.knifeSkin.playSound, "throw") end -- เสียงของโมเดลสกิน (ถ้ามี)
			if Aim.knife.auto then Aim.calibrate() end
			local ok, how = Aim.fire(tool, "knife", origin, aim)
			if not ok then lastThrow = 0 end -- ปาไม่ออก ไม่นับคูลดาวน์
			if ok then
				if Shared.onThrow then pcall(Shared.onThrow, root.Position + Vector3.new(0, 1, 0), aim, tp) end
				if not silent then
					toast("ปามีดใส่ " .. tp.DisplayName .. " (" .. how .. ")", "Threw at " .. tp.DisplayName .. " (" .. how .. ")")
				end
			end
		end

		Shared.throw = function() task.spawn(throwAtNearest) end -- hotkey (see Imported)
		local fgui = nil
		local function setFloatBtn(v)
			if fgui then fgui:Destroy() fgui = nil end
			if not v then return end
			fgui = new("ScreenGui", {Name = "GUINO1_KNIFEBTN", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 50, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}, nil)
			local okH = pcall(function() fgui.Parent = gethui() end)
			if not okH or not fgui.Parent then fgui.Parent = LocalPlayer:WaitForChild("PlayerGui") end
mkFloatBtn(fgui, -14, "Murderer", function() task.spawn(throwAtNearest) end, "THROW", 16184391378)
		end

		K.section("// ปามีด", "// KNIFE THROW")
		K.toggle("ปุ่มลอย (ขวาจอ) กดแล้วปามีดใส่คนใกล้สุด", "Floating button (right side): throw at nearest", false, setFloatBtn)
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

		-- ตั้งค่าความแม่น
		K.slider("คูลดาวน์ปามีด (วินาที) ให้เท่ามีดจริง", "Throw cooldown (s) - match the real knife", 0.5, 6, Aim.knife.cooldown, function(v) return string.format("%.1f s", v) end, function(v) Aim.knife.cooldown = v end)
		K.slider("ความเร็วมีด (สตั๊ด/วิ) ใช้คำนวณดักหน้า", "Knife speed (studs/s) used for the lead", 40, 300, Aim.knife.speed, function(v) return string.format("%.0f", v) end, function(v) Aim.knife.speed = v end)
		K.toggle("ใช้ความเร็วที่วัดจากมีดที่ปาจริง", "Use speed measured from your real throws", true, function(v) Aim.knife.auto = v end)
		K.slider("ชดเชยดีเลย์เพิ่ม (มิลลิวินาที)", "Extra latency compensation (ms)", 0, 300, 0, function(v) return string.format("%.0f ms", v) end, function(v) Aim.knife.lead = v / 1000 end)
		K.toggle("เลือกคนที่ไม่มีกำแพงบังก่อน", "Prefer targets with a clear line", true, function(v) Aim.knife.losFirst = v end)
		local setSpeedInfo = K.status("-", "-")
		onSample(function()
			local m = Aim.knife.measured
			if m then
				setSpeedInfo(string.format("ความเร็วมีดที่วัดได้: %.0f สตั๊ด/วิ", m), string.format("Measured knife speed: %.0f studs/s", m))
			else
				setSpeedInfo("ยังไม่ได้วัดความเร็วมีด (ปาจริงสักครั้ง) ตอนนี้ใช้ค่าจากสไลเดอร์", "Knife speed not measured yet (throw once); using the slider value")
			end
		end)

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
	-- ===================== สกินปืนหลอก (ดำ + หลุมดำ) และปุ่มล็อก + จุดสีรุ้ง =====================
	-- ทั้งหมดเป็นภาพในเครื่องเรา (เปลี่ยนสี/ผิวของปืนที่ติดตัว + สร้าง Part ใน Camera) เซิร์ฟเวอร์และคนอื่นไม่เห็น
	-- สกิน: ถอด SurfaceAppearance/Texture ของปืนออกชั่วคราว ทาดำ แล้วใส่หลุมดำ (แกนดำ + วงแหวนขาวส่ายหมุน + ประกายไหลเข้าหาแกน) ที่ปากกระบอก
	-- ปุ่มล็อก: เหมือนปุ่มกุญแจในคลิป วงกลมดำ ไอคอนกุญแจ จุดเล็งสีรุ้ง กดแล้วตัวละครหันตามกล้องตลอด (เหมือน Shift Lock) ลากย้ายปุ่มได้
	local GunSkin = {on = false, rows = {}}
	local LockUI = {btnOn = false, locked = false, dotAlways = false, rows = {}}
	do
		local BLACKC = Color3.new(0, 0, 0)
		local RAINBOW = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 60, 60)), ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 220, 60)),
			ColorSequenceKeypoint.new(0.34, Color3.fromRGB(80, 255, 90)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(60, 240, 255)),
			ColorSequenceKeypoint.new(0.67, Color3.fromRGB(70, 90, 255)), ColorSequenceKeypoint.new(0.84, Color3.fromRGB(230, 70, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 60, 60)),
		})
		local function uiParent(g)
			local ok = pcall(function() g.Parent = gethui() end)
			if not ok or not g.Parent then g.Parent = LocalPlayer:WaitForChild("PlayerGui") end
		end

		-- ---------- สกินปืน ----------
		local skinned, effects, actConns = {}, {}, {}
		local token, pulseT = 0, -10

		local function isGunTool(t)
			return t:IsA("Tool") and (t.Name == CFG.GUN_TOOL or t:GetAttribute("IsGun") == true)
		end
		-- ชิ้นส่วนปืนทั้งหมดที่ควรทาดำ + Handle ของปืนที่ถืออยู่ (ไว้ใส่หลุมดำ)
		local function gunParts()
			local list, held, tools = {}, {}, {}
			local function addTool(t, isHeld)
				for _, d in ipairs(t:GetDescendants()) do
					if d:IsA("BasePart") then list[#list + 1] = d end
				end
				local h = t:FindFirstChild("Handle")
				if isHeld and h and h:IsA("BasePart") then
					held[#held + 1] = h
					tools[#tools + 1] = t
				end
			end
			local ch = LocalPlayer.Character
			if ch then
				for _, t in ipairs(ch:GetChildren()) do
					if isGunTool(t) then addTool(t, true) end
				end
				-- ปืนที่ติดตัวตอนไม่ได้ถือ: ObjectValue DisplayRefGun ชี้ไปที่ GunDisplay ใน Workspace.WeaponDisplays (จากดัมพ์)
				local ref = ch:FindFirstChild("DisplayRefGun")
				local rv = ref and ref:IsA("ObjectValue") and ref.Value
				if rv then
					if rv:IsA("BasePart") then list[#list + 1] = rv end
					for _, d in ipairs(rv:GetDescendants()) do
						if d:IsA("BasePart") then list[#list + 1] = d end
					end
				end
			end
			local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
			if bp then
				for _, t in ipairs(bp:GetChildren()) do
					if isGunTool(t) then addTool(t, false) end
				end
			end
			return list, held, tools
		end

		local function skinPart(p)
			if skinned[p] then return end
			local rec = {color = p.Color, mat = p.Material, refl = p.Reflectance, sa = {}, sm = {}}
			if p:IsA("MeshPart") then rec.tex = p.TextureID end
			for _, c in ipairs(p:GetChildren()) do
				if c:IsA("SurfaceAppearance") then
					rec.sa[#rec.sa + 1] = c
				elseif c:IsA("SpecialMesh") then
					rec.sm[#rec.sm + 1] = {c, c.TextureId}
				end
			end
			for _, c in ipairs(rec.sa) do c.Parent = nil end -- ถอดออกชั่วคราว (เก็บไว้คืนตอนปิด)
			for _, e in ipairs(rec.sm) do pcall(function() e[1].TextureId = "" end) end
			pcall(function()
				p.Color = BLACKC
				p.Material = Enum.Material.SmoothPlastic
				p.Reflectance = 0.04
				if rec.tex ~= nil then p.TextureID = "" end
			end)
			skinned[p] = rec
			p.Destroying:Once(function() skinned[p] = nil end)
		end
		local function unskinPart(p, rec)
			if not p.Parent then return end
			pcall(function()
				p.Color = rec.color
				p.Material = rec.mat
				p.Reflectance = rec.refl
				if rec.tex ~= nil then p.TextureID = rec.tex end
			end)
			for _, c in ipairs(rec.sa) do c.Parent = p end
			for _, e in ipairs(rec.sm) do pcall(function() e[1].TextureId = e[2] end) end
		end

		-- จุดปากกระบอก: จากดัมพ์ ปืนมี GunRaycastAttachment1 (ลูกของ GunServer) ยังไม่ยืนยันว่าตรงปากกระบอกจริง
		-- ถ้า Attachment ไม่ได้อยู่บนชิ้นส่วน ใช้ค่าของมันเป็นออฟเซ็ตจาก Handle / ถ้าไม่มีเลยใช้ปลายด้านยาวของ Handle
		local function muzzleFn(h)
			local tool = h.Parent
			local att = tool and tool:FindFirstChild("GunRaycastAttachment1", true)
			local base
			if att and att:IsA("Attachment") then
				if att.Parent and att.Parent:IsA("BasePart") then
					base = function() return att.WorldCFrame end
				else
					base = function() return h.CFrame * att.CFrame end
				end
			else
				local sz = h.Size
				local off = (sz.X >= sz.Z) and CFrame.new(sz.X / 2, 0, 0) or CFrame.new(0, 0, -sz.Z / 2)
				base = function() return h.CFrame * off end
			end
			return function() -- the gun skin's own barrel tip wins while a skin is showing
				local gs = Shared.gunSkin
				local tp = gs and gs.tipPos and gs.tipPos()
				if tp then return CFrame.new(tp) * h.CFrame.Rotation end
				return base()
			end
		end

		local function makeFx(h)
			if effects[h] then return end
			local folder = Instance.new("Folder")
			folder.Name = "GUINO1_BlackHole"
			local function part(shape, size, color, mat, tr)
				return new("Part", {Shape = shape, Size = size, Color = color, Material = mat, Transparency = tr, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Massless = true}, folder)
			end
			local core = part(Enum.PartType.Ball, Vector3.new(0.42, 0.42, 0.42), BLACKC, Enum.Material.SmoothPlastic, 0)
			local d1 = part(Enum.PartType.Cylinder, Vector3.new(0.03, 1.3, 1.3), WHITE, Enum.Material.Neon, 0.35)
			local d2 = part(Enum.PartType.Cylinder, Vector3.new(0.03, 1.8, 1.8), Color3.fromRGB(190, 190, 190), Enum.Material.Neon, 0.65)
			local field = part(Enum.PartType.Ball, Vector3.new(2, 2, 2), WHITE, Enum.Material.SmoothPlastic, 1)
			local em = new("ParticleEmitter", {
				Rate = 55, Lifetime = NumberRange.new(0.5, 0.8), Speed = NumberRange.new(1.4, 2.2),
				Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.14), NumberSequenceKeypoint.new(1, 0)}),
				Color = ColorSequence.new(WHITE, Color3.fromRGB(120, 120, 120)), LightEmission = 0.5,
				Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1)}),
				LockedToPart = false,
			}, field)
			pcall(function() -- ปล่อยจากผิวทรงกลมเข้าหาแกนกลาง (ถ้าเครื่องไม่รองรับ จะเป็นประกายกระจายแทน)
				em.Shape = Enum.ParticleEmitterShape.Sphere
				em.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
				em.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
			end)
			effects[h] = {folder = folder, core = core, d1 = d1, d2 = d2, field = field, em = em, mz = muzzleFn(h)}
		end

		local function stepFx(t)
			local cm = workspace.CurrentCamera
			local ch = LocalPlayer.Character
			for h, f in pairs(effects) do
				if not h.Parent then
					f.folder:Destroy()
					effects[h] = nil
				elseif ch and cm and h:IsDescendantOf(ch) then
					if f.folder.Parent ~= cm then f.folder.Parent = cm end
					local base = f.mz()
					local sc = 1 + 0.9 * math.clamp(1 - (t - pulseT) / 0.4, 0, 1) -- ตอนยิง: แกนและวงแหวนพองขึ้นแวบหนึ่ง
					f.core.Size = Vector3.new(0.42, 0.42, 0.42) * sc
					f.core.CFrame = base
					f.field.CFrame = base
					f.d1.Size = Vector3.new(0.03, 1.3 * sc, 1.3 * sc)
					f.d2.Size = Vector3.new(0.03, 1.8 * sc, 1.8 * sc)
					local sp = t * 3.2
					f.d1.CFrame = base * CFrame.Angles(0, sp, 0) * CFrame.Angles(math.rad(25), 0, 0) * CFrame.Angles(0, 0, math.pi / 2)
					f.d2.CFrame = base * CFrame.Angles(0, -sp * 0.6, 0) * CFrame.Angles(math.rad(-35), 0, 0) * CFrame.Angles(0, 0, math.pi / 2)
				elseif f.folder.Parent then
					f.folder.Parent = nil -- ปืนไม่ได้ถืออยู่: ซ่อนหลุมดำ
				end
			end
		end

		local function scan()
			local list, held, tools = gunParts()
			for _, p in ipairs(list) do skinPart(p) end
			for _, h in ipairs(held) do makeFx(h) end
			for _, t in ipairs(tools) do
				if not actConns[t] then
					actConns[t] = t.Activated:Connect(function()
						pulseT = os.clock()
						for _, f in pairs(effects) do pcall(function() f.em:Emit(22) end) end
					end)
					t.Destroying:Once(function()
						if actConns[t] then actConns[t]:Disconnect() actConns[t] = nil end
					end)
				end
			end
		end

		function GunSkin.set(v)
			v = (v == true)
			if GunSkin.on == v then return end
			GunSkin.on = v
			token = token + 1
			if v then
				local my = token
				task.spawn(function()
					while GunSkin.on and token == my and gui.Parent do
						pcall(scan)
						task.wait(0.4)
					end
				end)
			else
				for p, rec in pairs(skinned) do unskinPart(p, rec) end
				skinned = {}
				for _, f in pairs(effects) do f.folder:Destroy() end
				effects = {}
				for _, c in pairs(actConns) do c:Disconnect() end
				actConns = {}
			end
			for _, r in ipairs(GunSkin.rows) do pcall(r.set, v) end -- สวิตช์ในหมวดอื่นตามกัน
		end

		-- ---------- ปุ่มล็อก + จุดสีรุ้ง ----------
		local lockGui, dotGui, lockConns = nil, nil, {}
		local lockPos = nil -- ตำแหน่งที่ลากไปไว้ (จำไว้ตอนสร้างปุ่มใหม่)
		local origAuto = nil
		local btnParts = {}  -- {ring, grad, dot, icLocked, icOpen}
		local dotFrame = nil

		local function refreshLockVisual()
			local bp = btnParts
			if not (bp.ring and bp.ring.Parent) then return end
			local on = LockUI.locked
			bp.grad.Enabled = on
			bp.ring.Color = on and WHITE or Color3.fromRGB(150, 150, 150)
			bp.icLocked.root.Visible = on
			bp.icOpen.root.Visible = not on
		end

		local function refreshDot()
			local want = LockUI.locked or LockUI.dotAlways
			if want and not dotGui then
				dotGui = new("ScreenGui", {Name = "GUINO1_RAINBOWDOT", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 49, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}, nil)
				uiParent(dotGui)
				dotFrame = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 10}, dotGui)
				corner(dotFrame, 4)
				stroke(dotFrame, BLACKC, 0.2, 1.5)
			elseif not want and dotGui then
				dotGui:Destroy()
				dotGui, dotFrame = nil, nil
			end
		end

		local function applyLock(v)
			v = (v == true)
			LockUI.locked = v
			local _, hum = myParts()
			if v then
				if hum and origAuto == nil then origAuto = hum.AutoRotate end
			else
				if hum and origAuto ~= nil then
					hum.AutoRotate = origAuto
					hum.CameraOffset = Vector3.zero
				end
				origAuto = nil
			end
			refreshLockVisual()
			refreshDot()
		end

		local function buildBtn()
			for _, c in ipairs(lockConns) do c:Disconnect() end
			lockConns = {}
			if lockGui then lockGui:Destroy() lockGui = nil end
			btnParts = {}
			if not LockUI.btnOn then return end
			lockGui = new("ScreenGui", {Name = "GUINO1_LOCKBTN", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 53, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}, nil)
			uiParent(lockGui)
			local S = 58
			local b = new("TextButton", {AnchorPoint = Vector2.new(0.5, 0.5), Position = lockPos or UDim2.new(1, -45, 0.5, -150), Size = UDim2.fromOffset(S, S), BackgroundColor3 = Color3.fromRGB(10, 10, 10), BackgroundTransparency = 0.05, Text = "", AutoButtonColor = false, ZIndex = 10}, lockGui)
			corner(b, 1000)
			local ring = new("UIStroke", {Color = Color3.fromRGB(150, 150, 150), Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, b)
			local grad = new("UIGradient", {Color = RAINBOW, Enabled = false}, ring)
			local icLocked = makeIcon(b, "Lock", UDim2.new(0.5, -15, 0.5, -17), 30, "lock")
			local icOpen = makeIcon(b, "Unlock", UDim2.new(0.5, -15, 0.5, -17), 30, "lock-open")
			icLocked.on, icOpen.on = true, true
			icLocked.img.ImageColor3, icOpen.img.ImageColor3 = WHITE, WHITE
			-- จุดเล็งมุมขวาล่างของกุญแจ (วงขาวเล็ก + จุดสีรุ้งตรงกลาง) เหมือนปุ่มในคลิป
			local ret = new("Frame", {Position = UDim2.fromOffset(S - 27, S - 27), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = Color3.fromRGB(10, 10, 10), BorderSizePixel = 0, ZIndex = 12}, b)
			corner(ret, 8)
			stroke(ret, WHITE, 0.15, 1.5)
			local dot = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(7, 7), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 13}, ret)
			corner(dot, 4)
			btnParts = {ring = ring, grad = grad, dot = dot, icLocked = icLocked, icOpen = icOpen}
			refreshLockVisual()

			local dragging, moved, startIn, startPos = false, false, nil, nil
			lockConns[#lockConns + 1] = b.InputBegan:Connect(function(i)
				if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
					dragging, moved = true, false
					startIn = Vector2.new(i.Position.X, i.Position.Y)
					startPos = b.AbsolutePosition + b.AbsoluteSize / 2
				end
			end)
			lockConns[#lockConns + 1] = UIS.InputChanged:Connect(function(i)
				if not dragging then return end
				if i.UserInputType ~= Enum.UserInputType.MouseMovement and i.UserInputType ~= Enum.UserInputType.Touch then return end
				local d = Vector2.new(i.Position.X, i.Position.Y) - startIn
				if d.Magnitude > 8 then moved = true end
				if moved then
					local p = startPos + d
					b.Position = UDim2.fromOffset(p.X, p.Y)
					lockPos = b.Position
				end
			end)
			lockConns[#lockConns + 1] = UIS.InputEnded:Connect(function(i)
				if not dragging then return end
				if i.UserInputType ~= Enum.UserInputType.MouseButton1 and i.UserInputType ~= Enum.UserInputType.Touch then return end
				dragging = false
				if moved then return end
				sfx("click", nil, 1.6)
				ripple(b, S, S, 10)
				tw(b, 0.08, {Size = UDim2.fromOffset(S - 8, S - 8)})
				task.delay(0.08, function() if b.Parent then tw(b, 0.12, {Size = UDim2.fromOffset(S, S)}, Enum.EasingStyle.Back) end end)
				applyLock(not LockUI.locked)
				toast(LockUI.locked and "ล็อกแล้ว: ตัวหันตามกล้อง" or "ปลดล็อกแล้ว", LockUI.locked and "Locked: character faces the camera" or "Unlocked")
			end)
		end

		function LockUI.setButton(v)
			v = (v == true)
			if LockUI.btnOn == v then return end
			LockUI.btnOn = v
			buildBtn()
			if not v then applyLock(false) end -- ซ่อนปุ่ม = ปลดล็อกด้วย ไม่ให้ค้างโดยไม่มีปุ่มกด
			for _, r in ipairs(LockUI.rows) do pcall(r.set, v) end
		end
		function LockUI.setDot(v)
			v = (v == true)
			if LockUI.dotAlways == v then return end
			LockUI.dotAlways = v
			refreshDot()
			for _, r in ipairs(LockUI.dotRows or {}) do pcall(r.set, v) end
		end

		-- ---------- ลูปเฟรม: หลุมดำ / หันตามกล้อง / สีรุ้ง ----------
		local rs = RunService.RenderStepped:Connect(function()
			local t = os.clock()
			if next(effects) then stepFx(t) end
			if LockUI.locked then
				local ch, hum, root = myParts()
				local cm = workspace.CurrentCamera
				if ch and hum and root and cm and hum.Health > 0 and not Shared.flinging and not hum.PlatformStand then
					if hum.AutoRotate then hum.AutoRotate = false end
					if not hum.Sit then
						local look = cm.CFrame.LookVector
						local flat = Vector3.new(look.X, 0, look.Z)
						if flat.Magnitude > 0.01 then root.CFrame = CFrame.new(root.Position, root.Position + flat) end
					end
					local head = ch:FindFirstChild("Head")
					local third = head and (cm.CFrame.Position - head.Position).Magnitude > 2
					hum.CameraOffset = hum.CameraOffset:Lerp(third and Vector3.new(1.7, 0.2, 0) or Vector3.zero, 0.2)
				end
			end
			if dotFrame or btnParts.dot then
				local col = Color3.fromHSV((t * 0.35) % 1, 1, 1)
				if dotFrame then dotFrame.BackgroundColor3 = col end
				if btnParts.dot and btnParts.dot.Parent then
					btnParts.dot.BackgroundColor3 = LockUI.locked and col or Color3.fromRGB(170, 170, 170)
					btnParts.grad.Rotation = (t * 120) % 360
				end
			end
		end)

		onCleanup(function()
			rs:Disconnect()
			pcall(GunSkin.set, false)
			LockUI.btnOn = false
			LockUI.dotAlways = false
			for _, c in ipairs(lockConns) do c:Disconnect() end
			lockConns = {}
			if lockGui then lockGui:Destroy() lockGui = nil end
			applyLock(false)
			if dotGui then dotGui:Destroy() dotGui = nil end
		end)
	end

	-- สวิตช์ชุดเดียวกันโผล่ทั้งหมวดนายอำเภอและเอฟเฟค (สถานะเดียวกัน กดที่ไหนอีกที่ตามกัน)
	local function addSkinRows(K, lockOnly) -- lockOnly = true: ไม่แสดงสกินปืน (ใช้ในหมวดนายอำเภอ)
		LockUI.dotRows = LockUI.dotRows or {}
		if lockOnly then
			K.section("// ปุ่มล็อก", "// LOCK BUTTON")
		else
			K.section("// สกินปืนหลอก + ปุ่มล็อก", "// FAKE GUN SKIN + LOCK BUTTON")
			GunSkin.rows[#GunSkin.rows + 1] = K.toggle("สกินปืนหลอก: ปืนสีดำ + หลุมดำหมุนที่ปากกระบอก (เห็นแค่เรา)", "Fake gun skin: black gun + spinning black hole at the muzzle (only you see it)", GunSkin.on, function(v) GunSkin.set(v) end)
		end
		LockUI.rows[#LockUI.rows + 1] = K.toggle("ปุ่มล็อก (ตัวหันตามกล้อง) + จุดสีรุ้ง ลากย้ายได้", "Lock button (face the camera) + rainbow dot, draggable", LockUI.btnOn, function(v) LockUI.setButton(v) end)
		LockUI.dotRows[#LockUI.dotRows + 1] = K.toggle("จุดสีรุ้งกลางจอ (เปิดตลอด)", "Rainbow center dot (always on)", LockUI.dotAlways, function(v) LockUI.setDot(v) end)
		if lockOnly then
			K.status("ปุ่มล็อกใช้หมุนตัวตามกล้อง (ไม่ล็อกเมาส์ จะได้กดเมนูได้)",
				"The lock button turns the character to the camera (it does not lock the mouse, so the menu stays clickable)", 70)
		else
			K.status("สกินกับหลุมดำเป็นภาพในเครื่องเราเท่านั้น คนอื่นยังเห็นปืนเดิม จุดปากกระบอกใช้ GunRaycastAttachment1 จากดัมพ์ ยังไม่ได้ยืนยันกับเกมจริง ปุ่มล็อกใช้หมุนตัวตามกล้อง (ไม่ล็อกเมาส์ จะได้กดเมนูได้)",
				"The skin and black hole are visual on your client only; others still see the normal gun. The muzzle uses GunRaycastAttachment1 from the dump, not verified in the live game. The lock button turns the character to the camera (it does not lock the mouse, so the menu stays clickable)", 70)
		end
	end

	local function buildSheriff()
		local K = makeKit(Pages.sheriff)
		local busy = false
		local autoTok = 0
		local aimOn = false
		local aimRate = 12 -- ความเร็วล็อค (ต่อวินาที) ยิ่งมากยิ่งล็อคเร็ว
		local AIM_NAME = "GUINO1_AimLock"

		local gdCache, gdAt = nil, 0
		local function findGunDrop() -- cached: a recursive FindFirstChild over the whole workspace every 0.1 s was a big lag source
			if gdCache and gdCache.Parent then return gdCache end
			if os.clock() - gdAt < 0.6 then return nil end
			gdAt = os.clock()
			gdCache = workspace:FindFirstChild(CFG.GUNDROP, true)
			return gdCache
		end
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
		local SHOT_GAP = 0.1 -- ความเร็วยิง: เว้นอย่างน้อย 0.1 วิต่อนัด (เซิร์ฟเวอร์ของเกมอาจมีคูลดาวน์เองที่เราเปลี่ยนไม่ได้)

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

		-- ยิงทะลุ: จุดยืนชั่วคราวข้างเป้า ที่ไม่มีกำแพงคั่นทั้งระหว่างเป้า-จุดนั้น และจุดนั้น-หัวเป้า (เลือกจุดที่ใกล้เราสุด) หาไม่ได้ = nil
		local function openSpot(tr, aim, from)
			local best, bestD
			local c0 = tr.Position
			local head = tr.Parent and tr.Parent:FindFirstChild("Head")
			local headPos = head and head.Position or (c0 + Vector3.new(0, 1.5, 0))
			local rp = losParams()
			local op = OverlapParams.new()
			op.FilterType = Enum.RaycastFilterType.Exclude
			op.FilterDescendantsInstances = rp.FilterDescendantsInstances
			for _, r in ipairs({3.5, 6}) do
				for i = 0, 11 do
					local ang = i * math.pi / 6
					local c = c0 + Vector3.new(math.cos(ang) * r, 0, math.sin(ang) * r)
					-- must have floor under it (do not warp into the void) and no solid part around the body
					local down = workspace:Raycast(c + Vector3.new(0, 3, 0), Vector3.new(0, -14, 0), rp)
					if down then
						local pos = Vector3.new(c.X, down.Position.Y + 3, c.Z)
						local eye = pos + Vector3.new(0, 1.5, 0)
						local solid = false
						for _, part in ipairs(workspace:GetPartBoundsInRadius(pos, 1.8, op)) do
							if part.CanCollide then solid = true break end
						end
						-- clear to the aim point AND to the head, so a small lead error still lands
						if not solid and Aim.clear(eye, aim, rp) and Aim.clear(eye, headPos, rp) then
							local dd = (pos - from).Magnitude
							if not bestD or dd < bestD then best, bestD = pos, dd end
						end
					end
				end
			end
			return best and CFrame.new(best, Vector3.new(c0.X, best.Y, c0.Z))
		end

		-- ยิงหนึ่งนัด คืน true ถ้าส่งคำสั่งยิงแล้ว (ผลจริงขึ้นกับเซิร์ฟเวอร์)
		local function shootNearest(silent)
			if os.clock() - lastShot < SHOT_GAP then return false end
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
			local origin = myRoot.Position + Vector3.new(0, 1.5, 0)
			local aim, aimBase = Aim.gunLead(tr, tp)
			if not silentAim then aim = aimBase end
			-- ยิงทะลุ: ShootGun ไม่ได้ส่งจุดเริ่มกระสุน เซิร์ฟเวอร์ยิงจากตัวเรา การขยับ origin ฝั่งเราเลยไม่มีผล (ของเดิมพังตรงนี้)
			-- วิธีใหม่: ถ้ามีกำแพงคั่น วาร์ปไปจุดข้างเป้าที่ยิงถึง รอให้เซิร์ฟเวอร์เห็นตำแหน่ง ยิง แล้ววาร์ปกลับ
			-- วิธีของ RVX: ถ้ามีรีโมท Shoot บนปืน ยิงด้วยจุดเริ่มกระสุนที่ติดหลังตัวเป้า (3 นัด: ตรง/สูง 1/ต่ำ 1) ไม่ต้องวาร์ป
			local rvxRemote = wallbang and tool:FindFirstChild("Shoot")
			if rvxRemote and not (rvxRemote:IsA("RemoteEvent")) then rvxRemote = nil end
			local useRvx = rvxRemote and not Aim.clear(origin, aim)
			local spot
			if wallbang and not useRvx and not Aim.clear(origin, aim) then spot = openSpot(tr, aim, myRoot.Position) end
			-- ห้ามยิงถ้ามีคนที่ไม่ใช่ฆาตกรยืนขวางเส้นยิง (กันกระสุนโดนคนดี)
			if safeShoot and Aim.blockedByInnocent(origin, aim, tp) then
				lastShot = 0
				if not silent then toast("มีคนดีขวางเส้นยิง ไม่ยิง", "Innocent in the line of fire, not shooting") end
				return false
			end
			if not silentAim then
				pcall(function() myRoot.CFrame = CFrame.lookAt(myRoot.Position, Vector3.new(aim.X, myRoot.Position.Y, aim.Z)) end)
			end
			local ok, how
			if useRvx then
				local back = -tr.CFrame.LookVector * 3
				local fired = 0
				for _, dy in ipairs({0, 1, -1}) do
					local pos = aim + Vector3.new(0, dy, 0)
					if pcall(function() rvxRemote:FireServer(CFrame.new(pos + back, pos), CFrame.new(pos)) end) then fired += 1 end
				end
				ok, how = fired > 0, "wallbang RVX"
			elseif spot then
				local home = myRoot.CFrame
				local okc, fired, name = pcall(function()
					warpCF(spot)
					local ping = 0
					pcall(function() ping = LocalPlayer:GetNetworkPing() end)
					task.wait(math.clamp(ping * 2 + 0.08, 0.12, 0.5)) -- ให้เซิร์ฟเวอร์เห็นตำแหน่งใหม่ก่อนยิง
					local o2 = spot.Position + Vector3.new(0, 1.5, 0)
					local a2, b2 = Aim.gunLead(tr, tp) -- re-aim after the wait: the target moved while we warped
					if not silentAim then a2 = b2 end
					if not Aim.clear(o2, a2) then return false, "blocked" end -- the line closed while we waited: do not fire into the wall
					aim, origin = a2, o2
					return Aim.fire(tool, "gun", o2, a2)
				end)
				local pg = 0
				pcall(function() pg = LocalPlayer:GetNetworkPing() end)
				task.wait(math.clamp(pg * 1.5 + 0.08, 0.12, 0.45)) -- stay put until the server has had time to take the shot
				warpCF(home) -- กลับเสมอ แม้ยิงพลาด/เกิดข้อผิดพลาด
				ok, how = okc and fired, (okc and name) or "wallbang"
			else
				ok, how = Aim.fire(tool, "gun", origin, aim)
			end
			if ok then
if Shared.onShoot then pcall(Shared.onShoot, origin, aim, tp) end
				if Shared.gunSkin then pcall(Shared.gunSkin.playSound, "shoot") end -- เสียงของโมเดลสกิน (ถ้ามี)
				if not silent then
					toast("ยิงใส่ " .. tp.DisplayName .. " (" .. how .. ")", "Shot at " .. tp.DisplayName .. " (" .. how .. ")")
				end
			end
			return ok
		end

Shared.shoot = function() task.spawn(shootNearest) end -- hotkey (see Imported)
		local function setShootBtn(v)
			if shootFgui then shootFgui:Destroy() shootFgui = nil end
			if not v then return end
			shootFgui = new("ScreenGui", {Name = "GUINO1_SHOOTBTN", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 51, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}, nil)
			local okSH = pcall(function() shootFgui.Parent = gethui() end)
			if not okSH or not shootFgui.Parent then shootFgui.Parent = LocalPlayer:WaitForChild("PlayerGui") end
local holdId, repeated = 0, false
			local shootBtn = mkFloatBtn(shootFgui, -90, "Sheriff", function()
				if repeated then repeated = false return end -- ถือค้างยิงรัวไปแล้ว ไม่ต้องยิงซ้ำตอนปล่อย
				task.spawn(shootNearest)
			end, "SHOOT", 85299300254304)
			shootBtn.MouseButton1Down:Connect(function() -- แตะ = 1 นัด / กดค้าง > 0.18 วิ = ยิงทุก SHOT_GAP (0.1 วิ) จนปล่อย
				holdId = holdId + 1
				local my = holdId
				repeated = false
				task.delay(0.18, function()
					if holdId ~= my then return end
					repeated = true
					while holdId == my and shootFgui and shootFgui.Parent do
						pcall(shootNearest, true)
						task.wait(SHOT_GAP)
					end
				end)
			end)
			shootBtn.MouseButton1Up:Connect(function() holdId = holdId + 1 end)
			shootBtn.MouseLeave:Connect(function() holdId = holdId + 1 end)
		end

		K.section("// ยิงฆาตกร", "// SHOOT MURDERER")
		K.toggle("ปุ่มลอย (ขวาจอ) กดแล้วยิงฆาตกร", "Floating button: shoot the murderer", false, setShootBtn)
		K.toggle("ยิงทะลุ (แบบ RVX: ถ้ามีกำแพงคั่น ยิง 3 นัดด้วยจุดเริ่มกระสุนติดหลังเป้า ไม่วาร์ป)", "Shoot through walls (RVX method: if blocked, 3 shots with the bullet origin placed behind the target, no warp)", false, function(v) wallbang = v end)
		-- auto shoot settings: delay between checks, max range to the murderer (0 = unlimited), optional wall check (off = old behaviour)
		local autoDelay, autoRange, autoLos = 0.1, 0, false
		local function autoGate()
			if autoRange <= 0 and not autoLos then return true end
			local m = findRolePlayer("murder")
			local tr = m and playerRoot(m)
			local _, _, myRoot = myParts()
			if not (tr and myRoot) then return true end -- no target: shootNearest decides
			if autoRange > 0 and (tr.Position - myRoot.Position).Magnitude > autoRange then return false end
			if autoLos then
				local origin = myRoot.Position + Vector3.new(0, 1.5, 0)
				local head = m.Character and m.Character:FindFirstChild("Head")
				local aim = head and head.Position or (tr.Position + Vector3.new(0, 1.5, 0))
				local ex = {}
				for _, p in ipairs(Players:GetPlayers()) do
					if p.Character then ex[#ex + 1] = p.Character end
				end
				local rp = RaycastParams.new()
				rp.FilterType = Enum.RaycastFilterType.Exclude
				rp.FilterDescendantsInstances = ex
				if workspace:Raycast(origin, aim - origin, rp) then return false end
			end
			return true
		end
		K.toggle("ยิงอัตโนมัติ (ยิงเฉพาะฆาตกร)", "Auto shoot (murderer only)", false, function(v)
			autoShootTok = autoShootTok + 1
			if not v then return end
			local my = autoShootTok
			task.spawn(function()
				while autoShootTok == my and gui.Parent do
					if autoGate() then pcall(shootNearest, true) end
					task.wait(autoDelay)
				end
			end)
		end)
		K.slider("หน่วงเวลายิงอัตโนมัติ (วินาที)", "Auto shoot delay (s)", 0.1, 2, autoDelay, function(v) return string.format("%.2f s", v) end, function(v) autoDelay = v end)
		K.slider("ระยะยิงสูงสุด (0 = ไม่จำกัด)", "Auto shoot max range (0 = unlimited)", 0, 300, 0, function(v) return string.format("%d", math.floor(v + 0.5)) end, function(v) autoRange = math.floor(v + 0.5) end)
		K.toggle("เช็กเส้นสายตา (ไม่ยิงทะลุกำแพง)", "Line-of-sight check (no shooting through walls)", false, function(v) autoLos = v end)
		K.slider("ความแรงการเล็งนำเป้า (เท่าของปิง 0 = ไม่นำ)", "Gun lead strength (x ping, 0 = none)", 0, 2, 1, function(v) return string.format("x%.2f", v) end, function(v) Aim.gun.lead = v end)

		-- sheriff mode (full set): when a gun is on the ground and we hold no weapon, grab it; once we have it, shoot the murderer
		-- (uses the auto shoot delay / range / wall check above). Does nothing for the murderer (knife in hand).
		local modeTok, lastGrab = 0, 0
		K.toggle("โหมดนายอำเภอครบชุด: เก็บปืนที่ตก แล้วยิงฆาตกรต่อเอง", "Sheriff mode: grab the dropped gun, then shoot the murderer", false, function(v)
			modeTok = modeTok + 1
			if not v then return end
			local my = modeTok
			task.spawn(function()
				while modeTok == my and gui.Parent do
					if roundActive() and isAlive(LocalPlayer) then
						if hasTool(LocalPlayer, CFG.GUN_TOOL) then
							if autoGate() then pcall(shootNearest, true) end
						elseif not hasTool(LocalPlayer, CFG.KNIFE_TOOL) and not busy and findGunDrop() and os.clock() - lastGrab > 2 then
							lastGrab = os.clock()
							pcall(grabGun)
						end
					end
					task.wait(autoDelay)
				end
			end)
		end)

		-- draw the gun (equip it) when the murderer comes within range; it does not holster again
		local drawTok, drawDist = 0, 50
		K.toggle("ชักปืนอัตโนมัติเมื่อฆาตกรเข้าใกล้", "Draw the gun when the murderer is near", false, function(v)
			drawTok = drawTok + 1
			if not v then return end
			local my = drawTok
			task.spawn(function()
				while drawTok == my and gui.Parent do
					local _, hum, root = myParts()
					local m = findRolePlayer("murder")
					local tr = m and playerRoot(m)
					if hum and root and tr and hum.Health > 0 and hasTool(LocalPlayer, CFG.GUN_TOOL)
						and (tr.Position - root.Position).Magnitude <= drawDist then
						pcall(equipTool, CFG.GUN_TOOL)
					end
					task.wait(0.2)
				end
			end)
		end)
		K.slider("ระยะชักปืน (สตั๊ด)", "Draw distance (studs)", 10, 150, drawDist, function(v) return string.format("%d", math.floor(v + 0.5)) end, function(v) drawDist = math.floor(v + 0.5) end)

		onCleanup(function()
			autoTok = autoTok + 1
			autoShootTok = autoShootTok + 1
			modeTok = modeTok + 1
			drawTok = drawTok + 1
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
		col.gate = function() return Shared.farmHold ~= nil and Shared.farmHold() end -- set by buildExtras (safe farm)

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
						if Shared.farmHold and Shared.farmHold() then -- safe farm: murderer close, wait in place
							task.wait(0.2)
							continue
						end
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
		-- used by buildExtras2 (auto fast farm every round)
		Shared.farmApi = {
			busy = function() return fastBusy end,
			start = function()
				if fastBusy then return true end
				if fastToggle then fastToggle.set(true) end
				startFast()
				return fastBusy -- false when it could not start (character not ready / no coins yet)
			end,
		}
		K.status("เปิดแล้วจะโชว์ว่าเก็บได้กี่เหรียญ ถ้าความจุกระเป๋าไม่ใช่ 40 ให้ปรับสไลเดอร์ เก็บครบแล้วสวิตช์ปิดเอง และพากลับจุดเดิม", "Shows how many coins were collected. If your bag is not 40, adjust the slider. When full it switches off and returns you to the start point", 48)
		K.status("ต้องมีรอบเล่นที่แมพโหลดแล้ว (หาเหรียญจากโฟลเดอร์ " .. CFG.COIN_CONTAINER .. ")", "Needs a round with a loaded map (coins are read from the " .. CFG.COIN_CONTAINER .. " folder)", 34)

		onCleanup(function()
			fastTok = fastTok + 1
			Guard.farm = false
			Shared.farmApi = nil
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
			local lb = new("TextLabel", {Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -90, 0, 36), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = label(i), ZIndex = 6}, card)
			rows[i] = lb
			local b = new("TextButton", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 5), Size = UDim2.fromOffset(70, 26), BackgroundColor3 = Color3.fromRGB(32, 32, 32), BackgroundTransparency = 0.15, Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = WHITE, AutoButtonColor = false, ZIndex = 6}, card)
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
		K.toggle("แสดงชื่อเหนือหัวเรา (เหมือนชื่อคนอื่น)", "Show my name above my head (like others')", false, function(v)
			vbNameOn = v
			vbSync()
		end)
		K.toggle("ติ๊กถูกฟ้า Roblox ข้างชื่อเรา (เห็นคนเดียว)", "Blue Roblox verified check next to my name (only you see it)", false, function(v)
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
				local b = new("TextButton", {Position = UDim2.new(x < 100 and 0 or 0.5, x < 100 and 8 or 4, 0, 5), Size = UDim2.new(0.5, -12, 0, 26), BackgroundColor3 = Color3.fromRGB(32, 32, 32), BackgroundTransparency = 0.15, Text = "", AutoButtonColor = false, ZIndex = 5}, pr)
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
		Shared.antiFling = setAntiFling -- toggle lives in the Fling tab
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
			local gs = Shared.gunSkin
			local skinTip = gs and gs.tipPos and gs.tipPos()
			if skinTip then return skinTip, aim end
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
			-- สกินมีดเปิดอยู่: บินด้วยโมเดลสกินจริง (ใบมีดขาวซ่อนไว้ ยังใช้เป็นจุดติดแสง/รอยลาก)
			local ks = Shared.knifeSkin
			local skinModel, skinRel = nil, nil
			if ks and ks.isOn() then
				skinModel, skinRel = ks.cloneForFlight()
				if skinModel then blade.Transparency = 1 end
			end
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
				if skinModel then
					blade.CFrame = CFrame.lookAt(cur, cur + dir)
					if skinModel.Parent then skinModel:PivotTo(blade.CFrame * skinRel * ks.userRot()) end
				else
					blade.CFrame = CFrame.lookAt(cur, cur + dir) * CFrame.Angles(0, 0, travelled * 0.4)
				end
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
					kill(skinModel)
					return false
				end
				return true
			end)
		end
		Shared.isKnifeName = nameIsKnife -- สกินมีดใช้ตัวเดียวกันตรวจชื่อมีดที่ถูกปา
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
				local gs = Shared.gunSkin
				local skinTip = gs and gs.tipPos and gs.tipPos()
				if skinTip then
					from = skinTip
				elseif handle and handle:IsA("BasePart") then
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
		K.toggle("สายฟ้ารอบมีดที่ถืออยู่", "Lightning around the held knife", true, function(v) knifeBolt = v end)
		K.toggle("แสงเรืองรอบมีด/ปืนที่ถืออยู่", "Glow around the held knife/gun", true, function(v) heldGlow = v end)
		K.toggle("มีดปา: สายฟ้าขาวรอบมีด + แสง", "Thrown knife: white lightning + light", true, function(v) knifeFx = v end)
		K.toggle("มีดปาโดนตัวแล้วระเบิด (โดนจริงเท่านั้น)", "Thrown knife blasts on a real hit only", true, function(v) knifeBoom = v end)
		K.input("คำในชื่อมีดที่ปา (คั่นด้วยคอมมา)", "Thrown knife name text (comma separated)", knifePat, "knife,dagger", function(t)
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
		K.toggle("สายฟ้ารอบปืน (ตอนถือปืน)", "Lightning around the gun (while held)", true, function(v) gunBolt = v end)
		K.toggle("ลูกบอลดำที่หัวปืน (พุ่งออกไปตอนยิง)", "Black orb at the muzzle (fires out when you shoot)", true, function(v) gunHole = v end)
		K.toggle("ยิงโดนจริง = หลุมดำดูด ตัวดำแล้วหายไป", "Real hit = black hole, turns black, vanishes", true, function(v) gunSuck = v end)
		addSkinRows(K)

		K.section("// คนโดนฆ่า", "// KILLS")
		K.toggle("มีคนตาย: โดนมีด = ระเบิด / โดนปืน = หลุมดำดูดแล้วหาย", "On a kill: knife = blast / gun = black hole, vanish", true, function(v) deathFx = v end)
		K.buttons({
			{"ตัวอย่าง ระเบิด", "Preview blast", function()
				local _, _, root = myParts()
				local cam = workspace.CurrentCamera
				if root and cam then boom(root.Position + cam.CFrame.LookVector * 14) end
			end},
			{"ตัวอย่าง ลูกบอลดำ", "Preview black orb", function()
				local _, _, root = myParts()
				local cam = workspace.CurrentCamera
				if root and cam then
					local look = cam.CFrame.LookVector
					pcall(launchOrb, root.Position + look * 2 + Vector3.new(0, 1.5, 0), look)
				end
			end},
		})
		K.buttons({
			{"ตัวอย่าง ดูดคนใกล้สุด", "Preview suck nearest", function()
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
		local danceTok = 0 -- เพิ่มทุกครั้งที่สั่งเล่นท่าใหม่/หยุด ใช้ยกเลิกการตรวจที่ค้างอยู่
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
			danceTok = danceTok + 1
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
			danceTok = danceTok + 1
			local my = danceTok
			local id = tonumber(d[3])
			-- วิธีที่ 1: LoadAnimation ปกติ
			local function viaLoad()
				local a = Instance.new("Animation")
				a.AnimationId = "rbxassetid://" .. d[3]
				local ok, t = pcall(function() return animator:LoadAnimation(a) end)
				if ok and t then
					t.Priority = Enum.AnimationPriority.Action4
					t.Looped = true
					t:Play(0.2)
					return t
				end
			end
			-- วิธีที่ 2 (สำรอง): ระบบอีโมทของ Humanoid เล่นท่าอีโมทของ Roblox / UGC ที่ LoadAnimation โหลดไม่ขึ้น
			local function viaEmote()
				if not id then return nil end
				local ok, r1, r2 = pcall(function() return hum:PlayEmoteAndGetAnimTrackById(id) end)
				if not ok then return nil end
				local t = (typeof(r1) == "Instance") and r1 or r2
				if typeof(t) == "Instance" and t:IsA("AnimationTrack") then
					t.Priority = Enum.AnimationPriority.Action4
					t.Looped = true
					return t
				end
			end
			local function dropTrack(t) pcall(function() t:Stop(0.1) t:Destroy() end) end
			local function loaded(t, secs) -- ท่าที่โหลดไม่ขึ้นจะมี Length = 0 ตลอด
				local t0 = os.clock()
				while danceTok == my and t.Length == 0 and os.clock() - t0 < secs do task.wait(0.1) end
				return t.Length > 0
			end
			local track = viaLoad() or viaEmote()
			if not track then
				toast("โหลดท่านี้ไม่ได้", "Could not load this dance")
				return
			end
			danceTrack, danceIdx = track, i
			setDanceStatus(string.format("กำลังเต้น: <b>%d. %s</b>", i, esc(d[1])), string.format("Dancing: <b>%d. %s</b>", i, esc(d[2])))
			refreshAll()
			task.spawn(function()
				if loaded(track, 1.5) or danceTok ~= my then return end
				local t2 = viaEmote()
				if t2 then
					dropTrack(track)
					danceTrack = t2
					if loaded(t2, 2.5) or danceTok ~= my then return end
					dropTrack(t2)
				else
					dropTrack(track)
				end
				if danceTok == my then
					danceTrack, danceIdx = nil, 0
					setDanceStatus("ไม่ได้เต้นอยู่", "Not dancing")
					refreshAll()
					toast("ท่านี้เล่นไม่ได้ในเกมนี้ (ไอดีไม่รองรับ)", "This dance cannot play in this game (id not supported)")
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
			curLb.Size = UDim2.new(1, -176, 1, 0)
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
		local order, locked, pinned = {}, {}, {}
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
			local seenPin = {}
			for _, v in ipairs(type(FS.pinned) == "table" and FS.pinned or {}) do
				v = tonumber(v)
				if v and DANCES[v] and not seenPin[v] and #pinned < 5 then
					seenPin[v] = true
					pinned[#pinned + 1] = v
				end
			end
		end
		local function favSave()
			local lk = {}
			for i in pairs(locked) do lk[#lk + 1] = i end
			table.sort(lk)
			PERSIST.favs = {order = order, locked = lk, pinned = pinned}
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
				if table.find(pinned, di) then -- จุดขาวมุมขวาบน = ขึ้นอยู่บนหน้าจอ
					local dot = new("Frame", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -3, 0, 3), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = isLocked and Color3.fromRGB(10, 10, 10) or WHITE, BorderSizePixel = 0, ZIndex = 6}, b)
					corner(dot, 3)
				end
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

		-- ---------- แถบเลขท่าเต้นบนหน้าจอ (สูงสุด 5 เลข) กดเต้นได้เลยโดยไม่ต้องเปิดเมนู ----------
		local pinGui, pinBtns = nil, {}
		local function pinBarRefresh()
			for di, b in pairs(pinBtns) do
				if b.Parent then
					local on = (danceIdx == di)
					tw(b, 0.12, {BackgroundColor3 = on and WHITE or Color3.fromRGB(30, 30, 30), TextColor3 = on and Color3.fromRGB(10, 10, 10) or WHITE})
				end
			end
		end
		local function pinBarBuild()
			if pinGui then pinGui:Destroy() pinGui = nil end
			pinBtns = {}
			if #pinned == 0 then return end
			pinGui = new("ScreenGui", {Name = "GUINO1_DANCEBAR", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 52, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}, nil)
			local okP = pcall(function() pinGui.Parent = gethui() end)
			if not okP or not pinGui.Parent then pinGui.Parent = LocalPlayer:WaitForChild("PlayerGui") end
			local bar = new("Frame", {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(0, 42), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = Color3.fromRGB(8, 8, 8), BackgroundTransparency = 0.08, BorderSizePixel = 0, ZIndex = 10}, pinGui)
			corner(bar, 21)
			stroke(bar, WHITE, 0.4, 1.5)
			new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder}, bar)
			new("UIPadding", {PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8)}, bar)
			for pos, di in ipairs(pinned) do
				local on = (danceIdx == di)
				local b = new("TextButton", {LayoutOrder = pos, Size = UDim2.fromOffset(36, 30), BackgroundColor3 = on and WHITE or Color3.fromRGB(30, 30, 30), BackgroundTransparency = 0.05, Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = on and Color3.fromRGB(10, 10, 10) or WHITE, Text = tostring(di), AutoButtonColor = false, ZIndex = 11}, bar)
				corner(b, 15)
				stroke(b, WHITE, 0.6, 1)
				b.MouseButton1Click:Connect(function()
					sfx("click", nil, 1.6)
					ripple(b, 36, 30, 11)
					if danceIdx == di then stopDance() else playDance(di) end
				end)
				pinBtns[di] = b
			end
		end
		dds[#dds + 1] = {refresh = pinBarRefresh, rebuild = pinBarRefresh}
		pinBarBuild() -- เลขที่เคยปักไว้ (บันทึกในไฟล์ตั้งค่า) ขึ้นจอทันทีตอนรันสคริปต์
		local setPinStatus = K.status("เลขบนหน้าจอ: ยังไม่มี (แตะเลขแล้วกด ปักเลขขึ้นจอ ได้สูงสุด 5 เลข)", "On-screen numbers: none (select a number, then Pin to screen, max 5)", 34)
		local function updatePinStatus()
			if #pinned == 0 then
				setPinStatus("เลขบนหน้าจอ: ยังไม่มี (แตะเลขแล้วกด ปักเลขขึ้นจอ ได้สูงสุด 5 เลข)", "On-screen numbers: none (select a number, then Pin to screen, max 5)")
			else
				local t = {}
				for _, v in ipairs(pinned) do t[#t + 1] = tostring(v) end
				local list = table.concat(t, ", ")
				setPinStatus(string.format("เลขบนหน้าจอ (%d/5): %s", #pinned, list), string.format("On-screen numbers (%d/5): %s", #pinned, list))
			end
		end
		updatePinStatus()
		K.buttons({
			{"ปักเลขขึ้นจอ / เอาออก", "Pin to screen / Unpin", function()
				if not favSel then toast("เลือกปุ่มก่อน (แตะเลข)", "Select a button first (tap a number)") return end
				local k = table.find(pinned, favSel)
				if k then
					table.remove(pinned, k)
				else
					if #pinned >= 5 then toast("ขึ้นจอได้สูงสุด 5 เลข เอาเลขเก่าออกก่อน", "Max 5 numbers on screen, unpin one first") return end
					pinned[#pinned + 1] = favSel
				end
				favSave()
				pinBarBuild()
				favRebuild()
				updatePinStatus()
			end},
			{"ล้างเลขบนจอ", "Clear screen numbers", function()
				pinned = {}
				favSave()
				pinBarBuild()
				favRebuild()
				updatePinStatus()
			end},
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
			"Dances loop until you press Stop or die. If LoadAnimation fails it retries through the Humanoid emote system; a notice shows if the id still will not play. IDs are R15. Added dances last until the script is re-run; button order and locks are saved. Not tested live.", 76)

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
			danceTok = danceTok + 1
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
			if pinGui then pinGui:Destroy() pinGui = nil end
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

	-- ===================== EXTRAS =====================
	-- murderer alert / safe farm / gun + coin ESP / knife dodge / hotkeys + panic / round panel.
	-- Role data comes from roleOf() (game data first, held items as fallback). Remote and object names are NOT
	-- verified against the live game: the dodge needs the thrown knife to be a moving part whose name contains
	-- "knife" or "dagger" (DODGE_PATTERNS below), and the gun ESP needs the dropped gun to be named CFG.GUNDROP.
	local function buildExtras()
		local DODGE_PATTERNS = {"knife", "dagger"}
		local PANIC_KEY = Enum.KeyCode.Delete
		local HOTKEYS = { -- key -> English name of an existing switch (names are the keys of ToggleRegistry)
			[Enum.KeyCode.F1] = "Role view (name + role + full-body color)",
			[Enum.KeyCode.F2] = "Auto shoot (murderer only)",
			[Enum.KeyCode.F3] = "Auto coin farm",
		}

		local Ex = {murderPlr = nil, murderDist = math.huge}
		local keep = {} -- switch apis that "turn everything off" must not touch (panic button, hotkeys)

		local exGui = new("ScreenGui", {Name = "NEXORA_EXTRAS", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 52, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}, nil)
		local okG = pcall(function() exGui.Parent = gethui() end)
		if not okG or not exGui.Parent then exGui.Parent = LocalPlayer:WaitForChild("PlayerGui") end

		local function myRootPos()
			local _, hum, root = myParts()
			if root and hum and hum.Health > 0 then return root.Position, root end
			return nil
		end

		-- ---------- murderer tracking (nearest murderer, distance in studs) ----------
		local function refreshMurder()
			Ex.murderPlr, Ex.murderDist = nil, math.huge
			if roleOf(LocalPlayer) == "murder" then return end -- we are the murderer: nothing to avoid
			local pos = myRootPos()
			if not pos then return end
			for _, p in ipairs(others()) do
				if roleOf(p) == "murder" then
					local r = playerRoot(p)
					if r then
						local d = (r.Position - pos).Magnitude
						if d < Ex.murderDist then Ex.murderPlr, Ex.murderDist = p, d end
					end
				end
			end
		end

		-- escape point: the player farthest from the murderer, else a point 70 studs directly away (needs ground there)
		local alertDist = 40
		local function pickEscape()
			local pos = myRootPos()
			local m = Ex.murderPlr and playerRoot(Ex.murderPlr)
			if not (pos and m) then return nil end
			local best, bd = nil, 0
			for _, p in ipairs(others()) do
				if p ~= Ex.murderPlr then
					local r = playerRoot(p)
					if r then
						local d = (r.Position - m.Position).Magnitude
						if d > bd then best, bd = r, d end
					end
				end
			end
			if best and bd > alertDist * 1.5 then return best.Position + Vector3.new(4, 3, 0) end
			local away = Vector3.new(pos.X - m.Position.X, 0, pos.Z - m.Position.Z)
			if away.Magnitude < 0.5 then return nil end
			local target = pos + away.Unit * 70
			local ex = {}
			for _, p in ipairs(Players:GetPlayers()) do
				if p.Character then ex[#ex + 1] = p.Character end
			end
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			rp.FilterDescendantsInstances = ex
			local hit = workspace:Raycast(target + Vector3.new(0, 60, 0), Vector3.new(0, -140, 0), rp)
			if hit then return hit.Position + Vector3.new(0, 4, 0) end
			return nil
		end

		-- ---------- round panel ----------
		local panelOn, panel, panelLbl, roundStart = false, nil, nil, nil
		local function ensurePanel()
			if panel and panel.Parent then return end
			panel = new("Frame", {Name = "RoundPanel", Position = UDim2.new(0, 12, 0, 80), Size = UDim2.fromOffset(200, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Color3.fromRGB(14, 14, 16), BackgroundTransparency = 0.25, BorderSizePixel = 0, Visible = false}, exGui)
			corner(panel, 10)
			stroke(panel, C.line, 0.5, 1)
			new("UIPadding", {PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8)}, panel)
			panelLbl = new("TextLabel", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, RichText = true, TextColor3 = WHITE, Text = ""}, panel)
		end
		local function updatePanel()
			if not panelOn then return end
			ensurePanel()
			local active = roundActive()
			if active and not roundStart then roundStart = os.clock() end
			if not active then roundStart = nil end
			local alive, total, mn, sn = 0, 0, nil, nil
			for _, p in ipairs(Players:GetPlayers()) do
				total = total + 1
				if isAlive(p) then
					alive = alive + 1
					local r = roleOf(p)
					if r == "murder" and not mn then mn = p.DisplayName end
					if r == "sheriff" and not sn then sn = p.DisplayName end
				end
			end
			local secs = roundStart and math.floor(os.clock() - roundStart) or nil
			local clock = secs and string.format("%02d:%02d", math.floor(secs / 60), secs % 60) or "--:--"
			panelLbl.Text = table.concat({
				pick("เวลาตั้งแต่โหลดแมพ: ", "Time since map loaded: ") .. clock,
				pick("ยังรอด: ", "Alive: ") .. alive .. "/" .. total,
				'<font color="' .. rgbTag(ROLE_COLOR.murder) .. '">' .. roleName("murder") .. '</font>: ' .. (mn and esc(mn) or "-"),
				'<font color="' .. rgbTag(ROLE_COLOR.sheriff) .. '">' .. roleName("sheriff") .. '</font>: ' .. (sn and esc(sn) or "-"),
			}, "\n")
			panel.Visible = true
		end

		-- ---------- alert / escape loop ----------
		local alertOn, escapeOn = false, false
		local lastAlert, lastEscape, loopN = 0, 0, 0
		task.spawn(function()
			while gui.Parent do
				pcall(refreshMurder)
				local d = Ex.murderDist
				if alertOn and d <= alertDist and os.clock() - lastAlert > 3 then
					lastAlert = os.clock()
					local n = math.floor(d + 0.5)
					toast(string.format("ระวัง! ฆาตกรอยู่ห่าง %d สตั๊ด", n), string.format("Murderer is %d studs away!", n))
				end
				if escapeOn and d <= alertDist and os.clock() - lastEscape > 4 then
					local ok, dest = pcall(pickEscape)
					if ok and dest then
						lastEscape = os.clock()
						warpCF(CFrame.new(dest))
					end
				end
				loopN = loopN + 1
				if loopN % 3 == 0 then
					if panelOn then pcall(updatePanel) elseif panel and panel.Visible then panel.Visible = false end
				end
				task.wait(0.15)
			end
		end)

		-- ---------- safe farm: coin farms pause while the murderer is close ----------
		local farmSafeOn, farmDist = false, 40
		Shared.farmHold = function() return farmSafeOn and Ex.murderDist <= farmDist end

		-- ---------- gun drop + coin ESP (2D labels from WorldToViewportPoint) ----------
		local ESPX = {gun = false, coin = false}
		local labels = {}
		local function getLabel(key, color)
			local l = labels[key]
			if l and l.Parent then return l end
			l = new("TextLabel", {AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(120, 16), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = color, TextStrokeTransparency = 0.4, Text = "", Visible = false, ZIndex = 5}, exGui)
			labels[key] = l
			return l
		end
		local function worldLabel(key, pos, text, color)
			local cam = workspace.CurrentCamera
			if not cam then return end
			local v, onScreen = cam:WorldToViewportPoint(pos)
			local l = getLabel(key, color)
			if onScreen and v.Z > 0 then
				l.Position = UDim2.fromOffset(v.X, v.Y)
				l.Text = text
				l.Visible = true
			else
				l.Visible = false
			end
		end
		local function partOf(o)
			if not o then return nil end
			if o:IsA("BasePart") then return o end
			return o:FindFirstChildWhichIsA("BasePart", true)
		end
		local gunCache, gunT, coinCache, coinT = nil, -10, {}, -10
		local COIN_CAP = 80
		local function espFrame()
			if not (ESPX.gun or ESPX.coin) and next(labels) == nil then return end
			local pos = myRootPos()
			local used = {}
			if ESPX.gun then
				if os.clock() - gunT > 0.5 then
					gunT = os.clock()
					gunCache = workspace:FindFirstChild(CFG.GUNDROP, true)
				end
				local gp = gunCache and gunCache.Parent and partOf(gunCache)
				if gp then
					local d = pos and (gp.Position - pos).Magnitude or 0
					worldLabel("gun", gp.Position, string.format("GUN  %d", math.floor(d + 0.5)), Color3.fromRGB(80, 160, 255))
					used.gun = true
				end
			end
			if ESPX.coin then
				if os.clock() - coinT > 0.5 then
					coinT = os.clock()
					coinCache = {}
					local cc = findCoinContainer()
					if cc then
						for _, c in ipairs(cc:GetDescendants()) do
							if c.Name == CFG.COIN and c:IsA("BasePart") then
								coinCache[#coinCache + 1] = c
								if #coinCache >= COIN_CAP then break end
							end
						end
					end
				end
				for _, c in ipairs(coinCache) do
					if c.Parent then
						local d = pos and (c.Position - pos).Magnitude or 0
						worldLabel(c, c.Position, string.format("● %d", math.floor(d + 0.5)), Color3.fromRGB(255, 215, 80))
						used[c] = true
					end
				end
			end
			for key, l in pairs(labels) do
				if not used[key] then
					if typeof(key) == "Instance" then
						l:Destroy()
						labels[key] = nil
					else
						l.Visible = false
					end
				end
			end
		end
		onFrame(function() pcall(espFrame) end)

		-- ---------- knife dodge (experimental) ----------
		local dodgeOn, dodgeConn, lastDodge = false, nil, 0
		local watched = setmetatable({}, {__mode = "k"})
		local function looksThrown(inst)
			if not inst:IsA("BasePart") then return false end
			local nm = string.lower(inst.Name)
			local match = false
			for _, k in ipairs(DODGE_PATTERNS) do
				if string.find(nm, k, 1, true) then match = true break end
			end
			if not match then return false end
			if inst:FindFirstAncestorOfClass("Backpack") or inst:FindFirstAncestorOfClass("Tool") then return false end
			local mdl = inst:FindFirstAncestorOfClass("Model")
			while mdl do
				if Players:GetPlayerFromCharacter(mdl) then return false end
				mdl = mdl.Parent and mdl.Parent:FindFirstAncestorOfClass("Model")
			end
			return true
		end
		local function watchKnife(inst)
			if watched[inst] then return end
			watched[inst] = true
			task.spawn(function()
				pcall(function()
					local last, lastT, t0 = inst.Position, os.clock(), os.clock()
					while dodgeOn and inst.Parent and os.clock() - t0 < 4 and gui.Parent do
						task.wait(0.03)
						local now = os.clock()
						local p = inst.Position
						local dt = now - lastT
						if dt > 0 then
							local vel = (p - last) / dt
							last, lastT = p, now
							local mp, root = myRootPos()
							if mp and vel.Magnitude > 25 and now - lastDodge > 0.5 and roleOf(LocalPlayer) ~= "murder" then
								local rel = mp - p
								local along = rel:Dot(vel.Unit)
								if along > 0 and along / vel.Magnitude < 0.7 then
									local off = rel - vel.Unit * along -- offset of our position from the line of flight
									if off.Magnitude < 4.5 then
										local side = Vector3.new(off.X, 0, off.Z)
										if side.Magnitude < 0.1 then side = vel.Unit:Cross(Vector3.yAxis) end
										side = Vector3.new(side.X, 0, side.Z)
										if side.Magnitude > 0.1 then
											lastDodge = now
											root.AssemblyLinearVelocity = Vector3.zero
											root.CFrame = root.CFrame + side.Unit * 7
										end
									end
								end
							end
						end
					end
				end)
				watched[inst] = nil
			end)
		end
		local function setDodge(v)
			dodgeOn = v
			if dodgeConn then dodgeConn:Disconnect() dodgeConn = nil end
			if not v then return end
			dodgeConn = workspace.DescendantAdded:Connect(function(inst)
				if dodgeOn and looksThrown(inst) then watchKnife(inst) end
			end)
		end

		-- ---------- turn everything off (every tab) ----------
		local function turnOffAll()
			local n = 0
			for _, r in ipairs(ToggleRegistry) do
				if usedToggle[r.name] and not keep[r.api] and r.api:Get() then -- game tabs only (not hub settings)
					n = n + 1
					pcall(function() r.api:Apply(false) end)
				end
			end
			if n > 0 then
				toast(string.format("ปิดฟังก์ชันทุกหมวดแล้ว (%d รายการ)", n), string.format("Everything is off (%d features)", n))
			else
				toast("ไม่มีฟังก์ชันที่เปิดอยู่", "Nothing is on")
			end
		end

		local panicGui
		local function setPanicBtn(v)
			if panicGui then panicGui:Destroy() panicGui = nil end
			if not v then return end
			panicGui = new("ScreenGui", {Name = "NEXORA_PANICBTN", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 53, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}, nil)
			local ok = pcall(function() panicGui.Parent = gethui() end)
			if not ok or not panicGui.Parent then panicGui.Parent = LocalPlayer:WaitForChild("PlayerGui") end
mkFloatBtn(panicGui, -230, "Murderer", turnOffAll, "PANIC OFF")
		end

		local hotkeysOn = true
		local hkConn = UIS.InputBegan:Connect(function(i, gp)
			if gp or not hotkeysOn or UIS:GetFocusedTextBox() then return end
			if i.UserInputType ~= Enum.UserInputType.Keyboard then return end -- edge only: one press = one action
			if i.KeyCode == PANIC_KEY then
				turnOffAll()
				return
			end
			local want = HOTKEYS[i.KeyCode]
			if not want then return end
			for _, r in ipairs(ToggleRegistry) do
				if r.name == want then
					local nv = not r.api:Get()
					pcall(function() r.api:Apply(nv) end)
					toast(nv and "เปิด" or "ปิด", nv and "On" or "Off")
					break
				end
			end
		end)

		-- ---------- UI ----------
		local KE = makeKit(Pages.esp)
		KE.section("// เตือนฆาตกร + ข้อมูลรอบ", "// MURDERER ALERT + ROUND INFO")
		KE.toggle("เตือนเมื่อฆาตกรเข้าใกล้", "Alert when the murderer is near", false, function(v) alertOn = v end)
		KE.slider("ระยะเตือน (สตั๊ด)", "Alert distance (studs)", 10, 150, alertDist, function(v) return string.format("%d", math.floor(v + 0.5)) end, function(v) alertDist = math.floor(v + 0.5) end)
		KE.toggle("วาร์ปหนีอัตโนมัติเมื่อฆาตกรเข้าระยะ", "Auto warp away when the murderer is in range", false, function(v) escapeOn = v end)
		KE.toggle("ESP ปืนที่ตก (ป้าย + ระยะ)", "Dropped gun ESP (label + distance)", false, function(v) ESPX.gun = v end)
		KE.toggle("ESP เหรียญ (จุด + ระยะ)", "Coin ESP (dot + distance)", false, function(v) ESPX.coin = v end)
		KE.toggle("แผงข้อมูลรอบ (คนรอด / ฆาตกร / นายอำเภอ / เวลา)", "Round info panel (alive / murderer / sheriff / time)", false, function(v)
			panelOn = v
			if not v and panel then panel.Visible = false end
		end)
		KE.status("ถ้าเราเป็นฆาตกรเอง ระบบเตือนกับวาร์ปหนีจะไม่ทำงาน เวลาในแผงนับจากตอนแมพโหลด ไม่ใช่ตัวจับเวลาของเกม ชื่อวัตถุปืนที่ตกใช้ " .. CFG.GUNDROP .. " ยังไม่ได้ยืนยันกับเกมเวอร์ชันล่าสุด",
			"The alert and auto-warp are skipped when you are the murderer. The panel time counts from map load, not the game's own timer. The dropped-gun name used is " .. CFG.GUNDROP .. ", not verified against the latest game version", 70)

		local KF = makeKit(Pages.farm)
		KF.section("// ฟาร์มแบบหนีฆาตกร", "// SAFE FARM")
		KF.toggle("หยุดฟาร์มเมื่อฆาตกรเข้าใกล้ (เดินต่อเองเมื่อห่างแล้ว)", "Pause farming when the murderer is near (resumes when clear)", false, function(v) farmSafeOn = v end)
		KF.slider("ระยะหยุดฟาร์ม (สตั๊ด)", "Pause distance (studs)", 10, 150, farmDist, function(v) return string.format("%d", math.floor(v + 0.5)) end, function(v) farmDist = math.floor(v + 0.5) end)
		KF.status("ใช้ได้ทั้งฟาร์มเหรียญลอยและฟาร์มเร็ว หยุดอยู่กับที่ ไม่ได้วาร์ปหนี ถ้าอยากให้หนีด้วยให้เปิด วาร์ปหนีอัตโนมัติ ในหมวด ESP",
			"Works for both the float farm and the fast farm. It only pauses in place and does not warp away; turn on the auto warp in the ESP tab if you want that too", 56)

		local KP = makeKit(Pages.player)
		KP.section("// หลบมีด (ทดลอง)", "// KNIFE DODGE (experimental)")
		KP.toggle("หลบมีดที่ถูกปาเข้าหาเรา (ก้าวข้างอัตโนมัติ)", "Dodge thrown knives (auto sidestep)", false, setDodge)
		KP.status("จับจากชิ้นส่วนที่ชื่อมี knife หรือ dagger และกำลังพุ่งเข้าหาเรา ใช้ได้ผลแค่ไหนขึ้นกับว่าเกมคิดตำแหน่งมีดฝั่งไหน ยังไม่ได้ทดสอบกับเกมจริง",
			"Detects moving parts whose name contains knife or dagger heading at you. How well it works depends on where the game computes knife hits; not tested against the live game", 56)

		KP.section("// ปุ่มลัด + ปิดทุกหมวด", "// HOTKEYS + TURN EVERYTHING OFF")
		local hk = KP.toggle("เปิดปุ่มลัดคีย์บอร์ด (F1 มองบทบาท, F2 ยิงอัตโนมัติ, F3 ฟาร์ม, Delete = ปิดทุกอย่าง)", "Keyboard hotkeys (F1 role view, F2 auto shoot, F3 farm, Delete = everything off)", true, function(v) hotkeysOn = v end)
		keep[hk.api] = true
		local pb = KP.toggle("ปุ่มลอยปิดทุกหมวด (กดปุ่มเดียวปิดทุกฟังก์ชัน)", "Floating button: turn every feature off", false, setPanicBtn)
		keep[pb.api] = true
		KP.status("ปิดทุกสวิตช์ในทุกหมวด ยกเว้นสวิตช์ปุ่มลัดกับปุ่มลอยนี้ ไม่ได้หยุดเพลงที่กำลังเล่นกับท่าที่ทำค้างอยู่",
			"Switches off every toggle in every tab except the hotkey and floating-button switches. It does not stop music that is already playing or a fling/animation already running", 56)

		onCleanup(function()
			Shared.farmHold = nil
			setDodge(false)
			if hkConn then hkConn:Disconnect() end
			if panicGui then panicGui:Destroy() panicGui = nil end
			exGui:Destroy()
		end)
	end

	-- ===================== EXTRAS 2: auto-round farm / hideout / spectate =====================
	-- needs Shared.farmApi from buildFarm (fast farm). The round is "active" when a CoinContainer exists (roundActive()).
	local function buildExtras2()
		local Ex2 = {hideout = nil}
		local autoRound, goHide, startDelay = false, false, 4
		local lastAct, edgeT, ran, wasBusy, retryT = false, 0, false, false, 0
		local specRole = nil

		local function stopSpec()
			specRole = nil
			local cam = workspace.CurrentCamera
			local _, hum = myParts()
			if cam and hum then pcall(function() cam.CameraSubject = hum end) end
		end

		task.spawn(function()
			while gui.Parent do
				pcall(function()
					local act = roundActive()
					if act and not lastAct then edgeT = os.clock() end
					if not act then ran = false end
					lastAct = act
					local api = Shared.farmApi
					if api then
						local busy = api.busy()
						-- a fast farm just finished: go to the hideout if one is set and we are still alive in a live round
						if wasBusy and not busy and goHide and Ex2.hideout and act and isAlive(LocalPlayer) then
							warpCF(Ex2.hideout)
						end
						wasBusy = busy
						if autoRound and act and not ran and not busy and isAlive(LocalPlayer)
							and os.clock() - edgeT >= startDelay and os.clock() - retryT >= 2 then
							retryT = os.clock()
							if api.start() then ran = true end -- false (no coins yet / not ready): try again in 2 s
						end
					end
					if specRole then
						local p = findRolePlayer(specRole)
						local r, h
						if p then r, h = playerRoot(p) end
						local cam = workspace.CurrentCamera
						if cam then
							if h then
								if cam.CameraSubject ~= h then cam.CameraSubject = h end
							else
								local _, mh = myParts()
								if mh and cam.CameraSubject ~= mh then cam.CameraSubject = mh end
							end
						end
					end
				end)
				task.wait(0.5)
			end
		end)

		-- ---------- UI: farm tab ----------
		local KF = makeKit(Pages.farm)
		KF.section("// ฟาร์มอัตโนมัติทุกรอบ + จุดหลบ", "// AUTO ROUND FARM + HIDEOUT")
		KF.toggle("ฟาร์มเร็วอัตโนมัติทุกรอบ (เริ่มเองเมื่อแมพโหลด)", "Auto fast farm every round (starts when the map loads)", false, function(v)
			autoRound = v
			if v then ran = false end
		end)
		KF.slider("หน่วงก่อนเริ่มฟาร์มหลังแมพโหลด (วินาที)", "Delay before farming after the map loads (s)", 0, 15, startDelay, function(v) return string.format("%d s", math.floor(v + 0.5)) end, function(v) startDelay = math.floor(v + 0.5) end)
		KF.toggle("ฟาร์มเสร็จแล้ววาร์ปไปจุดหลบ", "Go to the hideout after a fast farm finishes", false, function(v) goHide = v end)
		KF.buttons({
			{"ตั้งจุดหลบตรงนี้", "Set hideout here", function()
				local _, _, root = myParts()
				if root then
					Ex2.hideout = root.CFrame
					toast("บันทึกจุดหลบแล้ว", "Hideout saved")
				end
			end},
			{"ไปจุดหลบ", "Go to hideout", function()
				if Ex2.hideout then warpCF(Ex2.hideout) else toast("ยังไม่ได้ตั้งจุดหลบ", "No hideout set") end
			end},
		})
		KF.status("ใช้ค่าจากหมวดฟาร์มเร็ว (จำนวนเหรียญ, หน่วงต่อเหรียญ) รอบละครั้ง ถ้าเหรียญยังไม่ขึ้นจะลองใหม่ทุก 2 วินาที จุดหลบเก็บไว้ถึงตอนปิดสคริปต์ ไม่ถูกบันทึกลงไฟล์ ฟาร์มจบแล้วจะไปจุดหลบทุกครั้ง รวมถึงที่กดฟาร์มเร็วเอง",
			"Uses the fast-farm settings (coins to collect, delay per coin), once per round. If coins are not there yet it retries every 2 s. The hideout lasts until the script closes and is not saved to a file. After any fast farm ends you go to the hideout, including ones you started yourself", 84)

		-- ---------- UI: player tab (spectate) ----------
		local KP = makeKit(Pages.player)
		KP.section("// ดูผู้เล่น (กล้องตามคน)", "// SPECTATE (camera follows a player)")
		local tM, tS
		tM = KP.toggle("ดูฆาตกร", "Spectate the murderer", false, function(v)
			if v then
				specRole = "murder"
				if tS then tS.set(false) end
			elseif specRole == "murder" then
				stopSpec()
			end
		end)
		tS = KP.toggle("ดูนายอำเภอ", "Spectate the sheriff", false, function(v)
			if v then
				specRole = "sheriff"
				if tM then tM.set(false) end
			elseif specRole == "sheriff" then
				stopSpec()
			end
		end)
		KP.status("กล้องตามคนที่มีบทบาทนั้น ถ้าคนนั้นตายหรือยังไม่มีบทบาท กล้องจะกลับมาที่ตัวเรา และกลับไปตามเองเมื่อมีคนใหม่",
			"The camera follows whoever holds that role. If they die or nobody has it, the camera returns to you and follows again when someone does", 48)

		onCleanup(function()
			stopSpec()
		end)
	end

	-- ===================== WEAPON SKINS (model replaces your knife / gun visually) =====================
	-- Client-side only: other players still see the normal weapon. The model is loaded with game:GetObjects (executor
	-- function); scripts inside it are deleted. If that fails the ID is tried as a mesh. It follows the held tool's Handle,
	-- or the display part the game attaches to the waist/back (ObjectValue DisplayRefKnife / DisplayRefGun on the character,
	-- names taken from the dump, not verified against the live game). The original parts are made invisible while it is on.
	local KNIFE_SKIN_ID = "18269484250"
	local GUN_SKIN_ID = "104820365713053"

	-- catalog shown in the Skin tab (collapsed categories). IDs are used exactly as supplied; they are loaded with
	-- game:GetObjects, or as a FileMesh when that fails. chroma = true: same mesh as the base skin, hue-cycling colour.
	local KNIFE_CATALOG = {
		{"Default Knife", "121946387"}, {"Fang", "116693735"}, {"Deathshard", "62350856"}, {"Saw", "170903610"},
		{"Heat", "105351545"}, {"Seer", "156467990"}, {"Splitter", "22787189"}, {"Shadow", "86494914"},
		{"Prince", "71037101"}, {"Ghost", "64220952"}, {"Blood", "51757162"},
		{"107495247299266", "107495247299266"},
		{"Knife Pack (many knives)", "90316983992785"},
		{"5526868987", "5526868987"},
		{"10840509579", "10840509579"},
		{"7371746714", "7371746714"},
		{"8590274028", "8590274028"},
		{"15047219594", "15047219594"},
		{"89125244485066", "89125244485066"},
		{"15740043149", "15740043149"},
		{"10946892038", "10946892038"},
		{"138660619499008", "138660619499008"},
		{"12805360557", "12805360557"},
		{"101516026312924", "101516026312924"},
		{"94056228662456", "94056228662456"},
		{"197895603", "197895603"},
		{"134105500033764", "134105500033764"},
		{"201876174", "201876174"},
		{"2866744596", "2866744596"},
		{"7189826289", "7189826289"},
		{"569513921", "569513921"},
		{"12852835492", "12852835492"},
		{"8987032667", "8987032667"},
		{"8590279764", "8590279764"},
		{"17194175147", "17194175147"},
		{"11920371563", "11920371563"},
		{"17570396318", "17570396318"},
		{"105121467729578", "105121467729578"},
		{"15749500095", "15749500095"},
		{"133298371108286", "133298371108286"},
		{"132379102999842", "132379102999842"},
		{"609781965", "609781965"},
		{"573499204", "573499204"},
		{"9329646140", "9329646140"},
		{"8578237264", "8578237264"},
		{"9022847446", "9022847446"},
		{"314227490", "314227490"},
		{"74406298404008", "74406298404008"},
		{"1265074870", "1265074870"},
		{"178471029", "178471029"},
		{"184938909", "184938909"},
		{"71574127078349", "71574127078349"},
		{"8652909145", "8652909145"},
	}
	local GUN_CATALOG = {
		{"Default Revolver", "97885508"}, {"Luger", "95354288"}, {"Shark", "118281463"}, {"Laser", "18268645"},
		{"Phaser", "69567827"}, {"MM1 Revolver", "25317304"},
		{"8590282677", "8590282677"},
		{"89506198598690", "89506198598690"},
		{"9239056601", "9239056601"},
		{"16080963444", "16080963444"},
		{"16081073804", "16081073804"},
		{"9022886367", "9022886367"},
		{"9023968623", "9023968623"},
		{"7060371430", "7060371430"},
		{"8590284846", "8590284846"},
		{"6313917960", "6313917960"},
		{"16386937738", "16386937738"},
		{"5413986201", "5413986201"},
		{"32021279", "32021279"},
		{"386720048", "386720048"},
		{"99541567397085", "99541567397085"},
		{"16070024213", "16070024213"},
		{"233195621", "233195621"},
		{"13255872505", "13255872505"},
		{"1810456992", "1810456992"},
		{"85549646876912", "85549646876912"},
		{"72295080", "72295080"},
		{"84708805800622", "84708805800622"},
		{"11840815224", "11840815224"},
		{"8563047549", "8563047549"},
		{"560402797", "560402797"},
		{"10154175130", "10154175130"},
		{"16618097044", "16618097044"},
		{"1686099035", "1686099035"},
		{"10538558408", "10538558408"},
	}
	local TINT_OPTIONS = {"Original", "Silver", "Gold", "Red", "Blue", "Green", "Purple", "Black", "Chroma"}
	local TINT_COLORS = {
		Silver = Color3.fromRGB(190, 195, 205), Gold = Color3.fromRGB(255, 200, 60), Red = Color3.fromRGB(230, 40, 40),
		Blue = Color3.fromRGB(50, 110, 255), Green = Color3.fromRGB(60, 220, 90), Purple = Color3.fromRGB(170, 70, 255),
		Black = Color3.fromRGB(25, 25, 28),
	}

	-- ===== weapon skin helpers =====
	local AXV = {Vector3.xAxis, Vector3.yAxis, Vector3.zAxis}
	local function comp(v, i) return (i == 1 and v.X) or (i == 2 and v.Y) or v.Z end
	local function ranks(v) -- axis indices sorted by size, longest first
		local t = {{1, v.X}, {2, v.Y}, {3, v.Z}}
		table.sort(t, function(p, q) return p[2] > q[2] end)
		return t[1][1], t[2][1], t[3][1]
	end
	-- Tool convention guess when nothing better is known: long on X -> tip at +X, long on Z -> tip at -Z (same guess the muzzle code used)
	local function defaultSign(axis) return (axis == 3) and -1 or 1 end
	local SKIN_GROUP = "NEXORA_SKIN"
	pcall(function()
		local PS = game:GetService("PhysicsService")
		pcall(function() PS:RegisterCollisionGroup(SKIN_GROUP) end)
		PS:CollisionGroupSetCollidable(SKIN_GROUP, "Default", false)
	end)
	-- visual-only part: never collides, never touched, never queried, no mass (a colliding skin part launches the character)
	local function lockPart(d)
		pcall(function()
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.Massless = true
			d.CastShadow = false
			d.AssemblyLinearVelocity = Vector3.zero
			d.AssemblyAngularVelocity = Vector3.zero
			d.CollisionGroup = SKIN_GROUP
		end)
	end
	-- strips everything physical or character-like out of a loaded skin model
	local function sanitize(model)
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("Humanoid") or d:IsA("Animator") or d:IsA("Seat") or d:IsA("VehicleSeat") or d:IsA("BodyMover") or d:IsA("RocketPropulsion")
				or d:IsA("Constraint") or d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("ForceField") or d:IsA("Explosion") then
				pcall(function() d:Destroy() end)
			end
		end
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") then lockPart(d) end
		end
		model.DescendantAdded:Connect(function(d)
			if d:IsA("BasePart") then lockPart(d) end
		end)
	end

	local function newWeaponSkin(cfg)
		local S = {on = false, id = cfg.id, model = nil, base = 1, scale = 1, rx = 0, ry = 0, rz = 0, hidden = {}, lastCont = nil, conn = nil, loadId = nil,
			tint = "Original", baseColor = {}, lastRel = CFrame.new(), thrownConn = nil,
			autoFit = true, fitRot = CFrame.new(), fitScale = 1, fitFor = nil,
			upos = Vector3.zero, urot = CFrame.new(), tipFlip = false}
		local folder

		local function ensureFolder()
			if folder and folder.Parent then return folder end
			folder = Instance.new("Folder")
			folder.Name = "NEXORA_SKIN_" .. cfg.kind
			folder.Parent = workspace.CurrentCamera or workspace
			return folder
		end

		local function sizeUp(m)
				pcall(function() m:ScaleTo(S.base * S.scale * S.fitScale) end)
		end

		-- builds S.model for S.id; returns true when a model is ready
		local function load()
			if S.model and S.loadId == S.id then return true end
			if S.model then S.model:Destroy() S.model = nil end
			S.fitFor, S.fitRot, S.fitScale = nil, CFrame.new(), 1
			S.fitSrc, S.fitB1, S.fitA1 = nil, nil, nil
			S.grip, S.hasOwnSound = nil, false
			local obj
			local ok, res = pcall(function() return game:GetObjects("rbxassetid://" .. S.id) end)
			if ok and type(res) == "table" and res[1] then obj = res[1] end
			-- ถ้าสกินเป็น Tool: ใช้ Grip ของมันวางท่าถือเหมือนที่เอนจินวางให้ (ท่าที่ผู้สร้างตั้งไว้) แทนการเดาแกน
			if obj and obj:IsA("Tool") then pcall(function() S.grip = obj.Grip end) end
			if obj then
				for _, d in ipairs(obj:GetDescendants()) do
					if d:IsA("LuaSourceContainer") then pcall(function() d:Destroy() end) end
				end
				if obj:IsA("LuaSourceContainer") then obj = nil end
			end
			local model = Instance.new("Model")
			model.Name = "NEXORA_SKIN_MODEL"
			if obj and obj:IsA("BasePart") then
				obj.Parent = model
			elseif obj then
				for _, c in ipairs(obj:GetChildren()) do c.Parent = model end -- Tool / Accessory / Model / Folder: keep the contents
				obj:Destroy()
			else
					-- fallback: the ID is a mesh. A real MeshPart (CreateMeshPartAsync) has the mesh's true size and its centre on the
					-- part origin, like the game's own Handle, so it lines up in the hand; SpecialMesh is the last resort
					local p
					local okM, mp = pcall(function() return game:GetService("AssetService"):CreateMeshPartAsync("rbxassetid://" .. S.id) end)
					if okM and typeof(mp) == "Instance" and mp:IsA("MeshPart") then
						p = mp
					else
						p = Instance.new("Part")
						p.Size = Vector3.new(1, 1, 1)
						local sm = Instance.new("SpecialMesh")
						sm.MeshType = Enum.MeshType.FileMesh
						sm.MeshId = "rbxassetid://" .. S.id
						sm.Parent = p
					end
					p.Color = Color3.fromRGB(165, 170, 180) -- a bare mesh has no texture: neutral metal until a tint is picked
					p.Material = Enum.Material.Metal
					p.Parent = model
			end
			sanitize(model)
			local main
			for _, d in ipairs(model:GetDescendants()) do
				if d:IsA("BasePart") then
					main = main or ((d.Name == "Handle") and d) or nil
					S.baseColor[d] = d.Color
					d.Anchored = true
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
					d.Massless = true
					d.CastShadow = false
				end
			end
			main = main or model:FindFirstChild("Handle", true) or model:FindFirstChildWhichIsA("BasePart", true)
			if not main then
				model:Destroy()
				return false
			end
			model.PrimaryPart = main
			if not S.grip then -- no Grip to follow: pivot on the model's centre so it rotates/sits around its middle, not an arbitrary part
				pcall(function()
					local bcf = model:GetBoundingBox()
					main.PivotOffset = main.CFrame:ToObjectSpace(bcf)
				end)
			end
			S.sounds = {} -- the model's own Sounds are kept and played on throw / shot (see S.playSound)
			for _, d in ipairs(model:GetDescendants()) do
				if d:IsA("Sound") then
					pcall(function() d:Stop() end)
					S.sounds[#S.sounds + 1] = d
					if not d.Looped then S.hasOwnSound = true end
				end
			end
			S.model, S.loadId = model, S.id
			pcall(function() S.base = model:GetScale() end)
			sizeUp(model)
			return true
		end

		-- the part to follow + the container whose parts get hidden
		local function source()
			local ch = LocalPlayer.Character
			if not (ch and isAlive(LocalPlayer)) then return nil end
			-- 1) Held weapon: follow the real Tool Handle exactly.
			for _, t in ipairs(ch:GetChildren()) do
				if t:IsA("Tool") and cfg.isTool(t) then
					local h = t:FindFirstChild("Handle")
					if h and h:IsA("BasePart") then return h, t, false end
				end
			end
			-- 2) MM2 display reference, when the current game version exposes it.
			local ref = ch:FindFirstChild(cfg.ref)
			local rv = ref and ref:IsA("ObjectValue") and ref.Value
			if rv and rv.Parent then
				local bp = rv:IsA("BasePart") and rv or rv:FindFirstChildWhichIsA("BasePart", true)
				if bp then return bp, rv, false end
			end
			-- 3) Fallback holster position if this game version has no DisplayRef.
			-- Knife sits on the back; sheriff gun sits at the waist. This is a local visual only.
			local torso = ch:FindFirstChild("UpperTorso") or ch:FindFirstChild("Torso")
			if torso and torso:IsA("BasePart") then return torso, nil, true end
			return nil
		end

		local function hideContainer(cont)
			local list = {}
			if cont:IsA("BasePart") then list[1] = cont end
			for _, d in ipairs(cont:GetDescendants()) do
				if d:IsA("BasePart") then list[#list + 1] = d end
			end
			for _, p in ipairs(list) do
				if S.hidden[p] == nil then S.hidden[p] = p.Transparency end
				p.Transparency = 1
			end
		end
		local function restoreHidden()
			for p, tr in pairs(S.hidden) do
				pcall(function() p.Transparency = tr end)
			end
			S.hidden = {}
			S.lastCont = nil
		end

		-- เสียงเดิมของปืน: ถ้าสกินมีเสียงของตัวเอง ปิดเสียงเดิม (Volume 0, เก็บค่าไว้คืนตอนปิดสกิน)
		-- และใช้จังหวะที่เกมเล่นเสียงเดิม (Sound.Played) เป็นตัวสั่งเล่นเสียงสกิน = ตรงกับที่เกมยิงจริง
		local muted, muteConns, actHooked = {}, {}, {}
		local function shotName(n) n = string.lower(n) return string.find(n, "shoot", 1, true) or string.find(n, "shot", 1, true) or string.find(n, "gun", 1, true) or string.find(n, "fire", 1, true) or string.find(n, "bang", 1, true) or string.find(n, "blast", 1, true) end
		local function muteSound(snd)
			if muted[snd] == nil then
				muted[snd] = snd.Volume
				muteConns[#muteConns + 1] = snd.Played:Connect(function() if S.on then S.playSound("shoot") end end)
			end
			snd.Volume = 0
		end
		local function muteIn(c, filter)
			if not c or muteConns[c] then return end
			for _, d in ipairs(c:GetDescendants()) do
				if d:IsA("Sound") and (not filter or shotName(d.Name)) then pcall(muteSound, d) end
			end
			muteConns[c] = c.DescendantAdded:Connect(function(d)
				if S.on and S.hasOwnSound and d:IsA("Sound") and (not filter or shotName(d.Name)) then
					pcall(muteSound, d)
					pcall(function() d:Stop() end)
				end
			end)
		end
		local function unmuteAll()
			for snd, v in pairs(muted) do pcall(function() snd.Volume = v end) end
			for _, cn in pairs(muteConns) do pcall(function() cn:Disconnect() end) end
			for _, cn in pairs(actHooked) do pcall(function() cn:Disconnect() end) end
			muted, muteConns, actHooked = {}, {}, {}
		end

		local function step()
			local m = S.model
			if not (S.on and m) then return end
			local src, cont, holstered = source()
			if not src then
				if m.Parent then m.Parent = nil end
				return
			end
			if not m.Parent then m.Parent = ensureFolder() end
			if os.clock() - (S.lockAt or 0) > 0.5 then -- keep the skin physically inert even if something flips a property
				S.lockAt = os.clock()
				for _, d in ipairs(m:GetDescendants()) do
					if d:IsA("BasePart") then lockPart(d) end
				end
			end
			if cont and cont ~= S.lastCont then
				S.lastCont = cont
				hideContainer(cont)
			end
			for p in pairs(S.hidden) do
				if p.Parent and p.Transparency < 1 then p.Transparency = 1 end -- the game may reset it
			end
			if cfg.kind == "gun" then
				if S.hasOwnSound and cont and cont:IsA("Tool") then
					muteIn(cont, false)
					muteIn(LocalPlayer.Character, true)
					-- the tool has no sound of its own to follow: fall back to the click so the skin still makes its sound
					if not actHooked[cont] and not cont:FindFirstChildWhichIsA("Sound", true) then
						actHooked[cont] = cont.Activated:Connect(function() S.playSound("shoot") end)
					end
				elseif not S.hasOwnSound and next(muted) then
					unmuteAll()
				end
			end
			if cont and cont:IsA("Tool") then
				-- how the held blade sits relative to the body: reused to orient the thrown knife in flight
				local ch = LocalPlayer.Character
				local rootPart = ch and ch:FindFirstChild("HumanoidRootPart")
				if rootPart then S.lastRel = rootPart.CFrame.Rotation:Inverse() * src.CFrame.Rotation end
			end
				if S.tint == "Chroma" and os.clock() - (S.chromaAt or 0) > 0.05 then -- 20 recolours/s is smooth enough
					S.chromaAt = os.clock()
					local col = Color3.fromHSV((os.clock() * 0.25) % 1, 0.9, 1)
					for _, d in ipairs(m:GetDescendants()) do
						if d:IsA("BasePart") then d.Color = col end
					end
				end
			local target = src.CFrame
			local gripped = false
			if S.grip and cont and cont:IsA("Tool") and not holstered then
				-- handle = hand * attachment * Grip^-1 : the real handle already sits right, so swap the real Grip for the skin's
				local okG, realGrip = pcall(function() return cont.Grip end)
				if okG then target = src.CFrame * realGrip * S.grip:Inverse() gripped = true end
			end
			if holstered then
				if cfg.kind == "knife" then
					target = target * CFrame.new(0, 0.18, 0.48) * CFrame.Angles(math.rad(-20), 0, math.rad(18))
				else
					target = target * CFrame.new(0.55, -0.38, 0.12) * CFrame.Angles(0, math.rad(90), math.rad(8))
				end
			end
				if S.autoFit and not gripped and not holstered and cont and cont:IsA("Tool") and src:IsA("BasePart") and (S.fitFor ~= m or S.fitSrc ~= src) then
					-- once per skin + weapon: map the skin's long axis onto the real weapon's, tip onto tip, and match the length.
					-- tip direction: real gun = GunRaycastAttachment1 if present; real knife = whichever way the blade axis faces the camera/body;
					-- skin = an attachment named muzzle/barrel/tip/fire if present. Otherwise the Tool-convention guess (flip button fixes a wrong guess)
					S.fitFor, S.fitSrc = m, src
					local ms = m:GetExtentsSize()
					local a1, a2, a3 = ranks(ms)
					local b1, b2 = ranks(src.Size)
					local realSign = defaultSign(b1)
					if cfg.kind == "gun" then
						local att = cont:FindFirstChild("GunRaycastAttachment1", true)
						if att and att:IsA("Attachment") then
							local lp = (att.Parent and att.Parent:IsA("BasePart")) and src.CFrame:PointToObjectSpace(att.WorldPosition) or att.CFrame.Position
							local c = comp(lp, b1)
							if math.abs(c) > comp(src.Size, b1) * 0.1 then realSign = (c > 0) and 1 or -1 end
						end
					else
						local ch = LocalPlayer.Character
						local root = ch and ch:FindFirstChild("HumanoidRootPart")
						if root then
							local dd = src.CFrame:VectorToWorldSpace(AXV[b1]):Dot(root.CFrame.LookVector)
							if math.abs(dd) > 0.35 then realSign = (dd > 0) and 1 or -1 end
						end
					end
					local skinSign = defaultSign(a1)
					local mainP = m.PrimaryPart
					if mainP then
						local okB, bcf = pcall(function() local c = m:GetBoundingBox() return c end)
						for _, d in ipairs(m:GetDescendants()) do
							if okB and d:IsA("Attachment") and d.Parent and d.Parent:IsA("BasePart") then
								local n = string.lower(d.Name)
								if string.find(n, "muzzle", 1, true) or string.find(n, "barrel", 1, true) or string.find(n, "tip", 1, true) or string.find(n, "fire", 1, true) or string.find(n, "raycast", 1, true) then
									local off = mainP.CFrame:PointToObjectSpace(d.WorldPosition) - mainP.CFrame:PointToObjectSpace(bcf.Position)
									local c = comp(off, a1)
									if math.abs(c) > comp(ms, a1) * 0.1 then skinSign = (c > 0) and 1 or -1 end
									break
								end
							end
						end
					end
					local i1 = AXV[b1] * (realSign * skinSign)
					local i2 = AXV[b2]
					local i3 = i1:Cross(i2) * AXV[a1]:Cross(AXV[a2]):Dot(AXV[a3])
					local cols = {}
					cols[a1], cols[a2], cols[a3] = i1, i2, i3
					S.fitRot = CFrame.fromMatrix(Vector3.zero, cols[1], cols[2], cols[3])
					local ml = comp(ms, a1) / (S.scale * S.fitScale)
					if ml > 0.01 then S.fitScale = math.clamp(comp(src.Size, b1) / ml, 0.5, 3) end
					S.fitUnitLen, S.fitB1, S.fitSign, S.fitA1, S.skinSign = ml, b1, realSign, a1, skinSign
					sizeUp(m)
				end
				local shiftCF, rotCF = CFrame.new(), CFrame.new()
				if S.autoFit and not gripped then
					rotCF = S.fitRot
					if S.fitB1 and not holstered and S.fitSrc == src then
						-- tip anchor: the skin's tip sits on the real weapon's tip whatever the size slider says
						local realHalf = comp(src.Size, S.fitB1) / 2
						local skinHalf = S.fitUnitLen * S.scale * S.fitScale / 2
						shiftCF = CFrame.new(AXV[S.fitB1] * (S.fitSign * (S.tipFlip and -1 or 1)) * (realHalf - skinHalf))
					end
				end
				m:PivotTo(target * CFrame.new(S.upos) * shiftCF * S.urot * rotCF)
			end

			function S.setAutoFit(v)
				S.autoFit = v
				S.fitFor, S.fitSrc, S.fitA1 = nil, nil, nil
				S.fitRot, S.fitScale = CFrame.new(), 1
				if S.model then sizeUp(S.model) end
			end
			function S.setOn(v, row)
			v = (v == true)
			S.on = v
			if S.conn then S.conn:Disconnect() S.conn = nil end
			if S.charConn then S.charConn:Disconnect() S.charConn = nil end
			if not v then
				restoreHidden()
				unmuteAll()
				if S.model then S.model.Parent = nil end
				return
			end
			task.spawn(function()
				local ok = load()
				if not S.on then return end -- switched off while loading
				if not ok then
					S.on = false
					if row then row.set(false) end
					toast("โหลดโมเดลไอดี " .. S.id .. " ไม่ได้", "Could not load model ID " .. S.id)
					return
				end
				S.applyTint()
				S.conn = RunService.RenderStepped:Connect(function() pcall(step) end)
				-- respawn / new round: forget the old character's hidden parts so the new tools get hidden and re-fitted
				S.charConn = LocalPlayer.CharacterAdded:Connect(function()
					S.lastCont, S.hidden, S.fitFor, S.fitSrc = nil, {}, nil, nil
				end)
			end)
		end
		function S.applyTint()
			local m = S.model
			if not m or S.tint == "Chroma" then return end -- Chroma is repainted every frame in step()
			for _, d in ipairs(m:GetDescendants()) do
				if d:IsA("BasePart") then
					if S.tint == "Original" then
						d.Color = S.baseColor[d] or d.Color
					else
						d.Color = TINT_COLORS[S.tint] or d.Color
					end
				end
			end
		end
		function S.setTint(name)
			S.tint = name
			S.applyTint()
		end
			function S.isOn() return S.on and S.model ~= nil end
			-- plays the skin's own sounds whose name contains hint; none match -> the first non-looping one
			function S.playSound(hint)
				if not (S.on and S.model and S.model.Parent and S.sounds) then return end
				if os.clock() - (S.lastPlay or 0) < 0.12 then return end -- the game's own sound and our shot can both ask: play once
				S.lastPlay = os.clock()
				local hints = {hint}
				if cfg.kind == "gun" then hints = {hint, "shot", "fire", "bang", "gun", "blast"} end
				for _, h in ipairs(hints) do
					local played = false
					for _, snd in ipairs(S.sounds) do
						if snd.Parent and string.find(string.lower(snd.Name), h, 1, true) then
							pcall(function() snd:Play() end)
							played = true
						end
					end
					if played then return end
				end
				for _, snd in ipairs(S.sounds) do
					if snd.Parent and not snd.Looped then
						pcall(function() snd:Play() end)
						break
					end
				end
			end
		-- user adjustment in the held weapon's own axes: urot rotates about the skin's centre, upos moves it (studs)
		function S.userRot() return S.urot * ((S.autoFit and not S.grip) and S.fitRot or CFrame.new()) end
		function S.nudge(dx, dy, dz) S.upos = S.upos + Vector3.new(dx, dy, dz) end
		function S.rot90(axis) S.urot = CFrame.fromAxisAngle(AXV[axis], math.rad(90)) * S.urot end
		function S.flipTip()
			local b1 = S.fitB1 or 1
			local ax = (b1 == 2) and 3 or 2 -- an axis perpendicular to the tip axis
			S.urot = CFrame.fromAxisAngle(AXV[ax], math.pi) * S.urot
			S.tipFlip = not S.tipFlip
		end
		function S.resetAdjust() S.upos, S.urot, S.tipFlip = Vector3.zero, CFrame.new(), false end
		-- world position of the skin's tip (gun muzzle / blade point), nil when no skin is showing
		function S.tipPos()
			local m = S.model
			if not (S.on and m and m.Parent and m.PrimaryPart) then return nil end
			local okB, bcf = pcall(function() local c = m:GetBoundingBox() return c end)
			if not okB then return nil end
			local ms = m:GetExtentsSize()
			local a1 = S.fitA1 or ranks(ms)
			local sign = S.skinSign or defaultSign(a1)
			local dir = m.PrimaryPart.CFrame:VectorToWorldSpace(AXV[a1]) * sign
			return bcf.Position + dir * (comp(ms, a1) / 2)
		end
		function S.export()
			return {id = S.id, scale = S.scale, tint = S.tint, autoFit = S.autoFit, flip = S.tipFlip, on = S.on,
				pos = {S.upos.X, S.upos.Y, S.upos.Z}, rot = {S.urot:GetComponents()}}
		end
		function S.import(t)
			if type(t) ~= "table" then return false end
			local idStr = tostring(t.id or ""):gsub("%D", "")
			if idStr ~= "" then S.setId(idStr) end
			S.scale = math.clamp(tonumber(t.scale) or 1, 0.2, 4)
			S.tint = (type(t.tint) == "string") and t.tint or "Original"
			S.autoFit = (t.autoFit ~= false)
			S.tipFlip = (t.flip == true)
			S.fitFor = nil
			if type(t.pos) == "table" and #t.pos == 3 then S.upos = Vector3.new(t.pos[1], t.pos[2], t.pos[3]) end
			if type(t.rot) == "table" and #t.rot == 12 then
				local okR, cf = pcall(function() return CFrame.new(table.unpack(t.rot)) end)
				if okR then S.urot = cf.Rotation end
			end
			if S.model then sizeUp(S.model) S.applyTint() end
			return true
		end
		-- a copy of the skin for the white-blade flight effect + the held-blade orientation relative to the body
		function S.cloneForFlight()
			if not (S.on and S.model) then return nil end
			local c = S.model:Clone()
			c.Parent = ensureFolder()
			return c, S.lastRel
		end
		-- picks a catalog entry: loads it, turns the skin on and syncs the rows (row toggle, id box, tint dropdown)
		function S.select(entry, row, box, dd)
			if entry[3] then
				S.setTint("Chroma")
				if dd then dd:Set("Chroma") end
			elseif S.tint == "Chroma" then
				S.setTint("Original")
				if dd then dd:Set("Original") end
			end
			S.setId(entry[2])
			S.setOn(true, row)
			if row then row.set(true) end
			if box then box.Text = entry[2] end
			toast("สวมสกิน: " .. entry[1], "Skin: " .. entry[1])
		end
		-- the knife the game spawns when WE throw (we hold the knife): hide it and fly the skin model along its CFrame
		function S.watchThrown()
			if S.thrownConn then S.thrownConn:Disconnect() end
			local done = setmetatable({}, {__mode = "k"})
			S.thrownConn = workspace.DescendantAdded:Connect(function(inst)
				if not (S.on and S.model) then return end
				if not (inst:IsA("BasePart") or inst:IsA("Model")) then return end
				local nm = string.lower(inst.Name)
				if not ((Shared.isKnifeName and Shared.isKnifeName(inst.Name)) or string.find(nm, "knife", 1, true) or string.find(nm, "dagger", 1, true)) then return end
				local cam = workspace.CurrentCamera
				if cam and inst:IsDescendantOf(cam) then return end
				local disp = workspace:FindFirstChild("WeaponDisplays")
				if disp and inst:IsDescendantOf(disp) then return end -- the holstered display, not a thrown knife
				if not hasTool(LocalPlayer, CFG.KNIFE_TOOL) then return end -- only the murderer throws knives, so these are ours
				if inst:FindFirstAncestorOfClass("Backpack") or inst:FindFirstAncestorOfClass("Tool") then return end
				-- we hold the knife, so we are the murderer; a knife part appearing within 8 s of our throw is ours, including one
				-- that sticks into a wall or a player (then it may sit inside that player's character)
				local recent = Shared.lastThrowAt ~= nil and os.clock() - Shared.lastThrowAt < 8
				local a = inst.Parent
				while a and a ~= workspace do
					if done[a] then return end
					if not recent and Players:GetPlayerFromCharacter(a) then return end
					a = a.Parent
				end
				local ref = inst:IsA("BasePart") and inst or inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
				if not ref then return end
				local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
				if not (recent or (myRoot and (ref.Position - myRoot.Position).Magnitude < 16)) then return end
				done[inst] = true
				local saved = {}
				if inst:IsA("BasePart") then saved[inst] = inst.Transparency end
				for _, d in ipairs(inst:GetDescendants()) do
					if d:IsA("BasePart") then saved[d] = d.Transparency end
				end
				for p in pairs(saved) do p.Transparency = 1 end
				local clone = S.model:Clone()
				clone.Parent = ensureFolder()
				local p0, t0, moved, c2 = ref.Position, os.clock(), false, nil
				local function finish(restore)
					if c2 then c2:Disconnect() c2 = nil end
					pcall(function() clone:Destroy() end)
					if restore then
						for p, tr in pairs(saved) do pcall(function() p.Transparency = tr end) end
					end
				end
				c2 = RunService.RenderStepped:Connect(function()
					if not ref:IsDescendantOf(workspace) then finish(false) return end
					local el = os.clock() - t0
					if not S.on then finish(true) return end
					if not moved and el > 0.25 then
						-- a knife that stuck right away (close target / wall) is still ours: only give back things that
						-- appeared without a throw of ours and never moved
						if not recent and (ref.Position - p0).Magnitude < 6 then finish(true) return end
						moved = true
					end
					for p in pairs(saved) do
						if p.Parent and p.Transparency < 1 then p.Transparency = 1 end
					end
					clone:PivotTo(ref.CFrame * CFrame.new(S.upos) * S.urot * ((S.autoFit and not S.grip) and S.fitRot or CFrame.new()))
				end)
			end)
		end
		function S.setId(newId)
			newId = tostring(newId or ""):gsub("%D", "")
			if newId == "" or newId == S.id then return end
			S.id = newId
			local was = S.on
			S.setOn(false)
			if S.model then S.model:Destroy() S.model = nil end
			S.loadId = nil
			return was
		end
		function S.setScale(v)
			S.scale = v
			if S.model then sizeUp(S.model) end
		end
		function S.destroy()
			if S.thrownConn then S.thrownConn:Disconnect() S.thrownConn = nil end
			S.setOn(false)
			if S.model then S.model:Destroy() S.model = nil end
			if folder then folder:Destroy() folder = nil end
		end
		return S
	end

	-- ===================== ของที่ย้ายมาจากสคริปต์ RVX =====================
	-- ปุ่มลอยสไตล์กระจกดำ (Wall Hop / Bomb Jump / Free X-Ray), ปลดท่าอีโมททั้งหมด, ฆ่านายอำเภอ, Aimlock, Anti Fling,
	-- คีย์ลัด และ "สกินพิเศษ" (ตัวแสดงสกินของเกมจริง เห็นแค่เรา) ยังไม่ได้ทดสอบกับเกมจริง
	local function buildImported()
		local RS = game:GetService("ReplicatedStorage")
		local UIS = game:GetService("UserInputService")
		local K = makeKit(Pages.player)

		-- ---------- ปุ่มลอย ----------
		local btnGui
		local function ensureBtnGui()
			if btnGui and btnGui.Parent then return btnGui end
			btnGui = new("ScreenGui", {Name = "GUINO1_EXTRABTN", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 52, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}, nil)
			local ok = pcall(function() btnGui.Parent = gethui() end)
			if not ok or not btnGui.Parent then btnGui.Parent = LocalPlayer:WaitForChild("PlayerGui") end
			return btnGui
		end
		local extraBtns = {}
		local function setExtraBtn(key, on, xOff, yScale, label, img, fn)
			if extraBtns[key] then extraBtns[key]:Destroy() extraBtns[key] = nil end
			if not on then return end
			extraBtns[key] = mkFloatBtn(ensureBtnGui(), xOff, nil, fn, label, img, yScale)
		end
		local function setBtnLabel(key, text, color)
			local b = extraBtns[key]
			local l = b and b:FindFirstChild("Label")
			if l then
				l.Text = text
				l.TextColor3 = color or Color3.fromRGB(245, 245, 245)
			end
		end
		onCleanup(function()
			for k, b in pairs(extraBtns) do pcall(function() b:Destroy() end) extraBtns[k] = nil end
			if btnGui then btnGui:Destroy() end
		end)

		local function noWallParams(ignore)
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			rp.FilterDescendantsInstances = ignore
			return rp
		end

		-- ---------- Wall Hop: ปีนกำแพงที่ยืนชิดอยู่ ----------
		local WALL_RANGE, WALL_PUSH, WALL_DEBOUNCE = 4, 14, 0.2
		local wallBusy, wallLast = false, 0
		local function findWall(char, hrp)
			local params = noWallParams({char})
			for _, dir in ipairs({hrp.CFrame.LookVector, hrp.CFrame.RightVector, -hrp.CFrame.RightVector}) do
				local hit = workspace:Raycast(hrp.Position, dir * WALL_RANGE, params)
				if hit and hit.Instance and hit.Instance.CanCollide then return hit end
			end
			return nil
		end
		local function wallFlick(hrp, dir, yawDeg, duration)
			if UIS.MouseBehavior == Enum.MouseBehavior.LockCenter then
				RunService:BindToRenderStep("GUINO1WallFlick", Enum.RenderPriority.Camera.Value + 1, function()
					local part = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
					if part then part.CFrame = CFrame.lookAt(part.Position, part.Position + dir) * CFrame.Angles(0, math.rad(yawDeg), 0) end
				end)
				task.wait(duration)
				pcall(function() RunService:UnbindFromRenderStep("GUINO1WallFlick") end)
				pcall(function() hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + dir) end)
			else
				pcall(function() hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + dir) * CFrame.Angles(0, math.rad(yawDeg), 0) end)
				task.wait(duration)
				pcall(function() hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + dir) end)
			end
		end
		local function wallHop()
			if wallBusy or os.clock() - wallLast < WALL_DEBOUNCE then return end
			local char = LocalPlayer.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if not hrp then return end
			if not findWall(char, hrp) then
				toast("ไม่มีกำแพง ยืนชิดกำแพงก่อน", "No wall: stand next to one first")
				return
			end
			wallBusy = true
			task.spawn(function()
				local function finish() wallBusy = false wallLast = os.clock() end
				local c2 = LocalPlayer.Character
				local hrp2 = c2 and c2:FindFirstChild("HumanoidRootPart")
				local hum = c2 and c2:FindFirstChildOfClass("Humanoid")
				if not (hrp2 and hum) then return finish() end
				local hit = findWall(c2, hrp2)
				if not hit then return finish() end
				local flat = Vector3.new(-hit.Normal.X, 0, -hit.Normal.Z)
				if flat.Magnitude < 0.05 then return finish() end
				local dir = flat.Unit
				local function push()
					pcall(function() hrp2.AssemblyLinearVelocity = Vector3.new(dir.X * WALL_PUSH, hrp2.AssemblyLinearVelocity.Y, dir.Z * WALL_PUSH) end)
					hum.Jump = true
					pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)
				end
				push()
				task.wait(0.12)
				wallFlick(hrp2, dir, 60, 0.08)
				task.wait(0.03)
				push()
				finish()
			end)
		end

		-- ---------- Bomb Jump: กระโดดสูงด้วยของเล่น FakeBomb (คูลดาวน์แสดงบนปุ่ม) ----------
		local BOMB_COOLDOWN = 22
		local bombLast, bombCd = 0, nil
		local function startBombCooldown()
			bombLast = os.clock()
			if bombCd then return end
			bombCd = task.spawn(function()
				while true do
					local left = BOMB_COOLDOWN - (os.clock() - bombLast)
					if left <= 0 then break end
					setBtnLabel("bomb", string.format("%.1fs", left), Color3.fromRGB(124, 124, 134))
					task.wait(0.1)
				end
				setBtnLabel("bomb", "BOMB JUMP")
				bombCd = nil
			end)
		end
		local function bombJump()
			local left = BOMB_COOLDOWN - (os.clock() - bombLast)
			if left > 0 then
				toast(string.format("บอมบ์ยังคูลดาวน์ %.1f วิ", left), string.format("Bomb jump cooldown: %.1f s", left))
				return
			end
			pcall(function()
				local char = LocalPlayer.Character
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				if not (hum and hrp) then return end
				local held = char:FindFirstChildOfClass("Tool")
				local bomb = char:FindFirstChild("FakeBomb")
				if not bomb then
					local bp = LocalPlayer:FindFirstChild("Backpack")
					bomb = bp and bp:FindFirstChild("FakeBomb")
					if bomb then
						hum:EquipTool(bomb)
						task.wait(0.1)
						bomb = char:FindFirstChild("FakeBomb")
					end
				end
				if not bomb then -- ขอของเล่นจากเซิร์ฟเวอร์ (รีโมทตามสคริปต์ RVX ยังไม่ได้ยืนยันกับเกมเวอร์ชันล่าสุด)
					local remotes = RS:FindFirstChild("Remotes")
					local extras = remotes and remotes:FindFirstChild("Extras")
					local replicate = extras and extras:FindFirstChild("ReplicateToy")
					if replicate then
						replicate:InvokeServer("FakeBomb")
						task.wait(0.15)
						bomb = char:FindFirstChild("FakeBomb")
						if not bomb then
							local bp = LocalPlayer:FindFirstChild("Backpack")
							if bp and bp:FindFirstChild("FakeBomb") then
								hum:EquipTool(bp.FakeBomb)
								task.wait(0.1)
								bomb = char:FindFirstChild("FakeBomb")
							end
						end
					end
				end
				if not bomb then
					toast("ขอ FakeBomb ไม่ได้", "Could not get the FakeBomb toy")
					return
				end
				hum:ChangeState(Enum.HumanoidStateType.Jumping)
				task.wait(0.05)
				local remote = bomb:FindFirstChild("Remote")
				if remote then
					local p = hrp.Position
					remote:FireServer(CFrame.new(p.X, p.Y - 3, p.Z), 50)
					startBombCooldown()
				end
				task.wait(0.1)
				hum:ChangeState(Enum.HumanoidStateType.Jumping)
				task.wait(0.1)
				hum:UnequipTools()
				if held and held ~= bomb and held.Name ~= "FakeBomb" then
					task.wait(0.1)
					if held.Parent then pcall(function() hum:EquipTool(held) end) end
				end
			end)
		end
		LocalPlayer.CharacterAdded:Connect(function() bombLast = 0 end)

		-- ---------- Free X-Ray: ทำให้พื้นผิว/กำแพงโปร่งครึ่งหนึ่ง (เห็นแค่เรา) ----------
		local xrayOn, xrayWas, xrayConn = false, {}, nil
		local function xrayApply(part)
			if part:IsA("BasePart") and part.Transparency < 0.5 then
				local model = part:FindFirstAncestorWhichIsA("Model")
				if not (model and Players:GetPlayerFromCharacter(model)) then
					if xrayWas[part] == nil then xrayWas[part] = part.Transparency end
					part.Transparency = 0.5
				end
			end
		end
		local function setXray(on)
			xrayOn = on
			if on then
				task.spawn(function()
					local n = 0
					for _, d in ipairs(workspace:GetDescendants()) do
						xrayApply(d)
						n += 1
						if n % 400 == 0 then task.wait() end -- ไม่ให้ค้างทั้งเฟรม
					end
				end)
				if not xrayConn then xrayConn = workspace.DescendantAdded:Connect(xrayApply) end
				setBtnLabel("xray", "X-RAY ON", Color3.fromRGB(250, 204, 21))
			else
				if xrayConn then xrayConn:Disconnect() xrayConn = nil end
				for part, orig in pairs(xrayWas) do
					pcall(function() if part.Parent then part.Transparency = orig end end)
				end
				xrayWas = {}
				setBtnLabel("xray", "FREE X-RAY")
			end
		end
		onCleanup(function() setXray(false) end)

		K.section("// ปุ่มลอยกระจกดำ", "// GLASS FLOAT BUTTONS")
		K.toggle("ปุ่ม Wall Hop (ปีนกำแพง)", "Wall Hop button (climb the wall)", false, function(v)
			setExtraBtn("wall", v, -14, 0.7, "WALL HOP", "rbxassetid://100467452364672", wallHop)
		end)
		K.toggle("ปุ่ม Bomb Jump (กระโดดสูง แสดงคูลดาวน์)", "Bomb Jump button (high jump, shows cooldown)", false, function(v)
			setExtraBtn("bomb", v, -90, 0.7, "BOMB JUMP", "rbxthumb://type=Asset&w=150&h=150&id=342187115", bombJump)
		end)
		K.toggle("ปุ่ม Free X-Ray (มองทะลุกำแพง)", "Free X-Ray button (see through walls)", false, function(v)
			setExtraBtn("xray", v, -166, 0.7, "FREE X-RAY", "rbxassetid://340313896", function() setXray(not xrayOn) end)
			if not v and xrayOn then setXray(false) end
		end)
		K.status("ปุ่มลากย้ายตำแหน่งได้ Bomb Jump ใช้ของเล่น FakeBomb ของเกม (ถ้าไม่ได้ ให้ดูข้อความแจ้ง) ยังไม่ได้ทดสอบกับเกมจริง",
			"Buttons are draggable. Bomb Jump uses the game's FakeBomb toy (a toast says if it cannot get it). Not tested live", 48)

		-- ---------- ปลดล็อคท่าอีโมททั้งหมด ----------
		K.section("// ของเสริมจากสคริปต์ RVX", "// EXTRAS FROM THE RVX SCRIPT")
		K.buttons({{"ปลดล็อคอีโมททั้งหมด", "Unlock all emotes", function()
			local ok, err = pcall(function()
				local emotes = require(RS.Database.Sync).Emotes
				local changeInv = RS.Remotes.Inventory.ChangeInventoryItem
				local n = 0
				for i in pairs(emotes) do
					firesignal(changeInv.OnClientEvent, "Emotes", i, 1)
					n += 1
				end
				toast("ปลดล็อคอีโมท " .. n .. " ท่า (ฝั่งเรา)", "Unlocked " .. n .. " emotes (client side)")
			end)
			if not ok then toast("ปลดล็อคไม่ได้: " .. tostring(err), "Could not unlock: " .. tostring(err)) end
		end}})

		-- ---------- ฆ่านายอำเภอ: ดึงนายอำเภอมาอยู่หน้าเรา ----------
		local function killSheriff()
			local _, _, myRoot = myParts()
			if not myRoot then return end
			equipTool(CFG.KNIFE_TOOL)
			local sh = findRolePlayer("sheriff")
			local er = sh and (playerRoot(sh))
			if not er then
				toast("ไม่เจอนายอำเภอ", "Sheriff not found")
				return
			end
			task.spawn(function()
				for _ = 1, 15 do
					if er.Parent and myRoot.Parent then er.CFrame = myRoot.CFrame * CFrame.new(0, 0, -3) end
					task.wait(0.03)
				end
			end)
		end
		Shared.killSheriff = killSheriff -- button lives in the Murderer tab

		-- ---------- คีย์ลัด (E ยิง / F ปามีด / R ฆ่านายอำเภอ / G ดูดปืน) ----------
		local keysOn = false
		K.toggle("คีย์ลัด: E ยิง / F ปามีด / R ฆ่านายอำเภอ / G ดูดปืน", "Hotkeys: E shoot / F throw / R kill sheriff / G pull gun", false, function(v) keysOn = v end)
		local keyConn = UIS.InputBegan:Connect(function(input, processed)
			if processed or not keysOn then return end
			local k = input.KeyCode
			if k == Enum.KeyCode.E then if Shared.shoot then Shared.shoot() end
			elseif k == Enum.KeyCode.F then if Shared.throw then Shared.throw() end
			elseif k == Enum.KeyCode.R then killSheriff()
			elseif k == Enum.KeyCode.G then if Shared.pull then pcall(Shared.pull) end end
		end)
		onCleanup(function() keyConn:Disconnect() end)

		-- ===================== สกินพิเศษ (ตัวแสดงสกินของเกมจริง) =====================
		-- engine ด้านล่างคือโค้ดเดิมจากสคริปต์ RVX: ดึงรายการโมเดลสกินจาก 128bit/weapon.lua (ไฟล์ในเครื่อง) หรือจาก
		-- https://raw.githubusercontent.com/kroxn/visual/refs/heads/main/weapon.lua แล้วรันด้วย loadstring
		-- ผมเปิดไฟล์นั้นตรวจไม่ได้ จึงไม่ดาวน์โหลดจนกว่าจะกดเปิดสวิตช์ และเพิ่มสกินเข้าคลังฝั่งเราเท่านั้น
		local localPlayer, runService, replicatedStorage = LocalPlayer, RunService, RS
		local collectionService = game:GetService("CollectionService")
		local insertService = game:GetService("InsertService")
		local function notify(title, msg) toast(title .. ": " .. msg, title .. ": " .. msg) end
		-- WEAPON SKIN PAGE  (MM2Viz — Onyx port)
		-- ============================================================
		local MM2Viz = { active=false, conns={}, api=nil, ui=nil }

		local function mm2vizDestroy()
		    MM2Viz.active = false
		    for _, c in ipairs(MM2Viz.conns) do pcall(function() c:Disconnect() end) end
		    MM2Viz.conns = {}
		    MM2Viz.api = nil
		    if MM2Viz.ui then pcall(MM2Viz.ui.cleared) end
		end

		local function mm2vizStart()
		    if MM2Viz.active then mm2vizDestroy() end
		    MM2Viz.active = true

		    local ok_eq, EquipService   = pcall(function() return require(replicatedStorage:WaitForChild("ClientServices"):WaitForChild("EquipService")) end)
		    local ok_sy, Sync           = pcall(function() return require(replicatedStorage:WaitForChild("Database"):WaitForChild("Sync")) end)
		    local ok_pd, ProfileData    = pcall(function() return require(replicatedStorage:WaitForChild("Modules"):WaitForChild("ProfileData")) end)
		    local ok_rc, invDataChanged = pcall(function() return replicatedStorage:WaitForChild("Remotes"):WaitForChild("Inventory"):WaitForChild("InventoryDataChanged") end)

		    if not (ok_eq and ok_sy and ok_pd and ok_rc) then
		        notify("MM2Viz", "โหลด services ไม่ได้ — เข้าเกมก่อนนะ", "Error", 5)
		        MM2Viz.active = false; return
		    end
		    local weapons = Sync.Weapons

		    -- fetch mesh data
		    local function httpGet(url)
		        local ok2, r2 = pcall(function() return game:HttpGet(url, true) end)
		        if ok2 and type(r2)=="string" and #r2>0 then return r2 end
		        local req = syn and syn.request or request or http_request or (http and http.request)
		        if not req then return nil end
		        local ok3, r3 = pcall(req, { Url=url, Method="GET" })
		        if ok3 and type(r3)=="table" and type(r3.Body)=="string" and #r3.Body>0 then return r3.Body end
		        return nil
		    end

		    local lua_src
		    if isfile and readfile and pcall(isfile,"128bit/weapon.lua") and isfile("128bit/weapon.lua") then
		        local ok2,r2 = pcall(readfile,"128bit/weapon.lua")
		        if ok2 and type(r2)=="string" and #r2>100000 then lua_src=r2 end
		    end
		    if not lua_src then lua_src = httpGet("https://raw.githubusercontent.com/kroxn/visual/refs/heads/main/weapon.lua") end
		    if not lua_src then notify("MM2Viz","โหลด mesh data ไม่ได้","Error",5); MM2Viz.active=false; return end

		    local chunk,err = loadstring(lua_src.."\nreturn MESHES_FULL")
		    if not chunk then notify("MM2Viz","compile error: "..tostring(err),"Error",5); MM2Viz.active=false; return end

		    if writefile then pcall(function()
		        if makefolder and isfolder and not isfolder("128bit") then makefolder("128bit") end
		        writefile("128bit/weapon.lua", lua_src)
		    end) end

		    local MESHES_RAW = chunk()
		    if type(MESHES_RAW)~="table" or not next(MESHES_RAW) then
		        notify("MM2Viz","weapon.lua ได้ตาราง empty","Error",5); MM2Viz.active=false; return
		    end

		    local tblAll = {}
		    for k,v in pairs(MESHES_RAW) do tblAll[k]=v end
		    -- SweetChroma → Sweet patch
		    local sc = tblAll.SweetChroma
		    if sc and sc.Model and not tblAll.Sweet then
		        local function cloneNode(n)
		            local t2={Class=n.Class,Id=n.Id,Name=n.Name,Props=n.Props,Tags=n.Tags}
		            if n.Children then t2.Children={}
		                for _,c in ipairs(n.Children) do
		                    if not(c.Class=="Decal" and c.Name=="Chroma") then t2.Children[#t2.Children+1]=cloneNode(c) end
		                end
		            end; return t2
		        end
		        local m2={}; for k2,v2 in pairs(sc.Meta or {}) do m2[k2]=v2 end; m2.Chroma=nil
		        tblAll.Sweet={Complete=false,Meta=m2,Model=cloneNode(sc.Model)}
		    end

		    local rarityOk={Godly=true,Ancient=true}
		    local MESHES={}
		    for k,v in pairs(tblAll) do
		        local wd=weapons[k]
		        if type(wd)=="table" and (wd.ItemType=="Knife" or wd.ItemType=="Gun") and rarityOk[wd.Rarity] and wd.ItemName and wd.ItemName~="" then
		            MESHES[k]=v
		        end
		    end

		    -- helpers
		    local identCF = CFrame.identity
		    local chromaColors={Color3.fromRGB(255,0,0),Color3.fromRGB(255,255,0),Color3.fromRGB(0,255,0),Color3.fromRGB(0,255,255),Color3.fromRGB(0,0,255),Color3.fromRGB(255,0,255)}
		    local chromaTex="rbxassetid://18363392181"
		    local function chromaLerp(t) local n=#chromaColors; local p=t%n; local i=math.floor(p); return chromaColors[i+1]:Lerp(chromaColors[(i+1)%n+1],p-i) end
		    local function isChromaSkin(key,sd) return (sd.Meta and sd.Meta.Chroma==true) or (key:sub(-6)=="Chroma") end
		    local function trimStr(s) return type(s)=="string" and s:gsub("^%s+",""):gsub("%s+$","") or s end

		    local function applyProps(inst,props,skip)
		        for k,v in pairs(props) do
		            if not(skip and skip[k]) then
		                if k=="MeshId" or k=="TextureId" or k=="TextureID" or k=="Texture" then v=trimStr(v) end
		                pcall(function() inst[k]=v end)
		            end
		        end
		    end
		    local function makeMeshPart(meshId,size)
		        local id=trimStr(meshId or ""); local mp
		        pcall(function() mp=insertService:CreateMeshPartAsync(id,Enum.CollisionFidelity.Box,Enum.RenderFidelity.Precise) end)
		        if mp then pcall(function() mp.Size=size end); return mp end
		        local p=Instance.new("Part"); p.Size=size or Vector3.one
		        local sm=Instance.new("SpecialMesh"); sm.MeshType=Enum.MeshType.FileMesh; pcall(function() sm.MeshId=id end); sm.Parent=p; return p
		    end

		    local chromaTags={ChromaPart="part",ChromaDecal="decal",ChromaFire="fire"}
		    local function tagChroma(inst,node) if not(inst and node.Tags) then return end for _,tag in ipairs(node.Tags) do local a=chromaTags[tag]; if a then pcall(function() inst:SetAttribute("MM2Chroma",a) end) end end end

		    local function startChroma(root2)
		        local parts,decals,fires={},{},{}
		        for _,d in ipairs(root2:GetDescendants()) do
		            local a=d:GetAttribute("MM2Chroma")
		            if a then
		                if a=="part" then parts[#parts+1]=d
		                elseif a=="decal" and d:IsA("Decal") then pcall(function() d.Texture=chromaTex end); decals[#decals+1]=d
		                elseif a=="fire" then fires[#fires+1]=d end
		            end
		        end
		        if #parts==0 and #decals==0 and #fires==0 then return nil end
		        return runService.Heartbeat:Connect(function()
		            local col=chromaLerp(os.clock())
		            for _,d in ipairs(decals) do d.Color3=col end
		            local ni=math.floor(os.clock()*1.8)
		            for i,p in ipairs(parts) do p.Color=chromaColors[(ni+i-1)%#chromaColors+1] end
		            for _,f in ipairs(fires) do if f:IsA("Fire") then f.Color=col elseif f:IsA("BasePart") then f.Color=col end end
		        end)
		    end

		    local weldClasses={WeldConstraint=true,Weld=true,Motor6D=true,RigidConstraint=true,Bone=true,Snap=true,ManualWeld=true,Rotate=true,RotateP=true,RotateV=true}
		    local function buildNode(nd)
		        if weldClasses[nd.Class] then return nil end
		        local inst
		        if nd.Class=="MeshPart" then
		            inst=makeMeshPart(nd.Props.MeshId,nd.Props.Size); applyProps(inst,nd.Props,{MeshId=true,Size=true,RelCF=true,CanCollide=true})
		        else
		            local ok2,r2=pcall(Instance.new,nd.Class); if not ok2 or not r2 then return nil end
		            inst=r2; applyProps(inst,nd.Props,{RelCF=true})
		        end
		        if nd.Name then pcall(function() inst.Name=nd.Name end) end
		        tagChroma(inst,nd); return inst
		    end

		    local function buildChildren(nd,parentInst,container,idMap,parts_list,beams_list)
		        for _,child in ipairs(nd.Children or {}) do
		            local inst=buildNode(child)
		            if inst then
		                idMap[child.Id]=inst
		                if inst:IsA("BasePart") then
		                    inst.Anchored=false;inst.CanCollide=false;inst.CanQuery=false;inst.CanTouch=false;inst.Massless=true
		                    parts_list[#parts_list+1]={inst=inst,relcf=child.Props.RelCF}; inst.Parent=container
		                    buildChildren(child,inst,container,idMap,parts_list,beams_list)
		                elseif inst:IsA("Attachment") then
		                    if child.Props.RelCF then pcall(function() inst.CFrame=child.Props.RelCF end) end
		                    inst.Parent=container; buildChildren(child,inst,container,idMap,parts_list,beams_list)
		                elseif inst:IsA("Beam") or inst:IsA("Trail") then
		                    inst.Parent=parentInst; beams_list[#beams_list+1]={inst=inst,a0=child.Att0,a1=child.Att1}
		                    buildChildren(child,inst,container,idMap,parts_list,beams_list)
		                else inst.Parent=parentInst; buildChildren(child,inst,container,idMap,parts_list,beams_list) end
		            else buildChildren(child,parentInst,container,idMap,parts_list,beams_list) end
		        end
		    end

		    local function buildFromModel(sd)
		        local model=sd.Model; if not model then return nil end
		        local root_part
		        if model.Class=="MeshPart" then root_part=makeMeshPart(model.Props.MeshId,model.Props.Size); applyProps(root_part,model.Props,{MeshId=true,Size=true,RelCF=true,CanCollide=true})
		        else root_part=Instance.new("Part"); applyProps(root_part,model.Props,{RelCF=true,CanCollide=true}) end
		        if model.Name then pcall(function() root_part.Name=model.Name end) end
		        tagChroma(root_part,model)
		        root_part.Anchored=false;root_part.CanCollide=false;root_part.CanQuery=false;root_part.CanTouch=false;root_part.Massless=true
		        local idMap={[model.Id]=root_part}; local parts_list,beams_list={},{}
		        buildChildren(model,root_part,root_part,idMap,parts_list,beams_list)
		        for _,beam in ipairs(beams_list) do
		            if beam.a0 and idMap[beam.a0] then pcall(function() beam.inst.Attachment0=idMap[beam.a0] end) end
		            if beam.a1 and idMap[beam.a1] then pcall(function() beam.inst.Attachment1=idMap[beam.a1] end) end
		        end
		        return {root=root_part,parts=parts_list}
		    end

		    local function buildFromDisplay(sd)
		        local display=sd.Display or {}; local rootDef,specMeshes,decals,effects=nil,{},{},{}
		        for _,item in ipairs(display) do
		            if item.Path=="(root)" then rootDef=item
		            elseif item.Class=="SpecialMesh" then specMeshes[#specMeshes+1]=item
		            elseif item.Class=="Decal" or item.Class=="Texture" then decals[#decals+1]=item
		            elseif ({ParticleEmitter=true,Fire=true,Smoke=true,Sparkles=true})[item.Class] then effects[#effects+1]=item end
		        end
		        if not rootDef then return nil end
		        local root_part
		        if rootDef.Class=="MeshPart" then root_part=makeMeshPart(rootDef.Props.MeshId,rootDef.Props.Size); applyProps(root_part,rootDef.Props,{MeshId=true,Size=true,CanCollide=true})
		        else
		            root_part=Instance.new("Part"); root_part.Size=rootDef.Props.Size or Vector3.one; applyProps(root_part,rootDef.Props,{Size=true,CanCollide=true})
		            for _,sm in ipairs(specMeshes) do local mesh=Instance.new("SpecialMesh"); mesh.MeshType=Enum.MeshType.FileMesh; applyProps(mesh,sm.Props); mesh.Parent=root_part end
		        end
		        root_part.Anchored=false;root_part.CanCollide=false;root_part.CanQuery=false;root_part.CanTouch=false;root_part.Massless=true
		        if rootDef.Name then pcall(function() root_part.Name=rootDef.Name end) end
		        for _,d in ipairs(decals) do local dec=Instance.new("Decal"); applyProps(dec,d.Props); if d.Name then pcall(function() dec.Name=d.Name end) end; dec.Parent=root_part end
		        for _,eff in ipairs(effects) do local ok2,inst=pcall(Instance.new,eff.Class); if ok2 and inst then applyProps(inst,eff.Props); if eff.Name then pcall(function() inst.Name=eff.Name end) end; inst.Parent=root_part end end
		        return {root=root_part,parts={}}
		    end

		    local function buildSkinModel(sd)
		        if sd.Model   then return buildFromModel(sd)   end
		        if sd.Display then return buildFromDisplay(sd) end
		        return nil
		    end

		    local function placeAndWeld(built,cf)
		        pcall(function() built.root.CFrame=cf end)
		        for _,p in ipairs(built.parts) do
		            if p.relcf then pcall(function() p.inst.CFrame=cf*p.relcf end) end
		            local wc=Instance.new("WeldConstraint"); wc.Part0=p.inst; wc.Part1=built.root; wc.Parent=p.inst
		        end
		        return built.root
		    end

		    local function hideInst(list,inst)
		        if inst:IsA("BasePart") or inst:IsA("Decal") then list[#list+1]={inst=inst,prop="Transparency",val=inst.Transparency}; pcall(function() inst.Transparency=1 end)
		        elseif inst:IsA("ParticleEmitter") or inst:IsA("Trail") or inst:IsA("Beam") or inst:IsA("Fire") or inst:IsA("Smoke") or inst:IsA("Sparkles") then
		            list[#list+1]={inst=inst,prop="Enabled",val=inst.Enabled}; pcall(function() inst.Enabled=false end) end
		    end
		    local function restoreHidden(list) for _,h in ipairs(list) do pcall(function() h.inst[h.prop]=h.val end) end end
		    local function lockHidden(list)
		        local conns={}
		        for _,h in ipairs(list) do
		            local inst,prop=h.inst,h.prop
		            conns[#conns+1]=inst:GetPropertyChangedSignal(prop):Connect(function()
		                if prop=="Enabled" then if inst.Enabled then inst.Enabled=false end
		                elseif inst.Transparency~=1 then inst.Transparency=1 end
		            end)
		        end; return conns
		    end
		    local function disconnectConns(c) for _,v in ipairs(c or {}) do pcall(function() v:Disconnect() end) end end

		    local function getSkinMeshId(sd)
		        if sd.Model then
		            local m=sd.Model; if m.Class=="MeshPart" then return trimStr(m.Props.MeshId or "") end
		            for _,c in ipairs(m.Children or {}) do if c.Class=="SpecialMesh" then return trimStr(c.Props.MeshId or "") end end
		            return ""
		        end
		        for _,d in ipairs(sd.Display or {}) do
		            if d.Path=="(root)" and d.Class=="MeshPart" then return trimStr(d.Props.MeshId or "") end
		            if d.Class=="SpecialMesh" then return trimStr(d.Props.MeshId or "") end
		        end; return ""
		    end
		    local function getMeshId(part)
		        if not part then return "" end
		        if part:IsA("MeshPart") then return trimStr(part.MeshId or "") end
		        local sm=part:FindFirstChildWhichIsA("SpecialMesh",true); return sm and trimStr(sm.MeshId or "") or ""
		    end

		    local gripOffsets={
		        Gun_ZYX=CFrame.new(0.12991,-3e-05,0.075,1,0,0,0,0.70713,0.70708,0,-0.70708,0.70713),
		        Gun_ZXY=CFrame.new(0.12991,0,0.07501,2e-05,-0.5,-0.86603,1,-4e-05,5e-05,-6e-05,-0.86603,0.5),
		        Gun_XYZ=CFrame.new(-0.22989,0.09821,0.1,1e-05,0.98481,-0.17362,-1e-05,0.17362,0.98481,1,-1e-05,1e-05),
		        Knife_YXZ=CFrame.new(0,0,0,-0.0446,-0.00031,-0.99901,0.03549,0.99937,-0.00189,0.99837,-0.03553,-0.04456),
		        Knife_ZYX=CFrame.new(0.00151,-0.12701,-0.15448,-0.99867,0.03727,0.03568,-0.04098,-0.15276,-0.98741,-0.03135,-0.98756,0.15409),
		        Knife_ZXY=CFrame.new(0.00151,-0.12701,-0.15448,-0.99867,0.03727,0.03568,-0.04098,-0.15276,-0.98741,-0.03135,-0.98756,0.15409),
		    }
		    local function sortAxes(sVec)
		        if not sVec then return nil end
		        local a={{sVec.X,"X"},{sVec.Y,"Y"},{sVec.Z,"Z"}}; table.sort(a,function(x,y) return x[1]>y[1] end)
		        return a[1][2]..a[2][2]..a[3][2]
		    end
		    local function getSkinSize(sd)
		        if sd.Model then return sd.Model.Props and sd.Model.Props.Size end
		        for _,d in ipairs(sd.Display or {}) do if d.Path=="(root)" then return d.Props and d.Props.Size end end
		    end
		    local function findCustomAttCF(node)
		        for _,c in ipairs(node.Children or {}) do
		            if c.Class=="Attachment" and c.Name=="CustomAttachment" and c.Props and c.Props.RelCF then return c.Props.RelCF end
		            local r=findCustomAttCF(c); if r then return r end
		        end
		    end
		    local learnedGrips=_G.__MM2VizLearned or {}; _G.__MM2VizLearned=learnedGrips
		    local function learnGrip(part)
		        local mid=getMeshId(part); local att=part:FindFirstChild("CustomAttachment") or part:FindFirstChildWhichIsA("Attachment")
		        if mid~="" and att then learnedGrips[mid]=att.CFrame end
		    end
		    local function getGripOffset(key,sd,slotType)
		        if sd.Model then return findCustomAttCF(sd.Model) or identCF end
		        local smid=getSkinMeshId(sd)
		        if smid~="" and learnedGrips[smid] then return learnedGrips[smid] end
		        local ax=sortAxes(getSkinSize(sd)); return ax and gripOffsets[(type(weapons[key])=="table" and weapons[key].ItemType or slotType).."_"..ax] or identCF
		    end
		    local function getDisplayGripCF(dispRef,gripOff)
		        local att=dispRef:FindFirstChild("CustomAttachment") or dispRef:FindFirstChildWhichIsA("Attachment")
		        return dispRef.CFrame*(att and att.CFrame or identCF)*gripOff:Inverse()
		    end

		    local overlayState={}; local equippedSkins={}; local slotVer={Knife=0,Gun=0}

		    local function clearSlot(slotType)
		        local st=overlayState[slotType]; if not st then return end
		        if st.chroma then pcall(function() st.chroma:Disconnect() end) end
		        if st.overlay then pcall(function() st.overlay:Destroy() end) end
		        disconnectConns(st.guards); restoreHidden(st.hidden); overlayState[slotType]=nil
		    end

		    local function getDisplayRef(slotType)
		        local c2=localPlayer.Character; if not c2 then return nil end
		        local ov=c2:FindFirstChild("DisplayRef"..slotType); return ov and ov.Value or nil
		    end
		    local function waitDisplayRef(slotType,t)
		        local dl=os.clock()+(t or 1.5)
		        while os.clock()<dl do local d=getDisplayRef(slotType); if d then return d end; task.wait(0.05) end
		        return getDisplayRef(slotType)
		    end

		    local function applyOverlay(slotType,skinKey)
		        if overlayState[slotType] and equippedSkins[slotType]==skinKey and skinKey~=nil then return end
		        slotVer[slotType]=(slotVer[slotType] or 0)+1; local ver=slotVer[slotType]
		        clearSlot(slotType); equippedSkins[slotType]=skinKey
		        local sd=skinKey and MESHES[skinKey]; if not sd then return end
		        local dr=getDisplayRef(slotType) or waitDisplayRef(slotType,1.5)
		        if slotVer[slotType]~=ver then return end; if not dr then return end
		        learnGrip(dr)
		        if getMeshId(dr)==getSkinMeshId(sd) and getMeshId(dr)~="" then return end
		        local gripCF=getGripOffset(skinKey,sd,slotType)
		        local hidden={}; hideInst(hidden,dr); for _,d in ipairs(dr:GetDescendants()) do hideInst(hidden,d) end
		        local built=buildSkinModel(sd)
		        if not built or not built.root or slotVer[slotType]~=ver or not dr.Parent then restoreHidden(hidden); if built and built.root then built.root:Destroy() end; return end
		        local placed=placeAndWeld(built,getDisplayGripCF(dr,gripCF))
		        placed:SetAttribute("MM2VizOverlay",true); placed:SetAttribute("MM2VizSlot",slotType); placed.Parent=dr.Parent or dr
		        local wc=Instance.new("WeldConstraint"); wc.Part0=placed; wc.Part1=dr; wc.Parent=placed
		        local cc=isChromaSkin(skinKey,sd) and startChroma(placed) or nil
		        overlayState[slotType]={overlay=placed,hidden=hidden,chroma=cc,guards=lockHidden(hidden)}
		    end

		    -- tool handle overlay
		    local toolOverState={}
		    local function applyToolOverlay(tool,slotType)
		        if toolOverState[tool] then return end
		        local handle=tool:FindFirstChild("Handle") or tool:WaitForChild("Handle",5); if not handle then return end
		        local sk=ProfileData.Weapons.Equipped[slotType]; local sd=sk and MESHES[sk]; if not sd then return end
		        learnGrip(handle)
		        local built=buildSkinModel(sd); if not built or not built.root then return end
		        local hidden={}; hideInst(hidden,handle); for _,d in ipairs(handle:GetDescendants()) do hideInst(hidden,d) end
		        placeAndWeld(built,handle.CFrame*getGripOffset(sk,sd,slotType)); built.root.Parent=handle
		        local wc=Instance.new("WeldConstraint"); wc.Part0=built.root; wc.Part1=handle; wc.Parent=built.root
		        local cc=isChromaSkin(sk,sd) and startChroma(built.root) or nil
		        toolOverState[tool]={overlay=built.root,hidden=hidden,chroma=cc,guards=lockHidden(hidden)}
		    end
		    local function removeToolOverlay(tool)
		        local st=toolOverState[tool]; if not st then return end
		        if st.chroma then pcall(function() st.chroma:Disconnect() end) end
		        if st.overlay then pcall(function() st.overlay:Destroy() end) end
		        disconnectConns(st.guards); restoreHidden(st.hidden); toolOverState[tool]=nil
		    end
		    local function isLocalTool(tool)
		        if tool:IsDescendantOf(localPlayer) then return true end
		        local c2=localPlayer.Character; return c2~=nil and tool:IsDescendantOf(c2)
		    end

		    -- baseline
		    if not _G.__MM2VizBaseline then
		        local bl={}; for k,v in pairs(ProfileData.Weapons.Owned) do bl[k]=v end; _G.__MM2VizBaseline=bl
		    end
		    if not _G.__MM2VizBaselineEq then _G.__MM2VizBaselineEq={Knife=ProfileData.Weapons.Equipped.Knife,Gun=ProfileData.Weapons.Equipped.Gun} end
		    local mM2VizBaseline=_G.__MM2VizBaseline; local mM2VizBaselineEq=_G.__MM2VizBaselineEq

		    local function spawnSkin(key,n)
		        local owned=ProfileData.Weapons.Owned; owned[key]=(owned[key] or 0)+(n or 1)
		        pcall(function() invDataChanged:Fire("Weapons",key,owned[key]) end)
		    end
		    local function despawnAll()
		        local owned=ProfileData.Weapons.Owned
		        for k in pairs(MESHES) do local bl=mM2VizBaseline[k]; if owned[k]~=bl then owned[k]=bl; pcall(function() invDataChanged:Fire("Weapons",k,owned[k] or 0) end) end end
		        for _,slotType in ipairs({"Knife","Gun"}) do
		            local eq=ProfileData.Weapons.Equipped[slotType]
		            if eq and owned[eq]==nil then
		                local fb=mM2VizBaselineEq[slotType]
		                if not(fb and owned[fb]) then fb=nil; for k in pairs(owned) do local wd=weapons[k]; if type(wd)=="table" and wd.ItemType==slotType then fb=k; break end end end
		                if not fb then fb=slotType=="Knife" and "DefaultKnife" or "DefaultGun" end
		                ProfileData.Weapons.Equipped[slotType]=fb; pcall(function() EquipService.EquippedChanged:Fire(slotType,fb) end)
		            end
		        end
		    end

		    -- sorted list
		    local skinList={}
		    for k in pairs(MESHES) do
		        local wd=weapons[k]; skinList[#skinList+1]={key=k,name=type(wd)=="table" and wd.ItemName or k,type=type(wd)=="table" and wd.ItemType or "",rarity=type(wd)=="table" and wd.Rarity or "",chroma=isChromaSkin(k,MESHES[k])}
		    end
		    table.sort(skinList,function(a,b) if a.type~=b.type then return a.type<b.type end; if a.rarity~=b.rarity then return a.rarity<b.rarity end; return a.name:lower()<b.name:lower() end)

		    -- ---- รายการสกินสำหรับตัวเลือกแบบการ์ดรูปของ rvx (รูปดึงแบบเดียวกับ Onyx) ----
		    -- รูปมาจาก weapons[key].Image / weapons[key].ItemID ก่อน แล้วค่อยใช้ Meta ของสกิน (ตัว Chroma ใช้ Meta ของสกินฐาน)
		    local function thumb(id)
		        return ("rbxthumb://type=Asset&w=150&h=150&id=%s"):format(("%.0f"):format(tonumber(id) or 0))
		    end
		    local function chromaBase(key) return key:match("^(.-)Chroma$") or key:match("^Chroma(.+)$") end
		    local function metaImage(key)
		        local base = chromaBase(key)
		        local meta = (base and MESHES[base] and MESHES[base].Meta) or (MESHES[key] and MESHES[key].Meta)
		        if not meta then return nil end
		        if meta.ItemID then return thumb(meta.ItemID) end
		        return meta.Image
		    end
		    local function skinImage(key)
		        local wd = weapons[key]
		        if type(wd) == "table" then
		            local image = type(wd.Image) == "string" and wd.Image or nil
		            if image and (image:find("rbxassetid") or image:find("rbxthumb")) then return image end
		            if image then
		                local id = image:match("[Aa]sset[Ii][Dd]=(%d+)") or image:match("[?&]id=(%d+)")
		                if id then return thumb(id) end
		            end
		            if tonumber(wd.ItemID) then return thumb(wd.ItemID) end
		        end
		        return metaImage(key) or ""
		    end

		    local rarityRank = { Ancient = 1, Godly = 2 }
		    local ordered = {}
		    for _, item in ipairs(skinList) do ordered[#ordered + 1] = item end
		    table.sort(ordered, function(a, b)
		        local ra, rb = rarityRank[a.rarity] or 3, rarityRank[b.rarity] or 3
		        if ra ~= rb then return ra < rb end
		        return a.name:lower() < b.name:lower()
		    end)
		    local options, byKey = {}, {}
		    for _, item in ipairs(ordered) do
		        byKey[item.key] = item
		        options[#options + 1] = {
		            id = item.key, title = item.name,
		            sub = item.rarity .. " " .. item.type .. (item.chroma and "  •  Chroma" or ""),
		            image = skinImage(item.key),
		        }
		    end
		    local function equipSkin(key)
		        local wd = weapons[key]
		        local slot = type(wd) == "table" and wd.ItemType or nil
		        if slot ~= "Knife" and slot ~= "Gun" then return false end
		        spawnSkin(key, 1)
		        ProfileData.Weapons.Equipped[slot] = key
		        pcall(function() EquipService.EquippedChanged:Fire(slot, key) end)
		        return true
		    end
		    MM2Viz.api = { list = ordered, byKey = byKey, options = options, spawn = spawnSkin, equip = equipSkin, despawnAll = despawnAll }

		    -- equip polling
		    local pollState={Knife=nil,Gun=nil}
		    pcall(function() pollState.Knife=ProfileData.Weapons.Equipped.Knife; pollState.Gun=ProfileData.Weapons.Equipped.Gun end)

		    task.spawn(function()
		        for _,slotType in ipairs({"Knife","Gun"}) do
		            local sk=ProfileData.Weapons.Equipped[slotType]; if sk then task.spawn(applyOverlay,slotType,sk) end
		        end
		        while MM2Viz.active do
		            for _,slotType in ipairs({"Knife","Gun"}) do
		                local sk; pcall(function() sk=ProfileData.Weapons.Equipped[slotType] end)
		                if sk~=pollState[slotType] then
		                    pollState[slotType]=sk; task.spawn(applyOverlay,slotType,sk)
		                    for _,tool in ipairs(collectionService:GetTagged(slotType=="Gun" and "Weapon_Gun" or "Weapon_Knife")) do
		                        if isLocalTool(tool) then task.spawn(function() removeToolOverlay(tool); applyToolOverlay(tool,slotType) end) end
		                    end
		                end
		            end
		            task.wait(0.1)
		        end
		    end)

		    local connEq=EquipService.EquippedChanged.Event:Connect(function(slotType,skinKey)
		        if slotType=="Knife" or slotType=="Gun" then pollState[slotType]=skinKey; task.spawn(applyOverlay,slotType,skinKey) end
		    end)
		    table.insert(MM2Viz.conns,connEq)

		    local function watchChar(char2)
		        local c2=char2.ChildAdded:Connect(function(child)
		            if child.Name=="DisplayRefKnife" or child.Name=="DisplayRefGun" then
		                local slotType=child.Name=="DisplayRefKnife" and "Knife" or "Gun"
		                task.delay(0.2,function()
		                    local sk=equippedSkins[slotType]; if sk then overlayState[slotType]=nil; applyOverlay(slotType,sk) end
		                end)
		            end
		        end); table.insert(MM2Viz.conns,c2)
		    end
		    if localPlayer.Character then watchChar(localPlayer.Character) end
		    local connChar=localPlayer.CharacterAdded:Connect(function(char2)
		        for _,slotType in ipairs({"Knife","Gun"}) do
		            local st=overlayState[slotType]; if st and st.overlay then pcall(function() st.overlay:Destroy() end) end; overlayState[slotType]=nil
		        end; toolOverState={}; watchChar(char2)
		        task.delay(1,function() for _,slotType in ipairs({"Knife","Gun"}) do local sk=equippedSkins[slotType]; if sk then applyOverlay(slotType,sk) end end end)
		    end)
		    table.insert(MM2Viz.conns,connChar)

		    for _,tag in ipairs({"Weapon_Gun","Weapon_Knife"}) do
		        local slotType=tag=="Weapon_Gun" and "Gun" or "Knife"
		        for _,tool in ipairs(collectionService:GetTagged(tag)) do if isLocalTool(tool) then task.spawn(applyToolOverlay,tool,slotType) end end
		        table.insert(MM2Viz.conns,collectionService:GetInstanceAddedSignal(tag):Connect(function(tool) if isLocalTool(tool) then task.spawn(applyToolOverlay,tool,slotType) end end))
		        table.insert(MM2Viz.conns,collectionService:GetInstanceRemovedSignal(tag):Connect(function(tool) removeToolOverlay(tool) end))
		    end

		    if MM2Viz.ui then pcall(MM2Viz.ui.ready, MM2Viz.api) end
		end


		local skinK = makeKit(Pages.skin)
		skinK.section("// สกินพิเศษ (สกินของเกมจริง เห็นแค่เรา)", "// SPECIAL SKINS (real game skins, only you see them)", false)
		local vizStatus = skinK.status("ปิดอยู่ เปิดสวิตช์เพื่อโหลดรายการสกิน (ครั้งแรกจะโหลดไฟล์ weapon.lua จาก GitHub ถ้าไม่มีในเครื่อง)",
			"Off. Turn the switch on to load the skin list (the first time it downloads weapon.lua from GitHub if it is not saved locally)", 56)
		skinK.toggle("เปิดตัวแสดงสกินพิเศษ", "Enable special skins", false, function(v)
			if v then task.spawn(mm2vizStart) else mm2vizDestroy() end
		end)
		skinK.buttons({
			{"เพิ่มสกินพิเศษทั้งหมด", "Add all special skins", function()
				local api = MM2Viz.api
				if not api then toast("ยังไม่ได้โหลดรายการสกิน", "Skin list is not loaded yet") return end
				task.spawn(function()
					for i, item in ipairs(api.list) do
						pcall(api.spawn, item.key, 1)
						if i % 25 == 0 then task.wait() end
					end
					toast("เพิ่มสกิน " .. #api.list .. " รายการ ไปสวมจากคลัง", "Added " .. #api.list .. " skins: equip them from your inventory")
				end)
			end},
			{"ลบสกินที่เพิ่ม", "Remove added skins", function()
				if MM2Viz.api then pcall(MM2Viz.api.despawnAll) end
				toast("ลบสกินที่เพิ่มแล้ว", "Removed the added skins")
			end},
		})
		local search, typeFilter = "", "All"
		local vizHolder = skinK.container()
		local vizGrid = new("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, BorderSizePixel = 0}, vizHolder)
		new("UIPadding", {PaddingBottom = UDim.new(0, 4)}, vizGrid)
		new("UIGridLayout", {CellSize = UDim2.new(1 / 3, -6, 0, 104), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder}, vizGrid)
		local VIZ_MAX = 24 -- การ์ดที่แสดงพร้อมกัน (รูปเยอะจะแลค) ใช้ค้นหา/ตัวกรองเพื่อหาอันอื่น
		local function vizRender()
			for _, c in ipairs(vizGrid:GetChildren()) do
				if c:IsA("TextButton") then c:Destroy() end
			end
			local api = MM2Viz.api
			if not api then return end
			local q, n = string.lower(search), 0
			for _, item in ipairs(api.list) do
				if (typeFilter == "All" or item.type == typeFilter)
					and (q == "" or string.find(string.lower(item.name), q, 1, true) or string.find(string.lower(item.key), q, 1, true) or string.find(string.lower(item.rarity), q, 1, true)) then
					n += 1
					if n > VIZ_MAX then break end
					local card = new("TextButton", {LayoutOrder = n, BackgroundColor3 = C.card, BackgroundTransparency = 0.15, AutoButtonColor = false, Text = "", BorderSizePixel = 0}, vizGrid)
					corner(card, 13)
					stroke(card, C.line, 0.55, 1)
					local opt = api.options[1] and nil
					new("ImageLabel", {AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.new(1, -16, 1, -34), BackgroundTransparency = 1,
						BorderSizePixel = 0, ScaleType = Enum.ScaleType.Fit, Image = (function() for _, o in ipairs(api.options) do if o.id == item.key then return o.image end end return "" end)()}, card)
					new("TextLabel", {AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 4, 1, -3), Size = UDim2.new(1, -8, 0, 24), BackgroundTransparency = 1, Font = F.bold, TextSize = 10,
						TextColor3 = item.chroma and Color3.fromRGB(255, 200, 80) or C.text, TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd, Text = item.name .. " (" .. item.rarity .. ")"}, card)
					card.MouseButton1Click:Connect(function()
						sfx("click", nil, 1.6)
						local ok, res = pcall(api.equip, item.key)
						if ok and res then toast("สวม " .. item.name .. " แล้ว (เห็นแค่เรา)", "Equipped " .. item.name .. " (only you see it)")
						else toast("สวมสกินไม่ได้: " .. item.name, "Could not equip " .. item.name) end
					end)
				end
			end
		end
		skinK.input("ค้นหาสกิน (ชื่อ/ความหายาก)", "Search skins (name / rarity)", "", "เช่น Chroma, Godly", function(t)
			search = tostring(t)
			vizRender()
		end)
		skinK.buttons({
			{"ทั้งหมด", "All", function() typeFilter = "All" vizRender() end},
			{"มีด", "Knife", function() typeFilter = "Knife" vizRender() end},
			{"ปืน", "Gun", function() typeFilter = "Gun" vizRender() end},
		})
		MM2Viz.ui = {
			ready = function(api)
				vizStatus(("โหลดแล้ว %d สกิน กดการ์ดเพื่อสวมทันที (แสดง %d ช่องแรกที่ตรงกับตัวกรอง)"):format(#api.list, VIZ_MAX),
					("%d skins loaded. Tap a card to equip it instantly (first %d matches shown)"):format(#api.list, VIZ_MAX))
				vizRender()
			end,
			cleared = function()
				vizStatus("ปิดอยู่", "Off")
				vizRender()
			end,
		}
		onCleanup(mm2vizDestroy)
	end


	local function buildWeaponSkins()
		local function addRows(K, S, th, en)
			K.section("// " .. th, "// " .. en)
			local row
			row = K.toggle("ใช้โมเดลนี้แทน (ตอนถือ + ตอนติดเอว/หลัง)", en .. " model: replace the look (held + on waist/back)", false, function(v) S.setOn(v, row) end)
			local box = K.input("ไอดีโมเดล", "Model ID", S.id, S.id, function(t)
				local was = S.setId(t)
				if was then
					S.setOn(true, row)
				end
			end)
			local scaleSl = K.slider("ขนาดโมเดล (เท่า)", "Model size (x)", 0.2, 4, 1, function(v) return string.format("x%.2f", v) end, function(v) S.setScale(v) end)
			K.toggle("จัดท่าถือ/ขนาดให้เหมือนอาวุธปกติอัตโนมัติ (" .. en .. ")", "Auto-fit to the normal weapon in hand (" .. en .. ")", true, function(v) S.setAutoFit(v) end)
			local dd = K.dropdown("สีโมเดล (ใช้กับเมชเปล่า / Chroma = สีรุ้งวนเอง)", "Model colour (for bare meshes / Chroma = cycling hue)", TINT_OPTIONS, "Original", function(name) S.setTint(name) end)
			-- position + rotation adjust, in the held weapon's own axes (the skin follows the real handle, so these stay correct in the hand)
			local moveStep = 0.2
			K.slider("ระยะขยับต่อครั้ง (สตั๊ด)", "Move step (studs)", 0.02, 1, 0.2, function(v) return string.format("%.2f", v) end, function(v) moveStep = v end)
			K.buttons({
				{"ขยับ X −", "Move X −", function() S.nudge(-moveStep, 0, 0) end},
				{"ขยับ X +", "Move X +", function() S.nudge(moveStep, 0, 0) end},
			})
			K.buttons({
				{"ขยับ Y − (ลง)", "Move Y − (down)", function() S.nudge(0, -moveStep, 0) end},
				{"ขยับ Y + (ขึ้น)", "Move Y + (up)", function() S.nudge(0, moveStep, 0) end},
			})
			K.buttons({
				{"ขยับ Z −", "Move Z −", function() S.nudge(0, 0, -moveStep) end},
				{"ขยับ Z +", "Move Z +", function() S.nudge(0, 0, moveStep) end},
			})
			K.buttons({
				{"หมุนแกน X 90°", "Rotate X 90°", function() S.rot90(1) end},
				{"หมุนแกน Y 90°", "Rotate Y 90°", function() S.rot90(2) end},
				{"หมุนแกน Z 90°", "Rotate Z 90°", function() S.rot90(3) end},
			})
			K.buttons({
				{"พลิกหัว-ท้าย 180°", "Flip tip / grip 180°", function() S.flipTip() end},
				{"รีเซ็ตตำแหน่ง+การหมุน", "Reset position + rotation", function() S.resetAdjust() end},
			})
			K.status("เห็นแค่ในเครื่องเรา คนอื่นยังเห็นอาวุธเดิม ถ้าโมเดลหันผิดทางให้กดหมุนจนตรง ใช้ท่าเดียวกันทั้งตอนถือและตอนติดเอว/หลัง ต้องใช้ executor ที่มี game:GetObjects (ถ้าไม่มี จะลองใช้ไอดีเป็นมีชนิดเมช) ชื่อออบเจ็กต์ตำแหน่งเอว/หลังมาจากดัมพ์ ยังไม่ได้ยืนยันกับเกมจริง",
				"Visible only on your screen; other players still see the normal weapon. If the model faces the wrong way, rotate it until it lines up; one rotation is shared by held and waist/back. Needs an executor with game:GetObjects (otherwise the ID is tried as a mesh). The waist/back object names come from the dump and are not verified against the live game", 90)
			return {row = row, box = box, dd = dd, scale = scaleSl}
		end

		-- collapsed category (click the header to open): one button per skin, two per row; a click wears it right away
		local function addCatalog(K, S, ctl, th, en, list)
			K.section("// " .. th, "// " .. en, false)
			K.status("กดชื่อสกินเพื่อสวมทันที (เปิดสวิตช์ให้เอง) ใช้ไอดีตามที่ให้มา ถ้าไอดีไหนโหลดไม่ขึ้นจะแจ้งเตือน",
				"Tap a skin to wear it at once (the switch turns on by itself). IDs are used as supplied; a toast appears if one fails to load", 40)
			-- grid of cards: thumbnail (rbxthumb of the asset id) + name. Mesh-only IDs may have no thumbnail on Roblox's
			-- side; the card then shows just the number/name and still works.
			local holder = K.container()
			-- plain frame that grows with its cards: the page itself scrolls, so there is no nested scroller to swallow the wheel/drag
			local grid = new("Frame", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, BorderSizePixel = 0}, holder)
			new("UIPadding", {PaddingBottom = UDim.new(0, 4)}, grid)
			new("UIGridLayout", {CellSize = UDim2.new(1 / 3, -6, 0, 104), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder}, grid)
			for j, e in ipairs(list) do
				local card = new("TextButton", {
					LayoutOrder = j, BackgroundColor3 = C.card, BackgroundTransparency = 0.15, AutoButtonColor = false,
					Text = "", BorderSizePixel = 0,
				}, grid)
				corner(card, 13)
				stroke(card, C.line, 0.55, 1)
				new("ImageLabel", {
					AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.new(1, -16, 1, -34),
					BackgroundTransparency = 1, BorderSizePixel = 0, ScaleType = Enum.ScaleType.Fit,
					Image = "rbxthumb://type=Asset&id=" .. e[2] .. "&w=150&h=150",
				}, card)
				new("TextLabel", {
					AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 4, 1, -3), Size = UDim2.new(1, -8, 0, 24),
					BackgroundTransparency = 1, Font = F.bold, TextSize = 10, TextColor3 = C.text, TextWrapped = true,
					TextTruncate = Enum.TextTruncate.AtEnd, Text = j .. ". " .. e[1],
				}, card)
				card.MouseButton1Click:Connect(function()
					sfx("click", nil, 1.6)
					task.spawn(S.select, e, ctl.row, ctl.box, ctl.dd)
				end)
			end
		end

		local knife = newWeaponSkin({
			kind = "knife", id = KNIFE_SKIN_ID, ref = "DisplayRefKnife",
			isTool = function(t) return t.Name == CFG.KNIFE_TOOL end,
		})
		local gun = newWeaponSkin({
			kind = "gun", id = GUN_SKIN_ID, ref = "DisplayRefGun",
			isTool = function(t) return t.Name == CFG.GUN_TOOL or t:GetAttribute("IsGun") == true end,
		})
		local skinKit = makeKit(Pages.skin) -- both weapon skins live in the Skin tab
		local knifeCtl, gunCtl
		local function saveSkins()
			return saveSetting("skins", {knife = knife.export(), gun = gun.export()})
		end
		local function applySaved()
			local t = readSettings().skins
			if type(t) ~= "table" then return false end
			for _, e in ipairs({{knife, knifeCtl, t.knife}, {gun, gunCtl, t.gun}}) do
				local S, ctl, d = e[1], e[2], e[3]
				if type(d) == "table" and S.import(d) then
					if ctl.box then ctl.box.Text = S.id end
					pcall(function() ctl.dd:Set(S.tint) end)
					pcall(function() ctl.scale:Set(S.scale) end)
					if d.on == true then
						S.setOn(true, ctl.row)
						pcall(ctl.row.set, true)
					end
				end
			end
			return true
		end
		skinKit.section("// บันทึกสกิน (ใช้ต่อหลังรีจอย / รอบใหม่)", "// SAVE SKINS (kept after rejoin / new round)")
		skinKit.buttons({
			{"บันทึกสกินนี้ (ใช้หลังรีจอย)", "Save these skins (use after rejoin)", function()
				local okS = saveSkins()
				toast(okS and "บันทึกสกินแล้ว" or "บันทึกไม่ได้ (executor ไม่มีไฟล์)", okS and "Skins saved" or "Save failed (no file access)")
			end},
			{"ลบสกินที่บันทึก", "Clear saved skins", function()
				local okC = saveSetting("skins", nil)
				toast(okC and "ลบแล้ว" or "ลบไม่ได้", okC and "Cleared" or "Clear failed")
			end},
		})
		skinKit.toggle("ใช้สกินที่บันทึกอัตโนมัติทุกครั้งที่รันสคริปต์", "Auto-use saved skins every time the script runs", readSettings().autoSkin == true, function(v) saveSetting("autoSkin", v) end)
		knifeCtl = addRows(skinKit, knife, "สกินมีด (โมเดล)", "KNIFE SKIN")
		addCatalog(skinKit, knife, knifeCtl, "หมวดมีดและอาวุธระยะประชิด (Knives & Melee)", "Knives & Melee", KNIFE_CATALOG)
		gunCtl = addRows(skinKit, gun, "สกินปืน (โมเดล)", "GUN SKIN")
		addCatalog(skinKit, gun, gunCtl, "หมวดปืน (Guns)", "Guns", GUN_CATALOG)
		knife.watchThrown()
		do
			local sv = readSettings()
			if sv.autoSkin == true or sv.autoLoad == true then task.defer(applySaved) end
		end
Shared.knifeSkin = knife -- the thrown-knife overlay and the throw sound use this model
		Shared.gunSkin = gun -- the shot sound uses this model
		onCleanup(function()
			Shared.knifeSkin = nil
			Shared.gunSkin = nil
			knife.destroy()
			gun.destroy()
		end)
	end

	guard("esp", buildEsp)
	guard("fling", buildFling)
	guard("warp", buildWarp)
	guard("murder", buildMurder)
	guard("sheriff", buildSheriff)
	local _ = Pages.skin -- create the Skin tab right after Sheriff so it sits in that order
	guard("farm", buildFarm)
	guard("event", buildEvent)
	guard("music", buildMusic)
	guard("decor", buildDecor)
	guard("player", buildPlayer)
	-- the Effects tab (buildFx) was removed on request; its code stays unused above
	guard("anim", buildAnim)
	guard("extras", buildExtras)
	guard("extras2", buildExtras2)
guard("skins", buildWeaponSkins)
	guard("imported", buildImported)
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
	local brandLogo = new("ImageLabel", {Position = UDim2.fromOffset(16, 16), Size = UDim2.fromOffset(38, 38), BackgroundColor3 = C.card, Image = CONFIG.LogoId, ScaleType = Enum.ScaleType.Fit, BorderSizePixel = 0}, side)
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
	local dock = new("ImageButton", {Name = "Dock", AnchorPoint = Vector2.new(0.5, 0.5), Position = logoHome, Size = UDim2.fromOffset(logoSize, logoSize), BackgroundColor3 = C.panel, BackgroundTransparency = 0.1, Image = CONFIG.LogoId, ScaleType = Enum.ScaleType.Fit, AutoButtonColor = false, Visible = false, BorderSizePixel = 0, ZIndex = 3}, Gui)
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
		local compact = W < 640
		isCompact = compact
		local sideW = compact and 64 or (State.device == "Mobile" and 196 or 232)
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
			if v then startBoost(State.quality) else stopBoost() end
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
			local cap = State.fpsCap or (Boost.capped and 1000) or nil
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
	Hub:AddGroup("Main Menu")
	buildHome()

	-- Murder Mystery 2 tabs (ESP, Fling, Warp, ... Animation), see buildGames above
	Hub:AddGroup("Murder Mystery 2")
	local gamesOk, gamesErr = pcall(buildGames, Hub)
	if not gamesOk then
		warn("[NEXORA] game tabs could not be built: " .. tostring(gamesErr))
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
		local locSec = settings:Section("My Location", true, 1)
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

	local langSec = settings:Section("Language", true, 1)
	langSec:Label("Choose the interface language.")
	local langRow = langSec:Frame(tabH)
	addLanguageButtons(langRow, UDim2.new(0.5, -5, 1, 0), 8, true)

	local gfx = settings:Section("Graphics", true, 1)
	gfx:Dropdown({Name = "Graphics Quality", Options = ORDER, Default = State.quality, Callback = function(v) applyQuality(v) end})
	gfx:Toggle({Name = "Reduce Motion", Description = "Turns off non-essential animations.", Default = State.reduceMotion, Callback = function(v)
		State.reduceMotion = v
		applyQuality(State.quality)
	end})
	gfx:Slider({Name = "Interface Scale", Min = 0.8, Max = 1.2, Step = 0.05, Default = State.uiScale, Callback = function(v)
		State.uiScale = v
		Hub:Relayout()
	end})
	local perf = settings:Section("Performance", true, 2)
	perfToggle = perf:Toggle({Name = "FPS Boost", Description = "Reduces game effects. Stronger on lower graphics levels. Turn off to restore.", Default = State.fpsBoost, Callback = function(v) setBoost(v) end})
	State.listeners[#State.listeners + 1] = function(q)
		if Boost.level then startBoost(q) end
	end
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
		local camSec = settings:Section("Camera & Visuals", true, 1)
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

	local serverSec = settings:Section("Server", true, 1)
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
		if savedCap then
			State.fpsCap = math.clamp(savedCap, 30, 1000)
			applyFpsCap(State.fpsCap)
		end
		utilSec:Slider({Name = "FPS Cap", Description = "Raises the frame-rate limit up to 1000 (needs an executor with setfpscap). The FPS you really get still depends on your device.", Min = 30, Max = 1000, Step = 10, Default = State.fpsCap or (State.fpsBoost and 1000 or 60), Callback = function(v)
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
	saveSec:Toggle({Name = "Auto Load Saved Skins", Description = "Puts your saved knife / gun skins back on every time the script runs (save them in the Skin tab).", Default = readSettings().autoSkin == true, NoSave = true, Callback = function(v)
		saveSetting("autoSkin", v)
	end})
	clearBtn = saveSec:Button({Name = "Clear Saved Features", Callback = function()
		flashButton(clearBtn, "Clear Saved Features", saveSetting("toggles", nil) and "Cleared!" or "Save failed")
	end})
	do
		local resetBtn
		resetBtn = saveSec:Button({Name = "Reset Saved Settings", Description = "Forgets the saved switches, FPS cap and toggle key.", Callback = function()
			local ok = true
			for _, key in ipairs({"toggles", "autoLoad", "autoSkin", "skins", "fpsCap", "toggleKey"}) do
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

-- =============================== LOADING SCREEN ===============================
-- The screen appears first, then the main window is built behind the still logo (that is the only heavy moment),
-- and only then does the counter run, so the 1 - 100% animation itself never stutters.
local function loadMusic()
	local file = CONFIG.LoadingMusic
	if type(file) ~= "string" or file == "" or CONFIG.LoadingMusicVolume <= 0 then return nil end
	if not (isfile and getcustomasset) then
		warn("[PremiumHub] loading music skipped: executor has no isfile / getcustomasset")
		return nil
	end
	if not isfile(file) then
		warn("[PremiumHub] loading music skipped: file not found in workspace: " .. file)
		return nil
	end
	local ok, id = pcall(getcustomasset, file)
	if not ok then
		warn("[PremiumHub] loading music skipped: " .. tostring(id))
		return nil
	end
	return new("Sound", {Name = "LoadingMusic", SoundId = id, Volume = CONFIG.LoadingMusicVolume, Looped = true}, Gui)
end

-- build: function that creates the main window; returns (true, hub) or (false, error)
local function runLoading(build)
	local BW, BH, PAD, LOGO = 320, 172, 22, 64
	local LOGO_Y = 40
	local animate = not State.reduceMotion
	local fxRing = State.quality ~= "Low"          -- pulse ring is skipped on Low
	local fxRich = animate and State.quality ~= "Low" -- particles, scanline, glow, dots are skipped on Low
	local closed = false
	local loops = {} -- endless tweens, cancelled when the screen closes
	local function loop(obj, seconds, props, style, reverses)
		local t = TweenService:Create(obj, TweenInfo.new(seconds, style or Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1, reverses or false), props)
		t:Play()
		loops[#loops + 1] = t
		return t
	end
	local function stopLoops()
		for _, t in ipairs(loops) do pcall(function() t:Cancel() end) end
		loops = {}
	end

	local backdrop = new("Frame", {Name = "Loader", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0, Active = true, ZIndex = 10}, Gui)
	local box = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(BW, BH), BackgroundColor3 = Color3.fromRGB(8, 8, 10), BackgroundTransparency = 1, BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 11}, backdrop)
	corner(box, 22)
	local edge = stroke(box, C.accent2, 1, 1.5)
	local boxScale = new("UIScale", {Scale = 0.85}, box)

	-- effects layer (particles, scanline, dots): sits under the logo and texts, started after the build
	local fx = new("Frame", {Name = "FX", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 11}, box)

	-- corner brackets
	local brackets = {}
	local function bracket(ax, ay)
		local sx, sy = (ax == 1) and -1 or 1, (ay == 1) and -1 or 1
		local function bar(w, h)
			brackets[#brackets + 1] = new("Frame", {AnchorPoint = Vector2.new(ax, ay), Position = UDim2.new(ax, 9 * sx, ay, 9 * sy), Size = UDim2.fromOffset(w, h), BackgroundColor3 = C.accent2, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 12}, box)
		end
		bar(14, 2)
		bar(2, 14)
	end
	bracket(0, 0) bracket(1, 0) bracket(0, 1) bracket(1, 1)

	-- header: hub name on the left, version on the right, fading divider under it
	local title = text(box, {text = string.upper(CONFIG.HubName), ts = 12, font = F.bold, color = C.muted, pos = UDim2.fromOffset(PAD, 16), size = UDim2.fromOffset(BW - PAD * 2 - 60, 16)})
	title.ZIndex = 12
	title.TextTransparency = 1
	local ver = text(box, {text = CONFIG.Version, ts = 11, font = F.med, color = C.muted, align = Enum.TextXAlignment.Right, pos = UDim2.fromOffset(BW - PAD - 60, 16), size = UDim2.fromOffset(60, 16)})
	ver.ZIndex = 12
	ver.TextTransparency = 1
	local divider = new("Frame", {Position = UDim2.fromOffset(PAD, 34), Size = UDim2.fromOffset(BW - PAD * 2, 1), BackgroundColor3 = C.accent2, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 12}, box)
	new("UIGradient", {Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(1, 1)})}, divider)

	-- pulse ring behind the logo
	local ring
	if animate and fxRing then
		ring = new("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(PAD + LOGO / 2, LOGO_Y + LOGO / 2), Size = UDim2.fromOffset(LOGO, LOGO), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 11}, box)
		corner(ring, 20)
		local rs = stroke(ring, C.accent2, 0.4, 2)
		loop(ring, 1.5, {Size = UDim2.fromOffset(LOGO + 34, LOGO + 34)}, Enum.EasingStyle.Quad)
		loop(rs, 1.5, {Transparency = 1}, Enum.EasingStyle.Quad)
	end

	local logo = new("ImageLabel", {Position = UDim2.fromOffset(PAD, LOGO_Y), Size = UDim2.fromOffset(LOGO, LOGO), BackgroundColor3 = C.card, BackgroundTransparency = 1, Image = CONFIG.LogoId, ImageTransparency = 1, ScaleType = Enum.ScaleType.Fit, BorderSizePixel = 0, ZIndex = 12}, box)
	corner(logo, 16)
	local logoStroke = stroke(logo, C.accent, 1, 1.5)
	local num = text(box, {text = "1%", ts = 40, font = F.bold, color = C.accent2, pos = UDim2.fromOffset(PAD + LOGO + 14, LOGO_Y), size = UDim2.fromOffset(BW - PAD * 2 - LOGO - 14, LOGO)})
	num.ZIndex = 12
	num.TextTransparency = 1

	-- progress bar
	local track = new("Frame", {Position = UDim2.fromOffset(PAD, 118), Size = UDim2.fromOffset(BW - PAD * 2, 8), BackgroundColor3 = C.card3, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 12}, box)
	corner(track, 4)
	local fill = new("Frame", {Size = UDim2.fromScale(0.01, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 13}, track)
	corner(fill, 4)
	gradient(fill, C.accent, C.accent2, 0)

	-- status line under the bar (changes with progress)
	local status = text(box, {text = tr("Initializing") .. "...", ts = 11, font = F.med, color = C.muted, pos = UDim2.fromOffset(PAD, 138), size = UDim2.fromOffset(BW - PAD * 2 - 40, 16)})
	status.ZIndex = 12
	status.TextTransparency = 1

	local shine
	if animate then
		shine = new("Frame", {Size = UDim2.fromScale(0.35, 1), Position = UDim2.fromScale(-0.4, 0), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 14}, fill)
		new("UIGradient", {Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.45), NumberSequenceKeypoint.new(1, 1)})}, shine)
		loop(shine, 1.1, {Position = UDim2.fromScale(1.05, 0)})
		-- light running around the edge of the box
		local g = new("UIGradient", {Color = ColorSequence.new({ColorSequenceKeypoint.new(0, C.line), ColorSequenceKeypoint.new(0.5, C.accent2), ColorSequenceKeypoint.new(1, C.line)})}, edge)
		loop(g, 3, {Rotation = 360})
	end

	-- starts the richer effects; called once the build is done and the counter begins
	local dots = {}
	local function startEffects()
		if not fxRich then return end
		-- breathing logo outline
		loop(logoStroke, 1.1, {Transparency = 0.85}, Enum.EasingStyle.Sine, true)
		-- soft scanline sweeping top to bottom
		local scan = new("Frame", {Position = UDim2.fromOffset(6, -30), Size = UDim2.fromOffset(BW - 12, 30), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 11}, fx)
		new("UIGradient", {Rotation = 90, Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.9), NumberSequenceKeypoint.new(1, 1)})}, scan)
		loop(scan, 2.2, {Position = UDim2.fromOffset(6, BH)})
		-- tiny particles drifting up
		local rng = Random.new()
		for _ = 1, 14 do
			local x, s = rng:NextInteger(10, BW - 10), rng:NextInteger(2, 4)
			local p = new("Frame", {Position = UDim2.fromOffset(x, BH + 4), Size = UDim2.fromOffset(s, s), BackgroundColor3 = C.accent2, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 11}, fx)
			corner(p, 2)
			local rise, delay = rng:NextNumber(2.4, 4.4), rng:NextNumber(0, 2)
			task.delay(delay, function()
				if closed or not p.Parent then return end
				p.BackgroundTransparency = 0.65
				loop(p, rise, {Position = UDim2.fromOffset(x, -8), BackgroundTransparency = 1})
			end)
		end
		-- three pulsing dots next to the status line
		for i = 1, 3 do
			local d = new("Frame", {Position = UDim2.fromOffset(BW - PAD - (4 - i) * 11, 142), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = C.accent2, BackgroundTransparency = 0.85, BorderSizePixel = 0, ZIndex = 12}, fx)
			corner(d, 3)
			dots[i] = d
			task.delay((i - 1) * 0.18, function()
				if closed or not d.Parent then return end
				loop(d, 0.5, {BackgroundTransparency = 0.1}, Enum.EasingStyle.Sine, true)
			end)
		end
	end

	-- keep it inside very small screens
	local function fitScale()
		local vp = Gui.AbsoluteSize
		return math.clamp(math.min((vp.X - 24) / BW, (vp.Y - 24) / BH), 0.5, 1)
	end
	local fitConn = Gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() boxScale.Scale = fitScale() end)

	local function setVisible(on, t)
		local d = on and 0 or 1
		tw(backdrop, t, {BackgroundTransparency = on and 0.25 or 1})
		tw(box, t, {BackgroundTransparency = d})
		tw(edge, t, {Transparency = on and 0.45 or 1})
		tw(logo, t, {BackgroundTransparency = d, ImageTransparency = d})
		tw(logoStroke, t, {Transparency = on and 0.35 or 1})
		tw(num, t, {TextTransparency = d})
		tw(track, t, {BackgroundTransparency = d})
		tw(fill, t, {BackgroundTransparency = d})
		tw(title, t, {TextTransparency = d})
		tw(ver, t, {TextTransparency = d})
		tw(status, t, {TextTransparency = d})
		tw(divider, t, {BackgroundTransparency = d})
		for _, b in ipairs(brackets) do tw(b, t, {BackgroundTransparency = on and 0.3 or 1}) end
	end
	local function cleanup()
		closed = true
		fitConn:Disconnect()
		stopLoops()
		backdrop:Destroy()
	end

	-- fade in
	setVisible(true, 0.3)
	tw(boxScale, 0.35, {Scale = fitScale()}, Enum.EasingStyle.Back)
	task.wait(0.4) -- let the screen render before the heavy build

	local ok, hub = pcall(build)
	if not ok then
		cleanup()
		return false, hub
	end

	local sound = loadMusic()
	if sound then pcall(function() sound:Play() end) end
	startEffects()

	-- status text: fades in again whenever the step changes
	local steps = {{1, "Initializing"}, {20, "Loading modules"}, {45, "Building interface"}, {70, "Applying settings"}, {90, "Almost ready"}}
	local stepIdx = 1
	local function setStatus(source, dots3)
		status.Text = tr(source) .. (dots3 and "..." or "")
		status.TextTransparency = 1
		tw(status, 0.25, {TextTransparency = 0})
	end

	-- counter 1 -> 100, time based so it stays smooth even if frames drop
	local total = math.max(CONFIG.LoadingTime, 0.5)
	local t0, shown = os.clock(), 0
	while Alive do
		local a = math.clamp((os.clock() - t0) / total, 0, 1)
		local eased = 0.5 * a + 0.5 * (a * a * (3 - 2 * a)) -- gentle ease, no long stall at either end
		fill.Size = UDim2.fromScale(0.01 + 0.99 * eased, 1)
		local n = math.floor(1 + 99 * eased + 0.5)
		if n ~= shown then -- only touch the label when the number changes
			shown = n
			num.Text = n .. "%"
			while stepIdx < #steps and n >= steps[stepIdx + 1][1] do
				stepIdx = stepIdx + 1
				setStatus(steps[stepIdx][2], true)
			end
		end
		if a >= 1 then break end
		RunService.RenderStepped:Wait()
	end
	if not Alive then
		closed = true
		if sound then sound:Destroy() end
		return false, "closed while loading"
	end
	num.Text = "100%"
	fill.Size = UDim2.fromScale(1, 1)
	setStatus("Ready", false)
	task.wait(0.3)

	-- fade out
	stopLoops()
	fx.Visible = false
	if shine then shine.Visible = false end
	if ring then ring.Visible = false end
	setVisible(false, 0.25)
	tw(boxScale, 0.25, {Scale = 0.9}, nil, Enum.EasingDirection.In)
	if sound then tw(sound, 0.25, {Volume = 0}) end
	task.wait(duration(0.25))
	if sound then sound:Destroy() end
	cleanup()
	return true, hub
end

-- =============================== START ===============================
State.device = detectDevice()
local built, hub = runLoading(function()
	local ok, h = pcall(buildMain)
	if not ok then error(h, 0) end
	applyQuality(State.quality)
	return h
end)
if not built then
	if Alive then
		warn("[PremiumHub] failed to build the interface: " .. tostring(hub))
		destroyAll()
	end
	return
end
if State.fpsBoost then startBoost(State.quality) end
hub.Ready = true
hub:Open()
task.spawn(fetchGeo) -- country / time zone lookup, started after loading so it never slows start-up
pcall(function()
	if typeof(getgenv) == "function" then getgenv().PremiumHub = hub end
end)
