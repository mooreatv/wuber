-- Guard and mutation tests for Reduce motion live refresh and FX.Effects arcane helpers.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local ANITA, ANA, TESTCHAR = T.ANITA, T.ANA, T.TESTCHAR

-- guards Wuber/FX/Moments.lua:171, Wuber/FX/Effects.lua:307, Wuber/FX/Effects.lua:382, Wuber/FX/Effects.lua:384, Wuber/FX/Effects.lua:387
test("guards2 b20 motion 1: SETTINGS reduceMotion refreshes live books, overlays hide on Light and Off, and Light keeps non-fullOnly moving", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, {})
	w:advance(5)
	local W = r.W
	local FX = W.FX
	local host = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	host:SetSize(200, 200)
	host:SetPoint("CENTER")
	host:Show()

	W.db.fx, W.db.reduceMotion = "full", false
	FX.Refresh()
	local fullBook = FX.Flipbook(host, "soulshard", 32)
	local overlayBook = FX.Flipbook(host, "wisp_swarm", 32)
	local lightOkBook = FX.Flipbook(host, "portal_loop", 32)
	w:advance(0.4)
	ok(fullBook.pos > 0, "full: fullOnly soulshard moves")
	ok(overlayBook.pos > 0 and overlayBook.tex:IsShown(), "full: overlay wisp_swarm moves and shows tex")
	ok(lightOkBook.pos > 0, "full: portal_loop moves")

	-- Switch Reduce motion on via SETTINGS event (Moments.lua:171) without calling FX.Refresh directly
	W.db.reduceMotion = true
	W.Fire("SETTINGS", "reduceMotion")
	eq(FX.Stats().live, 0, "SETTINGS reduceMotion stops all live books immediately")
	ok(not overlayBook.tex:IsShown(), "reduceMotion hides overlay texture")
	local pFull, pPortal = fullBook.pos, lightOkBook.pos
	w:advance(0.4)
	eq(fullBook.pos, pFull, "soulshard stays frozen under reduceMotion")
	eq(lightOkBook.pos, pPortal, "portal_loop stays frozen under reduceMotion")

	-- Switch Reduce motion off, set fx to Light: fullOnly & overlay stay still, overlay stays hidden, portal_loop moves
	W.db.reduceMotion = false
	W.db.fx = "light"
	W.Fire("SETTINGS", "reduceMotion")
	ok(not overlayBook.tex:IsShown(), "Light mode keeps overlay texture hidden")
	local pLight0, pPortal0 = fullBook.pos, lightOkBook.pos
	w:advance(0.4)
	eq(fullBook.pos, pLight0, "Light mode holds fullOnly book still")
	ok(lightOkBook.pos ~= pPortal0, "Light mode still animates non-fullOnly portal_loop")

	-- Back to Full: overlay texture re-appears and moves
	W.db.fx = "full"
	W.Fire("SETTINGS", "fx")
	ok(overlayBook.tex:IsShown(), "Full mode shows overlay texture again")
	T.clean(w)
end)

-- guards Wuber/FX/Effects.lua:111, Wuber/FX/Effects.lua:114, Wuber/FX/Effects.lua:116, Wuber/FX/Effects.lua:124, Wuber/FX/Effects.lua:129
test("guards2 b20 motion 2: TitleFirst, TitleForRung clamping, SheetInfo and BookInfo", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, {})
	local FX = r.W.FX
	eq(FX.TitleFirst("learner"), 0, "learner first frame")
	eq(FX.TitleFirst("missing"), nil, "unknown title id returns nil")

	eq(FX.TitleForRung(nil), nil, "nil rung returns nil")
	eq(FX.TitleForRung(0), "learner", "rung < 1 clamps to learner")
	eq(FX.TitleForRung(99), "owns_fleet", "rung > 16 clamps to top driver rank")
	eq(FX.TitleForRung(3.9), "black_cab", "fractional rung floors to 3")

	eq(FX.SheetInfo("no_such_sheet"), nil, "unknown sheet returns nil")
	local sh = FX.SheetInfo("soulshard")
	eq(sh and sh.cell, 64, "soulshard sheet cell")
	sh.cell = 999
	eq(FX.SheetInfo("soulshard").cell, 64, "SheetInfo returns a fresh copy")

	eq(FX.BookInfo("no_such_book"), nil, "unknown book returns nil")
	local bk = FX.BookInfo("wisp_swarm")
	eq(bk and bk.overlay, true, "wisp_swarm is marked overlay")
	eq(bk and bk.fullOnly, false, "wisp_swarm fullOnly is false")
	local bk2 = FX.BookInfo("summon_build")
	eq(bk2 and bk2.fullOnly, true, "summon_build is marked fullOnly")
	eq(bk2 and bk2.loop, false, "summon_build does not loop")
	T.clean(w)
end)

-- guards Wuber/FX/Effects.lua:684, Wuber/FX/Effects.lua:685 (FX.Tether and its checks left with the tether in 2.6.0)
test("guards2 b20 motion 3: FX.Clip", function()
	local w = T.newWorld()
	local r = T.rider(w, TESTCHAR, {})
	w:advance(5)
	local W = r.W
	local FX = W.FX
	W.db.fx, W.db.reduceMotion = "full", false
	FX.Refresh()

	local parent = r.env.CreateFrame("Frame", nil, r.env.UIParent)
	parent:SetSize(300, 100)
	parent:SetPoint("CENTER")
	parent:Show()

	local clip = FX.Clip(parent)
	eq(clip:IsMouseEnabled(), false, "FX.Clip disables mouse")
	eq(clip:DoesClipChildren(), true, "FX.Clip clips children")

	T.clean(w)
end)

-- guards Wuber/FX/Effects.lua:700, Wuber/FX/Effects.lua:710, Wuber/FX/Effects.lua:732, Wuber/FX/Effects.lua:734
test("guards2 b20 motion 4: FX.TitleEmblem SetTitle switching/hiding and FX.MyTitle needDriven", function()
	local w = T.newWorld({ realm = T.H.FOUNDER_REALM })
	local nClient = T.driver(w, ANITA, { spot = "Undercity" })
	w:advance(5)

	-- 0 rides: nil when needDriven = true, and learner when needDriven = false
	nClient.W.Drive.RankInfo = function() return { rung = 1, n = 0, title = "Learner" } end
	eq(nClient.W.FX.MyTitle(true), nil, "0 rides: no rider-side title")
	eq(nClient.W.FX.MyTitle(false), "learner", "needDriven=false gets learner")
	nClient.W.Drive.RankInfo = function() return { rung = 2, n = 5, title = "Cabbie" } end
	eq(nClient.W.FX.MyTitle(true), "cabbie", "verified rides give cabbie")

	local parent = nClient.env.CreateFrame("Frame", nil, nClient.env.UIParent)
	parent:SetSize(100, 100)
	parent:SetPoint("CENTER")
	parent:Show()
	local host = nClient.W.FX.TitleEmblem(parent, 30, 52)
	host:SetTitle("learner")
	ok(host:IsShown() and host.emblem ~= nil, "TitleEmblem shown for learner")
	eq(host.emblem.name, "title_learner", "initial book is title_learner")
	host:SetTitle("chauffeur")
	eq(host.emblem.name, "title_chauffeur", "SetTitle updates existing emblem book")
	host:SetTitle("bogus_id")
	ok(not host:IsShown(), "invalid title id hides TitleEmblem")
	T.clean(w)
end)
