--!nonstrict
-- How numbers and dates are written, and what is kept.

local dates = require("../lib/dates.luau")
local numbers = require("../lib/numbers.luau")
local store = require("../lib/store.luau")
local kit = require("../ui/kit.luau")
local datesPage = require("./dates.luau")

local M = {}
local S = store.S

function M.render(ctx)
  local function done() store.save() ctx.render() end
  local decimals = { "auto", "0", "2", "3", "4", "6" }
  local decimalLabels = { "As needed", "None", "2", "3", "4", "6" }
  local formats, formatLabels = { "auto" }, { "System" }
  for _, id in ipairs(dates.FORMATS) do
    table.insert(formats, id)
    table.insert(formatLabels, dates.FORMAT_LABELS[id])
  end
  return {
    kit.subpage(ctx, "Options"),
    kit.card({ key = "number-options" }, {
      kit.heading("Numbers"),
      kit.selectRow("separator", "Decimal sign", { "auto", "comma", "point" }, { "System", "Comma: 1,5", "Point: 1.5" }, numbers.options.separator,
                    function(value) numbers.options.separator = value done() end),
      kit.selectRow("decimals", "Decimals", decimals, decimalLabels, numbers.options.decimals,
                    function(value) numbers.options.decimals = value done() end),
      kit.toggleRow("group", "Group digits", numbers.options.group, function(on) numbers.options.group = on done() end,
                    numbers.options.group and "1 234 567" or "1234567"),
      kit.muted("Results: " .. numbers.format(1234567.891), { key = "example" }),
    }),
    kit.card({ key = "date-options" }, {
      kit.heading("Dates"),
      kit.selectRow("date-format", "Written as", formats, formatLabels, dates.options.format, function(value)
        dates.options.format = value
        datesPage.rewrite()
        done()
      end),
    }),
    kit.card({ key = "history-options" }, {
      kit.heading("History"),
      kit.toggleRow("keep-history", "Keep it after a restart", S.keepHistory, function(on) S.keepHistory = on done() end,
                    "The last " .. store.HISTORY_LIMIT .. " calculations"),
    }),
  }
end

return M
