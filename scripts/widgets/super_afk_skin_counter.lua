local Widget = require "widgets/widget"
local UIAnim = require "widgets/uianim"
local Text = require "widgets/text"

local SkinCouner = Class(Widget, function(self, owner)
    self.owner = owner
    self.skins_opened = 0
    self._sa_symbol_task = nil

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

function SkinCouner:CountChanged()
    self.skins_opened = self.skins_opened + 1
    if self.skins_opened > 9 then
        self.skins_opened = 0
    end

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
