-- Drivers that a rider hears without a client of their own:
--   local V = dofile(T.dir .. "/lib/heard.lua")
--   V.online(w, "Bob Stone")   that name plays without a client: a whisper to it arrives and is never answered. (Without it the
--                              game says "No player named", and the row of a driver whose whispers bounce goes, rightly.)
--   V.hear(w, r, name, o)      r hears a D of that name; o: flag, held (the mark of 2.6.3 to 4.2.0, fields 25 and 34), ver, price,
--                              count, rs (false: no ruleset), chat, order
--   V.oldMark(W)               a client of an older release (its own Wuber folder) says that it has the mark that release had, so that
--                              its messages are as long and as full as a marked driver's were. This version: nothing happens
local V = {}

function V.online(w, name)
	local function plain(s) return tostring(s):lower():gsub("[%s%-]+", " ") end
	if not w.ghosts then
		w.ghosts = {}
		local real = w.sendAddon
		w.sendAddon = function(self, c, prefix, text, chat, target, ...)
			if chat == "WHISPER" and w.ghosts[plain(target)] then
				self.addonLog[#self.addonLog + 1] = { prefix = prefix, text = text, chatType = chat, target = target, from = c.player.name, result = 0 }
				return 0
			end
			return real(self, c, prefix, text, chat, target, ...)
		end
	end
	w.ghosts[plain(name)] = true
end

local CODES = { ["EU-PvE"] = "A", ["EU-PvP"] = "B", ["EU-RP"] = "C", ["EU-RPPvP"] = "D", ["EU-HC"] = "E",
	["US-PvE"] = "F", ["US-PvP"] = "G", ["US-RP"] = "H", ["US-RPPvP"] = "I", ["US-HC"] = "J" }
function V.hear(w, r, name, o)
	o = o or {}
	if not w:player(name) then V.online(w, name) end
	local f = {}
	for i = 1, 34 do f[i] = "" end
	f[1], f[2], f[3], f[4], f[5], f[6], f[7] = "Ratchet", "1413", "500", "500", tostring(o.price or 5000), "Svc", "open"
	f[8], f[9], f[11], f[13], f[14], f[16] = "1", "4", o.ver or "2.9.6", "0", "1", "1"
	f[22], f[25], f[26], f[34] = tostring(o.count or ""), o.flag or "", tostring(o.order or ""), o.held or ""
	f[29] = o.rs == nil and CODES[r.W.Ruleset() or ""] or o.rs or ""
	local chat = o.chat or "CHANNEL"
	w:inject(name, "D~1~" .. table.concat(f, "~"), chat, chat == "WHISPER" and r or nil)
	w:advance(0.5)
end

function V.oldMark(W)
	if not W.VigFlag then return false end
	W.VigFlag = function() return "1" end
	if W.VigProof then
		local text = "1." .. ("a"):rep(171) -- (as long as a real one was; no client of this version reads it)
		W.VigProof = function() return text, 1 end
	end
	return true
end

return V
