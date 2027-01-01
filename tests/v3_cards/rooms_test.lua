-- Version 3, the small distances on cards and rows that were not those of the others: the early bird's and the Helper address card's room
-- over what stands under their words, the Stowaways row on Home, a fare over its signal bars. Loaded by tests/run.lua.
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok

local function near(a, b, what) ok(math.abs(a - b) < 0.6, ("%s: %.1f and %.1f"):format(what, a, b)) end
local function top(r) return r.b + r.h end

test("v3 cards: the early bird's card and the Helper's address keep the usual room under their words", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { screenW = 1365, screenH = 768, spot = "Orgrimmar" })
	w:advance(20)
	local W = c.W
	local want = W.Theme.Look("gap.big")
	W.UI.ShowHelperCopy()
	w:advance(2)
	local box = W.UI.HelperCopyBox()
	near(H.rect(box.head).b - top(H.rect(box.box)), want, "the address")
	box:Hide()
	W.drivers["mia runner"] = { key = "mia runner", name = "Mia Runner", dest = "Crossroads", price = 15000, state = "open", team = 3, seats = 4, mapID = 1413, x = 0.5, y = 0.5, heard = c.env.GetTime() }
	w:openTaxiMap(c, { { name = "Orgrimmar, Durotar", type = "CURRENT", x = 0.63, y = 0.56 }, { name = "Crossroads, The Barrens", type = "REACHABLE", cost = 60, x = 0.55, y = 0.46 } })
	w:advance(3)
	local bird = c.env.WuberBirdCard
	ok(bird and H.visible(bird), "control: the early bird is up")
	near(H.rect(bird.head).b - top(H.rect(bird.book)), want, "the early bird")
	T.clean(w)
end)
