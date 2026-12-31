-- Group G, round fga (job 2611): A4 the realm name (research row D16).
-- Measured on build 71037 (since 20 Nov, four accounts): GetRealmName and GetNormalizedRealmName give "" and
-- UnitFullName's second value is the surname. A test that needs a realm gives the world (or a client) one.
-- A realm the game does not name is no ruleset (REC-02/03 stay open for a character that never saw a named realm).
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

local function make(w, name, opts)
	opts = opts or {}
	local warlock = opts.driver
	return w:addClient(name, { spot = warlock and "Ratchet" or "Orgrimmar", class = warlock and "WARLOCK" or "MAGE",
		money = 100000, realm = opts.realm, allowMissing = not T.HAVE_UI })
end

test("fga g: a client names no realm by default: GetRealmName and GetNormalizedRealmName give an empty string (build 71037)", function()
	local w = T.newWorld()
	local r = make(w, T.TESTCHAR)
	eq(r.env.GetRealmName(), "", "GetRealmName")
	eq(r.env.GetNormalizedRealmName(), "", "GetNormalizedRealmName")
	T.clean(w)
end)

test("fga g: UnitFullName gives the first name and the surname, not a realm", function()
	local w = T.newWorld()
	local r = make(w, T.TESTCHAR)
	local first, second = r.env.UnitFullName("player")
	local f, s = T.TESTCHAR:match("^(%S+)%s+(.+)$")
	eq(first, f, "the first name")
	eq(second, s, "the surname as the second value")
	ok(second ~= "Forever", "never the old fake 'Forever'")
	T.clean(w)
end)

test("fga g: a world's realm names every client's realm; a client's own realm wins; false gives nil", function()
	local w = T.newWorld({ realm = H.FOUNDER_REALM })
	local a = make(w, T.TESTCHAR)
	local b = make(w, T.ANITA, { realm = "CAMWOW US2 Realm 1 PvP" })
	local c = make(w, T.BOB, { realm = false })
	eq(a.env.GetRealmName(), H.FOUNDER_REALM, "the world's realm")
	eq(a.env.GetNormalizedRealmName(), "CAMWOWEU5Realm5PvE", "normalised: no spaces")
	eq(b.env.GetRealmName(), "CAMWOW US2 Realm 1 PvP", "the client's own")
	eq(c.env.GetRealmName(), nil, "false: nothing")
	eq(c.env.GetNormalizedRealmName(), nil, "false: nothing (normalised)")
	T.clean(w)
end)

-- the measured default: no realm named, nothing remembered
test("fga g: with no realm named there is no ruleset and there are no seed drivers", function()
	local w = T.newWorld()
	local r = make(w, T.TESTCHAR)
	T.settle(w)
	eq(r.W.Ruleset(), nil, "no ruleset from an empty realm or a surname")
	eq(#r.W.SeedList(), 0, "no seed drivers on an unknown ruleset")
	T.clean(w)
end)

-- a surname that reads like a realm must not make a ruleset (W.Ruleset reads UnitFullName's second value)
test("fga g: a surname is never read as a realm: an ordinary surname gives no ruleset", function()
	local w = T.newWorld()
	local r = make(w, "Pve Eu5")
	local _, second = r.env.UnitFullName("player")
	eq(second, "Eu5", "the surname")
	eq(r.W.RulesetOf(second), nil, "a surname alone names no region and ruleset")
	eq(r.W.Ruleset(), nil, "no ruleset")
	T.clean(w)
end)

-- guard: a named realm gives the ruleset and its seeds; the client's own realm wins over the world's
test("fga g: a named realm gives its ruleset and that ruleset's seed drivers", function()
	local w = T.newWorld({ realm = H.FOUNDER_REALM })
	local r = make(w, T.TESTCHAR)
	local us = make(w, T.BOB, { realm = "CAMWOW US2 Realm 1 PvP" })
	T.settle(w)
	eq(r.W.Ruleset(), "EU-PvE", "the world's realm")
	eq(r.W.SeedList()[1], H.STARTERS[1], "its seed drivers")
	eq(us.W.Ruleset(), "US-PvP", "the client's own realm wins")
	eq(#us.W.SeedList(), 0, "none there")
	T.clean(w)
end)
