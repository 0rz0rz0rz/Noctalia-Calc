--!nonstrict
-- Units by category. A unit is { id, name, symbol, factor[, offset] }: base = value * factor + offset.
-- `inverse` marks units that count the other way round (l/100 km against km/l): base = factor / value.
-- Factors are the exact definitions (inch, pound, gallon, ...) wherever one exists.

local M = {}

local INCH, FOOT, YARD, MILE, NAUTICAL = 0.0254, 0.3048, 0.9144, 1609.344, 1852
local POUND = 0.45359237
local GRAVITY = 9.80665
local GALLON_US, GALLON_UK = 3.785411784, 4.54609  -- liters
local DAY = 86400
local PI = math.pi

M.categories = {
  { id = "length", name = "Length", glyph = "ruler-2", from = "m", to = "ft", units = {
    { "nm", "Nanometers", "nm", 1e-9 }, { "um", "Micrometers", "µm", 1e-6 }, { "mm", "Millimeters", "mm", 1e-3 },
    { "cm", "Centimeters", "cm", 1e-2 }, { "dm", "Decimeters", "dm", 0.1 }, { "m", "Meters", "m", 1 },
    { "km", "Kilometers", "km", 1000 }, { "in", "Inches", "in", INCH }, { "ft", "Feet", "ft", FOOT },
    { "yd", "Yards", "yd", YARD }, { "mi", "Miles", "mi", MILE }, { "nmi", "Nautical miles", "nmi", NAUTICAL },
    { "au", "Astronomical units", "au", 149597870700 }, { "ly", "Light years", "ly", 9460730472580800 },
  } },
  { id = "area", name = "Area", glyph = "square", from = "m2", to = "ft2", units = {
    { "mm2", "Square millimeters", "mm²", 1e-6 }, { "cm2", "Square centimeters", "cm²", 1e-4 },
    { "m2", "Square meters", "m²", 1 }, { "a", "Ares", "a", 100 }, { "ha", "Hectares", "ha", 10000 },
    { "km2", "Square kilometers", "km²", 1e6 }, { "in2", "Square inches", "in²", INCH * INCH },
    { "ft2", "Square feet", "ft²", FOOT * FOOT }, { "yd2", "Square yards", "yd²", YARD * YARD },
    { "ac", "Acres", "ac", 4840 * YARD * YARD }, { "mi2", "Square miles", "mi²", MILE * MILE },
  } },
  { id = "volume", name = "Volume", glyph = "cube", from = "l", to = "galus", units = {
    { "ml", "Milliliters", "ml", 1e-3 }, { "cl", "Centiliters", "cl", 1e-2 }, { "l", "Liters", "l", 1 },
    { "m3", "Cubic meters", "m³", 1000 }, { "cm3", "Cubic centimeters", "cm³", 1e-3 },
    { "tsp", "Teaspoons (US)", "tsp", GALLON_US / 768 }, { "tbsp", "Tablespoons (US)", "tbsp", GALLON_US / 256 },
    { "cup", "Cups (US)", "cup", GALLON_US / 16 }, { "flozus", "Fluid ounces (US)", "fl oz", GALLON_US / 128 },
    { "ptus", "Pints (US)", "pt", GALLON_US / 8 }, { "galus", "Gallons (US)", "gal", GALLON_US },
    { "flozuk", "Fluid ounces (UK)", "fl oz UK", GALLON_UK / 160 }, { "ptuk", "Pints (UK)", "pt UK", GALLON_UK / 8 },
    { "galuk", "Gallons (UK)", "gal UK", GALLON_UK }, { "in3", "Cubic inches", "in³", INCH ^ 3 * 1000 },
    { "ft3", "Cubic feet", "ft³", FOOT ^ 3 * 1000 },
  } },
  { id = "mass", name = "Weight", glyph = "weight", from = "kg", to = "lb", units = {
    { "ug", "Micrograms", "µg", 1e-9 }, { "mg", "Milligrams", "mg", 1e-6 }, { "g", "Grams", "g", 1e-3 },
    { "kg", "Kilograms", "kg", 1 }, { "t", "Metric tons", "t", 1000 }, { "ct", "Carats", "ct", 2e-4 },
    { "oz", "Ounces", "oz", POUND / 16 }, { "lb", "Pounds", "lb", POUND }, { "st", "Stones", "st", POUND * 14 },
    { "tus", "Short tons (US)", "ton US", POUND * 2000 }, { "tuk", "Long tons (UK)", "ton UK", POUND * 2240 },
    { "ozt", "Troy ounces", "oz t", 0.0311034768 },
  } },
  { id = "temperature", name = "Temperature", glyph = "temperature", from = "c", to = "f", units = {
    { "c", "Celsius", "°C", 1, 273.15 }, { "f", "Fahrenheit", "°F", 5 / 9, 459.67 * 5 / 9 }, { "k", "Kelvin", "K", 1 },
    { "r", "Rankine", "°R", 5 / 9 },
  } },
  { id = "speed", name = "Speed", glyph = "gauge", from = "kmh", to = "mph", units = {
    { "ms", "Meters per second", "m/s", 1 }, { "kmh", "Kilometers per hour", "km/h", 1 / 3.6 },
    { "mph", "Miles per hour", "mph", MILE / 3600 }, { "kn", "Knots", "kn", NAUTICAL / 3600 },
    { "fts", "Feet per second", "ft/s", FOOT }, { "mach", "Mach (sea level, 15 °C)", "Ma", 340.294 },
    { "lightspeed", "Speed of light", "c", 299792458 },
  } },
  { id = "time", name = "Time", glyph = "clock", from = "h", to = "min", units = {
    { "us", "Microseconds", "µs", 1e-6 }, { "ms", "Milliseconds", "ms", 1e-3 }, { "s", "Seconds", "s", 1 },
    { "min", "Minutes", "min", 60 }, { "h", "Hours", "h", 3600 }, { "d", "Days", "d", DAY }, { "wk", "Weeks", "wk", 7 * DAY },
    { "mo", "Months (average)", "mo", 365.2425 * DAY / 12 }, { "yr", "Years (average)", "yr", 365.2425 * DAY },
  } },
  { id = "data", name = "Data", glyph = "database", from = "gb", to = "gib", units = {
    { "bit", "Bits", "bit", 0.125 }, { "b", "Bytes", "B", 1 }, { "kb", "Kilobytes", "kB", 1e3 }, { "mb", "Megabytes", "MB", 1e6 },
    { "gb", "Gigabytes", "GB", 1e9 }, { "tb", "Terabytes", "TB", 1e12 }, { "pb", "Petabytes", "PB", 1e15 },
    { "kib", "Kibibytes", "KiB", 1024 }, { "mib", "Mebibytes", "MiB", 1024 ^ 2 }, { "gib", "Gibibytes", "GiB", 1024 ^ 3 },
    { "tib", "Tebibytes", "TiB", 1024 ^ 4 }, { "pib", "Pebibytes", "PiB", 1024 ^ 5 },
  } },
  { id = "datarate", name = "Data rate", glyph = "transfer", from = "mbit", to = "mbyte", units = {
    { "bits", "Bits per second", "bit/s", 1 }, { "kbit", "Kilobits per second", "kbit/s", 1e3 },
    { "mbit", "Megabits per second", "Mbit/s", 1e6 }, { "gbit", "Gigabits per second", "Gbit/s", 1e9 },
    { "kbyte", "Kilobytes per second", "kB/s", 8e3 }, { "mbyte", "Megabytes per second", "MB/s", 8e6 },
    { "gbyte", "Gigabytes per second", "GB/s", 8e9 }, { "mibyte", "Mebibytes per second", "MiB/s", 8 * 1024 ^ 2 },
  } },
  { id = "energy", name = "Energy", glyph = "bolt", from = "kwh", to = "mj", units = {
    { "j", "Joules", "J", 1 }, { "kj", "Kilojoules", "kJ", 1e3 }, { "mj", "Megajoules", "MJ", 1e6 },
    { "cal", "Calories", "cal", 4.184 }, { "kcal", "Kilocalories", "kcal", 4184 }, { "wh", "Watt hours", "Wh", 3600 },
    { "kwh", "Kilowatt hours", "kWh", 3.6e6 }, { "ev", "Electronvolts", "eV", 1.602176634e-19 },
    { "btu", "British thermal units", "BTU", 1055.05585262 }, { "ftlb", "Foot-pounds", "ft·lb", FOOT * POUND * GRAVITY },
  } },
  { id = "power", name = "Power", glyph = "plug", from = "kw", to = "ps", units = {
    { "w", "Watts", "W", 1 }, { "kw", "Kilowatts", "kW", 1e3 }, { "mw", "Megawatts", "MW", 1e6 },
    { "ps", "Horsepower (metric)", "PS", 75 * GRAVITY }, { "hp", "Horsepower (mechanical)", "hp", 550 * FOOT * POUND * GRAVITY },
    { "btuh", "BTU per hour", "BTU/h", 1055.05585262 / 3600 },
  } },
  { id = "pressure", name = "Pressure", glyph = "barrel", from = "bar", to = "psi", units = {
    { "pa", "Pascals", "Pa", 1 }, { "hpa", "Hectopascals", "hPa", 100 }, { "kpa", "Kilopascals", "kPa", 1e3 },
    { "mpa", "Megapascals", "MPa", 1e6 }, { "mbar", "Millibars", "mbar", 100 }, { "bar", "Bars", "bar", 1e5 },
    { "psi", "Pounds per square inch", "psi", POUND * GRAVITY / (INCH * INCH) }, { "atm", "Atmospheres", "atm", 101325 },
    { "torr", "Torr (mmHg)", "Torr", 101325 / 760 },
  } },
  { id = "force", name = "Force", glyph = "arrows-vertical", from = "n", to = "lbf", units = {
    { "n", "Newtons", "N", 1 }, { "kn", "Kilonewtons", "kN", 1e3 }, { "kgf", "Kilogram-force", "kgf", GRAVITY },
    { "lbf", "Pound-force", "lbf", POUND * GRAVITY }, { "dyn", "Dynes", "dyn", 1e-5 },
  } },
  { id = "angle", name = "Angle", glyph = "angle", from = "deg", to = "rad", units = {
    { "deg", "Degrees", "°", PI / 180 }, { "rad", "Radians", "rad", 1 }, { "gon", "Gradians", "gon", PI / 200 },
    { "arcmin", "Arcminutes", "′", PI / 10800 }, { "arcsec", "Arcseconds", "″", PI / 648000 }, { "turn", "Turns", "turn", 2 * PI },
  } },
  { id = "fuel", name = "Fuel economy", glyph = "gas-station", from = "l100", to = "mpgus", units = {
    { "l100", "Liters per 100 km", "l/100 km", 100, inverse = true }, { "kml", "Kilometers per liter", "km/l", 1 },
    { "mpgus", "Miles per gallon (US)", "mpg", MILE / 1000 / GALLON_US },
    { "mpguk", "Miles per gallon (UK)", "mpg UK", MILE / 1000 / GALLON_UK },
  } },
  { id = "frequency", name = "Frequency", glyph = "wave-sine", from = "hz", to = "rpm", units = {
    { "hz", "Hertz", "Hz", 1 }, { "khz", "Kilohertz", "kHz", 1e3 }, { "mhz", "Megahertz", "MHz", 1e6 },
    { "ghz", "Gigahertz", "GHz", 1e9 }, { "rpm", "Revolutions per minute", "rpm", 1 / 60 },
  } },
}

for _, category in ipairs(M.categories) do
  for i, unit in ipairs(category.units) do
    category.units[i] = { id = unit[1], name = unit[2], symbol = unit[3], factor = unit[4] + 0.0, offset = (unit[5] or 0) + 0.0,
                          inverse = unit.inverse == true }
  end
end

function M.category(id)
  for index, category in ipairs(M.categories) do
    if category.id == id then return category, index end
  end
  return M.categories[1], 1
end

function M.unit(category, id)
  for index, unit in ipairs(category.units) do
    if unit.id == id then return unit, index end
  end
  return category.units[1], 1
end

-- The value in the other unit, or nil where it has none (0 l/100 km in km/l).
function M.convert(value, from, to)
  if from.id == to.id then return value end
  local base
  if from.inverse then
    if value == 0 then return nil end
    base = from.factor / value
  else
    base = value * from.factor + from.offset
  end
  if to.inverse then
    if base == 0 then return nil end
    return to.factor / base
  end
  -- Not with offsets: 0 °C must become exactly 32 °F, and the last digits of 273.15 would show.
  if from.offset ~= 0 or to.offset ~= 0 then
    local result = (base - to.offset) / to.factor
    return tonumber(string.format("%.9f", result)) + 0.0
  end
  return base / to.factor
end

return M
