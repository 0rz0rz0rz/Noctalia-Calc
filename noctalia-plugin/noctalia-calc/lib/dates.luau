--!nonstrict
-- Calendar maths on day numbers (days since 1970-01-01, Gregorian), so no clock change or time zone can shift a result.
-- A date is { year, month, day }.

local M = {}

M.options = { format = "auto" }
M.MIN_YEAR, M.MAX_YEAR = 1, 9999

M.MONTHS = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November",
             "December" }
M.WEEKDAYS = { "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday" }

local floor = math.floor

local function whole(x) return floor(x) end

function M.isLeap(year)
  return year % 4 == 0 and (year % 100 ~= 0 or year % 400 == 0)
end

function M.monthDays(year, month)
  if month == 2 then return M.isLeap(year) and 29 or 28 end
  return (month == 4 or month == 6 or month == 9 or month == 11) and 30 or 31
end

function M.isValid(date)
  return date.year >= M.MIN_YEAR and date.year <= M.MAX_YEAR and date.month >= 1 and date.month <= 12
    and date.day >= 1 and date.day <= M.monthDays(date.year, date.month)
end

-- Howard Hinnant's days_from_civil and civil_from_days.
function M.toDays(date)
  local y = date.month <= 2 and date.year - 1 or date.year
  local era = floor(y / 400)
  local yearOfEra = y - era * 400
  local dayOfYear = floor((153 * (date.month + (date.month > 2 and -3 or 9)) + 2) / 5) + date.day - 1
  return whole(era * 146097 + yearOfEra * 365 + floor(yearOfEra / 4) - floor(yearOfEra / 100) + dayOfYear - 719468)
end

function M.fromDays(days)
  local z = days + 719468
  local era = floor(z / 146097)
  local dayOfEra = z - era * 146097
  local yearOfEra = floor((dayOfEra - floor(dayOfEra / 1460) + floor(dayOfEra / 36524) - floor(dayOfEra / 146096)) / 365)
  local dayOfYear = dayOfEra - (365 * yearOfEra + floor(yearOfEra / 4) - floor(yearOfEra / 100))
  local shifted = floor((5 * dayOfYear + 2) / 153)
  local month = shifted < 10 and shifted + 3 or shifted - 9
  return { year = whole(yearOfEra + era * 400 + (month <= 2 and 1 or 0)), month = whole(month),
           day = whole(dayOfYear - floor((153 * shifted + 2) / 5) + 1) }
end

function M.today()
  local now = os.date("*t")
  return { year = now.year, month = now.month, day = now.day }
end

-- 1 = Monday ... 7 = Sunday
function M.weekday(date)
  return whole((M.toDays(date) + 3) % 7) + 1
end

-- ISO 8601 week: week, year it belongs to.
function M.week(date)
  local thursday = M.fromDays(M.toDays(date) - M.weekday(date) + 4)
  local first = M.toDays({ year = thursday.year, month = 1, day = 1 })
  return floor((M.toDays(thursday) - first) / 7) + 1, thursday.year
end

function M.dayOfYear(date)
  return M.toDays(date) - M.toDays({ year = date.year, month = 1, day = 1 }) + 1
end

-- Years and months first, then the days: Jan 31 + 1 month is the last day of February.
function M.add(date, years, months, days)
  local index = (date.year + years) * 12 + (date.month - 1) + months
  local year, month = floor(index / 12), index % 12 + 1
  if year < M.MIN_YEAR or year > M.MAX_YEAR then return nil end
  local moved = { year = whole(year), month = whole(month), day = math.min(date.day, M.monthDays(year, month)) }
  local result = M.fromDays(M.toDays(moved) + days)
  return M.isValid(result) and result or nil
end

-- Full years, months and days from a to b (a <= b): the largest steps `add` can take without passing b.
local function split(a, b)
  local months = (b.year - a.year) * 12 + b.month - a.month
  if months > 0 and M.toDays(M.add(a, 0, months, 0)) > M.toDays(b) then months = months - 1 end
  local reached = M.toDays(M.add(a, 0, months, 0))
  return floor(months / 12), months % 12, M.toDays(b) - reached
end

-- Mondays to Fridays among the days first ... last (day numbers, both counted).
local function workdays(first, last)
  local count = last - first + 1
  if count <= 0 then return 0 end
  local result = floor(count / 7) * 5
  local weekday = (first + 3) % 7  -- 0 = Monday
  for i = 0, count % 7 - 1 do
    if (weekday + i) % 7 < 5 then result = result + 1 end
  end
  return whole(result)
end

function M.difference(a, b, countLast)
  local from, to = M.toDays(a), M.toDays(b)
  local backwards = to < from
  if backwards then a, b, from, to = b, a, to, from end
  local extra = countLast and 1 or 0
  local days = to - from + extra
  local finish = M.fromDays(to + extra)
  local years, months, rest = split(a, finish)
  return { backwards = backwards, days = days, years = years, months = months, rest = rest,
           weeks = floor(days / 7), weekRest = days % 7, workdays = workdays(from, to - 1 + extra) }
end

-- ---------------------------------------------------------------- text

local ISO_LANGUAGES = { sv = true, lt = true, hu = true, ja = true, zh = true, ko = true, mn = true }
local DOT_LANGUAGES = { de = true, pl = true, cs = true, sk = true, ru = true, uk = true, fi = true, nb = true, nn = true,
                        no = true, da = true, tr = true, ro = true, bg = true, et = true, lv = true, sl = true, hr = true,
                        sr = true, is = true, be = true, mk = true, ka = true, hy = true, kk = true, az = true }

M.FORMATS = { "dmy.", "dmy/", "mdy/", "ymd-" }
M.FORMAT_LABELS = { ["dmy."] = "31.12.2026", ["dmy/"] = "31/12/2026", ["mdy/"] = "12/31/2026", ["ymd-"] = "2026-12-31" }
M.PLACEHOLDERS = { ["dmy."] = "DD.MM.YYYY", ["dmy/"] = "DD/MM/YYYY", ["mdy/"] = "MM/DD/YYYY", ["ymd-"] = "YYYY-MM-DD" }

local function localeFormat()
  local name = "C"
  for _, variable in ipairs({ "LC_ALL", "LC_TIME", "LANG" }) do
    local value = noctalia.getenv(variable)
    if type(value) == "string" and value ~= "" then name = value break end
  end
  local language, country = string.match(name, "^(%a+)_?(%a*)")
  if country == "US" or country == "PH" then return "mdy/" end
  if language == nil or language == "C" or language == "POSIX" or country == "CA" or ISO_LANGUAGES[language] then return "ymd-" end
  if DOT_LANGUAGES[language] or country == "CH" then return "dmy." end
  return "dmy/"
end

function M.style()
  local choice = M.options.format
  if M.FORMAT_LABELS[choice] then return choice end
  return localeFormat()
end

function M.format(date)
  local style = M.style()
  local y, m, d = string.format("%04.0f", date.year), string.format("%02.0f", date.month), string.format("%02.0f", date.day)
  local mark = string.sub(style, 4)
  local order = { d = d, m = m, y = y }
  return order[string.sub(style, 1, 1)] .. mark .. order[string.sub(style, 2, 2)] .. mark .. order[string.sub(style, 3, 3)]
end

function M.long(date)
  return string.format("%s, %.0f %s %.0f", M.WEEKDAYS[M.weekday(date)], date.day, M.MONTHS[date.month], date.year)
end

-- 31.12.2026, 31.12.26, 2026-12-31, 12/31/2026 (in the chosen order), 31 Dec 2026, today, +10. nil when it is no date.
function M.parse(text)
  local s = string.lower(string.match(tostring(text or ""), "^%s*(.-)%s*$"))
  if s == "" then return nil end
  if s == "today" then return M.today() end
  if s == "tomorrow" or s == "yesterday" then return M.fromDays(M.toDays(M.today()) + (s == "tomorrow" and 1 or -1)) end
  local sign, count = string.match(s, "^([+-])(%d%d?%d?%d?%d?)$")
  if sign then return M.add(M.today(), 0, 0, tonumber(count) * (sign == "-" and -1 or 1)) end

  local date
  local y, m, d = string.match(s, "^(%d%d%d%d)[%-./](%d%d?)[%-./](%d%d?)$")
  if y then
    date = { year = y, month = m, day = d }
  else
    local first, second, year = string.match(s, "^(%d%d?)[%-./ ]+(%d%d?)[%-./ ]*(%d*)$")
    if first then
      if string.sub(M.style(), 1, 1) == "m" then first, second = second, first end
      date = { day = first, month = second, year = year }
    else
      local name
      first, name, year = string.match(s, "^(%d%d?)%.?%s*(%a%a%a+)%.?,?%s*(%d*)$")
      if not first then name, first, year = string.match(s, "^(%a%a%a+)%.?%s*(%d%d?),?%s*(%d*)$") end
      if not first then return nil end
      for index, month in ipairs(M.MONTHS) do
        if string.sub(string.lower(month), 1, #name) == name then date = { day = first, month = index, year = year } end
      end
      if not date then return nil end
    end
  end
  if date.year == "" then
    date.year = M.today().year
  elseif #tostring(date.year) == 2 then  -- 26 is 2026, 85 is 1985
    local short = tonumber(date.year)
    date.year = short + (short <= (M.today().year + 20) % 100 and 2000 or 1900)
  elseif #tostring(date.year) ~= 4 then
    return nil
  end
  date = { year = whole(tonumber(date.year)), month = whole(tonumber(date.month)), day = whole(tonumber(date.day)) }
  return M.isValid(date) and date or nil
end

return M
