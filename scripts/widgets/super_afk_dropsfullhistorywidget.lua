--Drops Reset Countdown Steam Workshop Page: https://steamcommunity.com/sharedfiles/filedetails/?id=1688661034
--Website Version: https://dst-skins-checklist.firebaseapp.com/drops
--Created by Instant Noodles: https://steamcommunity.com/id/instant-noodles
--This mod may not be copied, altered, or reproduced in any way without the explicit and prior permission of the author

local DropsFunc = require("super_afk_drops_func")
local DropsPreviewWidget = require("widgets/super_afk_dropspreviewwidget")
local Image = require("widgets/image")
local ImageButton = require("widgets/imagebutton")
local Templates = require("widgets/redux/templates")
local Text = require("widgets/text")
local Widget = require("widgets/widget")

local ldateFormat = DropsFunc.ldateFormat
local locScale = DropsFunc.locScale
local roundNum = DropsFunc.roundNum
local replaceNaN = DropsFunc.replaceNaN

local boxW, boxH = 600, 400
local font = NUMBERFONT

local rarityList = {}
for k, _ in pairs(RARITY_ORDER) do
  table.insert(rarityList, k)
end
table.sort(rarityList, function(a, b)
  return RARITY_ORDER[a] > RARITY_ORDER[b]
end)

local function reverse_skins(a, b)
  if a.modified_time ~= b.modified_time then
    return a.modified_time > b.modified_time
  end
  return a.item_type > b.item_type
end

local function getData(modstr, lang, format, breakdown, invalid)
  local skinslist = TheInventory:GetFullInventory()
  local data = {}

  for i = 1, #rarityList do
    breakdown[rarityList[i]] = 0
  end

  table.sort(skinslist, reverse_skins)

  for i = 1, #skinslist do
    local entry = skinslist[i]
    local mtime = entry.modified_time
    local itype = entry.item_type
    local rari_key = GetRarityForItem(itype)

    if mtime < 0 or RARITY_ORDER[rari_key] == nil then
      if invalid[itype] == nil then
        print("[Drops Reset Countdown] Skin with invalid data detected: " .. tostring(itype) .. " / " .. tostring(mtime) .. " / " .. tostring(rari_key))
        invalid[itype] = mtime
      end
    else
      local ttbl = {}
      ttbl["pref"] = itype
      ttbl["rari"] = STRINGS.UI.RARITY[rari_key]
      ttbl["skin"] = STRINGS.SKIN_NAMES[itype]
      ttbl["time"] = ldateFormat(mtime, modstr.units, lang, format, "full")
      table.insert(data, ttbl)

      breakdown[rari_key] = breakdown[rari_key] + 1
    end
  end

  return data
end

local DropsFullHistoryWidget = Class(Widget, function(self, options)
  Widget._ctor(self, "DropsFullHistoryWidget")
  self.root = self:AddChild(Widget("root"))

  self._lang = options.language
  self._modstr = options.strings
  self._directory = options.directory
  self._format = options.clock
  self._mod = options.modname
  self._version = options.modversion
  self._breakdown = {}
  self._invalid = {}
  self._dirty = true

  local lang = self._lang
  local modstr = self._modstr
  local format = self._format

  local function HistoryConstruct()
    local row = Widget("row")
    row.root = row:AddChild(Widget("root"))
    row.idx = row.root:AddChild(Text(font, locScale(18, lang)))
    if (lang == "EN" or lang == "EU") then
      row.time = row.root:AddChild(Text(font, locScale(18, lang)))
    elseif (lang == "RU") then
      row.time = row.root:AddChild(Text(font, locScale(17, lang)))
    else
      row.time = row.root:AddChild(Text(font, locScale(16, lang)))
    end
    row.skin = row.root:AddChild(Text(font, locScale(18, lang)))
    row.rari = row.root:AddChild(Text(font, locScale(16, lang)))
    row.hover = row.skin:AddChild(ImageButton("images/ui.xml", "blank.tex", "blank.tex", "blank.tex", nil, nil, {1, 1}, {0, 0}))

    return row
  end

  local function HistoryUpdate(_, row, data, idx)
    if (data) then
      row.idx:SetString(idx .. ".")
      row.time:SetString(data.time)
      if data.skin == "n/a" then
        row.skin:SetString("-   " .. data.skin .. " (" .. data.pref .. ")")
      else
        row.skin:SetString("-   " .. data.skin)
      end
      row.rari:SetString(" (" .. data.rari .. ")")
      row.rari:SetColour(GetColorForItem(data.pref))
      row.idx:SetPosition(-60 - boxW / 3, 0)
      row.time:SetPosition(-30 - boxW / 3 + row.time:GetRegionSize() * 0.5, 0)

      row.hover.image:ScaleToSize(row.skin:GetRegionSize())
      row.hover.OnGainFocus = function()
        self:ShowPreview(data.pref)
      end
      row.hover.OnLoseFocus = function()
        self:HidePreview()
      end

      if (format == "12") then
        local shift = -150
        if (lang == "RU") then
          shift = -120
        elseif (lang == "ZH" or lang == "ZT") then
          shift = -145
        elseif (lang == "PT") then
          shift = -170
        elseif (lang == "KO") then
          shift = -140
        end
        row.skin:SetPosition(shift + boxW / 6 + row.skin:GetRegionSize() * 0.5, 0)
        row.rari:SetPosition(shift + boxW / 6 + row.skin:GetRegionSize() + row.rari:GetRegionSize() * 0.5, 0)
      else
        local shift = -175
        if (lang == "PT") then
          shift = -190
        elseif (lang == "KO" or lang == "VI") then
          shift = -160
        elseif (lang ~= "EN" and lang ~= "EU") then
          shift = -165
        end
        row.skin:SetPosition(shift + boxW / 6 + row.skin:GetRegionSize() * 0.5, 0)
        row.rari:SetPosition(shift + boxW / 6 + row.skin:GetRegionSize() + row.rari:GetRegionSize() * 0.5, 0)
      end
    end
  end

  self.box = self.root:AddChild(Image("images/ui.xml", "black.tex"))
  self.box:SetTint(1, 1, 1, 0.75)
  self.box:SetSize(boxW, boxH)

  self.title = self.box:AddChild(Text(font, locScale(26, lang), modstr.fullhistory.title[lang]))
  self.title:SetPosition(0, boxH / 2 - 20)

  self.total = self.box:AddChild(Text(font, locScale(16, lang), modstr.fullhistory.total.a[lang] .. "0 - " .. modstr.fullhistory.total.b[lang] .. "0 - " .. modstr.fullhistory.total.f[lang] .. "0"))
  self.total:SetPosition(0, boxH / 2 - 40)

  self.breakbox = self.box:AddChild(Image("images/ui.xml", "black.tex"))
  self.breakbox:SetTint(1, 1, 1, 0.75)
  self.breakbox:SetSize(boxW / 3.5, boxH + 40 - 1)
  self.breakbox:SetPosition(boxW / 2 + boxW / 3.5 / 2 - 1, -(40 - 1) / 2)
  self.breakbox:Hide()

  self.hover = self.total:AddChild(ImageButton("images/ui.xml", "blank.tex", "blank.tex", "blank.tex", nil, nil, {1, 1}, {0, 0}))
  self.hover.image:ScaleToSize(self.total:GetRegionSize())
  self.hover.OnGainFocus = function()
    self.breakbox:Show()
  end
  self.hover.OnLoseFocus = function()
    self.breakbox:Hide()
  end

  self.breaktitle = self.breakbox:AddChild(Text(font, locScale(20, lang), modstr.fullhistory.total.c[lang]))
  self.breaktitle:SetPosition(0, boxH / 2 - 25 + (40 - 1) / 2)

  self.breakhr = self.breakbox:AddChild(Image("images/ui.xml", "white.tex"))
  self.breakhr:SetTint(1, 1, 1, 0.5)
  self.breakhr:SetSize(boxW / 4, 1)
  self.breakhr:SetPosition(0, boxH / 2 - 40 + (40 - 1) / 2)

  self.breakcat = {}
  for i = 1, #rarityList do
    self.breakcat[i] = self.breakbox:AddChild(Text(font, locScale(15, lang), ""))
    self.breakcat[i]:SetPosition(0, boxH / 2 - 55 - (i - 1) * 20 + (40 - 1) / 2)
  end

  self.breakhr2 = self.breakbox:AddChild(Image("images/ui.xml", "white.tex"))
  self.breakhr2:SetTint(1, 1, 1, 0.5)
  self.breakhr2:SetSize(boxW / 4, 1)
  self.breakhr2:SetPosition(0, boxH / 2 - 55 - (#rarityList - 1) * 20 - 15 + (40 - 1) / 2)

  self.breaktotal = self.breakbox:AddChild(Text(font, locScale(15, lang), ""))
  self.breaktotal:SetPosition(0, boxH / 2 - 55 - (#rarityList - 1) * 20 - 15 * 2 + (40 - 1) / 2)

  self.preview = self.box:AddChild(DropsPreviewWidget(options))
  self.preview:SetPosition(boxW / 2 + boxW / 3.5 / 2 - 1, 0)
  self.preview:Hide()

  if ((TheFrontEnd:GetIsOfflineMode() or not TheNet:IsOnlineMode()) and (not TheInventory:HasSupportForOfflineSkins() or not TheInventory:HasDownloadedInventory())) then
    self.error = self.box:AddChild(Text(font, locScale(16, lang), modstr.fullhistory.error[lang]))
    self.error:SetPosition(0, boxH / 2 - 70)
  end

  -- Start with empty list; populated lazily when opened via Show() / RefreshData()
  self.list = self.box:AddChild(Templates.ScrollingGrid(
    {},
    {
      apply_fn = HistoryUpdate,
      item_ctor_fn = HistoryConstruct,
      widget_width = boxW,
      widget_height = 22,
      num_visible_rows = 15,
      num_columns = 1,
      scrollbar_offset = -25,
      scrollbar_height_offset = -50,
      scroll_per_click = 1
    }
  ))
  self.list:SetPosition(0, -20)

  if ThePlayer ~= nil then
    self.inst:ListenForEvent("giftreceiverupdate", function()
      if (options.autoopen ~= false) then
        if not self.shown then
          self._dirty = true
          return
        end
        if self.refreshtask ~= nil then
          self.refreshtask:Cancel()
        end
        self.refreshtask = self.inst:DoTaskInTime(3, function()
          self.refreshtask = nil
          if self.inst:IsValid() and self.shown then
            self:RefreshData()
          else
            self._dirty = true
          end
        end)
      end
    end, ThePlayer)
  end
end)

function DropsFullHistoryWidget:ShowPreview(prefab)
  if prefab ~= nil and prefab ~= "" then
    if self._lastprefab ~= prefab then
      self.preview:SetSkin(prefab)
      self._lastprefab = prefab
    end
    self.preview:Show()
  end
end

function DropsFullHistoryWidget:HidePreview()
  self.preview:Hide()
end

function DropsFullHistoryWidget:RefreshBreakdown(total)
  local modstr = self._modstr
  local lang = self._lang
  local breakdown = self._breakdown

  if (breakdown ~= nil) then
    self.breaktitle:SetString(modstr.fullhistory.total.c[lang])
    self.breaktotal:SetString(modstr.fullhistory.total.d[lang] .. ": " .. total .. modstr.fullhistory.total.e[lang] .. " (" .. replaceNaN(roundNum(total / total * 100, 0)) .. "%)")

    for i = 1, #rarityList do
      local catStr = STRINGS.UI.RARITY[rarityList[i]]:gsub(" %b()", ""):gsub("%（.-%）", "") .. ": " .. breakdown[rarityList[i]] .. modstr.fullhistory.total.e[lang] .. " (" .. replaceNaN(roundNum(breakdown[rarityList[i]] / total * 100, 2)) .. "%)"
      if (catStr:len() >= 47) then
        self.breakcat[i]:SetAutoSizingString(catStr, boxW / 3.5 - 4, false)
      else
        self.breakcat[i]:SetString(catStr)
      end
      self.breakcat[i]:SetColour(SKIN_RARITY_COLORS[rarityList[i]])
    end
  end

  if (self.error and TheInventory:HasDownloadedInventory() and total > 0) then
    self.error:Kill()
    self.error = nil
  end
end

function DropsFullHistoryWidget:RefreshData()
  local data = getData(self._modstr, self._lang, self._format, self._breakdown, self._invalid)
  self._dirty = false

  if (self.list) then
    self.list:SetItemsData(data)
  end

  self.total:SetString(self._modstr.fullhistory.total.a[self._lang] .. #data .. " - " .. self._modstr.fullhistory.total.b[self._lang] .. TheInventory:GetCurrencyAmount() .. " - " .. self._modstr.fullhistory.total.f[self._lang] .. TheInventory:GetKleiPointsAmount())
  self.hover.image:ScaleToSize(self.total:GetRegionSize())
  self:RefreshBreakdown(#data)
end

function DropsFullHistoryWidget:OnShow()
  if self._dirty then
    self:RefreshData()
  end
end

function DropsFullHistoryWidget:OnHide()
  if self.refreshtask ~= nil then
    self.refreshtask:Cancel()
    self.refreshtask = nil
  end
  self.preview:Hide()
  self.breakbox:Hide()
end

function DropsFullHistoryWidget:Kill()
  if self.refreshtask ~= nil then
    self.refreshtask:Cancel()
    self.refreshtask = nil
  end
  Widget.Kill(self)
end

function DropsFullHistoryWidget:_GenerateExport(jsonEncode, path)
  local name = path or "skindata_" .. os.date("%Y%m%d%H%M%S") .. ".json"
  local ts = self._format == "12" and string.gsub(os.date("%a, %b %d, %Y %I:%M:%S %p"), " 0(%d)", " %1") or os.date("%a, %b %d, %Y %H:%M:%S")
  local ref = {pref = "prefab", rari = "rarity", skin = "name", time = "time"}
  local data = getData(self._modstr, self._lang, self._format, self._breakdown, self._invalid)
  local output = {}
  local saveFolder = BRANCH == "release" and "DoNotStarveTogether" or "DoNotStarveTogetherBetaBranch"
  local savePath = path and name or "Klei//" .. saveFolder .. "/" .. TheSim:GetSteamIDNumber() .. "/client_save/" .. name

  output["generated"] = {["time"] = ts, ["unix"] = os.time(), ["mod"] = self._mod, ["version"] = self._version, ["language"] = self._lang, ["path"] = savePath}
  output["data"] = {["id"] = TheNet:GetUserID(), ["spools"] = TheInventory:GetCurrencyAmount(), ["kleipoints"] = TheInventory:GetKleiPointsAmount(), ["count"] = {}, ["skins"] = {}}

  for i = 1, #rarityList do
    output["data"]["count"][rarityList[i]] = self._breakdown[rarityList[i]]
  end

  output["data"]["count"]["Total"] = #data

  for i, row in pairs(data) do
    output["data"]["skins"][tostring(i)] = {}
    for k, v in pairs(row) do
      output["data"]["skins"][tostring(i)][ref[k]] = v
    end
  end

  if jsonEncode then
    output = json.encode_compliant(output)
  end

  return name, output
end

function DropsFullHistoryWidget:ExportData()
  local name = "unsafedata/skindata_" .. os.date("%Y%m%d%H%M%S") .. ".json"
  local data = nil
  local file, err = io.open(name, "w")
  local result = false

  if file then
    name, data = self:_GenerateExport(true, name)
    file:write(data)
    file:close()
    result = true
  else
    name, data = self:_GenerateExport(true)
    xpcall(function()
      SavePersistentString(name, data, false)
      result = true
    end, function(x)
      err = x
    end)
    return name, result, err
  end

  return string.gsub(name, "unsafedata/(.+%.json)", "%1"), result, err
end

return DropsFullHistoryWidget
