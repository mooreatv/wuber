local T = ...
local test, eq, ok = T.test, T.eq, T.ok

test("r34 k: a badge over another player's plate sits in the background strata, under the Drive button's text", function()
	local w = T.newWorld()
	w:addBot(T.BOB, { spot = "Orgrimmar" })
	local r = T.rider(w)
	r.cvars.nameplateShowFriends = "1"
	T.settle(w)
	r.W.drivers[r.W.Key(T.BOB)] = { name = T.BOB, key = r.W.Key(T.BOB), dest = "Undercity", price = 10000, state = "open", team = 3, badge = "bolt", heard = r.W.Now() }
	r:showPlate(T.BOB)
	w:advance(2.5)
	local badge
	for _, f in ipairs(r:onPlate(T.BOB)) do if f.plateKind == "badge" then badge = f end end
	ok(badge, "a badge over the driver's plate")
	eq(badge:GetFrameStrata(), "BACKGROUND", "plate badges stay behind the buttons")
	T.clean(w)
end)
