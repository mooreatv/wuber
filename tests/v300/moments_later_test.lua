-- A button that is a moment old: the Stowaway the player has walked away from, a card that went in the middle of a drag, a frame's colour
-- after another theme, and the food trade that was refused.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local L = dofile(T.dir .. "/ui/stow/lib.lua")(T)

test("v300 later: a Stowaway is picked up only while the player still stands with it", function()
	local w, c, S = L.load()
	L.spots(S, { { id = "c1", place = "Ratchet", kind = "town" }, { id = "c2", place = "Booty Bay", kind = "town" } })
	local real, here, opened = S.Here, true, 0
	S.Here = function(s) local out = real(s) if s.id == "c1" then out.here = here end return out end
	S.OpenStage = function() opened = opened + 1 return {} end
	local pick = c.W.Mod("UI.Stow.Card").Acts.pick
	here = false
	pick("c1") pick("c2")
	eq(opened, 0, "walked on, and one that is far away")
	here = true
	pick("c1")
	eq(opened, 1, "standing with it")
	T.clean(w)
end)

test("v300 later: a long word before a Stowaway's name leaves the name some room", function()
	local w, c, S = L.load()
	L.spots(S, { { id = "r", creature = "s8", rarity = "rare", place = "Gadgetzan", kind = "town" }, { id = "c2", place = "The Barrens" } })
	c.W.UI.Toggle(true) w:advance(5)
	ok(S.OpenShelf(), "the page") w:advance(1.5)
	local row
	for _, f in ipairs(c.widgets) do if type(f) == "table" and rawget(f, "nameWide") and f.wuberShown and f.wuberShown.rare and f:IsVisible() then row = f end end
	ok(row, "control: the rare one's row")
	row.wuberShown.rare = ("Ausgesprochen selten "):rep(6)
	row:Natural(220)
	ok(row.nameWide >= 40, "the name has " .. row.nameWide)
	T.clean(w)
end)

test("v300 later: a card that goes in the middle of a drag is not taken for one that is still being dragged", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR, { saved = { Wuber = { coach = true, sizeAsked = true, tipsOn = false } } })
	w:advance(15)
	local f = c.W.UI.Float("WuberTestCard", { near = "top", title = "Mine", width = 300, drag = true })
	local part = c.env.CreateFrame("Frame", nil, f.column.body)
	part:SetSize(200, 80) f.column:Add(part)
	f:Open() w:advance(1)
	ok(f:IsShown(), "control: open")
	f:GetScript("OnDragStart")(f, "LeftButton")
	ok(f.dragging, "control: in the hand")
	f:Hide() w:advance(1)
	eq(f.dragging, nil)
	T.clean(w)
end)

test("v300 later: a thin frame keeps how strong it is, and its own colour, with another theme", function()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR)
	T.settle(w)
	local Theme = c.W.Theme
	local f = c.env.CreateFrame("Frame", nil, c.env.UIParent)
	f:SetSize(50, 50) f:SetPoint("CENTER")
	local o = Theme.Outline(f, "accent", 1)
	local seen = {}
	for _, t in ipairs(o.parts) do
		local real = t.SetColorTexture
		t.SetColorTexture = function(self, r, g, b, a) seen[self] = { r, g, b, a } return real(self, r, g, b, a) end
	end
	local other
	for _, th in ipairs(Theme.THEMES or {}) do if th.id ~= Theme.ThemeId() then other = other or th.id end end
	local function change()
		seen = {}
		Theme.ApplyTheme(other or "teal", true) w:advance(0.5)
		ok(next(seen), "control: painted again")
	end
	o:SetColor("gold", 0.25)
	change()
	for _, t in ipairs(o.parts) do eq(seen[t][4], 0.25, "as faint as before") end
	o:SetColor({ 0.1, 0.2, 0.3 })
	change()
	for _, t in ipairs(o.parts) do eq(seen[t][1], 0.1, "its own colour") end
	T.clean(w)
end)
