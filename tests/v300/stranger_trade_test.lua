-- A trade that is not the fare's. The rider: somebody who is neither the driver nor of the crew opens a trade during the ride, and the
-- rider is warned. The driver: gold for something the driver gave is a sale, no part of the takings.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local S = dofile(T.dir .. "/v3_slots_riding/setup.lua")(T)
local P, Rides = S.P, S.Rides

local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end

for _, when in ipairs({ "waiting", "landed" }) do
	test("v300 stranger's trade: the rider is " .. when .. ": a stranger opens a trade, and the rider is told not to pay it", function()
		local w = T.newWorld({ tradeOrder = "real" })
		local d, r = P.driver(w), P.rider(w)
		T.settle(w)
		Rides.tradeWindow(r)
		P.open(w, d)
		d.W.Drive.SetOpt("autoTrade", false)
		P.knows(w, r, P.DRIVER)
		P.request(w, r, P.DRIVER)
		P.reach(w, r, "ingroup")
		w:advance(1)
		local spot = "Orgrimmar"
		if when == "landed" then
			P.cast(w, d, P.RIDER)
			P.portal(w, P.CLICK1, P.CLICK2)
			P.takeSummon(w, r)
			P.reach(w, r, "arrived")
			spot = "Ratchet"
		end
		if not r.W.UI.IsShown() then r.W.UI.Toggle(true) end
		r.W.UI.Show("found")
		local p = w:addBot("Eve Moss", { spot = spot, class = "MAGE" })
		w:placePlayer(p, spot)
		w:advance(1)
		ok(w:openTrade(p, r), "control: the trade opens")
		w:advance(1)
		local words = {}
		for _, t in ipairs(r:visibleTexts()) do words[#words + 1] = plain(t) end
		words = table.concat(words, " / ")
		ok(words:find("Eve isn't your driver or crew. Don't pay this trade", 1, true), "the warning: " .. words)
		eq(S.strip(r), nil, "nothing to type under a stranger's trade")
		if when == "landed" then eq(S.look(r).note, true, "and the note on the page") end
		T.clean(w)
	end)
end

test("v300 stranger's trade: gold for something the driver gave is a sale: no takings", function()
	local w = T.newWorld({ tradeOrder = "real" })
	local d, r = P.driver(w), P.rider(w)
	T.settle(w)
	P.open(w, d)
	d.W.Drive.SetOpt("autoTrade", false)
	for _, c in ipairs({ d, r }) do w:placePlayer(c.player, "Ratchet") end
	w:advance(1)
	d:setBag(5350, 20)
	local had = d.player.money
	ok(w:openTrade(d, r), "control: the trade opens")
	w:advance(0.5)
	w:tradeItem(d, 1, 5350, 20)
	w:advance(0.3)
	w:typeTradeMoney(r.player, 0, 50, 0)
	w:advance(0.3)
	w:tradeAccept(r.player)
	w:advance(0.3)
	w:tradeAccept(d)
	w:advance(3)
	eq(d.player.money - had, 5000, "control: the driver has the gold")
	eq((d.W.Drive.session or {}).copper or 0, 0, "the driver's takings")
	T.clean(w)
end)
