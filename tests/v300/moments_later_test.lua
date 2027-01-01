-- A button that is a moment old: a card that went in the middle of a drag, a frame's colour
-- after another theme, and the food trade that was refused.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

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
