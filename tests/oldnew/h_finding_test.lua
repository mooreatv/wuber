-- The same messages as main: how riders and drivers find each other. A bounty pinned until somebody serves it,
-- a driver who opens, changes the price and the place, pauses and closes, a Wuber Eats order.
-- Side by side: tests/lib/twin.lua. Loaded by tests/run.lua with its table T.
local T = ...
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ok, eq = T.ok, T.eq

X.same("a bounty pinned until a driver serves the place, booked, and one taken back", function(w)
	local d = P.driver(w, P.DRIVER, { spot = "Gadgetzan" })
	local r, r2 = P.rider(w), P.rider(w, P.RIDER2)
	T.settle(w)
	P.noEats(d, r, r2)
	P.look(r)
	P.look(r2)
	d.W.UI.Toggle(true)
	w:advance(10)
	ok(r.W.Bounty.Pin("Gadgetzan", 12500), "pinned")
	ok(r2.W.Bounty.Pin("Everlook", 14000), "pinned")
	P.idle(w, 320)
	eq(#d.W.Bounty.Demand() > 0, true, "the driver sees what riders want")
	ok(r2.W.Bounty.Cancel(), "taken back")
	w:advance(10)
	P.open(w, d)
	P.wait(w, 90, "served", function() return r.W.Bounty.Mine() == nil end)
	P.request(w, r, P.DRIVER)
	P.finish(w, d, r, 10000, 5)
	w:advance(10)
end, "W 5, D, R, A, S:paid")

X.same("a driver opens, changes the price, moves, pauses, goes on, closes, opens again, logs out", function(w)
	local d, r = P.driver(w), P.rider(w)
	local DR = d.W.Drive
	T.settle(w)
	P.look(r)
	P.open(w, d)
	P.knows(w, r, P.DRIVER)
	local function told(what, fn) P.wait(w, 150, "the rider hears: " .. what, function() return fn(r.W.drivers[P.key(P.DRIVER)]) end) end
	DR.SetPrice(13000)
	told("1g 30s", function(x) return x and x.price == 13000 end)
	local paused = w.time
	DR.SetPaused(true)
	told("paused", function(x) return x and x.state == "paused" end)
	P.idle(w, paused + 102.5 - w.time) -- (3.0.3: the rider hears of it sooner than main's; the driver goes on at the same moment in both)
	DR.SetPaused(false)
	told("open", function(x) return x and x.state == "open" end)
	for _, n in ipairs({ P.CLICK1, P.CLICK2, P.DRIVER }) do w:move(n, "Crossroads") end
	told("the Crossroads", function(x) return x and x.dest == "Crossroads" end)
	P.idle(w, 200)
	DR.SetOpen(false)
	told("closed", function(x) return not x or x.state ~= "open" end)
	P.idle(w, 30)
	DR.SetOpen(true)
	told("open again", function(x) return x and x.state == "open" end)
	w:closeClient(d, true)
	w:advance(60)
end, "D 6, D:paused, D:open 3, X, WUBERT.CFG 4, WUBERT.PAU 2")
