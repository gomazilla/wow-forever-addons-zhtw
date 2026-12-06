-- Themes: colours from the mockup (docs/mockup/mockup-logic.js, THEMES and ACCENT).
-- UI code never stores a colour. It paints with a role ("ink", "page1", "accent" ...) through Theme,
-- and Theme:Apply() repaints everything when the theme or the accent changes.
local _, ns = ...
local T = {}
ns.Theme = T

-- card is { hex, alpha } (rgba in the mockup).
T.THEMES = {
  journal = { frame = "2A1C10", side = "24170C", sideInk = "EAD7A8", sideMuted = "A8865A", page1 = "F6EAD0", page2 = "E4CF9F",
    ink = "170E06", ink2 = "21170D", line = "C2A271", card = { "FFFAEB", 0.55 }, light = true },
  night = { frame = "10141C", side = "0C1018", sideInk = "D5DBE8", sideMuted = "7D879C", page1 = "262D3B", page2 = "1B212D",
    ink = "EEE8DA", ink2 = "A9B1C4", line = "3E4A63", card = { "FFFFFF", 0.04 }, light = false },
  alliance = { frame = "10204A", side = "0B1736", sideInk = "E2E8F6", sideMuted = "8A98C0", page1 = "F3E9D2", page2 = "E2D3AE",
    ink = "070A12", ink2 = "0C1017", line = "B8A57C", card = { "FFFCF0", 0.55 }, light = true },
  horde = { frame = "2E0F0B", side = "220A08", sideInk = "F2DCCB", sideMuted = "B08672", page1 = "F3E3CC", page2 = "E2C9A6",
    ink = "120806", ink2 = "180D0A", line = "C29A7A", card = { "FFFAEE", 0.55 }, light = true },
  -- Not a theme to pick: our cards inside the game's own dark windows (the Social window's Adventurers, the calendar's
  -- Gatherings), the same in every theme (the owner's pick, 28 Nov 2026 evening: "Book's cards, dark"): the game's
  -- warm white words on its dark insets, its gold lines. Drawn through T:Dark.
  game = { frame = "0C0A08", side = "0A0806", sideInk = "F2EDE2", sideMuted = "A89A84", page1 = "16130F", page2 = "0F0D0A",
    ink = "F2EDE2", ink2 = "C9C0AE", line = "6B5832", card = { "FFFFFF", 0.06 }, light = false },
}
T.ACCENT = { journey = "C08A2E", leader = "9A2A3A" }
-- The brightest an accent may be as text on parchment (its luma); "accentText" darkens a paler one to it.
T.ACCENT_INK = 0.34

-- Fixed colours of the frame, header and toasts (the same in every theme).
T.FIXED = {
  -- titleGold: the game's own gold (its NORMAL_FONT_COLOR), for a title on dark ground: a slip's, a ribbon's (the
  -- style guide's "black with golden text"; goldText read as cream there, the review of the check of 29 Nov 2026).
  gold = "D8B060", goldText = "FFE6A8", titleGold = "FFD100", chipText = "F3E3BE", dark = "120A04", shade = "0E0802", white = "FFFFFF",
  ribbon1 = "6E140C", ribbon2 = "A82A1C", badge = "B02A1C", studEdge = "2A1A08", muted = "C9B48A",
  bookEdge = "6A4A20", band1 = "6B3A1C", band2 = "3A1E0E", toastTop = "2A1C10", toastText = "E9DCC0", iconLight = "F6DE9A", iconDark = "6A4410",
  -- The one amber for words on parchment, in every theme: "to the floor" (an Adventurer's card, the Chapter page's
  -- standings, the tracker's line), an old addon, the next chain step, a chapter or attunement under way. Darker than
  -- every paper, so UI.Readable and Theme:HexFor take it to 4.6 to 1 there, its hue kept; the Night theme lifts it to
  -- a light amber (DARK_LIFT). (The orange "C8762E" was lighter than the spell book's paper, so nothing darkened it:
  -- "to the floor" almost vanished, reported three times, last in the check of 29 Nov 2026, shots 232 and 269.)
  amberText = "80501A",
}

-- Fonts: Friz Quadrata (WoW's own) everywhere. "book" is the font for prose on the pages; it can differ later.
-- "fancy": Morpheus, the Adventure Guide's font for titles on its dungeon pictures (29 Oct 2026). Forever has the
-- file too; UI.Text falls back to the title font on a client without it.
T.FONT_TITLE = "Fonts\\FRIZQT__.TTF"
T.FONT_BODY = T.FONT_TITLE
T.FONT_BOOK = T.FONT_TITLE
T.FONT_FANCY = "Fonts\\MORPHEUS.TTF"
-- zhTW/zhCN/koKR clients: Friz Quadrata and Morpheus have no CJK glyphs, so use the client's own fonts (zhTW localization).
do
  local loc = GetLocale()
  if (loc == "zhTW" or loc == "zhCN" or loc == "koKR") and STANDARD_TEXT_FONT then
    T.FONT_BODY, T.FONT_BOOK = STANDARD_TEXT_FONT, STANDARD_TEXT_FONT
    T.FONT_TITLE = UNIT_NAME_FONT or STANDARD_TEXT_FONT
    T.FONT_FANCY = DAMAGE_TEXT_FONT or T.FONT_TITLE
  end
end

-- On a Russian client, the game's copies with Cyrillic letters, where the client has them (the plain files have none,
-- so Russian players' names showed as nothing). Only there: elsewhere the book keeps the font files the game itself
-- uses. Settings:Init calls it, before anything is built.
function T:UseFonts()
  if not (GetLocale and GetLocale() == "ruRU") then return end
  local probe = UIParent:CreateFontString()
  probe:SetFont("Fonts\\FRIZQT___CYR.TTF", 12, "")
  if probe:GetFont() then self.FONT_TITLE = "Fonts\\FRIZQT___CYR.TTF" end
  -- (Fancy too: WoW Forever's Morpheus drew a box for every Cyrillic letter, the check of 22 Nov 2026 10:08.)
  self.FONT_BODY, self.FONT_BOOK, self.FONT_FANCY = self.FONT_TITLE, self.FONT_TITLE, self.FONT_TITLE
end

-- How the game's parchment is tinted per theme (r, g, b multiplied with the picture), and how strongly the page
-- colour is laid over it (calms the picture so text stays easy to read).
-- The paper's tint per theme, and the wash over it: none, the spell book's paper exactly as the game shows it (the
-- owner after the check of 28 Nov 2026 15:28: the 0.25 wash looked "blanch" next to the game's spellbook; picked
-- "Exactly the spellbook"). On it even black reads only 5 to 5.5 to 1, so the inks above are near-black in each
-- theme's hue, each 4.6 to 1 or more (T:PaperRGB, the layout check).
T.PAPER_TINT = { journal = { 1, 1, 1 }, night = { 0.32, 0.36, 0.46 }, alliance = { 0.94, 0.96, 1 }, horde = { 1, 0.93, 0.88 },
  game = { 0.092, 0.105, 0.142 } } -- (game: the game's inset ground, about 15, 13, 10)
T.PAPER_WASH = 0.5
T.SPELL_WASH = 0 -- over the spell book's pages (U261; none since the owner, 28 Nov 2026: "Exactly the spellbook")
-- The spell book's page art alone (its mean, measured: 186, 150, 106 under the 0.25 wash in Journal), for the paper's
-- colour on screen: the layout check measures text against it.
T.SPELL_ART = { 166, 122, 72 }
-- The pages' tone for the spell book's plain middle and the page stacks, both lighter and paler than its pages (the
-- owner after the check of 28 Nov 2026: Overview and Dungeons brighter than Chapter, "use a darker tint"). Measured
-- in that check's shots: the pages about 186, 150, 106 under the wash, the plain middle about 220, 193, 141.
T.PAPER_DEEP = { 0.79, 0.68, 0.61 }
-- The light parchment picture (the loose page Media\SlipPage, about 242, 220, 181) to the spell book's own colour (166,
-- 122, 72): one parchment in the whole addon and in the game's windows (the owner, 28 Nov 2026: "All parchment should
-- have the same colour in the entire ... addon and where the addon is part of the game").
T.LIGHT_PAPER_DEEP = { 166 / 242, 122 / 220, 72 / 181 }

T.accent = T.ACCENT.journey
T.painters = {}

function T:Horde()
  if self.forceKey then return self.forceKey == "horde" end -- /jtf tour's Horde shots, on any character
  return UnitFactionGroup("player") == "Horde"
end

-- The setting "faction" becomes the alliance or horde theme. Inside T:Dark, "game".
function T:Key()
  if (self.dark or 0) > 0 then return "game" end
  if self.forceKey then return self.forceKey end -- /jtf tour shows the Horde theme on any character
  local key = ns.Settings:Get("theme")
  if key == "faction" then return self:Horde() and "horde" or "alliance" end
  return self.THEMES[key] and key or "journal"
end

function T:Current() return self.THEMES[self:Key()] end

-- A role, a fixed colour name or a hex string -> r, g, b, a
-- The status colours (done, behind, warning) are dark for parchment; on the Night theme's dark pages the same hex
-- was hard to read (the Overview counts; seen in the tour), so they are lifted there.
-- The dungeon roles' colours (Rules/Journey.lua ROLE_COLOR) too: Bridge in dark blue was hard to read (28 Oct 2026).
T.DARK_LIFT = { ["3E7A3A"] = "7FD08A", ["2E7A3E"] = "7FD08A", ["B0321E"] = "F07A64", ["B8742A"] = "E8A85A",
  ["2E6FA8"] = "7FB4E8", ["A8761E"] = "F0C860", ["2F6FAE"] = "8CC0F0", ["4F7F3F"] = "A8D090", ["963A0E"] = "F4C477",
  ["80501A"] = "E8A85A" }

-- The colour a hex string is drawn in on this theme (for |cff colour codes in text).
function T:HexFor(hex)
  if self:Current().light then return self:ReadableHex(hex) end
  return self.DARK_LIFT[hex:upper()] or hex
end

function T:RGBA(role, alpha)
  local v
  if role == "accentText" then
    local r, g, b = ns.Hex(self.accent)
    if not self:Current().light then
      -- Text in the accent colour on the Night theme's dark pages: lifted halfway to white ("Leader" in dark green or
      -- red could hardly be read; 28 Oct 2026).
      return r + (1 - r) * 0.5, g + (1 - g) * 0.5, b + (1 - b) * 0.5, alpha or 1
    end
    -- On parchment a pale accent (the journey's gold, a gold banner) is darkened until it reads (the gold headings
    -- measured 1.6 to 1 against the page in the check of 18 Nov 2026, 2.5 to 1 in the check of 28 Nov 2026 15:28).
    return self:Readable(r, g, b, alpha or 1, true) -- (text on the paper: darkened also where it is lighter than it)
  end
  if role == "accent" then v = self.accent
  else
    v = self:Current()[role] or self.FIXED[role] or role
    if type(v) == "string" and not self:Current().light then v = self.DARK_LIFT[v:upper()] or v end
  end
  if type(v) == "table" then
    local r, g, b = ns.Hex(v[1])
    return r, g, b, alpha or v[2]
  end
  local r, g, b = ns.Hex(v)
  return r, g, b, alpha or 1
end

-- Painters run now and on every Apply(). One registered inside T:Dark runs inside it each time.
function T:Register(fn)
  if (self.dark or 0) > 0 then
    local inner = fn
    fn = function(t) return t:Dark(inner, t) end
  end
  table.insert(self.painters, fn)
  fn(self)
end

-- fn(...) with every colour taken from the "game" palette, whatever the theme: what it builds and paints, and every
-- painter it registers, on each Apply too (our cards in the game's dark windows: the owner's pick, 28 Nov 2026).
-- (An error in fn ends the dark first, and goes on with its own stack: the check's Lua errors list where it was.)
local function withStack(e) return tostring(e) .. "\n" .. (debugstack and debugstack(2, 12, 0) or "") end
function T:Dark(fn, ...)
  self.dark = (self.dark or 0) + 1
  local args = { ... }
  local n = select("#", ...)
  local out = { xpcall(function() return fn(unpack(args, 1, n)) end, withStack) }
  self.dark = self.dark - 1
  if not out[1] then error(out[2], 0) end
  return unpack(out, 2, table.maxn(out))
end

function T:Apply()
  for _, fn in ipairs(self.painters) do fn(self) end
end

function T:SetAccent(hex)
  if hex == self.accent then return end
  self.accent = hex
  self:Apply()
end

-- The page's paper on screen in this theme, 0 to 1 (the spell book's art in the theme's tint under its wash; the
-- flat sheets are the right page itself, the slips' plain middle in PAPER_DEEP comes to the same).
local papers = {} -- (per theme: the colour does not change while the addon runs)
function T:PaperRGB(key)
  key = key or self:Key()
  local p = papers[key]
  if not p then
    local tint, page = self.PAPER_TINT[key] or self.PAPER_TINT.journal, (self.THEMES[key] or self.THEMES.journal).page1
    local pr, pg, pb = ns.Hex(page)
    local w, a = self.SPELL_WASH, self.SPELL_ART
    p = { (1 - w) * a[1] / 255 * tint[1] + w * pr, (1 - w) * a[2] / 255 * tint[2] + w * pg, (1 - w) * a[3] / 255 * tint[3] + w * pb }
    papers[key] = p
  end
  return p[1], p[2], p[3]
end
-- Relative luminance (WCAG) of a colour 0 to 1, and the contrast of two.
local function lin(c) return c <= 0.03928 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4 end
function T.Luma(r, g, b) return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b) end
function T.Contrast(r1, g1, b1, r2, g2, b2)
  local a, b = T.Luma(r1, g1, b1), T.Luma(r2, g2, b2)
  if a < b then a, b = b, a end
  return (a + 0.05) / (b + 0.05)
end

-- Text on the paper that reads: a colour meant for the paper (darker than it on a light theme) that reads under READ
-- after its fading is drawn whole and darkened until it does, its hue kept (the owner after the check of 28 Nov 2026
-- 15:28: "WHY CAN'T YOU JUST MAKE THINGS READABLE"; class names, the accent, faded lines measured 1.3 to 3.3 to 1).
-- Light text (on a plate of its own) and the Night theme are left as they are.
T.READ = 4.6
-- force: a colour inside a text in ink (a class colour, a state's green), darkened also where it is lighter than the
-- paper (the priest's white, the mage's light blue: a light colour in dark words is exactly what cannot be read).
local answers = {} -- (theme, colour and force: its answer; a theme's change asks it some 20,000 times: 0.6 s in the check
-- of 28 Nov 2026 16:32)
function T:Readable(r, g, b, a, force)
  a = a or 1
  local key = ("%s%.4f,%.4f,%.4f,%.4f%s"):format(self:Key(), r, g, b, a, force and "!" or "")
  local hit = answers[key]
  if hit then return hit[1], hit[2], hit[3], hit[4] end
  local rr, gg, bb, aa = self:ReadableNow(r, g, b, a, force)
  answers[key] = { rr, gg, bb, aa }
  return rr, gg, bb, aa
end
-- On the light themes ink is darkened toward black; on Night, whose pages are dark, lifted toward white (the check of
-- 28 Nov 2026 19:09: Online, AFK and Old addon read 3.6 to 4 to 1 there). k 1 is the colour as given.
function T:ReadableNow(r, g, b, a, force)
  local pr, pg, pb = self:PaperRGB()
  local light = self:Current().light
  if not force and (T.Luma(r, g, b) < T.Luma(pr, pg, pb)) ~= (light and true or false) then return r, g, b, a end
  local function at(k)
    if light then return r * k, g * k, b * k end
    return r + (1 - r) * (1 - k), g + (1 - g) * (1 - k), b + (1 - b) * (1 - k)
  end
  local function reads(k, al)
    local cr, cg, cb = at(k)
    return T.Contrast(al * cr + (1 - al) * pr, al * cg + (1 - al) * pg, al * cb + (1 - al) * pb, pr, pg, pb) >= T.READ
  end
  if reads(1, a) then return r, g, b, a end
  if reads(1, 1) then return r, g, b, 1 end
  local lo, hi = 0, 1
  for _ = 1, 12 do
    local mid = (lo + hi) / 2
    if reads(mid, 1) then lo = mid else hi = mid end
  end
  local cr, cg, cb = at(lo)
  return cr, cg, cb, 1
end
-- The same for a hex colour in text (|cff codes): a class colour, an item's quality, a state's colour.
local readable = {} -- (theme .. hex: its readable hex; a list's names ask again at every refresh)
function T:ReadableHex(hex)
  local key = self:Key() .. hex
  local done = readable[key]
  if done then return done end
  local r, g, b = ns.Hex(hex)
  local rr, gg, bb = self:Readable(r, g, b, 1, true)
  done = (rr == r and gg == g and bb == b) and hex
    or ("%02X%02X%02X"):format(math.floor(rr * 255 + 0.5), math.floor(gg * 255 + 0.5), math.floor(bb * 255 + 0.5))
  readable[key] = done
  return done
end

function T:TextColor(fs, role, alpha)
  self:Register(function() fs:SetTextColor(self:Readable(self:RGBA(role, alpha))) end)
end

function T:Fill(tex, role, alpha)
  self:Register(function() tex:SetColorTexture(self:RGBA(role, alpha)) end)
end

function T:Backdrop(frame, bgRole, bgAlpha, borderRole, borderAlpha)
  self:Register(function()
    if bgRole then frame:SetBackdropColor(self:RGBA(bgRole, bgAlpha)) end
    if borderRole then frame:SetBackdropBorderColor(self:RGBA(borderRole, borderAlpha)) end
  end)
end

-- A texture that fades from one colour to another. c1 and c2 are { role, alpha }.
function T:Gradient(tex, orientation, c1, c2)
  self:Register(function() ns.UI.SetGradient(tex, orientation, { self:RGBA(c1[1], c1[2]) }, { self:RGBA(c2[1], c2[2]) }) end)
end

ns:On("SETTING", function(key) if key == "theme" then T:Apply() end end)
