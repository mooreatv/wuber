-- Mutation run guards for Wuber/Net/Outreach.lua, Portal.lua, Provider.lua, Update.lua, Flights.lua.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function setupClient(opts)
	local w = T.newWorld()
	local c = w:addClient("Ana Smith", opts or { spot = "Orgrimmar", class = "WARLOCK", faction = "Horde" })
	w:advance(2)
	return w, c, c.W
end

-- Net.Provider

-- guards Wuber/Net/Provider.lua:44 (cmp ==->~=: Driving returns provider when W.provider is table)
-- guards Wuber/Net/Provider.lua:45 (cmp ==->~=: Driving returns engine when W.engine is table)
-- guards Wuber/Net/Provider.lua:63 (return -> nil: WuberAPI.Accept forwards return value)
-- guards Wuber/Net/Provider.lua:68 (return -> nil: WuberAPI.Decline forwards return value)
-- guards Wuber/Net/Provider.lua:74 (return -> nil: WuberAPI.Status forwards return value)
-- guards Wuber/Net/Provider.lua:79 (return -> nil: WuberAPI.Beacon forwards return value)
-- guards Wuber/Net/Provider.lua:86 (return -> nil: WuberAPI.Drivers returns driver list copy)
-- guards Wuber/Net/Provider.lua:91 (return -> nil: WuberAPI.IsOnNetwork forwards return value)
-- guards Wuber/Net/Provider.lua:97 (return -> nil: WuberAPI.Queue forwards return value)
test("mutation b6 net: WuberAPI Driving and forwarding methods return underlying results", function()
	local w, c, W = setupClient()
	local API = c.env.WuberAPI
	local origProv, origEng = W.provider, W.engine
	W.provider, W.engine = nil, nil
	eq(API.Driving(), nil, "Driving nil when neither set")
	W.engine = {}
	eq(API.Driving(), "engine", "Driving engine when W.engine is table")
	W.provider = {}
	eq(API.Driving(), "provider", "Driving provider takes precedence")
	W.provider, W.engine = origProv, origEng

	local origAcc, origDec, origSt, origBea, origDrv, origNet, origQ =
		W.AcceptRequest, W.DeclineRequest, W.SendStage, W.SendBeacon, W.DriversSorted, W.OnNetwork, W.SendQueue
	W.AcceptRequest = function(id, eta, buyer, price) return "acc:" .. id end
	W.DeclineRequest = function(id, reason, buyer) return "dec:" .. reason end
	W.SendStage = function(id, stage, buyer) return "st:" .. stage end
	W.SendBeacon = function() return true end
	W.DriversSorted = function() return { { name = "Bea Jones", price = 5000 } } end
	W.OnNetwork = function() return true end
	W.SendQueue = function(id, pos, eta, buyer) return "q:" .. pos end

	eq(API.Accept("r1", "Buyer", 10, 5000), "acc:r1", "Accept forwards")
	eq(API.Decline("r1", "Buyer", "busy"), "dec:busy", "Decline forwards")
	eq(API.Status("r1", "Buyer", "invited"), "st:invited", "Status forwards")
	eq(API.Beacon(), true, "Beacon forwards")
	local list = API.Drivers()
	eq(type(list) == "table" and #list, 1, "Drivers returns list copy")
	eq(list[1].name, "Bea Jones", "Drivers entry copied")
	eq(API.IsOnNetwork(), true, "IsOnNetwork forwards")
	eq(API.Queue("r1", "Buyer", 2, 30), "q:2", "Queue forwards")

	W.AcceptRequest, W.DeclineRequest, W.SendStage, W.SendBeacon, W.DriversSorted, W.OnNetwork, W.SendQueue =
		origAcc, origDec, origSt, origBea, origDrv, origNet, origQ
	T.clean(w)
end)

-- Net.Update

-- guards Wuber/Net/Update.lua:108 (local value -> nil: busy UI nil)
-- guards Wuber/Net/Update.lua:109 (cmp ==->~=: busy ignores ToastShowing)
-- guards Wuber/Net/Update.lua:110 (swap and->or: busy ignores RideActive)
-- guards Wuber/Net/Update.lua:111 (local value -> nil: busy DR nil)
-- guards Wuber/Net/Update.lua:112 (cmp ==->~=: busy ignores DR.Busy)
-- guards Wuber/Net/Update.lua:113 (swap and->or: busy ignores W.incoming)
-- guards Wuber/Net/Update.lua:247 (local value -> nil: Why busy nil)
-- guards Wuber/Net/Update.lua:248 (cmp ==->~=: Why skips combat)
-- guards Wuber/Net/Update.lua:249 (cmp ==->~=: Why skips toast)
-- guards Wuber/Net/Update.lua:250 (cmp ==->~=: Why skips ride)
-- guards Wuber/Net/Update.lua:251 (cmp ==->~=: Why skips summoning)
-- (2.9.6: a version is believed up to one above this copy's in its first number)
local function NEXT(W) return (tonumber(W.VERSION:match("^%d+")) + 1) .. ".0.0" end

test("mutation b6 net: Update.Why names each busy reason holding back the notice", function()
	local w, c, W = setupClient({ spot = "Orgrimmar", class = "WARLOCK", faction = "Horde", version = "2.3.0" })
	W.InitDB()
	local Upd = W.Mod("Net.Update")
	W.db.newer = { ver = NEXT(W), at = c.env.time() }

	local origCombat, origToast, origRide, origBusy, origInc =
		W.InCombat, W.UI.ToastShowing, W.RideActive, W.Drive.Busy, W.incoming

	W.InCombat = function() return true end
	eq(Upd.Why(), "Update notice: not in combat.", "combat reason")
	W.InCombat = function() return false end

	W.UI.ToastShowing = function() return true end
	eq(Upd.Why(), "Update notice: waits for another message to close.", "toast reason")
	W.UI.ToastShowing = function() return false end

	W.RideActive = function() return true end
	eq(Upd.Why(), "Update notice: not during a ride.", "ride reason")
	W.RideActive = function() return false end

	W.Drive.Busy = function() return true end
	eq(Upd.Why(), "Update notice: not while you are summoning.", "driver busy reason")
	W.Drive.Busy = function() return false end

	W.incoming = { { id = "r1" } }
	eq(Upd.Why(), "Update notice: not while you are summoning.", "incoming summon reason")

	W.InCombat, W.UI.ToastShowing, W.RideActive, W.Drive.Busy, W.incoming =
		origCombat, origToast, origRide, origBusy, origInc
	T.clean(w)
end)

-- (2.9.19: a line in the own chat window, no toast)
-- guards Wuber/Net/Update.lua tryNotice (if cond negated: speaks while held back)
-- guards Wuber/Net/Update.lua tryNotice (drop statement: does not try again after being held back)
-- guards Wuber/Net/Update.lua tryNotice (return -> nil: returns nil when held back)
-- guards Wuber/Net/Update.lua tryNotice (drop statement: no line in the chat)
-- guards Wuber/Net/Update.lua tryNotice (drop statement: does not write down what was told, and when)
-- guards Wuber/Net/Update.lua tryNotice (drop statement: does not mark shown)
-- guards Wuber/Net/Update.lua tryNotice (return true->false: returns false on success)
test("mutation b6 net: Update.tryNotice tries again after being held back, then prints one line, writes it down and opens nothing", function()
	local w, c, W = setupClient({ spot = "Orgrimmar", class = "WARLOCK", faction = "Horde", version = "2.3.0" })
	W.InitDB()
	local Upd = W.Mod("Net.Update")
	W.db.newer = { ver = NEXT(W), at = c.env.time() }

	local told = c:toldOfNewer()
	local origOpen, origCombat = W.UI.OpenHelp, W.InCombat
	W.InCombat = function() return true end
	eq(Upd.tryNotice(), false, "returns false while held back")
	eq(Upd.shown(), false, "not marked shown while held back")
	eq(#told, 0, "nothing told")

	local opened = 0
	W.UI.OpenHelp = function() opened = opened + 1 end
	W.InCombat = function() return false end
	w:advance(Upd.U.RETRY + 1)
	eq(Upd.shown(), true, "retry timer fires tryNotice after RETRY")
	eq(#told, 1, "one line")
	eq(told[1] and told[1].kind, "chat", "in the own chat window")
	eq(told[1] and told[1].text, "Wuber " .. NEXT(W) .. " is out. Get it on CurseForge.", "its words")
	local last = W.db.newer.told
	eq(last and last.ver, NEXT(W), "written down: what")
	ok(last and math.abs(last.at - c.env.time()) < 30, "and when")
	eq(opened, 0, "it opens nothing by itself")

	W.UI.OpenHelp, W.InCombat = origOpen, origCombat
	T.clean(w)
end)

-- Net.Portal

-- guards Wuber/Net/Portal.lua:187 (swap or->and: Passphrase accepts empty id or nil riderKey)
-- guards Wuber/Net/Portal.lua:191 (return -> nil: Passphrase returns nil)
test("mutation b6 net: Passphrase requires non-empty id and riderKey and returns deterministic phrase", function()
	local w, _, W = setupClient()
	eq(W.Passphrase("", "ana smith"), nil, "empty id rejected")
	eq(W.Passphrase("r1", nil), nil, "nil riderKey rejected")
	local p1 = W.Passphrase("r1", "Ana Smith")
	local p2 = W.Passphrase("r1", "ana smith")
	ok(type(p1) == "string" and p1:match("^%S+ %S+$") ~= nil, "two-word passphrase returned")
	eq(p1, p2, "case-insensitive riderKey gives same phrase")
	T.clean(w)
end)

