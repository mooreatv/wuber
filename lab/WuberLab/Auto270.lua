-- Wuber Lab (developer only, never ship): Auto270.lua, the 2.7.0 look done by the Lab itself. Every check calls Wuber's
-- own functions and reads Wuber's own frames; nothing is sent, nothing secure or protected is touched, and nothing outside
-- the game sends input. Each check writes one named result line to WuberLabDB.look270[character] (tools\labreport prints
-- "== 2.7.0 look"), with the value it saw; a failed one is also a "look" in the Auto check.
--   Auto check screens (a270_*): no town of the other faction offered, the new Settings switch,
--   the flight map page and row, Oops' hold, and a line for what is not built yet.
--   Passive, at every flight map the player opens: the game's own list against Wuber's "still needed" list, and the card.
-- A part of Wuber that is missing is "skip", never an error. New file: restart the game once.

local _, L = ...

local str, num, plain = L.str, L.num, L.plain
local X = L.AutoKit
local KIT = L.AutoLayoutKit

local function W_() return L.W() end
local function mod(W, key) return type(W) == "table" and type(W[key]) == "table" and W[key] or nil end
local function has(t, k) return type(t) == "table" and type(t[k]) == "function" end

---------------------------------------------------------------------------
-- Blocked actions and the taint log
---------------------------------------------------------------------------

local blocked, blockedWho = 0, nil
for _, event in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
	L.On(event, function(addon, call)
		blocked = blocked + 1
		blockedWho = tostring(plain(addon)) .. ": " .. tostring(plain(call))
	end)
end

local function taintLog()
	local cvar = rawget(_G, "C_CVar")
	local get = type(cvar) == "table" and cvar.GetCVar or rawget(_G, "GetCVar")
	return str(L.call(get, "taintLog")) or "?"
end

---------------------------------------------------------------------------
-- The result lines
---------------------------------------------------------------------------

local function record(name, status, value)
	local db = L.db
	if type(db) ~= "table" or not L.me then return end
	if type(db.look270) ~= "table" then db.look270 = {} end
	local mine = db.look270[L.me]
	if type(mine) ~= "table" then
		mine = {}
		db.look270[L.me] = mine
	end
	local W = W_()
	mine[name] = { status = status, value = tostring(value or ""):sub(1, 400), at = L.Epoch(), wuber = W and str(W.VERSION),
		taintLog = taintLog(), blocked = blocked }
end

-- one check's verdict: the saved line, and its row in the Auto check's own list
local function verdict(out, name, status, value)
	record(name, status, value)
	out[#out + 1] = { name = name, status = status == "fail" and "look" or status, detail = value }
	return out
end

---------------------------------------------------------------------------
-- What a check changes and puts back
---------------------------------------------------------------------------

local undos = {}
local function restore()
	for i = #undos, 1, -1 do pcall(undos[i]) end
	undos = {}
end
local function undo(f) undos[#undos + 1] = f end

local function deep(v)
	if type(v) ~= "table" then return v end
	local out = {}
	for k, x in pairs(v) do out[k] = deep(x) end
	return out
end

-- tbl[key] as it is now comes back at the end
local function keep(tbl, key)
	if type(tbl) ~= "table" then return end
	local old = deep(tbl[key])
	undo(function() tbl[key] = old end)
end

---------------------------------------------------------------------------
-- A screen: run(W, st) -> true or why it can't; step(W, st) -> true when done; judge(W, st, out)
---------------------------------------------------------------------------

local SCREENS = L.AUTO_SCREENS
local function insert(s)
	for i, other in ipairs(SCREENS) do
		if other.id == "pay_part" then
			table.insert(SCREENS, i, s) -- (pay_part leaves a ride under way: it stays last)
			return
		end
	end
	SCREENS[#SCREENS + 1] = s
end

local function check(def)
	local st
	insert({ id = def.id, title = def.title, side = "rider", auto = true, maxWait = def.maxWait or 6,
		run = function(W)
			W = W or W_()
			restore()
			st = { blocked = blocked }
			if KIT and KIT.undo then KIT.undo(restore) end
			local ok, r = pcall(def.run, W, st)
			if not ok then st.broke = tostring(plain(r)) return true end
			if r ~= true then st.skip = tostring(r) end
			return true
		end,
		ready = function(W)
			W = W or W_()
			if not st or st.skip or st.broke or not def.step then return true end
			local ok, r = pcall(def.step, W, st)
			if not ok then st.broke = tostring(plain(r)) return true end
			return r == true
		end,
		verify = function(W)
			W = W or W_()
			local out = {}
			if not st then return "skip", "the check never ran" end
			if st.skip then
				verdict(out, def.id, "skip", st.skip)
			elseif st.broke then
				verdict(out, def.id, "fail", "the check broke: " .. st.broke)
			else
				local ok, err = pcall(def.judge, W, st, out)
				if not ok then verdict(out, def.id, "fail", "the check broke: " .. tostring(plain(err))) end
			end
			if blocked > st.blocked then
				verdict(out, def.id .. "_taint", "fail", ("blocked action during this check: %s (taintLog %s)"):format(tostring(blockedWho), taintLog()))
			end
			restore()
			return out
		end })
end

local function say(t) if L.Say then L.Say(t) end end

-- is this text (or a piece of it) on Wuber's screen, hidden under a scroll or not
local function onScreen(S, text)
	if type(text) ~= "string" or text == "" then return false end
	text = X.plain(text)
	for _, t in ipairs(S.texts) do
		if t.text:find(text, 1, true) then return true end
	end
	return false
end

---------------------------------------------------------------------------
-- The places: no town of the other faction is offered, from data alone
---------------------------------------------------------------------------

check({ id = "a270_places",
	title = "Places: no town of the other faction is offered (data only)",
	run = function() return true end,
	judge = function(W, _, out)
		if has(W, "PlaceUsable") and type(W.PLACES) == "table" then
			for _, side in ipairs({ "H", "A" }) do
				local towns, bad = 0, {}
				for _, p in ipairs(W.PLACES) do
					if p.side and p.side ~= side then
						towns = towns + 1
						if W.PlaceUsable(p, side) then bad[#bad + 1] = p.name end
					end
				end
				verdict(out, "places_other_faction_hidden_" .. side, #bad == 0 and "pass" or "fail",
					("%d other-faction towns, %d of them offered%s"):format(towns, #bad, #bad > 0 and ": " .. table.concat(bad, ", ", 1, math.min(#bad, 5)) or ""))
			end
		else
			verdict(out, "places_other_faction_hidden", "skip", "this Wuber has no per-faction places (flight places not merged)")
		end
	end })

---------------------------------------------------------------------------
-- The new Settings rows: each switch pressed, then pressed back
---------------------------------------------------------------------------

local ROWS = {
	{ key = "flightMapCard", name = "settings_flight_map_card", what = "Explore", part = "FlightMap" },
}

check({ id = "a270_settings",
	title = "Settings: the Explore switch flips and comes back",
	run = function(W, st)
		if not has(W.UI, "OpenSettings") then return "no Settings" end
		keep(W.db, "flightMapCard")
		return W.UI.OpenSettings() and true or "Settings did not open"
	end,
	judge = function(W, st, out)
		local controls = W.UI.settings and W.UI.settings.controls or {}
		for _, row in ipairs(ROWS) do
			local t = controls[row.key]
			local built = row.part == "FlightMap" and mod(W.UI, "FlightMap")
			if not built then
				verdict(out, row.name, "skip", row.what .. " is not in this Wuber")
			elseif not (type(t) == "table" and has(t, "get")) then
				verdict(out, row.name, "fail", "no switch " .. row.what .. " in Settings")
			else
				local before = t.get()
				local ok, why = X.press(t)
				local after = t.get()
				X.press(t)
				local back = t.get()
				verdict(out, row.name, ok and after ~= before and back == before and "pass" or "fail",
					("%s %s, pressed %s, pressed back %s%s"):format(row.what, tostring(before), tostring(after), tostring(back),
						ok and "" or (" (" .. tostring(why) .. ")")))
			end
		end
		-- (3.0.0) the slider is gone: nothing asks what the player's own time is worth
		verdict(out, "settings_my_time_is_worth", controls.timeValue and "fail" or "pass",
			controls.timeValue and "the My time is worth slider is still there" or "no My time is worth slider")
	end })

check({ id = "a271_fx_easy_off",
	title = "Effects easy off: /wuber fx off|light|on and the Effects row in Settings stay in sync",
	run = function(W, st)
		if not (has(W, "SlashCommand") and has(W.UI, "OpenSettings") and type(W.FX) == "table" and has(W.FX, "Mode")) then
			return "no FX or Settings"
		end
		keep(W.db, "fx")
		undo(function()
			if has(W, "Fire") then pcall(W.Fire, "SETTINGS", "fx") end
			if has(W.FX, "Refresh") then pcall(W.FX.Refresh) end
		end)
		return W.UI.OpenSettings("sound") and true or "Settings > Sound and effects did not open"
	end,
	judge = function(W, st, out)
		local controls = W.UI.settings and W.UI.settings.controls or {}
		local fxSound = controls.fx -- (3.0.0) one row for it, on Sound and effects
		if not fxSound then
			return verdict(out, "fx_easy_off", "fail", "missing fx control in Settings")
		end
		local prevPrint = W.Print
		W.Print = function() end
		local okRun, err = pcall(function()
			W.SlashCommand("fx off")
			local offOk = W.db.fx == "off" and W.FX.Mode() == "off" and fxSound.value == "off"
				and (not has(W.FX, "Fullscreen") or W.FX.Fullscreen("paid") == nil)
			W.SlashCommand("fx light")
			local lightOk = W.db.fx == "light" and W.FX.Mode() == "light" and fxSound.value == "light"
			W.SlashCommand("fx on")
			local onOk = W.db.fx == "full" and W.FX.Mode() == "full" and fxSound.value == "full"
			verdict(out, "fx_easy_off", (offOk and lightOk and onOk) and "pass" or "fail",
				("off=%s light=%s on=%s"):format(tostring(offOk), tostring(lightOk), tostring(onOk)))
		end)
		W.Print = prevPrint
		if not okRun then verdict(out, "fx_easy_off", "fail", tostring(err)) end
	end })

---------------------------------------------------------------------------
-- The flight map page and the Ride page's row
---------------------------------------------------------------------------

local function flightParts(W)
	local FM = type(W) == "table" and type(W.UI) == "table" and mod(W.UI, "FlightMap")
	if not (FM and has(FM, "State") and has(W.FlightKnown, "Gaps")) then return nil, "the flight map page is not in this Wuber" end
	return FM
end

check({ id = "a270_flightmap",
	title = "Flight map: the page lists every path still needed, and the Ride page has the row",
	run = function(W, st)
		local FM, why = flightParts(W)
		if not FM then return why end
		keep(W.db, "explore")
		keep(W.db, "hints")
		local char = W.Char()
		if not FM.State() then
			if W.db.flightMapCard == false then return "Explore is switched off" end
			-- no flight map read yet on this character: made-up paths, put back after
			keep(char, "fly")
			local side = W.Faction() == "A" and "A" or "H"
			char.fly = { side = side, known = side == "H" and { [22] = true, [23] = true } or { [2] = true, [6] = true }, seen = { [1] = 1 } }
			st.demo = true
		else
			keep(char, "fly")
		end
		W.UI.Toggle(true)
		W.UI.Show("flightmap")
		return true
	end,
	judge = function(W, st, out)
		local gaps = W.FlightKnown.Gaps()
		local nodes = W.FLY.TaxiData().nodes
		local need, checked = {}, 0
		for _, p in pairs(gaps.perContinent) do
			if p.checked then
				checked = checked + 1
				for _, id in ipairs(p.missing) do need[#need + 1] = id end
			end
		end
		local S0 = X.scan(W)
		local absent = {}
		for _, id in ipairs(need) do
			local town = has(W.Explore, "PlaceOf") and W.Explore.PlaceOf(id)
			local title = town and W.PlaceLabel(town) or (nodes[id] and nodes[id][1])
			if not onScreen(S0, title) then absent[#absent + 1] = tostring(title) end
		end
		local data = st.demo and "made-up paths (no flight map opened yet)" or "this character's own paths"
		verdict(out, "fm_page_list", #absent == 0 and "pass" or "fail",
			("%s: %d still needed on %d continent(s), %s"):format(data, #need, checked,
				#absent == 0 and "each on the page" or (#absent .. " not on the page: " .. table.concat(absent, ", ", 1, math.min(#absent, 5)))))
		W.UI.Show("home")
		if W.UI.state then W.UI.state.homeList = true end
		if has(W.UI, "RefreshNow") then pcall(W.UI.RefreshNow) end
		local row = onScreen(X.scan(W), W.L and W.L["FLIGHT MAP"] or "FLIGHT MAP")
		verdict(out, "fm_row", row and "pass" or "skip", row and "the Ride page has the flight map row"
			or "no row on the Ride page just now (it steps aside when there is no room)")
	end })

---------------------------------------------------------------------------
-- Oops: the player is held, their next portal line invites nobody. No line is sent anywhere.
---------------------------------------------------------------------------

local ADVERT, ASK, WHO = "-- Ports to UC from ORG -- For Tips!", "WTB port to UC", "Labtest Mira"

check({ id = "a270_oops",
	title = "Oops holds a player: a made-up portal line through Wuber's own reader, nothing sent",
	run = function(W, st)
		local DR = mod(W, "Drive")
		if not (has(DR, "PortalSeller") and has(DR, "OopsPortal") and has(DR, "Oops") and has(DR, "ServeHold")) then
			return "the Oops hold is not in this Wuber"
		end
		if type(DR.db) ~= "table" then return "the driver side is not loaded" end
		for _, k in ipairs({ "book", "oops", "careful", "stats" }) do keep(DR.db, k) end
		keep(W.db, "book")
		st.DR = DR
		return true
	end,
	judge = function(W, st, out)
		local DR = st.DR
		local seller = DR.PortalAsk(ADVERT)
		verdict(out, "oops_advert_no_request", seller == nil and "pass" or "fail",
			("\"%s\" read as %s"):format(ADVERT, seller == nil and "a Mage's advert" or "a ride request"))
		local c = { name = WHO, key = W.Key(WHO), auto = "public", autoMsg = ASK, state = "invited" }
		local can = DR.Oops(c)
		if not can then return verdict(out, "oops_hold", "skip", "Oops is not offered here (in a group that is not yours)") end
		local verdictNow = DR.OopsPortal(ASK, WHO, "invite", nil, "Undercity")
		local held = DR.ServeHold(WHO)
		verdict(out, "oops_hold", held and verdictNow == "lead" and "pass" or "fail",
			("after Oops: %s, the same player's next line is \"%s\""):format(held and "held" or "not held", tostring(verdictNow)))
		if has(DR, "SetServeHold") then DR.SetServeHold(WHO, false) end
	end })

---------------------------------------------------------------------------
-- Portal parser (#957): all 27 public-chat lines through DR.PortalAsk and DR.WouldDo, nothing sent.
---------------------------------------------------------------------------

local PORTAL_957_LINES = {
	"wtb port to uc", "WTB portal from TB to UC", "lf port to uc from org",
	"WTB mage port TB to UC", "LF port TB>UC", "LF Port Org --> UC",
	"LF port to UC from TB", "wtb port to UC from org", "LF Portal/Sum TB-> UC",
	"WTB mage portal to UC", "wtb port tb to uc", "lf portal from tb to uc",
	"lf port TB to UC", "LF port to UC in Org", "LF port ORG to UC",
	"WTB port TB > UC 60s", "wtb port org to uc 50s", "buying port to UC from TB",
	"WTB port TB > UC", "WTB Port Org to UC", "any port to UC from TB?",
	"looking for port to UC.", "wtb port to undercity from thunder bluff", "wtb port uc",
	"LF portal ORG to UC", "need port to UC", "lf port to uc",
}
local PORTAL_957_REJECT = {
	"portal to Undercity 1g", "Ports to UC 50s", "WTS port to UC 50s",
	"-- Ports to UC from ORG -- For Tips!", "LF port", "LF MAGE portal",
}

check({ id = "a271_portal_parser",
	title = "Portal parser (#957): all 27 public lines through DR.PortalAsk and DR.WouldDo, nothing sent",
	run = function(W, st)
		local DR = mod(W, "Drive")
		if not (has(DR, "PortalAsk") and has(DR, "WouldDo") and has(DR, "char") and has(DR, "opts")) then
			return "the portal parser or line tester is not in this Wuber"
		end
		st.DR = DR
		return true
	end,
	judge = function(W, st, out)
		local DR = st.DR
		local ch, opts = DR.char(), DR.opts()
		local oldOn, oldRole, oldOpen, oldPause, oldServed = DR.on, DR.Role, DR.IsOpen, DR.AutoPauseReason, DR.ServedPlaces
		local oldDest, oldPrice = ch and ch.dest, ch and ch.price
		local oldWatch, oldAutoPub, oldAnsPort = opts and opts.watchPublic, opts and opts.autoPublic, opts and opts.answerPortals
		local badAsk, badDo, badRej = {}, {}, {}
		local okRun, err = pcall(function()
			DR.on = true
			DR.Role = function() return "driver" end
			DR.IsOpen = function() return true end
			DR.AutoPauseReason = function() return nil end
			DR.ServedPlaces = function() return { "Undercity" } end
			if ch then ch.dest, ch.price = "Undercity", 5000 end
			if opts then opts.watchPublic, opts.autoPublic, opts.answerPortals = true, true, true end
			for i, line in ipairs(PORTAL_957_LINES) do
				local isPriced = (i == 16 or i == 17)
				local place, why = DR.PortalAsk(line)
				local r = DR.WouldDo(line, "public")
				if isPriced then
					if place ~= nil or why ~= "price" then badAsk[#badAsk + 1] = line end
					-- (3.0.0: no fare is under 1g, so an offer of 50s or 60s is passed over, not kept for a click)
					local under = (tonumber(W.MIN_PRICE) or 0) >= 10000 and r and r.action == "skip"
					if not (under or r and r.action == "lead") then badDo[#badDo + 1] = line end
				else
					if place ~= "Undercity" then badAsk[#badAsk + 1] = line end
					if not (r and r.action == "invite") then badDo[#badDo + 1] = line end
				end
			end
			for _, line in ipairs(PORTAL_957_REJECT) do
				local r = DR.WouldDo(line, "public")
				if DR.PortalAsk(line) ~= nil or (r and r.action == "invite") then badRej[#badRej + 1] = line end
			end
		end)
		DR.on, DR.Role, DR.IsOpen, DR.AutoPauseReason, DR.ServedPlaces = oldOn, oldRole, oldOpen, oldPause, oldServed
		if ch then ch.dest, ch.price = oldDest, oldPrice end
		if opts then opts.watchPublic, opts.autoPublic, opts.answerPortals = oldWatch, oldAutoPub, oldAnsPort end
		if not okRun then
			return verdict(out, "portal_parser_957", "fail", "error: " .. tostring(err))
		end
		local okAll = #badAsk == 0 and #badDo == 0 and #badRej == 0
		verdict(out, "portal_parser_957", okAll and "pass" or "fail",
			okAll and ("all %d lines matched Undercity and invited; %d sellers/non-requests rejected"):format(#PORTAL_957_LINES, #PORTAL_957_REJECT)
				or ("PortalAsk missed %d, WouldDo missed %d, reject leaked %d"):format(#badAsk, #badDo, #badRej))
	end })

---------------------------------------------------------------------------
-- Time is gold: fly or summon, from the flight paths this character really has (Core.Places W.OwnWay, UI.Rider.Booking)
-- The numbers, the place page's card (the same whatever an older Wuber saved as the worth of time), the same page with the flight map unread, a
-- town whose path the character has, and the booking screen. A made-up driver stands in Wuber's own list while it runs
-- (nothing is sent to anyone); a character with no flight map read on this continent gets made-up paths. All put back.
---------------------------------------------------------------------------

local GOLD_LINES = { "time_gold_own_way", "time_gold_place_page", "time_gold_rates", "time_gold_unread", "time_gold_known", "time_gold_booking" }
local GOLD_PRICE = 20000 -- the made-up driver asks 2g
local GOLD_RATES = { 10000, 100000, 1000000 } -- 1g, 10g and 100g an hour
local GOLD_WHO = "Labtest Gold"

local function now() local f = rawget(_G, "GetTime") return type(f) == "function" and num(f()) or 0 end

-- the longest fixed piece of one of Wuber's (translated) lines, its %s and %d left out
local function words(W, key)
	local s = type(W.L) == "table" and W.L[key] or nil
	if type(s) ~= "string" then s = key end
	local best = ""
	for piece in (s .. "%s"):gmatch("(.-)%%[sd]") do
		piece = piece:gsub("^%s+", ""):gsub("%s+$", "")
		if #piece > #best then best = piece end
	end
	return best
end

local function minutes(secs) return ("%d min"):format(math.floor((num(secs) or 0) / 60)) end

local function goldParts(W)
	if type(W.OwnWay) ~= "function" then return nil, "time is gold is not in this Wuber" end
	if W.TIMEGOLD_ON ~= true then return nil, "time is gold is switched off in the code" end
	if W.FLIGHTMAP_ON ~= true then return nil, "the flight map is switched off in the code, so no way there can be compared" end
	local FK, EX, UI = mod(W, "FlightKnown"), mod(W, "Explore"), mod(W, "UI")
	if not (has(FK, "Gaps") and has(FK, "Is") and has(EX, "PlaceOf")) then return nil, "the flight paths are not read in this Wuber" end
	if not (type(W.PLACES) == "table" and has(W, "PlaceUsable") and has(W, "Faction") and has(W, "MyPosition") and has(W, "WorldPos")
		and has(W, "Char") and has(W, "Key") and type(W.drivers) == "table" and type(W.db) == "table") then
		return nil, "the places or the driver list are not in this Wuber"
	end
	if not (has(UI, "Show") and has(UI, "RefreshNow") and has(UI, "Toggle") and has(UI, "SummonWait") and has(W, "Mod")) then
		return nil, "the window is not in this Wuber"
	end
	local ok, B = pcall(W.Mod, "UI.Rider.Booking")
	if not (ok and has(B, "DialInfo") and has(B, "Gold")) then return nil, "the booking screen's time is gold lines are not in this Wuber" end
	if not (type(W.Booking) == "table" and has(W.Booking, "Plan")) then return nil, "the driver list for a place is not in this Wuber" end
	if W.Booking.ON ~= true then return nil, "booking from a place page is switched off in this Wuber: the page lists no driver, so no card is drawn" end
	if has(W, "InGroup") then
		local okG, inGroup = pcall(W.InGroup)
		if okG and inGroup == true then
			return nil, "this character is in a group: Wuber's place page says to leave it first and lists no driver, so the time is gold lines are not read now"
		end
	end
	return { FK = FK, EX = EX, UI = UI, B = B }
end

-- The town with the longest way on your own where the character flies first (a town or a city the lines can speak of), and one whose path the character has
local function goldPlaces(W, P, side)
	local walk, known
	for _, p in ipairs(W.PLACES) do
		if type(p) == "table" and type(p.name) == "string" and (p.kind == "town" or p.kind == "city") and W.PlaceUsable(p, side) then
			local ok, own = pcall(W.OwnWay, p.name)
			if ok and type(own) == "table" then
				if own.state == "walk" then
					-- (one the lines can say something about: the saving over a summon is worth mentioning)
					local okInfo, info = pcall(P.B.DialInfo, { dest = p.name, price = GOLD_PRICE, queue = 0 }, GOLD_PRICE, { wait = P.UI.SummonWait({}) })
					if okInfo and type(info) == "table" and type(info.own) == "table" and info.own.state == "walk"
						and (not walk or (num(own.total) or 0) > (num(walk.own.total) or 0)) then
						walk = { name = p.name, own = own }
					end
				elseif own.state == "known" and not known then
					known = { name = p.name }
				end
			end
		end
	end
	return walk, known
end

-- Wuber's own page, drawn: the confirm screen's frame holds the place page and the booking screen
local function goldShow(W, st, kind, arg)
	local UI = st.P.UI
	local d = W.drivers[st.key]
	if d then d.dest, d.heard = st.dest, has(W, "Now") and W.Now() or d.heard end
	UI.Show(kind, arg)
	if type(UI.state) == "table" then
		if UI.state.splashing and has(UI, "EndSplash") then UI.EndSplash() end
		UI.state.animUntil = 0
	end
	UI.RefreshNow()
	local s = type(UI.state) == "table" and type(UI.state.screens) == "table" and UI.state.screens.confirm or nil
	return s, X.scan(W)
end

local function goldShown(s) return type(s) == "table" and type(s.gold) == "table" and s.gold:IsShown() == true end

-- What the place page reads (UI/Rider/Confirm.lua updatePlace): the drivers Booking.Plan lists for the place at
-- the usual most, the highest price among them and the slowest summon wait (SummonWait of each listed entry).
local function goldPlan(W, dest)
	local B = type(W.Booking) == "table" and W.Booking or nil
	if not (B and B.ON == true and has(B, "Plan")) then return nil end
	local ok, plan = pcall(B.Plan, dest, 100000) -- (10g: what the page asks up to while somebody there asks less)
	return ok and type(plan) == "table" and plan or nil
end

-- The page's model for a place with the page's own inputs; nil when it lists no driver (then it shows no card).
-- Second value: the price the page uses (the highest listed).
local function goldModel(W, st, dest)
	local plan = goldPlan(W, dest)
	local hi, slow
	for _, entry in ipairs(plan and plan.drivers or {}) do
		local p = num(entry.price) or 0
		if not hi or p > hi then hi = p end
		local wait = st.P.UI.SummonWait(entry)
		if not slow or wait > slow then slow = wait end
	end
	if not hi then return nil end
	return st.P.B.DialInfo({ dest = dest, price = hi }, hi, { wait = slow }), hi
end

local function goldWalks(info) return type(info) == "table" and type(info.own) == "table" and info.own.state == "walk" end

-- Made-up paths for a character whose flight map on this continent is unread: the start towns (Horde on Kalimdor,
-- Alliance on Eastern Kingdoms), else the two paths of this side nearest to where the character stands.
local START_PATHS = { H = { [1] = { 22, 23 } }, A = { [0] = { 2, 6 } } }
local function goldMadeUp(W, side, rc, x, y)
	local known = {}
	local fixed = START_PATHS[side] and START_PATHS[side][rc]
	if fixed then
		for _, id in ipairs(fixed) do known[id] = true end
		return known
	end
	local nodes = has(W.FLY, "TaxiData") and W.FLY.TaxiData().nodes or {}
	local near = {}
	for id, n in pairs(nodes) do
		if type(n) == "table" and n[2] == rc and type(n[5]) == "string" and n[5]:find(side, 1, true) and num(n[3]) and num(n[4]) then
			near[#near + 1] = { id = id, d = (n[3] - x) ^ 2 + (n[4] - y) ^ 2 }
		end
	end
	table.sort(near, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.id < b.id end)
	for i = 1, math.min(2, #near) do known[near[i].id] = true end
	return known
end

-- one more drawn page to read: prep shows it, read judges it a second later (Wuber draws the driver list on its own clock)
local function goldStage(st, id, prep, read) st.plan[#st.plan + 1] = { id = id, prep = prep, read = read } end

check({ id = "a270_time_gold",
	title = "Time is gold: fly to the nearest path you have, or summon: the numbers and the lines, nothing sent",
	maxWait = 30,
	run = function(W, st)
		local P, why = goldParts(W)
		if not P then st.why = why return true end
		local side = W.Faction()
		if side ~= "H" and side ~= "A" then st.why = "this character's side is not known yet" return true end
		local rc = W.WorldPos(W.MyPosition())
		if not rc then st.why = "no position on a map just now (a loading screen or an instance)" return true end
		local gap = P.FK.Gaps().perContinent[rc]
		st.P, st.side, st.real = P, side, gap ~= nil and gap.checked == true
		local char = W.Char()
		if not st.real then
			-- no flight map read on this continent yet: made-up paths (a start town or two), put back after
			keep(char, "fly")
			local _, rx, ry = W.WorldPos(W.MyPosition())
			char.fly = { side = side, known = goldMadeUp(W, side, rc, num(rx) or 0, num(ry) or 0), seen = { [0] = 1, [1] = 1 } }
		end
		for _, k in ipairs({ "timeValue", "timeValueSet", "advanced", "bookMaxGold" }) do keep(W.db, k) end
		W.db.advanced = true
		st.walk, st.known = goldPlaces(W, P, side)
		-- a made-up driver in Wuber's own list, at the town in question
		st.key = W.Key(GOLD_WHO)
		local old = W.drivers[st.key]
		st.dest = (st.walk or st.known or {}).name or ""
		W.drivers[st.key] = { key = st.key, name = GOLD_WHO, short = GOLD_WHO, addr = GOLD_WHO, dest = st.dest,
			state = "open", price = GOLD_PRICE, heard = has(W, "Now") and W.Now() or 0 }
		undo(function() W.drivers[st.key] = old end)
		undo(function() pcall(P.UI.Show, "home") end)
		P.UI.Toggle(true)
		st.plan, st.res, st.i = {}, {}, 1
		local walk, known = st.walk, st.known
		local function put(id, status, value) st.res[id] = { status = status, value = value } end
		local info = walk and goldModel(W, st, walk.name) or nil
		local tooSmall = walk and not goldWalks(info) and "the saving over a summon is too small, or no driver is listed, for the lines to say anything here" or nil
		local none = "no town to fly to first (see time_gold_own_way)"
		-- (3.0.0: gone, whatever the language: nothing on these pages weighs what time is worth)
		local function weighs(S0) return onScreen(S0, words(W, "Your time: %s an hour. Change it in Settings.")) or onScreen(S0, W.L["Worth it at your rate"]) or onScreen(S0, W.L["Costs more than the time it saves, at your rate"]) end

		-- the place page, in words
		if not walk or tooSmall then
			put("time_gold_place_page", "skip", tooSmall or none)
			put("time_gold_rates", "skip", tooSmall or none)
			put("time_gold_booking", "skip", tooSmall or none)
		else
			goldStage(st, "time_gold_place_page", function() st.dest = walk.name goldShow(W, st, "place", walk.name) end, function()
				local s, S0 = goldShow(W, st, "place", walk.name)
				local missing = {}
				if not goldWalks((goldModel(W, st, walk.name))) then
					return put("time_gold_place_page", "skip", ("the drivers listed for %s change the numbers: the page leaves the saving out"):format(walk.name))
				end
				if not goldShown(s) then missing[#missing + 1] = "the card is not shown" else
					if not onScreen(S0, words(W, "Saves at least %s")) then missing[#missing + 1] = '"' .. words(W, "Saves at least %s") .. '"' end
					local tip = type(s.gold.tip) == "string" and s.gold.tip or ""
					if not tip:find(has(W, "PlaceLabel") and W.PlaceLabel(walk.own.from) or walk.own.from, 1, true) then
						missing[#missing + 1] = "the path it flies to (" .. tostring(walk.own.from) .. ") in the card's tip"
					end
					if weighs(S0) then missing[#missing + 1] = "a page without the worth of time" end
				end
				put("time_gold_place_page", #missing == 0 and "pass" or "fail",
					("the place page for %s: %s"):format(walk.name, #missing == 0 and "the saving and the path are there" or "missing " .. table.concat(missing, ", ")))
			end)

			-- whatever an older Wuber saved as the worth of time, the card says the same: one drawn page per rate
			local wrong, seen, noCard, first = {}, {}, false, nil
			for n, rate in ipairs(GOLD_RATES) do
				goldStage(st, "time_gold_rates", function()
					W.db.timeValue, W.db.timeValueSet = rate, true
					goldShow(W, st, "place", walk.name)
				end, function()
					local s, S0 = goldShow(W, st, "place", walk.name)
					local i = goldModel(W, st, walk.name)
					if not goldWalks(i) then noCard = true end
					seen[#seen + 1] = W.Money(rate)
					if not goldShown(s) then wrong[#wrong + 1] = W.Money(rate) .. ": no card"
					else
						local said = {}
						for k, row in ipairs(type(s.gold.model) == "table" and s.gold.model.rows or {}) do said[k] = tostring(row.text) end
						said = table.concat(said, " / ")
						first = first or said
						if said ~= first then wrong[#wrong + 1] = W.Money(rate) .. ': the card says "' .. said .. '"' end
						if weighs(S0) then wrong[#wrong + 1] = W.Money(rate) .. ": the page speaks of what time is worth" end
					end
					if n == #GOLD_RATES and noCard then
						put("time_gold_rates", "skip", ("the drivers listed for %s change the numbers: the page leaves the saving out"):format(walk.name))
					elseif n == #GOLD_RATES then
						put("time_gold_rates", #wrong == 0 and "pass" or "fail",
							("%s an hour saved; %s"):format(table.concat(seen, ", "),
								#wrong == 0 and "the card says the same each time" or table.concat(wrong, "; ", 1, math.min(#wrong, 3))))
					end
				end)
			end

			-- the booking screen: the dial says the way on your own, and no card under it
			goldStage(st, "time_gold_booking", function()
				W.db.timeValue, W.db.timeValueSet = 100000, true
				goldShow(W, st, "confirm", st.key)
			end, function()
				local s, S0 = goldShow(W, st, "confirm", st.key)
				local missing = {}
				if not (type(s) == "table" and type(s.dial) == "table" and s.dial:IsShown()) then missing[#missing + 1] = "the dial" end
				if not onScreen(S0, W.L["On your own"]) then missing[#missing + 1] = '"' .. W.L["On your own"] .. '"' end
				if goldShown(s) or weighs(S0) then missing[#missing + 1] = "a page without the worth of time" end
				put("time_gold_booking", #missing == 0 and "pass" or "fail",
					("the booking screen for a driver at %s: %s"):format(walk.name, #missing == 0 and "the dial and the way on your own are there" or "missing " .. table.concat(missing, ", ")))
			end)
		end

		-- the flight map of this continent never read: it says to open one and claims no saving
		local far = (walk or known or {}).name
		local fly = char.fly
		if not (far and type(fly) == "table" and type(fly.seen) == "table") then
			put("time_gold_unread", "skip", "no town far enough to compare, or no flight map record to set aside")
		else
			local seenBefore = fly.seen
			undo(function() fly.seen = seenBefore end)
			goldStage(st, "time_gold_unread", function()
				st.dest = far
				fly.seen = {}
				goldShow(W, st, "place", far)
			end, function()
				local s, S0 = goldShow(W, st, "place", far)
				fly.seen = seenBefore
				local wrong = {}
				if not (goldShown(s) and onScreen(S0, W.L["Open a flight map here once and Wuber can compare flying with a summon."])) then wrong[#wrong + 1] = "does not say to open a flight map" end
				if onScreen(S0, words(W, "Saves at least %s")) or weighs(S0) then wrong[#wrong + 1] = "claims a saving it cannot know" end
				put("time_gold_unread", #wrong == 0 and "pass" or "fail",
					("the place page for %s with this continent's flight map unread: %s"):format(far, #wrong == 0 and "asks for a flight map, claims nothing" or table.concat(wrong, ", ")))
			end)
		end

		-- a town whose path the character has: no way "on your own" is claimed
		if not known then
			put("time_gold_known", "skip", "no town far enough whose flight path this character has")
		else
			goldStage(st, "time_gold_known", function() st.dest = known.name goldShow(W, st, "place", known.name) end, function()
				local _, S0 = goldShow(W, st, "place", known.name)
				local claims = {}
				for _, key in ipairs({ "On your own: fly to %s, %s, then ride at least %s.", "Saves at least %s" }) do
					if onScreen(S0, words(W, key)) then claims[#claims + 1] = '"' .. words(W, key) .. '"' end
				end
				put("time_gold_known", #claims == 0 and "pass" or "fail",
					("the place page for %s, a town the character can already fly to: %s"):format(known.name,
						#claims == 0 and "no way on your own is claimed" or "claims " .. table.concat(claims, ", ")))
			end)
		end
		st.at = now()
		return true
	end,
	step = function(W, st)
		if st.why then return true end
		local cur = st.plan[st.i]
		if not cur then return true end
		if not st.prepped then
			st.prepped = true
			local ok, err = pcall(cur.prep)
			if not ok then
				st.res[cur.id] = { status = "fail", value = "the check broke: " .. tostring(plain(err)) }
				st.i, st.prepped = st.i + 1, false
				return false
			end
			st.at = now()
			return false
		end
		if now() < st.at + 1 then return false end
		local ok, err = pcall(cur.read)
		if not ok then st.res[cur.id] = { status = "fail", value = "the check broke: " .. tostring(plain(err)) } end
		st.i, st.prepped = st.i + 1, false
		return st.plan[st.i] == nil
	end,
	judge = function(W, st, out)
		local function line(name, status, value) return verdict(out, name, status, value) end
		if st.why then
			for _, name in ipairs(GOLD_LINES) do line(name, "skip", st.why) end
			return line("time_is_gold", "skip", st.why)
		end
		local P = st.P
		local data = st.real and "this character's own flight paths" or "made-up flight paths (no flight map read on this continent yet)"
		local walk = st.walk

		-- the numbers, and never a path the character lacks
		local ok, err = pcall(function()
			if not walk then
				return line("time_gold_own_way", "skip", ("%s: no town on this continent where flying to a path first is the way (every path known, or all too near)"):format(data))
			end
			local own, bad = walk.own, {}
			local nodes = has(W.FLY, "TaxiData") and W.FLY.TaxiData().nodes or {}
			local haveFrom = false
			for id in pairs(nodes) do
				if P.FK.Is(id) and P.EX.PlaceOf(id) == own.from then haveFrom = true end
			end
			if not haveFrom then bad[#bad + 1] = "flies to " .. tostring(own.from) .. ", a path this character does not have" end
			if not (num(own.flight) and own.flight > 0 and num(own.ride) and own.ride >= 60 and own.ride % 60 == 0
				and num(own.total) and own.total % 60 == 0 and own.total < own.flight + own.ride + 60) then
				-- (the addon floors the ride and the total each to whole minutes, so the total can be up to a minute over flight + ride)
				bad[#bad + 1] = "numbers that do not add up (flight " .. tostring(own.flight) .. ", ride " .. tostring(own.ride) .. ", in all " .. tostring(own.total) .. ")"
			end
			for id in pairs(nodes) do
				if P.FK.Is(id) then
					local at = P.EX.PlaceOf(id)
					local other = at and W.OwnWay(at)
					if type(other) == "table" and other.state == "walk" then bad[#bad + 1] = "says to fly first to a town whose path the character has: " .. tostring(at) end
				end
			end
			line("time_gold_own_way", #bad == 0 and "pass" or "fail",
				("%s: to %s fly to %s (%s) then ride %s, in all at least %s%s"):format(data, walk.name, tostring(own.from), minutes(own.flight), minutes(own.ride),
					minutes(own.total), #bad == 0 and "" or "; " .. table.concat(bad, "; ", 1, math.min(#bad, 3))))
		end)
		if not ok then line("time_gold_own_way", "fail", "the check broke: " .. tostring(plain(err))) end

		for _, name in ipairs(GOLD_LINES) do
			local r = st.res[name]
			if name ~= "time_gold_own_way" then
				if r then line(name, r.status, r.value) else line(name, "skip", "this part did not get to run") end
			end
		end

		-- the whole of it, for the 2.7.0 report's one line
		local fails, passes = 0, 0
		for _, row in ipairs(out) do
			for _, name in ipairs(GOLD_LINES) do
				if row.name == name then
					if row.status == "look" then fails = fails + 1 elseif row.status == "pass" then passes = passes + 1 end
				end
			end
		end
		line("time_is_gold", fails > 0 and "fail" or (passes > 0 and "pass" or "skip"),
			("%s: %d of the time_gold_* lines pass, %d fail"):format(data, passes, fails))
	end })

---------------------------------------------------------------------------
-- Pay: remembered tip preset across rides (20% quick, 15% custom in Simple mode, back to No tip)
---------------------------------------------------------------------------

check({ id = "a270_remember_tip",
	title = "Pay: last tip preset is remembered and pre-selected on the next ride (put back after)",
	run = function(W, st)
		local UI = mod(W, "UI")
		if not (UI and type(W.db) == "table" and has(UI, "SetTipPct") and has(UI, "TipPct")
			and has(UI, "PayTotal") and has(UI, "Show") and has(UI, "Toggle") and has(UI, "RefreshNow")) then
			return "the Pay tip controls are not in this Wuber"
		end
		if W.ride ~= nil then return "a ride is already under way" end
		keep(W.db, "tipPct")
		keep(W.db, "advanced")
		keep(W, "ride")
		undo(function()
			if has(UI, "Show") then pcall(UI.Show, "home") end
			if has(UI, "RefreshNow") then pcall(UI.RefreshNow) end
		end)
		st.UI = UI
		return true
	end,
	judge = function(W, st, out)
		local UI = st.UI
		local function openRide(id, fare)
			W.ride = {
				id = id, state = "arrived", price = fare, fare = fare,
				dest = "Orgrimmar", driver = "Labtest Tip", driverKey = "labtesttip",
				payee = "Labtest Tip", payto = "Labtest Tip", summoner = "Labtest Tip",
				at = now(),
			}
			UI.Toggle(true)
			UI.Show("found")
			UI.RefreshNow()
			local s = UI.state and UI.state.screens and UI.state.screens.found or nil
			if s then s.payAt = 0 end -- (3.0.0: a page that has just come up takes no click for half a second; this check does not wait)
			return s
		end
		local function closeRide()
			W.ride = nil
			UI.Show("home")
			UI.RefreshNow()
		end
		local function dueNow()
			return UI.PayTotal(has(UI, "Ride") and UI.Ride() or W.ride)
		end
		local bad = {}
		W.db.advanced = true
		UI.SetTipPct(0)
		local s = openRide("labtip1", 5000)
		if not (s and s.tipKeys and s.tipKeys[3]) then
			return verdict(out, "pay_remember_tip", "fail", "no tip preset buttons on the Pay screen")
		end
		-- 1. Pick 20% on ride 1, reopen on ride 2 (80s fare -> 96s total)
		X.press(s.tipKeys[3])
		UI.RefreshNow()
		if W.db.tipPct ~= 20 then bad[#bad + 1] = "20% did not save (" .. tostring(W.db.tipPct) .. ")" end
		closeRide()
		s = openRide("labtip2", 8000)
		if UI.TipPct() ~= 20 or not (s and s.tipKeys[3] and s.tipKeys[3].on) or (s and s.tipKeys[1] and s.tipKeys[1].on) then
			bad[#bad + 1] = "20% not pre-selected on next ride"
		end
		if dueNow() ~= 9600 then bad[#bad + 1] = "80s + 20% expected 9600, got " .. tostring(dueNow()) end
		-- 2. Pick Custom 15% on ride 2, reopen on ride 3 in Simple mode (50s fare -> 58s total)
		X.press(s.tipKeys[4])
		UI.RefreshNow()
		local stop15
		s.payAt = 0
		for _, b in ipairs(s.tipStops or s.pick and s.pick.keys or {}) do if b.pct == 15 then stop15 = b end end
		if not stop15 then
			bad[#bad + 1] = "no 15% stop in Custom picker"
		else
			X.press(stop15)
			UI.RefreshNow()
			closeRide()
			W.db.advanced = false
			s = openRide("labtip3", 5000)
			if UI.TipPct() ~= 15 or not (s and s.tipKeys[4] and s.tipKeys[4]:IsShown() and s.tipKeys[4].on) then
				bad[#bad + 1] = "15% custom not pre-selected on next ride"
			end
			if dueNow() ~= 5800 then bad[#bad + 1] = "50s + 15% expected 5800, got " .. tostring(dueNow()) end
		end
		-- 3. Switch back to No tip (0%), reopen on ride 4 (50s fare -> 50s total)
		X.press(s.tipKeys[1])
		UI.RefreshNow()
		closeRide()
		s = openRide("labtip4", 5000)
		if UI.TipPct() ~= 0 or not (s and s.tipKeys[1] and s.tipKeys[1].on) then
			bad[#bad + 1] = "No tip not pre-selected on next ride"
		end
		if dueNow() ~= 5000 then bad[#bad + 1] = "50s + 0% expected 5000, got " .. tostring(dueNow()) end
		verdict(out, "pay_remember_tip", #bad == 0 and "pass" or "fail",
			#bad == 0 and "20% quick, 15% custom (in Simple mode) and No tip each stayed pre-selected across rides with matching totals"
				or table.concat(bad, "; "))
	end })

---------------------------------------------------------------------------
-- What this build cannot check by itself yet
---------------------------------------------------------------------------

check({ id = "a270_not_built",
	title = "2.7.0 parts with no check: what is not built, and the languages",
	run = function() return true end,
	judge = function(W, st, out)
		-- "not run" either way: the report says which, and no screen of it is judged here yet
		-- (time is gold has its own screen, a270_time_gold, which writes this line itself; a result is never overwritten by "not run")
		local mine = type(L.db) == "table" and type(L.db.look270) == "table" and L.db.look270[L.me] or nil
		if not (mine and mine.time_is_gold and mine.time_is_gold.status ~= "skip") then
			verdict(out, "time_is_gold", "skip",
				W.TIMEGOLD_ON == nil and "the time is gold lines are not in this Wuber"
					or "not run in this pass: the time is gold lines are checked by the screen a270_time_gold")
		end
		verdict(out, "crew_offer_summary", "skip", "no dry run for the crew offer summary line yet: it would whisper")
		local code = W.Locale and has(W.Locale, "Code") and W.Locale.Code() or "enUS"
		verdict(out, "languages", "skip", "Wuber loads one language at start (" .. tostring(code) .. " now): the other languages' fit is the language round's and the hosted checks'")
	end })

-- the 2.7.0 screens with translated words join the language round
if type(L.LANG_RUN) == "table" then
	for _, id in ipairs({ "flightmap_page", "flightmap_one", "flightmap_row" }) do
		L.LANG_RUN[#L.LANG_RUN + 1] = id
	end
end

---------------------------------------------------------------------------
-- A flight map the player opens: the game's list against Wuber's
---------------------------------------------------------------------------

local function judgeMap(e)
	local W = W_()
	if not W then return end
	local FM, why = flightParts(W)
	if not FM then
		record("fm_needed", "skip", why)
		return
	end
	local missing = {}
	for _, p in pairs(W.FlightKnown.Gaps().perContinent) do
		for _, id in ipairs(p.missing) do missing[id] = true end
	end
	local have, wrong, needed = 0, {}, 0
	for _ in pairs(missing) do needed = needed + 1 end
	for _, s in ipairs(e.nodes or {}) do
		if s.type == "CURRENT" or s.type == "REACHABLE" then
			have = have + 1
			if s.id and missing[s.id] then wrong[#wrong + 1] = s.name end
		end
	end
	for _, name in ipairs(e.compare and e.compare.missing or {}) do wrong[#wrong + 1] = name end
	local status = have == 0 and "skip" or (#wrong == 0 and "pass" or "fail")
	record("fm_needed", status, ("the game lists %d paths you have on this map; %d still needed; %s"):format(have, needed,
		#wrong == 0 and "none of yours is on the list" or "listed as needed or not saved: " .. table.concat(wrong, ", ", 1, math.min(#wrong, 5))))
	local word = status == "fail" and "needs a look (the report says what)"
		or status == "skip" and "nothing to compare on this map" or "fine"
	say(("Lab: flight map checked: %s. You can close the map."):format(word))
end

local judged
local function lastOpen()
	local t = L.db and L.db.taxi and L.db.taxi[L.me]
	local opens = t and t.opens
	return opens and opens[#opens] or nil
end

local function watchMap()
	local e = lastOpen()
	if not e or e.at == judged or (L.AutoRunning and L.AutoRunning()) then return end
	if not e.compare and L.Epoch() - e.at < 2 then return end -- (the facts and Wuber finish reading first)
	judged = e.at
	L.Safe("2.7.0 flight map", judgeMap, e)
end

L.OnLogin(function()
	local e = lastOpen()
	judged = e and e.at
	L.Every(1, watchMap)
end)
