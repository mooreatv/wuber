-- Rider: Explore, the page the flight map.
local HERE = debug.getinfo(1, "S").source:match("^@(.*)gallery[/\\\\]screens") or "tests/"
local M = dofile(HERE .. "v3_explore/made_up.lua")

local function data(g)
	local W, d = g.W, g.data or {}
	W.Char().fly = nil
	if d.known then M.flights(W, d.known, d.seen) end
	M.drivers(W, d.drivers or M.PRICES)
end
local function column(g) return g.UI.state.screens.flightmap.column end
local function to(part)
	return function(g)
		local c = column(g)
		c.scroll:ScrollTo(part and c.body:GetTop() - g.UI.state.screens.flightmap[part]:GetTop() - 16 or c.scroll.max, true)
		g.wait(2)
	end
end

return {
	id = "explore",
	title = "Explore",
	side = "rider",
	files = { "UI/Rider/FlightMap.lua" },
	open = function(g) g.UI.Show("flightmap") g.wait(2) end,
	frame = function(g) return g.UI.state.screens.flightmap.frame end,
	data = data,
	views = { "folded" },
	words = { folded = 150 },
	states = {
		{ id = "map", title = "how far, and drivers open now", data = { known = 3 },
			shows = { "Explore", "Driver open now" } },
		{ id = "end", title = "the end of the page: nobody drives there now", data = { known = 3 }, after = to(),
			shows = { { "Got one of these already? Open the flight map there and it's ticked off.", part = true } } },
		{ id = "one", title = "one continent counted, nobody driving", data = { known = 4, seen = { [1] = 1 }, drivers = {} },
			shows = { "Explore", "%s: not counted yet", "No driver right now" } },
		{ id = "alone", title = "more of them learned", data = { known = 2 }, shows = { "Explore", "Driver open now" } },
		{ id = "nothing", title = "no flight map opened yet", data = {}, shows = { "Explore", "Open any flight map once." } },
		{ id = "complete", title = "every flight path learned", data = { known = "all" }, shows = { "All %d flight paths. Nice one!" } },
		{ id = "many", title = "a new character: every path still to learn", data = { known = 1000 }, after = to("openRow"), shows = { "Driver open now" } },
	},
}
