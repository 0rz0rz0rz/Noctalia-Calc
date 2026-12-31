-- The maths, checked on both runtimes: test_logic.py runs this file with `luau` (Noctalia) and with Lua 5.4 (the app).
-- Provided by the runner: load_module(name), environment (locale variables), fixed_today.

local failures, checks = {}, 0
local numbers = load_module("lib/numbers.luau")
local engine = load_module("lib/engine.luau")
local units = load_module("lib/units.luau")
local dates = load_module("lib/dates.luau")

local function check(what, got, wanted)
  checks = checks + 1
  if got ~= wanted then
    table.insert(failures, what .. ": got " .. tostring(got) .. ", wanted " .. tostring(wanted))
  end
end
local function near(what, got, wanted, tolerance)
  checks = checks + 1
  if type(got) ~= "number" or math.abs(got - wanted) > (tolerance or 1e-9) * math.max(1, math.abs(wanted)) then
    table.insert(failures, what .. ": got " .. tostring(got) .. ", wanted " .. tostring(wanted))
  end
end
local function locale(name) environment.LC_NUMERIC, environment.LC_TIME = name, name end
local function shown(text, options)
  local value, problem = engine.calculate(text, options)
  if value then return numbers.format(value) end
  return (problem.incomplete and "... " or "! ") .. problem.message
end

-- ---------------------------------------------------------------- results as they are shown
locale("en_US.UTF-8")
for text, wanted in pairs({
  ["1+2"] = "3", ["2+3*4"] = "14", ["(2+3)*4"] = "20", ["10/4"] = "2.5", ["7/7"] = "1", ["0.1+0.2"] = "0.3",
  ["0.1+0.2-0.3"] = "0", ["4503599627370497-4503599627370496"] = "1", ["1/3"] = "0.333333333333", ["2/3*3"] = "2",
  ["-2^2"] = "-4", ["(-2)^2"] = "4", ["2^3^2"] = "512", ["2^-1"] = "0.5", ["2**10"] = "1024", ["--3"] = "3", ["5*-3"] = "-15",
  ["12 × 3 ÷ 4 − 1"] = "8", ["2(3+4)"] = "14", ["(1+2)(3+4)"] = "21", ["2π"] = "6.28318530718", ["1/2π"] = "1.57079632679",
  ["200+10%"] = "220", ["200-10%"] = "180", ["200*10%"] = "20", ["10%"] = "0.1", ["100+10%+10%"] = "121", ["50%*50%"] = "0.25",
  ["5!"] = "120", ["3!!"] = "720", ["2^3!"] = "64", ["3²"] = "9", ["2³+1"] = "9", ["2⁻¹"] = "0.5", ["10¹²"] = "1 000 000 000 000",
  ["√9"] = "3", ["√9²"] = "9", ["√√16"] = "2", ["2√9"] = "6", ["∛27"] = "3", ["∛-8"] = "! A number is missing", ["cbrt(-8)"] = "-2",
  ["-√4"] = "-2", ["1234567.891"] = "1 234 567.891", ["1,234.5+1"] = "1235.5", ["12,345"] = "12 345", ["1 234+1"] = "1235",
  ["2e3"] = "2000", ["2E-3"] = "0.002", ["2e"] = "5.43656365692", ["1e15"] = "1E15", ["1/8e9"] = "1.25E-10", ["1e300*1e300"] = "! The result is too large",
  ["99999999999999999999"] = "1E20", ["9999999999*9999999999"] = "9.999999998E19", ["2^63"] = "9.22337203685E18", ["-1/3"] = "-0.333333333333",
  ["max(1,5,3)"] = "5", ["min(4,2)"] = "2", ["mean(1,2,3,4)"] = "2.5", ["median(5,1,3)"] = "3", ["median(4,1,3,2)"] = "2.5", ["mod(17,5)"] = "2", ["mod(-1,5)"] = "4",
  ["gcd(84,36)"] = "12", ["lcm(4,6)"] = "12", ["ncr(5,2)"] = "10", ["ncr(50,25)"] = "126 410 606 437 752", ["npr(5,2)"] = "20",
  ["round(2.5)"] = "3", ["round(-2.5)"] = "-3", ["round(3.14159,2)"] = "3.14", ["floor(-1.5)"] = "-2", ["ceil(-1.5)"] = "-1", ["trunc(-1.5)"] = "-1",
  ["log(1000)"] = "3", ["log(8,2)"] = "3", ["log2(1024)"] = "10", ["ln(e)"] = "1", ["exp(0)"] = "1", ["root(32,5)"] = "2", ["root(-27,3)"] = "-3", ["hypot(3,4)"] = "5",
  ["sinh(0)"] = "0", ["tanh(100)"] = "1", ["asinh(sinh(2))"] = "2", ["acosh(cosh(2))"] = "2", ["atanh(tanh(0.5))"] = "0.5", ["abs(-3)"] = "3", ["sign(-3)"] = "-1",
  ["SQRT(16)"] = "4", ["PI"] = "3.14159265359", ["sin(pi)"] = "0", ["cos(pi/2)"] = "0", ["sin(1e-20)"] = "1E-20",
  ["(2+3"] = "5", ["sqrt(16"] = "4", ["2*(3+4*(1+1"] = "22", ["5-5"] = "0", ["-0"] = "0", ["0*-1"] = "0",
  -- what is wrong is said, and typing in the middle of something is not an error
  [""] = "... ", ["12+"] = "... Something is missing at the end", ["2*("] = "... Something is missing at the end", ["sin("] = "... Something is missing at the end",
  ["sin"] = "... sin needs brackets", ["max()"] = "... max needs a value", ["mod(3)"] = "... mod needs 2 values", ["1/0"] = "! Division by zero", ["0^-1"] = "! Division by zero",
  ["sqrt(-1)"] = "! There is no real root of a negative number", ["(-8)^(1/3)"] = "! There is no real power of a negative number here",
  ["2+3)"] = "! There is a ) too many", ["foo"] = "! Unknown name foo", ["2$3"] = "! Unknown character $", ["10%3"] = "! % means percent here, use mod(a, b) for the remainder",
  ["1.2.3"] = "! A number has two decimal signs", ["171!"] = "! The result is too large", ["2.5!"] = "! ! needs a whole number of 0 or more", ["tan(pi/2)"] = "! tan is not defined here",
  ["1,2"] = "! Commas only separate values inside a function", ["2=2"] = "! = only works inside solve()", ["ln(0)"] = "! ln needs a number above 0", ["mod(5,0)"] = "! Division by zero",
  -- higher maths
  ["sum(k^2, k, 1, 10)"] = "385", ["sum(1,2,3)"] = "6", ["prod(k,k,1,5)"] = "120", ["prod(2,3,4)"] = "24", ["sum(1/2^n,n,1,40)"] = "0.999999999999",
  ["integral(x^2, x, 0, 3)"] = "9", ["integral(x^2,0,3)"] = "9", ["integral(sin(x),0,pi)"] = "2", ["integral(1/√x,0,1)"] = "2", ["integral(abs(x),-1,2)"] = "2.5", ["integral(x,3,0)"] = "-4.5",
  ["integral(t*2, t, 0, 2)"] = "4", ["deriv(x^3, x, 2)"] = "12", ["deriv(sin(x),0)"] = "1", ["deriv(x^2,0)"] = "0", ["deriv(t^2,t,3)"] = "6", ["integral(1/x,-1,1)"] = "! Division by zero", ["integral(1/x,0,1)"] = "! This integral has no clear value",
  ["solve(x^2 = 2, x)"] = "1.41421356237", ["solve(x^2-2)"] = "1.41421356237", ["solve(x^2=2,x,-1)"] = "-1.41421356237", ["solve(2x+4=0)"] = "-2", ["solve(cos(x)=x)"] = "0.739085133215",
  ["solve(x^2+1)"] = "! No solution found near 1", ["solve(√x=3)"] = "9", ["solve((x-3)^2)"] = "3", ["solve(y^3=27,y)"] = "3",
  ["sum(k,k,1,1000000)"] = "! This would take too long", ["integral(integral(x*y,x,0,1),y,0,1)"] = "0.25", ["abs(x)"] = "! Unknown name x",
}) do check(text, shown(text), wanted) end

check("degrees", shown("sin(30)", { degrees = true }), "0.5")
check("degrees 180", shown("sin(180)", { degrees = true }), "0")
check("degrees tan", shown("tan(45)", { degrees = true }), "1")
check("degrees tan 90", shown("tan(90)", { degrees = true }), "! tan is not defined here")
check("degrees asin", shown("asin(1)", { degrees = true }), "90")
check("degrees atan2", shown("atan2(1,-1)", { degrees = true }), "135")
check("ans", shown("ans*2", { ans = 21 }), "42")
check("Ans", shown("2Ans", { ans = 21 }), "42")
check("deep brackets", shown(string.rep("(", 500) .. "1"), "! There are too many brackets")
check("many minus signs", shown(string.rep("-", 1500) .. "1"), "! There are too many brackets")
check("too long", shown(string.rep("1+", 1500) .. "1"), "! This is too long")
check("long sum", shown(string.rep("1+", 900) .. "1"), "901")
check("broken UTF-8", shown("2\255"), "! Unknown character")

-- ---------------------------------------------------------------- decimal comma
locale("de_DE.UTF-8")
for text, wanted in pairs({
  ["1,5+1,5"] = "3", ["1/4"] = "0,25", ["1.5*2"] = "3", ["1.234,5"] = "1234,5", ["1.234.567,5"] = "1 234 567,5", [",5"] = "0,5",
  ["max(1,5;2,5)"] = "2,5", ["round(3,14159;2)"] = "3,14", ["integral(x^2;0;3)"] = "9", ["1,2,3"] = "! A number has two decimal signs", ["1,"] = "1",
}) do check("de " .. text, shown(text), wanted) end
check("edit", numbers.edit(1234567.5), "1234567,5")
numbers.options.separator = "point"
check("forced point", numbers.format(1234567.5), "1 234 567.5")
numbers.options.separator, numbers.options.group = "auto", false
check("no groups", numbers.format(1234567.5), "1234567,5")
numbers.options.group, numbers.options.decimals = true, "2"
check("two decimals", numbers.format(1 / 3), "0,33")
check("two decimals, whole", numbers.format(12345), "12 345,00")
check("two decimals, tiny negative", numbers.format(-0.001), "0,00")
check("two decimals, still exact to edit", numbers.edit(0.125), "0,125")
numbers.options.decimals = "auto"
for _, name in ipairs({ "de_CH.UTF-8", "C", "en_GB.UTF-8", "es_MX.UTF-8" }) do locale(name) check(name, numbers.separator(), ".") end
for _, name in ipairs({ "fr_FR.UTF-8", "es_ES.UTF-8", "pt_BR" }) do locale(name) check(name, numbers.separator(), ",") end
for text, wanted in pairs({ ["1.234,5"] = 1234.5, ["1,234.5"] = 1234.5, ["2,5"] = 2.5, ["2.5E3"] = 2500, ["-3"] = -3, ["1.234.567"] = 1234567 }) do
  check("parse " .. text, numbers.parse(text), wanted)
end
for _, text in ipairs({ "", "abc", "1.2.3,4,5", "-", "." }) do check("parse '" .. text .. "'", numbers.parse(text), nil) end
-- Every result can be typed in again.
for _, name in ipairs({ "de_DE", "en_US" }) do
  locale(name)
  for _, value in ipairs({ 0.1, 1234567.25, 1.5e-12, 9.87e22, -42, 1e15, 123456789012 }) do
    near(name .. " round trip", engine.calculate(numbers.edit(value)), value, 1e-11)
    near(name .. " round trip, shown", engine.calculate(numbers.format(value)), value, 1e-11)
  end
end

-- ---------------------------------------------------------------- units
locale("en_US.UTF-8")
local function converted(category, value, from, to)
  local c = units.category(category)
  return units.convert(value, (units.unit(c, from)), (units.unit(c, to)))
end
for _, case in ipairs({
  { "length", 1, "in", "cm", 2.54 }, { "length", 1, "mi", "km", 1.609344 }, { "length", 100, "m", "ft", 328.083989501312 },
  { "area", 1, "ha", "ac", 2.47105381467165 }, { "volume", 1, "galus", "l", 3.785411784 }, { "volume", 1, "galuk", "ptuk", 8 }, { "volume", 1, "ft3", "in3", 1728 },
  { "volume", 1, "cup", "tbsp", 16 }, { "mass", 1, "lb", "g", 453.59237 }, { "mass", 1, "st", "lb", 14 }, { "speed", 100, "kmh", "mph", 62.1371192237334 },
  { "speed", 1, "kn", "kmh", 1.852 }, { "time", 1, "yr", "d", 365.2425 }, { "data", 1, "gib", "mb", 1073.741824 }, { "data", 8, "bit", "b", 1 }, { "datarate", 100, "mbit", "mbyte", 12.5 },
  { "energy", 1, "kwh", "mj", 3.6 }, { "energy", 1, "ftlb", "j", 1.3558179483314 }, { "power", 100, "kw", "ps", 135.962161730390 }, { "power", 1, "hp", "w", 745.69987158227 },
  { "pressure", 1, "atm", "torr", 760 }, { "pressure", 1, "bar", "psi", 14.5037737730209 }, { "force", 1, "lbf", "n", 4.4482216152605 }, { "angle", 180, "deg", "rad", math.pi },
  { "fuel", 5, "l100", "kml", 20 }, { "fuel", 30, "mpgus", "l100", 7.84048611111111 }, { "frequency", 50, "hz", "rpm", 3000 },
}) do near(case[1] .. " " .. case[3] .. " " .. case[4], converted(case[1], case[2], case[3], case[4]), case[5], 1e-12) end
check("0 °C", converted("temperature", 0, "c", "f"), 32)
check("-40 °C", converted("temperature", -40, "c", "f"), -40)
check("100 °F", numbers.format(converted("temperature", 100, "f", "c")), "37.777777778")
check("0 K", numbers.format(converted("temperature", 0, "k", "c")), "-273.15")
check("0 l/100 km", converted("fuel", 0, "l100", "kml"), nil)
local seen = {}
for _, category in ipairs(units.categories) do
  check("category id " .. category.id, seen[category.id], nil)
  seen[category.id] = true
  local ids = {}
  for _, unit in ipairs(category.units) do
    check(category.id .. " unit " .. unit.id, ids[unit.id], nil)
    ids[unit.id] = true
    near(category.id .. " there and back " .. unit.id, units.convert(units.convert(12.5, unit, category.units[1]), category.units[1], unit), 12.5, 1e-8)
  end
  check(category.id .. " defaults", ids[category.from] and ids[category.to], true)
end

-- ---------------------------------------------------------------- dates
local function day(y, m, d) return { year = y, month = m, day = d } end
local function iso(date) return date and string.format("%04.0f-%02.0f-%02.0f", date.year, date.month, date.day) or "nil" end
check("epoch", dates.toDays(day(1970, 1, 1)), 0)
check("2026-12-31", dates.toDays(day(2026, 12, 31)), 20818)
check("weekday", dates.WEEKDAYS[dates.weekday(day(2026, 12, 31))], "Thursday")
check("weekday 1900", dates.WEEKDAYS[dates.weekday(day(1900, 1, 1))], "Monday")
local previous = dates.toDays(day(1599, 12, 31))
for year = 1600, 2400, 7 do  -- every day of these years goes there and back
  for month = 1, 12 do
    for d = 1, dates.monthDays(year, month) do
      local n = dates.toDays(day(year, month, d))
      if iso(dates.fromDays(n)) ~= iso(day(year, month, d)) then check("round trip", iso(dates.fromDays(n)), iso(day(year, month, d))) end
      if (month > 1 or d > 1) and n ~= previous + 1 then check("next day", n, previous + 1) end
      previous = n
    end
  end
end
for _, case in ipairs({ { 2026, 12, 31, 53, 2026 }, { 2027, 1, 1, 53, 2026 }, { 2027, 1, 4, 1, 2027 }, { 2024, 12, 30, 1, 2025 }, { 2021, 1, 3, 53, 2020 } }) do
  local week, year = dates.week(day(case[1], case[2], case[3]))
  check("week of " .. iso(day(case[1], case[2], case[3])), week .. "/" .. year, case[4] .. "/" .. case[5])
end
check("day of year", dates.dayOfYear(day(2024, 12, 31)), 366)
check("Jan 31 + 1 month", iso(dates.add(day(2026, 1, 31), 0, 1, 0)), "2026-02-28")
check("leap day + 1 year", iso(dates.add(day(2024, 2, 29), 1, 0, 0)), "2025-02-28")
check("- 14 months", iso(dates.add(day(2026, 1, 15), 0, -14, 0)), "2024-11-15")
check("+ 90 days", iso(dates.add(day(2026, 12, 31), 0, 0, 90)), "2027-03-31")
check("out of range", dates.add(day(9999, 12, 31), 0, 0, 1), nil)
check("far out of range", dates.add(day(2026, 1, 1), 99999, 0, 0), nil)
local function gap(a, b, last)
  local r = dates.difference(a, b, last)
  return r.days .. "d " .. r.years .. "y " .. r.months .. "m " .. r.rest .. "d w" .. r.workdays .. (r.backwards and " back" or "")
end
check("year", gap(day(2026, 1, 1), day(2027, 1, 1)), "365d 1y 0m 0d w261")
check("same day", gap(day(2026, 1, 1), day(2026, 1, 1)), "0d 0y 0m 0d w0")
check("same day counted", gap(day(2026, 1, 1), day(2026, 1, 1), true), "1d 0y 0m 1d w1")
check("month end", gap(day(2026, 1, 31), day(2026, 3, 1)), "29d 0y 1m 1d w20")
check("weekend", gap(day(2026, 12, 26), day(2026, 12, 28)), "2d 0y 0m 2d w0")
check("backwards", gap(day(2026, 3, 10), day(2026, 3, 1)), "9d 0y 0m 9d w6 back")
check("full year counted", gap(day(2026, 1, 1), day(2026, 12, 31), true), "365d 1y 0m 0d w261")
for _, case in ipairs({
  { "de_DE.UTF-8", "31.12.2026", { "31.12.2026", "31.12.26", "31.12", "31-12-2026", "2026-12-31", "31 Dec 2026", "31. dec 2026", "Dec 31, 2026", "december 31 2026" } },
  { "en_US.UTF-8", "12/31/2026", { "12/31/2026", "12/31", "2026-12-31", "Dec 31" } },
  { "en_GB.UTF-8", "31/12/2026", { "31/12/2026", "31.12.26" } }, { "sv_SE.UTF-8", "2026-12-31", { "2026-12-31" } }, { "C", "2026-12-31", { "2026/12/31" } },
}) do
  locale(case[1])
  check(case[1] .. " format", dates.format(day(2026, 12, 31)), case[2])
  for _, text in ipairs(case[3]) do check(case[1] .. " " .. text, iso(dates.parse(text)), "2026-12-31") end
end
locale("de_DE.UTF-8")
check("85", iso(dates.parse("1.2.85")), "1985-02-01")
check("today", iso(dates.parse("today")), iso(dates.today()))
check("+10", iso(dates.parse("+10")), iso(dates.add(dates.today(), 0, 0, 10)))
for _, text in ipairs({ "", "31.02.2026", "29.2.2027", "32.1.2026", "hello", "1.1.202", "12", "2026-13-01", "1 foo 2026" }) do
  check("no date: " .. text, dates.parse(text), nil)
end
check("long", dates.long(day(2026, 12, 31)), "Thursday, 31 December 2026")

-- ---------------------------------------------------------------- the time one calculation may take
locale("en_US.UTF-8")
local slowest, slowestText = 0, ""
for _, text in ipairs({ "sum(k,k,1,1000000)", "sum(sin(k)^2+cos(k)^2,k,1,59000)", "integral(integral(sin(x*y),x,0,9),y,0,9)", "integral(1/x,0,1)", "solve(x^2+1)",
                        "solve(sum(x^k,k,0,50)=-1)", "integral(sum(x^k,k,0,40),0,1)", string.rep("(", 110) .. "1", "deriv(integral(sin(x)/x,x,1,t),t,2)", "npr(5000,5000)", "1e308-(-1e308)" }) do
  local before = os.clock()
  engine.calculate(text)
  local ms = (os.clock() - before) * 1000
  if ms > slowest then slowest, slowestText = ms, text end
end

print(string.format("%d checks, slowest calculation %.1f ms (%s)", checks, slowest, slowestText))
for _, failure in ipairs(failures) do print("FAILED " .. failure) end
if slowest > BUDGET_MS then print("FAILED over the time budget") end
print(#failures == 0 and slowest <= BUDGET_MS and "ALL OK" or "NOT OK")
