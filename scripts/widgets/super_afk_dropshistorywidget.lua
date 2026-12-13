--Drops Reset Countdown Steam Workshop Page: https://steamcommunity.com/sharedfiles/filedetails/?id=1688661034
--Website Version: https://dst-skins-checklist.firebaseapp.com/drops
--Created by Instant Noodles: https://steamcommunity.com/id/instant-noodles
--This mod may not be copied, altered, or reproduced in any way without the explicit and prior permission of the author

local DropsFunc = require("super_afk_drops_func")
local Image = require("widgets/image")
local Text = require("widgets/text")
local Widget = require("widgets/widget")

local ldateFormat = DropsFunc.ldateFormat
local locScale = DropsFunc.locScale

local boxW, boxH = 370, 100
local font = NUMBERFONT
local lookup = {[3] = 72, [5] = 100, [7] = 128, [9] = 156, [12] = 200}
local titlesize = {EN = 22, EU = 22, RU = 20, ZH = 22, ZT = 22, PT = 22, KO = 22, VI = 22}

local function reverse_skins(a, b)
  if a.modified_time ~= b.modified_time then
    return a.modified_time > b.modified_time
  end
  return a.item_type > b.item_type
end

local function getLastInto(num, modstr, lang, format, prefArr, rariArr, skinArr, timeArr)
  local skinslist = TheInventory:GetFullInventory()
  table.sort(skinslist, reverse_skins)

  local total = #skinslist
  local count = num > total and total or num

  for i = 1, num do
    if i <= count then
      local entry = skinslist[i]
      prefArr[i] = entry.item_type
      rariArr[i] = STRINGS.UI.RARITY[GetRarityForItem(entry.item_type)]
      skinArr[i] = STRINGS.SKIN_NAMES[entry.item_type]
      timeArr[i] = ldateFormat(entry.modified_time, modstr.units, lang, format, "fullb")
    else
      prefArr[i] = nil
      rariArr[i] = nil
      skinArr[i] = nil
      timeArr[i] = nil
    end
  end

  local sig = ""
  if count > 0 then
    sig = total .. ":" .. tostring(skinslist[1].item_id or skinslist[1].item_type) .. ":" .. tostring(skinslist[1].modified_time)
  else
    sig = "0"
  end

  return total, sig
end

local DropsHistoryWidget = Class(Widget, function(self, options)
  Widget._ctor(self, "DropsHistoryWidget")
  self.root = self:AddChild(Widget("root"))
  self.root:SetPosition(0, -139 - 29)

  self._lang = options.language
  self._modstr = options.strings
  self._format = options.clock
  self._size = options.size
  self._boxH = lookup[self._size] + 15
  self._dirty = false
  self._last_sig = nil
  self._quick_tries = 0
  self._prefArr = {}
  self._rariArr = {}
  self._skinArr = {}
  self._timeArr = {}

  local lang = self._lang
  local modstr = self._modstr
  local format = self._format
  local size = self._size
  local boxH_local = self._boxH

  self.box = self.root:AddChild(Image("images/ui.xml", "black.tex"))
  self.box:SetTint(1, 1, 1, 0.75)
  self.box:SetSize(boxW, boxH_local)
  self.box:SetPosition(-boxW * 2 / 3, -boxH_local / 2)

  self.indx, self.date, self.skin, self.rari = {}, {}, {}, {}

  if (lang == "RU" and size == 3) then
    self.title = self.box:AddChild(Text(font, locScale(titlesize[lang], lang), modstr.history.title.a[lang] .. size .. modstr.history.title.c[lang]))
  else
    self.title = self.box:AddChild(Text(font, locScale(titlesize[lang], lang), modstr.history.title.a[lang] .. size .. modstr.history.title.b[lang]))
  end

  self.title:SetPosition(0, boxH_local / 2 - 12)

  for i = 1, size do
    self.indx[i] = self.box:AddChild(Text(font, locScale(14, lang), i .. "."))
    if (lang == "RU" and format == "24") then
      self.date[i] = self.box:AddChild(Text(font, locScale(15, lang), ""))
    else
      self.date[i] = self.box:AddChild(Text(font, locScale(14, lang), ""))
    end
    self.skin[i] = self.box:AddChild(Text(font, locScale(14, lang), ""))
    self.rari[i] = self.box:AddChild(Text(font, locScale(12, lang), ""))
    self.indx[i]:SetPosition(-40 - boxW / 3, boxH_local / 2 - 18 + (-14 * i))
  end

  if ((TheFrontEnd:GetIsOfflineMode() or not TheNet:IsOnlineMode()) and (not TheInventory:HasSupportForOfflineSkins() or not TheInventory:HasDownloadedInventory())) then
    self.error = self.box:AddChild(Text(font, locScale(14, lang), modstr.history.error[lang]))
    self.error:SetPosition(0, boxH_local / 2 - 18 - 14)

    for i = 1, size do
      self.indx[i]:Hide()
    end
  end

  self:UpdateHistory(true)
  self:StartInitialSync()

  if ThePlayer ~= nil then
    local function schedule_refresh()
      if not self.shown then
        self._dirty = true
        return
      end
      if self._refresh_debounce ~= nil then
        self._refresh_debounce:Cancel()
      end
      self._refresh_debounce = self.inst:DoTaskInTime(1.5, function()
        self._refresh_debounce = nil
        if self.inst:IsValid() and self.shown then
          self:UpdateHistory()
        else
          self._dirty = true
        end
      end)
    end

    self.inst:ListenForEvent("giftreceiverupdate", schedule_refresh, ThePlayer)
    self.inst:ListenForEvent("idle_mods.skins_count_changed", schedule_refresh, ThePlayer)
  end
end)

function DropsHistoryWidget:UpdateHistory(force)
  local lang = self._lang
  local format = self._format
  local size = self._size
  local boxH_local = self._boxH
  local pref = self._prefArr
  local rari = self._rariArr
  local skin = self._skinArr
  local time = self._timeArr

  local ownnum, sig = getLastInto(size, self._modstr, lang, format, pref, rari, skin, time)
  self._dirty = false

  if not force and sig == self._last_sig then
    return ownnum
  end
  self._last_sig = sig

  if (ownnum > 0 and #self.date == size) then
    local hide_rari = KnownModIndex:IsModEnabled("workshop-1240565842")

    for i = 1, size do
      local skin_str = skin[i] and ("-   " .. skin[i]) or ""
      local rari_str = rari[i] and (" (" .. rari[i] .. ")") or ""

      self.date[i]:SetString(time[i] or "")
      self.skin[i]:SetString(skin_str)
      self.rari[i]:SetString(rari_str)
      if pref[i] ~= nil then
        self.rari[i]:SetColour(GetColorForItem(pref[i]))
      end

      self.date[i]:SetPosition(-30 - boxW / 3 + self.date[i]:GetRegionSize() * 0.5, boxH_local / 2 - 18 + (-14 * i))

      local shift = 0
      if (format == "12") then
        shift = -80
        if (lang == "RU") then
          shift = -75
        elseif (lang == "PT") then
          shift = -100
        end
      else
        shift = -90
        if (lang == "PT") then
          shift = -110
        elseif (lang ~= "EN" and lang ~= "EU" and lang ~= "VI") then
          shift = -100
        end
      end

      self.skin[i]:SetPosition(shift + boxW / 6 + self.skin[i]:GetRegionSize() * 0.5, boxH_local / 2 - 18 + (-14 * i))
      self.rari[i]:SetPosition(shift + boxW / 6 + self.rari[i]:GetRegionSize() * 0.5 + self.skin[i]:GetRegionSize(), boxH_local / 2 - 18 + (-14 * i))

      local truncSkinStr = false
      if (self.skin[i]:GetRegionSize() >= boxW / 2 - (shift + boxW / 6) - 25) then
        self.skin[i]:SetMultilineTruncatedString(skin_str, 1, boxW / 2 - (shift + boxW / 6) - 15, nil, true, false)
        self.skin[i]:SetPosition(shift + boxW / 6 + self.skin[i]:GetRegionSize() * 0.5, boxH_local / 2 - 18 + (-14 * i))
        truncSkinStr = true
      end

      local truncRariWidth = boxW / 2 - (shift + boxW / 6 + self.skin[i]:GetRegionSize()) - 15
      if hide_rari then
        truncSkinStr = true
      end

      if (truncSkinStr or truncRariWidth <= 0) then
        self.rari[i]:SetString("")
      elseif (self.rari[i]:GetRegionSize() >= truncRariWidth) then
        self.rari[i]:SetMultilineTruncatedString(rari_str, 1, truncRariWidth, 20, true, false)
        self.rari[i]:SetPosition(shift + boxW / 6 + self.rari[i]:GetRegionSize() * 0.5 + self.skin[i]:GetRegionSize(), boxH_local / 2 - 18 + (-14 * i))
      end
    end
  end

  if (self.error and TheInventory:HasDownloadedInventory() and ownnum > 0) then
    self.error:Kill()
    self.error = nil

    for i = 1, size do
      self.indx[i]:Show()
    end
  end

  return ownnum
end

function DropsHistoryWidget:StartInitialSync()
  self:StopTasks()
  if not self.shown or self.error ~= nil or TheInventory:HasDownloadedInventory() then
    return
  end

  self._quick_tries = 0
  self.quick = self.inst:DoPeriodicTask(0.5, function()
    self._quick_tries = self._quick_tries + 1
    if not self.shown or self.error ~= nil then
      self:StopTasks()
      return
    end
    local ownnum = self:UpdateHistory()
    if TheInventory:HasDownloadedInventory() or ownnum > 0 or self._quick_tries >= 20 then
      self:StopTasks()
    end
  end)
end

function DropsHistoryWidget:StopTasks()
  if self.quick ~= nil then
    self.quick:Cancel()
    self.quick = nil
  end
  if self._refresh_debounce ~= nil then
    self._refresh_debounce:Cancel()
    self._refresh_debounce = nil
  end
end

function DropsHistoryWidget:OnHide()
  self:StopTasks()
end

function DropsHistoryWidget:OnShow()
  if self._dirty or self._last_sig == nil then
    self:UpdateHistory()
  else
    -- Refresh once on expand to reflect any skins opened while collapsed
    self:UpdateHistory()
  end
  self:StartInitialSync()
end

function DropsHistoryWidget:Kill()
  self:StopTasks()
  Widget.Kill(self)
end

return DropsHistoryWidget
