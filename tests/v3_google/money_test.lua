-- 3.0.0: gold and goods in the trade window, in the orders the real game gives.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

-- a rider who has landed beside the driver and owes 5g
local function landed(baller)
	local w = T.newWorld()
	local d = T.driver(w, T.ANITA, { spot = "Ratchet", money = 100000 })
	local r = T.rider(w, T.TESTCHAR, { spot = "Ratchet", money = 300000 })
	T.settle(w, 15)
	d.W.Drive.SetOpen(true)
	w:advance(0.5)
	local key = d.W.Key(T.TESTCHAR)
	d.W.Drive.customers[key] = { name = T.TESTCHAR, key = key, state = "arrived", price = 50000, since = d.env.GetTime() }
	r.W.ride = { id = "ride-money", owner = r.W.Key(T.TESTCHAR), driver = T.ANITA, driverKey = r.W.Key(T.ANITA), state = "arrived",
		dest = "Ratchet", from = "Orgrimmar", price = 50000, baller = baller, at = r.env.GetTime() }
	return w, d, r, key
end

test("google money: a healthstone first, then the fare in a trade that stays open a while: what is bought after it is no tip", function()
	local w, d, r = landed(true)
	ok(w:openTrade(d, r), "control: the first trade, without gold")
	w:tradeAccept(d)
	w:tradeAccept(r)
	w:advance(0.5)
	ok(w:openTrade(d, r), "control: the second straight after it")
	w:advance(4)
	w:tradeMoney(r, 50000)
	w:tradeAccept(d)
	w:tradeAccept(r)
	w:advance(1)
	eq(r.W.ride.paid, 50000, "the fare is paid")
	r.player.money = r.player.money - 50000
	r:fire("PLAYER_MONEY")
	w:advance(0.5)
	eq(r.W.ride.paid, 50000, "what was bought is not added to it")
	eq(r.W.ride.ballerPaid, nil, "and is no tip")
	T.clean(w)
end)

-- Recorded on the real client, 27 Dec: the purse can change in the same instant as the window closes, and before it. The first to accept
-- never reads (1, 1).
for _, first in ipairs({ "the rider", "the driver" }) do
	test("google money: the purse changes before the window closes, " .. first .. " accepted first: paid once on both sides", function()
		local w, d, r, key = landed()
		ok(w:openTrade(d, r), "control: a trade")
		w:advance(1)
		w:tradeMoney(r, 50000)
		w:advance(1)
		local a, b = r, d
		if first == "the driver" then a, b = d, r end
		a:fire("TRADE_ACCEPT_UPDATE", 1, 0)
		b:fire("TRADE_ACCEPT_UPDATE", 0, 1)
		b:fire("TRADE_ACCEPT_UPDATE", 1, 1)
		w:advance(0.2)
		d.player.trade, r.player.trade = nil, nil
		d.player.money, r.player.money = d.player.money + 50000, r.player.money - 50000
		for _, c in ipairs({ d, r }) do
			c:fire("PLAYER_MONEY")
			c:fire("TRADE_CLOSED")
			c:fire("TRADE_CLOSED")
			c:fire("UI_INFO_MESSAGE", 251, "Trade complete.")
		end
		w:advance(5)
		eq(r.W.ride.paid, 50000, "the rider's window")
		eq(d.W.Drive.customers[key].paid, 50000, "the driver's window")
		eq(d.W.Drive.session.copper, 50000, "once")
		T.clean(w)
	end)
end
