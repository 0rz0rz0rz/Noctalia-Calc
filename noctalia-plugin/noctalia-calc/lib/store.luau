--!nonstrict
-- What the calculator remembers. One JSON file in the plugin's data folder (the app: ~/.local/share/noctalia-calc).

local numbers = require("./numbers.luau")
local dates = require("./dates.luau")
local units = require("./units.luau")

local M = {}

local FILE = "state.json"
M.HISTORY_LIMIT = 50

local S = {
  mode = "calculator",     -- calculator | convert | dates
  view = "",               -- a page over the mode: history | functions | options | ""
  expanded = false,        -- the scientific keys
  second = false,          -- their second meaning
  degrees = true,
  memory = nil,

  text = "",               -- the expression being typed
  finished = "",           -- the expression of the shown result, right after "="
  ans = nil,               -- the last result
  error = "",
  recall = 0,              -- how far Up went back in the history
  history = {},            -- { text, value }, newest first

  keepHistory = true,
  category = "length",
  chosen = {},             -- category -> { from, to }
  amount = "1",
  allUnits = false,

  dateTab = "difference",  -- difference | add
  countLast = false,
  subtract = false,
  date = {},               -- field -> { text, value }: from, to, start
  calendar = nil,          -- the open calendar: { field, year, month }
  steps = {},              -- years, months, weeks, days as typed

  copied = "",             -- key of the copy button that was just used
  confirm = "",            -- key of the button waiting for its second click
  generations = {},        -- input key -> counter; a new one replaces the text of an input
}
M.S = S

local function path()
  local folder = noctalia.pluginDataDir()
  return folder and folder .. "/" .. FILE or nil
end

local function pick(value, allowed, fallback)
  for _, item in ipairs(allowed) do if value == item then return value end end
  return fallback
end

local saved = ""

function M.save()
  local file = path()
  if not file then return end
  local chosen = {}
  for id, pair in pairs(S.chosen) do chosen[id] = pair end
  local text = noctalia.json.encode({
    version = 1, mode = S.mode, expanded = S.expanded, degrees = S.degrees, memory = S.memory, category = S.category,
    chosen = next(chosen) and chosen or nil, allUnits = S.allUnits, dateTab = S.dateTab, countLast = S.countLast,
    keepHistory = S.keepHistory, history = S.keepHistory and #S.history > 0 and S.history or nil,
    ans = S.keepHistory and S.ans or nil,
    separator = numbers.options.separator, decimals = numbers.options.decimals, group = numbers.options.group,
    dateFormat = dates.options.format,
  })
  if type(text) ~= "string" or text == saved then return end
  local ok, problem = noctalia.writeFile(file, text)
  if ok then saved = text elseif noctalia.log then noctalia.log("noctalia-calc: not saved: " .. tostring(problem)) end
end

-- Every value is checked: the file may be old, edited by hand or cut off.
function M.load()
  local file = path()
  local text = file and noctalia.fileExists(file) and noctalia.readFile(file)
  if type(text) ~= "string" then return end
  local data = noctalia.json.decode(text)
  if type(data) ~= "table" then return end
  saved = text
  S.mode = pick(data.mode, { "calculator", "convert", "dates" }, S.mode)
  S.expanded, S.degrees, S.allUnits = data.expanded == true, data.degrees ~= false, data.allUnits == true
  S.dateTab, S.countLast = pick(data.dateTab, { "difference", "add" }, S.dateTab), data.countLast == true
  S.keepHistory = data.keepHistory ~= false
  if numbers.isFinite(data.memory) then S.memory = data.memory + 0.0 end
  if numbers.isFinite(data.ans) then S.ans = data.ans + 0.0 end
  S.category = units.category(data.category).id
  if type(data.chosen) == "table" then
    for id, pair in pairs(data.chosen) do
      local category = units.category(id)
      if category.id == id and type(pair) == "table" then
        S.chosen[id] = { from = units.unit(category, pair.from).id, to = units.unit(category, pair.to).id }
      end
    end
  end
  if type(data.history) == "table" then
    for _, entry in ipairs(data.history) do
      if #S.history < M.HISTORY_LIMIT and type(entry) == "table" and type(entry.text) == "string" and numbers.isFinite(entry.value) then
        table.insert(S.history, { text = entry.text, value = entry.value + 0.0 })
      end
    end
  end
  numbers.options.separator = pick(data.separator, { "auto", "comma", "point" }, "auto")
  numbers.options.decimals = pick(data.decimals, { "auto", "0", "2", "3", "4", "6" }, "auto")
  numbers.options.group = data.group ~= false
  dates.options.format = pick(data.dateFormat, dates.FORMATS, "auto")
end

function M.remember(text, value)
  local first = S.history[1]
  if first and first.text == text and first.value == value then return end
  table.insert(S.history, 1, { text = text, value = value })
  while #S.history > M.HISTORY_LIMIT do table.remove(S.history) end
end

-- Inputs own their text (Noctalia only seeds them once); a new key is the way to replace it.
function M.inputKey(name) return name .. ":" .. (S.generations[name] or 0) end
function M.renew(name) S.generations[name] = (S.generations[name] or 0) + 1 end

return M
