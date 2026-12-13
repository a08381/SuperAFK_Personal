--Drops Reset Countdown Steam Workshop Page: https://steamcommunity.com/sharedfiles/filedetails/?id=1688661034
--Website Version: https://dst-skins-checklist.firebaseapp.com/drops
--Created by Instant Noodles: https://steamcommunity.com/id/instant-noodles
--This mod may not be copied, altered, or reproduced in any way without the explicit and prior permission of the author

local DropsCounterWidget = require("widgets/super_afk_dropscounterwidget")
local DropsFunc = require("super_afk_drops_func")
local Image = require("widgets/image")
local Text = require("widgets/text")
local Widget = require("widgets/widget")

local ldateFormat = DropsFunc.ldateFormat
local locScale = DropsFunc.locScale

local boxW, boxH = 370, 140
local family = TheSim:IsBorrowed()
local font = NUMBERFONT

local ldt = os.date("*t", os.time())
local udt = os.date("!*t", os.time())
local shift = os.difftime(os.time(ldt), os.time(udt))
local shift_h, shift_m = math.modf(shift / 60 / 60 + (ldt.isdst and 1 or 0))
shift_m = shift_m * 60
local tz = string.format(" (GMT%+05d)", shift_h * 100 + shift_m)

local reseth = (21 + shift_h)
local resetm = (40 + shift_m)
local dreseth = reseth % 24
local dresetm = resetm % 60
dreseth = ((resetm >= 60) and dreseth + 1 or (resetm < 0) and dreseth - 1 or dreseth)

local dreset = {year = 0, month = 0, day = 0, hour = dreseth, min = dresetm, sec = 0}
local wreset = {year = 0, month = 0, day = 0, hour = dreseth, min = dresetm, sec = 0}

local function refreshldt(now)
  ldt = os.date("*t", now or os.time())
end

local function getdreset(now)
  refreshldt(now)

  dreset.year = ldt.year
  dreset.month = ldt.month
  if (ldt.hour > dreseth or (ldt.hour == dreseth and ldt.min >= dresetm)) then
    dreset.day = ldt.day + 1
  else
    dreset.day = ldt.day
  end
  dreset.hour = dreseth
  dreset.min = dresetm
  dreset.sec = 0
end

local function getwreset(now)
  refreshldt(now)

  local weekday = 4
  local current = tonumber(os.date("%w", now)) or 0
  weekday = (reseth >= 24 and weekday + 1 or reseth < 0 and weekday - 1 or weekday)

  wreset.year = ldt.year
  wreset.month = ldt.month
  wreset.day = ldt.day + weekday - current
  wreset.hour = dreseth
  wreset.min = dresetm
  wreset.sec = 0

  if ((now or os.time()) > os.time(wreset)) then
    wreset.day = ldt.day + weekday - current + 7
  end
end

local function formatCD(modstr, lang, d, h, m, s)
  local cd = modstr.countdown.getCD
  local u1, u2, u3, u4 = cd.a[lang], cd.b[lang], cd.c[lang], cd.d[lang]
  local v1 = math.floor(d)
  local v2 = math.floor(h)
  local v3 = math.floor(m)
  local v4 = math.floor(s)

  local out = ""
  if v1 ~= 0 then
    out = out .. " " .. v1 .. u1
  end
  if v1 ~= 0 or v2 ~= 0 then
    out = out .. " " .. v2 .. u2
  end
  if v1 ~= 0 or v2 ~= 0 or v3 ~= 0 then
    out = out .. " " .. v3 .. u3
  end
  out = out .. " " .. v4 .. u4
  return out
end

local function getDiff(modstr, lang, period, now)
  local cur = now or os.time()
  if (period == "daily") then
    getdreset(cur)
    local diff = os.difftime(os.time(dreset), cur)
    return modstr.countdown.getDiff.a[lang]
      .. formatCD(modstr, lang, 0, (diff / 60 / 60) % 24, (diff / 60) % 60, diff % 60)
      .. modstr.countdown.getDiff.c[lang]
  elseif (period == "weekly") then
    getwreset(cur)
    local diff = os.difftime(os.time(wreset), cur)
    return modstr.countdown.getDiff.b[lang]
      .. formatCD(modstr, lang, (diff / 60 / 60 / 24) % 7, (diff / 60 / 60) % 24, (diff / 60) % 60, diff % 60)
      .. modstr.countdown.getDiff.c[lang]
  end
  return ""
end

local function getNow(modstr, lang, format, now)
  return ldateFormat(now or os.time(), modstr.units, lang, format, "full") .. tz
end

local function getDaily(modstr, lang, format, pendingGift, now)
  local cur = now or os.time()
  refreshldt(cur)
  local day = ldateFormat(cur, modstr.units, lang, format, "md")
  local term = ""

  if ((ldt.hour == dreseth and ldt.min == dresetm and ldt.sec == 0) or (not pendingGift and IsDailyGiftItemPending())) then
    term = modstr.countdown.getDaily.a[lang]
  elseif (ldt.hour > dreseth or (ldt.hour == dreseth and ldt.min >= dresetm)) then
    if (TheFrontEnd:GetIsOfflineMode() or not TheNet:IsOnlineMode()) then
      term = modstr.countdown.getDaily.b[lang]
    else
      term = modstr.countdown.getDaily.c[lang]
    end
  else
    term = modstr.countdown.getDaily.d[lang]
  end

  return (not family) and (modstr.countdown.getDaily.e[lang] .. day .. term) or (modstr.countdown.getDaily.f[lang])
end

local function getWeekly(modstr, lang, format, now)
  local cur = now or os.time()
  getwreset(cur)
  local nreset = os.time(wreset)
  local next_str = ldateFormat(nreset, modstr.units, lang, format, "md")
  local lreset = nreset - 7 * 24 * 60 * 60
  local dstnow = ldt.isdst
  local dstnext = os.date("*t", nreset).isdst
  local dstlast = os.date("*t", lreset).isdst

  if (dstnow == dstlast and dstnow == dstnext) then
  elseif (dstnow and dstlast and not dstnext) then
    lreset = lreset - 60 * 60
  elseif (not dstnow and not dstlast and dstnext) then
    lreset = lreset + 60 * 60
  end

  local last_str = ldateFormat(lreset, modstr.units, lang, format, "md")

  local str = (not family)
    and (modstr.countdown.getWeekly.a[lang] .. last_str .. modstr.countdown.getWeekly.c[lang] .. next_str .. modstr.countdown.getWeekly.d[lang])
    or (modstr.countdown.getWeekly.b[lang] .. last_str .. modstr.countdown.getWeekly.c[lang] .. next_str .. modstr.countdown.getWeekly.d[lang])

  return str, lreset, nreset
end

local function getTime(modstr, lang, period, format)
  getwreset()
  local tod = format == "12" and (dreseth >= 12 and modstr.units.time[lang][2] or modstr.units.time[lang][1]) or ""
  local hour = format == "12" and (string.format("%d", dreseth > 12 and dreseth - 12 or dreseth == 0 and 12 or dreseth)) or dreseth
  local day = ldateFormat(os.time(wreset), modstr.units, lang, format, "wd")

  if (lang == "RU" and format == "12") then
    tod = (dreseth >= 5 and dreseth < 12) and modstr.units.time[lang][1]
      or (dreseth >= 12 and dreseth < 17) and modstr.units.time[lang][2]
      or (dreseth >= 17 and dreseth < 24) and modstr.units.time[lang][3]
      or modstr.units.time[lang][4]
  end

  if (period == "daily") then
    if (lang == "ZH" or lang == "ZT") then
      return modstr.countdown.getTime.a[lang] .. tod .. hour .. ":" .. string.format("%02d", dresetm) .. ":00" .. modstr.countdown.getTime.d[lang]
    else
      return modstr.countdown.getTime.a[lang] .. hour .. ":" .. string.format("%02d", dresetm) .. ":00 " .. tod .. modstr.countdown.getTime.d[lang]
    end
  elseif (period == "weekly") then
    if (lang == "ZH" or lang == "ZT") then
      return modstr.countdown.getTime.b[lang] .. day .. modstr.countdown.getTime.c[lang] .. tod .. hour .. ":" .. string.format("%02d", dresetm) .. ":00" .. modstr.countdown.getTime.d[lang]
    else
      return modstr.countdown.getTime.b[lang] .. day .. modstr.countdown.getTime.c[lang] .. hour .. ":" .. string.format("%02d", dresetm) .. ":00 " .. tod .. modstr.countdown.getTime.d[lang]
    end
  end
  return ""
end

local function shiftY(var, units)
  local vec = var:GetPosition()
  var:SetPosition(vec.x, vec.y + units)
end

local DropsCountdownWidget = Class(Widget, function(self, options)
  Widget._ctor(self, "DropsCountdownWidget")
  self.root = self:AddChild(Widget("root"))

  self._lang = options.language
  self._modstr = options.strings
  self._format = options.clock
  self._pendingGift = IsDailyGiftItemPending()
  self._last_sec = -1
  self._is_open = true
  self._next_wreset = 0

  local lang = self._lang
  local modstr = self._modstr
  local format = self._format
  local now = os.time()

  self.box = self.root:AddChild(Image("images/ui.xml", "black.tex"))
  self.box:SetTint(1, 1, 1, 0.75)
  self.box:SetSize(boxW, boxH)
  self.box:SetPosition(-boxW * 2 / 3, -boxH / 2)

  local dailyFontSize = lang == "RU" and 17.5 or lang == "VI" and 17 or 18
  local weeklyStr, curWeek, nextWReset = getWeekly(modstr, lang, format, now)
  self._curWeek = curWeek
  self._next_wreset = nextWReset

  self.time = self.box:AddChild(Text(font, locScale(22, lang), getNow(modstr, lang, format, now)))
  self.daily = self.box:AddChild(Text(font, locScale(dailyFontSize, lang), getDaily(modstr, lang, format, self._pendingGift, now)))
  self.dailytime = self.box:AddChild(Text(font, locScale(16, lang), getTime(modstr, lang, "daily", format)))
  self.dtimer = self.box:AddChild(Text(font, locScale(16, lang), getDiff(modstr, lang, "daily", now)))
  self.weekly = self.box:AddChild(Text(font, locScale(18, lang), weeklyStr, {0, 1, 0, 1}))
  self.weeklytime = self.box:AddChild(Text(font, locScale(16, lang), getTime(modstr, lang, "weekly", format)))
  self.wtimer = self.box:AddChild(Text(font, locScale(16, lang), getDiff(modstr, lang, "weekly", now)))

  self.counter = self.root:AddChild(DropsCounterWidget(options, curWeek))

  self.time:SetPosition(0, boxH / 2 - 16)
  self.daily:SetPosition(0, boxH / 2 - 38)
  self.dailytime:SetPosition(0, boxH / 2 - 56)
  self.dtimer:SetPosition(0, boxH / 2 - 72)
  self.weekly:SetPosition(0, boxH / 2 - 92)
  self.weeklytime:SetPosition(0, boxH / 2 - 108)
  self.wtimer:SetPosition(0, boxH / 2 - 124)

  if (not options.resettime) then
    self.dailytime:Hide()
    self.weeklytime:Hide()
    shiftY(self.time, -12)
    shiftY(self.daily, -12)
    shiftY(self.weekly, -6)
    shiftY(self.wtimer, 6)
  end

  if (family) then
    self.dailytime:Hide()
    self.dtimer:Hide()

    shiftY(self.time, -12)
    shiftY(self.daily, -14)
    shiftY(self.weekly, 12)

    if (options.resettime) then
      shiftY(self.weeklytime, 12)
      shiftY(self.wtimer, 12)
    else
      shiftY(self.wtimer, 12)

      if (lang == "RU") then
        shiftY(self.time, 8)
        shiftY(self.daily, 6)
      end
    end
  end

  if (not options.datetime) then
    self.time:Hide()
    self.title = self.box:AddChild(Text(font, locScale(22, lang), modstr.title[lang]))
    self.title:SetPosition(self.time:GetPosition().x, self.time:GetPosition().y)
  end

  self.inst:ListenForEvent("giftreceiverupdate", function()
    local w = select(2, getWeekly(self._modstr, self._lang, self._format))
    self._curWeek = w
    self.counter:SetWeek(w)
    self.counter:Drop()
    if self._is_open then
      self:RefreshDisplay(os.time())
    end
  end, ThePlayer)

  self:StartWeekTask()
  self:StartUpdating()
end)

function DropsCountdownWidget:StartWeekTask()
  if self.task == nil then
    self.task = self.inst:DoPeriodicTask(10, function()
      local _, checkWeek = getWeekly(self._modstr, self._lang, self._format)
      if (checkWeek ~= self._curWeek) then
        self.counter:SetWeek(checkWeek)
        self._curWeek = checkWeek
      end
    end)
  end
end

function DropsCountdownWidget:StopWeekTask()
  if self.task ~= nil then
    self.task:Cancel()
    self.task = nil
  end
end

function DropsCountdownWidget:RefreshDisplay(now)
  local lang = self._lang
  local modstr = self._modstr
  local format = self._format
  local cur = now or os.time()

  self.time:SetString(getNow(modstr, lang, format, cur))
  self.dtimer:SetString(getDiff(modstr, lang, "daily", cur))
  self.wtimer:SetString(getDiff(modstr, lang, "weekly", cur))

  if cur >= self._next_wreset then
    local weeklyStr, curWeek, nextWReset = getWeekly(modstr, lang, format, cur)
    self._next_wreset = nextWReset
    if curWeek ~= self._curWeek then
      self._curWeek = curWeek
      self.counter:SetWeek(curWeek)
    end
    self.weekly:SetString(weeklyStr)
  end

  local curDailyStr = self.daily:GetString()
  if ((string.find(curDailyStr, modstr.countdown.onUpdate.a[lang]) == nil) or (self._pendingGift and not IsDailyGiftItemPending())) then
    curDailyStr = getDaily(modstr, lang, format, self._pendingGift, cur)
    self.daily:SetString(curDailyStr)
    self._pendingGift = IsDailyGiftItemPending()
  end

  if (string.find(curDailyStr, modstr.countdown.onUpdate.a[lang]) ~= nil or string.find(curDailyStr, modstr.countdown.onUpdate.b[lang]) ~= nil) then
    self.daily:SetColour(0, 1, 0, 1)
  elseif (string.find(getDaily(modstr, lang, format, self._pendingGift, cur), modstr.countdown.onUpdate.c[lang]) ~= nil or string.find(curDailyStr, modstr.countdown.onUpdate.d[lang]) ~= nil) then
    self.daily:SetColour(1, 0, 0, 1)
  else
    self.daily:SetColour(1, 1, 0, 1)
  end
end

function DropsCountdownWidget:CloseWeekly()
  self.counter:CloseWeekly()
end

function DropsCountdownWidget:OpenWeekly()
  self.counter:OpenWeekly()
end

function DropsCountdownWidget:GetWeeklyBtnOffset()
  return self.counter:GetWeeklyBtnOffset()
end

function DropsCountdownWidget:GetWeeklyCloseOffset()
  return self.counter:GetWeeklyCloseOffset()
end

function DropsCountdownWidget:RefreshWeekly()
  self.counter:RefreshWeekly()
end

function DropsCountdownWidget:Close()
  self._is_open = false
  self:StopUpdating()
  self:StopWeekTask()
  self.box:Hide()
  self.counter:Close()
end

function DropsCountdownWidget:Open()
  self._is_open = true
  self.box:Show()
  self.counter:Open()
  self._last_sec = -1
  self:RefreshDisplay(os.time())
  self:StartWeekTask()
  self:StartUpdating()
end

function DropsCountdownWidget:GetFTUE()
  return self.counter:GetFTUE()
end

function DropsCountdownWidget:DisableFTUE()
  self.counter:DisableFTUE()
end

function DropsCountdownWidget:OnUpdate(dt)
  if not self._is_open then
    self:StopUpdating()
    return
  end

  local now = os.time()
  if now == self._last_sec then
    return
  end
  self._last_sec = now
  self:RefreshDisplay(now)
end

function DropsCountdownWidget:Kill()
  self:StopUpdating()
  self:StopWeekTask()
  Widget.Kill(self)
end

return DropsCountdownWidget
