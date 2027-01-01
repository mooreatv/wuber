-- 2.9.24: the hidden channel carries players of other realm types, whom no whisper of mine reaches. They stood in the list of a player
-- whose own type Wuber did not know, and every Mage of theirs did (a Mage's word named no type at all).
-- What must hold: they go by themselves, with nothing to answer; nobody who can be reached goes.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H
local CODE = { ["EU-PvE"] = "A", ["EU-PvP"] = "B", ["EU-RP"] = "C", ["US-RP"] = "H" }

-- one rider on server `mine`, whose game names no realm
local function rider(mine, pick)
	local w = T.newWorld({ seed = 1, realm = "" })
	local add, say = w.addClient, w.whisper
	function w.addClient(self, name, o)
		if name == T.TESTCHAR then
			o.prepare = function(env)
				local real = env.UnitGUID
				env.UnitGUID = function(u) if u == "player" then return "Player-" .. mine .. "-0A1B2C3D" end return real(u) end
			end
		end
		return add(self, name, o)
	end
	function w.whisper(self, client, target, text, how) -- (the game's answer comes after its way to the server and back)
		local p = self:player(target)
		if p and p.online then return say(self, client, target, text, how) end
		self:after(self:whisperDelay(), function() client:chatEvent("CHAT_MSG_SYSTEM", ("No player named '%s' is currently playing."):format(target)) end, client, "whisper bounce")
		return false
	end
	local r = T.rider(w, T.TESTCHAR, { faction = "Alliance", realm = "", money = 9000000, class = "WARRIOR" })
	T.settle(w)
	if pick then ok(r.W.SetRuleset(pick), "setup: picked") end
	return w, r
end
local function driver(w, r, name, rs, server)
	local f = { "Ratchet", "1413", "620", "380", "10000", "", "open", "1", "3", "A", "2.9.11", "", "0", "0", "", "1" }
	for i = 17, 32 do f[i] = "" end
	if rs then f[29], f[32] = CODE[rs], CODE[rs] .. server end
	w:inject(name, "D~1~" .. table.concat(f, "~"), "CHANNEL", r, "WUBER", r.W.CHANNEL)
end
local function listed(r, name) return r.W.drivers[r.W.Key(name)] ~= nil end
local function asked(w, name, kind)
	local n = 0
	for _, e in ipairs(T.msgs(w, kind or "Q", T.TESTCHAR, "WHISPER")) do if H.key(e.target) == H.key(name) then n = n + 1 end end
	return n
end

test("other worlds 2924: on a server of the built-in list the realm type is known unasked, told on, and leaves others out at once", function()
	local w, r = rider(6928)
	eq(r.W.Ruleset(), "US-RP")
	eq(r.W.RulesetSource(), "servers")
	eq(r.W.RulesetKnown(), "US-RP", "no guess")
	eq(r.W.RealmClaimTag(), "H6928", "said to the others")
	driver(w, r, "Far Driver", "EU-PvE", 6939)
	driver(w, r, "Near Driver", "US-RP", 7055)
	ok(not listed(r, "Far Driver"), "another realm type")
	ok(listed(r, "Near Driver"), "mine, on another server")
	T.clean(w)
end)

test("other worlds 2924: the player's own pick goes before the built-in list", function()
	local w, r = rider(6842, "EU-RP")
	eq(r.W.Ruleset(), "EU-RP", "the pick stands")
	eq(r.W.RulesetDoubt(), "EU-PvP", "but in doubt")
	driver(w, r, "Some Driver", "EU-PvP", 6950)
	ok(listed(r, "Some Driver"), "so it leaves nobody out")
	T.clean(w)
end)

test("other worlds 2924: with my type not known, drivers who name one are checked silently; who is out of reach goes, the others stay", function()
	local w, r = rider(7401)
	eq(r.W.Ruleset(), nil, "setup")
	w:addBot("Near Driver", { faction = "Alliance" })
	for _ = 1, 3 do
		driver(w, r, "Far Driver", "EU-PvE", 6939)
		driver(w, r, "Near Driver", "EU-RP", 7402)
		w:advance(20)
	end
	ok(not listed(r, "Far Driver"), "nobody of that name plays here")
	ok(listed(r, "Near Driver"), "can be reached")
	eq(asked(w, "Near Driver"), 1, "one question")
	T.clean(w)
end)
