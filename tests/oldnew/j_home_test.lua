-- The same messages as main: what is asked by the buttons of Ride home that no ride is about: the raid's "Summon me" and
-- its Cancel, an order of Wuber Eats. Side by side: tests/lib/twin.lua. Loaded by tests/run.lua with its table T.
local T = ...
local X = dofile(T.dir .. "/lib/twin.lua")(T)
local P = dofile(T.dir .. "/oldnew/lib.lua")(T)
local ok, eq, H = T.ok, T.eq, T.H

-- how often a player asked whether a Mage delivers. When it goes changed in 3.0.0 (allowed.lua), so the scripts count it themselves
local function asks(w, name)
	local n = 0
	for _, e in ipairs(X.sent(w, name, "WUBER", "E")) do if e.text:find("^E~1~e1~a~") then n = n + 1 end end
	return n
end

X.same("a raider asks for a summon and takes it back by the buttons of Ride home", function(w)
	local LEAD, RAY = "Lea Dorn", "Ray Ash"
	w:addBot(LEAD, { spot = "Blackrock Mountain", class = "WARRIOR" })
	local cal = w:addClient(T.CAL, { spot = "Blackrock Mountain", class = "WARLOCK", shards = 20 })
	local ray = w:addClient(RAY, { spot = "Orgrimmar", class = "ROGUE", saved = { Wuber = { eatsCard = false } } }) -- (no Eats, so no ask for Mages: that one goes later in 3.0.0 and would move what follows)
	local names = { LEAD, T.CAL, RAY }
	for i = 1, 5 do
		local n = "Raider R" .. string.char(96 + i)
		w:addBot(n, { spot = "Blackrock Mountain", class = "WARRIOR" })
		names[#names + 1] = n
	end
	w:group(names)
	w:setAssist(T.CAL, true)
	T.settle(w)
	ok(cal.W.Drive.SetMode("raid"), "raid summons")
	ok(cal.W.Drive.RaidPick(T.CAL, true) ~= false, "picked")
	ok(cal.W.Drive.SetOpen(true), "started")
	P.idle(w, 10)
	P.look(ray)
	w:advance(3)
	local function asked() return #cal.W.Drive.RaidQueue() end
	P.answer(w, ray)
	P.clickWords(ray, "Summon me")
	w:advance(3)
	eq(asked(), 1, "on the list")
	-- (3.0.0: the page says it as soon as the answer comes, the old one with its next look, up to 27 s later: both sides wait the same time)
	local full = w.time + 30
	P.wait(w, 30, "the card says so", function() return P.sees(ray, "Cancel request") end)
	w:advance(full - w.time)
	P.clickWords(ray, "Cancel request")
	w:advance(3)
	eq(asked(), 0, "off the list")
	P.wait(w, 30, "the button is back", function() return P.sees(ray, "Summon me") end)
	P.clickWords(ray, "Summon me")
	w:advance(3)
	eq(asked(), 1, "and on it again")
end, "WUBERT.HI, WUBERT.RQ 2, WUBERT.RA", nil, {
	{ "the raid's Request a summon does nothing", "UI/Rider/Home.lua", "local ok, why = call(DRr.RaidAsk)", "local ok, why = true" },
})

local cardAfter -- seconds until main's card came