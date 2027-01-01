-- Made-up data for the pictures and the tests of Explore (tests/gallery/screens/explore*.lua, tests/v3_explore/*_test.lua).
-- g: what a gallery declaration gets ({ W, env, data }).
local M = {}

local CREW = { "Ana Smith", "Bea Runner", "Cleo Walker", "Maximilian Stormbringer" }

-- the flight paths: known names of nodes, the continents counted
function M.flights(W, known, seen)
	local side, map = W.Faction() == "A" and "A" or "H", {}
	for id, n in pairs(W.TAXI.nodes) do
		if known == "all" or type(known) == "number" and id % known == 0 then map[id] = n[5]:find(side, 1, true) and true or nil end
	end
	W.Char().fly = { side = side, known = map, seen = seen or { [0] = 1, [1] = 1 } }
	W.db.explore = { opened = true }
end

-- open drivers to these places: { place, price }
function M.drivers(W, list)
	for i, d in ipairs(list) do
		local name = d[3] or CREW[(i - 1) % #CREW + 1]
		local key = name:gsub(" ", ""):lower() .. i
		W.drivers[key] = { key = key, name = name, short = name:match("^%S+"), addr = name, dest = d[1], state = "open", price = d[2], heard = W.Now() }
	end
end

M.PRICES = { { "Gadgetzan", 50000 }, { "Orgrimmar", 15000 }, { "Booty Bay", 125000 }, { "Light's Hope Chapel", 30000 }, { "Ratchet", 20000 } }

return M
