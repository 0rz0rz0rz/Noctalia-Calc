--!nonstrict
-- Expressions: text -> tokens -> tree -> number. Nothing here is ever run as code, and one budget covers every step, so
-- a huge sum ends in a message instead of a frozen panel (Noctalia stops a plugin that takes too long).
-- Runs on Noctalia's Luau and the app's Lua 5.4: no Luau-only syntax, and only float arithmetic.

local numbers = require("./numbers.luau")

local M = {}

local BUDGET = 40000   -- tree nodes one calculation may visit
local MAX_DEPTH = 120  -- nested brackets
local MAX_LENGTH = 2000

local PI, E = math.pi, math.exp(1)
local CONSTANTS = { pi = PI, e = E, tau = 2 * PI, phi = (1 + math.sqrt(5)) / 2 }

local function fail(message, incomplete)
  error({ message = message, incomplete = incomplete == true }, 0)
end

-- ---------------------------------------------------------------- tokens

local SYMBOLS = {
  ["×"] = "*", ["·"] = "*", ["⋅"] = "*", ["∙"] = "*", ["÷"] = "/", ["∕"] = "/", [":"] = "/",
  ["−"] = "-", ["–"] = "-", ["—"] = "-", ["["] = "(", ["]"] = ")", ["{"] = "(", ["}"] = ")",
}
local SUPERSCRIPTS = { ["⁰"] = "0", ["¹"] = "1", ["²"] = "2", ["³"] = "3", ["⁴"] = "4", ["⁵"] = "5", ["⁶"] = "6", ["⁷"] = "7",
                       ["⁸"] = "8", ["⁹"] = "9", ["⁻"] = "-" }
local LETTERS = { ["π"] = "pi", ["τ"] = "tau", ["φ"] = "phi" }
local PLAIN = { ["+"] = true, ["-"] = true, ["*"] = true, ["/"] = true, ["^"] = true, ["!"] = true, ["%"] = true,
                ["("] = true, [")"] = true, [";"] = true, [","] = true, ["="] = true, ["√"] = true, ["∛"] = true }
local BLANK = { [" "] = true, ["\t"] = true, ["\n"] = true, ["\194\160"] = true, ["\226\128\175"] = true, ["\226\128\137"] = true }

local CHARACTER = "^[%z\1-\127\194-\244][\128-\191]*"
if not pcall(string.match, "a", CHARACTER) then CHARACTER = "^[\1-\127\194-\244][\128-\191]*" end

-- A number at `at`: digits, one decimal sign, digit groups of three after blanks ("1 234 567,5"), an exponent.
local function readNumber(text, at, decimal, inBrackets)
  -- Pasted with thousands separators: 1.234.567,89 or 1,234.50. Inside brackets a comma may separate values instead.
  local run = string.match(text, "^[%d.,]+", at)
  if string.find(run, "^%d%d?%d?%.%d%d%d[.,]") and decimal == ","
    or string.find(run, "^%d%d?%d?,%d%d%d%f[^%d]") and decimal == "." and not inBrackets then
    local value = numbers.parse(string.find(run, "[.,]$") and string.sub(run, 1, -2) or run)
    if not value then fail("A number has two decimal signs") end
    -- 1,234 alone would read as a decimal comma, but this language writes a point
    if decimal == "." and not string.find(run, ".", 1, true) then value = tonumber((string.gsub(run, ",", ""))) + 0.0 end
    return value, at + #run
  end
  local digits = string.match(text, "^%d*", at)
  local stop = at + #digits
  while true do
    local group = string.match(text, "^ (%d%d%d)", stop)
    if not group or string.find(text, "^%d", stop + 4) or #digits == 0 then break end
    digits, stop = digits .. group, stop + 4
  end
  -- The other sign is taken too where it cannot mean anything else: a number pad types a point in every language.
  local sign = string.match(text, decimal == "," and "^[.,]" or "^%.", stop)
  local fraction = ""
  if sign then
    fraction = string.match(text, "^%d*", stop + 1)
    if digits == "" and fraction == "" then return nil end
    stop = stop + 1 + #fraction
    if string.find(text, "^[.,]%d", stop) and (decimal == "," or string.find(text, "^%.", stop)) then
      fail("A number has two decimal signs")
    end
  elseif digits == "" then
    return nil
  end
  local exponent = string.match(text, "^[eE][+-]?%d+", stop)
  if exponent then stop = stop + #exponent end
  local value = tonumber((digits == "" and "0" or digits) .. "." .. (fraction == "" and "0" or fraction) .. (exponent or ""))
  if not numbers.isFinite(value) then fail("This number is too large") end
  return value + 0.0, stop
end

local function tokenize(text)
  if #text > MAX_LENGTH then fail("This is too long") end
  local tokens, at, decimal, open = {}, 1, numbers.separator(), 0
  while at <= #text do
    local value, stop
    if string.find(text, "^[%d.,]", at) and not (decimal == "." and string.find(text, "^,", at)) then
      value, stop = readNumber(text, at, decimal, open > 0)
    end
    if value then
      table.insert(tokens, { kind = "number", value = value })
      at = stop
    elseif string.find(text, "^[%a_]", at) then
      local name = string.match(text, "^[%a_][%w_]*", at)
      table.insert(tokens, { kind = "name", text = name })
      at = at + #name
    else
      local char = string.match(text, CHARACTER, at)
      if not char then fail("Unknown character") end
      at = at + #char
      if SUPERSCRIPTS[char] then
        local power = SUPERSCRIPTS[char]
        while true do
          local following = string.match(text, CHARACTER, at)
          if not following or not SUPERSCRIPTS[following] then break end
          power, at = power .. SUPERSCRIPTS[following], at + #following
        end
        if not string.match(power, "^%-?%d+$") then fail("Unknown power") end
        table.insert(tokens, { kind = "power", value = tonumber(power) + 0.0 })
      elseif LETTERS[char] then
        table.insert(tokens, { kind = "name", text = LETTERS[char] })
      elseif not BLANK[char] then
        local symbol = SYMBOLS[char] or char
        if not PLAIN[symbol] then fail("Unknown character " .. char) end
        if symbol == "*" and string.find(text, "^%*", at) then symbol, at = "^", at + 1 end  -- "**"
        if symbol == "(" then open = open + 1 elseif symbol == ")" then open = open - 1 end
        table.insert(tokens, { kind = symbol })
      end
    end
  end
  return tokens
end

-- ---------------------------------------------------------------- tree

local FUNCTIONS  -- below
local STARTS_VALUE = { number = true, name = true, ["("] = true, ["√"] = true, ["∛"] = true }

local function parse(tokens)
  local at, depth = 1, 0
  local expression

  local function kind() return tokens[at] and tokens[at].kind end

  local function arguments()
    local list = {}
    if kind() == ")" then at = at + 1 return list end
    while true do
      local item = expression()
      if kind() == "=" then  -- solve(x^2 = 2, x)
        at = at + 1
        item = { op = "-", item, expression() }
      end
      table.insert(list, item)
      local mark = kind()
      if mark == ")" then at = at + 1 return list end
      if mark == nil then return list end  -- a bracket nobody closed yet
      if mark ~= ";" and mark ~= "," then fail("Something is missing between the values") end
      at = at + 1
    end
  end

  local function primary()
    local token = tokens[at]
    if not token then fail("Something is missing at the end", true) end
    at = at + 1
    if token.kind == "number" then return { op = "number", value = token.value } end
    if token.kind == "(" then
      local inner = expression()
      if kind() == ")" then
        at = at + 1
      elseif kind() ~= nil then
        fail("A bracket is not closed")
      end
      return { op = "group", inner }
    end
    if token.kind == "name" then
      local name = token.text
      if not FUNCTIONS[name] and FUNCTIONS[string.lower(name)] then name = string.lower(name) end
      if FUNCTIONS[name] then
        if kind() ~= "(" then
          if kind() == nil then fail(name .. " needs brackets", true) end
          fail(name .. " needs brackets, like " .. name .. "(2)")
        end
        at = at + 1
        if kind() == nil then fail("Something is missing at the end", true) end
        return { op = "call", name = name, arguments() }
      end
      return { op = "name", name = token.text }
    end
    if token.kind == ")" then fail("There is a ) too many") end
    if token.kind == ";" or token.kind == "," then fail("Commas only separate values inside a function") end
    if token.kind == "=" then fail("= only works inside solve()") end
    fail("A number is missing")
  end

  local unary

  local function postfix(node)
    while true do
      local token = tokens[at]
      if token and token.kind == "!" then
        node = { op = "!", node }
      elseif token and token.kind == "%" then
        local following = tokens[at + 1] and tokens[at + 1].kind
        if following and STARTS_VALUE[following] then fail("% means percent here, use mod(a, b) for the remainder") end
        node = { op = "%", node }
      elseif token and token.kind == "power" then
        node = { op = "^", node, { op = "number", value = token.value } }
      else
        return node
      end
      at = at + 1
    end
  end

  local function power()
    local base
    local mark = kind()
    if mark == "√" or mark == "∛" then  -- binds tighter than a power: √9² is (√9)²
      at = at + 1
      depth = depth + 1
      if depth > MAX_DEPTH then fail("There are too many brackets") end
      local inner = (kind() == "√" or kind() == "∛") and power() or primary()
      depth = depth - 1
      base = postfix({ op = "call", name = mark == "√" and "sqrt" or "cbrt", { inner } })
    else
      base = postfix(primary())
    end
    if kind() == "^" then
      at = at + 1
      return { op = "^", base, unary() }
    end
    return base
  end

  function unary()
    depth = depth + 1
    if depth > MAX_DEPTH then fail("There are too many brackets") end
    local mark, node = kind(), nil
    if mark == "-" then
      at = at + 1
      node = { op = "negate", unary() }
    elseif mark == "+" then
      at = at + 1
      node = unary()
    else
      node = power()
    end
    depth = depth - 1
    return node
  end

  local function term()
    local left = unary()
    while true do
      local mark = kind()
      if mark == "*" or mark == "/" then
        at = at + 1
        left = { op = mark, left, unary() }
      elseif mark and STARTS_VALUE[mark] then  -- 2π, 3(4 + 5)
        if mark == "number" and tokens[at - 1].kind == "number" then fail("An operator is missing between two numbers") end
        left = { op = "*", left, power() }
      else
        return left
      end
    end
  end

  function expression()
    local left = term()
    while kind() == "+" or kind() == "-" do
      local mark = kind()
      at = at + 1
      left = { op = mark, left, term() }
    end
    return left
  end

  if #tokens == 0 then fail("", true) end
  local tree = expression()
  if kind() == ")" then fail("There is a ) too many") end
  if kind() == "=" then fail("= only works inside solve()") end
  if at <= #tokens then fail("Commas only separate values inside a function") end
  return tree
end

-- ---------------------------------------------------------------- evaluation

local evaluate

local function whole(value, name)
  if value ~= math.floor(value) then fail(name .. " needs whole numbers") end
  return value
end

local function factorial(n)
  if n < 0 or n ~= math.floor(n) then fail("! needs a whole number of 0 or more") end
  if n > 170 then fail("The result is too large") end
  local result = 1.0
  for i = 2, n do result = result * i end
  return result
end

local function choose(n, k, ordered)
  local name = ordered and "npr" or "ncr"
  whole(n, name) whole(k, name)
  if n < 0 or k < 0 then fail(name .. " needs numbers of 0 or more") end
  if k > n then return 0.0 end
  if not ordered then k = math.min(k, n - k) end
  if k > 5000 then fail("This would take too long") end
  local result = 1.0
  for i = 1, k do
    result = result * (n - k + i)
    if not ordered then result = result / i end
    if result == math.huge then fail("The result is too large") end
  end
  return ordered and result or math.floor(result + 0.5)
end

local function greatest(a, b)
  a, b = math.abs(whole(a, "gcd")), math.abs(whole(b, "gcd"))
  while b ~= 0 do a, b = b, math.fmod(a, b) end
  return a
end

-- The multiples of a quarter turn come out exact: sin(180°) is 0, not 1.2E-16.
local function sine(x, state)
  if state.degrees then x = math.fmod(x, 360) * PI / 180 end
  local y = math.sin(x)
  if math.abs(y) < 1e-15 and math.abs(x) > 1e-10 then return 0.0 end
  return y
end
local function cosine(x, state)
  if state.degrees then x = math.fmod(x, 360) * PI / 180 end
  local y = math.cos(x)
  return math.abs(y) < 1e-15 and 0.0 or y
end
local function toAngle(x, state) return state.degrees and x * 180 / PI or x end

local function logarithm(x, name)
  if x <= 0 then fail(name .. " needs a number above 0") end
  return math.log(x)
end
local function log10(x)
  local y = logarithm(x, "log") / math.log(10)
  local near = math.floor(y + 0.5)
  return (math.abs(y - near) < 1e-9 and math.abs(near) < 300 and 10.0 ^ near == x) and near or y
end
local function root(x, n)
  if n == 0 then fail("The 0th root does not exist") end
  if x < 0 then
    if n ~= math.floor(n) or math.fmod(n, 2) == 0 then fail("There is no real root of a negative number") end
    return -root(-x, n)
  end
  local y = x ^ (1 / n)
  local near = math.floor(y + 0.5)
  return near ^ n == x and near or y
end
local function round(x, digits)
  local scale = 10.0 ^ whole(digits or 0, "round")
  local y = x < 0 and -math.floor(-x * scale + 0.5) / scale or math.floor(x * scale + 0.5) / scale
  return numbers.isFinite(y) and y or x
end
-- Numerical methods end in noise; only the digits they can vouch for are kept.
local function significant(x, digits)
  if x == 0 or not numbers.isFinite(x) then return x end
  return tonumber(string.format("%." .. (digits - 1) .. "e", x)) + 0.0
end

local function domain(x, low, high, name)
  if x < low or x > high then fail(name .. " is not defined for this number") end
  return x
end

FUNCTIONS = {
  sqrt = { 1, 1, function(_, x) if x < 0 then fail("There is no real root of a negative number") end return math.sqrt(x) end },
  cbrt = { 1, 1, function(_, x) return root(x, 3) end },
  root = { 2, 2, function(_, x, n) return root(x, n) end },
  abs = { 1, 1, function(_, x) return math.abs(x) end },
  sign = { 1, 1, function(_, x) return x > 0 and 1 or x < 0 and -1 or 0 end },
  floor = { 1, 1, function(_, x) return math.floor(x) end },
  ceil = { 1, 1, function(_, x) return math.ceil(x) end },
  trunc = { 1, 1, function(_, x) return x < 0 and math.ceil(x) or math.floor(x) end },
  round = { 1, 2, function(_, x, digits) return round(x, digits) end },
  exp = { 1, 1, function(_, x) return math.exp(x) end },
  ln = { 1, 1, function(_, x) return logarithm(x, "ln") end },
  log = { 1, 2, function(_, x, base)
    if not base then return log10(x) end
    if base <= 0 or base == 1 then fail("log needs a base above 0 that is not 1") end
    local y = logarithm(x, "log") / math.log(base)
    local near = math.floor(y + 0.5)
    return base ^ near == x and near or y
  end },
  log2 = { 1, 1, function(_, x)
    local y = logarithm(x, "log2") / math.log(2)
    local near = math.floor(y + 0.5)
    return 2.0 ^ near == x and near or y
  end },
  log10 = { 1, 1, function(_, x) return log10(x) end },
  sin = { 1, 1, function(state, x) return sine(x, state) end },
  cos = { 1, 1, function(state, x) return cosine(x, state) end },
  tan = { 1, 1, function(state, x)
    local c = cosine(x, state)
    if c == 0 then fail("tan is not defined here") end
    return sine(x, state) / c
  end },
  asin = { 1, 1, function(state, x) return toAngle(math.asin(domain(x, -1, 1, "asin")), state) end },
  acos = { 1, 1, function(state, x) return toAngle(math.acos(domain(x, -1, 1, "acos")), state) end },
  atan = { 1, 1, function(state, x) return toAngle(math.atan(x), state) end },
  atan2 = { 2, 2, function(state, y, x)
    if x == 0 and y == 0 then fail("atan2 is not defined here") end
    local angle
    if x == 0 then
      angle = y > 0 and PI / 2 or -PI / 2
    else
      angle = math.atan(y / x)
      if x < 0 then angle = angle + (y < 0 and -PI or PI) end
    end
    return toAngle(angle, state)
  end },
  sinh = { 1, 1, function(_, x) return (math.exp(x) - math.exp(-x)) / 2 end },
  cosh = { 1, 1, function(_, x) return (math.exp(x) + math.exp(-x)) / 2 end },
  tanh = { 1, 1, function(_, x)
    if math.abs(x) > 20 then return x > 0 and 1 or -1 end
    local a, b = math.exp(x), math.exp(-x)
    return (a - b) / (a + b)
  end },
  asinh = { 1, 1, function(_, x)
    local y = math.log(math.abs(x) + math.sqrt(x * x + 1))
    return x < 0 and -y or y
  end },
  acosh = { 1, 1, function(_, x) return math.log(domain(x, 1, math.huge, "acosh") + math.sqrt(x * x - 1)) end },
  atanh = { 1, 1, function(_, x)
    if math.abs(x) >= 1 then fail("atanh is not defined for this number") end
    return math.log((1 + x) / (1 - x)) / 2
  end },
  hypot = { 2, 2, function(_, a, b) return math.sqrt(a * a + b * b) end },
  mod = { 2, 2, function(_, a, b)
    if b == 0 then fail("Division by zero") end
    return a - b * math.floor(a / b)
  end },
  gcd = { 2, 2, function(_, a, b) return greatest(a, b) end },
  lcm = { 2, 2, function(_, a, b)
    local divisor = greatest(a, b)
    return divisor == 0 and 0 or math.abs(a / divisor * b)
  end },
  ncr = { 2, 2, function(_, n, k) return choose(n, k, false) end },
  npr = { 2, 2, function(_, n, k) return choose(n, k, true) end },
  fact = { 1, 1, function(_, n) return factorial(n) end },
  min = { 1, 99, function(_, ...) return math.min(...) end },
  max = { 1, 99, function(_, ...) return math.max(...) end },
  mean = { 1, 99, function(_, ...)
    local total, count = 0.0, 0
    for _, x in ipairs({ ... }) do total, count = total + x, count + 1 end
    return total / count
  end },
  median = { 1, 99, function(_, ...)
    local list = { ... }
    table.sort(list)
    local middle = math.floor(#list / 2)
    return #list % 2 == 1 and list[middle + 1] or (list[middle] + list[middle + 1]) / 2
  end },
  -- These get their first argument unevaluated: a term of a variable.
  sum = { 1, 99, special = true },
  prod = { 1, 99, special = true },
  integral = { 3, 4, special = true },
  deriv = { 2, 3, special = true },
  solve = { 1, 3, special = true },
}

-- f(x) of an unevaluated argument.
local function functionOf(node, variable, state)
  return function(x)
    local before = state.variables[variable]
    state.variables[variable] = x
    local value = evaluate(node, state)
    state.variables[variable] = before
    return value
  end
end

-- The variable may be left out where nothing else can be meant: deriv(x^2, 3).
local function variableAt(list, index, full)
  local node = list[index]
  if node and node.op == "name" and not CONSTANTS[node.name] and #list >= full - 1 then return node.name, index + 1 end
  return "x", index
end

local function series(name, list, state)
  local variable = list[2] and list[2].op == "name" and #list == 4 and list[2].name
  if not variable then  -- a plain list of numbers
    local total = name == "sum" and 0.0 or 1.0
    for _, node in ipairs(list) do
      local x = evaluate(node, state)
      if name == "sum" then total = total + x else total = total * x end
    end
    return total
  end
  local f = functionOf(list[1], variable, state)
  local first, last = whole(evaluate(list[3], state), name), whole(evaluate(list[4], state), name)
  if last - first > BUDGET then fail("This would take too long") end
  local total = name == "sum" and 0.0 or 1.0
  for i = first, last do
    if name == "sum" then total = total + f(i) else total = total * f(i) end
  end
  return total
end

-- Gauss-Kronrod 7/15 with bisection of the worst interval. It never looks at the ends, where 1/√x has no value.
local NODES = { 0.991455371120812639206854697526329, 0.949107912342758524526189684047851, 0.864864423359769072789712788640926,
                0.741531185599394439863864773280788, 0.586087235467691130294144691693013, 0.405845151377397166906606412076961,
                0.207784955007898467600689403773245, 0.0 }
local KRONROD = { 0.022935322010529224963732008058970, 0.063092092629978553290700663189204, 0.104790010322250183839876322541518,
                  0.140653259715525918745189590510238, 0.169004726639267902826583426598550, 0.190350578064785409913256402421014,
                  0.204432940075298892414161999234649, 0.209482141084727828012999174891714 }
local GAUSS = { [2] = 0.129484966168869693270611432679082, [4] = 0.279705391489276667901467771423780,
                [6] = 0.381830050505118944950369775488975, [8] = 0.417959183673469387755102040816327 }

local function integrate(f, from, to)
  if from == to then return 0.0 end
  local function piece(a, b)
    local center, half = (a + b) / 2, (b - a) / 2
    local fine, coarse = 0.0, 0.0
    for i = 1, 8 do
      local y = i == 8 and f(center) or f(center - half * NODES[i]) + f(center + half * NODES[i])
      fine = fine + KRONROD[i] * y
      if GAUSS[i] then coarse = coarse + GAUSS[i] * y end
    end
    return { a = a, b = b, value = fine * half, miss = math.abs((fine - coarse) * half) }
  end
  local pieces = { piece(from, to) }
  while true do
    local total, miss, worst = 0.0, 0.0, 1
    for i, p in ipairs(pieces) do
      total, miss = total + p.value, miss + p.miss
      if p.miss > pieces[worst].miss then worst = i end
    end
    if miss <= math.max(1e-13, math.abs(total) * 1e-11) then return significant(total, 11) end
    if #pieces >= 120 then
      if miss <= math.max(1e-9, math.abs(total) * 1e-7) then return significant(total, 7) end
      fail("This integral has no clear value")
    end
    local p = pieces[worst]
    local middle = (p.a + p.b) / 2
    pieces[worst] = piece(p.a, middle)
    table.insert(pieces, piece(middle, p.b))
  end
end

-- Ridders' method: central differences with a shrinking step, extrapolated to a step of 0.
local function derivative(f, x)
  local step = math.max(math.abs(x), 1) * 0.05
  local best, miss = 0.0, math.huge
  local before = { (f(x + step) - f(x - step)) / (2 * step) }
  for i = 2, 10 do
    step = step / 1.4
    local row, factor = { (f(x + step) - f(x - step)) / (2 * step) }, 1.96
    for j = 2, i do
      row[j] = (row[j - 1] * factor - before[j - 1]) / (factor - 1)
      factor = factor * 1.96
      local change = math.max(math.abs(row[j] - row[j - 1]), math.abs(row[j] - before[j - 1]))
      if change <= miss then best, miss = row[j], change end
    end
    if math.abs(row[i] - before[i - 1]) >= 2 * miss then break end
    before = row
  end
  if miss > math.max(1e-5, math.abs(best) * 1e-5) then fail("There is no clear slope here") end
  if math.abs(best) < 1e-9 and miss < 1e-8 then return 0.0 end
  return significant(best, 9)
end

-- The zero of f nearest to `start`: search outward for a change of sign, then halve the interval; Newton for zeros that
-- only touch the axis. Points where f has no value (√ of a negative number) are skipped, a used-up budget is not.
local function solve(f, start, state)
  local function value(x)
    local ok, y = pcall(f, x)
    if ok and numbers.isFinite(y) then return y end
    if not ok and (type(y) ~= "table" or state.left <= 0) then error(y, 0) end
    return nil
  end
  local function clean(x)
    local near = significant(x, 13)
    return math.abs(near) < 1e-11 and 0.0 or near
  end
  local function halve(a, ya, b)
    for _ = 1, 200 do
      local middle = (a + b) / 2
      if middle == a or middle == b then break end
      local y = value(middle)
      if y == nil then return nil end
      if y == 0 then return middle end
      if (y > 0) == (ya > 0) then a = middle else b = middle end
    end
    local x = (a + b) / 2
    local y = value(x)
    return y and math.abs(y) < 1e-6 * math.max(1, math.abs(ya)) and x or nil  -- not a jump such as 1/x
  end

  local y = value(start)
  if y == 0 then return start end
  local step = math.max(math.abs(start), 1) * 0.05
  local sides = { { x = start, y = y, sign = 1 }, { x = start, y = y, sign = -1 } }
  for _ = 1, 160 do
    for _, side in ipairs(sides) do
      local x = side.x + side.sign * step
      local here = value(x)
      if here == 0 then return clean(x) end
      if here and side.y and (here > 0) ~= (side.y > 0) then
        local found = halve(side.x, side.y, x)
        if found then return clean(found) end
      end
      side.x, side.y = x, here
    end
    step = step * 1.08
  end
  for _, first in ipairs({ start, start + 1, start - 1, 0.5, -0.5 }) do
    local x = first
    for _ = 1, 60 do
      local here = value(x)
      if here == nil then break end
      if math.abs(here) < 1e-13 then return significant(x, 6) end
      local h = math.max(math.abs(x), 1) * 1e-6
      local above, below = value(x + h), value(x - h)
      if not above or not below or above == below then break end
      x = x - here * 2 * h / (above - below)
    end
  end
  fail("No solution found near " .. numbers.edit(start))
end

local function callSpecial(name, list, state)
  if name == "sum" or name == "prod" then return series(name, list, state) end
  if name == "integral" then
    local variable, at = variableAt(list, 2, 4)
    if #list - at ~= 1 then fail("integral needs a term, a start and an end") end
    return integrate(functionOf(list[1], variable, state), evaluate(list[at], state), evaluate(list[at + 1], state))
  end
  local variable, at = variableAt(list, 2, 3)
  if #list > at then fail(name .. " has too many values") end
  local f = functionOf(list[1], variable, state)
  if name == "deriv" then
    if not list[at] then fail("deriv needs a term and a position") end
    return derivative(f, evaluate(list[at], state))
  end
  return solve(f, list[at] and evaluate(list[at], state) or 1.0, state)
end

function evaluate(node, state)
  state.left = state.left - 1
  if state.left <= 0 then fail("This would take too long") end
  local op = node.op
  local value
  if op == "number" then
    return node.value
  elseif op == "group" then
    return evaluate(node[1], state)
  elseif op == "name" then
    local name = node.name
    value = state.variables[name] or CONSTANTS[name] or CONSTANTS[string.lower(name)]
    if string.lower(name) == "ans" then value = state.ans or 0.0 end
    if not value then fail("Unknown name " .. name) end
  elseif op == "+" or op == "-" then
    local left, right = evaluate(node[1], state), evaluate(node[2], state)
    if node[2].op == "%" then right = left * right end  -- 200 + 10% is 220
    value = op == "+" and left + right or left - right
    -- 0.1 + 0.2 - 0.3 is 0. Whole numbers are exact already.
    if math.abs(value) < 1e-15 * math.max(math.abs(left), math.abs(right))
      and (left ~= math.floor(left) or right ~= math.floor(right)) then value = 0.0 end
  elseif op == "*" then
    value = evaluate(node[1], state) * evaluate(node[2], state)
  elseif op == "/" then
    local left, right = evaluate(node[1], state), evaluate(node[2], state)
    if right == 0 then fail("Division by zero") end
    value = left / right
  elseif op == "^" then
    local base, power = evaluate(node[1], state), evaluate(node[2], state)
    if base == 0 and power < 0 then fail("Division by zero") end
    if base < 0 and power ~= math.floor(power) then fail("There is no real power of a negative number here") end
    value = (base + 0.0) ^ power
  elseif op == "negate" then
    value = -evaluate(node[1], state)
  elseif op == "%" then
    value = evaluate(node[1], state) / 100
  elseif op == "!" then
    value = factorial(evaluate(node[1], state))
  elseif op == "call" then
    local spec, list = FUNCTIONS[node.name], node[1]
    if #list < spec[1] then fail(node.name .. " needs " .. (spec[1] == 1 and "a value" or spec[1] .. " values"), true) end
    if #list > spec[2] then fail(node.name .. " has too many values") end
    if spec.special then
      value = callSpecial(node.name, list, state)
    else
      local values = {}
      for i, item in ipairs(list) do values[i] = evaluate(item, state) end
      value = spec[3](state, (table.unpack or unpack)(values))
    end
  end
  if value ~= value then fail("This has no result") end
  if value == math.huge or value == -math.huge then fail("The result is too large") end
  return value + 0.0
end

-- ---------------------------------------------------------------- entry points

M.functions = FUNCTIONS

-- value, or nil and { message, incomplete }. `incomplete`: the text stops in the middle, as it does while typing.
-- options: ans (the last result), degrees (for sin and its relatives).
function M.calculate(text, options)
  options = options or {}
  local state = { left = BUDGET, ans = options.ans, degrees = options.degrees == true, variables = {} }
  local ok, value = pcall(function() return evaluate(parse(tokenize(text)), state) end)
  if ok then return value == 0 and 0.0 or value end  -- no "-0"
  if type(value) == "table" then return nil, value end
  return nil, { message = "This cannot be calculated", incomplete = false }
end

return M
