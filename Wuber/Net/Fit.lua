-- Module: Net.Fit
-- Purpose: (2.9.9) says which driver is left out of my lists: one whose own D does not fit the version it names, or names none.
-- API: W.MisfitHides, NETK.{FIT_GAP,FIT_SAME,FIT_KEEP}
-- Internals: fit (every D that takes a row: Net.Beacons heardBeacon), unfit, tick (from Net.Inbox, every second), reset (tests)
-- Uses: Net.Base, Net.Beacons
-- Later: (none)
-- Events: listens (none); fires (none); sets Net.Beacons.anyUnfit
-- Standalone: no
-- Test: tests/v299/version_fit_test.lua
-- From: Net/Vig.lua (2.9.9)
--
-- Two pairs are judged, because neither can come from any release:
--   field 34 "1" beside a version from before 2.9.6. The D of those releases ends at field 33 or earlier, and what filled field 34
--   was in the same file as W.VERSION, so an update caught half way cannot mix the two. (From 2.9.6 to 4.2.0 it said that the
--   driver held a proof of a mark that is gone; nothing is sent there now. Field 33 is not judged: for some days copies existed
--   that sent it and still said 2.9.0.)
--   field 11 (the version) empty beside a field 26 or 27 (its number, its place on the channels; both new in 2.6.5). Every
--   release names itself in every D, a fixed text. Only W.Encode could take it out, by cutting every text to nothing: then the
--   state (field 7) is empty too. A version that is strange, cut or unknown is not "none": listed.
-- Both halves are read from one and the same message, never from the row, which may hold older words.
-- Left out is a driver whose newest D does not fit when an earlier one did not either: another message by its order number
-- (one without a number: by its text, and the same text again after NETK.FIT_SAME s), NETK.FIT_GAP s or more before, and none
-- that fits in between. Any D that fits, or that leaves a doubt, ends it at once, and so does an error here. Only the driver's
-- own D counts, under a name that can be nobody else's; not the community's channel, which crosses worlds, and not a D that
-- takes no row (the other faction, another server type, a fare below the lowest: somebody else of that name). My own ride
-- stays as it is. Nothing is saved, sent or said.

local _, W = ...
local Mod = W.Module("Net.Fit", { "Net.Base", "Net.Beacons" })
local BaseMod, BeaconsMod = W.Mod("Net.Base"), W.Mod("Net.Beacons")
local NETK, now = BaseMod.NETK, BaseMod.now

NETK.FIT_GAP = 20         -- (2.9.9) seconds between the first D that does not fit its version and one that counts as the second
NETK.FIT_SAME = 60        -- ... and, for one without an order number, as long as the same text may be the first one repeated
NETK.FIT_KEEP = 700       -- ... and how long the last of them counts (a row lives 660 s at most: it is gone before)

-- the releases it is certain for, by their exact text: each numbers its D (field 26), none has a field 34
local NO_FIELD_34 = {}
for ver in ("2.6.5 2.7.0 2.7.1 2.7.2 2.7.3 2.7.4 2.7.5 2.7.6 2.8.0 2.8.1 2.8.2 2.9.0 2.9.1 2.9.2 2.9.3 2.9.4 2.9.5"):gmatch("%S+") do NO_FIELD_34[ver] = true end
local unfit = {} -- key -> { n (order number), text (instead of one), first, at (when the first and the last one came), out }: only who sent such a D

local function number(v) return v ~= nil and v:find("^%d+$") ~= nil and (W.Int(v) or 0) > 0 end

local function misfits(f)
	if #f > 34 then return false end -- (more than those releases send: newer)
	local ver = f[11]
	if ver == "" then return (f[7] or "") ~= "" and (number(f[26]) or number(f[27])) end
	return f[34] == "1" and NO_FIELD_34[ver] == true and number(f[26])
end

function Mod.fit(key, addr, f, viaComm)
	local o = unfit[key]
	unfit[key] = nil -- (whatever happens below: listed)
	if not misfits(f) then return end
	if viaComm or not addr:find("^[A-Za-z]+ [A-Za-z]+$") then unfit[key] = o return end -- (perhaps somebody else of that name: no word either way)
	local n, t = number(f[26]) and W.Int(f[26]) or 0, now()
	local text = n == 0 and table.concat(f, "~") or nil
	if not o then
		o = { n = n, text = text, first = t }
	else
		local another = n > o.n
		if text then another = text ~= o.text or t - o.first >= NETK.FIT_SAME end
		if another and t - o.first >= NETK.FIT_GAP then o.out, BeaconsMod.anyUnfit = true, true end
	end
	o.at = t
	unfit[key] = o
end

-- Whether this driver is left out of what offers drivers to a rider. Asked by W.IsHidden, which every list asks.
function W.MisfitHides(key)
	key = W.Key(key)
	local o = unfit[key]
	if not (o and o.out and now() - o.at <= NETK.FIT_KEEP) then return false end
	local r = W.ride
	return not (type(r) == "table" and W.Key(r.driverKey) == key) -- (my ride goes on as it is until it is cleared)
end

-- The row lies where W.IsHidden says: among the drivers, or aside with the hidden ones.
local function settle(key)
	local from, to = W.hiddenDrivers, W.drivers
	if W.IsHidden(key) then from, to = to, from end
	local d = from[key]
	if not d then return end
	from[key] = nil
	if to == W.hiddenDrivers then to[key] = to[key] or d elseif not to[key] then BeaconsMod.list(key, d) end -- (2.9.15: asked like any other)
	W.DriversChanged()
end

function Mod.tick()
	for key, o in pairs(unfit) do
		if o.out then settle(key) end -- (my ride with them ended)
	end
end

function Mod.unfit() return unfit end
function Mod.reset() unfit = {} end
