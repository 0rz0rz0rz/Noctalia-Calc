--!nonstrict
-- Noctalia Calc: the one UI of the Noctalia plugin and the standalone app (noctalia-calc-app/ runs this file too).
-- Three modes (calculator, units, dates) and pages over them (history, functions, options). It starts as a plain
-- calculator; the scientific keys only show when expanded. The panel's height follows its content.
-- Runs on Noctalia's Luau and the app's Lua 5.4: no Luau-only syntax here.

local isApp = type(APP) == "table" and APP.isApp == true  -- a global only the app defines (noctalia-calc-app/host/runtime.py)

local store = require("./lib/store.luau")
local kit = require("./ui/kit.luau")
local calculator = require("./pages/calculator.luau")
local convert = require("./pages/convert.luau")
local dates = require("./pages/dates.luau")
local options = require("./pages/options.luau")

kit.isApp = isApp

local S = store.S
local MODES = { { "calculator", "Calculate" }, { "convert", "Convert" }, { "dates", "Dates" } }
local PAGES = { history = calculator.history, functions = calculator.functions, options = options.render }

local ctx = { S = S }
local isOpen = false

local function setMode(mode)
  S.mode, S.view, S.calendar, S.copied, S.confirm = mode, "", nil, "", ""
  -- The new page's input is created again and takes the keyboard.
  store.renew(mode == "calculator" and "expression" or mode == "convert" and "amount" or "date-to")
  store.save()
end

function ctx.show(view)
  S.view, S.copied, S.confirm, S.calendar = view, "", "", nil
  if view == "" and S.mode == "calculator" then store.renew("expression") end
  ctx.render()
end

local function setExpanded(on)
  S.expanded, S.second = on, false
  store.renew("expression")
  store.save()
end

local function header()
  local buttons = { ui.label({ text = "Noctalia Calc", fontSize = kit.FONT.title, fontWeight = "bold", flexGrow = 1 }) }
  if S.mode == "calculator" then
    table.insert(buttons, kit.iconButton("expand", "math-function", S.expanded and "Hide the scientific keys" or "Show the scientific keys", function()
      setExpanded(not S.expanded)
      ctx.render()
    end, { variant = S.expanded and "primary" or "ghost" }))
    table.insert(buttons, kit.iconButton("history", "history", "History", function() ctx.show("history") end))
  end
  -- In Noctalia the gear is for the plugin's own settings (placement and the like), which the app does not have.
  table.insert(buttons, kit.iconButton("options", isApp and "settings" or "adjustments-horizontal", "Options", function() ctx.show("options") end))
  if not isApp then
    table.insert(buttons, kit.iconButton("settings", "settings", "Plugin settings", function() noctalia.openSettings() end))
  end
  return ui.row({ key = "header", gap = 4, align = "center" }, buttons)
end

function ctx.render()
  if not isOpen then return end
  if not isApp and noctalia.getSetting then kit.setRadiusScale(noctalia.getSetting("shell.corner_radius_scale")) end
  local children
  if PAGES[S.view] then
    children = PAGES[S.view](ctx)
  else
    children = { header(), kit.tabs("mode", MODES, S.mode, function(mode) setMode(mode) ctx.render() end) }
    local page = S.mode == "convert" and convert or S.mode == "dates" and dates or calculator
    for _, child in ipairs(page.render(ctx)) do table.insert(children, child) end
  end
  panel.render(ui.column({ key = "page:" .. (S.view ~= "" and S.view or S.mode), gap = 12, flexGrow = 1 }, children))
end

-- "calculator", "scientific", "convert" or "dates": from `noctalia msg panel-open <id> <mode>` and the IPC event `mode`.
local function openMode(name)
  if name == "scientific" then
    setMode("calculator")
    setExpanded(true)
  elseif name == "calculator" or name == "convert" or name == "dates" then
    setMode(name)
    if name == "calculator" then setExpanded(false) end
  else
    return false
  end
  return true
end

function onOpen(context)
  isOpen = true
  S.view, S.calendar, S.copied, S.confirm, S.second, S.recall = "", nil, "", "", false, 0
  openMode(context)
  ctx.render()
end

function onClose()
  isOpen = false
  store.save()
end

function onExit()
  store.save()
end

function onConfigChanged()
  ctx.render()
end

function onKey(chord, pressed)
  if tostring(pressed) == "false" then return end
  if chord == "ctrl+1" then setMode("calculator")
  elseif chord == "ctrl+2" then setMode("convert")
  elseif chord == "ctrl+3" then setMode("dates")
  elseif S.view ~= "" then
    if chord == "Escape" then ctx.show("") end  -- only the app sends it; Noctalia closes the panel
    return
  elseif S.mode == "calculator" and chord == "up" then calculator.recall(1)
  elseif S.mode == "calculator" and chord == "down" then calculator.recall(-1)
  elseif S.mode == "calculator" and chord == "ctrl+e" then setExpanded(not S.expanded)
  elseif S.mode == "calculator" and chord == "Escape" then
    S.text, S.finished, S.error = "", "", ""
    store.renew("expression")
  else return end
  ctx.render()
end

function onIpc(event, payload)
  if event == "mode" then
    openMode(payload)
  elseif event == "calculate" and type(payload) == "string" then
    setMode("calculator")
    S.text, S.finished, S.error = payload, "", ""
    calculator.submit()
  end
  ctx.render()
end

store.load()
