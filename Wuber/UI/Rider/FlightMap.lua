-- Module: UI.Rider.FlightMap
-- Purpose: Explore: its page (the flight paths this character lacks and who can summon the player there), its
--   row at the bottom of the Ride page and of "Where to?". Nothing of it comes by itself at a flight map. Reads only: nothing is sent, nothing is clicked
--   for the player; a row opens the place page or the driver's page Wuber already has.
--   (3.0.0) Mod.Data says what is shown, Mod.Acts what a click does, the rest only draws. The row is also a block
--   (UI.Block): home/explore, where/explore_row.
-- API: Mod.Data, Mod.Acts, Mod.Scroller, W.UI.FlightMap, W.UI.FlightMap.State, W.UI.FlightMap.WhereSlot, W.UI.FlightMap.Build
-- Internals: summary, isNew, flightLine, rowData, pathItem, pageData,
--   buildRow, paintRow, rowHigh, buildGoal, paintGoals, buildPath, paintPath, buildNames, arrange, paint, rises
-- Uses: UI.Kit, Core.Places, Core.FlightKnown, Net.Explore
-- Later: UI.Rider.Home (the row's places), UI.Rider.Cards (what a flight path's row said of its driver), UI.Window (UI.Page, UI.AddPage), UI.Secure (UI.Picked), UI.Rider.Trips (Scrolling)
-- Events: listens OnLogin
-- Standalone: no
-- Test: tests/ui/rider/flightmap_test.lua
-- From: new in Wuber 2.7.0
--
-- Saved: W.db.flightMapCard (the switch "Explore", default on; until 3.0.0 also of a card beside the flight map); W.db.explore = { fresh, since, opened } for the
-- row's "New" tag; W.Char().fly.doneShown (all learned was shown).

local _, W = ...
local Mod = W.Module("UI.Rider.FlightMap", { "UI.Kit", "Core.Places", "Core.FlightKnown", "Net.Explore" })
local KitMod = W.Mod("UI.Kit")
local T = W.Theme
local Try = T.Try
local UI = W.UI
local N, S = W.Num, W.Str

local PAD = 14
local WIN_W = KitMod.WIN_W
local INNER = WIN_W - PAD * 2
local NEW_DAYS = 7
-- the game's continent numbers (W.TAXI) and their world maps, in the order the page lists them
local CONTINENTS = { { id = 1, map = 1414, name = "Kalimdor" }, { id = 0, map = 1415, name = "Eastern Kingdoms" } }

local FM = {}
UI.FlightMap = FM

local st = { rows = {}, shownDone = false }

local function safeScript(frame, script, fn)
	frame:SetScript(script, function(...)
		local ok, err = pcall(fn, ...)
		if not ok then W.Error("flight map", err) end
	end)
end

-- [data]
local function db() return W.db end

local function on()
	return W.FLIGHTMAP_ON == true and type(db()) == "table" and db().flightMapCard ~= false
end

local function continentName(c)
	local info = type(C_Map) == "table" and type(C_Map.GetMapInfo) == "function" and W.Plain(select(2, pcall(C_Map.GetMapInfo, c.map))) or nil
	return (type(info) == "table" and S(info.name)) or c.name
end

-- what the row and the page read: { total, known, checked = { continent rows }, unchecked = { ... }, complete }
local function summary()
	local g = W.FlightKnown.Gaps()
	local out = { total = g.total, known = g.known, checked = {}, unchecked = {} }
	for _, c in ipairs(CONTINENTS) do
		local p = g.perContinent[c.id]
		if p then
			local into = p.checked and out.checked or out.unchecked
			into[#into + 1] = { c = c, name = continentName(c), known = p.known, total = p.total, missing = p.missing }
		end
	end
	out.complete = out.total > 0 and out.known >= out.total and #out.unchecked == 0
	return out
end

-- What the row says, or nil when it has nothing to say: it is off, no continent is counted yet, or all learned was said once.
function FM.State()
	local s = on() and summary() or nil
	if not s or #s.checked == 0 then return nil end
	if s.complete then
		local f = W.Char().fly
		if f and f.doneShown and not st.shownDone then return nil end
	end
	return s
end

-- "New" on the row: a player who had Wuber before this, until the page was opened once, 7 days at most
local function isNew()
	local d = db()
	local e = type(d) == "table" and d.explore or nil
	if type(e) ~= "table" or e.fresh or e.opened then return false end
	local now = N(time and time()) or 0
	return now - (e.since or now) < NEW_DAYS * 86400
end

local function flightLine(s)
	if s.complete then return W.Lf("All %d flight paths. Nice one!", s.total) end
	local one, other = s.checked[1], s.unchecked[1]
	if other then
		return W.Lf("%s: %d of %d. %s: open a flight map there to count it.", one.name, one.known, one.total, other.name)
	end
	return W.Lf("%d of %d flight paths", s.known, s.total)
end

-- one missing flight path: { id, title, sub, price, place or key (what a click opens), driver, fare, dest, house (whom the
-- price is of), tipTitle, tip }
local function pathItem(id)
	local n = W.FLY.TaxiData().nodes[id]
	local town = W.Explore.PlaceOf(id)
	local e = W.Explore.For(id)
	local it = { id = id, title = town and W.PlaceLabel(town) or n[1] }
	it.tipTitle = it.title
	local tip, best = {}, e.drivers[1]
	if best then
		local d = best.d
		local who = S(d.short) or (S(d.name) and W.ShowName(S(d.name), "driver")) or ""
		it.sub = e.tier == 2 and W.Lf("%s, %d yards away", who, math.floor((best.yards or 0) + 0.5)) or W.Lf("with %s", who)
		local house = W.GuildRideWith(d) == true
		it.driver, it.fare, it.dest, it.house = d, house and 0 or N(d.price) or 0, d.dest, house -- (on the house: no fare was read here)
		it.price = it.house and W.L["On the house"] or KitMod.money(it.fare)
		tip[1] = it.sub .. " \194\183 " .. it.price
		if e.tier == 1 and best.byPlace and town then it.place = town else it.key = d.key end
	else
		local nobodyTip = W.L["Nobody summons there right now"]
		tip[1] = nobodyTip
	end
	local minutes, from = W.Explore.Floor(id)
	if minutes then
		tip[#tip + 1] = W.Lf("From %s, your nearest flight path: a ride of at least %d min", from, minutes)
	end
	it.tip = table.concat(tip, "\n")
	return it
end

-- The row on Home and on "Where to?": { label, words, newWord, isNew, done (all learned: said once) }
local function rowData()
	local s = FM.State()
	if not s then return nil end
	return { label = W.L["FLIGHT MAP"], words = flightLine(s), newWord = W.L["New"], isNew = isNew(), done = s.complete, state = s }
end

-- The page: { title, big, small, goals = { { id, title, count, share } }, note (the continent not counted), open, openTitle,
-- noneTitle, names, foot }. open: paths with a driver, best first; names: the rest, a name each.
local function pageData()
	local sum = summary()
	local d = { title = W.L["Explore"], goals = {}, open = {}, names = {} }
	for _, c in ipairs(sum.checked) do
		d.goals[#d.goals + 1] = { id = c.c.id, title = c.name, count = W.Lf("%d of %d", c.known, c.total), share = c.total > 0 and c.known / c.total or 0 }
		for _, id in ipairs(c.missing) do
			local it = pathItem(id)
			local into = (it.place or it.key) and d.open or d.names
			into[#into + 1] = it
		end
	end
	for i, it in ipairs(d.open) do it.first = i == 1 end
	local open, all = #d.open, #d.open + #d.names
	if sum.complete then
		d.big = W.Lf("All %d flight paths. Nice one!", sum.total)
	elseif #sum.checked > 0 then
		if all > 0 then d.small = W.Lf("%d to go \194\183 %d with a driver open now", all, open) end
		if sum.unchecked[1] then d.note = W.Lf("%s: not counted yet", sum.unchecked[1].name) end
	else
		local bigPara = W.L["Open any flight map once."] -- (Para: a part of the page that wraps and grows)
		local smallPara = W.L["Wuber then lists the flight paths this character still lacks, and who can summon you there."]
		d.big, d.small = bigPara, smallPara
	end
	d.complete = sum.complete
	d.openTitle, d.noneTitle = W.L["Driver open now"], W.L["No driver right now"]
	local footPara = W.L["Wuber counts your flight paths when you open a flight map. Nothing is sent."]
	local gotPara = W.L["Got one of these already? Open the flight map there and it's ticked off."]
	d.foot = all > 0 and footPara .. " " .. gotPara or footPara
	return d
end

-- Mod.Data(arg) -> "row", or the page (no arg)
function Mod.Data(arg)
	if arg == "row" then return rowData() end
	return pageData()
end

-- [acts]
local function mark(name, key)
	local d = W.db
	if type(d) ~= "table" then return end
	if type(d[name]) ~= "table" then d[name] = {} end
	d[name][key] = true
end

Mod.Acts = {
	open = function() UI.Show("flightmap") return true end,
	back = function() UI.Show("home") return true end,
	-- a flight path with a driver: the town's page, or that driver's (the player's own click: the page's button may be pressed at once,
	-- unless the driver's says something that the row did not). said: the town or the driver's key, or what
	-- the row said: { place, fare }, or Mod.Shown of UI.Rider.Cards.
	place = function(said)
		local town, fare = said, nil
		if type(said) == "table" then town, fare = said.place, said.fare end
		W.Mod("UI.Rider.Cards").OpenPlace(town, fare)
		return true
	end,
	driver = function(said)
		local key = said
		if type(said) == "table" then key = said.key end
		local d = UI.Driver(key)
		if d then
			local Cards = W.Mod("UI.Rider.Cards")
			return Cards.Acts.open(Cards.StillShown(type(said) == "table" and said or nil, d))
		end
		if UI.Picked then UI.Picked("request") end
		UI.Show("confirm", key)
		return true
	end,
	-- the page was opened: no "New" on the row any more
	opened = function()
		UI.state.manual = "flightmap"
		mark("explore", "opened")
		return true
	end,
	-- "all learned" was said
	told = function()
		st.shownDone = true
		local f = W.Char().fly
		if f then f.doneShown = true end
		return true
	end,
}

-- [draw]
-- Mod.Scroller(view) -> a page's column on glass (UI.Rider.Trips' soft edges), which says when more lies below. After each redraw
-- c:Redrawn(parts): the frames that go soft at its edges. c.sleeper = { portal, spot }: a portal that rests while it is out of view.
local function rouse(c)
	local s = c.sleeper
	local seen = s and s.portal and c:InView(s.spot) and true or false
	if not (s and s.portal) or s.awake == seen then return end
	s.awake = seen
	if seen then s.portal:Play() else s.portal:Stop() end
end
function Mod.Scroller(view)
	local c = W.Mod("UI.Rider.Trips").Scrolling(view, { scroll = true, cue = true })
	local soften = c.onScroll
	function c.onScroll(...)
		soften(...)
		rouse(c)
	end
	function c.Redrawn(self, parts)
		self:Layout()
		for i = 1, math.max(#parts, #self.soft) do self.soft[i] = parts[i] end
		self:Soften()
		rouse(self)
	end
	return c
end

local function washed(f, radius)
	-- ("late": no pictures before the first hover. The game takes no strength for a picture while its window fades in, so one made or
	-- shown then stays solid, and hides the words: it waits until the fade is over)
	f.wash = T.Rounded(f, T.ROW.clear, radius, "BACKGROUND", 0, nil, "late")
	local function paint() f.wash:SetColor("white", f.washOn and 0.06 or 0) end
	local function wash(on)
		f.washOn = on
		if on and T.Fades(f) then T.AfterFade(f, f.wash, paint) else paint() end
	end
	f:HookScript("OnEnter", function() wash(true) end)
	f:HookScript("OnLeave", function() wash(false) end)
	f:HookScript("OnHide", function() wash(false) end)
end

---------------------------------------------------------------------------
-- The row on Home and on "Where to?"
---------------------------------------------------------------------------

-- (3.0.0) its side room, picture and gap are T.ItemRow's (T.ROW, by the look): its parts stand under those of the rows above it
local ROW = { top = 7, edge = 5, under = 2, chevron = 12, line = 6 } -- (no taller than the row of 2.9.5: an empty Ride page has room for that, not more)

-- how tall the row is with words this tall; compact: the words alone
local function rowHigh(words, compact)
	if compact then return math.ceil(ROW.line + words + ROW.line) end
	return math.ceil(math.max(T.ROW.disc + 2 * ROW.edge, ROW.top + T.DrawnSize("caption") + 4 + words + ROW.top))
end

local function buildRow(parent)
	local r = CreateFrame("Button", nil, parent)
	r:SetSize(INNER, 56)
	r:RegisterForClicks("LeftButtonUp")
	T.Surface(r, "plain")
	washed(r, 14)
	r.disc = T.Circle(r, T.ROW.disc, "accent", "ARTWORK")
	r.pin = T.Icon(r, "pin", 16, "accent", "OVERLAY")
	r.pin:SetPoint("CENTER", r.disc, "CENTER")
	r.label = T.Text(r, "caption", "quiet", "LEFT", "bold")
	r.tag = T.Text(r, "caption", "link", "LEFT", "bold")
	r.tag:SetPoint("LEFT", r.label, "RIGHT", 8, 0)
	r.line = T.Text(r, "sub", "white", "LEFT", "medium")
	r.chevron = T.Icon(r, "chevron", ROW.chevron, "offText", "ARTWORK")
	T.Press(r)
	safeScript(r, "OnClick", function() UI.Act(Mod, "open") end)
	function r.Fit(self, width)
		local x = T.ROW.pad + T.ROW.disc + T.ROW.gap
		local words = T.FitPart(self.line, width - x - T.ROW.gap - ROW.chevron - T.ROW.pad)
		local high = rowHigh(words, self.compact)
		local top = self.compact and ROW.line or math.floor((high - T.DrawnSize("caption") - 4 - words) / 2)
		T.PlaceOnce(self.label, "TOPLEFT", self, "TOPLEFT", x, -top)
		T.PlaceOnce(self.line, "TOPLEFT", self, "TOPLEFT", x, -(self.compact and top or top + T.DrawnSize("caption") + 4))
		T.PlaceOnce(self.chevron, "RIGHT", self, "RIGHT", -T.ROW.pad, 0)
		T.PlaceOnce(self.disc, "CENTER", self, "LEFT", T.ROW.pad + T.ROW.disc / 2, 0)
		self:SetSize(width, high)
		self.words = words
		return high
	end
	T.Tip(r, W.L["Explore"])
	return r
end

local function paintRow(r, d, compact, maybe)
	r.compact = compact and true or false
	-- (the row's label is as wide as its words)
	r.label:SetText(d.label)
	r.tag:SetText(d.newWord)
	r.label:SetShown(not compact)
	r.tag:SetShown(d.isNew and not compact)
	r.line:SetText(d.words)
	local pin = not compact
	r.disc:SetShown(pin)
	r.disc:SetVertexColor(T.RGB("accent", 0.18))
	r.pin:SetShown(pin)
	local h = r:Fit(r.wide or INNER)
	if d.done and not maybe then UI.Act(Mod, "told") end -- (maybe: whether it has room is seen only now)
	return h
end

local function rowFor(key, parent)
	local r = st.rows[key]
	if not r or r:GetParent() ~= parent then
		if r then r:Hide() end
		r = buildRow(parent)
		st.rows[key] = r
	end
	return r
end

local function hideRow(key)
	local r = st.rows[key]
	if r then r:Hide() end
end

---------------------------------------------------------------------------
-- The bottom of "Where to?": the row
---------------------------------------------------------------------------

-- Explore at the bottom of "Where to?": `gap` over the part under it (`above`), or over the page's end (nil). `lowest` is the last thing
-- the page says of a summon: with no room under that, the row drops its label and keeps its line, with no room for that either
-- nothing stands there. Text is never cut or covered. -> what stands there, or nil
function FM.WhereSlot(parent, above, lowest, gap)
	local shown = nil
	W.Safe("flight map", function()
		local s = Mod.Data("row")
		local function fits(f)
			f:ClearAllPoints()
			f:SetPoint("BOTTOM", above or parent, above and "TOP" or "BOTTOM", 0, gap or 6)
			f:Show()
			local top, bottom = N(f:GetTop()), lowest and N(lowest:GetBottom())
			return not (top and bottom) or top <= bottom - 2
		end
		local r = s and rowFor("where", parent)
		for _, compact in ipairs(r and { false, true } or {}) do
			paintRow(r, s, compact, true)
			if fits(r) then
				shown = r
				if s.done then UI.Act(Mod, "told") end
				break
			end
		end
		if not shown then hideRow("where") end
	end)
	return shown
end


---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------

local PATH = { disc = 32, face = 40, gap = 10, air = 5, under = 2, chevron = 12, name = 6, bar = 5 }
local TOP = { ring = 150, icon = 84 }

-- The page begins with the portal
local function buildTop(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetHeight(TOP.ring)
	f.portal = W.FX.Portal(f, TOP.ring, { ring = true })
	if f.portal then f.portal:SetPoint("CENTER", f, "CENTER") end
	f.over = CreateFrame("Frame", nil, f)
	f.over:SetAllPoints(f)
	f.over:SetFrameLevel(f:GetFrameLevel() + 6)
	f.icon = T.Icon(f.over, "ms_pin", TOP.icon, { 1, 1, 1 }, "OVERLAY")
	f.icon:SetPoint("CENTER", f, "CENTER")
	return f
end

-- A continent: its name, how many of its flight paths, and a line that fills
local function buildGoal(parent)
	local f = CreateFrame("Frame", nil, parent)
	local c = T.Column(f, { pad = 0, gap = PATH.name })
	f.title, f.count = T.Text(c.body, "body", "white", "LEFT", "bold"), T.Text(c.body, "sub", "quiet", "RIGHT", "medium")
	c:Row({ f.title, f.count }, { fill = f.title })
	f.bar = c:Add(T.Bar(c.body, INNER, PATH.bar, "accent"))
	return f
end
local GOAL_FIELDS = { "title", "count", "share" }
local function paintGoals(goals, list)
	for i, f in ipairs(goals) do
		local it = list[i]
		f:SetShown(it ~= nil)
		if it and T.Changed(f, it, GOAL_FIELDS) then
			f.title:SetText(it.title)
			f.count:SetText(it.count)
			f.bar:SetValue(it.share, T.MayMove(f) ~= "off")
		end
	end
end

-- A flight path: a line on the glass, no card. Where, who, the fare.
local PATH_FIELDS = { "title", "sub", "price", "place", "key", "first", "tipTitle", "tip", "fare", "dest", "house" }
local function buildPath(host)
	local r = CreateFrame("Button", nil, host)
	r:RegisterForClicks("LeftButtonUp")
	r.line = T.Line(r, "white", 0.1)
	r.line:SetHeight(1)
	r.line:SetPoint("BOTTOMLEFT", r, "TOPLEFT", PATH.face + PATH.gap, 2) -- (in the middle of the list's gap)
	r.line:SetPoint("BOTTOMRIGHT", r, "TOPRIGHT", 0, 2)
	washed(r, 12)
	r.disc = T.Circle(r, PATH.disc, "accent", "ARTWORK")
	r.disc:SetPoint("CENTER", r, "LEFT", PATH.face / 2, 0)
	r.pin = T.Icon(r, "pin", 16, "accent", "OVERLAY")
	r.pin:SetPoint("CENTER", r.disc, "CENTER")
	r.title, r.sub = T.Text(r, "body", "white", "LEFT", "bold"), T.Text(r, "sub", "quiet", "LEFT", "regular")
	r.price = T.Text(r, "body", "fare", "RIGHT", "bold")
	r.price:SetPoint("RIGHT", r, "RIGHT", -(PATH.chevron + PATH.gap), 0)
	r.chevron = T.Icon(r, "chevron", PATH.chevron, "offText", "ARTWORK")
	r.chevron:SetPoint("RIGHT", r, "RIGHT", 0, 0)
	local function shut(self) local it = self.wuberShown return not (it and (it.place or it.key)) end
	T.Press(r, { inactive = shut })
	safeScript(r, "OnClick", function(self)
		local it = self.wuberShown
		if shut(self) then return end
		if it.place then UI.Act(Mod, "place", it) else UI.Act(Mod, "driver", self.said or it.key) end
	end)
	T.Tip(r, function(self) return self.wuberShown and self.wuberShown.tipTitle end, function(self) return self.wuberShown.tip end)
	function r.Natural(self, width)
		local it = self.wuberShown
		local side = it.price and PATH.chevron + 2 * PATH.gap + math.ceil(T.FitWidth(self.price, it.price)) or 0
		local room = math.max(60, width - PATH.face - PATH.gap - side)
		self.titleHigh = T.FitPart(self.title, room)
		self.wordsHigh = self.titleHigh + PATH.under + T.FitPart(self.sub, room)
		return math.ceil(math.max(PATH.face, self.wordsHigh) + 2 * PATH.air)
	end
	function r.Fit(self, width)
		local high = math.max(self:Natural(width), self.rowHigh or 0)
		local top = math.floor((high - self.wordsHigh) / 2)
		T.PlaceOnce(self.title, "TOPLEFT", self, "TOPLEFT", PATH.face + PATH.gap, -top)
		T.PlaceOnce(self.sub, "TOPLEFT", self, "TOPLEFT", PATH.face + PATH.gap, -(top + self.titleHigh + PATH.under))
		self:SetSize(width, high)
		return high
	end
	return r
end
local function paintPath(r, it)
	r.said = it.key and W.Mod("UI.Rider.Cards").Shown(r.said, it.driver) or nil
	r.line:SetShown(not it.first)
	r.title:SetText(it.title)
	r.sub:SetText(it.sub or "")
	r.price:SetText(it.price or "")
	r.chevron:SetShown(it.place ~= nil or it.key ~= nil)
	r.disc:SetVertexColor(T.RGB("accent", 0.18))
end
local function buildPaths(parent)
	local l = T.List(parent, { scroll = false, gap = "gap.small", fields = PATH_FIELDS, build = buildPath, paint = paintPath })
	l.rows = {}
	local set, fit = l.Set, l.Fit
	function l.Set(self, items)
		set(self, items)
		for i = 1, math.max(#items, #self.rows) do self.rows[i] = items[i] and self:Row(items[i].id) or nil end
	end
	function l.Fit(self, width) -- (all as tall as the tallest)
		local high = 0
		for _, r in ipairs(self.rows) do high = math.max(high, r:Natural(width)) end
		for _, r in ipairs(self.rows) do r.rowHigh = high end
		return fit(self, width)
	end
	return l
end

-- The flight paths nobody drives to now: their names, in two columns; the rest is in each one's tooltip
local NAMES = { gap = 12, air = 4 }
local function buildNames(parent)
	local f = CreateFrame("Frame", nil, parent)
	f.cells = {}
	function f.Set(self, items)
		self.n = #items
		for i = 1, math.max(#items, #self.cells) do
			local cell, it = self.cells[i], items[i]
			if it and not cell then
				cell = CreateFrame("Frame", nil, self)
				cell.name = T.Text(cell, "sub", "quiet", "LEFT", "medium")
				cell.name:SetPoint("LEFT", cell, "LEFT", 0, 0)
				cell:EnableMouse(true)
				T.Tip(cell, function(own) return own.it and own.it.tipTitle end, function(own) return own.it.tip end)
				self.cells[i] = cell
			end
			if cell then
				cell.it = it
				cell:SetShown(it ~= nil)
				if it then cell.name:SetText(it.title) end
			end
		end
	end
	function f.Fit(self, width)
		local wide, high = math.floor((width - NAMES.gap) / 2), 0
		for i = 1, self.n or 0 do high = math.max(high, T.FitPart(self.cells[i].name, wide)) end
		high = high + 2 * NAMES.air
		local rows = math.ceil((self.n or 0) / 2)
		for i = 1, self.n or 0 do -- (down the first column, then the second)
			local col, row = math.floor((i - 1) / rows), (i - 1) % rows
			self.cells[i]:SetSize(wide, high)
			T.PlaceOnce(self.cells[i], "TOPLEFT", self, "TOPLEFT", col * (wide + NAMES.gap), -row * high)
		end
		self:SetSize(width, math.max(1, rows * high))
		return rows * high
	end
	return f
end

local function buildPage(s)
	local c = Mod.Scroller(s.view)
	s.column = c
	local function line(size, tone, just, weight)
		local fs = T.Text(c.body, size, tone, just or "LEFT", weight)
		return c:Row({ fs }, { fill = fs }), fs
	end
	s.top = buildTop(c.body)
	s.bigRow, s.big = line("title", "white", "CENTER", "bold")
	s.goals = { buildGoal(c.body), buildGoal(c.body) }
	s.smallRow, s.small = line("sub", "quiet", "LEFT", "medium")
	s.noteRow, s.note = line("sub", "quiet", "LEFT", "regular")
	s.openRow, s.openTitle = line("heading", "white", "LEFT", "bold")
	s.open = buildPaths(c.body)
	s.noneRow, s.noneTitle = line("heading", "white", "LEFT", "bold")
	s.names = buildNames(c.body)
	s.footRow, s.foot = line("caption", "quiet", "LEFT", "regular")
	s.fixed = { s.top, s.bigRow, s.goals[1], s.goals[2], s.smallRow, s.noteRow, s.openRow, s.noneRow, s.footRow }
	s.soft = {}
end

-- what stands where
local function arrange(s)
	local c = s.column
	c:Clear()
	c:Add(s.top)
	c:Add(s.bigRow, { gap = 16 })
	c:Add(s.goals[1], { gap = 18 })
	c:Add(s.goals[2], { gap = 14 })
	c:Add(s.smallRow, { gap = "gap.big" })
	c:Add(s.noteRow, { gap = "gap.usual" })
	c:Add(s.openRow, { gap = 24 })
	c:Add(s.open, { gap = "gap.usual" })
	c:Add(s.noneRow, { gap = 24 })
	c:Add(s.names, { gap = "gap.usual" })
	c:Add(s.footRow, { gap = 24 })
	c.sleeper = { portal = s.top.portal, spot = s.top }
	s.arranged = true
end

-- what goes soft at the edges: every part that is there now
local function softParts(s)
	local soft, n = s.soft, 0
	local function add(list, count) for i = 1, count or #list do n = n + 1 soft[n] = list[i] end end
	add(s.fixed)
	add(s.open.rows)
	add(s.names.cells, s.names.n)
	for i = #soft, n + 1, -1 do soft[i] = nil end
	s.column:Redrawn(soft)
end

local function paint(s, d)
	if not s.arranged then arrange(s) end
	s.frame.title:SetText(d.title)
	s.big:SetText(d.big or "")
	paintGoals(s.goals, d.goals)
	s.small:SetText(d.small or "")
	s.note:SetText(d.note or "")
	for _, fs in ipairs({ s.big, s.small }) do fs:SetJustifyH((d.goals[1] and not d.complete) and "LEFT" or "CENTER") end
	T.SetFont(s.big, "title", "bold")
	s.openTitle:SetText(#d.open > 0 and d.openTitle or "")
	s.open:SetShown(#d.open > 0)
	s.open:Set(d.open)
	s.noneTitle:SetText(#d.names > 0 and d.noneTitle or "")
	s.names:SetShown(#d.names > 0)
	s.names:Set(d.names)
	s.foot:SetText(d.foot)
	s.foot:SetJustifyH(d.goals[1] and "LEFT" or "CENTER") -- (under the words in the middle it stands in the middle too)
	softParts(s)
end

-- [end]
-- What Home and "Where to?" draw as blocks. Home has the row in one place, at the page's bottom, whatever it says: summons come first.
UI.Block("home", "explore", { Data = function() return Mod.Data("row") end, Build = buildRow, Paint = function(r, d)
	r.wide = N(r:GetWidth())
	paintRow(r, d)
	r.wide = nil
end })
UI.Block("where", "explore_row", { Data = function() return Mod.Data("row") end, Build = buildRow, Paint = function(r, d) paintRow(r, d) end })

local function updatePage(s)
	if not s.column then buildPage(s) end
	paint(s, Mod.Data())
end

-- The pushed page (UI.Window: a Ride page, UI.AddPage). Its parts are made when it is first opened.
function FM.Build(body)
	local s = {}
	local page = UI.Page(body, { plain = true, onBack = function()
		UI.Act(Mod, "back")
		return true -- (UI.Show moves the page)
	end })
	local f = page.frame
	s.frame, s.back, f.title = f, page.back, page.title
	f.title:SetPoint("LEFT", s.back, "RIGHT", 12, 0) -- (one point: two at different heights would pull it off the button's middle)
	f.title:SetWidth(196)
	s.view = CreateFrame("Frame", nil, f)
	s.view:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -UI.HEAD_ROW - 2)
	s.view:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	function s.update()
		if f:IsShown() then updatePage(s) end
	end
	function s.enter()
		UI.Act(Mod, "opened")
		updatePage(s)
		s.column.scroll:ScrollTo(0, true)
	end
	st.page = s
	UI.AddPage("flightmap", s, 2)
	return s
end

-- who had Wuber before this version (the row's "New" tag): told at login, while the game still knows
W.OnLogin(function()
	local d = W.db
	if type(d) ~= "table" then return end
	if type(d.explore) ~= "table" then d.explore = { fresh = W.freshInstall == true or nil } end
	if not d.explore.since then d.explore.since = N(time and time()) or nil end
end)
