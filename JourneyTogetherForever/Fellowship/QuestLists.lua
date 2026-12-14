-- Attunements and keys (SPEC §6) from our own lists (Data/QuestLists.lua), and dungeon quests from our own database
-- (Data/DungeonQuests.lua; the owner, 9 Nov 2026). Each Hero's addon checks
-- which of these quests the game has flagged as done and which keys they carry, and shares it with the quest log
-- (QUESTS: d = done quest IDs, k = key item IDs; Fellowship/Quests.lua). So the fellowship sees, from the first day,
-- who still needs a step or a dungeon's quests; nobody waits at the door without the key.
local _, ns = ...
local L = ns.L
local F, Hr = ns.Fellowship, ns.Hero
local QL = {}
ns.QuestLists = QL

local SIDE = { Alliance = "A", Horde = "H" }

-- The side ("A"/"H") of a fellowship, or nil.
local function side(f) return f and SIDE[f.faction or ""] end
local function forSide(x, s) return x.side == nil or s == nil or x.side == s end

-- Every quest ID in the lists (for MyDone), once.
function QL:AllIDs()
  if self.all then return self.all end
  local list, seen = {}, {}
  local function add(id) if not seen[id] then seen[id] = true; list[#list + 1] = id end end
  for _, a in ipairs(ns.ATTUNEMENTS) do
    for _, st in ipairs(a.steps) do for _, id in ipairs(st[1]) do add(id) end end
  end
  for _, quests in pairs(ns.DUNGEON_QUESTS) do for _, q in ipairs(quests) do add(q[1]) end end
  for _, quests in pairs(ns.DUNGEON_CLASS_QUESTS) do for _, q in ipairs(quests) do add(q[1]) end end
  -- (The steps of a chain to start earlier too: the Dungeons tab shows who has done each.)
  for _, st in pairs(ns.QUEST_STARTS) do for _, s in ipairs(st.after or {}) do add(s[1]) end end
  self.all = list
  return list
end

-- The key and attunement items I carry (bags and bank).
function QL:MyKeys()
  local out, count = {}, C_Item and C_Item.GetItemCount
  if not count then return out end
  for _, a in ipairs(ns.ATTUNEMENTS) do
    if a.item and (count(a.item, true) or 0) > 0 then out[#out + 1] = a.item end
  end
  table.sort(out)
  return out
end

---------------------------------------------------------------------------
-- Attunements
---------------------------------------------------------------------------
-- The attunements for this fellowship's side. With viewer: only the ones that Hero can work on, that is from the
-- attunement's start level, or already started or done (the far-off ones are left out until they matter).
function QL:Attunements(f, viewer)
  local s, list = side(f), {}
  for _, a in ipairs(ns.ATTUNEMENTS) do
    if forSide(a, s) and (not viewer or self:CanStart(f, a, viewer)) then list[#list + 1] = a end
  end
  return list
end

-- QL.viewLevel: /jtf tour and /jtf selftest look at the attunements as a level 60 would (their characters are low).
local function levelOf(f, name)
  if name == ns.Me() then return QL.viewLevel or UnitLevel("player") or 0 end
  local h = Hr:Get(f, name)
  return h and tonumber(h.level) or 0
end
QL.LevelOf = levelOf

function QL:CanStart(f, a, name)
  if levelOf(f, name) >= (a.level or 1) then return true end
  local p = self:Progress(f, a, name)
  return p.done or p.n > 0 or p.at ~= nil
end

-- The next attunement or key a Hero can reach: the lowest start level above theirs (the list is sorted by level).
function QL:Next(f, name)
  local s, lvl = side(f), levelOf(f, name)
  for _, a in ipairs(ns.ATTUNEMENTS) do
    if forSide(a, s) and (a.level or 0) > lvl then return a end
  end
end

-- Attunements (for side s) whose start level lies in (from, to]: they became available on a level up.
function QL:NewlyAvailable(s, from, to)
  local out = {}
  for _, a in ipairs(ns.ATTUNEMENTS) do
    if forSide(a, s) and a.level and a.level > from and a.level <= to then out[#out + 1] = a end
  end
  return out
end

-- A Hero's progress: { done (attuned or has the key), n (steps done), of, at (the step in their log, or nil),
-- steps = { true/false } }
function QL:Progress(f, a, name)
  local h = Hr:Get(f, name) or {}
  local doneSet, log, keys = h.questsDone or {}, h.quests or {}, h.keys or {}
  local p = { n = 0, of = #a.steps, steps = {} }
  for i, st in ipairs(a.steps) do
    local ok = false
    for _, id in ipairs(st[1]) do
      if doneSet[id] then ok = true end
      if log[id] and not p.at then p.at = i end
    end
    p.steps[i] = ok
    if ok then p.n = p.n + 1 end
  end
  local last = #a.steps > 0 and p.steps[#a.steps]
  p.done = (a.item ~= nil and keys[a.item] == true) or last or false
  if p.done then p.n = p.of end
  return p
end

-- Short text for a cell: "✓", "3/16", "–".
function QL:Cell(p)
  if p.done then return L.ATT_DONE end
  if p.n > 0 or p.at then return ("%d/%d"):format(p.n, p.of) end
  return L.ATT_NONE
end

-- Is the Attune addon here? Its own command opens it.
function QL:AttuneCommand() return ns.SlashCommand("/attune") end

function QL:OpenAttune()
  local fn = self:AttuneCommand()
  if fn then fn("") else ns:Toast(nil, L.ATTUNE, L.ATTUNE_MISSING) end
end

---------------------------------------------------------------------------
-- Dungeon quests
---------------------------------------------------------------------------
-- The quests of a dungeon for this fellowship's side: { { id, name } }. The lists never change while playing, so each
-- is made once per side and shared: read it, never change it (ChapterList made them again on every call, for every
-- dungeon; code review of 1.2.0).
QL.made = {}
function QL:DungeonQuests(f, key)
  local s, base = side(f), ns.BaseKey(key)
  local id = (s or "-") .. ":" .. tostring(base)
  local list = self.made[id]
  if list then return list end
  list = {}
  for _, q in ipairs(ns.DUNGEON_QUESTS[base] or {}) do
    if forSide({ side = q[3] }, s) then list[#list + 1] = { id = q[1], name = ns.Quests.Name(q[1], q[2]) } end
  end
  self.made[id] = list
  return list
end

---------------------------------------------------------------------------
-- The Dungeons tab (U79): where each dungeon quest starts, in three groups
---------------------------------------------------------------------------
-- Where a quest starts, its levels and the chain to do first (Data/DungeonQuests.lua): the same
-- for every Adventurer (the owner, 9 Nov 2026: one source, never learned from play). nil for a quest on no list.
function QL:Start(id) return ns.QUEST_STARTS[id] end

-- Where a quest starts, also where it is only a step of a dungeon quest's chain (an attunement's steps: Onyxia's Lair's
-- Dragonkin Menace is a step before Blackrock Depths' quests). {} when the data does not know.
function QL:StepStart(id)
  if not self.steps then
    self.steps = {}
    for _, st in pairs(ns.QUEST_STARTS) do for _, s in ipairs(st.after or {}) do self.steps[s[1]] = self.steps[s[1]] or s end end
  end
  return ns.QUEST_STARTS[id] or self.steps[id] or {}
end

-- A quest the game does not give h's race (Data/DungeonQuests.lua noRace: Undead cannot take Compendium of the Fallen):
-- nothing for h to do, so it counts as done and h's lists leave it out. A race not known (an older addon) leaves it in.
local function closed(h, id)
  local st = ns.QUEST_STARTS[id] -- (no table made per call: the tracker asks on every redraw)
  return st ~= nil and st.noRace ~= nil and h.race ~= nil and st.noRace[h.race] == true
end
QL.Closed = closed

local function statusOf(h, id)
  if (h.questsDone and h.questsDone[id]) or closed(h, id) then return "done" end
  return h.quests and h.quests[id] and "log" or "no"
end
QL.StatusOf = statusOf

-- In h's log with every objective done: to hand in (the owner, 25 Nov 2026: the tracker said "finish it in The
-- Deadmines" for a quest already done).
local function complete(h, id)
  local q = h.quests and h.quests[id]
  return q ~= nil and (q.h or 0) >= (q.g or 1)
end

-- How many steps of a quest's chain come before the run: those before the first that starts in the dungeon (that one
-- is done in the run), and at most one that is done in the run (run: it is taken before, The Drowned City for A Tale
-- Spun Around the Fire).
local function leadIn(st)
  local n = 0
  for _, s in ipairs(st.after or {}) do
    if s.inside then break end
    n = n + 1
    if s.run then break end
  end
  return n
end
-- A step before the run is ready when it is done, or in the log when it is done in the run or only has to be taken
-- (accept: Rig Wars).
local function stepReady(s, status) return status == "done" or ((s.run or s.accept) and status == "log") or false end
-- The group a quest belongs to: earlier when its chain has steps to do before the run (also when the quest itself
-- starts inside, as The Truth Comes Crashing Down does), else inside or pick by where it starts (or where its chain does).
local function groupOf(st)
  if leadIn(st) > 0 then return "earlier" end
  local first = st.after and st.after[1]
  return (st.inside or (first and first.inside)) and "inside" or "pick" -- a chain that begins inside the dungeon (Prehistoric Prism: the Titan Relic) is done inside
end
QL.GroupOf = groupOf
-- A chain as one key: quests after exactly the same chain (U171: the Deadmines' Red Silk Bandanas and The Defias
-- Brotherhood) are one chain to start, each its own row (the owner, 12 Nov 2026). The whole chain, not only its steps
-- before the run: one that goes on otherwise inside counts as its own (The Truth Comes Crashing Down).
local function chainKey(st)
  local ids = {}
  for k, s in ipairs(st.after or {}) do ids[k] = s[1] end
  return table.concat(ids, ",")
end

-- A quest as a Dungeon page row, with name's status: { id, name, start, status, others, steps }.
local function questRow(f, q, name, others)
  local h = Hr:Get(f, name) or {}
  local st = QL:Start(q.id) or {}
  local x = { id = q.id, name = q.name, start = st, status = statusOf(h, q.id), complete = complete(h, q.id), others = others or {} }
  if st.after then
    x.steps = {}
    for _, s in ipairs(st.after) do
      x.steps[#x.steps + 1] = { id = s[1], name = ns.Quests.Name(s[1], s[2]), lvl = s.lvl, start = s, status = statusOf(h, s[1]), complete = complete(h, s[1]) }
    end
  end
  return x
end

-- A dungeon's quests for this fellowship's side in three groups (SPEC §4.6): pick (pick up before you go), earlier
-- (a chain to start earlier) and inside (starts in the dungeon), each lowest level first. A quest: { id, name, start,
-- status (yours, or who's: "done", "log" or "no"), others (other Adventurers with it in their log), steps = { { id,
-- name, lvl, start (where it starts, as a quest start), status } } }. Quests after the same chain are a row each, with
-- their own status (the owner, 12 Nov 2026: one row said "Not yet" with all its steps done). nil when the dungeon has
-- no list.
function QL:Groups(f, key, who)
  local quests = self:DungeonQuests(f, key)
  if #quests == 0 then return nil end
  local me = who or ns.Me()
  local g, members, mine = { pick = {}, earlier = {}, inside = {} }, F:Members(f), Hr:Get(f, me) or {}
  for _, q in ipairs(quests) do
    if not closed(mine, q.id) then
      local others = {}
      for _, n in ipairs(members) do
        -- (Not the Fallen: their journey ended, as on the Quests page; the release review of 20 Nov 2026.)
        local h = n ~= me and not ns.Challenges:Fallen(f, n) and Hr:Get(f, n)
        if h and h.quests and h.quests[q.id] then others[#others + 1] = n end
      end
      local x = questRow(f, q, me, others)
      local list = g[groupOf(x.start)]
      list[#list + 1] = x
    end
  end
  -- Quests after one chain side by side, where the lowest of them would be (the owner, 12 Nov 2026: the Deadmines'
  -- Red Silk Bandanas and The Defias Brotherhood had Destruction in Deadmines between them).
  -- (Each row's chain key made once, not in every comparison of the sort: the tracker asks on every redraw.)
  local first, keyOf = {}, {}
  for _, x in ipairs(g.earlier) do
    local c, l = chainKey(x.start), x.start.lvl or 99
    keyOf[x] = c
    if not first[c] or l < first[c] then first[c] = l end
  end
  for k, list in pairs(g) do
    table.sort(list, function(a, b)
      if k == "earlier" then
        local ca, cb = keyOf[a], keyOf[b]
        if ca ~= cb then
          if first[ca] ~= first[cb] then return first[ca] < first[cb] end
          return ca < cb
        end
      end
      local la, lb = a.start.lvl or 99, b.start.lvl or 99
      if la ~= lb then return la < lb end
      return a.name < b.name
    end)
  end
  return g
end

-- Class quests with a part in the dungeon, for this fellowship's side (the owner, 14 Nov 2026): { { id, name, class } },
-- made once per side like DungeonQuests. A guide only: Who is ready, the To do and the toasts never count them.
function QL:ClassQuests(f, key)
  local s, base = side(f), ns.BaseKey(key)
  local id = "class:" .. (s or "-") .. ":" .. tostring(base)
  if self.made[id] then return self.made[id] end
  local list = {}
  for _, q in ipairs(ns.DUNGEON_CLASS_QUESTS[base] or {}) do
    if forSide({ side = q[3] }, s) then list[#list + 1] = { id = q[1], name = ns.Quests.Name(q[1], q[2]), class = q[4] } end
  end
  self.made[id] = list
  return list
end

-- The class quests the Dungeon page shows for who: those of who's class, and with all those of the fellowship's other
-- classes (the owner, 14 Nov 2026: "Yours + a toggle"). Rows as in Groups, with class, mine and names (the Adventurers
-- of that class, who first), the status that of names[1]; who's class first, then by class and level. Also how many
-- there are of the other Adventurers' classes, shown or not (the tick shows where there are some).
function QL:ClassRows(f, key, who, all)
  local byClass, mineClass = {}, select(2, Hr:ClassName(f, who))
  for _, n in ipairs(F:Members(f)) do
    local _, token = Hr:ClassName(f, n)
    if token then
      byClass[token] = byClass[token] or {}
      table.insert(byClass[token], n == who and 1 or #byClass[token] + 1, n)
    end
  end
  local rows, others = {}, 0
  for _, q in ipairs(self:ClassQuests(f, key)) do
    local names, mine = byClass[q.class], q.class == mineClass
    if names and not mine then others = others + 1 end
    if names and (mine or all) then
      local x = questRow(f, q, names[1])
      x.class, x.mine, x.names = q.class, mine, names
      rows[#rows + 1] = x
    end
  end
  table.sort(rows, function(a, b)
    if a.mine ~= b.mine then return a.mine end
    if a.class ~= b.class then return a.class < b.class end
    local la, lb = a.start.lvl or 99, b.start.lvl or 99
    if la ~= lb then return la < lb end
    return a.name < b.name
  end)
  return rows, others
end

-- The level from which a quest can be taken: our data's, else this many under its level.
-- shortcut: the 4 is a rule of thumb for a chain's steps, whose start level our data does not give.
QL.TAKE_BELOW = 4
local function opensAt(st, dungeonFrom)
  return st.min or (st.lvl or dungeonFrom) - QL.TAKE_BELOW
end

-- Who is ready for a dungeon (U98, the owner, 8 Nov 2026): every Start-early chain ready up to the dungeon quest, or up
-- to the run (stepReady; or the quest itself in the log or done), and every Pick-up quest in the log or done, by
-- name's shared quest log. A quest after a chain done to its end is one to pick up too (the owner, 13 Nov 2026: "Ready"
-- came with Red Silk Bandanas and The Defias Brotherhood still at their givers). A quest to pick up counts from the
-- level it opens at for name (the owner, 14 Nov 2026: Razorfen Downs' Bring the Light opens at 39, its chapter's floor
-- is 37). The same on every PC: it reads only the shipped data, the shared logs and levels.
-- { early, earlyOf (chains), pick, pickOf, quests (earlier and pick-up quests), ready, shares, toPick (the starts of
-- the quests still to pick up), toPickNames (their names, for Show on map) }; nil when there is nothing to get ready
-- (no list, or only quests inside).
function QL:Ready(f, key, name)
  -- (A level not known yet leaves nothing out: Hr:Level would say 1; the review of 14 Nov 2026.)
  local h, counted = Hr:Get(f, name) or {}, nil
  local lvl = tonumber(h.level or (f.members[name] or {}).level)
  local from = (ns.Dungeon(key) or {})[3] or 0
  local r = { early = 0, earlyOf = 0, pick = 0, pickOf = 0, shares = {}, quests = 0, toPick = {}, toPickNames = {} }
  local chains = {} -- (a chain two quests share counts once, U171)
  -- A shareable quest to pick up that another Adventurer counted for the chapter has in their log is ready for you too,
  -- shared at the entrance (U177, the owner, 10 Nov 2026): shares = { { id, by } }.
  local function sharer(q, st)
    if not st.share then return nil end
    counted = counted or ns.Journey:Counted(f)
    for _, n in ipairs(counted) do
      if statusOf(Hr:Get(f, n) or {}, q.id) == "log" then return n end
    end
  end
  -- A quest to pick up: in the log or done, or shared at the entrance (U177; a quest after a chain too, the release
  -- review of 13 Nov 2026); else still at its giver (toPick).
  local function pickUp(q, st, ok)
    r.pickOf = r.pickOf + 1
    local by = not ok and sharer(q, st)
    if by then r.shares[#r.shares + 1] = { q.id, by } end
    if ok or by then r.pick = r.pick + 1 else r.toPick[#r.toPick + 1] = st; r.toPickNames[#r.toPick] = q.name end
  end
  for _, q in ipairs(self:DungeonQuests(f, key)) do
    local st = self:Start(q.id) or {}
    -- (One the game does not give name's race is none of name's quests: in no group, so in no count either.)
    local g = not closed(h, q.id) and groupOf(st)
    local ok = statusOf(h, q.id) ~= "no"
    local later = not ok and lvl ~= nil and lvl < opensAt(st, from) -- (not open to name yet: counted from its level)
    -- (Quests, not chains: the To do counts them. A chain's own quest counts while its chain does, the review of 14 Nov
    -- 2026: "Ready: your 0 quests are in your log."; only a quest to pick up that is not open yet is left out.)
    if g == "earlier" or (g == "pick" and not later) then r.quests = r.quests + 1 end
    if g == "pick" then
      if not later then pickUp(q, st, ok) end
    elseif g == "earlier" then
      local chain = ok
      if not ok then
        chain = true
        for k = 1, leadIn(st) do
          if not stepReady(st.after[k], statusOf(h, st.after[k][1])) then chain = false break end
        end
        -- Its whole chain done and the quest itself still at its giver: a quest to pick up (the owner, 13 Nov 2026).
        -- Every step, not only those before the run (Uldaman's The Lost Tablets of Will comes after A Sign of Hope, done
        -- in the run, and four more); one that starts inside is taken in the run.
        local allDone = chain and not st.inside
        for _, s in ipairs(allDone and st.after or {}) do
          if statusOf(h, s[1]) ~= "done" then allDone = false break end
        end
        if allDone and later then r.quests = r.quests - 1 elseif allDone then pickUp(q, st, false) end
      end
      local c = chainKey(st)
      chains[c] = chains[c] or chain
    end
  end
  for _, ok in pairs(chains) do
    r.earlyOf = r.earlyOf + 1
    if ok then r.early = r.early + 1 end
  end
  if r.earlyOf + r.pickOf == 0 then return nil end
  r.ready = r.early == r.earlyOf and r.pick == r.pickOf
  return r
end

-- The dungeon quest log (U213, the owner, 15 Nov 2026: "a quest log of all of the Dungeon Quests. So you clearly see
-- that you should work towards X quest chain"). A Dungeon page row (Groups: a chain to start or a quest to pick up; not
-- done, nor one that starts inside) as a log row: { q, status (the icon's), what, k, step, started }. what: "step" (k,
-- step: the next step to do), "pick" (the quest itself, at its giver), "log" (the quest in the log: done in the run),
-- "run" (the steps before the run are ready; the rest is done in it), "hand" (hand: the quest or the step, its
-- objectives done). at: the level it opens at, while who has not started it and cannot yet at their level; one that
-- opens more than QL.SOON levels above it is nil (the owner, 27 Nov 2026: For later dungeons shows what opens soon, its
-- level in red, "Within 5 levels"; it showed only what was open, and every later dungeon made 26 lines at level 24).
QL.SOON = 5
local function logRow(q, from, lvl)
  if q.status == "done" then return nil end
  local steps, started, k = q.steps or {}, q.status == "log", nil
  for i, s in ipairs(steps) do
    if s.status ~= "no" then started = true end
    if not k and s.status ~= "done" then k = i end
  end
  local s = k and steps[k]
  local row = { q = q, started = started, status = s and s.status or q.status }
  if q.status == "log" then row.what = "log"
  elseif s and (s.start.inside or stepReady(s.start, s.status)) then row.what = "run"
  elseif s then row.what, row.k, row.step = "step", k, s
  elseif q.start.inside then row.what = "run"
  else row.what = "pick" end
  -- The quest in the log, or the step under way, with its objectives done: "hand" (hand: it, to hand in where its
  -- start's hand says).
  local it = q.status == "log" and q or (s and s.status == "log" and s) or nil
  if it and it.complete and it.start.hand then row.what, row.hand = "hand", it end
  local at = not started and opensAt((s or q).start, from)
  if at and lvl < at then
    if at > lvl + QL.SOON then return nil end
    row.at = at
  end
  return row
end

-- who's log: the dungeons of the journey open in the game and not cleared yet, in chapters who may read, in the journey's order and each
-- dungeon's in its page's order. Two parts, what to do next first: under (started: a step or the quest in the log or
-- done) and open (can be started at who's level now). Each row also has key (the dungeon) and n (its chapter). A
-- dungeon placed twice (Blackrock Depths in chapters XII and XIII) once, at its first placement not cleared; a quest on
-- several dungeons' lists (In the Name of the Light, Elven Legends) once, at the first of them. all: both, each
-- dungeon's under before its open. every: all with, after each dungeon's open, the rows not open to who yet (row.at).
function QL:Log(f, who)
  local J = ns.Journey
  local me = who or ns.Me()
  local lvl, top = levelOf(f, me), J:MaxView(f, me)
  local out, seen = { under = {}, open = {}, all = {}, every = {} }, {}
  for _, x in ipairs(ns.DungeonPage.List(f)) do
    local base = ns.BaseKey(x.key)
    local g = not seen[base] and x.n <= top and ns.IsOpen(x.key, f) and not J:Cleared(f, x.key) and self:Groups(f, x.key, me)
    if g then seen[base] = true end
    local from = (ns.Dungeon(x.key) or {})[3] or 0
    local rows = {}
    for _, list in ipairs(g and { g.earlier, g.pick } or {}) do
      for _, q in ipairs(list) do
        local row = not seen[q.id] and logRow(q, from, lvl)
        if row then
          seen[q.id] = true
          row.key, row.n = x.key, x.n
          rows[#rows + 1] = row
        end
      end
    end
    for pass = 1, 3 do
      for _, row in ipairs(rows) do
        local p = row.started and 1 or row.at and 3 or 2
        if p == pass then
          if p < 3 then
            local part = p == 1 and out.under or out.open
            part[#part + 1] = row
            out.all[#out.all + 1] = row
          end
          out.every[#out.every + 1] = row
        end
      end
    end
  end
  return out
end

-- Quests to hand in from dungeons the fellowship has cleared (the owner, 25 Nov 2026: "Keep until handed in"; the last
-- boss finishes The Defias Brotherhood and clears The Deadmines at once): who's quest of a cleared dungeon, or its
-- chain's step, in the log with its objectives done. The dungeon quest log leaves them out (SPEC); the tracker keeps
-- them until they are handed in. Rows as the log's (what = "hand"), with key and n; none while nothing in who's log is
-- done (the tracker asks on every redraw).
function QL:HandIns(f, who)
  local J, me, out, seen = ns.Journey, who or ns.Me(), {}, {}
  local mine, any = Hr:Get(f, me) or {}, false
  for id in pairs(mine.quests or {}) do any = any or complete(mine, id) end
  if not any then return out end
  local top = J:MaxView(f, me)
  for _, x in ipairs(ns.DungeonPage.List(f)) do
    local g = x.n <= top and J:Cleared(f, x.key) and self:Groups(f, x.key, me)
    for _, list in ipairs(g and { g.earlier, g.pick } or {}) do
      for _, q in ipairs(list) do
        local row = not seen[q.id] and logRow(q, 0, math.huge)
        if row and row.what == "hand" then
          seen[q.id], row.key, row.n = true, x.key, x.n
          out[#out + 1] = row
        end
      end
    end
  end
  return out
end

-- The run (U369, the owner's grilling of 5 Dec 2026, SPEC §4.5b): one dungeon's plan for who, from the shipped data and
-- who's shared log. { mode ("before", or "hand" once a quest of it in the log has its objectives done), total (its
-- quests not done), fit (those that open by the cap of its chapter), level (the highest level they open at), late
-- ({ name, at }: the lowest level of those that open later), hand (how many to hand in), stops = { { zone, inside,
-- givers = { { by, acts = { text } } }, lines = { text } (In the dungeon), st (a spot for its mark) } }, unknown (names of
-- quests whose start our data does not know yet) }, or nil (no list, or nothing left to do or hand in).
function QL:Run(f, key, who)
  local g = self:Groups(f, key, who)
  if not g then return nil end
  -- The cap of the dungeon's chapter, or of the chapter the fellowship is on once past it (the release review of 6 Dec
  -- 2026: a dungeon of an earlier chapter not cleared said "after this chapter" of a cap already lifted).
  local placed = ns.DungeonPage.Placed(f, key)
  local ch = placed and f.journey.chapters[math.max(placed.n, math.min(ns.Journey:CurrentIndex(f), #f.journey.chapters))]
  local cap = ch and ns.Journey:CapLevel(f, ch) or math.huge
  local from = (ns.Dungeon(key) or {})[3] or 0
  local e = ns.DUNGEON_ENTRANCES and ns.DUNGEON_ENTRANCES[ns.BaseKey(key)]
  local home = e and e.zone
  local out = { mode = "before", total = 0, fit = 0, level = 0, hand = 0, stops = {}, unknown = {} }
  local before, hands, inside, byZone = {}, {}, { zone = L.DG_RUN_INSIDE, inside = true, givers = {}, lines = {}, st = e }, {}
  local function stop(list, zone, st)
    local key2 = list .. "|" .. zone
    local s = byZone[key2]
    if not s then
      s = { zone = zone, givers = {}, lines = {}, st = st }
      byZone[key2] = s
      local t = list == "hand" and hands or before
      t[#t + 1] = s
    end
    s.st = s.st or st
    return s
  end
  local function act(s, by, text)
    for _, gv in ipairs(s.givers) do
      if gv.by == by then
        for _, a in ipairs(gv.acts) do if a == text then return end end -- (two quests after one chain: its step once)
        gv.acts[#gv.acts + 1] = text
        return
      end
    end
    s.givers[#s.givers + 1] = { by = by, acts = { text } }
  end
  local function spot(st) return st.x and st.y and st or nil end
  -- Where it (a quest or a step in the log, its objectives done) is handed in: the stop's zone, the giver, a spot. A
  -- hand text with no zone ("Raleigh the Devout") by its map's name, not the zone where it starts (Desolace); one
  -- inside ("Willix the Importer, inside Razorfen Kraul") In the dungeon (the release review of 6 Dec 2026).
  local function handAt(st)
    local by, zone = QL.HandParts(st)
    if not zone and st.hmap and C_Map and C_Map.GetMapInfo then
      local info = C_Map.GetMapInfo(st.hmap)
      zone = type(info) == "table" and info.name or nil
    end
    if zone and zone:find("^inside ") then zone = L.DG_RUN_INSIDE end
    zone = zone or st.zone or "?"
    local hs = st.hmap and st.hx and st.hy and { map = st.hmap, x = st.hx, y = st.hy, zone = zone }
      or (by == st.by and spot(st)) or nil
    return zone, by or st.hand, hs
  end
  local function once(t, text)
    for _, x in ipairs(t) do if x == text then return end end -- (two quests after one chain: its step once)
    t[#t + 1] = text
  end
  for _, list in ipairs({ g.earlier, g.pick, g.inside }) do
    for _, q in ipairs(list) do
      if q.status ~= "done" then
        out.total = out.total + 1
        local at = opensAt(q.start, from)
        if at > cap then
          if not out.late or at < out.late.at then out.late = { name = q.name, at = at } end -- (the first to open)
        else
          out.fit, out.level = out.fit + 1, math.max(out.level, at)
          local row = logRow(q, from, math.huge)
          if row and row.what == "hand" and row.hand == q then
            local zone, by, hs = handAt(q.start)
            act(stop("hand", zone, hs), by, q.name)
            out.hand = out.hand + 1
          elseif row and row.what == "hand" then -- (a chain's step done: handed in on the way, before the run)
            local zone, by, hs = handAt(row.hand.start)
            act(zone == L.DG_RUN_INSIDE and inside or stop("before", zone, hs), by, L.DG_RUN_HAND_IN:format(row.hand.name))
          elseif row and row.what == "step" and row.step.status == "no" and row.step.start.zone then
            local st = row.step.start
            act(stop("before", st.zone, spot(st)), st.by or st.zone, #q.steps > 1
              and L.DG_RUN_TAKE_STEP:format(row.step.name, row.k, #q.steps) or L.DG_RUN_TAKE:format(row.step.name))
          elseif row and row.what == "pick" and q.start.zone and q.start.by then
            act(stop("before", q.start.zone, spot(q.start)), q.start.by, L.DG_RUN_TAKE:format(q.name))
          elseif row and (row.what == "run" or row.what == "pick") and q.start.inside then
            inside.lines[#inside.lines + 1] = L.DG_RUN_STARTS_INSIDE:format(q.name)
          elseif row and row.what == "pick" and q.start.item then
            inside.lines[#inside.lines + 1] = L.DG_RUN_FROM_ITEM:format(q.name, q.start.item)
          elseif row and row.what == "step" and row.step.status == "no" and row.step.start.item then
            once(inside.lines, L.DG_RUN_FROM_ITEM:format(row.step.name, row.step.start.item)) -- (Damp Note's step)
          elseif row and (row.what == "pick" or (row.what == "step" and row.step.status == "no")) then
            once(out.unknown, row.what == "step" and row.step.name or q.name) -- (said under the answer)
          end
        end
      end
    end
  end
  if out.total == 0 then return nil end
  -- Before the run: the zone you are in first, the dungeon's own last, In the dungeon at the end; after it, the
  -- dungeon's own zone first (its givers are nearest the exit).
  local Qs = ns.Quests
  local w = Qs:Whereabouts()
  -- Another Adventurer's route by where they are (their state's zone), mine by where I am.
  local h = who and who ~= ns.Me() and f.heroes and f.heroes[who]
  local theirs = h and type(h.zone) == "string" and not ns.Secret(h.zone) and h.zone or nil
  local function rank(s, hand)
    if s.zone == home then return hand and 0 or 2 end
    if h then return s.zone == theirs and 0 or 1 end
    return Qs:Nearness(s.zone, w) == "here" and 0 or 1
  end
  local function order(t, hand)
    table.sort(t, function(a, b)
      local ra, rb = rank(a, hand), rank(b, hand)
      if ra ~= rb then return ra < rb end
      return a.zone < b.zone
    end)
  end
  if out.hand > 0 then
    out.mode = "hand"
    order(hands, true)
    out.stops = hands
  else
    order(before, false)
    out.stops = before
    if #inside.lines + #inside.givers > 0 then out.stops[#out.stops + 1] = inside end
  end
  return out
end

-- The stops before the run (In the dungeon is not one): none left, and the card says Ready.
function QL.RunAhead(run)
  local last = run.stops[#run.stops]
  return #run.stops - (last and last.inside and 1 or 0)
end

-- The Dungeon quests tab's two pages (the owner, 17 Nov 2026: "a priority of what quests you should finish first but
-- also be aware of what quests you can start with already"): first, the log's rows of chapter n, to finish first: the
-- current chapter, or with nothing there and its Required dungeons all cleared (waiting for the cap) the next one that
-- has any; early, the others, to start already, and in each dungeon after them the ones not open to who yet (row.at;
-- the owner, 27 Nov 2026). Each in the journey's order. (The journey complete: its last chapter.) past: an earlier
-- chapter's dungeon the fellowship did not clear, only its quests who has started (the owner, 3 Dec 2026: "I'm on
-- chapter 4 ... it still says I should prepare for" Wailing Caverns; picked "Out, unless started").
function QL:Plan(f, who)
  local J = ns.Journey
  local log, n = self:Log(f, who), math.min(J:CurrentIndex(f), #f.journey.chapters)
  local cur = n -- (the chapter itself, before a wait for the cap moves n on)
  local here, nextN, cleared = false, nil, true
  for _, r in ipairs(log.all) do
    if r.n == n then here = true elseif r.n > n and (not nextN or r.n < nextN) then nextN = r.n end
  end
  for _, x in ipairs(J:Required(f, n)) do cleared = cleared and J:Cleared(f, x.key) end
  if not here and cleared and nextN then n = nextN end
  local out = { n = n, first = {}, early = {}, past = {} }
  for _, r in ipairs(log.all) do if r.n == n then out.first[#out.first + 1] = r end end
  for _, r in ipairs(log.every) do
    if r.n < cur then
      if r.started then out.past[#out.past + 1] = r end
    elseif r.n ~= n then
      out.early[#out.early + 1] = r
    end
  end
  return out
end

-- A quest's status as an icon and a coloured word (U101): Done in green, In your log in gold, Not yet in grey. The icon
-- stands before the quest's name, the word first on the line under it (the owner, 11 Nov 2026: at the line's end, a
-- second icon and "Not" / "yet" broke over two lines).
QL.STATUS = {
  done = { "Interface\\RaidFrame\\ReadyCheck-Ready", "3E7A3A", "DQ_DONE" },
  log = { "Interface\\Icons\\INV_Scroll_03", "B8742A", "DQ_IN_LOG" },
  no = { "Interface\\COMMON\\Indicator-Gray", nil, "DQ_NOT_YET" }, -- (in the line's own colour: a role is no hex)
}
function QL.StatusText(status, word)
  local s = QL.STATUS[status] or QL.STATUS.no
  local text = word or L[s[3]]
  return s[2] and ("|cff%s%s|r"):format(ns.Theme:HexFor(s[2]), text) or text
end

-- Where a quest starts, in words: "Scout Riell, Westfall", an item, inside, or not known yet.
function QL.WhereText(st)
  if st.inside then return st.item and L.DQ_ITEM_INSIDE:format(st.item) or L.DQ_INSIDE_LINE end
  if st.item then return L.DQ_ITEM:format(st.item) end
  local place = st.zone -- (the spot's numbers only in Pin on map's tooltip, U160)
  if st.by and place then return L.DQ_BY_AT:format(st.by, place) end
  return st.by or place or L.DQ_WHERE_UNKNOWN
end

-- Where a quest is handed in, as Starts at says where it starts (#55 of the check of 26 Nov 2026): who, then the zone
-- alone, "Wiley the Black, Redridge Mountains", by the game's name for its map where the data has one ("Stormwind City",
-- where the data says "Stormwind"), and by Starts at's own words when the one who gives it takes it back ("Lothos
-- Riftwaker, Blackrock Mountain", which the game's map calls Burning Steppes); a spot in brackets left out. One part, or
-- two people ("... (Alliance) or ... (Horde)"): the whole text. The card and the tracker.
local ZONE = { Stormwind = "Stormwind City" } -- (the data's one short name, for a hand-in with no map)
-- Who takes it back and the zone (The run's stops, U369), or nil for a text of another shape.
function QL.HandParts(st)
  local s = (st.hand or ""):gsub("%s*%b()", "")
  local by, zone = s:match("^([^,]+),"), s:match(",%s*([^,]+)$")
  if not by or s:find(" or ", 1, true) then return nil end
  local info = st.hmap and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(st.hmap)
  return by, by == st.by and st.zone or type(info) == "table" and info.name or ZONE[zone] or zone
end
function QL.HandText(st)
  local by, zone = QL.HandParts(st)
  return by and zone and L.DQ_BY_AT:format(by, zone) or st.hand
end

-- Opens the dungeon's own page, where its quests are (U96).
function QL:Open(key) ns.DungeonPage:Open(key) end

-- A zone's map by its name (the data names zones, so it holds in any client); a start with a spot carries its map.
QL.maps = {}
function QL:MapOf(st)
  if st.map then return st.map end
  local zone = st.zone
  if not zone then return nil end
  if QL.maps[zone] == nil then
    if not (C_Map and C_Map.GetMapChildrenInfo and Enum and Enum.UIMapType) then return nil end
    QL.maps[zone] = false
    local ok, list = pcall(C_Map.GetMapChildrenInfo, 947, Enum.UIMapType.Zone, true)
    for _, m in ipairs(ok and type(list) == "table" and list or {}) do
      if m.name == zone then QL.maps[zone] = m.mapID break end
    end
  end
  return QL.maps[zone] or nil
end

-- Show on map's marks for a Dungeon page row (the owner, 14 Nov 2026: "display where the quest starts. Also where each
-- of the steps starts if it's a chain"): each step with a spot, numbered as the book numbers them, and the quest's own
-- start (a dungeon's entrance: q = { start = entrance }); quests that start on one spot share its mark. done: all of a
-- mark's quests done (faded); next: the next to do, the first step not done or else the quest (it glows). focus: the
-- mark whose zone opens: the next; else the first not done; else the last step's, who hands out the item a quest
-- starts from. at: a step's own button (U259): that step glows and its zone opens, done or not.
function QL:Marks(q, at)
  local items, nextK = {}, nil
  for k, x in ipairs(q.steps or {}) do
    if not nextK and x.status ~= "done" then nextK = k end
    items[#items + 1] = { st = x.start, k = k, name = x.name, status = x.status, next = (at or nextK) == k }
  end
  items[#items + 1] = { st = q.start or {}, name = q.name, status = q.status, next = not at and not nextK and q.status ~= "done" }
  local out, last = {}, nil
  for _, it in ipairs(items) do
    local st = it.st
    local map = st.x and st.y and self:MapOf(st)
    if map then
      local m
      for _, o in ipairs(out) do
        if o.map == map and math.abs(o.st.x - st.x) < 1 and math.abs(o.st.y - st.y) < 1 then m = o break end
      end
      if not m then m = { st = st, map = map, items = {}, done = true }; out[#out + 1] = m end
      last = m
      m.items[#m.items + 1] = it
      m.done = m.done and it.status == "done"
      m.next = m.next or it.next
    end
  end
  for i, m in ipairs(out) do if m.next then out.focus = i end end
  if not out.focus then for i, m in ipairs(out) do if not m.done then out.focus = i break end end end
  if not out.focus then for i, m in ipairs(out) do if m == last then out.focus = i end end end
  return out
end

-- Show on map (the owner, 14 Nov 2026: "Click the cross", in our own look): wherever a spot is known, the world map
-- opens with our marks, and a click on a mark sets the waypoint (ns.MapMark), with Questie running too (the owner,
-- 10 Nov 2026); with Questie running and no spot, the zone's world map, where Questie marks the quest giver. True when
-- there is something to show.
function QL:CanPin(st)
  if st.x and st.y then return true end
  return ns.Quests:QuestieState() == "on" and self:MapOf(st) ~= nil
end

-- st: where it starts (a quest's start; a dungeon's entrance); title: what the marks name (the quest); marks: the row's
-- (QL:Marks), else st's alone. Where our page is over the game's map, the window's own map shows them (U313). In
-- combat the map does not open: the place goes to chat.
function QL:Pin(st, title, marks)
  st = st or {}
  marks = marks or self:Marks({ start = st })
  local map = self:MapOf(st)
  if #marks > 0 or (st.x and st.y) then
    if #marks > 0 and ns.GameWindows:MarksOnMap(marks, title) then return "mark" end
    if #marks > 0 and ns.MapMark:Show(marks, title) then return "mark" end
    ns:Print(QL.PlaceLine(marks[marks.focus] and marks[marks.focus].st or st))
    return "chat"
  end
  if ns.Quests:QuestieState() == "on" and map and WorldMapFrame and OpenWorldMap and not InCombatLockdown()
    and ns.MapMark:Open(map) then
    return "map"
  end
  return nil
end

-- Show on map on a toast (U248, the owner, 17 Nov 2026: "the toast when notifiying about a new quest etc. Then there
-- should a button to click to show it on the map"): the marks of the quests it names, list = { { start, name } },
-- numbered in that order; marks.title names them on the map. nil when no spot of them is known: no button then.
function QL:ToastMap(list, title)
  local marks = #list > 0 and self:Marks({ steps = list }) or {}
  if #marks == 0 then return nil end
  marks.title = title
  return marks
end
-- The quests still to pick up of QL:Ready's r, for ToastMap.
function QL.PickList(r)
  local out = {}
  for i, st in ipairs(r.toPick) do out[i] = { start = st, name = r.toPickNames and r.toPickNames[i] } end
  return out
end
-- An attunement's first step, for ToastMap (a key that drops has none).
function QL:AttuneMap(a)
  local first = a.steps and a.steps[1]
  local st = first and self:Start(first[1][1])
  return st and self:ToastMap({ { start = st, name = ns.Quests.Name(first[1][1], first[2]) } }, a.name) or nil
end

-- The game's own map pin, followed (WoW Forever allows it: the check of 10 Nov 2026, Westfall).
-- shortcut: no TomTom; where the game allows no waypoint on that map, the place goes to chat.
-- Who and where, with the spot: "Scout Riell, Westfall 56.7, 47.4" (chat and the map mark's tooltip).
function QL.PlaceLine(st) return L.DQ_PIN_WHERE:format(st.by or st.zone or "", st.zone or "", st.x, st.y) end

function QL:Waypoint(st, map)
  local where = QL.PlaceLine(st)
  if map and C_Map.CanSetUserWaypointOnMap and C_Map.CanSetUserWaypointOnMap(map) and UiMapPoint then
    C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(map, st.x / 100, st.y / 100))
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
    ns:Print(L.DQ_PIN_SET:format(where))
    return "waypoint"
  end
  ns:Print(where)
  return "chat"
end

-- Steps for later dungeons (U136, U140; the owner, 10 Nov 2026): for each dungeon of a chapter after n (once, by its
-- base key: Blackrock Depths is in two), the next step before the run of each of its prequest chains not done yet, once
-- your level reaches that step's level and it is within chapter n's cap. A chain under way counts until it is done (its
-- step in your log too), whatever its level, and comes first; a chain two quests share is one step. Quests you only pick up wait for their dungeon's own
-- chapter. The next chapter's dungeons that may be run now (If you like) and dungeons already cleared are left out.
-- Nearest chapter first: { { x (ChapterList entry), chapter, steps = { { id, name, lvl, k, of (steps before the run),
-- status, under } }, open (steps listed) } }.
function QL:Later(f, n, who)
  local J, chapters = ns.Journey, f.journey.chapters
  local ch = chapters[n]
  if not ch then return {} end
  who = who or ns.Me()
  local mine, level = Hr:Get(f, who) or {}, Hr:Level(f, who)
  local seen, out = {}, {}
  for _, x in ipairs(J:ChapterList(f, n)) do seen[ns.BaseKey(x.key)] = true end
  for m = n + 1, #chapters do
    for _, x in ipairs(J:ChapterList(f, m)) do
      local base = ns.BaseKey(x.key)
      if not x.early and not seen[base] then
        seen[base] = true
        local steps, took = {}, {}
        for _, q in ipairs(J:Cleared(f, x.key) and {} or self:DungeonQuests(f, x.key)) do
          local st = self:Start(q.id) or {}
          if groupOf(st) == "earlier" and statusOf(mine, q.id) == "no" then
            local of = leadIn(st)
            for k = 1, of do
              local s = st.after[k]
              local ss = statusOf(mine, s[1])
              if not stepReady(s, ss) then
                local lvl = s.lvl or st.lvl or x.d[3]
                -- Under way (an earlier step done, or this one in your log): it stays whatever its level (review of
                -- 1.7.0: Blackrock Depths' step 3 is level 59, step 2 level 54).
                local under = k > 1 or ss ~= "no"
                if (under or (lvl <= ch.cap and level >= lvl)) and not took[s[1]] then
                  took[s[1]] = true
                  steps[#steps + 1] = { id = s[1], name = ns.Quests.Name(s[1], s[2]), lvl = lvl, k = k, of = of, status = ss, under = under }
                end
                break
              end
            end
          end
        end
        if #steps > 0 then
          table.sort(steps, function(a, b)
            if a.under ~= b.under then return a.under end
            if a.lvl ~= b.lvl then return a.lvl < b.lvl end
            return a.name < b.name
          end)
          out[#out + 1] = { x = x, chapter = m, steps = steps, open = #steps }
        end
      end
    end
  end
  return out
end

-- A later dungeon's first step in words (U140): "Testing the Wells: open now." or, for a chain under way, "The Defias
-- Brotherhood, step 3 of 6."; the others are on its Dungeon page (a second one ran out of the row; check of 10 Nov 2026).
function QL.LaterLine(e)
  local s = e.steps[1]
  if s.k == 1 and s.status == "no" then return L.LATER_NOW:format(s.name) end
  return L.LATER_STEP:format(s.name, s.k, s.of)
end

-- "Pick up 2 quests in Westfall before the run.", for the quests that start at these starts (each zone once).
function QL.PickText(starts)
  local zones, seen = {}, {}
  for _, st in ipairs(starts) do
    if st.zone and not seen[st.zone] then seen[st.zone] = true; zones[#zones + 1] = st.zone end
  end
  local n = #starts == 1 and L.DQ_1_QUEST or L.DQ_N_QUESTS:format(#starts)
  return #zones > 0 and L.TOAST_DQ_PICK_IN:format(n, table.concat(zones, L.AND)) or L.TOAST_DQ_PICK:format(n)
end

-- The reminder (U79, folds in U69): once per dungeon of the current or the next chapter, when its first quest to pick
-- up opens to you (your own chapter's dungeons only) or you reach a chain's next step's level. Never in combat (it
-- waits), never twice (ns.char.dqToasted).
function QL:Remind(level)
  local f = F:Current()
  level = tonumber(level) or UnitLevel("player")
  if not f or not level then return end
  if ns.Combat:InCombat() then
    if not self.remindLater then
      self.remindLater = true
      ns.Combat:AfterCombat(function() QL.remindLater = nil; QL:Remind(level) end)
    end
    return
  end
  ns.char.dqToasted = ns.char.dqToasted or {}
  local J, cur = ns.Journey, ns.Journey:CurrentIndex(f)
  for n = cur, cur + 1 do
    for _, x in ipairs(f.journey.chapters[n] and J:ChapterList(f, n) or {}) do
      local key = ns.BaseKey(x.key)
      local g = not ns.char.dqToasted[key] and self:Groups(f, x.key)
      if g then
        local starts, chain, onMap = {}, nil, {}
        -- (Quests you only pick up: for your own chapter's dungeons, not the next one's; the owner, 10 Nov 2026.)
        for _, q in ipairs(n == cur and g.pick or {}) do
          if q.status == "no" and level >= opensAt(q.start, x.d[3]) then
            starts[#starts + 1] = q.start
            onMap[#onMap + 1] = { start = q.start, name = q.name }
          end
        end
        for _, q in ipairs(g.earlier) do
          if not chain and q.status == "no" then
            for k, s in ipairs(q.steps) do
              if k > leadIn(q.start) then break end -- (a step inside is done in the run)
              if not stepReady(s.start, s.status) then
                -- (At the step's own level, as the To do and Coming up: the owner, 10 Nov 2026.)
                if level >= (s.lvl or q.start.lvl or x.d[3]) then
                  chain = s.name
                  onMap[#onMap + 1] = { start = s.start, name = s.name }
                end
                break
              end
            end
          end
        end
        if #starts > 0 or chain then
          ns.char.dqToasted[key] = true
          local parts = {}
          if #starts > 0 then parts[1] = QL.PickText(starts) end
          if chain then parts[#parts + 1] = L.TOAST_DQ_CHAIN:format(chain) end
          ns:Toast("dquest", x.d[2], table.concat(parts, " "), function() QL:Open(x.key) end,
            { dungeon = x.key, map = self:ToastMap(onMap, x.d[2]) })
        end
      end
    end
  end
end
-- (At a level-up only, from QL:OnLevelUp: at login a character long past those levels would get a toast for each.)

---------------------------------------------------------------------------
-- Attunements on their page and in the tracker (U374, the owner's grilling of 6 Dec 2026)
---------------------------------------------------------------------------
-- An attunement or key as a Dungeon page row, like a chain's (questRow), with who's status: { id ("att:" .. key),
-- name, att, start, status ("done", "log" once started, "no"), steps = { { id, name, start, status, complete } } }.
-- A key that drops has no steps: its row says it drops inside.
function QL:AttuneRow(f, a, who)
  local h, p = Hr:Get(f, who) or {}, self:Progress(f, a, who)
  local x = { id = "att:" .. a.key, name = a.name, att = a, steps = {},
    start = #a.steps == 0 and { inside = true, obj = L.ATT_DROP_OBJ } or {},
    status = p.done and "done" or ((p.n > 0 or p.at) and "log") or "no" }
  for i, st in ipairs(a.steps) do
    local id = st[1][1]
    for _, qid in ipairs(st[1]) do if statusOf(h, qid) ~= "no" then id = qid end end -- (the one done or in the log)
    x.steps[i] = { id = id, name = ns.Quests.Name(id, st[2]), start = self:StepStart(id), complete = complete(h, id),
      status = (p.done or p.steps[i]) and "done" or (p.at == i and "log") or statusOf(h, id) }
  end
  return x
end

-- The attunements and keys of a place (QL.PlaceOf: the raid, the dungeon a key opens or drops in), as rows for who,
-- whether they can start them yet or not: first on its page's Quests tab.
function QL:AttuneRows(f, key, who)
  local out, base = {}, ns.BaseKey(key)
  for _, a in ipairs(self:Attunements(f)) do
    if QL.PlaceOf(a) == base then
      local x = self:AttuneRow(f, a, who)
      -- others: the other Adventurers who have started it (here only: the tracker would throw them away).
      x.others = {}
      for _, n in ipairs(F:Members(f)) do
        if n ~= who and not ns.Challenges:Fallen(f, n) then
          local o = self:Progress(f, a, n)
          if not o.done and (o.n > 0 or o.at) then x.others[#x.others + 1] = n end
        end
      end
      out[#out + 1] = x
    end
  end
  return out
end

-- who's attunements and keys to work on, on the tracker by itself ("Both"): those they can start and have not
-- finished, with steps (a key that drops has nothing to do but the run). { { a, k (the next step), step (AttuneRow's),
-- place, id (the row's), tracked } }, the tracked one (Track, ns.char.trackAtt) first; finished, it is not listed.
function QL:AttuneNext(f, who)
  local me, out = who or ns.Me(), {}
  local pinned = ns.char and ns.char.trackAtt
  for _, a in ipairs(self:Attunements(f, me)) do
    local row = #a.steps > 0 and self:AttuneRow(f, a, me)
    local k
    for i, s in ipairs(row and row.status ~= "done" and row.steps or {}) do if not k and s.status ~= "done" then k = i end end
    if k then
      local e = { a = a, k = k, step = row.steps[k], place = QL.PlaceOf(a), id = row.id, tracked = a.key == pinned }
      table.insert(out, e.tracked and 1 or #out + 1, e)
    end
  end
  return out
end

-- Track's label for who's attunement or key a, or nil where it has none: one finished, a key that drops (no steps),
-- another Adventurer's (their quests on a Dungeon page), or while watching another character (the tracker is yours).
function QL:TrackLabel(f, a, who)
  if not a or #a.steps == 0 or who ~= ns.Me() or (ns.Watch and ns.Watch.rendering) or self:Progress(f, a, who).done then
    return nil
  end
  return ns.char.trackAtt == a.key and L.ATT_STOP_TRACK or L.ATT_TRACK
end

-- Track / Stop tracking (§4.6): one attunement pinned at a time, kept per character.
function QL:Track(key)
  ns.char.trackAtt = ns.char.trackAtt ~= key and key or nil
  ns.Tracker:Refresh(); ns.Window:Refresh() -- (the book only where it is shown)
end

-- who's raid quests under way (U374): each in their log, as a dungeon quest under way; rows as the log's, with key.
function QL:RaidLog(f, who)
  local me, out = who or ns.Me(), {}
  for _, r in ipairs(ns.RAIDS) do
    local g = self:Groups(f, r[1], me)
    for _, list in ipairs(g and { g.earlier, g.pick, g.inside } or {}) do
      for _, q in ipairs(list) do
        local row = q.status == "log" and logRow(q, 0, math.huge)
        if row then row.key = r[1]; out[#out + 1] = row end
      end
    end
  end
  return out
end

-- Is this quest on a dungeon's list? (Quests.lua: a dungeon's quest is done in the run, U110.)
function QL:IsDungeonQuest(id)
  if not self.dungeonIDs then
    self.dungeonIDs = {}
    for _, quests in pairs(ns.DUNGEON_QUESTS) do for _, q in ipairs(quests) do self.dungeonIDs[q[1]] = true end end
  end
  return self.dungeonIDs[id] == true
end
-- (Addons before 1.5 sent where a dungeon quest started and its XP, QSTART: Comm drops a message nobody handles.)

-- The place an attunement or key belongs to, for its picture (U8, 31 Oct 2026): the raid, the dungeon the key drops in
-- (the Dire Maul key: Dire Maul East, not the Deadmines), or its own key. A place without a picture keeps the icon.
function QL.PlaceOf(a) return a.raid or a.from or a.key end

-- Where an attunement's toast opens the book: a raid's at that raid on the Raids page (U373), a key's at Quests; a
-- raid's at Quests too while Raids is not in the sidebar (before its date): the window would show the Overview.
function QL.AttunePage(a)
  if a.kind == "raid" and ns.Pages:InNav("raids", ns.Pages:Context()) then return "raids#" .. QL.PlaceOf(a) end
  return "quests"
end

-- A level up that opens an attunement: a toast with where to see it (QL.AttunePage). In a fellowship or not.
function QL:OnLevelUp(newLevel)
  newLevel = tonumber(newLevel)
  if not newLevel then return end
  local s = SIDE[UnitFactionGroup("player") or ""]
  for _, a in ipairs(self:NewlyAvailable(s, newLevel - 1, newLevel)) do
    local page = QL.AttunePage(a)
    ns:Toast("attune", L.TOAST_ATTUNE_TITLE:format(a.name), a.kind ~= "raid" and L.TOAST_ATTUNE_KEY
      or page == "quests" and L.TOAST_ATTUNE_RAID_QUESTS or L.TOAST_ATTUNE_RAID, page,
      { dungeon = QL.PlaceOf(a), map = self:AttuneMap(a) })
  end
  self:Remind(newLevel)
end
ns:RegisterEvent("PLAYER_LEVEL_UP", function(_, level) ns.After(ns.LEVEL_UP.attune, function() QL:OnLevelUp(level) end) end)

-- A key picked up or used: share it with the quest log (sent only when something changed).
ns:RegisterEvent("BAG_UPDATE_DELAYED", function() if F:Current() then ns.Quests:Soon() end end)
