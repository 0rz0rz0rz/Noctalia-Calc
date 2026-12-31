--!nonstrict
-- Shared building blocks: sizes, colors and the few components every page uses.

local M = {}

M.isApp = false
M.PANEL_WIDTH = 380
M.FONT = { title = 18, heading = 14, body = 13, small = 12 }

local radiusScale = 1
-- Noctalia scales the corners of its own widgets by the user's setting, but not those a plugin gives; the app does it in CSS.
function M.setRadiusScale(value)
  local scale = tonumber(value)
  radiusScale = scale and math.max(0, math.min(2, scale)) or 1
end
function M.radius(value) return value * radiusScale end

function M.muted(text, props)
  props = props or {}
  props.text = text
  props.color = props.color or "on_surface_variant"
  props.fontSize = props.fontSize or M.FONT.small
  return ui.label(props)
end

function M.card(props, children)
  props.gap = props.gap or 10
  props.padding = props.padding or 14
  props.fill = props.fill or "surface_container"
  props.radius = M.radius(12)
  return ui.column(props, children)
end

function M.heading(text, action)
  local label = ui.label({ text = text, fontSize = M.FONT.heading, fontWeight = "bold", flexGrow = action and 1 or nil })
  return action and ui.row({ gap = 8, align = "center" }, { label, action }) or label
end

-- The name of a control for the app's screen reader; Noctalia has no such prop there and logs a warning.
function M.named(text) return M.isApp and text or nil end

function M.iconButton(key, glyph, tooltip, onClick, props)
  props = props or {}
  return ui.button({ key = key, glyph = glyph, tooltip = tooltip, variant = props.variant or "ghost", controlSize = "sm",
                     enabled = props.enabled, onClick = onClick })
end

-- Exclusive choices as a row of buttons. (ui.segmented needs a newer Noctalia.)
function M.tabs(key, items, current, onPick)
  local children = {}
  for _, item in ipairs(items) do
    local id = item[1]
    table.insert(children, ui.button({ key = key .. ":" .. id, text = item[2], glyph = item[3], controlSize = "sm", flexGrow = 1,
                                       variant = id == current and "primary" or "outline",
                                       onClick = function() onPick(id) end }))
  end
  return ui.row({ key = key, gap = 8, align = "center" }, children)
end

-- A copy button that turns into a check mark until the next action.
function M.copyButton(ctx, key, text, tooltip)
  local done = ctx.S.copied == key and text ~= ""
  return M.iconButton(key, done and "check" or "copy", done and "Copied" or tooltip or "Copy the result", function()
    if noctalia.copyToClipboard(text, "text/plain") ~= false then ctx.S.copied = key end
    ctx.render()
  end, { enabled = text ~= "" })
end

function M.toggleRow(key, label, checked, onChange, hint)
  local texts = { ui.label({ text = label, fontSize = M.FONT.body }) }
  if hint then table.insert(texts, M.muted(hint)) end
  return ui.row({ key = key .. "-row", gap = 10, align = "center" }, {
    ui.column({ gap = 2, flexGrow = 1 }, texts),
    ui.toggle({ key = key, checked = checked, tooltip = M.named(label), onChange = function(value) onChange(value == "true") end }),
  })
end

-- values: the stored values; labels: what the list shows.
function M.selectRow(key, label, values, labels, current, onPick)
  local index = 0
  for i, value in ipairs(values) do if value == current then index = i - 1 end end
  return ui.row({ key = key .. "-row", gap = 10, align = "center" }, {
    ui.label({ text = label, fontSize = M.FONT.body, flexGrow = 1 }),
    ui.select({ key = key, options = labels, selectedIndex = index, controlSize = "sm", width = 170, tooltip = M.named(label),
                onChange = function(picked)
                  local value = values[(tonumber(picked) or 0) + 1]
                  if value ~= nil and value ~= current then onPick(value) end
                end }),
  })
end

-- A page over the calculator: a back button, a title and an optional action.
function M.subpage(ctx, title, action)
  local children = {
    M.iconButton("back", "arrow-left", "Back", function() ctx.show("") end),
    ui.label({ text = title, fontSize = 16, fontWeight = "bold", flexGrow = 1 }),
  }
  if action then table.insert(children, action) end
  return ui.row({ key = "subpage", gap = 8, align = "center" }, children)
end

-- The largest size in which `text` fits `width`; digits of wide monospace fonts take 0.62 of the size.
function M.fit(text, width, largest, smallest)
  local _, length = string.gsub(text, "[^\128-\191]", "")
  return math.max(smallest, math.min(largest, math.floor(width / (math.max(1, length) * 0.62))))
end

return M
