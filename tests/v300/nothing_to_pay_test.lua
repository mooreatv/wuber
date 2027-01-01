-- "Nothing to pay" in the player's own language. Loaded by tests/run.lua.
local T = ...
local test, eq, ok, H = T.test, T.eq, T.ok, T.H

test("v300 nothing to pay is said in the player's language, and stays English where W.Money goes into chat", function()
	local w = T.newWorld()
	w:setLocale("deDE")
	local r = T.rider(w, T.BEA)
	T.settle(w)
	local W = r.W
	eq(W.MoneyShown(0), "kostenlos", "on a screen")
	eq(W.MoneyShown(nil), "kostenlos", "nothing said")
	eq(W.MoneyShown(15000), W.Money(15000), "a fare reads as ever")
	eq(W.Money(0), "free", "in chat")
	eq(W.Mod("UI.Kit").money(0), "kostenlos", "what the pages use")
	T.clean(w)
end)
