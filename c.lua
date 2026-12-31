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
		["การตกปลา"] = "fish", ["ขายปลา"] = "dollar-sign", ["กระชัง & รางวัล"] = "gift", ["สวนยาง & ทุเรียน"] = "trees", ["วาร์ป"] = "map-pin", ["การมองเห็น"] = "eye", ["คนใต้เนทีฟ"] = "anchor",
		["FPS"] = "gauge", ["Ping"] = "wifi", ["Time"] = "timer", ["Boost"] = "zap", ["Copy"] = "copy", ["Reset"] = "rotate-ccw",
		["Copy ID"] = "id-card", ["Copy Name"] = "at-sign", ["Rejoin"] = "refresh-cw", ["Hop"] = "shuffle", ["Respawn"] = "user-x",
	},
	DefaultIcon = "layout-grid",           -- used by tabs that have no icon of their own

	DefaultQuality = "Medium",             -- "Low" / "Medium" / "High": the startup selection window is gone; Settings can still change it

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
	reduceMotion = false,
	uiScale = 1,
	sizePreset = "Medium",
	presets = {Small = {580, 420}, Medium = {680, 470}, Large = {860, 580}},
	fpsBoost = true,
	fpsLevel = "Medium",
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
	if saved.fpsLevel == "Low" or saved.fpsLevel == "Medium" or saved.fpsLevel == "High" then
		State.fpsLevel = saved.fpsLevel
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

-- =============================== KRAKEN (คนใต้เนทีฟ) ===============================
-- Game logic of KrakenHub moved in from the old script. Tabs, the Home dashboard and the Settings
-- items are built on this hub's API at the end of the function. It only loads inside the game it was made for.
local KRAKEN_GAME_ID, KRAKEN_PLACE_ID = 10775400864, 129481103505596

local function loadKraken(UI)
	if game.GameId ~= KRAKEN_GAME_ID and game.PlaceId ~= KRAKEN_PLACE_ID then
		local page = UI:AddTab("คนใต้เนทีฟ")
		page:Section("คนใต้เนทีฟ", true):Label("ฟังก์ชันชุดนี้ใช้ได้เฉพาะในแมพคนใต้เนทีฟ เข้าแมพนั้นแล้วรันสคริปต์ใหม่")
		return
	end
-- ==============================================================
-- 🛡️ กันดักสคริป (Anti-Sniffer): ตรวจอย่างเดียว ห้ามใช้ hookfunction (กฎข้อ 1)
-- เจอฟังก์ชันโหลด/รันโค้ดถูก hook หรือถูกสวมด้วย Lua → ไม่รันต่อ
-- executor ที่ไม่มี iscclosure / isfunctionhooked จะข้ามการตรวจนั้นไป
-- ==============================================================
if (function()
	local isC = type(iscclosure) == "function" and iscclosure or nil
	local isHooked = type(isfunctionhooked) == "function" and isfunctionhooked or nil
	-- iscclosure ที่ตอบว่า Lua closure เป็น C = ถูกปลอม
	if isC then
		local ok, res = pcall(isC, function() end)
		if ok and res == true then return true end
	end
	local function bad(fn, mustBeC)
		if type(fn) ~= "function" then return false end
		if isHooked then
			local ok, res = pcall(isHooked, fn)
			if ok and res == true then return true end
		end
		if mustBeC and isC then
			local ok, res = pcall(isC, fn)
			if ok and res == false then return true end
		end
		return false
	end
	-- ฟังก์ชันพื้นฐาน + loadstring ต้องเป็น C เสมอ
	if bad(pcall, true) or bad(rawget, true) or bad(rawset, true) or bad(type, true)
		or bad(tostring, true) or bad(loadstring, true) then
		return true
	end
	-- ตัวยิง HTTP: บาง executor เขียนเป็น Lua → ตรวจแค่ว่าถูก hook ไหม
	local okGet, httpGet = pcall(function() return game.HttpGet end)
	return bad(okGet and httpGet, false) or bad(request, false) or bad(http_request, false)
		or bad(type(http) == "table" and http.request, false)
		or bad(type(syn) == "table" and syn.request, false)
end)() then
	warn("[KrakenHub] ตรวจพบเครื่องมือดักสคริป — หยุดการทำงาน")
	return
end

local function SafeGetService(name)
	local ok, s = pcall(function() return game:GetService(name) end)
	return ok and s or nil
end

local Players = SafeGetService("Players")
local RunService = SafeGetService("RunService")
local ReplicatedStorage = SafeGetService("ReplicatedStorage")
local PathfindingService = SafeGetService("PathfindingService")
local CollectionService = SafeGetService("CollectionService")
local HttpService = SafeGetService("HttpService")
local VirtualUser = SafeGetService("VirtualUser")
local Workspace = workspace
local LocalPlayer = Players.LocalPlayer

local genv = (typeof(getgenv) == "function" and getgenv()) or {}
local UserInputService = SafeGetService("UserInputService")
-- มือถือ/แท็บเล็ต (iOS, Android — Delta ฯลฯ): จอสัมผัสและไม่มีคีย์บอร์ด
local IS_TOUCH = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

-- ปิดอินสแตนซ์เก่าถ้ารันซ้ำ
if genv.KrakenKhonTai and type(genv.KrakenKhonTai.Unload) == "function" then
	pcall(genv.KrakenKhonTai.Unload)
end

local Hub = {
	Running = true,
	Conns = {},
	Toggles = {
		AutoFish = false, AutoSell = true, ReleaseIllegal = true, AntiAfk = true,
		CageMode = false, AutoFeed = true,
		AutoClaim = true, AutoUpgradeRaft = false, AutoRebirth = false,
		AutoTap = false, AutoDurian = false,
		EspPolice = false, EspPlayers = false, EspFruit = false, EspTraps = false,
		AutoStruggle = true, AutoIsland = false, AutoRefuel = true,
		WalkBoost = true, CarryJump = true, GuardAlert = true, FastMini = true,
		BoatBoost = false, BoatSlowZone = false, BikeBoost = false, BoatInstant = true,
		TurnBoost = true,
		DropCheap = false,
	},
	Settings = {
		Island = "KohTapu",
		RefuelAt = 8,                      -- ลิตร: เหลือน้อยกว่านี้ก่อนออกเรือ → เติมก่อน
		ReactMin = 0.2, ReactMax = 0.7,  -- วินาที หลังปลากินเบ็ดก่อนตวัด
		MaxPerHour = 420,                  -- เพดานปลา/ชม. (เกมแจ้งเตือนที่ 450)
		SellAt = 0,                        -- 0 = ขายเมื่อถังเต็ม
		KeepPrice = 150,                   -- Auto Island: ปลาถูกกว่านี้ (บาท) ปล่อยลงทะเล
		BreakChance = 0,                   -- % โอกาสพักสั้นๆ หลังแต่ละตัว
		PresetVer = 2,                     -- เปลี่ยนเลขนี้ = ทับค่าตกปลาใน config เก่า
		UpgradeReserve = 0,                -- เงินที่เก็บไว้ไม่ใช้อัปแพ
		GuardDist = 70,                    -- คนสวนต้องอยู่ห่างผลเกินนี้ถึงจะเริ่มสอย
		EspRange = 600,
		WarpMode = "foot",                 -- "foot" = ตัวเปล่า, "vehicle" = ยานพาหนะ
		TurnPercent = 160,                 -- ความไวเลี้ยวเรือ/มอไซค์ (100 = ค่าเดิมของเกม)
		BikeMaxSpeed = 80,                 -- มอไซค์ปกติ 42, รถแจกแรงสุด 80
		BoostSpeed = 10,                 -- studs/s ที่ดันเพิ่มจากเดินปกติ (16) → รวม ~26 (Shield ยอม ~2×WalkSpeed + 60 สะสม)
	},
	Stats = { Caught = 0, Sold = 0, Earned = 0, Lost = 0, StartAt = os.clock() },
	CatchTimes = {},
	Status = "พร้อม (Idle)",
}
genv.KrakenKhonTai = Hub

local CONFIG_FILE = "KrakenHub_KhonTai.json"

local function AddConn(c) table.insert(Hub.Conns, c) return c end

local function ResolveExecutorName()
	local ok, name = pcall(function()
		if typeof(identifyexecutor) == "function" then return (identifyexecutor()) end
		if typeof(getexecutorname) == "function" then return getexecutorname() end
	end)
	return (ok and name) or "Unknown"
end

local function SaveConfig()
	-- ตอน Unload, Window:Destroy() ยิง callback ปิดทุก toggle → ห้ามเซฟทับ config
	if not Hub.Running or Hub.UiReady ~= true then return end
	if typeof(writefile) ~= "function" then return end
	pcall(function()
		writefile(CONFIG_FILE, HttpService:JSONEncode({ Toggles = Hub.Toggles, Settings = Hub.Settings }))
	end)
end

local function LoadConfig()
	if typeof(readfile) ~= "function" or typeof(isfile) ~= "function" then return end
	pcall(function()
		if not isfile(CONFIG_FILE) then return end
		local data = HttpService:JSONDecode(readfile(CONFIG_FILE))
		for k, v in pairs(data.Toggles or {}) do if Hub.Toggles[k] ~= nil then Hub.Toggles[k] = v end end
		local saved = data.Settings or {}
		if saved.PresetVer ~= Hub.Settings.PresetVer then
			saved.ReactMin, saved.ReactMax, saved.MaxPerHour, saved.BreakChance, saved.PresetVer = nil, nil, nil, nil, nil
		end
		for k, v in pairs(saved) do if Hub.Settings[k] ~= nil then Hub.Settings[k] = v end end
	end)
	-- config เก่าอาจเซฟค่าเกินเพดานไว้ → บีบลงตามเพดานใหม่
	Hub.Settings.TurnPercent = math.clamp(tonumber(Hub.Settings.TurnPercent) or 160, 100, 250)
	Hub.Settings.BikeMaxSpeed = math.clamp(tonumber(Hub.Settings.BikeMaxSpeed) or 80, 42, 80)
	Hub.Toggles.AutoFish = false -- ไม่เปิดออโต้เองตอนโหลด
	Hub.Toggles.AutoTap = false
	Hub.Toggles.AutoDurian = false
	Hub.Toggles.AutoIsland = false
end
LoadConfig()

-- ==============================================================
-- 🎮 GAME REFS
-- ==============================================================
local Remotes = ReplicatedStorage:WaitForChild("Remotes", 20)
local Shared = ReplicatedStorage:WaitForChild("Shared", 20)
local ReelSim, RaftMarkers, ShopsCfg, FishCfg, CastRules
pcall(function() ReelSim = require(Shared:WaitForChild("ReelSim")) end)
pcall(function() RaftMarkers = require(Shared:WaitForChild("RaftMarkers")) end)
pcall(function() ShopsCfg = require(Shared:WaitForChild("Config"):WaitForChild("Shops")) end)
pcall(function() FishCfg = require(Shared:WaitForChild("Config"):WaitForChild("Fish")) end)
pcall(function() CastRules = require(Shared:WaitForChild("CastRules")) end)
local SHOP_TAG = (ShopsCfg and ShopsCfg.PROMPT_TAG) or "NS_ShopPrompt"
local SHOP_ATTR = (ShopsCfg and ShopsCfg.PROMPT_ATTRIBUTE) or "Shop"

local function R(name) return Remotes and Remotes:FindFirstChild(name) end

local function setStatus(s) Hub.Status = s end

local lastSellCall = 0
local function Invoke(name, ...)
	local rf = R(name)
	if not rf then return nil end
	local ok, res = pcall(rf.InvokeServer, rf, ...)
	if not ok then return nil end
	return res
end

local function Char()
	local c = LocalPlayer.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local hrp = c and c:FindFirstChild("HumanoidRootPart")
	if hum and hrp and hum.Health > 0 then return c, hum, hrp end
	return nil
end

local function flat(v) return Vector3.new(v.X, 0, v.Z) end

-- กำลังโดนจับ/ดิ้นอยู่ → ห้ามสั่งเดิน (Humanoid:Move จะข้ามการล็อกปุ่มของเกม)
local function BeingArrested()
	local state = LocalPlayer:GetAttribute("ArrestState")
	return (state ~= nil and state ~= "") or LocalPlayer:GetAttribute("CuffTugRole") ~= nil
end

local function sleep(a, b)
	local t = b and (a + math.random() * (b - a)) or a
	local t0 = os.clock()
	while os.clock() - t0 < t do
		if not Hub.Running then return false end
		task.wait(0.05)
	end
	return true
end

-- ==============================================================
-- 🚶 WALKER (Humanoid:Move หลัง ControlModule เพื่อไม่ให้ DeckRide ล็อกตัว)
-- ==============================================================
local walkBind = nil
local function StopWalk()
	if walkBind then pcall(RunService.UnbindFromRenderStep, RunService, walkBind) walkBind = nil end
	local _, hum = Char()
	if hum then pcall(hum.Move, hum, Vector3.zero, false) end
end

-- jumps[i] = true คือจุดที่ Pathfinding บอกให้กระโดด
local function WalkPoints(points, keepGoing, jumps)
	local _, hum, hrp = Char()
	if not hum then return false end
	StopWalk()
	local idx = 1
	-- ต้องสั่ง Jump/Move ในรอบ render หลัง ControlModule เท่านั้น (สั่งจากลูปอื่นจะถูกเขียนทับ)
	local jumpUntil, sideUntil, side = 0, 0, 1
	walkBind = "NSW_" .. HttpService:GenerateGUID(false):sub(1, 8)
	RunService:BindToRenderStep(walkBind, Enum.RenderPriority.Character.Value + 1, function(dt)
		local _, h, r = Char()
		local goal = points[idx]
		if not (h and goal) or BeingArrested() then return end
		local d = flat(goal - r.Position)
		if d.Magnitude < 1.6 then idx += 1 return end
		local dir = d.Unit
		if jumps and jumps[idx] and d.Magnitude < 4 then h.Jump = true end
		local now = os.clock()
		if now < sideUntil then dir = (dir * 0.2 + Vector3.new(-dir.Z, 0, dir.X) * side).Unit end
		if now < jumpUntil then h.Jump = true end
		h:Move(dir, false)
		-- 🚀 เดินเร็ว: ดัน CFrame เพิ่มทีละนิดตอนยืนบนพื้น (ไม่แตะ WalkSpeed ที่ ClientIntegrity ส่งรายงาน)
		-- Shield บังคับแค่ Warp (~2×WalkSpeed + slack 60) → ทดสอบแล้ว 60/s ผ่าน 2 วิ, 120/s โดนดึงกลับ
		if Hub.Toggles.WalkBoost and not h.SeatPart and h.FloorMaterial ~= Enum.Material.Air
			and h.FloorMaterial ~= Enum.Material.Water and now >= sideUntil then
			local push = math.min((Hub.Settings.BoostSpeed or 10) * math.min(dt or 0, 0.05), math.max(d.Magnitude - 1.6, 0))
			if push > 0 then r.CFrame = r.CFrame + dir * push end
		end
	end)
	local lastP, lastT, legT, stuck = hrp.Position, os.clock(), os.clock(), 0
	while points[idx] and os.clock() - legT < 6 do
		if BeingArrested() or (keepGoing and not keepGoing()) then break end
		local cur = idx
		task.wait(0.1)
		local _, h, r = Char()
		if not h then break end
		if idx ~= cur then legT = os.clock() stuck = 0 end
		if os.clock() - lastT > 0.5 then
			if flat(r.Position - lastP).Magnitude < 0.8 then
				stuck += 1
				if h.SeatPart then h.Sit = false end
				jumpUntil = os.clock() + 0.25
				if stuck >= 2 then -- กระโดดแล้วยังไม่หลุด → เบี่ยงข้างสลับซ้าย/ขวา
					side = -side
					sideUntil = os.clock() + 0.45
				end
				if stuck >= 6 then break end -- ให้ PathTo คำนวณเส้นทางใหม่
			else
				stuck = 0
			end
			lastP, lastT = r.Position, os.clock()
		end
	end
	local done = points[idx] == nil
	StopWalk()
	return done
end

-- 🚀 เดินเร็วตอนผู้เล่นกดเดินเอง (ตอนออโต้เดิน walkBind ด้านบนดันให้อยู่แล้ว)
local boostParams = RaycastParams.new()
boostParams.FilterType = Enum.RaycastFilterType.Exclude
boostParams.RespectCanCollide = true
local boostChar = nil
AddConn(RunService.Heartbeat:Connect(function(dt)
	if not Hub.Toggles.WalkBoost or walkBind or BeingArrested() then return end
	local c, h, r = Char()
	-- WalkSpeed 0 = เกมล็อกตัวอยู่ ห้ามดัน
	if not h or h.WalkSpeed <= 0 or h.SeatPart or h.FloorMaterial == Enum.Material.Air or h.FloorMaterial == Enum.Material.Water then return end
	local dir = flat(h.MoveDirection)
	if dir.Magnitude < 0.1 then return end
	dir = dir.Unit
	local push = (Hub.Settings.BoostSpeed or 10) * math.min(dt, 0.05)
	-- กันดันทะลุกำแพง/รั้ว
	if c ~= boostChar then
		boostChar = c
		boostParams.FilterDescendantsInstances = { c }
	end
	if Workspace:Raycast(r.Position, dir * (push + 1.5), boostParams) then return end
	r.CFrame = r.CFrame + dir * push
end))

-- 🦘 กระโดดตอนถือของ: เกมตั้ง JumpHeight = 0 (Move_NoJump_Carry) และส่งค่านี้ให้เซิร์ฟเวอร์
-- จึงไม่แก้ค่า Humanoid แต่ใส่แรงกระโดดที่ HumanoidRootPart เอง
local nextCarryJump = 0
AddConn(UserInputService.JumpRequest:Connect(function()
	if not Hub.Toggles.CarryJump or os.clock() < nextCarryJump or BeingArrested() then return end
	if LocalPlayer:GetAttribute("Move_NoJump_Carry") ~= true then return end
	for name, v in pairs(LocalPlayer:GetAttributes()) do
		if v and name:sub(1, 10) == "Move_Lock_" then return end -- กำลังยก/โดนล็อก
	end
	local _, h, r = Char()
	if not h or h.SeatPart or h.FloorMaterial == Enum.Material.Air then return end
	nextCarryJump = os.clock() + 0.8
	local v = r.AssemblyLinearVelocity
	h:ChangeState(Enum.HumanoidStateType.Jumping)
	r.AssemblyLinearVelocity = Vector3.new(v.X, math.sqrt(2 * Workspace.Gravity * 6), v.Z)
end))

local function PathTo(goal, keepGoing)
	local _, hum, hrp = Char()
	if not hum then return false end
	if flat(goal - hrp.Position).Magnitude < 2 then return true end
	for attempt = 1, 3 do
		local path = PathfindingService:CreatePath({ AgentRadius = attempt == 1 and 2 or 1.5, AgentHeight = 5, AgentCanJump = true, WaypointSpacing = 3, Costs = { Water = 100 } })
		local ok = pcall(function() path:ComputeAsync(hrp.Position, goal) end)
		local pts, jumps = {}, {}
		if ok and path.Status == Enum.PathStatus.Success then
			for _, w in ipairs(path:GetWaypoints()) do
				pts[#pts + 1] = w.Position
				jumps[#pts] = w.Action == Enum.PathWaypointAction.Jump
			end
		else
			pts = { goal }
		end
		WalkPoints(pts, keepGoing, jumps)
		_, hum, hrp = Char()
		if not hum then return false end
		if flat(goal - hrp.Position).Magnitude < 3 then return true end
		if BeingArrested() or (keepGoing and not keepGoing()) then return false end
	end
	return false
end

-- ==============================================================
-- 📍 LOCATIONS
-- ==============================================================
-- เกมไม่ได้ตั้งชื่อพล็อตตาม PlotIndex (PlotIndex 5 = Plot_03) → ต้องหาจาก OwnerUserId
local function PlotByOwner()
	local plots = Workspace:FindFirstChild("Map") and Workspace.Map:FindFirstChild("Plots")
	if not plots then return nil end
	for _, p in ipairs(plots:GetChildren()) do
		local d = p:FindFirstChild("Decor")
		if d and d:GetAttribute("OwnerUserId") == LocalPlayer.UserId then return p end
	end
	return nil
end

local function PlotFallback()
	local plots = Workspace:FindFirstChild("Map") and Workspace.Map:FindFirstChild("Plots")
	local idx = tonumber(LocalPlayer:GetAttribute("PlotIndex"))
	if not (plots and idx) then return nil end
	for _, name in ipairs({ string.format("Plot_%02d", idx), "Plot_" .. tostring(idx) }) do
		local p = plots:FindFirstChild(name)
		if p then
			local d = p:FindFirstChild("Decor")
			local owner = d and d:GetAttribute("OwnerUserId")
			if owner == nil or owner == LocalPlayer.UserId then return p end
		end
	end
	return nil
end

local function HoleOfPlot(plot)
	if not (plot and RaftMarkers) then return nil end
	local anchor = plot:FindFirstChild("Anchor")
	if not anchor then return nil end
	local raft = plot:FindFirstChild("Raft")
	for _, target in ipairs({ raft, plot }) do
		if target then
			local ok, list = pcall(RaftMarkers.list, target, RaftMarkers.HOLE)
			if ok and list and #list > 0 then
				local w = anchor.CFrame * list[1]
				return typeof(w) == "CFrame" and w.Position or w
			end
		end
	end
	return nil
end

local cachedHole
local function MyHole()
	local hole = HoleOfPlot(PlotByOwner() or PlotFallback())
	if hole then
		cachedHole = hole
		return hole
	end
	return cachedHole
end

-- ตลาดปลา: ใช้ NS_FishMarket tag / Map.Village.FishMarket / พิกัดจาก Config.ShopLabels
local MARKET_PATHS = { { "Map", "Village", "FishMarket" }, { "Map", "Pier2Head", "FishMarket" } }
local MARKET_FALLBACK = { Vector3.new(-25, 3, -28), Vector3.new(393, 3, -23) }

local function MarketModels()
	local out = {}
	for _, inst in ipairs(CollectionService:GetTagged("NS_FishMarket")) do
		if inst:IsDescendantOf(Workspace) then out[#out + 1] = inst end
	end
	for _, path in ipairs(MARKET_PATHS) do
		local inst = Workspace
		for _, seg in ipairs(path) do inst = inst and inst:FindFirstChild(seg) end
		if inst and inst:IsA("Model") then out[#out + 1] = inst end
	end
	return out
end

local function MarketPoint(m)
	local a = m:FindFirstChild("Anchor")
	if a and a:IsA("BasePart") then return a.Position end
	local ok, piv = pcall(function() return m:GetPivot().Position end)
	return ok and piv or nil
end

local function NearestFishBuyer()
	local _, _, hrp = Char()
	if not hrp then return nil end
	local best, bestD
	for _, m in ipairs(MarketModels()) do
		local p = MarketPoint(m)
		if p then
			local d = flat(p - hrp.Position).Magnitude
			if not bestD or d < bestD then best, bestD = p, d end
		end
	end
	for _, p in ipairs(MARKET_FALLBACK) do
		local d = flat(p - hrp.Position).Magnitude
		if not bestD or d < bestD then best, bestD = p, d end
	end
	return best, bestD
end

-- เดินให้เข้าใกล้จุดหมายในรัศมีที่กำหนด (path ล้ม → เดินตรงเข้าหา)
local function WalkNear(point, radius, keepGoing)
	if not point then return false end
	local _, _, hrp = Char()
	if not hrp then return false end
	if flat(point - hrp.Position).Magnitude <= radius then return true end
	if PathTo(point, keepGoing) then return true end
	_, _, hrp = Char()
	if hrp and flat(point - hrp.Position).Magnitude <= radius then return true end
	WalkPoints({ point }, keepGoing)
	_, _, hrp = Char()
	return hrp ~= nil and flat(point - hrp.Position).Magnitude <= radius + 3
end

-- ==============================================================
-- 🎣 REEL SOLVER (ReelSim deterministic จาก seed — server replay ตรวจ trace)
-- ==============================================================
local function simulate(params, look, band, dwellMin, dwellMax, rng)
	local s = ReelSim.new(params)
	local maxS = ReelSim.maxSteps(params)
	local toggles, hold, lastToggle = {}, false, -100
	local dwell = dwellMin
	while s.steps < maxS do
		local zs = s.zs or params.zoneSize
		local centre = s.zonePos + zs / 2 + s.zoneVel * look
		local fish = s.shown or s.fishPos
		local want = hold
		if fish > centre + band then want = true elseif fish < centre - band then want = false end
		if want ~= hold and s.steps - lastToggle >= dwell and #toggles < ReelSim.MAX_TOGGLES then
			hold = want
			lastToggle = s.steps
			table.insert(toggles, s.steps)
			dwell = rng:NextInteger(dwellMin, dwellMax)
		end
		ReelSim.step(s, hold)
		if s.broken then return false end
		if s.progress >= 1 then return true, toggles, s.steps end
		if s.progress <= 0 then return false end
	end
	return false
end

local function SolveReel(params)
	if not ReelSim then return nil end
	local rng = Random.new()
	local winners = {}
	-- แบ่งคำนวณข้ามเฟรม ไม่ให้มือถือกระตุก (เวลาที่เสียไปถูกหักจากเวลารอมินิเกมอยู่แล้ว)
	local budget, slice = IS_TOUCH and 0.006 or 0.012, os.clock()
	for _, dw in ipairs({ { 5, 11 }, { 4, 8 }, { 3, 6 }, { 2, 4 }, { 1, 1 } }) do
		for _, look in ipairs({ 0.35, 0.25, 0.45, 0.15, 0.6 }) do
			for _, band in ipairs({ 0.03, 0.015, 0.05, 0 }) do
				local won, tg, st = simulate(params, look, band, dw[1], dw[2], rng)
				if won and ReelSim.replay(params, tg, st) then
					winners[#winners + 1] = { toggles = tg, steps = st }
				end
				if os.clock() - slice > budget then
					task.wait()
					slice = os.clock()
				end
			end
		end
		if #winners >= 3 then break end -- ใช้ dwell ที่ดูเป็นคนที่สุดที่ชนะได้
	end
	if #winners == 0 then return nil end
	return winners[rng:NextInteger(1, #winners)]
end

-- ==============================================================
-- 🪣 FISH HANDLING
-- ==============================================================
local function BestRod()
	local c = Char()
	if not c then return nil end
	local best
	local function consider(t)
		if t:IsA("Tool") and t:GetAttribute("RodLevel") then
			if not best or (tonumber(t:GetAttribute("RodLevel")) or 0) > (tonumber(best:GetAttribute("RodLevel")) or 0) then best = t end
		end
	end
	for _, t in ipairs(c:GetChildren()) do consider(t) end
	for _, t in ipairs(LocalPlayer.Backpack:GetChildren()) do consider(t) end
	return best
end

local function EquipRod()
	local c, hum = Char()
	if not c then return nil end
	local rod = BestRod()
	if rod and rod.Parent ~= c then
		pcall(hum.EquipTool, hum, rod)
		sleep(0.5, 0.8)
	end
	return rod
end

local function BucketFull()
	local n = tonumber(LocalPlayer:GetAttribute("BucketCount")) or 0
	local cap = tonumber(LocalPlayer:GetAttribute("BucketCap")) or 6
	local at = (Hub.Settings.SellAt and Hub.Settings.SellAt > 0) and math.min(Hub.Settings.SellAt, cap) or cap
	return n >= at, n, cap
end

local function SellGap()
	local wait = 1.1 - (os.clock() - lastSellCall)
	if wait > 0 then task.wait(wait) end
	lastSellCall = os.clock()
end

-- ปลาในมือที่ใส่ถังได้ → FishBucket "Put"
local function TryStoreHeld()
	local c = Char()
	local held = c and c:FindFirstChild("HeldFish")
	if not held then return true end
	if held:GetAttribute("BucketOk") ~= true then return false end
	if BucketFull() then return false end
	SellGap()
	local res = Invoke("FishBucket", "Put")
	if type(res) == "table" and res.ok then return true end
	if type(res) == "table" and res.key == "TOO_FAST" then
		sleep(1.0, 1.4)
		res = Invoke("FishBucket", "Put")
		if type(res) == "table" and res.ok then return true end
	end
	return false
end

-- ขายปลาทั้งถัง (เซิร์ฟเวอร์เช็คระยะ SELL_RANGE = 40 จากตลาดปลา)
local function SellBucket()
	local _, n = BucketFull()
	if n <= 0 then return true end
	SellGap()
	local res = Invoke("FishBucket", "Sell")
	if type(res) == "table" and res.key == "TOO_FAST" then
		sleep(1.2, 1.6)
		lastSellCall = os.clock()
		res = Invoke("FishBucket", "Sell")
	end
	if type(res) == "table" and res.ok then
		local args = type(res.args) == "table" and res.args or {}
		local amt = tonumber(args.amount) or 0
		local cnt = tonumber(args.count) or n
		Hub.Stats.Sold += cnt
		Hub.Stats.Earned += amt
		setStatus("ขายแล้ว +" .. tostring(amt))
		return true
	end
	setStatus("ขายไม่สำเร็จ: " .. tostring(type(res) == "table" and res.key or "?"))
	return false
end

local function GoSell()
	local keepGoing = function() return Hub.Running and Hub.Toggles.AutoSell end
	local storedHeld = TryStoreHeld()
	for attempt = 1, 4 do
		local point = NearestFishBuyer()
		if not point then setStatus("หาตลาดปลาไม่เจอ") return false end
		local _, _, hrp = Char()
		if not hrp then return false end
		local d = flat(point - hrp.Position).Magnitude
		if d > 32 then
			setStatus("เดินไปตลาดปลา " .. math.floor(d) .. "m")
			WalkNear(point, 20, keepGoing)
		end
		_, _, hrp = Char()
		if not hrp then return false end
		if flat(point - hrp.Position).Magnitude > 36 then
			setStatus("ยังไม่ถึงตลาดปลา (เดินต่อ)")
			sleep(0.5, 0.9)
		else
			sleep(0.3, 0.7)
			if not storedHeld then storedHeld = TryStoreHeld() end
			if SellBucket() then
				if not storedHeld then setStatus("ปลาค้างในมือ (ต้องขายที่ตลาด)") end
				return true
			end
			sleep(1.0, 1.6)
		end
	end
	setStatus("ขายไม่สำเร็จ: ไปตลาดปลาไม่ได้")
	return false
end

-- 🐟 กระชังบนแพ: PlaceHeldFish(cageIndex) → ปลาโตขึ้นก่อนขาย
local function CageWithRoom()
	local st = Invoke("GetState")
	if not (type(st) == "table" and type(st.data) == "table") then -- โดนจำกัดความถี่ → ลองใหม่ครั้งเดียว
		sleep(1.2, 1.6)
		st = Invoke("GetState")
	end
	local cages = type(st) == "table" and type(st.data) == "table" and st.data.cages
	if type(cages) ~= "table" then return nil end
	for i, cg in ipairs(cages) do
		if type(cg) == "table" and (tonumber(cg.used) or 0) < (tonumber(cg.slots) or 0) then return i end
	end
	return nil
end

local function TryCageHeld()
	if not Hub.Toggles.CageMode then return false end
	local idx = CageWithRoom()
	if not idx then return false end
	SellGap()
	local res = Invoke("PlaceHeldFish", idx)
	if type(res) == "table" and res.key == "TOO_FAST" then
		sleep(1.0, 1.4)
		res = Invoke("PlaceHeldFish", idx)
	end
	if type(res) == "table" and res.ok then
		setStatus("ใส่ปลาลงกระชัง #" .. idx)
		return true
	end
	Hub.LastCageFail = type(res) == "table" and tostring(res.key) or "nil"
	setStatus("ใส่กระชังไม่ได้: " .. Hub.LastCageFail)
	return false
end

local function Fishing() return Hub.Toggles.AutoFish or Hub.Toggles.AutoIsland end

-- จุดยืนเท: ขอบกระชังด้านในที่ใกล้กระชังช่องนั้น (แพแต่ละเลเวลชื่อทางเดินต่างกัน)
local function PourSpot(plot, index)
	local floor = plot:FindFirstChild("CageWall_" .. index .. "_Floor", true)
	local best, bestD
	if floor then
		for _, p in ipairs(plot:GetDescendants()) do
			if p:IsA("BasePart") and p.Name:find("^Walk_CageRimIn") then
				local d = flat(p.Position - floor.Position).Magnitude
				if not bestD or d < bestD then best, bestD = p, d end
			end
		end
	end
	best = best or plot:FindFirstChild("Walk_CageNear", true)
	if not best then return nil end
	return best.Position + Vector3.new(0, best.Size.Y / 2 + 3, 0)
end

-- ถังเต็ม → เดินไปข้างกระชังแล้วเท "Pour" (ต้องมี BucketPourTarget = cageN ซึ่งเกมตั้งตอนถือถังใกล้กระชัง)
local function PourToCage()
	local index = CageWithRoom()
	if not index then setStatus("กระชังเต็ม/อ่านกระชังไม่ได้") return false end
	local plot = PlotByOwner() or PlotFallback()
	local goal = plot and PourSpot(plot, index)
	if not goal then setStatus("หาจุดเทกระชังไม่เจอ") return false end
	local c, hum = Char()
	if not c then return false end
	local bucket = c:FindFirstChild("Fish bucket") or LocalPlayer.Backpack:FindFirstChild("Fish bucket")
	if bucket and bucket.Parent ~= c then pcall(hum.EquipTool, hum, bucket) sleep(0.4, 0.7) end
	setStatus("เดินไปเทปลาลงกระชัง...")
	PathTo(goal, function() return Hub.Running and Fishing() end)
	local t0 = os.clock()
	while os.clock() - t0 < 3 do
		local tg = LocalPlayer:GetAttribute("BucketPourTarget")
		if type(tg) == "string" and tg:match("^cage") then break end
		task.wait(0.1)
	end
	local tg = LocalPlayer:GetAttribute("BucketPourTarget")
	if not (type(tg) == "string" and tg:match("^cage")) then setStatus("เทกระชังไม่ได้ (ไม่อยู่ในระยะ)") return false end
	SellGap()
	local res = Invoke("FishBucket", "Pour")
	if type(res) == "table" and res.ok then
		local n = type(res.args) == "table" and res.args.count or "?"
		setStatus("เทปลาลงกระชัง " .. tostring(n) .. " ตัว")
		return true
	end
	setStatus("เทกระชังไม่ได้: " .. tostring(type(res) == "table" and res.key or "?"))
	return false
end

-- 🌊 คัดปลา (Auto Island): ถูกกว่าเกณฑ์ → ปล่อยลงทะเล
-- ปลาที่เพิ่งจับเซิร์ฟเวอร์เก็บเข้าถังก่อนปล่อยทัน → คัดตอนถังเต็มด้วย TakeOut แล้วค่อยปล่อย
-- ปลาหายาก/กลายพันธุ์ (special) และปลาที่รอให้เลือก (card) เก็บไว้เสมอ
local Cull = { judged = setmetatable({}, { __mode = "k" }), keptIds = {} }

function Cull.on() return Hub.Running and (Cull.manual or (Hub.Toggles.AutoIsland and Hub.Toggles.DropCheap)) end

-- ปล่อยปลาที่ถืออยู่ถ้าราคาต่ำกว่าเกณฑ์
function Cull.held()
	if not Cull.on() then return false end
	local c = Char()
	local held = c and c:FindFirstChild("HeldFish")
	if not held or Cull.judged[held] then return false end
	local data
	for _ = 1, 6 do
		local res = Invoke("ReleaseHeldFish", "Info")
		if type(res) == "table" and res.ok and type(res.data) == "table" then data = res.data break end
		if not (type(res) == "table" and res.key == "TOO_FAST") or held.Parent ~= c then break end
		task.wait(0.25)
	end
	if not data then return false end
	local price = tonumber(data.price)
	if data.special or data.card or not data.id or not price or price >= (Hub.Settings.KeepPrice or 150) then
		Cull.judged[held] = true
		return false
	end
	setStatus(string.format("กำลังปล่อยปลาถูก %s (%d บาท)...", tostring(data.species), price))
	task.wait((tonumber(data.hold) or 3) + 0.3) -- เท่ากับกดปุ่มปล่อยค้างไว้
	for _ = 1, 4 do
		if held.Parent ~= c or not Cull.on() then break end
		local res = Invoke("ReleaseHeldFish", "Release", data.id)
		if type(res) == "table" and res.ok then
			Hub.Stats.Dropped = (Hub.Stats.Dropped or 0) + 1
			setStatus(string.format("ปล่อยปลาถูกลงทะเล %s (%d บาท) • รวม %d", tostring(data.species), price, Hub.Stats.Dropped))
			local t0 = os.clock()
			while held.Parent == c and os.clock() - t0 < 3 do task.wait(0.05) end
			return true
		end
		task.wait(0.5)
	end
	return false
end

-- ถังเต็ม → หยิบตัวถูกออกมาปล่อยทีละตัว คืนจำนวนที่ปล่อย
function Cull.bucket()
	if not Cull.on() then return 0 end
	SellGap()
	local res = Invoke("FishBucket", "List")
	local items = type(res) == "table" and type(res.data) == "table" and res.data.items
	if type(items) ~= "table" then return 0 end
	local dropped = 0
	for _, v in ipairs(items) do
		if not Cull.on() or BeingArrested() then break end
		local price = tonumber(v.price)
		local plain = v.mutation == nil or v.mutation == "" or v.mutation == "Normal"
		if v.id and price and price < (Hub.Settings.KeepPrice or 150) and plain and not v.illegal and not Cull.keptIds[v.id] then
			local c, hum = Char()
			if not c or c:FindFirstChild("HeldFish") then break end
			pcall(hum.UnequipTools, hum)
			SellGap()
			local out = Invoke("FishBucket", "TakeOut", v.id)
			if not (type(out) == "table" and out.ok) then break end
			local t0 = os.clock()
			while not c:FindFirstChild("HeldFish") and os.clock() - t0 < 2 do task.wait(0.05) end
			task.wait(1.1)
			if Cull.held() then
				dropped += 1
			else
				Cull.keptIds[v.id] = true -- ปล่อยไม่ได้/ตัวหายาก → เก็บคืนถัง ไม่ลองซ้ำ
				if c:FindFirstChild("HeldFish") then
					SellGap()
					Invoke("FishBucket", "Put")
					task.wait(1)
				end
			end
		end
	end
	return dropped
end

-- ปุ่ม "คัดทิ้งตอนนี้": ปล่อยตัวถูกในมือ + ในถัง (ต้องอยู่ใกล้น้ำและไม่ได้นั่ง)
function Cull.now()
	Cull.request, Cull.manual = false, true
	table.clear(Cull.keptIds)
	table.clear(Cull.judged)
	local ok, n = pcall(function()
		local count = Cull.held() and 1 or 0
		return count + Cull.bucket()
	end)
	Cull.manual = false
	setStatus(ok and ("คัดทิ้งเสร็จ " .. n .. " ตัว") or ("คัดทิ้งไม่สำเร็จ: " .. tostring(n):sub(1, 60)))
end

-- ปลาที่จับได้จะมาถือในมือ → ใส่กระชัง (ถ้าเปิด) หรือใส่ถัง
local function StoreHeldFish()
	local t0 = os.clock()
	while Hub.Running and os.clock() - t0 < 4 do
		local c = Char()
		local held = c and c:FindFirstChild("HeldFish")
		if held then
			local w0 = os.clock() -- รอเซิร์ฟเวอร์ใส่ถังเอง แต่ไปต่อทันทีที่ปลาหายจากมือ
			while held.Parent == c and os.clock() - w0 < 1.6 do task.wait(0.05) end
			c = Char()
			held = c and c:FindFirstChild("HeldFish")
			if not held then return true end -- เซิร์ฟเวอร์ใส่ถังให้เอง (FishBucket.AUTO)
			if held:GetAttribute("BucketOk") ~= true and TryCageHeld() then return true end -- ปลาใหญ่ใส่ถังไม่ได้ → ลองกระชัง
			if held:GetAttribute("BucketOk") == true and not BucketFull() then
				sleep(0.4, 0.9)
				SellGap()
				local res = Invoke("FishBucket", "Put")
				if type(res) == "table" and res.ok then return true end
				if type(res) == "table" and res.key == "TOO_FAST" then
					sleep(1.0, 1.4)
					res = Invoke("FishBucket", "Put")
					if type(res) == "table" and res.ok then return true end
				end
			end
			return false
		end
		task.wait(0.1)
	end
	return true
end

-- ==============================================================
-- 🎣 AUTO FISH LOOP
-- ==============================================================
local function FishIsIllegal(fish)
	if type(fish) ~= "table" then return false end
	if fish.illegal == true or fish.isIllegal == true then return true end
	local sp = fish.species and FishCfg and FishCfg.Species and FishCfg.Species[fish.species]
	if sp and sp.illegal == true then return true end
	return false
end

local biteData = {}
AddConn(R("FishingEvent").OnClientEvent:Connect(function(kind, data)
	data = data or {}
	if kind == "Bite" and data.castId then
		biteData[data.castId] = biteData[data.castId] or { at = os.clock(), window = data.window }
	elseif kind == "Lost" and data.castId then
		biteData[data.castId] = { lost = true }
	elseif kind == "Caught" and data.fish and Fishing() then
		local fish = data.fish
		Hub.LastFish = fish
		if FishIsIllegal(fish) then
			local choice = Hub.Toggles.ReleaseIllegal and "Release" or "Keep"
			task.delay(0.5 + math.random() * 0.8, function()
				Invoke("IllegalChoice", fish.id, choice)
			end)
		end
	end
end))

local function rateOk()
	local now = os.clock()
	local keep = {}
	for _, t in ipairs(Hub.CatchTimes) do if now - t < 3600 then keep[#keep + 1] = t end end
	Hub.CatchTimes = keep
	return #keep < (Hub.Settings.MaxPerHour or 300)
end

local function GoToHole()
	local hole = MyHole()
	local _, _, hrp = Char()
	if not (hole and hrp) then return nil end
	if flat(hole - hrp.Position).Magnitude > 3 then
		setStatus("เดินไปหลุมตกปลา...")
		WalkNear(hole + Vector3.new(0, 3, 0), 3.5, function() return Hub.Running and Fishing() end)
	end
	return hole
end

-- อยู่นอกโซนใกล้ฝั่ง (นั่งเรือออกไปเอง) → ตกตรงจุดนั้น ห้ามเดิน ไม่งั้นตกน้ำ
local function AtSea()
	local zone = LocalPlayer:GetAttribute("SeaZone")
	return type(zone) == "string" and zone ~= "" and zone ~= "RaftHole"
end

local function FishOnce()
	local c, hum, hrp = Char()
	if not c then return sleep(1) end
	local atSea = AtSea()
	-- โหมดเกาะ: ถังเต็ม/ปลาใหญ่ ให้ Island.once จัดการ (เทลงลัง / ผูกข้างเรือ / กลับ)
	if Hub.Toggles.AutoIsland and atSea and c:FindFirstChild("HeldFish") and not StoreHeldFish() then return end
	if c:FindFirstChild("HeldFish") then
		if not StoreHeldFish() then
			if atSea then setStatus("ถัง/กระชังรับปลาตัวนี้ไม่ได้ — ขับเรือกลับไปขาย") return sleep(3) end
			if Hub.Toggles.AutoSell then GoSell() else setStatus("มือถือปลาอยู่ (ถังเต็ม/ปลาใหญ่) — เปิด Auto Sell") return sleep(3) end
		end
	end
	if BucketFull() then
		if atSea then setStatus("ถังเต็ม — ขับเรือกลับไปขาย") return sleep(3) end
		local poured = Hub.Toggles.CageMode and PourToCage()
		if not poured and Hub.Toggles.AutoSell then GoSell() end
		if not Fishing() then return end
	end
	if not rateOk() then setStatus("พักตามเพดานปลา/ชม.") return sleep(20) end

	local hole = nil
	if not atSea then hole = GoToHole() end
	if not Fishing() then return end
	local rod = EquipRod()
	if not rod then setStatus("ไม่มีเบ็ดในกระเป๋า") return sleep(3) end
	c, hum, hrp = Char()
	if not c then return end

	-- โยนเบ็ด (ชาร์จแรงเหมือนกดค้าง)
	setStatus("โยนเบ็ด...")
	local power = 0.55 + math.random() * 0.25
	pcall(function() R("FishCharge"):FireServer(true) end)
	if not sleep(power * 1.2) then return end
	local dir
	if hole and flat(hole - hrp.Position).Magnitude > 0.3 then
		dir = flat(hole - hrp.Position).Unit
	else
		local look = Workspace.CurrentCamera.CFrame.LookVector
		dir = flat(look).Magnitude > 0.01 and flat(look).Unit or flat(hrp.CFrame.LookVector).Unit
		-- โหมดเกาะ: ไม่พึ่งกล้อง → โยนออกข้างเรือ ถ้าไม่ลงน้ำค่อยหมุนทิศ
		local fleet = Hub.Toggles.AutoIsland and Workspace:FindFirstChild("Vehicles")
		local boat = fleet and fleet:FindFirstChild("Boat_" .. LocalPlayer.UserId)
		if boat then
			local side = flat(boat:GetPivot().RightVector)
			local turns = { 0, 180, 45, 135, -45, -135, 90, -90 }
			local a = turns[(Hub.CastAngle or 0) % #turns + 1]
			if side.Magnitude > 0.01 then dir = CFrame.Angles(0, math.rad(a), 0):VectorToWorldSpace(side.Unit) end
		end
	end
	local cd = 1.05 - (os.clock() - (Hub.LastResultAt or 0)) -- CAST_COOLDOWN 1s ของเซิร์ฟเวอร์
	if cd > 0 then task.wait(cd) end
	local cast = Invoke("CastLine", power, dir)
	if not (type(cast) == "table" and cast.ok and cast.args) then
		local key = type(cast) == "table" and cast.key or "?"
		setStatus("โยนไม่ได้: " .. tostring(key))
		if key == "CAST_NO_WATER" then Hub.CastAngle = (Hub.CastAngle or 0) + 1 end
		return sleep(2.5, 4)
	end
	local castId = cast.args.castId

	-- รอปลากิน
	setStatus("รอปลากินเบ็ด...")
	local t0 = os.clock()
	while Fishing() and Hub.Running and not biteData[castId] and os.clock() - t0 < 45 do task.wait(0.05) end
	local bite = biteData[castId]
	if not bite or bite.lost or not Fishing() then
		Invoke("CancelCast")
		biteData[castId] = nil
		Hub.LastResultAt = os.clock()
		return
	end

	-- ตวัดเบ็ด: เวลาตอบสนองสุ่มแบบคน (ไม่ให้ GrindWatch จับว่านิ่งเกิน)
	local win = tonumber(bite.window) or 1.3
	local react = Hub.Settings.ReactMin + math.random() * (Hub.Settings.ReactMax - Hub.Settings.ReactMin)
	if math.random() < 0.12 then react += math.random() * 0.5 end
	react = math.min(react, math.max(0.25, win - 0.25))
	local elapsed = os.clock() - bite.at
	if react > elapsed then task.wait(react - elapsed) end
	local hook = Invoke("HookFish", castId)
	biteData[castId] = nil
	if not (type(hook) == "table" and hook.ok and hook.args and hook.args.params) then
		Hub.Stats.Lost += 1
		setStatus("ตวัดพลาด: " .. tostring(type(hook) == "table" and hook.key or "?"))
		Hub.LastResultAt = os.clock()
		return
	end
	local hookAt = os.clock()
	local params = hook.args.params

	setStatus("ดึงปลา (Perfect Reel)...")
	local sol = SolveReel(params)
	if not sol then
		Hub.Stats.Lost += 1
		setStatus("แก้มินิเกมไม่ได้ — ยอมปล่อยตัวนี้")
		task.wait(1.5 + math.random())
		Invoke("MinigameResult", castId, false, {}, 60)
		Hub.LastResultAt = os.clock()
		return
	end
	-- รอเวลาจริงให้เท่ากับมินิเกม (server เช็ค minTimeFactor)
	local firstPress = params.waitFirst and (0.15 + math.random() * 0.35) or 0
	local need = sol.steps * ReelSim.STEP * (1.03 + math.random() * 0.07) + firstPress
	local remain = need - (os.clock() - hookAt)
	if remain > 0 and not sleep(remain) then return end
	local res = Invoke("MinigameResult", castId, true, sol.toggles, sol.steps)
	Hub.LastResultAt = os.clock()
	if type(res) == "table" and res.ok then
		Hub.Stats.Caught += 1
		table.insert(Hub.CatchTimes, os.clock())
		local f = type(res.args) == "table" and res.args.fish
		setStatus("ได้ปลา: " .. tostring(f and f.species or "?") .. (f and f.mutation and f.mutation ~= "" and (" [" .. f.mutation .. "]") or ""))
	else
		Hub.Stats.Lost += 1
		setStatus("ปลาหลุด: " .. tostring(type(res) == "table" and res.key or "?"))
	end

	local h0 = os.clock()
	local ch = Char()
	while ch and not ch:FindFirstChild("HeldFish") and os.clock() - h0 < 0.35 do task.wait(0.05) end
	if ch and ch:FindFirstChild("HeldFish") and not StoreHeldFish() and Hub.Toggles.AutoSell and not AtSea() then GoSell() end
	if math.random(1, 100) <= (Hub.Settings.BreakChance or 0) then
		setStatus("พักสั้นๆ (แบบคน)")
		sleep(4, 14)
	end
end

-- ==============================================================
-- 🌳 AUTO TAP (งานกรีดยาง: RubberJob "TapStart" → "TapFinish")
-- ==============================================================
local tappedAt = {}
local TAP_REST = 490 -- ต้นเดิมกรีดซ้ำได้หลัง 480 วิ

local function UsePrompt(prompt)
	if typeof(fireproximityprompt) == "function" then
		pcall(fireproximityprompt, prompt)
	else
		pcall(function()
			prompt:InputHoldBegin()
			task.wait(prompt.HoldDuration + 0.15)
			prompt:InputHoldEnd()
		end)
	end
end

local function EquipWhere(match)
	local c, hum = Char()
	if not c then return nil end
	for _, box in ipairs({ c, LocalPlayer.Backpack }) do
		for _, t in ipairs(box:GetChildren()) do
			if t:IsA("Tool") and match(t) then
				if t.Parent ~= c then pcall(hum.EquipTool, hum, t) sleep(0.4, 0.7) end
				return t
			end
		end
	end
	return nil
end

local function tapKeep() return Hub.Running and Hub.Toggles.AutoTap and not Hub.Toggles.AutoDurian end

local function StartRubberJob()
	local desk = Workspace:FindFirstChild("RubberJob") and Workspace.RubberJob:FindFirstChild("RubberJobDesk")
	local prompt = desk and desk:FindFirstChild("RubberJobPrompt", true)
	if not prompt then setStatus("หาโต๊ะรับงานกรีดยางไม่เจอ") return false end
	local holder = prompt.Parent
	local pos = holder:IsA("Attachment") and holder.WorldPosition or (holder:IsA("BasePart") and holder.Position) or desk:GetPivot().Position
	setStatus("เดินไปรับงานกรีดยาง...")
	WalkNear(pos, 5.5, tapKeep)
	local _, _, hrp = Char()
	if not (hrp and tapKeep()) or flat(pos - hrp.Position).Magnitude > 9 then return false end
	sleep(0.4, 0.9)
	UsePrompt(prompt)
	local t0 = os.clock()
	while os.clock() - t0 < 4 do
		if LocalPlayer:GetAttribute("Job") == "Rubber" then return true end
		task.wait(0.1)
	end
	setStatus("รับงานกรีดยางไม่ได้: " .. tostring(prompt:GetAttribute("Why") or "?"))
	return false
end

local function NextRubberTree()
	local _, _, hrp = Char()
	if not hrp then return nil end
	local best, bestD
	for _, tree in ipairs(CollectionService:GetTagged("HarvestTree")) do
		if tree:IsA("Model") and tree:IsDescendantOf(Workspace) and tree:GetAttribute("TreeType") == "Rubber"
			and (tonumber(tree:GetAttribute("FruitCount")) or 0) == 0
			and tree:GetAttribute("JobTapBy") == nil
			and os.clock() - (tappedAt[tree] or -math.huge) >= TAP_REST then
			local d = flat(tree:GetPivot().Position - hrp.Position).Magnitude
			if not bestD or d < bestD then best, bestD = tree, d end
		end
	end
	return best
end

local function TapOnce()
	if not Char() then return sleep(1) end
	if LocalPlayer:GetAttribute("Job") ~= "Rubber" then
		if not StartRubberJob() then return sleep(4, 6) end
		return sleep(0.8, 1.4)
	end
	local tree = NextRubberTree()
	if not tree then setStatus("กรีดครบทุกต้นแล้ว รอต้นพร้อมใหม่") return sleep(10) end

	-- จุดยืน: ด้านหน้ารอยกรีด (RubberTapSpot ที่เกมสร้างตอนมีงาน)
	local pivot = tree:GetPivot()
	local att = tree:FindFirstChild("RubberTapSpot", true)
	local spot = att and att.WorldPosition or pivot:PointToWorldSpace(Vector3.new(-0.33, 3.1, 0.56))
	local out = flat(spot - pivot.Position)
	out = out.Magnitude > 0.05 and out.Unit or Vector3.new(0, 0, 1)
	local stand = Vector3.new(spot.X, pivot.Position.Y, spot.Z) + out * 2.4 + Vector3.new(0, 3, 0)
	setStatus("เดินไปต้นยาง...")
	WalkNear(stand, 2, tapKeep)
	local _, _, hrp = Char()
	if not (hrp and tapKeep()) then return end
	if flat(spot - hrp.Position).Magnitude > 5.5 then
		tappedAt[tree] = os.clock() - TAP_REST + 90
		return sleep(0.3)
	end

	EquipWhere(function(t) return t:GetAttribute("JobTool") ~= nil end)
	sleep(0.2, 0.6)
	local res = Invoke("RubberJob", "TapStart", tree)
	if not (type(res) == "table" and res.ok) then
		tappedAt[tree] = os.clock() - TAP_REST + 60
		setStatus("กรีดต้นนี้ไม่ได้: " .. tostring(type(res) == "table" and res.key or "?"))
		return sleep(1.2, 2)
	end
	setStatus("กำลังกรีดยาง...")
	-- มินิเกมกรีดแบบใหม่ เกมกำหนดขั้นต่ำ 0.8 วิ (ถ้าเซิร์ฟเวอร์ไม่รับจะกลับไปรอแบบเดิมเอง)
	local fast = Hub.Toggles.FastMini and not Hub.TapSlow
	local lo, hi = 2.6, 4.8
	if fast then lo, hi = 1.0, 1.4 end
	if not sleep(lo, hi) then return end
	if not tapKeep() then
		local ev = R("RubberJobEvent")
		if ev then ev:FireServer("TapCancel") end
		return
	end
	local grade = math.random() < 0.85 and "A" or "B"
	res = Invoke("RubberJob", "TapFinish", grade)
	if type(res) == "table" and res.ok then
		tappedAt[tree] = os.clock()
		Hub.Stats.Tapped = (Hub.Stats.Tapped or 0) + 1
		setStatus("กรีดแล้ว " .. Hub.Stats.Tapped .. " ต้น")
	else
		if fast then Hub.TapSlow = true end
		tappedAt[tree] = os.clock() - TAP_REST + 60
		setStatus("กรีดไม่สำเร็จ: " .. tostring(type(res) == "table" and res.key or "?"))
	end
	return sleep(0.8, 1.8)
end

-- ==============================================================
-- 🍈 AUTO DURIAN (เฝ้าคนสวน/หมา: อยู่ไกลค่อยสอย ใกล้เข้ามาให้หนี)
-- ==============================================================
local DURIAN_FENCE = { minX = 52, maxX = 392, minZ = 867, maxZ = 1090 }
local DURIAN_EXITS = { -- ประตูรั้ว G2/G3/G5/G6 ขยับออกด้านนอก
	Vector3.new(229.5, 10, 840), Vector3.new(229.5, 10, 1118), Vector3.new(24, 10, 978), Vector3.new(418, 10, 900),
}
local CALM_STATES = { Patrol = true, Return = true, Idle = true, Roam = true, Asleep = true, Sleep = true }
local skipFruit = {}
local fleeing = false

local function durianKeep() return Hub.Running and Hub.Toggles.AutoDurian end

-- คืนรายการภัยที่ตื่นอยู่รอบสวน: {pos, look, isDog, calm}
local function Threats()
	local list = {}
	local folder = Workspace:FindFirstChild("OrchardOwners")
	if not folder then return list end
	for _, m in ipairs(folder:GetChildren()) do
		local state = m:GetAttribute("State")
		-- เฉพาะคนสวน/หมาของสวนทุเรียน (เจ้าของสวนอื่นไม่ยุ่งกับเรา)
		if m:GetAttribute("Site") == "Garden_Durian" and state ~= "Asleep" and state ~= "Sleep" and m:IsA("Model") then
			local cf = m:GetPivot()
			list[#list + 1] = { pos = cf.Position, look = cf.LookVector, isDog = m.Name:sub(1, 3) == "Dog", calm = CALM_STATES[state] == true }
		end
	end
	return list
end

local function ThreatNear(point)
	local best = math.huge
	for _, t in ipairs(Threats()) do
		local d = flat(t.pos - point).Magnitude
		if t.isDog then d = d * 1.6 end -- หมาได้กลิ่น 26 studs: ต้องห่างจริงราว GuardDist/1.6
		best = math.min(best, d)
	end
	return best
end

-- อันตรายตอนนี้: เข้าใกล้เกิน / อยู่ในกรวยสายตา (60 studs, 110°) / กำลังตื่นตัว
local lastCutAt = -math.huge
local POLICE_STATION = Vector3.new(305, 7, 540)

local function Wanted()
	return (tonumber(LocalPlayer:GetAttribute("WantedStars")) or 0) > 0 or LocalPlayer:GetAttribute("ThiefTag") == true
end

-- ระยะถึงตำรวจที่ใกล้จุดนี้สุด (NPC + ผู้เล่นเข้าเวร)
local function PoliceDist(point)
	local best = math.huge
	local function consider(m)
		if m and m:IsA("Model") then best = math.min(best, flat(m:GetPivot().Position - point).Magnitude) end
	end
	for _, name in ipairs({ "PoliceNPCs", "MarinePoliceNPCs" }) do
		local folder = Workspace:FindFirstChild(name)
		if folder then for _, m in ipairs(folder:GetChildren()) do consider(m) end end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer and p:GetAttribute("PoliceOnDuty") == true then consider(p.Character) end
	end
	return best
end
local function InGarden(p)
	local f = DURIAN_FENCE
	return p.X > f.minX and p.X < f.maxX and p.Z > f.minZ and p.Z < f.maxZ
end

local function Danger()
	local _, _, hrp = Char()
	if not hrp then return false end
	-- นอกรั้วและมือเปล่า (ไม่ได้เพิ่งสอย) = ยังไม่มีความผิด คนสวนไม่ไล่
	local dirty = Wanted() or LocalPlayer:GetAttribute("Carrying") ~= nil
	if dirty and PoliceDist(hrp.Position) < 90 then return true, "ตำรวจใกล้" end
	if not InGarden(hrp.Position) and LocalPlayer:GetAttribute("Carrying") == nil and os.clock() - lastCutAt > 30 then return false end
	for _, t in ipairs(Threats()) do
		local to = flat(hrp.Position - t.pos)
		local d = to.Magnitude
		if t.isDog then
			if d < 40 then return true, "หมาใกล้" end
		else
			if d < 45 then return true, "คนสวนใกล้" end
			local look = flat(t.look)
			if d < 68 and look.Magnitude > 0.01 and look.Unit:Dot(to.Unit) > 0.5 then return true, "คนสวนหันมาทางนี้" end
			if not t.calm and d < 90 then return true, "คนสวนตื่นตัว" end
		end
	end
	return false
end

local function Flee(why)
	local _, _, hrp = Char()
	if not hrp then return end
	fleeing = true
	setStatus("หนี! " .. tostring(why))
	local best, bestScore
	for _, exit in ipairs(DURIAN_EXITS) do
		local score = math.min(ThreatNear(exit), 150) - flat(exit - hrp.Position).Magnitude * 0.6
		if not bestScore or score > bestScore then best, bestScore = exit, score end
	end
	PathTo(best, durianKeep)
	fleeing = false
	local t0 = os.clock()
	while durianKeep() and os.clock() - t0 < 25 and (Danger()) do task.wait(0.25) end
	sleep(2, 5)
end

local function safeWalk()
	return durianKeep() and not (Danger())
end

local function MyBasket()
	local vehicles = Workspace:FindFirstChild("Vehicles")
	if not vehicles then return nil end
	for _, v in ipairs(vehicles:GetChildren()) do
		if v:GetAttribute("OwnerUserId") == LocalPlayer.UserId then
			local b = v:FindFirstChild("CargoBasket", true)
			if b and b:IsA("Attachment") then return b end
		end
	end
	return nil
end

local function BasketHasRoom()
	return (tonumber(LocalPlayer:GetAttribute("BasketCount")) or 0) < (tonumber(LocalPlayer:GetAttribute("BasketCapacity")) or 6)
end

local function stopDurian(msg)
	Hub.Toggles.AutoDurian = false
	StopWalk()
	setStatus(msg)
end

-- ถือผลอยู่ → ใส่ตะกร้ารถ ถ้าไม่มีก็พาออกนอกสวนแล้วหยุด
local function StashCarried()
	local basket = MyBasket()
	local _, _, hrp = Char()
	if not hrp then return end
	if InGarden(hrp.Position) and (Danger()) then return Flee("ถือของอยู่ คนสวนใกล้") end
	-- เดินไปรถเฉพาะเมื่อรถจอดใกล้สวนและไม่อยู่แถวโรงพัก/ตำรวจ (เดินถือของผ่านโรงพัก = โดนจับ)
	local safeBasket = basket and flat(basket.WorldPosition - hrp.Position).Magnitude < 300
		and flat(basket.WorldPosition - POLICE_STATION).Magnitude > 200 and PoliceDist(basket.WorldPosition) > 100
	if safeBasket and BasketHasRoom() then
		setStatus("เอาทุเรียนไปใส่ตะกร้ารถ...")
		WalkNear(basket.WorldPosition, 6, function() return durianKeep() and PoliceDist((select(3, Char()) or hrp).Position) > 70 end)
		_, _, hrp = Char()
		if hrp and flat(basket.WorldPosition - hrp.Position).Magnitude <= 9.5 then
			sleep(0.3, 0.8)
			local res = Invoke("PutInBasket")
			if type(res) == "table" and res.ok then setStatus("ใส่ตะกร้าแล้ว") return sleep(0.6, 1.2) end
			return stopDurian("ใส่ตะกร้าไม่ได้: " .. tostring(type(res) == "table" and res.key or "?"))
		end
		return sleep(1, 2)
	end
	if InGarden(hrp.Position) then Flee("เอาของออกนอกสวน") end
	stopDurian(basket and (BasketHasRoom() and "รถตะกร้าอยู่ไกล/ใกล้ตำรวจ — จอดใกล้สวนทุเรียนก่อน" or "ตะกร้าเต็มแล้ว — เอาไปขายที่เกาะผู้รับซื้อ") or "ได้ทุเรียน 1 ลูก — จอดรถมีตะกร้าใกล้สวนเพื่อเก็บหลายลูก")
end

-- คนสวนกำลังตื่นตัว (ไล่/ยิงคนอื่น) แถวผลนี้ไหม — ถ้าใช่ อย่าเพิ่งเดินเข้าไป ไม่งั้นเข้าแล้วหนีวนที่ประตู
local function Alerted(point)
	for _, t in ipairs(Threats()) do
		if not t.isDog and not t.calm and flat(t.pos - point).Magnitude < 130 then return true end
	end
	return false
end

local function PickDurian(hrp)
	local folder = Workspace:FindFirstChild("OrchardFruit")
	if not folder then return nil end
	local best, bestScore
	for _, m in ipairs(folder:GetChildren()) do
		local tip = m:GetAttribute("Tip")
		if m:GetAttribute("TreeType") == "Durian" and typeof(tip) == "Vector3" and InGarden(tip)
			and tip.Y - 10 <= 13 and os.clock() > (skipFruit[m.Name] or 0) then
			local clear = ThreatNear(tip)
			if clear >= Hub.Settings.GuardDist and not Alerted(tip) then
				local score = math.min(clear, 160) - flat(tip - hrp.Position).Magnitude * 0.4
				if not bestScore or score > bestScore then best, bestScore = m, score end
			end
		end
	end
	return best
end

local function FindDropped(id, near)
	local folder = Workspace:FindFirstChild("OrchardDropped")
	if not folder then return nil end
	local best, bestD
	for _, m in ipairs(folder:GetChildren()) do
		if m:IsA("Model") and m:GetAttribute("TreeType") == "Durian" then
			if m.Name == id or m:GetAttribute("FruitId") == id then return m end
			local d = flat(m:GetPivot().Position - near).Magnitude
			if d < 8 and (not bestD or d < bestD) then best, bestD = m, d end
		end
	end
	return best
end

local walkFails = 0

local function DurianOnce()
	local _, _, hrp = Char()
	if not hrp then return sleep(1) end
	if LocalPlayer:GetAttribute("Jailed") == true then return stopDurian("โดนจับเข้าคุก — หยุดออโต้ทุเรียน") end
	-- ยังเป็นลูกจ้างอยู่ เกมไม่ให้สอย (JOB_NO_SIDE) → ลาออกก่อน
	local job = LocalPlayer:GetAttribute("Job")
	if job ~= nil then
		if job ~= "Rubber" then return stopDurian("ลาออกจากงาน " .. tostring(job) .. " ก่อนถึงจะสอยได้") end
		setStatus("ลาออกจากงานกรีดยางก่อนไปสอยทุเรียน")
		Invoke("RubberJob", "Quit")
		return sleep(1.5, 2.5)
	end
	if LocalPlayer:GetAttribute("Carrying") ~= nil then return StashCarried() end
	if MyBasket() and not BasketHasRoom() then return stopDurian("ตะกร้าเต็มแล้ว — เอาไปขายที่เกาะผู้รับซื้อ") end
	local bad, why = Danger()
	if bad then return Flee(why) end

	local fruit = PickDurian(hrp)
	if not fruit then setStatus("รอคนสวน/หมาเดินห่างจากต้นทุเรียน...") return sleep(3, 5) end
	local id, tip = fruit.Name, fruit:GetAttribute("Tip")

	-- ยืนให้ปลายก้านอยู่ในระยะสอย 16 studs
	local dy = math.max(0, tip.Y - 10)
	local radius = math.clamp(math.sqrt(math.max(0, 14.5 * 14.5 - dy * dy)) - 1, 2, 8)
	local from = flat(hrp.Position - tip)
	from = from.Magnitude > 0.1 and from.Unit or Vector3.new(0, 0, -1)
	local stand = Vector3.new(tip.X, 10, tip.Z) + from * radius
	setStatus("เดินไปต้นทุเรียน...")
	local startPos = hrp.Position
	local arrived = WalkNear(stand, 2.5, safeWalk)
	if not durianKeep() then return end
	_, _, hrp = Char()
	if hrp and not arrived and not (Danger()) and flat(hrp.Position - startPos).Magnitude < 5 then
		walkFails += 1
		if walkFails >= 3 then walkFails = 0 return stopDurian("เดินติด หาเส้นทางไม่เจอ — เดินออกจากอาคาร/จุดที่ติดเอง แล้วเปิดใหม่") end
		return sleep(1)
	end
	walkFails = 0
	bad, why = Danger()
	if bad then return Flee(why) end
	_, _, hrp = Char()
	if not (hrp and fruit.Parent) then return end
	if (tip - hrp.Position).Magnitude > 16 then skipFruit[id] = os.clock() + 120 return end
	if ThreatNear(tip) < Hub.Settings.GuardDist - 10 then return sleep(1, 2) end

	if not EquipWhere(function(t) return t:GetAttribute("HarvestTool") == "Pole" end) then
		return stopDurian("ไม่มีไม้สอยทุเรียน (Durian Pole)")
	end
	local res = Invoke("StartCut", id)
	if not (type(res) == "table" and res.ok and res.args) then
		skipFruit[id] = os.clock() + 60
		setStatus("สอยไม่ได้: " .. tostring(type(res) == "table" and res.key or "?"))
		return sleep(1.5, 2.5)
	end
	setStatus("กำลังสอยทุเรียน...")
	lastCutAt = os.clock()
	local need = (tonumber(res.args.cutTime) or 4) * (Hub.Toggles.FastMini and (0.98 + math.random() * 0.02) or (1.02 + math.random() * 0.1)) + 0.05
	local t0 = os.clock()
	while os.clock() - t0 < need do
		bad, why = Danger()
		if bad or not durianKeep() then
			Invoke("CancelCut")
			if bad then return Flee(why) end
			return
		end
		task.wait(0.1)
	end
	res = Invoke("FinishCut", id)
	if not (type(res) == "table" and res.ok) then
		skipFruit[id] = os.clock() + 60
		setStatus("สอยไม่สำเร็จ: " .. tostring(type(res) == "table" and res.key or "?"))
		return sleep(1, 2)
	end
	Hub.Stats.Durian = (Hub.Stats.Durian or 0) + 1

	-- รอผลตกถึงพื้นแล้วเก็บ
	sleep(1.2, 1.8)
	local drop = FindDropped(id, tip)
	if not drop then setStatus("หาผลที่ตกไม่เจอ") return sleep(1) end
	local dropPos = drop:GetPivot().Position
	WalkNear(dropPos + Vector3.new(0, 3, 0), 4, safeWalk)
	bad, why = Danger()
	if bad then return Flee(why) end
	if not (durianKeep() and drop.Parent) then return end
	res = Invoke("PickUpFruit", drop.Name)
	if not (type(res) == "table" and res.ok) then
		setStatus("เก็บผลไม่ได้: " .. tostring(type(res) == "table" and res.key or "?"))
		return sleep(1, 2)
	end
	setStatus("เก็บทุเรียนแล้ว (สอยรวม " .. Hub.Stats.Durian .. ")")
	return sleep(0.4, 1)
end


-- ==============================================================
-- 🚀 เรือเร็ว: แก้ Config.Boat ฝั่ง client (BoatController ใช้ cfg ตัวนี้คำนวณความเร็วเอง)
--    ช่วงค่าอิงตาม BoatTuneLive ของเกม (MAX 20–160, SLOW ≤ 40) → ไม่เกินที่เซิร์ฟเวอร์ยอมให้แอดมินจูน
--    Lv1 ใช้ตาราง Boat ตรงๆ, Lv2+ ใช้ overlay ที่ cache ไว้ → แก้ LEVELS แล้ว refresh (ขึ้นเรือใหม่ถึงมีผล)
-- ==============================================================
local BoatBoost = { saved = nil }
do
	local BoatCfg, VehicleFeel
	pcall(function() BoatCfg = require(Shared.Config.Boat) end)
	pcall(function() VehicleFeel = require(Shared.Config.VehicleFeel) end)
	local FIELDS = { "MAX_SPEED", "SLOW_SPEED", "ACCEL_SCALE" }

	local function targets()
		local list = { BoatCfg }
		if type(BoatCfg.LEVELS) == "table" then
			for _, lv in pairs(BoatCfg.LEVELS) do if type(lv) == "table" then list[#list + 1] = lv end end
		end
		return list
	end

	local function want(t, field, orig)
		-- ตรึง 86: วิ่งจริงแล้ว 95 หยุดกลางทาง, 120+ โดนดึงกลับ (Lv2=90 คงค่าเดิมของเกม)
		if field == "MAX_SPEED" then return math.max(orig, 86) end
		if field == "SLOW_SPEED" then return Hub.Toggles.BoatSlowZone and math.max(orig, 40) or orig end
		if field == "ACCEL_SCALE" then
			-- เกมคิด speed += curve * top * ACCEL_SCALE * dt แล้ว clamp ที่ top → ค่าสูงมาก = เต็มสปีดในเฟรมแรก
			-- ยกเว้นตอนออโต้ขับไปเกาะ (ตัวขับคุมความเร็วด้วยคันเร่ง จะพุ่งชน)
			-- curve ที่ความเร็ว 0 = 0.24 → ต้อง ~1000 ถึงจะเต็มในเฟรมเดียวแม้เล่น 240 FPS
			if Hub.Toggles.BoatInstant and not Hub.Toggles.AutoIsland then return 1000 end
			return orig * 1.3
		end
		return orig
	end

	function BoatBoost.restore()
		if not (BoatCfg and BoatBoost.saved) then return end
		for t, fields in pairs(BoatBoost.saved) do
			for k, v in pairs(fields) do t[k] = v end
		end
		BoatBoost.saved = nil
		if VehicleFeel and VehicleFeel.refresh then pcall(VehicleFeel.refresh) end
	end

	function BoatBoost.apply()
		if not BoatCfg then return end
		BoatBoost.saved = BoatBoost.saved or {}
		local changed = false
		for _, t in ipairs(targets()) do
			local orig = BoatBoost.saved[t]
			if not orig then
				orig = {}
				for _, k in ipairs(FIELDS) do if type(rawget(t, k)) == "number" then orig[k] = t[k] end end
				BoatBoost.saved[t] = orig
			end
			for k, v in pairs(orig) do
				local w = want(t, k, v)
				if t[k] ~= w then t[k] = w changed = true end
			end
		end
		if changed and VehicleFeel and VehicleFeel.refresh then pcall(VehicleFeel.refresh) end
	end

	-- BoatTune (แอดมินจูนสด) อาจเขียนทับค่า → ใส่ซ้ำทุก 2 วิ ขณะเปิด
	task.spawn(function()
		while Hub.Running do
			if Hub.Toggles.BoatBoost then pcall(BoatBoost.apply) elseif BoatBoost.saved then pcall(BoatBoost.restore) end
			task.wait(2)
		end
		pcall(BoatBoost.restore)
	end)
end

-- ==============================================================
-- 🏍️ รถเร็ว: แก้ Config.VehicleFeel ฝั่ง client (LandDrive อ่าน TOP/LAUNCH จากตารางของรถสดทุกเฟรม → มีผลทันที)
--    ครอบคลุมทุกโปรไฟล์รถบก (Motorbike, GiftBike, Bike2T, FamilyTrike ฯลฯ) · เบรก/เลี้ยวใช้ค่าเดิมของเกม
-- ==============================================================
local BikeBoost = { saved = nil }
do
	local Feel
	pcall(function() Feel = require(Shared.Config.VehicleFeel) end)

	function BikeBoost.restore()
		if not BikeBoost.saved then return end
		for t, orig in pairs(BikeBoost.saved) do
			t.TOP, t.LAUNCH = orig.TOP, orig.LAUNCH
		end
		BikeBoost.saved = nil
	end

	function BikeBoost.apply()
		if type(Feel) ~= "table" then return end
		BikeBoost.saved = BikeBoost.saved or {}
		for _, t in pairs(Feel) do
			-- โปรไฟล์รถบก = ตารางที่มีทั้ง TOP และ LAUNCH
			if type(t) == "table" and type(rawget(t, "TOP")) == "number" and type(rawget(t, "LAUNCH")) == "number" then
				local orig = BikeBoost.saved[t]
				if not orig then
					orig = { TOP = t.TOP, LAUNCH = t.LAUNCH }
					BikeBoost.saved[t] = orig
				end
				t.TOP = math.max(orig.TOP, Hub.Settings.BikeMaxSpeed or 90)
				t.LAUNCH = orig.LAUNCH * 1.3
			end
		end
	end

	-- เรียกทันทีเมื่อกดสวิตช์/เลื่อนสไลเดอร์
	function BikeBoost.sync()
		if Hub.Running and Hub.Toggles.BikeBoost then pcall(BikeBoost.apply) else pcall(BikeBoost.restore) end
	end

	task.spawn(function()
		while Hub.Running do
			BikeBoost.sync()
			task.wait(2)
		end
		pcall(BikeBoost.restore)
	end)
end

-- ==============================================================
-- ↪️ เลี้ยวไว (เรือ + รถ/มอไซค์): คูณค่าเลี้ยวฝั่ง client — คนละฟิลด์กับ BoatBoost/BikeBoost จึงไม่ทับกัน
--    รถ: LandDrive อ่านตารางสดทุกเฟรม → มีผลทันที · เรือ Lv1 ทันที, Lv2+ ต้องลุกแล้วขึ้นใหม่
-- ==============================================================
local TurnBoost = {}
do
	-- ค่า 1 = คูณ (ยิ่งมากยิ่งเลี้ยวไว), -1 = หาร (รัศมี/เวลาหน่วง/อาการไถล ยิ่งน้อยยิ่งไว)
	local BOAT = { TURN_SCALE = 1, TURN_SLOW_ZONE_DEG = 1, MIN_RADIUS = -1, YAW_RESPONSE = -1, YAW_RELEASE = -1, SLIP_LOW = -1, SLIP_TOP = -1 }
	local LAND = { STEER_RATE = 1, STEER_RETURN = 1, YAW_RESPONSE = 1, RADIUS_MIN = -1, RADIUS_ADD = -1 }
	local saved = {} -- [ตาราง] = ค่าเดิม
	local BoatCfg, Feel
	pcall(function() BoatCfg = require(Shared.Config.Boat) end)
	pcall(function() Feel = require(Shared.Config.VehicleFeel) end)

	local function patch(t, fields, mult)
		local orig = saved[t]
		if not orig then
			orig = {}
			for k in pairs(fields) do
				if type(rawget(t, k)) == "number" then orig[k] = t[k] end
			end
			saved[t] = orig
		end
		local changed = false
		for k, v in pairs(orig) do
			local w = v
			if mult ~= 1 then w = fields[k] > 0 and v * mult or v / mult end
			if t[k] ~= w then t[k] = w changed = true end
		end
		return changed
	end

	local function run(mult, boatMult)
		local boatChanged = false
		if type(BoatCfg) == "table" then
			boatChanged = patch(BoatCfg, BOAT, boatMult)
			for _, lv in pairs(type(BoatCfg.LEVELS) == "table" and BoatCfg.LEVELS or {}) do
				if type(lv) == "table" then boatChanged = patch(lv, BOAT, boatMult) or boatChanged end
			end
		end
		if type(Feel) == "table" then
			for _, t in pairs(Feel) do
				-- โปรไฟล์รถบก = ตารางที่มี TOP และ RADIUS_MIN
				if type(t) == "table" and type(rawget(t, "TOP")) == "number" and type(rawget(t, "RADIUS_MIN")) == "number" then
					patch(t, LAND, mult)
				end
			end
			-- เรือเลเวล 2+ ใช้ overlay ที่ cache ไว้
			if boatChanged and Feel.refresh then pcall(Feel.refresh) end
		end
	end

	function TurnBoost.restore() pcall(run, 1, 1) end

	function TurnBoost.sync()
		if not (Hub.Running and Hub.Toggles.TurnBoost) then return TurnBoost.restore() end
		local mult = (Hub.Settings.TurnPercent or 160) / 100
		-- ตอนออโต้ขับไปเกาะใช้ค่าเลี้ยวเดิม (ตัวขับกด A/D แบบเปิด/ปิด เลี้ยวไวจะส่าย)
		pcall(run, mult, Hub.Toggles.AutoIsland and 1 or mult)
	end

	task.spawn(function()
		while Hub.Running do
			TurnBoost.sync()
			task.wait(2)
		end
		TurnBoost.restore()
	end)
end

-- ==============================================================
-- 🚤 ไปตกปลาตามเกาะ: ขับเรือจริง (A* หลบสิ่งกีดขวาง + กด W/A/S/D) ไม่วาร์ป
-- ==============================================================
local ISLANDS = {
	RockIsland = { name = "เกาะหิน", goal = Vector3.new(223, 0, -752), radius = 95, via = {}, fuel = 5 },
	KohTapu = { name = "เกาะตาปูน", goal = Vector3.new(1490, 0, 1050), radius = 120, via = { Vector3.new(760, 0, -90), Vector3.new(1100, 0, 700) }, fuel = 9 },
	OpenSea = { name = "ทะเลเปิด", goal = Vector3.new(260, 0, -420), radius = 45, via = {}, fuel = 4 },
}
local Island = {}
do
	local Sail
	Sail = { CELL = 12, held = {} }

	function Sail.boat()
		local v = workspace:FindFirstChild("Vehicles")
		local m = v and v:FindFirstChild("Boat_" .. LocalPlayer.UserId)
		return m, m and m:FindFirstChild("DriverSeat")
	end

	-- มือถือไม่มีคีย์ W/A/S/D: เขียนค่าที่ DriverSeat แบบเดียวกับแป้นขับบนจอของเกม (DrivePad)
	Sail.direct = IS_TOUCH
	Sail.resyncs = 0

	local function axis(plus, minus) return (Sail.held[plus] and 1 or 0) - (Sail.held[minus] and 1 or 0) end

	local function writeSeat()
		local _, seat = Sail.boat()
		local _, hum = Char()
		if not (seat and hum and hum.SeatPart == seat) then return end
		seat.ThrottleFloat = axis(Enum.KeyCode.W, Enum.KeyCode.S)
		seat.SteerFloat = axis(Enum.KeyCode.D, Enum.KeyCode.A)
	end

	local function driveSeat()
		local held = Sail.held
		local any = held[Enum.KeyCode.W] or held[Enum.KeyCode.A] or held[Enum.KeyCode.S] or held[Enum.KeyCode.D]
		if any and not Sail.bind then
			Sail.bind = "NSD_" .. HttpService:GenerateGUID(false):sub(1, 8)
			-- ต้องเขียนหลัง ControlModule (Input) และ DrivePad ของเกม (Input + 1)
			RunService:BindToRenderStep(Sail.bind, Enum.RenderPriority.Input.Value + 2, writeSeat)
		elseif not any and Sail.bind then
			pcall(RunService.UnbindFromRenderStep, RunService, Sail.bind)
			Sail.bind = nil
		end
		writeSeat()
	end

	local function sendKey(code, down)
		local vim = SafeGetService("VirtualInputManager")
		if vim and pcall(vim.SendKeyEvent, vim, down, code, false, game) then return true end
		local press = down and keypress or keyrelease
		return typeof(press) == "function" and (pcall(press, string.byte(code.Name)))
	end

	function Sail.key(code, down)
		if (Sail.held[code] or false) == down then return end
		Sail.held[code] = down
		if not Sail.direct then
			if sendKey(code, down) then return end
			Sail.direct = true -- ตัวรันกดคีย์จำลองไม่ได้
		end
		driveSeat()
	end

	function Sail.release()
		for _, k in ipairs({ Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D }) do Sail.key(k, false) end
	end

	local function overlapParams()
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local skip = { LocalPlayer.Character }
		local m = Sail.boat()
		if m then skip[#skip + 1] = m end
		for _, other in ipairs(Players:GetPlayers()) do
			if other.Character then skip[#skip + 1] = other.Character end
		end
		params.FilterDescendantsInstances = skip
		return params
	end

	-- ช่องว่ายผ่านได้ไหม (เผื่อความกว้างเรือ)
	function Sail.blocked(x, z, params, pad)
		local size = Vector3.new(Sail.CELL + pad, 5, Sail.CELL + pad)
		for _, part in ipairs(workspace:GetPartBoundsInBox(CFrame.new(x, 2.5, z), size, params)) do
			if part.CanCollide then return true, part end
		end
		return false
	end

	function Sail.plan(from, goal, stopRadius, extra)
		local C = Sail.CELL
		local params = overlapParams()
		local cache = {}
		local function key(i, k) return i * 100000 + k end
		local function free(i, k)
			local id = key(i, k)
			local v = cache[id]
			if v == nil then
				v = not (extra[id] or Sail.blocked(i * C, k * C, params, 6))
				cache[id] = v
			end
			return v
		end
		local si, sk = math.floor(from.X / C + 0.5), math.floor(from.Z / C + 0.5)
		local gx, gz = goal.X / C, goal.Z / C
		local function h(i, k) return math.sqrt((i - gx) ^ 2 + (k - gz) ^ 2) end

		local heap = {}
		local function push(f, i, k)
			heap[#heap + 1] = { f, i, k }
			local n = #heap
			while n > 1 and heap[math.floor(n / 2)][1] > heap[n][1] do
				local p = math.floor(n / 2)
				heap[p], heap[n] = heap[n], heap[p]
				n = p
			end
		end
		local function pop()
			local top = heap[1]
			local last = table.remove(heap)
			if heap[1] then
				heap[1] = last
				local n = 1
				while true do
					local l, r, m = n * 2, n * 2 + 1, n
					if heap[l] and heap[l][1] < heap[m][1] then m = l end
					if heap[r] and heap[r][1] < heap[m][1] then m = r end
					if m == n then break end
					heap[m], heap[n] = heap[n], heap[m]
					n = m
				end
			end
			return top
		end

		local cost, came, closed = { [key(si, sk)] = 0 }, {}, {}
		push(h(si, sk), si, sk)
		local best, bestH, count = { si, sk }, h(si, sk), 0
		local dirs = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }
		while heap[1] and count < 9000 do
			local node = pop()
			local i, k = node[2], node[3]
			local id = key(i, k)
			if not closed[id] then
				closed[id] = true
				count += 1
				if count % (IS_TOUCH and 150 or 400) == 0 then task.wait() end
				local d = h(i, k)
				if d < bestH then best, bestH = { i, k }, d end
				if d * C <= stopRadius then best = { i, k } break end
				for _, dir in ipairs(dirs) do
					local ni, nk = i + dir[1], k + dir[2]
					local nid = key(ni, nk)
					if not closed[nid] and free(ni, nk) then
						local g = cost[id] + ((dir[1] ~= 0 and dir[2] ~= 0) and 1.414 or 1)
						if not cost[nid] or g < cost[nid] then
							cost[nid] = g
							came[nid] = { i, k }
							push(g + h(ni, nk) * 1.1, ni, nk)
						end
					end
				end
			end
		end
		local out = {}
		local cur = best
		while cur do
			table.insert(out, 1, Vector3.new(cur[1] * C, 2.5, cur[2] * C))
			cur = came[key(cur[1], cur[2])]
		end
		return out
	end

	-- ปุ่มจำลองหลุดได้ (สลับหน้าต่าง ฯลฯ) แล้วเรือจะไม่เลี้ยว/หยุดเอง
	-- → เทียบกับค่าที่ที่นั่งคนขับได้รับจริง ไม่ตรงเกิน 0.25 วิ = ปล่อยทุกปุ่มแล้วกดใหม่
	function Sail.sync()
		if Sail.direct then return end
		local _, seat = Sail.boat()
		local K = Enum.KeyCode
		local function want(plus, minus) return (Sail.held[plus] and 1 or 0) - (Sail.held[minus] and 1 or 0) end
		local function sign(v) return v > 0.1 and 1 or v < -0.1 and -1 or 0 end
		if not seat or (sign(seat.ThrottleFloat) == want(K.W, K.S) and sign(seat.SteerFloat) == want(K.D, K.A)) then
			Sail.badSince = nil
			if seat then Sail.resyncs = 0 end
			return
		end
		Sail.badSince = Sail.badSince or os.clock()
		if os.clock() - Sail.badSince < 0.25 then return end
		Sail.badSince = nil
		-- กดใหม่หลายรอบติดแล้วที่นั่งยังไม่รับ → ตัวรันนี้กดคีย์ไม่ติด เปลี่ยนไปเขียนค่าที่นั่งแทน
		Sail.resyncs += 1
		if Sail.resyncs >= 6 then
			for _, k in ipairs({ K.W, K.A, K.S, K.D }) do
				if Sail.held[k] then sendKey(k, false) end
			end
			Sail.direct = true
			driveSeat()
			return
		end
		local keep = {}
		for _, k in ipairs({ K.W, K.A, K.S, K.D }) do
			keep[k] = Sail.held[k]
			Sail.held[k] = true
			Sail.key(k, false)
		end
		task.wait(0.05)
		for k, v in pairs(keep) do
			if v then Sail.key(k, true) end
		end
	end

	-- ค้างปุ่มปัจจุบันไว้ seconds วิ โดยคอยกดซ้ำถ้าหลุด
	function Sail.hold(seconds)
		local t0 = os.clock()
		while os.clock() - t0 < seconds do
			task.wait(0.1)
			Sail.sync()
		end
	end

	function Sail.speedNow()
		local m, seat = Sail.boat()
		if not seat then return 0 end
		local v = m:GetAttribute("Speed")
		return type(v) == "number" and math.abs(v) or seat.AssemblyLinearVelocity.Magnitude
	end

	-- แตะ S จนเรือเกือบหยุด (ปล่อยคันเร่งเฉยๆ เรือยังไหลต่อไกล) แล้วปล่อยก่อนกลายเป็นถอยหลัง
	function Sail.brake()
		Sail.release()
		local t0 = os.clock()
		while Sail.speedNow() > 12 and os.clock() - t0 < 5 do
			Sail.key(Enum.KeyCode.S, true)
			task.wait(0.1)
			Sail.sync()
		end
		Sail.release()
	end

	-- ขับไปจนห่าง goal ไม่เกิน stopRadius (หรือ arrived() เป็นจริง)
	-- through = จุดผ่านกลางทาง: ถึงแล้วไม่ปล่อยคันเร่ง วิ่งต่อไปจุดถัดไปเลย (ไม่หยุดชะงัก)
	function Sail.to(goal, stopRadius, keepGoing, arrived, through)
		local extra = {}
		local lastPlan, path, idx, planning = 0, nil, 1, false
		local markPos, markT, stuckCount = nil, os.clock(), 0
		local started = os.clock()
		local prevPos, prevT, smooth, turnSide = nil, 0, Sail.speed or 0, 0
		local closest = math.huge
		while os.clock() - started < 240 do
			local _, seat = Sail.boat()
			local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
			if not (seat and hum and hum.SeatPart == seat) then Sail.release() return false, "ไม่ได้นั่งที่คนขับ" end
			if keepGoing and not keepGoing() then Sail.release() return false, "หยุด" end
			local pos = flat(seat.Position)
			local dist = (flat(goal) - pos).Magnitude
			closest = math.min(closest, dist)
			-- จุดผ่านกลางทาง: เฉียดไปแล้วกำลังห่างออก = ผ่านแล้ว ไม่ต้องวนกลับ
			local passed = through and closest < 110 and dist > closest + 25
			if dist <= stopRadius or passed or (arrived and arrived()) then
				if not through then Sail.brake() end
				return true, "ถึงแล้ว"
			end

			local look = flat(seat.CFrame.LookVector).Unit
			-- วางเส้นทางใน thread แยก: A* ใช้หลายเฟรม ถ้ารอตรงนี้พวงมาลัยจะค้าง
			if not planning and os.clock() - lastPlan > 2.5 then
				planning, lastPlan = true, os.clock()
				task.spawn(function()
					local ok, new = pcall(Sail.plan, pos, goal, stopRadius, extra)
					if ok then
						local _, helm = Sail.boat()
						local here = helm and flat(helm.Position) or pos
						local near, nearD = 1, math.huge
						for i, p in ipairs(new) do
							local d = (flat(p) - here).Magnitude
							if d < nearD then near, nearD = i, d end
						end
						path, idx = new, near
					end
					planning = false
				end)
			end
			local now = os.clock()
			if prevPos and now > prevT then smooth = smooth * 0.6 + (pos - prevPos).Magnitude / (now - prevT) * 0.4 end
			prevPos, prevT = pos, now
			Sail.speed = smooth
			if path then
				while path[idx + 1] and (flat(path[idx]) - pos).Magnitude < 22 + smooth * 0.5 do idx += 1 end
			end
			local target = flat((path and path[idx]) or goal)
			local dir = (target - pos)
			dir = dir.Magnitude > 0.1 and dir.Unit or look
			local right = Vector3.new(-look.Z, 0, look.X)
			local err = math.atan2(right:Dot(dir), look:Dot(dir))

			local ahead = 24 + math.min(smooth, 80) * 0.3
			local near = Sail.blocked(pos.X + look.X * ahead, pos.Z + look.Z * ahead, overlapParams(), 0)
			-- กด W ค้างตลอด ถอนเฉพาะตอนจำเป็น: ใกล้จอด / มีของขวาง / เป้าอยู่ด้านหลัง
			local limit = 999
			if not through then
				if dist < stopRadius + 240 then limit = 45 end
				if dist < stopRadius + 110 then limit = 22 end
				if stopRadius < 12 and dist < 30 then limit = 9 end
			end
			if math.abs(err) > 1.6 then limit = math.min(limit, 30) end
			if near then limit = math.min(limit, 16) end
			-- เผื่อช่วง (hysteresis) กันกด/ปล่อยรัวจนเรือกระตุก
			local throttle = Sail.held[Enum.KeyCode.W] or false
			if limit >= 999 or smooth < limit * 0.8 then throttle = true
			elseif smooth > limit * 1.2 then throttle = false end
			Sail.key(Enum.KeyCode.W, throttle)
			-- เข้าใกล้ที่หมาย/เลยเป้าแล้ว แต่ยังเร็วเกิน → เบรกจริง ไม่ใช่แค่ปล่อยคันเร่ง
			local overshot = math.abs(err) > 1.6
			Sail.key(Enum.KeyCode.S, not throttle and (not through or overshot) and smooth > math.max(limit * 1.6, 35))
			-- เป้าอยู่ด้านหลัง: ค้างทิศเลี้ยวเดิม ไม่สลับตามเครื่องหมายที่แกว่งตอน ±180 องศา
			if math.abs(err) > 2.2 and turnSide == 0 then turnSide = err >= 0 and 1 or -1 end
			if math.abs(err) < 1.2 then turnSide = 0 end
			if turnSide ~= 0 then err = turnSide * math.abs(err) end
			local steering = Sail.held[Enum.KeyCode.D] or Sail.held[Enum.KeyCode.A]
			local dead = steering and 0.08 or 0.17
			Sail.key(Enum.KeyCode.D, err > dead)
			Sail.key(Enum.KeyCode.A, err < -dead)
			Sail.sync()

			if not markPos then markPos, markT = pos, os.clock() end
			if os.clock() - markT > 3.5 then
				if (pos - markPos).Magnitude < 4 then
					stuckCount += 1
					if stuckCount > 4 then Sail.release() return false, "เรือติด" end
					local C = Sail.CELL
					local front = pos + look * 18
					extra[math.floor(front.X / C + 0.5) * 100000 + math.floor(front.Z / C + 0.5)] = true
					Sail.release()
					Sail.key(Enum.KeyCode.S, true)
					Sail.hold(2.5) -- ถอยตรงให้พ้นก่อน (หักตั้งแต่แรกจะดันกลับเข้ามุม)
					Sail.key(err > 0 and Enum.KeyCode.A or Enum.KeyCode.D, true)
					Sail.hold(1.5)
					Sail.release()
					path, lastPlan = nil, 0
				end
				markPos, markT = pos, os.clock()
			end
			task.wait(0.1)
		end
		Sail.release()
		return false, "หมดเวลา"
	end

	-- จุดน้ำว่าง (จอดเรือได้) ที่ใกล้ point ที่สุด
	local function waterSpot(point)
		local params = overlapParams()
		for r = 12, 60, 6 do
			for a = 0, 15 do
				local rad = a / 16 * math.pi * 2
				local x, z = point.X + math.cos(rad) * r, point.Z + math.sin(rad) * r
				if not Sail.blocked(x, z, params, 2) then return Vector3.new(x, 0, z) end
			end
		end
		return flat(point)
	end

	-- ปั๊มน้ำมันเรือ: hose = หัวจ่าย, water = จุดจอดเรือ, pier = จุดยืนบนท่าฝั่งเรือ (ตรวจจากแมพจริง)
	local PUMPS = {
		-- post = หลักผูกเรือสาธารณะหน้าปั๊ม (Config.BoatBoard Pier1_Pump / Pier2_Pump)
		{ hose = Vector3.new(30, 6.3, -33), post = Vector3.new(40.65, 0, -25), stage = Vector3.new(52, 0, -62), water = Vector3.new(45, 0, -25), pier = Vector3.new(37, 6, -25) },
		{ hose = Vector3.new(448, 6.3, -28), post = Vector3.new(458.65, 0, -20), stage = Vector3.new(470, 0, -57), water = Vector3.new(463, 0, -20), pier = Vector3.new(455, 6, -20) },
	}

	local returning = false

	local function active() return Hub.Running and Hub.Toggles.AutoIsland and not BeingArrested() end

	local function stop(msg)
		Hub.Toggles.AutoIsland = false
		Sail.release()
		StopWalk()
		setStatus(msg)
		warn("[KrakenHub] " .. msg)
	end

	local function dockPoint()
		local d = LocalPlayer:GetAttribute("BoatDock")
		return typeof(d) == "Vector3" and d or nil
	end

	local function atDock()
		local _, seat = Sail.boat()
		local dock = dockPoint()
		return seat ~= nil and dock ~= nil and flat(seat.Position - dock).Magnitude < 40
	end

	local function berthPoint()
		local m, seat = Sail.boat()
		local p = m and seat and (m:GetAttribute("MoorBerth") or seat:GetAttribute("MoorBerth"))
		if typeof(p) == "Vector3" then return flat(p) end
		if Hub.Berth then return Hub.Berth end
		local dock = dockPoint()
		return dock and waterSpot(dock) or Vector3.new(323, 0, 40)
	end

	-- จุดขึ้นฝั่งที่ใกล้เรือที่สุด (ท่าของแพเรา หรือท่าปั๊มน้ำมัน)
	local function landPoint()
		local _, seat = Sail.boat()
		if not seat then return nil end
		local best, bestD = nil, 40
		local list = { dockPoint() }
		for _, p in ipairs(PUMPS) do list[#list + 1] = p.pier end
		for _, p in pairs(list) do
			local d = flat(seat.Position - p).Magnitude
			if d < bestD then best, bestD = p, d end
		end
		return best
	end

	local function seated()
		local _, hum = Char()
		local _, seat = Sail.boat()
		return hum ~= nil and seat ~= nil and hum.SeatPart == seat
	end

	local function onBoat()
		local _, _, hrp = Char()
		local m = Sail.boat()
		if not (hrp and m) then return false end
		local p = m:GetPivot():PointToObjectSpace(hrp.Position)
		return math.abs(p.X) < 6 and math.abs(p.Z) < 12 and p.Y > -2 and p.Y < 12
	end

	-- เดินตรงเข้าหาจุด (jump = กระโดดข้ามช่องน้ำระหว่างท่ากับเรือ)
	local function MoveTowards(goal, reached, jump, seconds)
		local _, hum, hrp = Char()
		if not hum then return false end
		if reached(hrp) then return true end
		StopWalk()
		local jumpUntil = 0
		walkBind = "NSH_" .. HttpService:GenerateGUID(false):sub(1, 8)
		RunService:BindToRenderStep(walkBind, Enum.RenderPriority.Character.Value + 1, function()
			local d = flat(goal - hrp.Position)
			hum:Move(d.Magnitude > 1.2 and d.Unit or Vector3.zero, false)
			if os.clock() < jumpUntil then hum.Jump = true end
		end)
		local t0, i = os.clock(), 0
		while os.clock() - t0 < seconds and Hub.Running and not reached(hrp) do
			i += 1
			if jump and (i == 3 or hrp.Position.Y < 3) then jumpUntil = os.clock() + 0.2 end
			task.wait(0.2)
		end
		StopWalk()
		return reached(hrp)
	end

	local function Hop(goal, reached) return MoveTowards(goal, reached, true, 3.5) end

	local function firePrompt(prompt)
		if typeof(fireproximityprompt) == "function" then
			fireproximityprompt(prompt)
		else
			prompt:InputHoldBegin()
			task.wait((prompt.HoldDuration or 0) + 0.1)
			prompt:InputHoldEnd()
		end
	end

	local function board()
		if seated() then return true end
		local _, hum, hrp = Char()
		local _, seat = Sail.boat()
		if not (hum and seat) then stop("ไม่พบเรือของคุณ (เรียกเรือก่อน)") return false end
		pcall(hum.UnequipTools, hum)
		task.wait(0.4)
		local function near(r) return (r.Position - seat.Position).Magnitude < 10.5 end
		if not near(hrp) then
			local land = landPoint()
			if not land then stop("เรือไม่อยู่ที่ท่า — เรียกเรือกลับท่าก่อน") return false end
			setStatus("เดินไปขึ้นเรือ...")
			PathTo(land, active)
			if not active() then return false end
			_, hum, hrp = Char()
			if not hrp then return false end
			if not near(hrp) then Hop(seat.Position, near) end
		end
		local prompt = seat:FindFirstChild("VehicleMountPrompt")
		if not (prompt and near(hrp)) then setStatus("ยังขึ้นเรือไม่ได้ ลองใหม่") task.wait(1.5) return false end
		firePrompt(prompt)
		task.wait(1.8)
		return seated()
	end

	local function standUp()
		local _, hum = Char()
		if not hum then return end
		Sail.release()
		Sail.speed = 0
		task.wait(1.5) -- รอเรือชะลอก่อนลุก
		hum.Sit = false
		hum.Jump = true
		task.wait(1.8)
	end

	local function drive(route, goal, radius, arrived)
		local first = 1
		local _, seat = Sail.boat()
		if seat then
			local pos = flat(seat.Position)
			for i, p in ipairs(route) do
				local after = route[i + 1] or goal
				if flat(after - pos).Magnitude + 40 < flat(after - p).Magnitude then first = i + 1 end
			end
		end
		Sail.speed = 0
		for i = first, #route do
			local ok, why = Sail.to(route[i], 60, active, nil, true)
			if not ok then return false, why end
		end
		return Sail.to(goal, radius, active, arrived)
	end

	-- ---------- เทียบท่า: เข้าขนานหลักผูกเรือช้าๆ จนเกมคล้องเชือกให้ (MoorBerth) ----------
	local function moored()
		local m = Sail.boat()
		return m ~= nil and typeof(m:GetAttribute("MoorBerth")) == "Vector3"
	end

	-- หลักผูกเรือหน้าแพตัวเอง + ทิศออกจากแพไปฝั่งน้ำ
	local function raftPost()
		local dock = dockPoint()
		if not dock then return nil end
		pcall(function() LocalPlayer:RequestStreamAroundAsync(dock, 5) end)
		local plot = PlotByOwner() or PlotFallback()
		if not plot then return nil end
		local a = plot:FindFirstChild("Post_MooringA", true)
		local b = plot:FindFirstChild("Post_MooringB", true)
		local post
		if a and b then post = flat((a.Position + b.Position) / 2)
		elseif a or b then post = flat((a or b).Position)
		else post = flat(dock) end
		local d = post - flat(plot:GetPivot().Position)
		local out = math.abs(d.X) >= math.abs(d.Z) and Vector3.new(math.sign(d.X), 0, 0) or Vector3.new(0, 0, math.sign(d.Z))
		return post, out
	end

	-- จุดตั้งลำก่อนเข้าเทียบ (เยื้องออกจากหลัก แล้วถอยไปตามแนวท่า)
	local function staging(post, out)
		local berth = post + out * 4.5
		local along = Vector3.new(-out.Z, 0, out.X)
		local _, seat = Sail.boat()
		local pos = seat and flat(seat.Position) or berth
		local params = overlapParams()
		local best, bestScore
		for _, sign in ipairs({ 1, -1 }) do
			local p = berth + along * (sign * 34) + out * 8
			local score = (p - pos).Magnitude
			-- แนวเข้าเทียบต้องเป็นน้ำโล่งตลอด (ฝั่งที่ติดตัวท่าจะดันค้าง)
			for _, t in ipairs({ 0, 0.25, 0.5, 0.75 }) do
				local q = p:Lerp(berth + out * 1.5, t)
				if Sail.blocked(q.X, q.Z, params, -6) then score += 10000 end
			end
			if not bestScore or score < bestScore then best, bestScore = p, score end
		end
		return best, berth
	end

	local function finalApproach(stage, berth)
		local dir = flat(berth - stage).Unit
		local prev, prevT, speed = nil, 0, 0
		local started = os.clock()
		local markPos, markT = nil, os.clock()
		while os.clock() - started < 20 and active() do
			local _, seat = Sail.boat()
			if not (seat and seated()) then break end
			if moored() then break end
			local pos = flat(seat.Position)
			local now = os.clock()
			if prev and now > prevT then speed = speed * 0.5 + (pos - prev).Magnitude / (now - prevT) * 0.5 end
			prev, prevT = pos, now
			local along = (pos - berth):Dot(dir) -- ติดลบ = ยังไม่ถึง
			if along > -2.5 then break end
			-- ดันติดอะไรอยู่ → ถอยออกแล้วให้ dockAt ตั้งลำใหม่
			if not markPos then markPos, markT = pos, os.clock() end
			if os.clock() - markT > 3 then
				if (pos - markPos).Magnitude < 2 then
					Sail.release()
					Sail.key(Enum.KeyCode.S, true)
					Sail.hold(3.5)
					break
				end
				markPos, markT = pos, os.clock()
			end
			local target = berth + dir * math.min(along + 12, 4)
			local look = flat(seat.CFrame.LookVector).Unit
			local to = target - pos
			to = to.Magnitude > 0.1 and to.Unit or look
			local err = math.atan2(Vector3.new(-look.Z, 0, look.X):Dot(to), look:Dot(to))
			local limit = math.clamp(-along * 0.5, 4, 14)
			Sail.key(Enum.KeyCode.W, speed < limit)
			Sail.key(Enum.KeyCode.S, speed > limit * 1.6)
			Sail.key(Enum.KeyCode.D, err > 0.1)
			Sail.key(Enum.KeyCode.A, err < -0.1)
			Sail.sync()
			task.wait(0.08)
		end
		Sail.release()
		-- เบรกให้นิ่ง แล้วรอเกมคล้องเชือก (ต้องแทบหยุดนิ่งข้างหลัก ~3 วิ)
		local m = Sail.boat()
		if m and not moored() then
			local t0 = os.clock()
			while os.clock() - t0 < 2.5 and (tonumber(m:GetAttribute("Speed")) or 0) > 2.5 and seated() do
				Sail.key(Enum.KeyCode.S, true)
				task.wait(0.1)
				Sail.sync()
			end
			Sail.release()
		end
		local t0 = os.clock()
		while not moored() and os.clock() - t0 < 5 and active() do task.wait(0.2) end
		Sail.speed = 0
		return moored()
	end

	-- ขับตาม route → ตั้งลำ → เข้าเทียบ (พลาดลองใหม่ได้ 3 รอบ)
	local function dockAt(route, post, out, fixedStage)
		for attempt = 1, 3 do
			local stage, berth = staging(post, out)
			stage = fixedStage or stage
			local ok, why = drive(attempt == 1 and route or {}, stage, 9)
			if not ok then return false, why end
			setStatus("กำลังเข้าเทียบท่า... (รอบ " .. attempt .. ")")
			if finalApproach(stage, berth) then return true end
			local _, seat = Sail.boat()
			-- จอดชิดหลักแล้วแต่ยังไม่ผูก → ลุกจากคนขับแล้วรออีกนิด
			if seat and flat(seat.Position - post).Magnitude < 13 then
				standUp()
				local t0 = os.clock()
				while not moored() and os.clock() - t0 < 6 and active() do task.wait(0.3) end
				if moored() then return true end
				if not board() then return false, "ขึ้นเรือไม่ได้" end
			end
			if not active() then return false, "หยุด" end
		end
		return false, "เข้าเทียบไม่สำเร็จ"
	end

	-- ร่องน้ำนอกแนวแพ: แพฝั่งตะวันตกหันออก -X ฝั่งตะวันออกหันออก +X (ห้ามคิดว่าเป็นฝั่งเดียว)
	local function channelX()
		local dock = dockPoint()
		if not dock then return 119 end
		return dock.X < 0 and -119 or 119
	end

	-- ---------- ลังปลาบนเรือ ----------
	local function crateInfo()
		local m = Sail.boat()
		if not m then return 0, 0 end
		return tonumber(m:GetAttribute("CrateFish")) or 0, tonumber(m:GetAttribute("CrateCap")) or 0
	end

	local function cratePos()
		local m = Sail.boat()
		local crate = m and m:FindFirstChild("BoatCrate", true)
		if not crate then return nil end
		return crate:IsA("Model") and crate:GetPivot().Position or crate.Position
	end

	local function walkToCrate(range, extraCheck)
		local goal = cratePos()
		if not goal then return false end
		return MoveTowards(goal, function(r)
			return flat(r.Position - goal).Magnitude < range or (extraCheck ~= nil and extraCheck())
		end, false, 3)
	end

	-- เทถังลงลังบนเรือ: ถือถังเข้าใกล้ลังจนเกมตั้ง BucketPourTarget = "crate" แล้ว FishBucket "Pour"
	local function pourToCrate()
		local c, hum = Char()
		if not c then return false end
		local bucket = c:FindFirstChild("Fish bucket") or LocalPlayer.Backpack:FindFirstChild("Fish bucket")
		if not bucket then return false end
		if bucket.Parent ~= c then pcall(hum.EquipTool, hum, bucket) sleep(0.4, 0.7) end
		setStatus("เทปลาจากถังลงลังบนเรือ...")
		local function ready() return LocalPlayer:GetAttribute("BucketPourTarget") == "crate" end
		for _, range in ipairs({ 3.5, 2 }) do
			walkToCrate(range, ready)
			local t0 = os.clock()
			while not ready() and os.clock() - t0 < 1.5 do task.wait(0.1) end
			if ready() then break end
		end
		if not ready() then return false end
		local before = crateInfo()
		SellGap()
		local res = Invoke("FishBucket", "Pour")
		task.wait(1.8)
		if (type(res) == "table" and res.ok) or crateInfo() > before then return true end
		setStatus("เทลงลังไม่ได้: " .. tostring(type(res) == "table" and res.key or "?"))
		return false
	end

	local function carryingCrate()
		local c = Char()
		return c ~= nil and c:FindFirstChild("CarriedCrate") ~= nil
	end

	-- ยกลังออกจากเรือ (เรือต้องจอดอยู่ และตัวอยู่บนดาดฟ้า)
	local function liftCrate()
		local _, hum = Char()
		if not hum then return false end
		if seated() then standUp() end
		pcall(hum.UnequipTools, hum)
		if not onBoat() then
			local _, seat = Sail.boat()
			local land = landPoint()
			if not (seat and land) then return false end
			PathTo(land, active)
			Hop(seat.Position, function() return onBoat() end)
		end
		setStatus("ยกลังปลาจากเรือ...")
		walkToCrate(3.5)
		task.wait(0.4)
		SellGap()
		local res = Invoke("BoatCrate", "Lift", 1)
		task.wait(1)
		if not carryingCrate() then
			SellGap()
			res = Invoke("BoatCrate", "Lift")
			task.wait(1)
		end
		if carryingCrate() then return true end
		setStatus("ยกลังไม่ได้: " .. tostring(type(res) == "table" and res.key or "?"))
		return false
	end

	local function toLand()
		local _, _, hrp = Char()
		local land = landPoint()
		if hrp and land and onBoat() then
			Hop(land, function(r) return not onBoat() and flat(r.Position - land).Magnitude < 5 end)
		end
	end

	-- ขายทีเดียวทุกอย่างที่ถือ/แบกอยู่ (ถัง + ในมือ + ลังที่แบก) ผ่าน FishFlow "SellAll" · ไม่ขายถุงปู
	local function sellAllAtMarket()
		for _ = 1, 4 do
			if not active() then return false end
			local point = NearestFishBuyer()
			local _, _, hrp = Char()
			if not (point and hrp) then return false end
			if flat(point - hrp.Position).Magnitude > 32 then
				setStatus("เดินไปขายปลาที่แพปลา...")
				WalkNear(point, 20, active)
			end
			_, _, hrp = Char()
			if hrp and flat(point - hrp.Position).Magnitude <= 36 then
				sleep(0.4, 0.8)
				SellGap()
				local quote = Invoke("FishFlow", "SellQuote")
				local ids = {}
				if type(quote) == "table" and quote.ok and type(quote.data) == "table" then
					for _, src in ipairs(quote.data.sources or {}) do
						if src.kind ~= "crab" then
							for _, item in ipairs(src.items or {}) do
								if item.refuse == nil and item.id ~= nil then ids[#ids + 1] = item.id end
							end
						end
					end
				end
				if #ids > 0 then
					sleep(0.8, 1.3)
					SellGap()
					local res = Invoke("FishFlow", "SellAll", ids, {})
					if type(res) == "table" and res.ok then
						local data = type(res.data) == "table" and res.data or {}
						local amount = tonumber(data.money) or 0
						Hub.Stats.Sold += #(data.soldIds or ids)
						Hub.Stats.Earned += amount
						setStatus("ขายแล้ว +" .. tostring(math.floor(amount)))
						return true
					end
					setStatus("ขายไม่สำเร็จ: " .. tostring(type(res) == "table" and res.key or "?"))
				elseif select(2, BucketFull()) > 0 then
					return SellBucket()
				else
					return false
				end
				sleep(1.2, 1.8)
			end
		end
		return false
	end

	-- ปลาใหญ่ที่ผูกข้างเรือ: แก้เชือกทีละตัว → ถือไปขาย
	local function tiedCount()
		local m = Sail.boat()
		return m and tonumber(m:GetAttribute("CrateTiedCount")) or 0
	end

	local function sellTied()
		for _ = 1, 8 do
			if tiedCount() <= 0 or not active() then break end
			local m, seat = Sail.boat()
			local _, hum = Char()
			if not (m and seat and hum) then break end
			pcall(hum.UnequipTools, hum)
			if not onBoat() then
				local land = landPoint()
				if not land then break end
				PathTo(land, active)
				Hop(seat.Position, function() return onBoat() end)
			end
			walkToCrate(3.5)
			local fishId
			local folder = m:FindFirstChild("TiedFish")
			for _, v in ipairs(folder and folder:GetChildren() or {}) do
				if v:GetAttribute("FishId") and v:GetAttribute("OwnerId") == LocalPlayer.UserId then fishId = tostring(v:GetAttribute("FishId")) break end
			end
			setStatus("แก้เชือกปลาใหญ่ข้างเรือ...")
			SellGap()
			local res = Invoke("BoatCrate", "Untie", fishId)
			task.wait(1.2)
			local c = Char()
			if not (c and c:FindFirstChild("HeldFish")) then
				setStatus("แก้เชือกไม่ได้: " .. tostring(type(res) == "table" and res.key or "?"))
				break
			end
			toLand()
			if not sellAllAtMarket() then break end
			task.wait(1.5)
		end
		return tiedCount() <= 0
	end

	-- กลับถึงท่าแล้ว: เทกระชัง (ถ้าเปิด) → ยกลัง → ขายที่แพปลา
	local function unload()
		if seated() then standUp() end
		if Hub.Toggles.CageMode and select(2, BucketFull()) > 0 and not carryingCrate() then
			toLand()
			PourToCage()
		end
		local fish = crateInfo()
		if fish > 0 and not carryingCrate() then
			if not liftCrate() then return stop("ยกลังปลาไม่ได้ — ยกเองแล้วเปิดใหม่") end
		end
		toLand()
		local c = Char()
		local hasLoad = carryingCrate() or select(2, BucketFull()) > 0 or (c ~= nil and c:FindFirstChild("HeldFish") ~= nil)
		if hasLoad then
			if not sellAllAtMarket() then
				if active() then stop("ขายปลาไม่สำเร็จ — เช็คที่แพปลา") end
				return
			end
			task.wait(2)
			if carryingCrate() then return stop("ยังแบกลังอยู่ (มีปลาที่ขายไม่ได้) — จัดการเองก่อน") end
		end
		if not sellTied() then
			if active() then stop("ปลาผูกข้างเรือยังขายไม่ได้ — จัดการเองแล้วเปิดใหม่") end
			return
		end
		returning = false
	end

	-- ---------- น้ำมัน ----------
	local function fuelState()
		local m = Sail.boat()
		return m and tonumber(m:GetAttribute("Fuel")), m and tonumber(m:GetAttribute("FuelCapacity"))
	end

	local function departFuel(info)
		local _, cap = fuelState()
		local need = info.fuel
		if Hub.Toggles.AutoRefuel then need = math.max(need, Hub.Settings.RefuelAt or 8) end
		return cap and math.min(need, cap - 0.5) or need
	end

	-- ขับไปจอดหน้าปั๊ม → หยิบสายที่ปั๊ม → กลับขึ้นดาดฟ้า → กด Refuel ที่ฝาถัง → รอจนเต็ม
	local function refuel()
		local m, seat = Sail.boat()
		if not (m and seat) then return stop("ไม่พบเรือของคุณ") end
		local pump, bestD
		for _, p in ipairs(PUMPS) do
			local d = flat(seat.Position - p.water).Magnitude
			if not bestD or d < bestD then pump, bestD = p, d end
		end
		if bestD > 12 then
			if not board() then return end
			setStatus("น้ำมันใกล้หมด — ขับไปเติมที่ปั๊ม...")
			local route = {}
			local _, helm = Sail.boat()
			if helm and helm.Position.X < 40 then
				local x = math.min(helm.Position.X, -60)
				if atDock() then x = channelX() route[#route + 1] = Vector3.new(x, 0, helm.Position.Z) end
				route[#route + 1] = Vector3.new(x, 0, -80)
				route[#route + 1] = Vector3.new(0, 0, -80)
			end
			local ok, why = dockAt(route, pump.post, Vector3.new(1, 0, 0), pump.stage)
			if not ok then
				if active() then stop("ไปปั๊มน้ำมันไม่สำเร็จ: " .. tostring(why)) end
				return
			end
		end
		if seated() then standUp() end
		local _, hum, hrp = Char()
		if not hum then return end
		pcall(hum.UnequipTools, hum)
		if onBoat() then Hop(pump.pier, function(r) return not onBoat() and flat(r.Position - pump.pier).Magnitude < 5 end) end
		if not active() then return end
		setStatus("หยิบสายน้ำมัน...")
		pcall(function() LocalPlayer:RequestStreamAroundAsync(pump.hose, 3) end)
		WalkNear(pump.hose, 4.5, active)
		_, _, hrp = Char()
		if not hrp then return end
		local hosePrompt, hoseD
		for _, h in ipairs(CollectionService:GetTagged("FuelPump")) do
			local p = h:FindFirstChild("HosePrompt", true)
			local at = p and p.Parent
			local pos = at and (at:IsA("Attachment") and at.WorldPosition or (at:IsA("BasePart") and at.Position))
			if pos and p.Enabled then
				local d = (pos - hrp.Position).Magnitude
				if d <= 8.5 and (not hoseD or d < hoseD) then hosePrompt, hoseD = p, d end
			end
		end
		if not hosePrompt then return stop("หยิบสายน้ำมันไม่ได้ — เติมเองแล้วเปิดใหม่") end
		firePrompt(hosePrompt)
		task.wait(1.2)
		local prompt = m:FindFirstChild("RefuelPrompt", true)
		local cap = prompt and prompt.Parent
		if not (cap and cap:IsA("Attachment")) then return stop("ไม่พบฝาถังน้ำมันบนเรือ") end
		Hop(cap.WorldPosition, function(r) return onBoat() and (r.Position - cap.WorldPosition).Magnitude < 6 end)
		MoveTowards(cap.WorldPosition, function(r) return (r.Position - cap.WorldPosition).Magnitude < 5 end, false, 2)
		local t0 = os.clock()
		while not prompt.Enabled and os.clock() - t0 < 4 do task.wait(0.2) end
		if not prompt.Enabled then return stop("กดเติมน้ำมันไม่ได้ — เติมเองแล้วเปิดใหม่") end
		local start = fuelState() or 0
		setStatus("กำลังเติมน้ำมัน...")
		firePrompt(prompt)
		local last, lastChange = start, os.clock()
		t0 = os.clock()
		while active() and os.clock() - t0 < 90 do
			task.wait(0.5)
			local fuel, tank = fuelState()
			if not fuel then break end
			if tank and fuel >= tank - 0.05 then break end
			if fuel > last + 0.01 then last, lastChange = fuel, os.clock() end
			if os.clock() - lastChange > 7 then break end
		end
		local fuel = fuelState() or 0
		if fuel <= start + 0.1 then return stop("เติมน้ำมันไม่เข้า (เงินไม่พอ?) — เช็คที่ปั๊ม") end
		setStatus(string.format("เติมน้ำมันแล้ว %.1f ลิตร", fuel))
		task.wait(1)
	end

	-- ---------- ลูปหลัก ----------
	local function goOut(id, info)
		local _, seat = Sail.boat()
		if seat and atDock() then Hub.Berth = flat(seat.Position) end
		if not board() then return end
		setStatus("ขับเรือไป" .. info.name .. "...")
		local route = {}
		local _, helm = Sail.boat()
		if helm and atDock() then route[#route + 1] = Vector3.new(channelX(), 0, helm.Position.Z) end
		route[#route + 1] = Vector3.new(channelX(), 0, -90)
		for _, p in ipairs(info.via) do route[#route + 1] = p end
		local arrived = nil
		if id ~= "OpenSea" then
			arrived = function() return LocalPlayer:GetAttribute("SeaZone") == id end
		end
		local ok, why = drive(route, info.goal, info.radius, arrived)
		if ok then standUp() elseif active() then stop("ไปเกาะไม่สำเร็จ: " .. tostring(why)) end
	end

	local function goHome(info)
		if not board() then return end
		setStatus("ขับเรือกลับแพ...")
		local dock = dockPoint()
		if dock then pcall(function() LocalPlayer:RequestStreamAroundAsync(dock, 5) end) end
		local route = {}
		for i = #info.via, 1, -1 do route[#route + 1] = info.via[i] end
		local post, out = raftPost()
		if not post then return stop("หาหลักผูกเรือหน้าแพไม่เจอ") end
		route[#route + 1] = Vector3.new(channelX(), 0, -90)
		route[#route + 1] = Vector3.new(channelX(), 0, post.Z)
		local ok, why = dockAt(route, post, out)
		if not ok then
			if active() then stop("กลับแพไม่สำเร็จ: " .. tostring(why)) end
			return
		end
		local _, seat = Sail.boat()
		if seat then Hub.Berth = flat(seat.Position) end
		if seated() then standUp() end
	end

	function Island.once()
		local id = Hub.Settings.Island
		local info = ISLANDS[id]
		if not info then return stop("ยังไม่ได้เลือกเกาะ") end
		if BeingArrested() then Sail.release() return sleep(1) end
		local c = Char()
		if not c then return sleep(1) end
		local m, seat = Sail.boat()
		if not (m and seat) then return stop("ไม่พบเรือของคุณ (เรียกเรือก่อน)") end
		local zone = LocalPlayer:GetAttribute("SeaZone")
		local held = c:FindFirstChild("HeldFish")
		local fuel = fuelState()
		local full = BucketFull()
		local crate, crateCap = crateInfo()

		if Hub.ForceReturn then returning, Hub.ForceReturn = true, false end
		if carryingCrate() then
			if not atDock() then return stop("แบกลังอยู่กลางทะเล — วางลังลงเรือก่อนแล้วเปิดใหม่") end
			returning = true
		end
		-- ถังเต็ม → คัดตัวถูกทิ้งก่อน ค่อยเทลงลัง/กลับ
		if full and not held and not returning and zone == id and onBoat() and not seated() and Cull.bucket() > 0 then return end
		-- ถังเต็มและลังเต็มครบทั้งสอง → กลับ
		if full and crate >= crateCap then returning = true end

		if returning then
			if atDock() and (moored() or not seated()) then return unload() end
			return goHome(info)
		end

		if zone ~= id then
			local _, cap = fuelState()
			if fuel and fuel < departFuel(info) then
				if Hub.Toggles.AutoRefuel and cap then return refuel() end
				return stop(string.format("น้ำมันเหลือ %.1f ลิตร (ต้องมี %d) — เติมก่อน", fuel, info.fuel))
			end
			return goOut(id, info)
		end

		-- อยู่ที่เกาะแล้ว: เหลือน้ำมันแค่พอกลับ → กลับก่อน
		if fuel and fuel < info.fuel * 0.55 then
			setStatus("น้ำมันใกล้หมด — กลับก่อน")
			returning = true
			return
		end
		if seated() then return standUp() end
		if not onBoat() then return stop("ไม่ได้อยู่บนเรือแล้ว — หยุดโหมดเกาะ") end

		if held then
			-- ตัวใหญ่/ถังเต็มจะค้างในมือ → ปล่อยได้เลยถ้าราคาถูก
			if (held:GetAttribute("BucketOk") ~= true or full) and Cull.held() then return end
			if held:GetAttribute("BucketOk") == true and not full then
				StoreHeldFish()
				return sleep(0.3, 0.6)
			end
			-- ปลาใหญ่ลงถังไม่ได้ / ถังเต็ม → ใส่ลังบนเรือ (ตัวใหญ่ผูกข้างเรือ)
			setStatus("เก็บปลาขึ้นลังบนเรือ...")
			SellGap()
			local res = Invoke("BoatCrate", "Put")
			task.wait(1)
			if not (type(res) == "table" and res.ok) then returning = true end
			return
		end
		if full then
			if not pourToCrate() then
				Hub.PourFails = (Hub.PourFails or 0) + 1
				if Hub.PourFails >= 3 then Hub.PourFails, returning = 0, true end
				return sleep(1, 1.5)
			end
			Hub.PourFails = 0
			return
		end
		return FishOnce()
	end

	function Island.reset() returning, Hub.PourFails = false, 0 end
	function Island.release() if Sail then Sail.release() end end
	function Island.name()
		local i = ISLANDS[Hub.Settings.Island]
		return i and i.name or "-"
	end
end

task.spawn(function()
	while Hub.Running do
		if Cull.request then Cull.now() end -- ทำคั่นระหว่างรอบ ไม่ชนกับออโต้ตกปลา
		local job = (Hub.Toggles.AutoDurian and DurianOnce) or (Hub.Toggles.AutoTap and TapOnce) or (Hub.Toggles.AutoIsland and Island.once) or (Hub.Toggles.AutoFish and FishOnce)
		if job then
			local ok, err = pcall(job)
			if not ok then setStatus("Error: " .. tostring(err):sub(1, 60)) StopWalk() task.wait(2) end
		else
			task.wait(0.3)
		end
	end
end)

-- ==============================================================
-- 🎁 AUTO CLAIM / RAFT UPGRADE / REBIRTH / CAGE FEED
-- ==============================================================
local lastMiscCall = 0
local function MiscInvoke(name, ...)
	local w = 1.25 - (os.clock() - lastMiscCall)
	if w > 0 then task.wait(w) end
	lastMiscCall = os.clock()
	return Invoke(name, ...)
end

local claimOff = {}
local function AutoClaimTick()
	-- รางวัลรายวัน: login + เวลาเล่น
	if not claimOff.daily then
		local d = MiscInvoke("DailyAction", "Get")
		local data = type(d) == "table" and d.data
		if type(d) == "table" and d.key == "LIVE_OFF" then claimOff.daily = true end
		if type(data) == "table" then
			if type(data.login) == "table" and data.login.claimedToday == false and (tonumber(data.login.price) or 0) == 0 then
				local r = MiscInvoke("DailyAction", "Claim")
				if type(r) == "table" and r.ok then setStatus("รับรางวัลรายวันแล้ว") end
			end
			if type(data.play) == "table" and data.play.ready == true then
				local r = MiscInvoke("DailyAction", "ClaimPlay")
				if type(r) == "table" and r.ok then setStatus("รับรางวัลเวลาเล่นแล้ว") end
			end
		end
	end
	-- เควส
	if not claimOff.quest then
		local q = MiscInvoke("QuestAction", "Get")
		local data = type(q) == "table" and q.data
		if type(data) == "table" then
			local function claim(id)
				local r = MiscInvoke("QuestAction", "Claim", id)
				if type(r) == "table" and r.key == "LIVE_OFF" then claimOff.quest = true end
				if type(r) == "table" and r.ok then setStatus("รับรางวัลเควส: " .. tostring(id)) end
				return claimOff.quest
			end
			for _, it in ipairs(type(data.list) == "table" and data.list or {}) do
				if type(it) == "table" and it.done and not it.claimed then
					if claim(it.id) then break end
				end
			end
			if not claimOff.quest and type(data.bonus) == "table" and data.bonus.ready and not data.bonus.claimed then claim("bonus") end
			if not claimOff.quest and type(data.week) == "table" and data.week.done and not data.week.claimed then claim("week") end
		end
	end
end

local function AutoUpgradeTick()
	if LocalPlayer:GetAttribute("RaftUpgradeReady") ~= true then return end
	local st = Invoke("GetState")
	local data = type(st) == "table" and st.data
	if type(data) ~= "table" then return end
	local cost, money = tonumber(data.nextCost), tonumber(data.money) or 0
	if cost and money - cost >= (Hub.Settings.UpgradeReserve or 0) then
		local r = MiscInvoke("UpgradeRaft")
		if type(r) == "table" and r.ok then setStatus("อัปเกรดแพแล้ว (Lv." .. tostring(LocalPlayer:GetAttribute("RaftLevel")) .. ")") end
	end
end

local function AutoRebirthTick()
	local s = MiscInvoke("Rebirth", "State")
	local data = type(s) == "table" and s.data
	if type(data) == "table" and data.ready == true and data.enabled ~= false then
		local r = MiscInvoke("Rebirth", "Do", data.n)
		if type(r) == "table" and r.ok then setStatus("จุติ (Rebirth) สำเร็จ") end
	end
end

local function AutoFeedTick()
	if (tonumber(LocalPlayer:GetAttribute("FeedScoops")) or 0) <= 0 then return end
	local st = Invoke("GetState")
	local cages = type(st) == "table" and type(st.data) == "table" and st.data.cages
	if type(cages) ~= "table" then return end
	for i, cg in ipairs(cages) do
		if type(cg) == "table" and (tonumber(cg.used) or 0) > 0 then
			local r = MiscInvoke("FeedCage", LocalPlayer:GetAttribute("PlotIndex"), i)
			if type(r) == "table" and r.ok then setStatus("ให้อาหารกระชัง #" .. i) end
		end
	end
end

task.spawn(function()
	local nextClaim, nextUp, nextReb, nextFeed = 0, 0, 0, 0
	while Hub.Running do
		local now = os.clock()
		if Hub.Toggles.AutoClaim and now >= nextClaim then nextClaim = now + 60 pcall(AutoClaimTick) end
		if Hub.Toggles.AutoUpgradeRaft and now >= nextUp then nextUp = now + 20 pcall(AutoUpgradeTick) end
		if Hub.Toggles.AutoRebirth and now >= nextReb then nextReb = now + 120 pcall(AutoRebirthTick) end
		if Hub.Toggles.AutoFeed and now >= nextFeed then nextFeed = now + 90 pcall(AutoFeedTick) end
		task.wait(1)
	end
end)

-- ==============================================================
-- 👁️ ESP (Highlight + Billboard ใน gethui() — ไม่แตะ PlayerGui)
-- ==============================================================
local espRoot = Instance.new("Folder")
espRoot.Name = HttpService:GenerateGUID(false):sub(1, 10)
pcall(function()
	espRoot.Parent = (typeof(gethui) == "function" and gethui()) or (typeof(cloneref) == "function" and cloneref(game:GetService("CoreGui"))) or game:GetService("CoreGui")
end)
local espItems = {} -- [Instance] = {hl, bb, lbl}

local function espPart(obj)
	if obj:IsA("BasePart") then return obj end
	if obj:IsA("Model") then return obj.PrimaryPart or obj:FindFirstChild("HumanoidRootPart") or obj:FindFirstChildWhichIsA("BasePart", true) end
	return nil
end

local function espMake(obj, color)
	local part = espPart(obj)
	if not part then return nil end
	local hl = nil
	if not IS_TOUCH then -- Highlight กินเครื่องมาก มือถือใช้แค่ป้ายชื่อ
		hl = Instance.new("Highlight")
		hl.Adornee = obj
		hl.FillColor = color
		hl.FillTransparency = 0.7
		hl.OutlineColor = color
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.Parent = espRoot
	end
	local bb = Instance.new("BillboardGui")
	bb.Adornee = part
	bb.AlwaysOnTop = true
	bb.Size = UDim2.fromOffset(180, 34)
	bb.StudsOffset = Vector3.new(0, 3.2, 0)
	bb.MaxDistance = 2000
	bb.Parent = espRoot
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 13
	lbl.TextStrokeTransparency = 0.4
	lbl.TextColor3 = color
	lbl.Parent = bb
	return { hl = hl, bb = bb, lbl = lbl, part = part }
end

local function espClear(obj)
	local e = espItems[obj]
	if e then pcall(function() if e.hl then e.hl:Destroy() end e.bb:Destroy() end) espItems[obj] = nil end
end

local function espTargets()
	local list = {}
	local function add(obj, color, text) list[#list + 1] = { obj = obj, color = color, text = text } end
	if Hub.Toggles.EspPolice then
		for _, fname in ipairs({ "PoliceNPCs", "MarinePoliceNPCs" }) do
			local f = Workspace:FindFirstChild(fname)
			if f then for _, m in ipairs(f:GetChildren()) do add(m, Color3.fromRGB(70, 140, 255), "👮 ตำรวจ NPC") end end
		end
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= LocalPlayer and p.Character and p:GetAttribute("PoliceOnDuty") == true then
				add(p.Character, Color3.fromRGB(40, 110, 255), "👮 " .. p.DisplayName)
			end
		end
	end
	if Hub.Toggles.EspPlayers then
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= LocalPlayer and p.Character and p:GetAttribute("PoliceOnDuty") ~= true then
				local stars = tonumber(p:GetAttribute("WantedStars")) or 0
				add(p.Character, stars > 0 and Color3.fromRGB(255, 80, 80) or Color3.fromRGB(255, 255, 255), p.DisplayName .. (stars > 0 and (" ★" .. stars) or ""))
			end
		end
	end
	if Hub.Toggles.EspFruit then
		local f = Workspace:FindFirstChild("OrchardDropped")
		if f then
			for _, m in ipairs(f:GetChildren()) do
				local mut = m:GetAttribute("Mutation")
				add(m, (mut and mut ~= "Normal") and Color3.fromRGB(255, 215, 0) or Color3.fromRGB(120, 230, 120),
					"🍈 " .. tostring(m:GetAttribute("TreeType") or "ผลไม้") .. ((mut and mut ~= "Normal") and (" [" .. mut .. "]") or ""))
			end
		end
	end
	if Hub.Toggles.EspTraps then
		local f = Workspace:FindFirstChild("CrabTraps")
		if f then
			for _, m in ipairs(f:GetChildren()) do
				local mine = m:GetAttribute("OwnerUserId") == LocalPlayer.UserId
				add(m, mine and Color3.fromRGB(0, 255, 200) or Color3.fromRGB(255, 140, 60),
					"🦀 " .. (mine and "กับดักเรา" or "กับดัก") .. " (" .. tostring(m:GetAttribute("Items") or 0) .. ")")
			end
		end
	end
	return list
end

task.spawn(function()
	while Hub.Running do
		pcall(function()
			local _, _, hrp = Char()
			local want = {}
			local range = Hub.Settings.EspRange or 600
			for _, t in ipairs(espTargets()) do
				local part = espPart(t.obj)
				if part and part.Parent then
					local d = hrp and (part.Position - hrp.Position).Magnitude or 0
					if d <= range then
						want[t.obj] = true
						local e = espItems[t.obj]
						if not e then e = espMake(t.obj, t.color) espItems[t.obj] = e end
						if e then
							e.lbl.Text = string.format("%s\n%dm", t.text, math.floor(d))
							e.lbl.TextColor3 = t.color
							if e.hl then e.hl.FillColor = t.color end
						end
					end
				end
			end
			for obj in pairs(espItems) do
				if not want[obj] or not obj.Parent then espClear(obj) end
			end
		end)
		task.wait(IS_TOUCH and 1.25 or 0.75)
	end
	for obj in pairs(espItems) do espClear(obj) end
	pcall(function() espRoot:Destroy() end)
end)

-- Anti-AFK (Idled → VirtualUser) — ไม่แตะ _G/hook
AddConn(LocalPlayer.Idled:Connect(function()
	if Hub.Toggles.AntiAfk and VirtualUser then
		pcall(function()
			VirtualUser:CaptureController()
			VirtualUser:ClickButton2(Vector2.new())
		end)
	end
end))

-- ==============================================================
-- 🤼 มินิเกมดิ้นกุญแจมือ (CuffTug "pull"): กดตอนขีดอยู่ในช่องเขียว โดน 2 ครั้งหลุด
--     อ่านตำแหน่งขีด/ช่องเขียวจาก UI ของเกม แล้วส่งอินพุตเหมือนคนกด (ไม่ยิง remote เอง)
-- ==============================================================
local Struggle = { bar = nil, zoneAt = nil, readyAt = 0, aim = 0, lastPress = -10 }

-- ตัดสินใจกดจากค่า 0..1 บนแถบ: เจอช่องใหม่ต้องหน่วงแบบคนก่อน แล้วกดเมื่อขีดผ่านจุดเล็งในช่อง
function Struggle.decide(now, needle, centre, half)
	if not Struggle.zoneAt or math.abs(centre - Struggle.zoneAt) > 0.01 then
		Struggle.zoneAt = centre
		Struggle.readyAt = now + 0.2 + math.random() * 0.25
		Struggle.aim = (math.random() * 2 - 1) * 0.35
	end
	if now < Struggle.readyAt or now - Struggle.lastPress < 0.55 then return false end
	if math.abs(needle - (centre + Struggle.aim * half)) > half * 0.4 then return false end
	Struggle.lastPress = now
	return true
end

function Struggle.find()
	local b = Struggle.bar
	if b and b.sweep.Parent and b.zone.Parent then return b end
	Struggle.bar = nil
	local pg = LocalPlayer:FindFirstChild("PlayerGui")
	local ui = pg and pg:FindFirstChild("NS_UI")
	if not ui then return nil end
	for _, d in ipairs(ui:GetDescendants()) do
		if d.Name == "Sweep" and d.Parent and d.Parent:FindFirstChild("Zone") then
			Struggle.bar = { sweep = d, zone = d.Parent.Zone, track = d.Parent, ui = ui }
			return Struggle.bar
		end
	end
	return nil
end

function Struggle.press(bar)
	local vim = SafeGetService("VirtualInputManager")
	local function click(x, y)
		if not (vim and pcall(vim.SendMouseButtonEvent, vim, x, y, 0, true, game, 0)) then return false end
		task.delay(0.05, function() pcall(vim.SendMouseButtonEvent, vim, x, y, 0, false, game, 0) end)
		return true
	end
	local button = bar.ui:FindFirstChild("Pull", true)
	if button and button:IsA("TextButton") then -- มือถือ: ปุ่ม "ดิ้น!"
		local p = button.AbsolutePosition + button.AbsoluteSize / 2 + game:GetService("GuiService"):GetGuiInset()
		-- สำรอง: ปุ่มของเกมฟัง InputBegan และอ่านแค่ UserInputType
		if not click(p.X, p.Y) and typeof(firesignal) == "function" then
			pcall(firesignal, button.InputBegan, { UserInputType = Enum.UserInputType.Touch })
		end
		return
	end
	-- PC: Space + คลิกพื้นที่ว่างขวาจอ (เกมกันกดซ้ำเอง 0.45 วิ จึงนับครั้งเดียว)
	if vim and pcall(vim.SendKeyEvent, vim, true, Enum.KeyCode.Space, false, game) then
		task.delay(0.05, function() pcall(vim.SendKeyEvent, vim, false, Enum.KeyCode.Space, false, game) end)
	elseif typeof(keypress) == "function" then
		keypress(0x20)
		task.delay(0.05, function() keyrelease(0x20) end)
	end
	local view = Workspace.CurrentCamera.ViewportSize
	click(view.X * 0.93, view.Y * 0.45)
end

-- Heartbeat: ค่าที่เห็นตอนนี้คือค่าที่เกมใช้ตัดสินเมื่ออินพุตเข้าเฟรมถัดไป
AddConn(RunService.Heartbeat:Connect(function()
	if not (Hub.Toggles.AutoStruggle and LocalPlayer:GetAttribute("CuffTugRole") == "thief"
		and LocalPlayer:GetAttribute("CuffTugGame") == "pull" and LocalPlayer:GetAttribute("CuffTugResult") == nil) then
		Struggle.zoneAt = nil
		return
	end
	local bar = Struggle.find()
	if not bar then return end
	local width = bar.track.AbsoluteSize.X
	if width <= 0 then return end
	local left = bar.track.AbsolutePosition.X
	local needle = (bar.sweep.AbsolutePosition.X + bar.sweep.AbsoluteSize.X / 2 - left) / width
	local centre = (bar.zone.AbsolutePosition.X + bar.zone.AbsoluteSize.X / 2 - left) / width
	if Struggle.decide(os.clock(), needle, centre, bar.zone.AbsoluteSize.X / width / 2) then
		setStatus("ดิ้นกุญแจมือ...")
		pcall(Struggle.press, bar)
	end
end))

AddConn(LocalPlayer:GetAttributeChangedSignal("CuffTugRole"):Connect(function()
	if LocalPlayer:GetAttribute("CuffTugRole") then StopWalk() end
end))
AddConn(LocalPlayer:GetAttributeChangedSignal("CuffTugResult"):Connect(function()
	local result = LocalPlayer:GetAttribute("CuffTugResult")
	if result == "thief" then setStatus("ดิ้นหลุดแล้ว!") elseif result == "officer" then setStatus("ดิ้นไม่หลุด โดนจับ") end
end))

-- ==============================================================
-- 🎨 LOAD VANTIXUI6 (gethui → CoreGui, ไม่แตะ PlayerGui)
-- ==============================================================
local function UniversalHttpGet(u)
	local ok, res = pcall(function() return game:HttpGet(u) end)
	if ok and type(res) == "string" and #res > 5000 then return res end
	local req = (typeof(request) == "function" and request) or (typeof(http_request) == "function" and http_request) or (syn and syn.request)
	if req then
		local okR, resp = pcall(req, { Url = u, Method = "GET" })
		if okR and type(resp) == "table" and type(resp.Body) == "string" then return resp.Body end
	end
	return nil
end

-- ==============================================================
-- 🧭 วาร์ป: ตัวเปล่า (บินลอยฟ้า) / ยานพาหนะ (ย้ายทั้งคัน)
--    ค่าอิงผลเทสจริง 2026-12-01: ตัวเปล่าบินสูง 60 ที่ 45 studs/วิ ผ่าน 700 studs
--    มอไซค์วาร์ปครั้งเดียวผ่านถึง 495, โดนดึงที่ 526 → แบ่งช่วงละ ≤ 400
--    ยังไม่ได้เทส: วาร์ปมอไซค์ต่อหลายช่วง, วาร์ปเรือ
-- ==============================================================
local Warp = { Busy = false, Cancel = false }
do
	local ALT, FLY_SPEED, HOP, HOP_REST = 60, 45, 400, 10

	-- land = จุดยืนบนบก, water = จุดจอดเรือ
	Warp.POINTS = {
		{ group = "หมู่บ้าน & ท่าเรือ", list = {
			{ name = "แพของฉัน", home = true },
			{ name = "ตลาดปลา (หมู่บ้าน)", land = Vector3.new(-24, 6, -30) },
			{ name = "ตลาดปลา (ท่าเรือ 2)", land = Vector3.new(394, 6, -25) },
			{ name = "ท่าเรือ 2", land = Vector3.new(433, 6, -8), water = Vector3.new(463, 0, -20) },
			{ name = "ปั๊มน้ำมันท่าเรือ", land = Vector3.new(443, 6, -22) },
		} },
		{ group = "ร้านค้า & บริการ", list = {
			{ name = "ย่านร้านค้า", land = Vector3.new(83, 10, 612) },
			{ name = "ร้านเหยื่อ", land = Vector3.new(-45, 10, 540) },
			{ name = "ปั๊มน้ำมันรถ", land = Vector3.new(-179, 10, 606) },
			{ name = "อู่มอเตอร์ไซค์", land = Vector3.new(-333, 10, 488) },
			{ name = "ร้านเรือ", land = Vector3.new(-307, 6, 412) },
			{ name = "สถานีตำรวจ", land = Vector3.new(300, 10, 532) },
		} },
		{ group = "สวน & งาน", list = {
			{ name = "สวนยาง (โต๊ะรับงาน)", land = Vector3.new(352, 10, 642) },
			{ name = "สวนทุเรียน", land = Vector3.new(280, 10, 1000) },
			{ name = "สวนปาล์ม", land = Vector3.new(-25, 10, 836) },
			{ name = "สวนมะพร้าว", land = Vector3.new(-169, 10, 691) },
		} },
		{ group = "เกาะ & ทะเล (ข้ามน้ำ เสี่ยงกว่าบนฝั่ง)", list = {
			{ name = "เกาะตาปูน", land = Vector3.new(1475, 19, 1055), water = Vector3.new(1455, 0, 1062), sea = true },
			{ name = "เกาะรับซื้อผลไม้", land = Vector3.new(-670, 12, 1272), sea = true },
			{ name = "เกาะหิน (จอดเรือ)", water = Vector3.new(223, 0, -650), sea = true },
			{ name = "ทะเลเปิด", water = Vector3.new(260, 0, -420), sea = true },
		} },
	}

	local function say(text)
		setStatus(text)
		if Warp.notify then pcall(Warp.notify, text) end
	end

	local function flatDist(a, b) return (flat(a) - flat(b)).Magnitude end

	local function rayParams()
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { LocalPlayer.Character, Workspace:FindFirstChild("Vehicles") }
		params.RespectCanCollide = true
		return params
	end

	local function stream(pos)
		pcall(function() LocalPlayer:RequestStreamAroundAsync(pos, 5) end)
	end

	-- พื้นแข็งใต้จุด (ยิงจากเหนือหัวนิดเดียว จะได้ไม่ไปยืนบนหลังคา)
	local function floorAt(x, y, z, params)
		local hit = Workspace:Raycast(Vector3.new(x, y + 6, z), Vector3.new(0, -30, 0), params)
		if hit and hit.Material ~= Enum.Material.Water and hit.Position.Y > 0.8 then return hit.Position.Y end
		return nil
	end

	local function landing(p, maxRadius)
		local params = rayParams()
		for radius = 0, maxRadius, 5 do
			for deg = 0, 330, radius == 0 and 360 or 30 do
				local x = p.X + math.cos(math.rad(deg)) * radius
				local z = p.Z + math.sin(math.rad(deg)) * radius
				local y = floorAt(x, p.Y, z, params)
				if y then
					local level = true
					for _, o in ipairs({ { 3, 0 }, { -3, 0 }, { 0, 3 }, { 0, -3 } }) do
						local side = floorAt(x + o[1], p.Y, z + o[2], params)
						if not side or math.abs(side - y) > 0.8 then level = false break end
					end
					if level then return Vector3.new(x, y, z) end
				end
			end
		end
		return nil
	end

	local function alive()
		return Hub.Running and not Warp.Cancel and not BeingArrested()
	end

	-- ---------- ตัวเปล่า ----------
	local function flyTo(dest)
		local _, hum, hrp = Char()
		if not hum then return false, "ไม่พบตัวละคร" end
		if hum.SeatPart then return false, "ลุกจากที่นั่งก่อน (หรือเปลี่ยนเป็นวาร์ปยานพาหนะ)" end
		local start, cur, pulls, why = hrp.Position, hrp.Position, 0, nil

		local function hold(pos)
			hrp.CFrame = CFrame.new(pos) * hrp.CFrame.Rotation
			hrp.AssemblyLinearVelocity = Vector3.zero
		end

		local function glide(target, speed)
			while (target - cur).Magnitude > 0.5 do
				local dt = RunService.Heartbeat:Wait()
				if not alive() then why = "หยุดแล้ว" return false end
				if not hrp.Parent or hum.Health <= 0 or hum.SeatPart then why = "ตัวละครเปลี่ยนสถานะ" return false end
				if (hrp.Position - cur).Magnitude > 8 then
					pulls += 1
					if pulls > 4 then why = "โดนเซิร์ฟเวอร์ดึงกลับหลายครั้ง" return false end
					cur = hrp.Position
					local t = os.clock()
					while os.clock() - t < 3.5 and hrp.Parent do hold(cur) RunService.Heartbeat:Wait() end
					speed *= 0.75
				end
				local d = target - cur
				cur += d.Unit * math.min(d.Magnitude, speed * math.min(dt, 0.05))
				hold(cur)
			end
			return true
		end

		local ok = glide(Vector3.new(start.X, ALT, start.Z), 30) and glide(Vector3.new(dest.X, ALT, dest.Z), FLY_SPEED)
		-- ลงพื้นเสมอ: ปลายทาง → จุดที่อยู่ตอนนี้ → กลับจุดเริ่ม (ไม่ปล่อยตกน้ำ)
		local reason = why
		why, pulls = nil, 0
		local cancel = Warp.Cancel
		Warp.Cancel = false
		stream(ok and dest or cur)
		local spot = ok and landing(dest, 60) or landing(Vector3.new(cur.X, 12, cur.Z), 40)
		if not spot then
			glide(Vector3.new(start.X, ALT, start.Z), FLY_SPEED)
			spot = landing(start, 20) or start - Vector3.new(0, 3, 0)
			ok, reason = false, "ไม่พบพื้นยืน จึงบินกลับจุดเดิม"
		end
		if glide(Vector3.new(spot.X, ALT, spot.Z), 30) then glide(spot + Vector3.new(0, 3.2, 0), 30) end
		Warp.Cancel = cancel
		if ok then return true end
		return false, reason or why or "ไปไม่สำเร็จ"
	end

	-- ---------- ยานพาหนะ ----------
	local function myRide()
		local _, hum = Char()
		local seat = hum and hum.SeatPart
		local folder = Workspace:FindFirstChild("Vehicles")
		if not (seat and folder and seat:IsDescendantOf(folder)) then return nil, "ขึ้นรถหรือเรือก่อน" end
		if not seat:IsA("VehicleSeat") then return nil, "ต้องนั่งที่คนขับ (ที่นั่งผู้โดยสารวาร์ปไม่ได้)" end
		local model = seat
		while model.Parent ~= folder do model = model.Parent end
		return { model = model, seat = seat, hum = hum, boat = model.Name:sub(1, 5) == "Boat_" }
	end

	local function openWater(pos, ride)
		local overlap = OverlapParams.new()
		overlap.FilterType = Enum.RaycastFilterType.Exclude
		overlap.FilterDescendantsInstances = { ride.model, LocalPlayer.Character }
		for _, part in ipairs(Workspace:GetPartBoundsInBox(CFrame.new(pos.X, 2.5, pos.Z), Vector3.new(22, 5, 22), overlap)) do
			if part.CanCollide then return false end
		end
		return true
	end

	local function spotFor(ride, p, radius)
		stream(p)
		local from = ride.model:GetPivot().Position
		if ride.boat then
			for r = 0, radius, 12 do
				for deg = 0, 330, r == 0 and 360 or 30 do
					local q = Vector3.new(p.X + math.cos(math.rad(deg)) * r, from.Y, p.Z + math.sin(math.rad(deg)) * r)
					if openWater(q, ride) then return q end
				end
			end
			return nil
		end
		local ground = landing(Vector3.new(p.X, 10, p.Z), radius)
		return ground and ground + Vector3.new(0, 0.35, 0) or nil
	end

	-- จุดพักช่วงถัดไป: ใกล้ปลายทางขึ้นอย่างน้อย 100 studs และมีที่จอด
	local function nextHop(ride, goal)
		local from = ride.model:GetPivot().Position
		local left = flatDist(from, goal)
		if left <= HOP then return spotFor(ride, goal, 40), true end
		local dir = (flat(goal) - flat(from)).Unit
		for _, len in ipairs({ 380, 320, 260, 200 }) do
			for _, deg in ipairs({ 0, 20, -20, 40, -40, 65, -65 }) do
				if not alive() then return nil end
				local q = from + CFrame.Angles(0, math.rad(deg), 0):VectorToWorldSpace(dir) * len
				if left - flatDist(q, goal) >= 100 then
					local spot = spotFor(ride, q, 10)
					if spot then return spot, false end
				end
			end
		end
		return nil
	end

	local function rideTo(goal)
		local ride, problem = myRide()
		if not ride then return false, problem end
		for _ = 1, 8 do
			local spot, last = nextHop(ride, goal)
			if not alive() then return false, "หยุดแล้ว" end
			if not spot then return false, ride.boat and "ไม่พบผิวน้ำว่างสำหรับจอด" or "ไม่พบพื้นจอดรถ (มอไซค์ข้ามน้ำไกลไม่ได้)" end
			if ride.hum.SeatPart ~= ride.seat then return false, "ลุกจากที่นั่งแล้ว" end
			local before = ride.model:GetPivot()
			ride.model:PivotTo(CFrame.new(spot) * before.Rotation)
			for _, part in ipairs(ride.model:GetDescendants()) do
				if part:IsA("BasePart") then
					part.AssemblyLinearVelocity = Vector3.zero
					part.AssemblyAngularVelocity = Vector3.zero
				end
			end
			local t = os.clock()
			while os.clock() - t < 3 do
				task.wait(0.1)
				local now = ride.model:GetPivot().Position
				if not ride.boat and now.Y < 1 then ride.model:PivotTo(before) return false, "พื้นปลายทางยังไม่โหลด จึงย้อนกลับ" end
				if flatDist(now, spot) > 25 then return false, "โดนเซิร์ฟเวอร์ดึงกลับ" end
			end
			if last then return true end
			say("วาร์ปต่อช่วง... เหลือ " .. math.floor(flatDist(ride.model:GetPivot().Position, goal)) .. " studs")
			local rest = os.clock()
			while os.clock() - rest < HOP_REST - 3 do
				if not alive() then return false, "หยุดแล้ว" end
				task.wait(0.2)
			end
		end
		return false, "เกินจำนวนช่วงที่กำหนด"
	end

	function Warp.go(point)
		if Warp.Busy then say("กำลังวาร์ปอยู่ กด \"หยุดวาร์ป\" ก่อน") return end
		if Hub.Toggles.AutoFish or Hub.Toggles.AutoDurian or Hub.Toggles.AutoIsland or Hub.Toggles.AutoTap then
			say("ปิดระบบออโต้ก่อนวาร์ป") return
		end
		local byVehicle = Hub.Settings.WarpMode == "vehicle"
		local goal
		if point.home then
			local hole = MyHole()
			goal = hole and Vector3.new(hole.X, 6, hole.Z)
		elseif byVehicle then
			local ride, problem = myRide()
			if not ride then say(problem) return end
			if ride.boat then goal = point.water elseif not point.sea then goal = point.land end
		else
			goal = point.land
		end
		if not goal then
			say(byVehicle and "จุดนี้ใช้ยานพาหนะคันนี้ไปไม่ได้" or "จุดนี้ไปแบบตัวเปล่าไม่ได้ (เป็นจุดกลางน้ำ)")
			return
		end
		Warp.Busy, Warp.Cancel = true, false
		task.spawn(function()
			say("กำลังไป " .. point.name .. "...")
			local ran, ok, why = pcall(byVehicle and rideTo or flyTo, goal)
			Warp.Busy = false
			if not ran then say("วาร์ปผิดพลาด: " .. tostring(ok))
			elseif ok then say("ถึง " .. point.name .. " แล้ว")
			else say("ไป " .. point.name .. " ไม่สำเร็จ: " .. tostring(why)) end
		end)
	end

	function Warp.stop()
		if Warp.Busy then Warp.Cancel = true end
	end

	function Warp.modeName()
		return Hub.Settings.WarpMode == "vehicle" and "ยานพาหนะ (นั่งที่คนขับ)" or "ตัวเปล่า (บินลอยฟ้า)"
	end
end



-- ==============================================================
-- UI: tabs built on the NEXORA Hub API (replaces the old Flexozy window)
-- ==============================================================
local function Notify(title, text, warnStyle)
	local msg = tostring(title) .. ": " .. tostring(text)
	pcall(function()
		if warnStyle then UI:Warn(msg) else UI:Notify(msg) end
	end)
end

-- keeps the old tab calls (AddToggle / AddSlider / AddButton / AddTextBox / AddLabel / AddSeparator).
-- A label right after a separator starts a new section; the first label of a tab sits inside a default section.
local function KTab(title, sectionTitle)
	local page = UI:AddTab(title)
	local tab = {}
	local sec = nil
	local fresh = false
	local function ensure()
		if not sec then sec = page:Section(sectionTitle or title, true) end
		return sec
	end
	function tab:AddSeparator() fresh = true end
	function tab:AddLabel(text)
		if fresh then
			fresh = false
			sec = page:Section(tostring(text), true)
			return { Set = function() end }
		end
		local lbl = ensure():Label(tostring(text))
		return { Set = function(_, t) lbl.Text = tostring(t) end }
	end
	function tab:AddToggle(o)
		fresh = false
		return ensure():Toggle({ Name = o.Title or "Toggle", Description = o.Subtitle or o.Desc, Default = o.Default == true, NoSave = true, Callback = o.Callback })
	end
	function tab:AddSlider(o)
		fresh = false
		return ensure():Slider({ Name = o.Title or "Slider", Min = o.Min or 0, Max = o.Max or 100, Step = o.Step or 1, Default = o.Default, Callback = o.Callback })
	end
	function tab:AddButton(o)
		fresh = false
		return ensure():Button({ Name = o.Title or o.ButtonText or "Button", Description = o.Subtitle or o.Desc, Callback = o.Callback })
	end
	function tab:AddTextBox(o)
		fresh = false
		return ensure():Input({ Name = o.Title or "Input", Description = o.Subtitle, Placeholder = o.Placeholder, Default = o.Default, Callback = o.Callback })
	end
	return tab
end

-- 🏠 Home: income dashboard, placed at the top of the hub's Home page
do
	local ROD_NAMES = { "คันขวด", "คันไม้ไผ่", "คันรอก", "คันรอกแดง", "คันรอกทอง" }
	local BOAT_NAMES = { "เรือพีท", "เรือหัวโทง", "เรืออวนลาก" }

	local function comma(n)
		local s = tostring(math.floor(math.abs(tonumber(n) or 0)))
		local k
		repeat s, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2") until k == 0
		return ((tonumber(n) or 0) < 0 and "-" or "") .. s
	end

	-- income = money gained while an auto feature is running (expenses are not subtracted)
	local farm = { earned = 0, seconds = 0, last = tonumber(LocalPlayer:GetAttribute("Money")) }
	local function farming()
		local t = Hub.Toggles
		return t.AutoFish or t.AutoIsland or t.AutoTap or t.AutoDurian
	end
	AddConn(LocalPlayer:GetAttributeChangedSignal("Money"):Connect(function()
		local now = tonumber(LocalPlayer:GetAttribute("Money"))
		if now and farm.last and now > farm.last and farming() then farm.earned += now - farm.last end
		farm.last = now or farm.last
	end))

	local view
	local home = UI.HomePage
	if home then
		local dash = home:Section("คนใต้เนทีฟ • ภาพรวมรายได้", true, 1)
		dash:SetOrder(0) -- top of the first column
		view = {
			money = dash:Label("เงินของเรา: -"),
			status = dash:Label("สถานะฟาร์ม: ไม่ได้ใช้งาน"),
			fish = dash:Label(""),
			earn = dash:Label(""),
			boat = dash:Label(""),
			gear = dash:Label(""),
			store = dash:Label(""),
		}
	end

	local function refresh()
		local s = Hub.Stats
		local perMin = farm.seconds >= 30 and farm.earned / farm.seconds * 60 or 0
		view.money.Text = string.format("เงินของเรา: ฿%s  (฿%s ต่อนาที)", comma(LocalPlayer:GetAttribute("Money")), comma(perMin))
		view.status.Text = farming() and ("สถานะฟาร์ม: ● " .. tostring(Hub.Status)) or "สถานะฟาร์ม: ไม่ได้ใช้งาน"
		view.fish.Text = string.format("หลุด %d • ปลา/ชม. %d/%d", s.Lost, #Hub.CatchTimes, Hub.Settings.MaxPerHour)

		local rounds = s.Caught + (s.Tapped or 0) + (s.Durian or 0)
		local mins = math.floor(farm.seconds / 60)
		local timeText = mins >= 60 and string.format("%d ชม. %d นาที", mins // 60, mins % 60) or (mins .. " นาที")
		view.earn.Text = string.format("รายได้ ฿%s • %s รอบ • เวลา %s • เฉลี่ย ฿%s/รอบ", comma(farm.earned), comma(rounds), timeText, comma(rounds > 0 and farm.earned / rounds or 0))

		local vehicles = Workspace:FindFirstChild("Vehicles")
		local m = vehicles and vehicles:FindFirstChild("Boat_" .. LocalPlayer.UserId)
		local level = tonumber((m and m:GetAttribute("BoatLevel")) or LocalPlayer:GetAttribute("BoatLevel")) or 0
		local fuel = m and tonumber(m:GetAttribute("Fuel"))
		local tank = m and tonumber(m:GetAttribute("FuelCapacity"))
		if m then
			view.boat.Text = string.format("%s • Lv.%d • ถังน้ำมัน %s ลิตร • ลังบนเรือ %s/%s ตัว", BOAT_NAMES[level] or "เรือ", level, tostring(tank or "?"), tostring(m:GetAttribute("CrateFish") or 0), tostring(m:GetAttribute("CrateCap") or "?"))
		else
			view.boat.Text = level > 0 and ((BOAT_NAMES[level] or "เรือ") .. " Lv." .. level .. " • ยังไม่ได้เรียกเรือออกมา") or "เรือ: ซื้อได้ที่ร้านเรือ"
		end

		local rod = BestRod()
		local rodLevel = rod and tonumber(rod:GetAttribute("RodLevel")) or 0
		local raft = tonumber(LocalPlayer:GetAttribute("RaftLevel"))
		local stars = math.clamp(math.floor(tonumber(LocalPlayer:GetAttribute("WantedStars")) or 0), 0, 5)
		view.gear.Text = string.format("คันเบ็ด: %s • แพ: %s • ดาวหมายจับ: %s", ROD_NAMES[rodLevel] or (rod and rod.Name) or "-", raft and ("Lv." .. raft) or "-", stars > 0 and string.rep("★", stars) or "ไม่มี")

		local _, n, cap = BucketFull()
		view.store.Text = string.format("ถังปลา: %d/%d • น้ำมันเรือ: %s", n, cap, (fuel and tank) and string.format("%.1f/%d ล.", fuel, tank) or "-")
	end

	task.spawn(function()
		local last, warned = os.clock(), false
		while Hub.Running do
			local now = os.clock()
			if farming() then farm.seconds += now - last end
			last = now
			if view then
				local node = view.money -- only work while the Home page is on screen
				while node and node:IsA("GuiObject") and node.Visible do node = node.Parent end
				if not (node and node:IsA("GuiObject")) then
					local ok, err = pcall(refresh)
					if not ok and not warned then
						warned = true
						warn("[KrakenHub] dashboard: " .. tostring(err))
					end
				end
			end
			task.wait(IS_TOUCH and 1 or 0.5)
		end
	end)
end

-- 🎣 ตกปลา
local TabFish = KTab("การตกปลา")
TabFish:AddLabel("ใกล้ฝั่ง: ตกที่หลุมแพ • กลางทะเล: ตกตรงที่อยู่ (หันกล้องไปทางน้ำ)", "fish")
TabFish:AddToggle({
	Title = "เปิด/ปิด ออโต้ตกปลา (Auto Fish)",
	Subtitle = "เดินไปหลุม → โยน → ตวัด (สุ่มเวลา) → Perfect Reel ทุกตัว",
	Icon = "play",
	Default = Hub.Toggles.AutoFish,
	Callback = function(state)
		Hub.Toggles.AutoFish = state
		if not state then StopWalk() setStatus("พร้อม (Idle)") end
	end,
})
TabFish:AddToggle({
	Title = "ปล่อยปลาผิดกฎหมายอัตโนมัติ (Release Illegal)",
	Subtitle = "กันโดนตำรวจค้นเจอปลาต้องห้าม",
	Icon = "shield",
	Default = Hub.Toggles.ReleaseIllegal,
	Callback = function(state) Hub.Toggles.ReleaseIllegal = state SaveConfig() end,
})
TabFish:AddSeparator()
TabFish:AddLabel("ความเป็นคน (Humanize / กัน GrindWatch)", "user")
TabFish:AddSlider({
	Title = "ตวัดเร็วสุด (ms)", Icon = "zap", Min = 200, Max = 1000, Default = math.floor(Hub.Settings.ReactMin * 1000),
	Callback = function(v) Hub.Settings.ReactMin = v / 1000 if Hub.Settings.ReactMax < Hub.Settings.ReactMin + 0.2 then Hub.Settings.ReactMax = Hub.Settings.ReactMin + 0.2 end SaveConfig() end,
})
TabFish:AddSlider({
	Title = "ตวัดช้าสุด (ms)", Icon = "clock", Min = 500, Max = 1800, Default = math.floor(Hub.Settings.ReactMax * 1000),
	Callback = function(v) Hub.Settings.ReactMax = math.max(v / 1000, Hub.Settings.ReactMin + 0.2) SaveConfig() end,
})
TabFish:AddSlider({
	Title = "เพดานปลาต่อชั่วโมง (เกมเตือนที่ 450)", Icon = "gauge", Min = 60, Max = 420, Default = Hub.Settings.MaxPerHour,
	Callback = function(v) Hub.Settings.MaxPerHour = v SaveConfig() end,
})
TabFish:AddSlider({
	Title = "โอกาสพักสั้นๆ หลังแต่ละตัว (%)", Icon = "coffee", Min = 0, Max = 30, Default = Hub.Settings.BreakChance,
	Callback = function(v) Hub.Settings.BreakChance = v SaveConfig() end,
})

TabFish:AddSeparator()
TabFish:AddLabel("ไปตกตามเกาะ (ต้องมีเรือจอดที่ท่า)", "anchor")
local islandLabel = TabFish:AddLabel("เกาะที่เลือก: " .. Island.name(), "map-pin")
for _, pick in ipairs({ { "KohTapu", "เกาะตาปูน (เงินดีสุด • ไกล ใช้น้ำมันมาก)" }, { "RockIsland", "เกาะหิน (ใกล้ท่า)" }, { "OpenSea", "ทะเลเปิด" } }) do
	TabFish:AddButton({
		Title = pick[2], Icon = "navigation", ButtonText = "เลือก",
		Callback = function()
			Hub.Settings.Island = pick[1]
			pcall(function() islandLabel:Set("เกาะที่เลือก: " .. Island.name()) end)
			SaveConfig()
		end,
	})
end
TabFish:AddToggle({
	Title = "ออโต้ไปตกที่เกาะ (Auto Island)",
	Subtitle = "ตกที่เกาะ → ถังเต็มเทลงลัง → เต็มทั้งคู่กลับไปขาย → เติมน้ำมัน → ไปต่อ",
	Icon = "anchor", Default = Hub.Toggles.AutoIsland,
	Callback = function(state)
		Hub.Toggles.AutoIsland = state
		Island.reset()
		if not state then Island.release() StopWalk() setStatus("พร้อม (Idle)") end
	end,
})

TabFish:AddToggle({
	Title = "คัดปลา: ปลาถูกปล่อยลงทะเล (Drop Cheap)",
	Subtitle = "ใช้ตอนเปิด Auto Island • คัดตอนถังเต็ม • ปลาหายาก/กลายพันธุ์เก็บเสมอ",
	Icon = "filter", Default = Hub.Toggles.DropCheap,
	Callback = function(state) Hub.Toggles.DropCheap = state SaveConfig() end,
})
local keepLabel = TabFish:AddLabel("ทิ้งปลาราคาต่ำกว่า " .. Hub.Settings.KeepPrice .. " บาท", "dollar-sign")
TabFish:AddTextBox({
	Title = "ตั้งราคาคัดทิ้ง (บาท)",
	Subtitle = "พิมพ์ตัวเลขแล้วกด Enter • ถูกกว่านี้ = ทิ้งลงทะเล",
	Icon = "dollar-sign", Placeholder = "เช่น 150", Default = tostring(Hub.Settings.KeepPrice),
	Callback = function(text)
		local v = tonumber((tostring(text or ""):gsub("[,%s]", "")))
		if not v or v < 0 then return end
		Hub.Settings.KeepPrice = math.floor(v)
		table.clear(Cull.keptIds)
		table.clear(Cull.judged)
		pcall(function() keepLabel:Set("ทิ้งปลาราคาต่ำกว่า " .. Hub.Settings.KeepPrice .. " บาท") end)
		SaveConfig()
	end,
})
TabFish:AddButton({
	Title = "คัดทิ้งปลาถูกตอนนี้", Icon = "trash-2", ButtonText = "ทิ้ง",
	Subtitle = "ปล่อยปลาในมือและในถังที่ถูกกว่าราคาที่ตั้ง (ต้องอยู่ใกล้น้ำ)",
	Callback = function()
		Cull.request = true
		setStatus("รับคำสั่งคัดทิ้ง — รอจบรอบตกปลาปัจจุบัน")
	end,
})
TabFish:AddToggle({
	Title = "เติมน้ำมันเรืออัตโนมัติ (Auto Refuel)",
	Subtitle = "ใช้ตอนเปิด Auto Island • เสียเงินค่าน้ำมันตามจริง",
	Icon = "zap", Default = Hub.Toggles.AutoRefuel,
	Callback = function(state) Hub.Toggles.AutoRefuel = state SaveConfig() end,
})
TabFish:AddSlider({
	Title = "เติมเมื่อน้ำมันต่ำกว่า (ลิตร)", Icon = "gauge", Min = 4, Max = 18, Default = Hub.Settings.RefuelAt,
	Callback = function(v) Hub.Settings.RefuelAt = v SaveConfig() end,
})

-- 💰 ขายปลา
local TabSell = KTab("ขายปลา")
TabSell:AddToggle({
	Title = "ขายอัตโนมัติเมื่อถังเต็ม (Auto Sell)",
	Subtitle = "เดินไปพ่อค้าปลาที่ใกล้สุด ขายทั้งถัง แล้วเดินกลับหลุม",
	Icon = "shopping-cart",
	Default = Hub.Toggles.AutoSell,
	Callback = function(state) Hub.Toggles.AutoSell = state SaveConfig() end,
})
TabSell:AddSlider({
	Title = "ขายเมื่อมีปลาในถัง (0 = เต็มถัง)", Icon = "package", Min = 0, Max = 12, Default = Hub.Settings.SellAt,
	Callback = function(v) Hub.Settings.SellAt = v SaveConfig() end,
})
TabSell:AddButton({
	Title = "เดินไปขายตอนนี้ (Sell Now)",
	Subtitle = "เดินไปพ่อค้าปลา ขายปลาในถัง/ในมือ",
	Icon = "dollar-sign",
	ButtonText = "ขาย",
	Callback = function()
		task.spawn(function()
			local wasFishing = Hub.Toggles.AutoFish
			Hub.Toggles.AutoFish = false
			task.wait(0.3)
			local prev = Hub.Toggles.AutoSell
			Hub.Toggles.AutoSell = true
			pcall(GoSell)
			Hub.Toggles.AutoSell = prev
			Hub.Toggles.AutoFish = wasFishing
		end)
	end,
})

-- 🐟 กระชัง & ฟาร์ม
local TabFarm = KTab("กระชัง & รางวัล")
TabFarm:AddLabel("กระชังบนแพ (เลี้ยงปลาให้โตก่อนขาย)", "fish")
TabFarm:AddToggle({
	Title = "เทปลาลงกระชังก่อนขาย (Cage Mode)",
	Subtitle = "ถังเต็ม → เดินไปเทลงกระชังบนแพ (กระชังเต็มค่อยไปขาย)",
	Icon = "box", Default = Hub.Toggles.CageMode,
	Callback = function(s) Hub.Toggles.CageMode = s SaveConfig() end,
})
TabFarm:AddToggle({
	Title = "ให้อาหารกระชังอัตโนมัติ (Auto Feed)",
	Subtitle = "ใช้ถังอาหาร (FeedScoops) กับกระชังที่มีปลา ทุก ~90 วิ",
	Icon = "droplet", Default = Hub.Toggles.AutoFeed,
	Callback = function(s) Hub.Toggles.AutoFeed = s SaveConfig() end,
})
TabFarm:AddSeparator()
TabFarm:AddLabel("รางวัล & อัปเกรด", "gift")
TabFarm:AddToggle({
	Title = "รับรางวัลอัตโนมัติ (Daily / เวลาเล่น / เควส)",
	Subtitle = "เช็คทุก 60 วิ • เควสข้ามถ้าเซิร์ฟปิดระบบ (LIVE_OFF)",
	Icon = "gift", Default = Hub.Toggles.AutoClaim,
	Callback = function(s) Hub.Toggles.AutoClaim = s SaveConfig() end,
})
TabFarm:AddToggle({
	Title = "อัปเกรดแพอัตโนมัติ (Auto Upgrade Raft)",
	Subtitle = "อัปทันทีเมื่อพร้อมและเงินพอ (เหลือเงินสำรองตามสไลเดอร์)",
	Icon = "trending-up", Default = Hub.Toggles.AutoUpgradeRaft,
	Callback = function(s) Hub.Toggles.AutoUpgradeRaft = s SaveConfig() end,
})
TabFarm:AddSlider({
	Title = "เงินสำรองที่ไม่ใช้อัปแพ", Icon = "lock", Min = 0, Max = 50000, Default = Hub.Settings.UpgradeReserve,
	Callback = function(v) Hub.Settings.UpgradeReserve = v SaveConfig() end,
})
TabFarm:AddToggle({
	Title = "จุติอัตโนมัติ (Auto Rebirth) ⚠️",
	Subtitle = "จุติทันทีเมื่อครบเงื่อนไข • ของที่ยังไม่ขาย/ปลาในกระชังจะหาย",
	Icon = "refresh-cw", Default = Hub.Toggles.AutoRebirth,
	Callback = function(s) Hub.Toggles.AutoRebirth = s SaveConfig() end,
})

-- 🌳 สวนยาง & ทุเรียน (เดินร่วมกัน: ทุเรียน > กรีดยาง > ตกปลา)
local TabOrchard = KTab("สวนยาง & ทุเรียน")
TabOrchard:AddToggle({
	Title = "ออโต้กรีดยาง (Auto Tap)",
	Subtitle = "รับงานกรีดยางเอง → เดินกรีดทีละต้น (ได้ค่าจ้างตามกะ)",
	Icon = "droplet", Default = Hub.Toggles.AutoTap,
	Callback = function(s) Hub.Toggles.AutoTap = s if not s then StopWalk() setStatus("พร้อม (Idle)") end end,
})
TabOrchard:AddToggle({
	Title = "ออโต้ขโมยทุเรียน (Auto Durian) ⚠️",
	Subtitle = "หลบคนสวน/หมา • มีรถตะกร้าจอดใกล้สวน = เก็บหลายลูก • กันโดนยิงไม่ได้ 100%",
	Icon = "alert-triangle", Default = Hub.Toggles.AutoDurian,
	Callback = function(s) Hub.Toggles.AutoDurian = s if not s then StopWalk() setStatus("พร้อม (Idle)") end end,
})
TabOrchard:AddSlider({
	Title = "ระยะปลอดภัยจากคนสวน (studs)", Icon = "shield", Min = 50, Max = 130, Default = Hub.Settings.GuardDist,
	Callback = function(v) Hub.Settings.GuardDist = v SaveConfig() end,
})

TabOrchard:AddToggle({
	Title = "เล่นมินิเกมดิ้นกุญแจมืออัตโนมัติ", Subtitle = "ตอนโดนจับ: กดตอนขีดอยู่ในช่องเขียว", Icon = "zap",
	Default = Hub.Toggles.AutoStruggle,
	Callback = function(s) Hub.Toggles.AutoStruggle = s SaveConfig() end,
})

-- 👁️ มองเห็น
-- 🧭 วาร์ป
do
	local TabWarp = KTab("วาร์ป")
	Warp.notify = function(text) Notify("วาร์ป", text) end
	TabWarp:AddLabel("1) เลือกวิธีเดินทาง  2) กดจุดหมาย", "navigation")
	local modeLabel = TabWarp:AddLabel("วิธีปัจจุบัน: " .. Warp.modeName(), "settings-2")
	local function pickMode(mode)
		Hub.Settings.WarpMode = mode
		pcall(function() modeLabel:Set("วิธีปัจจุบัน: " .. Warp.modeName()) end)
		SaveConfig()
	end
	TabWarp:AddButton({
		Title = "วาร์ปตัวเปล่า", Subtitle = "บินสูงข้ามสิ่งกีดขวาง • ต้องไม่นั่งอยู่บนอะไร", Icon = "user", ButtonText = "ใช้วิธีนี้",
		Callback = function() pickMode("foot") end,
	})
	TabWarp:AddButton({
		Title = "วาร์ปพร้อมยานพาหนะ", Subtitle = "นั่งคนขับ • มอไซค์/รถไปบนบก • เรือไปในน้ำ (ยังทดลอง)", Icon = "bike", ButtonText = "ใช้วิธีนี้",
		Callback = function() pickMode("vehicle") end,
	})
	TabWarp:AddButton({
		Title = "หยุดวาร์ป", Subtitle = "ตัวเปล่าจะหาพื้นลงให้ก่อนหยุด", Icon = "square", ButtonText = "หยุด",
		Callback = function() Warp.stop() end,
	})
	for _, section in ipairs(Warp.POINTS) do
		TabWarp:AddSeparator()
		TabWarp:AddLabel(section.group, "map")
		for _, point in ipairs(section.list) do
			TabWarp:AddButton({
				Title = point.name, Icon = point.sea and "anchor" or "map-pin", ButtonText = "ไป",
				Callback = function() Warp.go(point) end,
			})
		end
	end
end

local TabEsp = KTab("การมองเห็น")
TabEsp:AddToggle({ Title = "ESP ตำรวจ (NPC + ผู้เล่นเข้าเวร)", Icon = "shield", Default = Hub.Toggles.EspPolice,
	Callback = function(s) Hub.Toggles.EspPolice = s SaveConfig() end })
TabEsp:AddToggle({ Title = "ESP ผู้เล่น (แดง = มีดาวหมายจับ)", Icon = "users", Default = Hub.Toggles.EspPlayers,
	Callback = function(s) Hub.Toggles.EspPlayers = s SaveConfig() end })
TabEsp:AddToggle({ Title = "ESP ผลไม้หล่น (ทอง = กลายพันธุ์)", Icon = "apple", Default = Hub.Toggles.EspFruit,
	Callback = function(s) Hub.Toggles.EspFruit = s SaveConfig() end })
TabEsp:AddToggle({ Title = "ESP กับดักปู (ฟ้า = ของเรา)", Icon = "anchor", Default = Hub.Toggles.EspTraps,
	Callback = function(s) Hub.Toggles.EspTraps = s SaveConfig() end })
TabEsp:AddSlider({ Title = "ระยะ ESP (studs)", Icon = "maximize", Min = 100, Max = 2000, Default = Hub.Settings.EspRange,
	Callback = function(v) Hub.Settings.EspRange = v SaveConfig() end })

-- ⏩ มินิเกมกรีดยาง: ปุ่ม "กรีดให้เอง" ของเกมใช้ MINI.autoSeconds (เดิม 2.2 วิ)
local function ApplyFastMini()
	pcall(function()
		local job = require(Shared:WaitForChild("Config"):WaitForChild("RubberJob"))
		genv.KrakenTapAutoSeconds = genv.KrakenTapAutoSeconds or job.MINI.autoSeconds
		job.MINI.autoSeconds = (Hub.Running and Hub.Toggles.FastMini) and 1.0 or genv.KrakenTapAutoSeconds
	end)
end
task.spawn(ApplyFastMini)

-- ⚙️ ตั้งค่า
local TabSet = KTab("Settings", "คนใต้เนทีฟ • ตั้งค่า")
TabSet:AddToggle({
	Title = "กัน AFK (Anti-AFK)", Icon = "coffee", Default = Hub.Toggles.AntiAfk,
	Callback = function(state) Hub.Toggles.AntiAfk = state SaveConfig() end,
})
TabSet:AddToggle({
	Title = "มินิเกมเร็วขึ้น (กรีดยาง/ออโต้สอย)", Icon = "fast-forward", Default = Hub.Toggles.FastMini,
	Callback = function(state) Hub.Toggles.FastMini = state Hub.TapSlow = nil task.spawn(ApplyFastMini) SaveConfig() end,
})
TabSet:AddToggle({
	Title = "เตือนคนสวน/หมาเข้าใกล้ (สวนทุเรียน)", Icon = "bell", Default = Hub.Toggles.GuardAlert,
	Callback = function(state) Hub.Toggles.GuardAlert = state SaveConfig() end,
})
TabSet:AddToggle({
	Title = "กระโดดได้ตอนถือของ/ทุเรียน", Icon = "chevrons-up", Default = Hub.Toggles.CarryJump,
	Callback = function(state) Hub.Toggles.CarryJump = state SaveConfig() end,
})
TabSet:AddToggle({
	Title = "เดินเร็ว (ไม่แตะ WalkSpeed)", Icon = "zap", Default = Hub.Toggles.WalkBoost,
	Callback = function(state) Hub.Toggles.WalkBoost = state SaveConfig() end,
})
TabSet:AddSlider({
	Title = "ความเร็วเพิ่ม (studs/s, ปลอดภัย ≤ 14)", Icon = "gauge", Min = 2, Max = 16, Default = Hub.Settings.BoostSpeed,
	Callback = function(v) Hub.Settings.BoostSpeed = v SaveConfig() end,
})
TabSet:AddToggle({
	Title = "เลี้ยวไว (เรือ + มอไซค์/รถ)", Icon = "corner-up-right", Default = Hub.Toggles.TurnBoost,
	Callback = function(state) Hub.Toggles.TurnBoost = state TurnBoost.sync() SaveConfig() end,
})
TabSet:AddSlider({
	Title = "ความไวเลี้ยว % (100 = เดิม)", Icon = "gauge", Min = 100, Max = 250, Default = Hub.Settings.TurnPercent,
	Callback = function(v) Hub.Settings.TurnPercent = v TurnBoost.sync() SaveConfig() end,
})
TabSet:AddToggle({
	Title = "รถเร็ว (Bike Speed)", Icon = "bike", Default = Hub.Toggles.BikeBoost,
	Callback = function(state) Hub.Toggles.BikeBoost = state BikeBoost.sync() SaveConfig() end,
})
TabSet:AddSlider({
	Title = "ความเร็วรถสูงสุด (มอไซค์ปกติ 42 · รถแรงสุดในเกม 80)", Icon = "gauge", Min = 42, Max = 80, Default = Hub.Settings.BikeMaxSpeed,
	Callback = function(v) Hub.Settings.BikeMaxSpeed = v BikeBoost.sync() SaveConfig() end,
})
TabSet:AddToggle({
	Title = "เรือเร็ว (Boat Speed)", Icon = "anchor", Default = Hub.Toggles.BoatBoost,
	Callback = function(state) Hub.Toggles.BoatBoost = state SaveConfig() end,
})
TabSet:AddToggle({
	Title = "เรือออกตัวเต็มสปีดทันที (ใช้คู่กับเรือเร็ว)", Icon = "rocket", Default = Hub.Toggles.BoatInstant,
	Callback = function(state) Hub.Toggles.BoatInstant = state if Hub.Toggles.BoatBoost then pcall(BoatBoost.apply) end SaveConfig() end,
})
TabSet:AddToggle({
	Title = "เร็วขึ้นในเขตช้าแถวแพ (30 → 40)", Icon = "zap", Default = Hub.Toggles.BoatSlowZone,
	Callback = function(state) Hub.Toggles.BoatSlowZone = state SaveConfig() end,
})
TabSet:AddButton({
	Title = "ปิดสคริปต์ (Unload)", Icon = "power", ButtonText = "Unload",
	Callback = function() Hub.Unload() end,
})

function Hub.Unload(keepUi)
	Hub.UiReady = false
	Hub.Running = false
	Hub.Toggles.AutoFish = false
	Hub.Toggles.AutoTap = false
	Hub.Toggles.AutoDurian = false
	Hub.Toggles.AutoIsland = false
	task.spawn(ApplyFastMini) -- Running=false → คืนค่าเดิม
	Warp.stop()
	Island.release()
	StopWalk()
	pcall(BoatBoost.restore)
	pcall(BikeBoost.restore)
	TurnBoost.restore()
	for _, c in ipairs(Hub.Conns) do pcall(function() c:Disconnect() end) end
	Hub.Conns = {}
	if not keepUi then pcall(function() UI:Destroy() end) end
	if genv.KrakenKhonTai == Hub then genv.KrakenKhonTai = nil end
end

Hub.UiReady = true
-- the hub window was closed or the script was run again: stop the Kraken loops too
task.spawn(function()
	while Alive and Hub.Running do task.wait(0.5) end
	if Hub.Running then Hub.Unload(true) end
end)
-- 🔔 เตือนคนสวน/หมา/ตำรวจ ตอนเก็บทุเรียนเอง (ออโต้ทุเรียนหนีเองอยู่แล้ว)
task.spawn(function()
	local lastWhy, lastAt = nil, 0
	while Hub.Running do
		if Hub.Toggles.GuardAlert and not Hub.Toggles.AutoDurian then
			local ok, bad, why = pcall(Danger)
			if ok and bad then
				if why ~= lastWhy or os.clock() - lastAt > 5 then
					lastWhy, lastAt = why, os.clock()
					Notify("⚠️ ระวัง!", why, true)
				end
			else
				lastWhy = nil
			end
		end
		task.wait(0.3)
	end
end)

Notify("คนใต้เนทีฟ", "โหลดสำเร็จ")

-- the old toggles ran their callbacks at start-up through the previous UI: apply the saved speed settings once
pcall(function() TurnBoost.sync() end)
pcall(function() BikeBoost.sync() end)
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
		Hub.HomePage = home -- lets the Kraken block put its dashboard on top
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
	buildHome()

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

	-- Kraken (คนใต้เนทีฟ): tabs, Home dashboard and Settings items
	do
		local okK, errK = pcall(loadKraken, Hub)
		if not okK then
			warn("[KrakenHub] " .. tostring(errK))
			pcall(function() Hub:Warn("Kraken could not load, see the console") end)
		end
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
-- loading screen removed: build the hub and show it straight away
local built, hub = pcall(function()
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
if State.fpsBoost then startBoost(State.fpsLevel) end
hub.Ready = true
hub:Open()
task.spawn(fetchGeo) -- country / time zone lookup, started after loading so it never slows start-up
pcall(function()
	if typeof(getgenv) == "function" then getgenv().PremiumHub = hub end
end)
