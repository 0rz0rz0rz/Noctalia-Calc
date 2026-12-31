--!nonstrict
-- Bar widget. Click: the calculator. Right click: copy the last result.

local PANEL = "0rz0rz0rz/noctalia-calc:main"

local result = nil  -- { shown, plain } from the panel, since Noctalia started

local function refresh()
  barWidget.setGlyph("calculator")
  local text = result and result.shown or ""
  barWidget.setText(noctalia.getConfig("show_result") == true and not barWidget.isVertical() and text or "")
  barWidget.setTooltip(text ~= "" and "Last result: " .. text .. "\nRight click: copy it" or "Calculator, units and dates")
end

function onClick()
  noctalia.togglePanel(PANEL)
end

function onRightClick()
  if not result then return end
  noctalia.copyToClipboard(result.plain, "text/plain")
  noctalia.notify("Noctalia Calc", result.plain .. " copied")
end

noctalia.state.watch("result", function(value)
  result = type(value) == "table" and value or nil
  refresh()
end)
result = noctalia.state.get("result")
refresh()
