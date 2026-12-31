--!nonstrict
-- Dates: the time between two of them, and a date some years, months, weeks or days away.

local dates = require("../lib/dates.luau")
local numbers = require("../lib/numbers.luau")
local store = require("../lib/store.luau")
local kit = require("../ui/kit.luau")

local M = {}
local S = store.S
local STEPS = { { "years", "Years" }, { "months", "Months" }, { "weeks", "Weeks" }, { "days", "Days" } }
local MAX_STEP = 999999

local function plural(count, word)
  return string.format("%.0f %s%s", count, word, count == 1 and "" or "s")
end

local function setDate(field, date)
  S.date[field] = { value = date, text = date and dates.format(date) or "" }
  S.copied = ""
  store.renew("date-" .. field)
end

-- Today is only filled in once per opening, so a date someone typed stays.
function M.prepare()
  for _, field in ipairs({ "from", "start" }) do
    if not S.date[field] or not S.date[field].value then setDate(field, dates.today()) end
  end
  if not S.date.to then S.date.to = { text = "" } end
end

-- The options changed how dates are written.
function M.rewrite()
  for _, field in ipairs({ "from", "to", "start" }) do
    local entry = S.date[field]
    if entry and entry.value then setDate(field, entry.value) end
  end
end

local function calendar(ctx, field)
  local open = S.calendar
  local picked, today = S.date[field].value, dates.today()
  local function move(months)
    local index = open.year * 12 + open.month - 1 + months
    local year = math.floor(index / 12)
    if year >= dates.MIN_YEAR and year <= dates.MAX_YEAR then open.year, open.month = year, math.floor(index % 12) + 1 end
    ctx.render()
  end
  local rows = {
    ui.row({ key = "month-row", gap = 4, align = "center" }, {
      kit.iconButton("year-back", "chevrons-left", "Previous year", function() move(-12) end),
      kit.iconButton("month-back", "chevron-left", "Previous month", function() move(-1) end),
      ui.label({ text = string.format("%s %.0f", dates.MONTHS[open.month], open.year), fontWeight = "bold", textAlign = "center", flexGrow = 1 }),
      kit.iconButton("month-on", "chevron-right", "Next month", function() move(1) end),
      kit.iconButton("year-on", "chevrons-right", "Next year", function() move(12) end),
    }),
  }
  local names = {}
  for i, name in ipairs(dates.WEEKDAYS) do
    names[i] = kit.muted(string.sub(name, 1, 2), { key = "weekday:" .. i, flexGrow = 1, textAlign = "center" })
  end
  table.insert(rows, ui.row({ key = "weekdays", gap = 4 }, names))
  local first = dates.weekday({ year = open.year, month = open.month, day = 1 })
  local count = dates.monthDays(open.year, open.month)
  for week = 0, 5 do  -- always six rows: the panel must not change its height from month to month
    local cells = {}
    for weekday = 1, 7 do
      local day = week * 7 + weekday - first + 1
      local inside = day >= 1 and day <= count
      local isPicked = inside and picked and picked.year == open.year and picked.month == open.month and picked.day == day
      local isToday = inside and today.year == open.year and today.month == open.month and today.day == day
      table.insert(cells, ui.button({ key = "day:" .. weekday, text = inside and string.format("%.0f", day) or " ", enabled = inside, height = 30, flexGrow = 1,
                                      fontSize = kit.FONT.body, variant = isPicked and "primary" or isToday and "outline" or "ghost",
                                      onClick = function()
                                        if not inside then return end
                                        S.calendar = nil
                                        setDate(field, { year = open.year, month = open.month, day = day })
                                        ctx.render()
                                      end }))
    end
    table.insert(rows, ui.row({ key = "week:" .. week, gap = 4 }, cells))
  end
  return ui.column({ key = "calendar", gap = 4 }, rows)
end

local function dateField(ctx, field, label, focus)
  local entry = S.date[field]
  local isOpen = S.calendar ~= nil and S.calendar.field == field
  local hint, tint = "", nil
  if entry.value then
    hint = dates.long(entry.value)
  elseif entry.text ~= "" then
    hint, tint = "Not a date yet. Write it like " .. dates.format(dates.today()), "error"
  else
    hint = "Type a date or pick one"
  end
  local children = {
    ui.row({ key = field .. "-row", gap = 8, align = "center" }, {
      ui.column({ width = 48, align = "start" }, { kit.muted(label) }),
      ui.input({ key = store.inputKey("date-" .. field), value = entry.text, placeholder = dates.PLACEHOLDERS[dates.style()], flexGrow = 1,
                 focus = focus, tooltip = kit.named(label),
                 onChange = function(text)
                   entry.text, entry.value, S.copied = text, dates.parse(text), ""
                   if isOpen and entry.value then S.calendar.year, S.calendar.month = entry.value.year, entry.value.month end
                   ctx.render()
                 end }),
      ui.button({ key = field .. "-today", text = "Today", variant = "ghost", controlSize = "sm",
                  onClick = function() S.calendar = nil setDate(field, dates.today()) ctx.render() end }),
      kit.iconButton(field .. "-pick", "calendar", isOpen and "Close the calendar" or "Pick a date", function()
        local at = entry.value or dates.today()
        S.calendar = not isOpen and { field = field, year = at.year, month = at.month } or nil
        ctx.render()
      end, { variant = isOpen and "primary" or "outline" }),
    }),
    kit.muted(hint, { key = field .. "-hint", color = tint }),
  }
  if isOpen then table.insert(children, calendar(ctx, field)) end
  return ui.column({ key = "field:" .. field, gap = 6 }, children)
end

local function factRow(label, value)
  return ui.row({ key = "fact:" .. label, gap = 8, align = "center" }, {
    kit.muted(label, { flexGrow = 1 }), ui.label({ text = value, fontSize = kit.FONT.body }),
  })
end

local function resultCard(ctx, title, plain, rows)
  local children = { ui.row({ key = "headline", gap = 8, align = "center" }, {
    kit.copyButton(ctx, "copy-date", plain),
    ui.label({ key = "date-result", text = title, color = "primary", fontWeight = "bold", textAlign = "end", flexGrow = 1, maxLines = 2,
               fontSize = kit.fit(title, kit.PANEL_WIDTH - 110, 24, 15) }),
  }) }
  if ctx.S.calendar then rows = {} end  -- with the open calendar the panel would get too tall
  if #rows > 0 then table.insert(children, ui.separator({ color = "outline_variant" })) end
  for _, row in ipairs(rows) do table.insert(children, row) end
  return kit.card({ key = "date-card" }, children)
end

local function difference(ctx)
  local from, to = S.date.from.value, S.date.to.value
  local children = {
    kit.card({ key = "between", gap = 12 }, {
      dateField(ctx, "from", "From"), dateField(ctx, "to", "To", true),
      kit.toggleRow("count-last", "Count the last day too", S.countLast, function(on) S.countLast, S.copied = on, "" store.save() ctx.render() end),
    }),
  }
  if not from or not to then return children end
  local gap = dates.difference(from, to, S.countLast)
  local parts = {}
  if gap.years > 0 then table.insert(parts, plural(gap.years, "year")) end
  if gap.months > 0 then table.insert(parts, plural(gap.months, "month")) end
  if gap.rest > 0 then table.insert(parts, plural(gap.rest, "day")) end
  local title = numbers.format(gap.days + 0.0) .. (gap.days == 1 and " day" or " days")
  local rows = {}
  if gap.years + gap.months > 0 then table.insert(rows, factRow("Calendar", table.concat(parts, ", "))) end
  if gap.days >= 7 then
    table.insert(rows, factRow("Weeks", plural(gap.weeks, "week") .. (gap.weekRest > 0 and ", " .. plural(gap.weekRest, "day") or "")))
  end
  if gap.days > 0 then table.insert(rows, factRow("Monday to Friday", plural(gap.workdays, "day"))) end
  if gap.backwards then table.insert(rows, kit.muted("The second date is the earlier one.")) end
  table.insert(children, resultCard(ctx, title, string.format("%.0f", gap.days), rows))
  return children
end

local function steps()
  local list = {}
  for _, step in ipairs(STEPS) do
    local text = S.steps[step[1]] or ""
    local value = text == "" and 0 or tonumber(string.match(text, "^%s*(%d+)%s*$") or "")
    if not value or value > MAX_STEP then return nil end
    list[step[1]] = value
  end
  return list
end

local function stepRow(ctx, id, label, focus)
  local function change(by)
    local value = tonumber(S.steps[id] or "") or 0
    S.steps[id] = string.format("%.0f", math.max(0, math.min(MAX_STEP, math.floor(value) + by)))
    S.copied = ""
    store.renew("step-" .. id)
    ctx.render()
  end
  return ui.row({ key = "step:" .. id, gap = 8, align = "center" }, {
    ui.label({ text = label, fontSize = kit.FONT.body, flexGrow = 1 }),
    kit.iconButton(id .. "-less", "minus", "Less", function() change(-1) end, { variant = "outline" }),
    ui.input({ key = store.inputKey("step-" .. id), value = S.steps[id] or "", placeholder = "0", width = 84, controlSize = "sm", focus = focus,
               tooltip = kit.named(label), onChange = function(text) S.steps[id], S.copied = text, "" ctx.render() end }),
    kit.iconButton(id .. "-more", "plus", "More", function() change(1) end, { variant = "outline" }),
  })
end

local function shift(ctx)
  local rows = {
    dateField(ctx, "start", "Start"),
    kit.tabs("direction", { { "add", "Add", "plus" }, { "subtract", "Subtract", "minus" } }, S.subtract and "subtract" or "add",
             function(id) S.subtract, S.copied = id == "subtract", "" ctx.render() end),
  }
  for _, step in ipairs(STEPS) do table.insert(rows, stepRow(ctx, step[1], step[2], step[1] == "days")) end
  local children = { kit.card({ key = "shift", gap = 10 }, rows) }
  local start, by = S.date.start.value, steps()
  if not start then return children end
  if not by then
    table.insert(children, kit.card({ key = "date-card" }, { kit.muted("Use whole numbers up to " .. numbers.format(MAX_STEP + 0.0) .. ".", { color = "error" }) }))
    return children
  end
  local sign = S.subtract and -1 or 1
  local result = dates.add(start, sign * by.years, sign * by.months, sign * (by.weeks * 7 + by.days))
  if not result then
    table.insert(children, kit.card({ key = "date-card" }, { kit.muted("That is outside the years 1 to 9999.", { color = "error" }) }))
    return children
  end
  local week, year = dates.week(result)
  local away = dates.toDays(result) - dates.toDays(dates.today())
  local distance = away == 0 and "Today" or away > 0 and "In " .. plural(away, "day") or plural(-away, "day") .. " ago"
  table.insert(children, resultCard(ctx, dates.format(result), dates.format(result), {
    factRow("Weekday", dates.WEEKDAYS[dates.weekday(result)]),
    factRow("Week", string.format("%.0f of %.0f", week, year)),
    factRow("From today", distance),
  }))
  return children
end

function M.render(ctx)
  M.prepare()
  local children = {
    kit.tabs("date-tab", { { "difference", "Between dates" }, { "add", "Add or subtract" } }, S.dateTab,
             function(id) S.dateTab, S.calendar, S.copied = id, nil, "" store.save() ctx.render() end),
  }
  for _, child in ipairs(S.dateTab == "add" and shift(ctx) or difference(ctx)) do table.insert(children, child) end
  return children
end

return M
