--!nonstrict
-- Numbers as text: reading what people type and writing results, with a decimal point or a decimal comma.
-- Runs on Noctalia's Luau and the app's Lua 5.4, so every number is made a float (Lua's integers would wrap around).

local M = {}

-- What one result shows at most. Doubles carry 15 to 17 digits; the rest would be rounding noise like 0.30000000000000004.
local DIGITS = 12
local MAX_DIGITS = 15
local BIG, SMALL = 1e15, 1e-9

M.options = { separator = "auto", decimals = "auto", group = true }

-- Languages that write 3.14; every other one gets the comma.
local POINT_LANGUAGES = { en = true, zh = true, ja = true, ko = true, he = true, th = true, hi = true, ga = true, cy = true,
                          ms = true, C = true, POSIX = true }
local POINT_COUNTRIES = { CH = true, LI = true, MX = true, GT = true, HN = true, NI = true, PA = true, PE = true, PR = true,
                          SV = true, DO = true, US = true }

local function localeName(category)
  for _, name in ipairs({ "LC_ALL", category, "LANG" }) do
    local value = noctalia.getenv(name)
    if type(value) == "string" and value ~= "" then return value end
  end
  return "C"
end
M.localeName = localeName

local function localeUsesPoint()
  local name = localeName("LC_NUMERIC")
  local language = string.match(name, "^(%a+)") or "C"
  local country = string.match(name, "^%a+_(%a+)")
  if country == "ZA" then return false end
  return POINT_LANGUAGES[language] == true or POINT_COUNTRIES[country or ""] == true
end

function M.separator()
  local choice = M.options.separator
  if choice == "point" then return "." end
  if choice == "comma" then return "," end
  return localeUsesPoint() and "." or ","
end

-- What separates the arguments of a function: the comma is taken where it is the decimal sign.
function M.argumentSeparator()
  return M.separator() == "," and ";" or ","
end

function M.isFinite(value)
  return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function trimZeros(text)
  if not string.find(text, ".", 1, true) then return text end
  return (string.gsub(string.gsub(text, "0+$", ""), "%.$", ""))
end

local function groupDigits(whole, mark)
  local sign, digits = string.match(whole, "^(%-?)(%d+)$")
  if not digits or #digits < 5 then return whole end
  local head = #digits % 3
  local parts = {}
  if head > 0 then table.insert(parts, string.sub(digits, 1, head)) end
  for i = head + 1, #digits, 3 do table.insert(parts, string.sub(digits, i, i + 2)) end
  return sign .. table.concat(parts, mark)
end

local function plain(value, decimals)
  local size = math.abs(value)
  if size ~= 0 and (size >= BIG or size < SMALL) then
    local mantissa, exponent = string.match(string.format("%." .. (DIGITS - 1) .. "e", value), "^(.-)e([+-]%d+)$")
    return trimZeros(mantissa), string.format("%.0f", tonumber(exponent))
  end
  if decimals then return string.format("%." .. decimals .. "f", value), nil end
  if value == math.floor(value) then return string.format("%.0f", value), nil end
  local wholeDigits = size >= 1 and #string.format("%.0f", math.floor(size)) or 0
  local places
  if wholeDigits > 0 then
    places = math.min(MAX_DIGITS, math.max(DIGITS, wholeDigits + 2)) - wholeDigits
  else
    places = DIGITS + math.floor(-math.log(size) / math.log(10))
  end
  return trimZeros(string.format("%." .. math.max(0, places) .. "f", value)), nil
end

local function assemble(value, mark, decimals)
  local body, exponent = plain(value, decimals)
  if string.match(body, "^%-[0.]+$") then body = string.sub(body, 2) end  -- "-0", "-0.00"
  local whole, fraction = string.match(body, "^(%-?%d+)%.?(%d*)$")
  local text = mark and groupDigits(whole, mark) or whole
  if fraction ~= "" then text = text .. M.separator() .. fraction end
  if exponent then text = text .. "E" .. exponent end
  return text
end

-- For reading: digit groups, and the number of decimals from the options.
function M.format(value)
  if not M.isFinite(value) then return "" end
  return assemble(value, M.options.group and " " or nil, tonumber(M.options.decimals))
end

-- For the input field and the clipboard: no groups, all decimals.
function M.edit(value)
  if not M.isFinite(value) then return "" end
  return assemble(value, nil, nil)
end

-- One written number ("1234,5", "1.234,5", "1 234.5", "2,5E3") as a float, or nil.
function M.parse(text)
  local s = string.gsub(tostring(text or ""), "[%s_']", "")
  s = string.gsub(string.gsub(s, "\194\160", ""), "\226\128\175", "")  -- the no-break spaces of pasted numbers
  s = string.gsub(string.gsub(s, "\226\136\146", "-"), "^%+", "")      -- the typographic minus
  local body, exponent = string.match(s, "^(%-?[%d.,]+)[eE]([+-]?%d+)$")
  if not body then body = string.match(s, "^%-?[%d.,]+$") end
  if not body or not string.find(body, "%d") then return nil end
  local _, points = string.gsub(body, "%.", "")
  local _, commas = string.gsub(body, ",", "")
  local decimal
  if points > 0 and commas > 0 then  -- the last one is the decimal sign
    decimal = string.find(body, "%.[^,]*$") and "." or ","
  elseif points > 1 or commas > 1 then
    decimal = nil
  else
    decimal = points == 1 and "." or ","
  end
  local whole, fraction = body, ""
  if decimal then
    local at = string.find(body, decimal, 1, true)
    if at then whole, fraction = string.sub(body, 1, at - 1), string.sub(body, at + 1) end
  end
  if string.find(fraction, "[.,]") then return nil end
  if string.find(whole, "[.,]") and not string.match(whole, "^%-?%d%d?%d?[.,]%d%d%d") then return nil end
  whole = string.gsub(whole, "[.,]", "")
  if whole == "" or whole == "-" then whole = whole .. "0" end
  local value = tonumber(whole .. "." .. (fraction == "" and "0" or fraction) .. (exponent and ("e" .. exponent) or ""))
  if not M.isFinite(value) then return nil end
  return value + 0.0
end

return M
