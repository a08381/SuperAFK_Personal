--Drops Reset Countdown Steam Workshop Page: https://steamcommunity.com/sharedfiles/filedetails/?id=1688661034
--Website Version: https://dst-skins-checklist.firebaseapp.com/drops
--Created by Instant Noodles: https://steamcommunity.com/id/instant-noodles
--This mod may not be copied, altered, or reproduced in any way without the explicit and prior permission of the author

local DropsFunc = require("super_afk_drops_func")
local DropsWeeklyHistoryWidget = require("widgets/super_afk_dropsweeklyhistorywidget")
local Image = require("widgets/image")
local ImageButton = require("widgets/imagebutton")
local Text = require("widgets/text")
local TextButton = require("widgets/textbutton")
local Widget = require("widgets/widget")

local ldateFormat = DropsFunc.ldateFormat
local locScale = DropsFunc.locScale

local boxW, boxH = 370, 30
local save_prefix = "dropsdata"
local font = NUMBERFONT
local offset = {EN = 0, EU = 0, RU = -40, ZH = 30, ZT = 30, PT = 0, KO = 0, VI = -40}
local toffset = {EN = 0, EU = 0, RU = 2, ZH = -2, ZT = -2, PT = 0, KO = 0, VI = 0}
local moffset = {EN = 0, EU = 0, RU = 0, ZH = -2, ZT = -2, PT = 0, KO = 0, VI = 0}
local textsize = {EN = 16, EU = 16, RU = 16, ZH = 16, ZT = 16, PT = 16, KO = 16, VI = 15}
local errortextsize = {EN = 15, EU = 15, RU = 15, ZH = 15, ZT = 15, PT = 15, KO = 15, VI = 14}

local function checkError(errorMsg)
  if string.match(errorMsg, "Unterminated JSON encoded object") then
    return "Old file corrupted"
  elseif string.match(errorMsg, "scan constant") or string.match(errorMsg, "unterminated string") or string.match(errorMsg, "ended unexpectedly") then
    return "Old file had invalid syntax"
  end
  return "Unknown"
end

local DropsCounterWidget = Class(Widget, function(self, options, unix)
  Widget._ctor(self, "DropsCounterWidget")
  self.root = self:AddChild(Widget("root"))
  self.root:SetPosition(0, -139)

  self._data = {}
  self._week = unix
  self._kuid = TheNet:GetUserID()
  self._autoopen = options.autoopen
  self._lasttryopen = 0
  self._lang = options.language
  self._modstr = options.strings
  self._format = options.clock
  self._ftue = false

  local lang = self._lang
  local modstr = self._modstr

  self.box = self.root:AddChild(Image("images/ui.xml", "black.tex"))
  self.box:SetTint(1, 1, 1, 0.75)
  self.box:SetSize(boxW, boxH)
  self.box:SetPosition(-boxW * 2 / 3, -boxH / 2)
  self.text = self.box:AddChild(Text(font, locScale(textsize[lang], lang), modstr.counter.text[lang]))
  self.caveat = self.box:AddChild(TextButton())
  self.caveat:SetText(modstr.counter.caveat[lang])
  self.caveat:SetFont(font)
  self.caveat:SetTextSize(locScale(14, lang))
  self.caveat.image:ScaleToSize(self.caveat.text:GetRegionSize())
  self.count = self.box:AddChild(Text(font, locScale(18, lang), "0"))
  self.text:SetPosition(-boxW / 3 + self.text:GetRegionSize() * 0.5 + offset[lang], 6)
  self.caveat:SetPosition(-boxW / 3 + self.text:GetRegionSize() * 0.5 - offset[lang] / 4 + offset[lang], -6)
  self.count:SetPosition(boxW / 4 - offset[lang], 0)

  if (TheFrontEnd:GetIsOfflineMode() or not TheNet:IsOnlineMode()) then
    self.text:Hide()
    self.caveat:Hide()
    self.count:Hide()
    self.error = self.box:AddChild(Text(font, locScale(errortextsize[lang], lang), modstr.counter.error[lang]))
  end

  self.noticebox = self.root:AddChild(Image("images/ui.xml", "black.tex"))
  self.noticebox:SetVAnchor(ANCHOR_MIDDLE)
  self.noticebox:SetHAnchor(ANCHOR_MIDDLE)
  self.noticebox:SetScaleMode(SCALEMODE_PROPORTIONAL)
  self.noticebox:SetTint(1, 1, 1, 0.75)
  self.noticebox:SetSize(boxW * 0.9, 160)
  self.notice = self.noticebox:AddChild(Text(font, locScale(16, lang), modstr.counter.notice[lang]))
  self.notice:SetPosition(0, -10)
  self.notice:SetRegionSize(boxW * 0.75, 120)
  self.notice:EnableWordWrap(true)
  self.noticetitle = self.noticebox:AddChild(Text(font, locScale(22, lang), modstr.counter.noticetitle[lang]))
  self.noticetitle:SetPosition(0, 60)
  self.noticebox:Hide()

  self.noticeclose = self.noticebox:AddChild(ImageButton("images/global_redux.xml", "button_carny_square_normal.tex", "button_carny_square_hover.tex", "button_carny_square_disabled.tex", "button_carny_square_down.tex", nil, {0.2, 0.2}, {0, 0}))
  self.noticeclose:SetPosition(boxW * 0.9 * 0.5 - 20, 160 * 0.5 - 20)
  self.noticex = self.noticeclose:AddChild(Image("images/global_redux.xml", "close.tex"))
  self.noticex:ScaleToSize(15, 15)

  self.lerrorbox = self.root:AddChild(Image("images/ui.xml", "black.tex"))
  self.lerrorbox:SetVAnchor(ANCHOR_MIDDLE)
  self.lerrorbox:SetHAnchor(ANCHOR_MIDDLE)
  self.lerrorbox:SetScaleMode(SCALEMODE_PROPORTIONAL)
  self.lerrorbox:SetTint(1, 1, 1, 0.75)
  self.lerrorbox:SetSize(boxW, 160)
  self.lerror = self.lerrorbox:AddChild(Text(font, locScale(16 - moffset[lang], lang), modstr.counter.loaderror[lang]))
  self.lerror:SetPosition(0, -10)
  self.lerror:SetRegionSize(boxW * 0.9, 120)
  self.lerror:EnableWordWrap(true)
  self.lerrortitle = self.lerrorbox:AddChild(Text(font, locScale(22 - toffset[lang], lang), modstr.counter.loaderrortitle[lang]))
  self.lerrortitle:SetPosition(0, 60)
  self.lerrorbox:Hide()

  self.lerrorclose = self.lerrorbox:AddChild(ImageButton("images/global_redux.xml", "button_carny_square_normal.tex", "button_carny_square_hover.tex", "button_carny_square_disabled.tex", "button_carny_square_down.tex", nil, {0.2, 0.2}, {0, 0}))
  self.lerrorclose:SetPosition(boxW * 0.5 - 20, 160 * 0.5 - 20)
  self.lerrorx = self.lerrorclose:AddChild(Image("images/global_redux.xml", "close.tex"))
  self.lerrorx:ScaleToSize(15, 15)

  self.caveat:SetOnClick(function()
    self.noticebox:Show()
    self.lerrorbox:Hide()
    self.list:Hide()
  end)
  self.noticeclose:SetOnClick(function()
    self.noticebox:Hide()
    if self._ftue then
      self._ftue = false
    end
  end)
  self.lerrorclose:SetOnClick(function()
    self.lerrorbox:Hide()
  end)

  local l_one, l_oneerr = self:Load()

  if not l_one then
    print("[Drops Reset Countdown] Existing save not detected/loaded - " .. l_oneerr)
    self._data = {[tostring(self._week)] = {count = 0, items = {empty = "nil"}}}
    local s_one, s_oneerr = self:Save()

    if (not s_one) then
      print("[Drops Reset Countdown] Could not create a new save file - " .. s_oneerr)
    else
      print("[Drops Reset Countdown] New save file generated")

      if (l_oneerr == "Old file corrupted" or l_oneerr == "Old file had invalid syntax" or l_oneerr == "Unknown") then
        self.lerrorbox:Show()
      else
        self.noticebox:Show()
        self._ftue = true
      end
    end
  else
    print("[Drops Reset Countdown] Save file loaded successfully")
  end

  self:CheckWeek()
  self:Save()

  self.count:SetString(tostring(self._data[tostring(self._week)]["count"]) .. modstr.counter.count[lang])

  self.list = self.root:AddChild(DropsWeeklyHistoryWidget(options, self._week, self._data))
  self.list:SetVAnchor(ANCHOR_MIDDLE)
  self.list:SetHAnchor(ANCHOR_MIDDLE)
  self.list:SetScaleMode(SCALEMODE_PROPORTIONAL)
  self.list:Hide()
end)

function DropsCounterWidget:CheckWeek()
  local wkey = tostring(self._week)
  if not self._data[wkey] or not self._data[wkey]["count"] then
    self._data[wkey] = {count = 0, items = {empty = "nil"}}
  end
end

function DropsCounterWidget:RemoveEmpty()
  local wkey = tostring(self._week)
  if self._data[wkey]["items"]["empty"] then
    self._data[wkey]["items"]["empty"] = nil
  end
end

function DropsCounterWidget:Drop()
  self:CheckWeek()
  local wkey = tostring(self._week)
  local skin = TheInventory:GetUnopenedItems()
  local now = os.time()

  if (#skin > 0 and not self._data[wkey]["items"][tostring(skin[1].item_id)]) then
    local had_empty = self._data[wkey]["items"]["empty"] ~= nil
    self._data[wkey]["items"][tostring(skin[1].item_id)] = skin[1].item_type
    self._data[wkey]["count"] = self._data[wkey]["count"] + 1
    self:RemoveEmpty()

    local s_drop, s_err = self:Save()

    if (not s_drop) then
      if had_empty then
        self._data[wkey]["items"]["empty"] = "nil"
      end
      print("[Drops Reset Countdown] Weekly Skin Drop Detected - Could not update save file: " .. s_err)
    else
      self.count:SetString(tostring(self._data[wkey]["count"]) .. self._modstr.counter.count[self._lang])
      self.list:SetLastItem(skin[1].item_id)
      self.list:RefreshData(self._week, self._data)
      print("[Drops Reset Countdown] Weekly Skin Drop Detected - Save file updated to " .. tostring(self._data[wkey]["count"]) .. " drop(s)")
    end
  end

  if (#skin > 0 and self._autoopen == "text" and self._lasttryopen ~= now) then
    self._lasttryopen = now

    if self.opentask ~= nil then
      self.opentask:Cancel()
    end
    local item_id = skin[1].item_id
    local item_type = skin[1].item_type
    self.opentask = self.inst:DoTaskInTime(1, function()
      self.opentask = nil
      TheInventory:SetItemOpened(item_id)

      if pcall(function() return type(ChatHistory) end) then
        ChatHistory:OnSkinAnnouncement(ThePlayer.name, ThePlayer.playercolour, item_type)
      elseif ThePlayer ~= nil and ThePlayer.HUD ~= nil and ThePlayer.HUD.eventannouncer ~= nil then
        ThePlayer.HUD.eventannouncer:ShowSkinAnnouncement(ThePlayer.name, ThePlayer.playercolour, item_type)
      end

      print("[Drops Reset Countdown] Auto-Opening Gift Box - Received " .. item_type .. " (" .. tostring(STRINGS.SKIN_NAMES[item_type]) .. ")")
    end)

    if self.refreshtask ~= nil then
      self.refreshtask:Cancel()
    end
    self.refreshtask = self.inst:DoTaskInTime(2, function()
      self.refreshtask = nil
      if self.inst:IsValid() then
        self.list:RefreshData(self._week, self._data)
        self.list:SetLastItem(0)
      end
    end)
  end
end

function DropsCounterWidget:CloseWeekly()
  self.list:Hide()
end

function DropsCounterWidget:OpenWeekly()
  self.noticebox:Hide()
  self.list:RefreshData(self._week, self._data)
  self.list:Show()
  if self._ftue then
    self._ftue = false
  end
end

function DropsCounterWidget:GetWeeklyBtnOffset()
  return self.root:GetPosition() + self.box:GetPosition() + self.count:GetPosition()
end

function DropsCounterWidget:GetWeeklyCloseOffset()
  return self.list:GetPosition() + Vector3(self.list:GetBoxW() / 2 - 25, self.list:GetBoxH() / 2 - 25, 0)
end

function DropsCounterWidget:Close()
  self.box:Hide()
  if not self._ftue then
    self.noticebox:Hide()
  end
end

function DropsCounterWidget:Open()
  self.box:Show()
end

function DropsCounterWidget:GetFTUE()
  return self._ftue
end

function DropsCounterWidget:DisableFTUE()
  self._ftue = false
end

function DropsCounterWidget:RefreshWeekly()
  self.list:RefreshData(self._week, self._data)
end

function DropsCounterWidget:_MergeSave(save1, save2)
  local save3 = {}

  for k, v in pairs(save1) do
    save3[k] = v
  end

  for k, v in pairs(save2) do
    if save3[k] ~= nil then
      for k2, v2 in pairs(v["items"]) do
        if k2 ~= "empty" then
          if save3[k]["items"][k2] == nil then
            save3[k]["items"][k2] = v2
            if save3[k]["count"] == 0 then
              save3[k]["items"]["empty"] = nil
            end
            save3[k]["count"] = save3[k]["count"] + 1
          end
        end
      end
    else
      save3[k] = v
    end
  end

  xpcall(function()
    local saveTime = os.time()
    local saveStr = ldateFormat(saveTime, self._modstr.units, self._lang, self._format, "full") .. " (" .. saveTime .. ")"
    SavePersistentString(save_prefix .. "_" .. self._kuid .. "-merge_" .. BRANCH, saveStr, true)
  end, function(x)
    print("[Drops Reset Countdown] Could not save successful merge flag for \"" .. BRANCH .. "\" branch due to error: " .. x)
  end)

  return save3
end

function DropsCounterWidget:Load()
  local ioOld, err_msg = io.open(save_prefix .. "_" .. self._kuid .. ".json", "r")
  local ioNew, err_msg2 = io.open("unsafedata/" .. save_prefix .. "_" .. self._kuid .. ".json", "r")
  local read, readNew, dataNew = nil, nil, nil
  local result, resultNew = false, false
  local err, err2 = "", ""

  TheSim:GetPersistentString(save_prefix .. "_" .. self._kuid, function(loaded, str)
    if loaded then
      read = str
    elseif ioOld then
      read = ioOld:read("*all")
      ioOld:close()
      ioOld = nil
      print("[Drops Reset Countdown] Failed to GetPersistentString - Fellback to io:read successfully")
    else
      err_msg = save_prefix .. "_" .. self._kuid .. ": No such file or directory"
    end
  end)
  if ioOld then
    ioOld:close()
  end

  if ioNew then
    readNew = ioNew:read("*all")
    ioNew:close()
  end

  if read then
    local status = xpcall(function()
      self._data = json.decode(read)
      result = true
    end, function(x)
      err_msg = checkError(x)
      print("[Drops Reset Countdown] Corrupted Save File Detected - Backing Up & Deleting")
      err = x
    end)

    if not status then
      self:Backup(read, err)
    end
  end

  if readNew then
    local status2 = xpcall(function()
      dataNew = json.decode(readNew)
      resultNew = true
    end, function(x)
      err_msg2 = checkError(x)
      print("[Drops Reset Countdown] Corrupted Save File Detected - Backing Up & Deleting")
      err2 = x
    end)

    if not status2 then
      self:Backup(readNew, err2)
    end
  end

  if read and readNew then
    TheSim:GetPersistentString(save_prefix .. "_" .. self._kuid .. "-merge_" .. BRANCH, function(loaded, str)
      if loaded then
        print("[Drops Reset Countdown] Skipped merging PersistentString & io:write Save Files as already merged for \"" .. BRANCH .. "\" branch on " .. str)
        self._data = dataNew
        result = resultNew
        err_msg = err_msg2
      else
        local curTime = os.time()
        local nextTime = curTime + 1
        print("[Drops Reset Countdown] Creating backups of Pre-merge Save Files from \"" .. BRANCH .. "\" branch using filenames: ")
        print("                                   <PersistentString> " .. save_prefix .. "_" .. self._kuid .. "-" .. curTime .. ".backup.json & <io:write> " .. save_prefix .. "_" .. self._kuid .. "-" .. nextTime .. ".backup.json")
        self:Backup(json.encode(self._data), "Pre-Merge PersistentString Save File from \"" .. BRANCH .. "\" branch at " .. ldateFormat(curTime, self._modstr.units, self._lang, self._format, "full") .. " (" .. curTime .. ")", "BACKUP", curTime)
        self:Backup(json.encode(dataNew), "Pre-Merge io:write Save File from \"" .. BRANCH .. "\" branch at " .. ldateFormat(nextTime, self._modstr.units, self._lang, self._format, "full") .. " (" .. nextTime .. ")", "BACKUP", nextTime)
        self._data = self:_MergeSave(self._data, dataNew)
        result = true
        print("[Drops Reset Countdown] Successfully merged Save Files from \"" .. BRANCH .. "\" branch")
      end
    end)
  elseif not read and readNew then
    self._data = dataNew
    result = resultNew
    err_msg = err_msg2
  end

  return result, err_msg
end

function DropsCounterWidget:Backup(copy, err, header, ts_override)
  local ts = ts_override or os.time()
  local file, err_msg = io.open("unsafedata/" .. save_prefix .. "_" .. self._kuid .. "-" .. ts .. ".backup.json", "w")
  local category = header or "ERROR"
  local result = false

  if file then
    if err then
      file:write("<<" .. category .. ":" .. err .. ">>\n\n")
    end
    file:write(copy)
    file:close()
    result = true
  end

  xpcall(function()
    SavePersistentString(save_prefix .. "_" .. self._kuid .. "-" .. ts .. ".backup", json.encode({["_" .. category] = err, ["_JSON"] = json.decode(copy)}), false)
    result = true
  end, function(x)
    err_msg = x
  end)

  return result, err_msg
end

function DropsCounterWidget:Save()
  local encoded = json.encode(self._data)
  local file, err_msg = io.open("unsafedata/" .. save_prefix .. "_" .. self._kuid .. ".json", "w")
  local result = false

  if file then
    file:write(encoded)
    file:close()
    result = true
  end

  local status = xpcall(function()
    SavePersistentString(save_prefix .. "_" .. self._kuid, encoded, false)
    result = true
  end, function(x)
    err_msg = x
  end)

  if not result or (not file and not status) then
    print("[Drops Reset Countdown] Failed to both io:write and SavePersistentString")
  end

  return result, err_msg
end

function DropsCounterWidget:SetWeek(unix)
  if (self._week ~= unix) then
    self._week = unix
    self:CheckWeek()
    self:Save()
    self.count:SetString(tostring(self._data[tostring(self._week)]["count"]) .. self._modstr.counter.count[self._lang])
    self.list:RefreshData(self._week, self._data)
    print("[Drops Reset Countdown] Resetting Weekly Drops Count")
  end
end

function DropsCounterWidget:Kill()
  if self.opentask ~= nil then
    self.opentask:Cancel()
    self.opentask = nil
  end
  if self.refreshtask ~= nil then
    self.refreshtask:Cancel()
    self.refreshtask = nil
  end
  Widget.Kill(self)
end

return DropsCounterWidget
