--!nonstrict
-- The calculator: display, the simple keys, and the scientific ones when expanded.

local engine = require("../lib/engine.luau")
local numbers = require("../lib/numbers.luau")
local store = require("../lib/store.luau")
local kit = require("../ui/kit.luau")

local M = {}
local S = store.S
local RESULT_WIDTH = kit.PANEL_WIDTH - 110  -- beside the copy button

local function calculate(text)
  return engine.calculate(text, { ans = S.ans, degrees = S.degrees })
end

-- ---------------------------------------------------------------- editing

local function setText(text)
  S.text, S.finished, S.error, S.copied, S.recall = text, "", "", "", 0
  store.renew("expression")
end

local OPERATORS = { ["+"] = true, ["−"] = true, ["×"] = true, ["÷"] = true, ["^"] = true }
local CONTINUES = { ["%"] = true, ["!"] = true, ["²"] = true, ["³"] = true }  -- take what stands before them

local function lastCharacter(text)
  return string.match(text, "[^\128-\191][\128-\191]*$") or ""
end
local function trimmed(text) return (string.gsub(text, "%s+$", "")) end

-- What stands there already: while typing the text, right after "=" the result.
local function current()
  if S.text == "" and S.finished ~= "" and S.ans then return numbers.edit(S.ans) end
  return S.text
end

function M.insert(piece)
  if OPERATORS[piece] then
    local before = trimmed(current())
    local last = lastCharacter(before)
    if before == "" then
      setText(piece == "−" and "−" or "0 " .. piece .. " ")
      return
    end
    if OPERATORS[last] or last == "-" or last == "*" or last == "/" then
      if piece == "−" and last ~= "−" and last ~= "-" and last ~= "+" then  -- 5 × −3
        setText(before .. " −")
        return
      end
      before = trimmed(string.sub(before, 1, #before - #last))
      local again = lastCharacter(before)  -- "5 × −" and then "+": both go
      if OPERATORS[again] then before = trimmed(string.sub(before, 1, #before - #again)) end
      if before == "" then setText(piece == "−" and "−" or "") return end
    end
    if piece == "^" then setText(before .. "^") return end
    -- a sign, not an operator, after an opening bracket
    setText(before .. (string.find(before, "%($") and "" or " ") .. piece .. (string.find(before, "%($") and "" or " "))
    return
  end
  if CONTINUES[piece] then
    local before = trimmed(current())
    if before ~= "" then setText(before .. piece) end
    return
  end
  if piece == numbers.separator() then
    local number = string.match(S.text, "[%d.,]*$")
    if string.find(number, "[.,]") then return end
    setText(S.text .. (number == "" and "0" or "") .. piece)
    return
  end
  setText(S.text .. piece)
end

function M.backspace()
  if S.text == "" and S.finished ~= "" then  -- back to editing what gave this result
    setText(S.finished)
    return
  end
  local text = trimmed(S.text)
  local shorter = string.gsub(text, "%a[%w]*%($", "")  -- "sin(" goes at once
  if shorter == text then shorter = string.sub(text, 1, #text - #lastCharacter(text)) end
  setText(trimmed(shorter))
end

local function clear()
  setText("")
end

-- Changes the sign of the last number.
local function negate()
  local text = current()
  local head, number = string.match(text, "^(.-)([%d.,]+[eE]?%d*)$")
  if not number then
    if trimmed(text) == "" or string.find(text, "[%(%s]$") then setText(text .. "−") end
    return
  end
  local before = trimmed(head)
  for _, sign in ipairs({ "−", "-" }) do
    if string.sub(before, -#sign) == sign then
      local rest = trimmed(string.sub(before, 1, #before - #sign))
      local last = lastCharacter(rest)
      if rest == "" or OPERATORS[last] or last == "(" or last == ";" then  -- a sign: it goes
        setText(string.sub(before, 1, #before - #sign) .. number)
      else  -- a subtraction becomes an addition
        setText(rest .. " + " .. number)
      end
      return
    end
  end
  setText(head .. "−" .. number)
end

local function reciprocal()
  local text = trimmed(current())
  if text == "" then setText("1 ÷ ") return end
  setText(string.find(text, "^[%d.,]+$") and "1 ÷ " .. text or "1 ÷ (" .. text .. ")")
end

function M.submit()
  if trimmed(S.text) == "" then return end
  local value, problem = calculate(S.text)
  if value == nil then
    S.error = problem.message
    return
  end
  local text = trimmed(S.text)
  store.remember(text, value)
  setText("")
  S.ans, S.finished = value, text
  noctalia.state.set("result", { shown = numbers.format(value), plain = numbers.edit(value) })
  store.save()
end

local function typed(text)
  local operator = S.finished ~= "" and S.text == "" and string.match(text, "^%s*([+*/^%%!-])$")
  S.error, S.copied, S.recall = "", "", 0
  if operator and S.ans then  -- goes on with the result
    local shown = ({ ["*"] = "×", ["/"] = "÷", ["-"] = "−" })[operator] or operator
    M.insert(shown)
    return
  end
  S.text, S.finished = text, ""
end

-- Up and Down walk through the history like in a terminal.
function M.recall(step)
  local index = math.max(0, math.min(#S.history, S.recall + step))
  if index == S.recall then return end
  setText(index > 0 and S.history[index].text or "")
  S.recall = index
end

-- The value the memory keys work with.
local function shownValue()
  if S.text == "" then return S.ans end
  return (calculate(S.text))
end

local function memory(action)
  if action == "clear" then
    S.memory = nil
  elseif action == "recall" then
    if S.memory then
      local text = numbers.edit(S.memory)
      M.insert(S.memory < 0 and "(" .. text .. ")" or text)
    end
  else
    local value = shownValue()
    if value then S.memory = (S.memory or 0) + (action == "add" and value or -value) end
  end
  store.save()
end

-- ---------------------------------------------------------------- drawing

local function result()
  if S.text == "" then
    if S.finished ~= "" and S.ans then return numbers.format(S.ans), numbers.edit(S.ans), "primary" end
    return "0", "", "on_surface_variant"
  end
  local value, problem = calculate(S.text)
  if value == nil and problem.incomplete then  -- "12 +": the value so far
    local before = trimmed(S.text)
    while OPERATORS[lastCharacter(before)] or string.find(before, "[-+*/^%(]$") do
      before = trimmed(string.sub(before, 1, #before - #lastCharacter(before)))
    end
    value = before ~= "" and calculate(before) or nil
    if value then return numbers.format(value), numbers.edit(value), "on_surface_variant" end
  end
  if value == nil then return "", "", "on_surface_variant" end
  return numbers.format(value), numbers.edit(value), "on_surface"
end

local function display(ctx)
  local shown, plain, tint = result()
  local children = {}
  if S.expanded then
    local memoryText = S.memory and "M " .. numbers.format(S.memory) or ""
    table.insert(children, ui.row({ key = "status", gap = 8, align = "center", paddingH = 14 }, {
      kit.muted(S.degrees and "Degrees" or "Radians", { flexGrow = 1 }), kit.muted(memoryText),
    }))
  end
  table.insert(children, ui.input({
    key = store.inputKey("expression"), value = S.text, focus = true, frameVisible = false, fontSize = 17,
    placeholder = S.finished ~= "" and S.finished .. " =" or "Type or tap", tooltip = kit.named("Calculation"),
    onChange = function(text) typed(text) ctx.render() end,
    onSubmit = function() M.submit() ctx.render() end,
  }))
  local value
  if S.error ~= "" then
    value = ui.label({ key = "error", text = S.error, color = "error", fontSize = kit.FONT.body, maxLines = 2, textAlign = "end", flexGrow = 1 })
  else
    value = ui.label({ key = "result", text = shown, color = tint, fontWeight = "bold", maxLines = 1, textAlign = "end", flexGrow = 1,
                       fontSize = kit.fit(shown, RESULT_WIDTH, 34, 15) })
  end
  table.insert(children, ui.row({ key = "result-row", gap = 8, align = "center", height = 46, paddingH = 14 }, {
    kit.copyButton(ctx, "copy", S.error == "" and plain or ""), value,
  }))
  -- the input has an inset of its own, so the card has none at the sides
  return kit.card({ key = "display", gap = 4, paddingV = 12, paddingH = 0 }, children)
end

-- key: { label, variant, what it inserts or does, tooltip, glyph }
local function keyRow(ctx, name, keys, height, fontSize)
  local children = {}
  for i, key in ipairs(keys) do
    local action = key[3]
    table.insert(children, ui.button({
      key = name .. ":" .. i, text = not key[5] and key[1] or nil, glyph = key[5], variant = key[2], tooltip = key[4],
      height = height, flexGrow = 1, fontSize = fontSize, glyphSize = key[5] and fontSize + 3 or nil,
      onClick = function()
        if type(action) == "string" then M.insert(action) else action() end
        ctx.render()
      end,
    }))
  end
  return ui.row({ key = name, gap = 8, flexGrow = 1 }, children)
end

local function simpleKeys(ctx)
  local digit, sign = "secondary", "outline"
  local function d(n) return { n, digit, n } end
  local rows = {
    { { "C", sign, clear }, { "", sign, M.backspace, "Delete the last character", "backspace" }, { "%", sign, "%" }, { "÷", sign, "÷" } },
    { d("7"), d("8"), d("9"), { "×", sign, "×" } },
    { d("4"), d("5"), d("6"), { "−", sign, "−" } },
    { d("1"), d("2"), d("3"), { "+", sign, "+" } },
    { { "±", digit, negate }, d("0"), { numbers.separator(), digit, numbers.separator() }, { "=", "primary", M.submit } },
  }
  local children = {}
  for i, row in ipairs(rows) do
    table.insert(children, keyRow(ctx, "pad" .. i, row, S.expanded and 36 or 50, 17))
  end
  return ui.column({ key = "pad", gap = 8, flexGrow = 1 }, children)
end

local function scientificKeys(ctx)
  local two = S.second
  local function k(label, piece, tooltip) return { label, "ghost", piece, tooltip } end
  local rows = {
    { { "2nd", two and "primary" or "outline", function() S.second = not S.second end, "Second meaning of the keys" },
      { S.degrees and "Deg" or "Rad", "outline", function() S.degrees = not S.degrees store.save() end, "Degrees or radians for sin, cos and tan" },
      k("(", "("), k(")", ")"), two and k("nCr", "ncr(", "Combinations: ncr(n, k)") or k("n!", "!", "Factorial") },
    { two and k("sin⁻¹", "asin(") or k("sin", "sin("), two and k("cos⁻¹", "acos(") or k("cos", "cos("),
      two and k("tan⁻¹", "atan(") or k("tan", "tan("), k("π", "π"), k("e", "e") },
    { two and k("eˣ", "e^") or k("ln", "ln(", "Natural logarithm"), two and k("10ˣ", "10^") or k("log", "log(", "Logarithm to base 10, or log(x, base)"),
      two and k("x³", "³") or k("x²", "²"), two and k("ʸ√x", "root(", "root(x, n)") or k("xʸ", "^"), two and k("∛", "∛") or k("√", "√") },
    { k("1/x", reciprocal), k("|x|", "abs(", "Absolute value"), k("EXP", "E", "Times ten to the power of"), k("Ans", "Ans", "The last result"),
      k("mod", "mod(", "Remainder: mod(a, b)") },
    { k("MC", function() memory("clear") end, "Clear the memory"), k("MR", function() memory("recall") end, "Insert the memory"),
      k("M+", function() memory("add") end, "Add to the memory"), k("M−", function() memory("subtract") end, "Subtract from the memory"),
      { "", "ghost", function() ctx.show("functions") end, "All functions: sums, integrals, equations…", "list-search" } },
  }
  local children = {}
  for i, row in ipairs(rows) do table.insert(children, keyRow(ctx, "sci" .. i, row, 30, 13)) end
  return kit.card({ key = "scientific", gap = 4, padding = 8 }, children)
end

function M.render(ctx)
  local children = { display(ctx) }
  if S.expanded then table.insert(children, scientificKeys(ctx)) end
  table.insert(children, simpleKeys(ctx))
  return children
end

-- ---------------------------------------------------------------- history and functions

function M.history(ctx)
  local rows = {}
  for i, entry in ipairs(S.history) do
    table.insert(rows, ui.row({ key = "entry:" .. i, gap = 8, align = "center" }, {
      ui.column({ key = "open:" .. i, gap = 2, padding = 10, flexGrow = 1, fill = "surface_container", radius = kit.radius(10),
                  tooltip = "Edit this calculation", onClick = function() setText(entry.text) ctx.show("") end }, {
        kit.muted(entry.text, { maxLines = 2 }),
        ui.label({ text = numbers.format(entry.value), fontSize = 16, fontWeight = "bold", maxLines = 1 }),
      }),
      kit.copyButton(ctx, "copy:" .. i, numbers.edit(entry.value)),
    }))
  end
  local confirming = S.confirm == "history"
  local children = { kit.subpage(ctx, "History", #rows > 0 and ui.button({
    key = "clear-history", text = confirming and "Clear all?" or nil, glyph = "trash", controlSize = "sm",
    variant = confirming and "destructive" or "ghost", tooltip = confirming and "Click again to clear the history" or "Clear the history",
    onClick = function()
      if confirming then
        S.history, S.confirm = {}, ""
        store.save()
      else
        S.confirm = "history"
      end
      ctx.render()
    end }) or nil) }
  if #rows == 0 then
    table.insert(children, kit.card({}, { kit.muted("Nothing calculated yet. Press Up in the calculator to bring back an earlier calculation.") }))
  else
    table.insert(children, ui.scroll({ key = "history", gap = 8, height = math.min(420, #rows * 64), flexGrow = 1 }, rows))
  end
  return children
end

-- { what is inserted, how it is written, what it does }; "," in the second one becomes the separator in use.
local FUNCTION_GROUPS = {
  { "Higher maths", {
    { "integral(", "integral(x², x, 0, 3)", "Area under a curve" }, { "deriv(", "deriv(x³, x, 2)", "Slope at a point" },
    { "solve(", "solve(x² = 2, x, 1)", "Solution of an equation near 1" }, { "sum(", "sum(k², k, 1, 10)", "Sum over a range, or of a list" },
    { "prod(", "prod(k, k, 1, 5)", "Product over a range, or of a list" } } },
  { "Whole numbers", {
    { "gcd(", "gcd(84, 36)", "Greatest common divisor" }, { "lcm(", "lcm(4, 6)", "Least common multiple" }, { "mod(", "mod(17, 5)", "Remainder" },
    { "ncr(", "ncr(49, 6)", "Combinations" }, { "npr(", "npr(5, 2)", "Arrangements" } } },
  { "Lists and rounding", {
    { "mean(", "mean(1, 2, 6)", "Average" }, { "median(", "median(1, 2, 6)", "Middle value" }, { "min(", "min(4, 2)", "Smallest" }, { "max(", "max(4, 2)", "Largest" },
    { "round(", "round(2.345, 2)", "Round to decimals" }, { "floor(", "floor(2.9)", "Round down" }, { "ceil(", "ceil(2.1)", "Round up" } } },
  { "Powers and angles", {
    { "root(", "root(32, 5)", "Any root" }, { "log(", "log(8, 2)", "Logarithm to any base" }, { "hypot(", "hypot(3, 4)", "Longest side of a right triangle" },
    { "sinh(", "sinh(1)", "Also cosh, tanh, asinh, acosh, atanh" }, { "atan2(", "atan2(1, −1)", "Angle of a point (y, x)" } } },
}

function M.functions(ctx)
  local rows = {}
  for _, group in ipairs(FUNCTION_GROUPS) do
    table.insert(rows, ui.label({ key = "group:" .. group[1], text = group[1], color = "primary", fontWeight = "bold", fontSize = kit.FONT.heading }))
    for _, item in ipairs(group[2]) do
      local example = string.gsub(item[2], "(%d)%.(%d)", "%1" .. numbers.separator() .. "%2")
      if numbers.argumentSeparator() == ";" then example = string.gsub(example, ", ", "; ") end
      table.insert(rows, ui.column({ key = "function:" .. item[1], gap = 2, padding = 10, fill = "surface_container", radius = kit.radius(10),
                                     tooltip = "Insert " .. item[1], onClick = function() M.insert(item[1]) ctx.show("") end }, {
        ui.label({ text = example, fontSize = kit.FONT.body, fontWeight = "bold" }), kit.muted(item[3]),
      }))
    end
  end
  return { kit.subpage(ctx, "Functions"), ui.scroll({ key = "functions", gap = 8, height = 470, flexGrow = 1 }, rows) }
end

return M
