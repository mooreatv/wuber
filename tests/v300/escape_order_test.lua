-- Two cards over each other: Escape closes the one on top, then the one under it, then the window, in whatever order they went before. And
-- food for a guild member is known as that also right after a login, before the game has its guild list.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function window()
	local w = T.newWorld()
	local c = T.rider(w, T.TESTCHAR)
	T.settle(w)
	c.W.UI.Toggle(true) w:advance(2)
	local list = c.env.UISpecialFrames
	local at for i, n in ipairs(list) do if n == "WuberFrame" then at = i end end
	ok(at, "control: Escape closes the window")
	return w, c, function() return c.env.UISpecialFrames[at] end, #list
end

test("v300 escape order: two cards of the window: Escape takes the top one first, and the window at last, whichever went first", function()
	for _, first in ipairs({ "top", "under" }) do
		local w, c, now, n = window()
		local Theme, win = c.W.Theme, c.env.WuberFrame
		local one, two = Theme.Sheet(win, 200, "One"), Theme.Sheet(win, 200, "Two")
		one:Open() w:advance(0.5)
		eq(now(), one:GetName())
		two:Open() w:advance(0.5)
		eq(now(), two:GetName(), first .. ": the top one has Escape")
		if first == "top" then two:Close(true) eq(now(), one:GetName(), "then the one under it") one:Close(true)
		else one:Close(true) eq(now(), two:GetName(), "the top one still has it") two:Close(true) end
		eq(now(), "WuberFrame", first .. ": and the window again")
		eq(#c.env.UISpecialFrames, n, "nothing added")
		T.clean(w)
	end
end)

test("v300 escape order: a card inside a card: the window has Escape again when the outer one went first", function()
	local w, c, now = window()
	local Theme, win = c.W.Theme, c.env.WuberFrame
	local one = Theme.Sheet(win, 300, "One")
	one:Open() w:advance(0.5)
	local two = Theme.Sheet(one.body, 100, "Two")
	two:Open() w:advance(0.5)
	eq(now(), two:GetName())
	one:Close(true) w:advance(0.5)
	two:Close(true) w:advance(0.5)
	eq(now(), "WuberFrame")
	T.clean(w)
end)
