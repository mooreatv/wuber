-- tests/lib/starters.lua: the tests whose players have a starter list (four ordinary names on EU-PvE: H.STARTERS in tests/harness.lua).
-- The addon ships none (tests/net/no_favourites_test.lua), and so has everybody else in the tests. These are about what Wuber does with
-- such a list, or need somebody whom a new player asks by whisper. A new test gives its own names: T.rider(w, name, { seeds = ... }).
local on = {}
for name in ([==[
channel health: whisper-only after 3 min; a client that hears its own echo never leaves the channel
fga g: a named realm gives its ruleset and that ruleset's seed drivers
fr h2: a rider with no beacon is told the passphrase flag (flag on after the booking)
fr h2: a rider with no beacon is told the passphrase flag (flag on before the booking)
gossip: a stranger who only whispered a starter name learns a driver from her K and confirms him directly
hotfix 03 (9): starter names in closed/ordinary rounds and at login
hotfix keep seat (5): driver with working channel and peer hearing others never leaves
is_seed: matches every name of the ruleset's seed list by name, key and lower case
lab auto test: one press on each account runs every check to PASS
lists 2.6.5: the same for a starter name (the steps' driver)
names for peers: a rider on 2.6.3 learns every open driver of a place from a starter driver there, keeps them listed, and learns a later one
old driver addon: with a provider, a whispered Q is answered by the leader's window only
r25 T1 follow-up: Home stays whole while the tip is up, and the tip lies over no button that asks
r28 REC-02, REC-03: realm unknown after an earlier named login: the ruleset is remembered, and the rider still has its seed drivers
r34 l: the driver turns Show ride passphrase on while the rider waits in the group, on another copy of the channel
rest 2.6.5 T1: once she lists a driver, a round asks at most 2 starter names
rings rider: first contact order: seen names first, in a fresh random order; starter names last
ruleset: parsed from the realm name; seeds by ruleset
run1 k: no GetRealmName, UnitFullName names the EU PvE realm: the ruleset is found, the seeds listed
swarm scenario: 60 players for 4 minutes: sane numbers, no Lua errors, the books add up
swarm scenario: the realm is an option: on EU-PvE the offline starter names bounce, on another realm nobody asks them
trial account: every addon message refused - Wuber listens, books by the chat whisper
v292 pi Core.Base: SeedList and IsSeed ignore a guessed ruleset
whisper: a rider in another channel copy sees a starter driver by whisper, gets her changes, books end to end
whisper: offline starter names and favourites: 'No player named' hidden, not asked again for 30 and 5 min
whisper: whisper-only flag while riders answer by whisper only
]==]):gmatch("[^\r\n]+") do on[name] = true end
return on
