-- Tests of the gold portal art (BALLER MODE, a gift) and that a summon never plays it. Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok, H, S = T.test, T.eq, T.ok, T.H, T.S

local MEDIA = T.dir .. "/../Wuber/Media"

local function tgaFull(t, idLen, kind, wd, ht)
	local off, want = 18 + idLen, wd * ht * 4
	if kind == 2 then return #t == off + want end
	if kind ~= 10 then return false end
	local len, pos, n = 0, off + 1, #t
	while len < want and pos <= n do
		local b = t:byte(pos)
		pos = pos + 1
		local run = b >= 128
		local cnt = (run and (b - 128) or b) + 1
		if run then
			if pos + 3 > n then return false end
			pos = pos + 4
		else
			local bytes = cnt * 4
			if pos + bytes - 1 > n then return false end
			pos = pos + bytes
		end
		len = len + cnt * 4
	end
	return len == want
end

local function tgaInfo(path)
	local t = T.readFile(path)
	if not t then return nil end
	local idLen, kind = t:byte(1), t:byte(3)
	local wd, ht, bpp, desc = t:byte(13) + t:byte(14) * 256, t:byte(15) + t:byte(16) * 256, t:byte(17), t:byte(18)
	return { w = wd, h = ht, bpp = bpp, kind = kind, size = #t, full = tgaFull(t, idLen, kind, wd, ht), alphaBits = desc % 16 }
end

local function pow2(x) return x >= 1 and math.floor(math.log(x) / math.log(2) + 0.5) == math.log(x) / math.log(2) end

test("gold media: *_gold sheets exist, 32-bit, power of two, same size as their violet twins", function()
	-- (2.6.5: the portal's opening and the arrival are the after-dark sheets tinted gold in the game, no file of their own)
	for violet, gold in pairs({ ["fx/portal_loop"] = "fx/portal_loop_gold", ["fx/runes"] = "fx/runes_gold" }) do
		local v, g = tgaInfo(MEDIA .. "/" .. violet .. ".tga"), tgaInfo(MEDIA .. "/" .. gold .. ".tga")
		ok(v and g, gold .. " exists")
		ok(g.kind == 2 or g.kind == 10, gold .. " true colour (uncompressed or RLE)")
		eq(g.bpp, 32, gold .. " 32-bit")
		eq(g.alphaBits, 8, gold .. " alpha bits")
		ok(g.full, gold .. " not truncated")
		ok(pow2(g.w) and pow2(g.h), gold .. " power of two")
		eq(g.w, v.w, gold .. " width = violet twin")
		eq(g.h, v.h, gold .. " height = violet twin")
	end
end)

test("new media: fold 64x32, dash 32x8, shield 64x64; 32-bit power of two", function()
	for name, want in pairs({ fold = { 64, 32 }, dash = { 32, 8 } }) do
		local g = tgaInfo(MEDIA .. "/" .. name .. ".tga")
		ok(g, name .. ".tga exists")
		ok(g.kind == 2 or g.kind == 10, name .. " true colour (uncompressed or RLE)")
		eq(g.bpp, 32, name .. " 32-bit")
		ok(g.full, name .. " not truncated")
		eq(g.w, want[1], name .. " width")
		eq(g.h, want[2], name .. " height")
		ok(pow2(g.w) and pow2(g.h), name .. " power of two")
	end
	local tokens = assert(io.open(T.dir .. "/../Wuber/Theme/Tokens.lua", "rb")):read("*a")
	local atlas = assert(loadstring("return " .. assert(tokens:match("T%.ATLAS%s*=%s*(%b{})"))))()
	local sc = atlas.shield
	ok(sc, "shield is in T.ATLAS")
	local ig = tgaInfo(MEDIA .. "/icons.tga")
	ok(ig and (ig.kind == 2 or ig.kind == 10) and ig.bpp == 32 and ig.full and pow2(ig.w) and pow2(ig.h), "icons.tga is valid 32-bit power of two")
	eq(math.floor((sc[2] - sc[1]) * ig.w + 0.5), 64, "shield width in atlas")
	eq(math.floor((sc[4] - sc[3]) * ig.h + 0.5), 64, "shield height in atlas")
end)

-- (2.6.5) the portal and arrival art are the after-dark sheets, white light tinted in the game: the founder's gold
-- twin is the same sheet tinted gold. The old names still ask for the moment, in gold or in violet.
local AFTER_DARK = {
	portal_open_gold = { "fx\\ad_summon_", "gold" }, 	arrival_gold = { "fx\\ad_arrival_", "gold" }, ["fx\\portal_open."] = { "fx\\ad_summon_", "violet" },
}
local function tintOf(o)
	local okC, r, _, b = pcall(o.GetVertexColor, o)
	if not okC or type(r) ~= "number" then return nil end
	if r > 0.9 and b < 0.4 then return "gold" end
	if b > 0.9 then return "violet" end
	return nil
end
local function textures(c, part)
	local n = 0
	local ad = AFTER_DARK[part]
	for _, o in ipairs(c.widgets) do
		local s = S[o]
		if s.otype == "Texture" and type(s.texture) == "string" then
			local path = s.texture:lower()
			if ad then
				if path:find(ad[1], 1, true) and tintOf(o) == ad[2] then n = n + 1 end
			elseif path:find(part, 1, true) then
				n = n + 1
			end
		end
	end
	return n
end

-- records what FX.Fullscreen is asked to play (the gold option resolved to its twin's name), passing it on
local function spy(FX)
	local seen, real = {}, FX.Fullscreen
	FX.Fullscreen = function(name, opts)
		seen[#seen + 1] = type(opts) == "table" and opts.gold and FX.Goldify(name, true) or name
		return real(name, opts)
	end
	return seen
end

-- counts math.random calls while fn runs
local function randoms(fn)
	local real, n = math.random, 0
	math.random = function(...) n = n + 1 return real(...) end
	local ok_, err = pcall(fn)
	math.random = real
	if not ok_ then error(err, 0) end
	return n
end

test("gold effects: FX knows them; the real effect loads only gold sheets", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local FX = r.W.FX
	for _, n in ipairs({ "portal_open_gold", "portal_loop_gold", "arrival_gold" }) do ok(FX.Has(n), n) end
	eq(FX.Goldify("portal_open", true), "portal_open_gold")
	eq(FX.Goldify("arrival", true), "arrival_gold")
	eq(FX.Goldify("arrival", false), "arrival")
	eq(FX.Goldify("paid", true), "paid", "only the portal effects have a gold twin")
	eq(textures(r, "portal_open_gold"), 0, "lazy: nothing set before the first play")
	FX.Fullscreen("portal_open_gold")
	w:advance(0.3)
	ok(textures(r, "portal_open_gold") > 0, "the gold flipbook is shown")
	ok(textures(r, "runes_gold") > 0, "the gold rune ring is shown")
	eq(textures(r, "fx\\portal_open."), 0, "no violet sheet in the gold effect")
	eq(textures(r, "fx\\runes."), 0, "no violet runes in the gold effect")
	T.clean(w)
end)

test("gold moments: a summon plays violet, whoever the driver is", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local FX = r.W.FX
	local seen = spy(FX)
	for _, key in ipairs({ "anita lift", "bob stone" }) do
		FX.OnRide({ id = key, state = "portal", driverKey = key })
		FX.OnRide({ id = key, state = "arrived", driverKey = key })
		w:advance(0.5)
	end
	eq(table.concat(seen, ","), "portal_open,arrival,portal_open,arrival")
	eq(textures(r, "_gold"), 0, "no gold art")
	T.clean(w)
end)

test("gold moments: gold costs the shared randoms violet did", function()
	local w = T.newWorld()
	local r = T.rider(w)
	T.settle(w)
	local FX = r.W.FX
	-- the gold twins draw exactly what the violet ones draw (the twins have the same particles;
	-- since 2.6.0 the flat arrival is its book alone, so it draws none)
	for _, n in ipairs({ "portal_open", "arrival" }) do
		local v = randoms(function() FX.Fullscreen(n) end)
		local g = randoms(function() FX.Fullscreen(n, { gold = true }) end)
		if n == "arrival" then
			eq(v, 0, "the flat arrival draws no particles")
		else
			ok(v > 0, n .. " draws particles")
		end
		eq(g, v, n .. ": gold draws as many randoms as violet")
	end
	T.clean(w)
end)

---------------------------------------------------------------------------
-- End to end: a real ride on the harness, the rider's Found screen ring (UI.Rider.Ride) and the
-- driver's own cast (Drive.Queue's DRIVE_RITUAL "c")
---------------------------------------------------------------------------

-- every FX.Fullscreen on a window: the moment's name, "(gold)" for the gold option, "+" when it played
local function playLog(c)
	local log, FX = {}, c.W.FX
	local real = FX.Fullscreen
	FX.Fullscreen = function(name, opts)
		local h = real(name, opts)
		log[#log + 1] = tostring(name) .. (type(opts) == "table" and opts.gold and "(gold)" or "") .. (h and "+" or "-")
		return h
	end
	return log
end

local function has(log, entry)
	for _, e in ipairs(log) do if e == entry then return true end end
	return false
end

-- A Wuber driver (a Warlock at Ratchet, two helpers without Wuber in the group) takes Tester's request,
-- casts on its button, the helpers click; Tester's window is open on the ride. opts.driver: the driver's
-- name; opts.realm: both windows' realm; opts.forge(r): runs on Tester's window once he is in the group.
local function goldRide(opts)
	opts = opts or {}
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local dn = opts.driver or T.ANITA
	local d = T.driver(w, dn)
	local r = T.rider(w)
	if opts.realm then d.realm, r.realm = opts.realm, opts.realm end
	w:addBot(T.BEA, { spot = "Ratchet" })
	w:addBot(T.CAL, { spot = "Ratchet" })
	w:group({ dn, T.BEA, T.CAL })
	T.settle(w)
	T.goOnline(d)
	local out = { w = w, d = d, r = r, dlog = playLog(d), rlog = playLog(r), phases = {} }
	d.W.Listen("DRIVE_RITUAL", function(_, phase) out.phases[#out.phases + 1] = phase end)
	T.requestVia(r, dn:lower())
	local forged = false
	for _ = 1, 15 do
		w:advance(2)
		local st = r.W.ride and r.W.ride.state
		if st == "portal" then break end
		if st == "ingroup" and opts.forge and not forged then forged = true opts.forge(r) end
		local p = d.W.Drive.Plan and d.W.Drive.Plan()
		if p and p.title and p.title:find("^Summon") then d:click(d.W.Drive.button) end
		if w.ritual and w.ritual.stage == "channel" then
			w:clickPortal(T.BEA)
			w:clickPortal(T.CAL)
		end
	end
	eq(r.W.ride and r.W.ride.state, "portal", "the summon is up on Tester's window")
	r.W.UI.Toggle(true)
	w:advance(3)
	local found = r.W.UI.state and r.W.UI.state.screens and r.W.UI.state.screens.found
	-- (3.0.0) the page's portal has one colour for its ring, its runes and its swirl: a founder's gold or the theme's own
	out.ringGold = found and found.portal and H.visible(found.portal) and found.portal.role == "founder"
	r:clickText("Accept summon")
	w:advance(5)
	ok(r.W.RIDE_RANK[r.W.ride.state] >= r.W.RIDE_RANK.arrived, "Tester arrived")
	return out
end

test("gold end to end: every driver's summon is violet everywhere; their own cast plays nothing", function()
	for _, who in ipairs({ T.ANITA, T.BOB }) do
		local o = goldRide({ driver = who })
		local w, d, r = o.w, o.d, o.r
		eq(r.W.ride.summonedBy, who:lower(), "the game named them in the summon box")
		ok(has(o.phases, "c"), who .. "'s window heard the cast")
		eq(#o.dlog, 0, "own cast: no screen effect (" .. table.concat(o.dlog, " ") .. ")")
		ok(has(o.rlog, "portal_open+") and has(o.rlog, "arrival+"), "the rider: violet portal and arrival (" .. table.concat(o.rlog, " ") .. ")")
		eq(o.ringGold, false, "the ring is violet")
		eq(textures(r, "_gold"), 0, "no gold art on the rider's window")
		eq(textures(d, "_gold"), 0, "nor on the driver's")
		T.clean(w)
	end
end)
