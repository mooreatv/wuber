-- Version 3, the driver list: a promise of the old rows, kept by the new ones. Loaded by tests/run.lua.
--   A row that is used again looks right after the theme was changed: by night, in Daylight and with colours for the colour-blind,
--   in Chinese and in a small window (its parts once stood under the words, on the next row's name).
local T = ...
local H, test, eq, ok = T.H, T.test, T.eq, T.ok
local CC = dofile(T.dir .. "/lib/callcount.lua")
local Row = dofile(T.dir .. "/v3_drivers/row.lua")

local function done(w)
	eq(#w.errors, 0, "no Lua errors: " .. tostring(w.errors[1]))
	T.clean(w)
end

-- the real letters, as wide as the game draws them in that window
local function measured(scale, fn)
	local TL = dofile((T.root or H.root or T.dir .. "/..") .. "/tools/preview/textlayout.lua")
	local was = { H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP }
	H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP = TL, scale, "round", "round"
	local ran, err = pcall(fn)
	H.textMetrics, TL.PX, TL.SNAP, TL.SIZE_SNAP = was[1], was[2], was[3], was[4]
	if not ran then error(err, 0) end
end

local PLAIN = { name = "Mia Runner", service = "Mia's Rides", badge = "bolt" }
local SPECIAL = { name = "Kim Gold", service = "Gold Express", badge = "star", rank = 35, wuberHour = true }
local HOUR = { name = "Kim Rush", service = "Golden Hour", dest = "Booty Bay", price = 6700, badge = "flame", wuberHour = true }
local LONG = { name = "Kim Gold", service = "A Very Long Service Name That Wraps Onto Multiple Lines", rank = 35 }
local PARTS = { "avatar", "title", "medal", "glow", "shield", "price", "ride", "sub" }

local function inside(row, where)
	local R, seen = H.rect(row), {}
	for _, part in ipairs(PARTS) do
		local f = row[part]
		if f and f:IsShown() then
			local b = H.rect(f)
			local wide = b.w
			if f.GetStringWidth and part ~= "price" then wide = math.min(b.w, f:GetStringWidth()) end
			ok(b.b >= R.b - 1 and b.b + b.h <= R.b + R.h + 1, where .. part .. " stands on its own row, not on the next one")
			ok(b.l >= R.l - 1 and b.l + wide <= R.l + R.w + 1, where .. part .. " stays inside sideways")
			for _, o in ipairs(seen) do
				ok(math.min(b.l + wide, o.r) - math.max(b.l, o.l) <= 0.6 or math.min(b.b + b.h, o.t) - math.max(b.b, o.b) <= 2.1, where .. part .. " lies on the " .. o.part)
			end
			seen[#seen + 1] = { part = part, l = b.l, r = b.l + wide, b = b.b, t = b.b + b.h }
		end
	end
	return #seen
end

-- the lines of how a row looks that the other one does not have
local function only(a, b)
	local has, out = {}, {}
	for line in b:gmatch("[^\n]+") do has[line] = true end
	for line in a:gmatch("[^\n]+") do if not has[line] then out[#out + 1] = line end end
	return table.concat(out, "\n  ")
end
local function same(a, b, where)
	a, b = CC.look(CC.collect(a)), CC.look(CC.collect(b))
	ok(a == b, where .. "it looks like a row painted for the first time. Only the used one has:\n  " .. only(a, b) .. "\nonly the fresh one:\n  " .. only(b, a))
end

for _, one in ipairs({ { "zhCN", 0.6 }, { "zhCN", 1 }, { "enUS", 0.6 } }) do
	test(("v3 drivers kept: a row used again has the right look after every change of the theme (%s, window %s)"):format(one[1], one[2]), function()
		measured(one[2], function()
			local w = T.newWorld()
			local r = T.rider(w, T.TESTCHAR, { spot = "Orgrimmar", locale = one[1], languageOn = one[1] ~= "enUS" or nil })
			w:advance(15)
			local W, Th = r.W, r.W.Theme
			W.db.scale = one[2]
			local used
			-- (every road the old faults took: a tall row before, a plain one painted while the theme changed, a special one before and after)
			for _, before in ipairs({ LONG, PLAIN, SPECIAL }) do
				for _, theme in ipairs({ "arcane_plasma", "daylight_deluxe", "colorblind_safe", "arcane_plasma" }) do
					used = Row(r, before, used)
					Th.Skins.SetColorblind(theme == "colorblind_safe")
					Th.SetTheme(theme)
					w:advance(0.3)
					for _, d in ipairs({ SPECIAL, HOUR, SPECIAL }) do
						local where = theme .. ", " .. d.service .. " after " .. before.service .. ": "
						used = Row(r, d, used)
						local fresh = Row(r, d)
						w:advance(0.1) -- (a new text's first width is a narrower font's, for a blink)
						used, fresh = Row(r, d, used), Row(r, d, fresh)
						same(used, fresh, where)
						fresh:Hide()
						ok(inside(used, where) >= 4, where .. "the parts were measured")
					end
				end
			end
			Th.Skins.SetColorblind(false)
			done(w)
		end)
	end)
end
