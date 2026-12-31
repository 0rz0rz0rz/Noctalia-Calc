--!nonstrict
-- Units: an amount in one unit, the same in another, and on request in all of them.

local engine = require("../lib/engine.luau")
local numbers = require("../lib/numbers.luau")
local store = require("../lib/store.luau")
local units = require("../lib/units.luau")
local kit = require("../ui/kit.luau")

local M = {}
local S = store.S

local function chosen(category)
  local pair = S.chosen[category.id]
  if not pair then
    pair = { from = category.from, to = category.to }
    S.chosen[category.id] = pair
  end
  return units.unit(category, pair.from), units.unit(category, pair.to), pair
end

-- The amount may be a calculation: 3 × 25,4
local function amount()
  local text = string.match(S.amount, "^%s*(.-)%s*$")
  if text == "" then return nil, "" end
  local value, problem = engine.calculate(text, { ans = S.ans, degrees = S.degrees })
  if value then return value end
  return nil, problem.incomplete and "" or problem.message
end

local function unitSelect(key, label, category, current, onPick)
  local names, _, index = {}, units.unit(category, current.id)
  for i, unit in ipairs(category.units) do names[i] = unit.name end
  return ui.select({ key = key .. ":" .. category.id, options = names, selectedIndex = index - 1, tooltip = kit.named(label),
                     onChange = function(picked)
                       local unit = category.units[(tonumber(picked) or 0) + 1]
                       if unit and unit.id ~= current.id then onPick(unit.id) end
                     end })
end

local function changed(ctx)
  S.copied = ""
  store.save()
  ctx.render()
end

function M.render(ctx)
  local category = units.category(S.category)
  local from, to, pair = chosen(category)
  local value, problem = amount()
  local result = value and units.convert(value, from, to)
  if value and not result then problem = "There is no such value in " .. to.name end

  local names, _, index = {}, units.category(S.category)
  for i, item in ipairs(units.categories) do names[i] = item.name end

  -- Picking the other side's unit swaps the two instead of showing 1 m = 1 m.
  local function pick(side, other)
    return function(id)
      if pair[other] == id then pair[other] = pair[side] end
      pair[side] = id
      changed(ctx)
    end
  end

  local children = {
    ui.row({ key = "category-row", gap = 10, align = "center" }, {
      ui.glyph({ name = category.glyph, size = 20, color = "primary" }),
      ui.select({ key = "category", options = names, selectedIndex = index - 1, flexGrow = 1, tooltip = kit.named("Kind of unit"),
                  onChange = function(picked)
                    local item = units.categories[(tonumber(picked) or 0) + 1]
                    if item and item.id ~= S.category then S.category = item.id changed(ctx) end
                  end }),
    }),
    kit.card({ key = "from" }, {
      unitSelect("from-unit", "From", category, from, pick("from", "to")),
      ui.row({ key = "amount-row", gap = 8, align = "center" }, {
        ui.input({ key = store.inputKey("amount"), value = S.amount, placeholder = "Amount", focus = true, fontSize = 17, flexGrow = 1,
                   tooltip = kit.named("Amount"),
                   onChange = function(text) S.amount, S.copied = text, "" ctx.render() end }),
        ui.label({ text = from.symbol, fontSize = kit.FONT.heading, color = "on_surface_variant" }),
      }),
    }),
    ui.row({ key = "swap-row", justify = "center" }, {
      kit.iconButton("swap", "switch-vertical", "Swap the units", function()
        pair.from, pair.to = pair.to, pair.from
        changed(ctx)
      end, { variant = "outline" }),
    }),
  }

  local shown = result and numbers.format(result) .. " " .. to.symbol or ""
  local bottom = {
    unitSelect("to-unit", "To", category, to, pick("to", "from")),
    ui.row({ key = "converted-row", gap = 8, align = "center", height = 46 }, {
      kit.copyButton(ctx, "copy-converted", result and numbers.edit(result) or ""),
      (problem and problem ~= "")
        and ui.label({ key = "convert-error", text = problem, color = "error", fontSize = kit.FONT.body, maxLines = 2, textAlign = "end", flexGrow = 1 })
        or ui.label({ key = "converted", text = shown, color = "primary", fontWeight = "bold", maxLines = 1, textAlign = "end", flexGrow = 1,
                      fontSize = kit.fit(shown, kit.PANEL_WIDTH - 110, 28, 14) }),
    }),
  }
  local rate = units.convert(1, from, to)
  if rate then table.insert(bottom, kit.muted("1 " .. from.symbol .. " = " .. numbers.format(rate) .. " " .. to.symbol, { textAlign = "end" })) end
  table.insert(children, kit.card({ key = "to" }, bottom))

  table.insert(children, ui.button({ key = "all-units", text = S.allUnits and "Hide the other units" or "Show in all units",
                                     glyph = S.allUnits and "chevron-up" or "chevron-down", variant = "ghost", controlSize = "sm",
                                     onClick = function() S.allUnits = not S.allUnits changed(ctx) end }))
  if S.allUnits then
    local rows = {}
    for _, unit in ipairs(category.units) do
      if unit.id ~= from.id then
        local converted = value and units.convert(value, from, unit)
        table.insert(rows, ui.row({ key = "unit:" .. unit.id, gap = 8, align = "center", paddingH = 12, paddingV = 7, radius = kit.radius(8),
                                    fill = unit.id == to.id and "primary/0.15" or "surface_container", tooltip = "Convert to " .. unit.name,
                                    onClick = function() pair.to = unit.id changed(ctx) end }, {
          kit.muted(unit.name, { flexGrow = 1, maxLines = 1 }),
          ui.label({ text = converted and numbers.format(converted) .. " " .. unit.symbol or "–", fontSize = kit.FONT.body, maxLines = 1 }),
        }))
      end
    end
    table.insert(children, ui.scroll({ key = "units:" .. category.id, gap = 6, height = math.min(230, #rows * 40), flexGrow = 1 }, rows))
  end
  return children
end

return M
