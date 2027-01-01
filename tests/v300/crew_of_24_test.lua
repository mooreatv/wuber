-- A crew of up to 24 (DR.CREW_MAX): clickers for several places. One message holds 8 names beside the captain's: who is in the group comes
-- first (CRW, all an older Wuber reads), the others follow in further messages (CRX) tied to that list by a number.
-- Loaded by tests/run.lua with its helper table T.
local T = ...
local test, eq, ok = T.test, T.eq, T.ok
local function key(name) return (name:lower():gsub("[%s%-]+", " ")) end

local function said(w, kind, from, chat)
	local out = {}
	for _, e in ipairs(w.addonLog) do
		if e.prefix == "WUBERT" and e.result == 0 and not e.dropped and e.from == from and e.chatType == (chat or "PARTY")
			and e.text:match("^([^~]*)") == kind then out[#out + 1] = e.text end
	end
	return out
end
local function helper(i) return "Helper " .. string.char(96 + i) .. "xyzuvwxyz" end

-- Ana (captain) with n helpers who are elsewhere, then Bea, who stands in her group and has Wuber
local function crew(n)
	local w = T.newWorld()
	local ana = w:addClient(T.ANA, { spot = "Orgrimmar", class = "WARLOCK" })
	local bea = w:addClient(T.BEA, { spot = "Orgrimmar", class = "WARLOCK" })
	w:group({ T.ANA, T.BEA })
	T.settle(w)
	local A, B = ana.W.Drive, bea.W.Drive
	for i = 1, n do ok(A.AddPlainHelper(helper(i)), "setup: helper " .. i) end
	ok(A.OfferCrew(T.BEA), "setup: the crew offer")
	w:advance(3)
	B.AnswerOffer(T.ANA, true)
	w:advance(25)
	return w, A, B
end

test("v300 crew of 24: who is in the group stands in the first message, and the other window has the whole list", function()
	local w, A, B = crew(20)
	eq(#A.char().crew, 21, "control: twenty helpers and Bea, added last")
	local lists, more = said(w, "CRW", T.ANA), said(w, "CRX", T.ANA)
	local first = lists[#lists]
	local names, no = first:match("^CRW~1~([^~]+)~(%d+)$")
	ok(names, "the list and its number: " .. first)
	ok(names:find("^Ana Smith:L,Bea Jones:L,"), "the captain, then who is here: " .. names)
	eq(select(2, names:gsub(":", "")), 9, "as many as an older Wuber reads")
	local mine = 0
	for _, t in ipairs(more) do if t:match("~(%d+)$") == no then mine = mine + 1 end end
	eq(mine, 2, "thirteen more names in two messages")
	for _, e in ipairs(w.addonLog) do ok(#e.text <= 250, "no message is too long") end
	eq(#B.char().crew, 21, "Bea: Ana and the twenty")
	for i = 1, 20 do ok(B.CrewEntry(key(helper(i))), "Bea knows helper " .. i) end
	eq(B.CrewEntry(key(helper(20))).app, false, "one without Wuber")
	-- somebody taken out is gone there as well
	A.RemoveCrew(helper(3))
	w:advance(15)
	eq(B.CrewEntry(key(helper(3))), nil, "taken out")
	eq(#B.char().crew, 20, "and only that one")
	T.clean(w)
end)

test("v300 crew of 24: further names count only for the list they belong to", function()
	local w, _, B = crew(1)
	local function hear(text) B.OnTeamAddon("WUBERT", text, "PARTY", T.ANA) end
	hear("CRW~1~Ana Smith:L,Bea Jones:L,Cal One:P~7")
	eq(#B.char().crew, 2, "Ana and Cal")
	hear("CRX~1~Dan Two:P,Cal One:P,Bea Jones:L~6")
	eq(#B.char().crew, 2, "of an older list: not taken")
	hear("CRX~1~Dan Two:P,Cal One:P,Bea Jones:L~7")
	eq(#B.char().crew, 3, "Dan as well; nobody twice, never herself")
	hear("CRW~1~Ana Smith:L,Bea Jones:L")
	eq(#B.char().crew, 1, "a new list replaces it all")
	hear("CRX~1~Dan Two:P~7")
	eq(#B.char().crew, 1, "and the late rest of the old one is left alone")
	T.clean(w)
end)

test("v300 crew of 24: a small crew's list goes out as before, and nobody is added over the limit", function()
	local w, A = crew(5)
	local lists = said(w, "CRW", T.ANA)
	ok(lists[#lists]:find("^CRW~1~[^~]+$"), "no number: " .. lists[#lists])
	eq(#said(w, "CRX", T.ANA), 0, "one message")
	for i = 6, 23 do ok(A.AddPlainHelper(helper(i)), "helper " .. i) end
	eq(#A.char().crew, A.CREW_MAX, "full")
	eq(A.AddPlainHelper(helper(24)), nil, "one more: no")
	T.clean(w)
end)
