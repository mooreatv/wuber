-- r47 l4 (AUD-223): Settings built while the player's name was unknown still offers the name-based rows once it is known
local T = ...
local test, eq, ok = T.test, T.eq, T.ok

local function world(late, class, who)
  local w = T.newWorld()
  local c = w:addClient(who, { spot = "Ratchet", class = class, saved = { Wuber = { coach = false } },
    prepare = function(env)
      if not late then return end
      local orig = env.UnitName
      env.UnitName = function(u, ...)
        if env.__hideName and u == "player" then return nil end
        return orig(u, ...)
      end
      env.__hideName = true
    end })
  T.settle(w)
  return w, c
end

for _, late in ipairs({ false, true }) do
  test("r47 l4: a Pioneer finds 'Show my Pioneer emblem' (" .. (late and "name late" or "name ready") .. ")", function()
    local w, c = world(late, "MAGE", T.TESTCHAR)
    local W = c.W
    if late then W.myName, W.myKey = "?", "?" end
    W.PIONEERS = { riders = { ["EU-PvE"] = { T.TESTCHAR } }, drivers = { ["EU-PvE"] = {} } }
    W.UI.settings.panel = nil
    W.UI.BuildSettings(W.UI.state.win)
    if late then
      c.env.__hideName = false
      c:fire("PLAYER_ENTERING_WORLD") w:advance(1)
    end
    W.UI.Toggle(true) w:advance(2)
    ok(W.Emblem.Mine() == "rider", "rider Pioneer (control)")
    W.UI.OpenSettings() w:advance(2)
    ok(W.UI.settings.controls.myEmblem ~= nil, "the 'Show my Pioneer emblem' switch exists")
    T.clean(w)
  end)
end
