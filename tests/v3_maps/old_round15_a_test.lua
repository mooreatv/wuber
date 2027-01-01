-- Cases taken out of tests/round15_a.lua when version 3 was split up: they look at the screens of the part "maps" and nothing else,
-- so that part may change them with its screen. A case for a bug players had goes only when a new test catches the same bug.
local T = ...
local H, test, eq, ok, list = T.H, T.test, T.eq, T.ok, T.list
local S = H.state
local TESTCHAR, BOB = T.TESTCHAR, T.BOB

-- this client's fake lists (EU-PvE, the harness's ruleset); returns the restorer
local function fake(c, riders, drivers)
	local W = c.W
	local shipped = W.PIONEERS
	W.PIONEERS = { riders = { ["EU-PvE"] = riders or {} }, drivers = { ["EU-PvE"] = drivers or {} } }
	return function() W.PIONEERS = shipped end
end

-- a world map / OpenMap pin's tooltip lines (UI.Map.Pins' Tooltip, the pin not placed)
local function pinTip(c, key)
	local Pins = c.W.Mod("UI.Map.Pins")
	local pin = Pins.NewPin(c.env.UIParent)
	pin.key = key
	local gt = c.env.GameTooltip
	S[gt].tipLines = {}
	Pins.Tooltip(pin)
	local out = {}
	for _, l in ipairs(S[gt].tipLines or {}) do out[#out + 1] = type(l) == "table" and tostring(l.text or l[1]) or tostring(l) end
	return table.concat(out, "\n")
end

-- a rider (Wuber) with Bob driving (Net-only), the app open on Home; lists set before the window opens
local function riderWorld(riders, drivers, spot)
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local d = T.driver(w, BOB, { netOnly = true })
	local r = T.rider(w, TESTCHAR, { spot = spot })
	local restore = fake(r, riders, drivers)
	T.settle(w)
	T.goOnline(d)
	r.W.db.coach = true
	r.W.UI.Toggle(true)
	w:advance(3)
	return w, r, restore
end

test("r15 a: the world map pin's card has no Pioneer line (3.0.0: four lines at the most, the driver's page says it)", function()
	local w, r, restore = riderWorld({}, { BOB })
	local pt = pinTip(r, "bob stone")
	ok(#pt > 0 and not pt:find("Pioneer", 1, true), "a Pioneer driver: " .. pt)
	restore()
	restore = fake(r, { BOB }, {})
	pt = pinTip(r, "bob stone")
	ok(#pt > 0 and not pt:find("Pioneer", 1, true), "a Pioneer rider: " .. pt)
	restore()
	T.clean(w)
end)
