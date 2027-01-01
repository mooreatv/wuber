-- tests/net/no_favourites_test.lua: the addon treats no character differently from another. No name is built in, nobody's word counts
-- for more, and nobody can be given a mark. (Until 4.2.0 four named characters and holders of a signed code were.)
-- Run through tests/run.lua.
local T = ...
local test, ok, eq, H = T.test, T.ok, T.eq, T.H

test("no favourites: no character's name is built in, on any ruleset", function()
	local old = H.clientDefaults
	H.clientDefaults = { seeds = true } -- (seeds = true: the harness leaves W.SEEDS as shipped)
	local fine, err = pcall(function()
		local w = T.newWorld()
		local W = T.rider(w, "Rita Rider").W
		for rs, list in pairs(W.SEEDS) do eq(#list, 0, "starter names for " .. rs) end
		eq(W.AnyPioneers(), false, "Pioneers")
		T.clean(w)
	end)
	H.clientDefaults = old
	if not fine then error(err, 0) end
end)

test("no favourites: what favoured a character is gone from the addon", function()
	local w = T.newWorld()
	local W = T.rider(w, "Rita Rider").W
	for _, name in ipairs({ "CREATOR", "SEED_FOUNDERS", "IsFounder", "IsCreator", "AmFounder", "DirectoryNames", "TickAnnounce", "IsVig", "VigGold", "VigProof",
		"UnlockVig", "ProofCheck", "FounderSummon", "GoldSummon" }) do eq(W[name], nil, "W." .. name) end
	eq(W.modules["Core.Proof"], nil, "the signature check")
	T.clean(w)
end)

test("no favourites: a former founder's name is a driver like the others, found over the channel", function()
	local w = T.newWorld()
	local d, r = T.driver(w, "Anita Lift", { seeds = {} }), T.rider(w, "Rita Rider", { seeds = {} }) -- (no starter names, as shipped)
	T.settle(w)
	for _, c in ipairs({ d, r }) do c.W.SetRuleset("EU-PvE") end
	eq(#r.W.KnownDrivers(), 0, "a new rider has no name to ask first")
	T.goOnline(d)
	w:advance(5)
	ok(r.W.drivers["anita lift"], "the rider finds an open driver")
	ok(r.W.Prominence(r.W.drivers["anita lift"]) <= 0.7, "no brighter than anybody")
	T.clean(w)
end)

test("no favourites: nobody's word alone makes a newer version known", function()
	local w = T.newWorld()
	local W = T.rider(w, "Rita Rider").W
	T.settle(w)
	W.SetRuleset("EU-PvE")
	local major, minor = W.VERSION:match("^(%d+)%.(%d+)")
	local newer = major .. "." .. (tonumber(minor) + 1) .. ".0"
	W.HeardVersion("anita lift", newer)
	eq(W.NewerVersion(), nil, "one player")
	W.HeardVersion("bob stone", newer)
	ok(W.NewerVersion(), "two players")
	T.clean(w)
end)

test("no favourites: an older copy's proof is dropped in silence, and what it saved goes at login", function()
	local w = T.newWorld()
	local d = T.driver(w, "Bob Stone")
	local r = w:addClient("Rita Rider", { spot = "Orgrimmar", class = "MAGE",
		saved = { Wuber = { vig = true, vigProofs = { x = "1.a" }, vigKept = {}, directory = { y = {} } } } })
	T.settle(w)
	for _, k in ipairs({ "vig", "vigProofs", "vigKept", "directory" }) do eq(r.W.db[k], nil, "db." .. k) end
	T.goOnline(d)
	w:advance(5)
	ok(r.W.drivers["bob stone"], "setup: the driver is listed")
	w:inject("Bob Stone", "VG~1~2~123~1." .. ("a"):rep(58), "WHISPER", r) -- (what 2.9.6 to 4.2.0 sent)
	w:advance(5)
	ok(r.W.drivers["bob stone"], "and stays listed")
	T.clean(w)
end)
