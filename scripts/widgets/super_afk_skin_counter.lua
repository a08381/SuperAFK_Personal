local Widget = require "widgets/widget"
local UIAnim = require "widgets/uianim"
local Text = require "widgets/text"

local PERSIST_PREFIX = "super_afk_skin_counter"
local SESSION_TTL_SEC = 21600 -- 6 hours continuity across shard migrations / reconnects on same cluster

local function GetCurrentServerKey()
    if TheNet ~= nil and TheNet.GetServerName ~= nil then
        return tostring(TheNet:GetServerName() or "")
    end
    return ""
end

local function GetPersistKey()
    local kuid = (TheNet ~= nil and TheNet.GetUserID ~= nil) and tostring(TheNet:GetUserID() or "") or ""
    if kuid == "" then
        return PERSIST_PREFIX
    end
    return PERSIST_PREFIX .. "_" .. kuid
end

local SkinCouner = Class(Widget, function(self, owner)
    self.owner = owner
    self.skins_opened = 0
    self._sa_symbol_task = nil
    self._sa_persist_key = GetPersistKey()
    self._sa_server_key = GetCurrentServerKey()

    if TheSim ~= nil and TheSim.GetPersistentString ~= nil and json ~= nil and json.decode ~= nil then
        TheSim:GetPersistentString(self._sa_persist_key, function(loaded, str)
            if loaded and type(str) == "string" and #str > 0 then
                local ok, parsed = xpcall(function()
                    return json.decode(str)
                end, function() end)
                if ok and type(parsed) == "table" then
                    local age = os.time() - (tonumber(parsed.ts) or 0)
                    if tostring(parsed.server or "") == self._sa_server_key and age >= 0 and age < SESSION_TTL_SEC then
                        local count = math.floor(tonumber(parsed.count) or 0)
                        if count >= 0 and count <= 9 then
                            self.skins_opened = count
                        end
                    end
                end
            end
        end)
    end

    Widget._ctor(self, "SkinCouner")
    self.anim = self:AddChild(UIAnim())
    self.anim:GetAnimState():SetBank("gift_popup")
    self.anim:GetAnimState():SetBuild("skingift_popup")
    self.anim:GetAnimState():OverrideSymbol("SWAP_ICON", "swap_numbers", tostring(self.skins_opened))
    self.anim:GetAnimState():PlayAnimation("activate")
    self.anim:GetAnimState():PushAnimation("open")
    self.anim:GetAnimState():PushAnimation("skin_loop", true)

    self.text = self.anim:AddChild(Text(UIFONT, 61))
    self.text:SetString(STRINGS.SKINS_COUNT)
    self.text:SetPosition(0, 170, 0)
end)

function SkinCouner:_SaveCount()
    if TheSim == nil or TheSim.SetPersistentString == nil or json == nil or json.encode == nil then
        return
    end
    local payload = {
        count = self.skins_opened,
        server = self._sa_server_key,
        ts = os.time(),
    }
    xpcall(function()
        TheSim:SetPersistentString(self._sa_persist_key, json.encode(payload), false)
    end, function() end)
end

function SkinCouner:CountChanged()
    self.skins_opened = self.skins_opened + 1
    if self.skins_opened > 9 then
        self.skins_opened = 0
    end
    self:_SaveCount()

    if self._sa_symbol_task ~= nil then
        self._sa_symbol_task:Cancel()
        self._sa_symbol_task = nil
    end

    local count_str = tostring(self.skins_opened)
    self.anim:GetAnimState():PlayAnimation("skin_out")
    self._sa_symbol_task = self.inst:DoTaskInTime(1.3, function()
        self._sa_symbol_task = nil
        if self.inst:IsValid() then
            self.anim:GetAnimState():OverrideSymbol("SWAP_ICON", "swap_numbers", count_str)
        end
    end)
    self.anim:GetAnimState():PushAnimation("activate")
    self.anim:GetAnimState():PushAnimation("open")
    self.anim:GetAnimState():PushAnimation("skin_loop", true)
end

function SkinCouner:Kill()
    if self._sa_symbol_task ~= nil then
        self._sa_symbol_task:Cancel()
        self._sa_symbol_task = nil
    end
    Widget.Kill(self)
end

return SkinCouner
