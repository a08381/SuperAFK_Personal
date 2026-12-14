if TheNet == nil or TheNet:IsDedicated() then
	return
end

-- ============================================================================
-- Strings & test popup global
-- ============================================================================
do
	local s = GLOBAL.STRINGS
	s.SKINS_COUNT = "Skins recieved:"

	if mods ~= nil and (mods.RussianLanguagePack or mods.UniversalTranslator) then
		s.SKINS_COUNT = "Получено скинов:"
	end
end

GLOBAL.PopupTest = function()
	local GiftItemPopUp = require("screens/giftitempopup")
	local TEST_ITEM_NAME = "backpack_buckle_grey_pewter"
	if TheFrontEnd ~= nil and ThePlayer ~= nil then
		TheFrontEnd:PushScreen(GiftItemPopUp(ThePlayer, {TEST_ITEM_NAME}, {0}))
	end
end

-- ============================================================================
-- Keep player online via dummy RPC (30s)
-- ============================================================================
AddPrefabPostInit("world", function(inst)
	if inst ~= nil then
		inst:DoPeriodicTask(30, function()
			SendModRPCToServer(MOD_RPC["NOP"]["NOP"])
		end)
	end
end)

-- ============================================================================
-- Skin counter notification & GiftItemPopUp auto-close
-- ============================================================================
do
	local function add_gift_count(inst)
		if not inst:IsValid() then
			return
		end
		inst._sa_skin_count_task = nil
		local skin_counter = inst.HUD ~= nil and inst.HUD.controls ~= nil and inst.HUD.controls.skin_counter or nil
		if skin_counter ~= nil then
			skin_counter:CountChanged()
		end
	end

	local function on_skin_count(inst)
		if inst ~= ThePlayer or inst.HUD == nil then
			return
		end
		if inst._sa_skin_count_task ~= nil then
			inst._sa_skin_count_task:Cancel()
		end
		inst._sa_skin_count_task = inst:DoTaskInTime(1.2, add_gift_count)
	end

	AddPlayerPostInit(function(inst)
		inst:ListenForEvent("idle_mods.skins_count_changed", on_skin_count)
	end)

	AddClassPostConstruct("screens/giftitempopup", function(self)
		local orig_onclose = self.OnClose
		self.OnClose = function(popup, ...)
			if popup._sa_closed then
				return
			end
			popup._sa_closed = true
			if popup._sa_autoclose_task ~= nil then
				popup._sa_autoclose_task:Cancel()
				popup._sa_autoclose_task = nil
			end
			if orig_onclose ~= nil then
				return orig_onclose(popup, ...)
			end
		end

		local orig_ondestroy = self.OnDestroy
		self.OnDestroy = function(popup, ...)
			if popup._sa_autoclose_task ~= nil then
				popup._sa_autoclose_task:Cancel()
				popup._sa_autoclose_task = nil
			end
			if orig_ondestroy ~= nil then
				return orig_ondestroy(popup, ...)
			end
		end

		self._sa_autoclose_task = self.inst:DoTaskInTime(177 * FRAMES, function()
			self._sa_autoclose_task = nil
			if not self._sa_closed and self.inst:IsValid() then
				self:OnClose()
				if self.owner ~= nil and self.owner:IsValid() then
					self.owner:PushEvent("idle_mods.skins_count_changed")
				end
			end
		end)
	end)
end

-- ============================================================================
-- GiftItemToast: event-driven auto-open & player_classified sync
-- ============================================================================
AddClassPostConstruct("widgets/giftitemtoast", function(self)
	local function CancelAutoOpen()
		if self._sa_open_task ~= nil then
			self._sa_open_task:Cancel()
			self._sa_open_task = nil
		end
	end

	local function TryAutoOpen()
		self._sa_open_task = nil
		if not self.inst:IsValid() or self.owner == nil or not self.owner:IsValid() then
			return
		end
		if self.numitems == nil or self.numitems <= 0 then
			return
		end

		if self.tab_gift ~= nil and self.tab_gift.enabled and not self.owner:HasTag("busy") then
			self:DoOpenGift()
		end

		-- Retry only while unopened gifts remain (handles busy state, slide-in, or queued gifts)
		if self.numitems > 0 and self._sa_open_task == nil then
			self._sa_open_task = self.inst:DoTaskInTime(1.1, TryAutoOpen)
		end
	end

	local function ScheduleAutoOpen(delay)
		if not self.inst:IsValid() or self.numitems == nil or self.numitems <= 0 then
			CancelAutoOpen()
			return
		end
		CancelAutoOpen()
		self._sa_open_task = self.inst:DoTaskInTime(delay or 0.5, TryAutoOpen)
	end

	local function SyncFromClassified()
		if not self.inst:IsValid() or self.owner == nil or not self.owner:IsValid() then
			return
		end
		local classified = self.owner.player_classified
		if classified == nil then
			return
		end
		local num = (classified.hasgift ~= nil and classified.hasgift:value()) and 1 or 0
		local active = (classified.hasgiftmachine ~= nil and classified.hasgiftmachine:value()) and true or false
		local current_active = self.tab_gift ~= nil and self.tab_gift.enabled == true or false

		if num ~= self.numitems or active ~= current_active then
			self:OnToast(num)
			if active then
				self:EnableClick()
			else
				self:DisableClick()
			end
		end
		if self.numitems > 0 then
			ScheduleAutoOpen(0.5)
		end
	end

	local orig_ontoast = self.OnToast
	self.OnToast = function(toast, num, ...)
		if orig_ontoast ~= nil then
			orig_ontoast(toast, num, ...)
		end
		if num ~= nil and num > 0 then
			ScheduleAutoOpen(0.5)
		else
			CancelAutoOpen()
		end
	end

	local orig_enableclick = self.EnableClick
	self.EnableClick = function(toast, ...)
		if orig_enableclick ~= nil then
			orig_enableclick(toast, ...)
		end
		if toast.numitems ~= nil and toast.numitems > 0 then
			ScheduleAutoOpen(0.4)
		end
	end

	local orig_onclickenabled = self.OnClickEnabled
	self.OnClickEnabled = function(toast, ...)
		if orig_onclickenabled ~= nil then
			orig_onclickenabled(toast, ...)
		end
		if toast.numitems ~= nil and toast.numitems > 0 then
			ScheduleAutoOpen(0.3)
		end
	end

	local orig_kill = self.Kill
	self.Kill = function(toast, ...)
		CancelAutoOpen()
		if orig_kill ~= nil then
			return orig_kill(toast, ...)
		end
	end

	if self.owner ~= nil then
		self.inst:ListenForEvent("seamlessplayerswap", CancelAutoOpen, self.owner)
	end

	self.inst:DoTaskInTime(0, SyncFromClassified)
end)

-- ============================================================================
-- Controls: Skin counter, Reselect Character button, Drops Reset Countdown
-- ============================================================================
do
	local showcounter = GetModConfigData("showcounter")
	local SkinCouner = showcounter and require("widgets/super_afk_skin_counter") or nil

	local Widget = require("widgets/widget")
	local TEMPLATES = require("widgets/redux/templates")
	local last_cmd_time = -10

	local function do_send_cmd()
		local now = GetTime()
		if now - last_cmd_time > 3 then
			last_cmd_time = now
			TheNet:SendSlashCmdToServer("afkdespawn", true)
		end
	end

	AddClassPostConstruct("widgets/controls", function(self)
		if showcounter and SkinCouner ~= nil and self.bottom_root ~= nil then
			self.skin_counter = self.bottom_root:AddChild(SkinCouner(self.owner))
			self.skin_counter:SetPosition(400, 175, 0)
			self.skin_counter:SetScale(0.4)
		end

		local root_container = self:AddChild(Widget("left_bottom_root_root"))
		root_container:SetScaleMode(SCALEMODE_PROPORTIONAL)
		root_container:SetHAnchor(ANCHOR_LEFT)
		root_container:SetVAnchor(ANCHOR_BOTTOM)
		root_container:SetMaxPropUpscale(MAX_HUD_SCALE)

		local root = root_container:AddChild(Widget("left_bottom_root"))
		root:SetScale(TheFrontEnd:GetHUDScale())

		local hud_inst = (self.owner ~= nil and self.owner.HUD ~= nil and self.owner.HUD.inst)
			or (ThePlayer ~= nil and ThePlayer.HUD ~= nil and ThePlayer.HUD.inst)
			or nil
		if hud_inst ~= nil then
			root.inst:ListenForEvent(
				"refreshhudsize",
				function(_, scale)
					root:SetScale(scale, scale, scale)
				end,
				hud_inst
			)
		end

		local btn = root:AddChild(TEMPLATES.IconButton("images/button_icons.xml", "undo.tex", "Reselect Character", false, false, do_send_cmd))
		btn:SetPosition(120, 80)

		if SuperAFKShard ~= nil then
			local flags = SuperAFKShard.GetClientShardFlags()
			if SuperAFKShard.GetRerollScope() == "afk_only" and not (flags.synced and flags.reroll_allowed) then
				btn:Hide()
			end
			SuperAFKShard.OnClientShardFlags(function(updated)
				if btn.inst ~= nil and btn.inst:IsValid() then
					if updated.reroll_allowed then
						btn:Show()
					else
						btn:Hide()
					end
				end
			end)
		end

		self.left_bottom_root = root
		self.super_afk_reroll_btn = btn
	end)
end

if not KnownModIndex:IsModEnabled("workshop-1688661034") and GetModConfigData("dsc") then
	local Controls = require("widgets/controls")
	local DropsModalWidget = require("widgets/super_afk_dropsmodalwidget")
	local ModStrings = require("super_afk_drops_strings")

	local boxW = 370
	local mgscale = 1
	local MSN = Controls.MakeScalingNodes
	local options = {
		autoopen = false,
		clock = "24",
		collapse = false,
		datetime = true,
		directory = MODROOT,
		language = GetModConfigData("language"),
		list = true,
		modname = modinfo.name,
		strings = ModStrings,
		modversion = modinfo.version,
		resettime = true,
		size = 12
	}

	Controls.MakeScalingNodes = function(self)
		MSN(self)

		self.modal = self.topleft_root:AddChild(DropsModalWidget(options))
		if mgscale > 1 then
			self.modal:SetPosition((boxW + boxW / 6) * mgscale + 176, 0)
			self.modal:SetScale(mgscale, mgscale, mgscale)
		else
			self.modal:SetPosition(boxW + 238, 0)
		end
	end
end
