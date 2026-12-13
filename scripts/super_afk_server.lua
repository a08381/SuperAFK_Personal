if TheNet == nil or not TheNet:GetIsServer() then
	return
end

-- Remove default starting items
if TUNING ~= nil and TUNING.GAMEMODE_STARTING_ITEMS ~= nil and TUNING.GAMEMODE_STARTING_ITEMS.DEFAULT ~= nil then
	for _, items in pairs(TUNING.GAMEMODE_STARTING_ITEMS.DEFAULT) do
		for i = #items, 1, -1 do
			table.remove(items, i)
		end
	end
end

-- ============================================================================
-- GiftReceiver: open gifts without science machine while preserving real
-- science machine / alchemy engine / wardrobe state transitions.
-- ============================================================================
do
	local function EnsureHasGiftMachineNetvar(self)
		local inst = self and self.inst or nil
		if inst ~= nil and inst.player_classified ~= nil and self.giftmachine ~= nil then
			if not inst.player_classified.hasgiftmachine:value() then
				inst.player_classified.hasgiftmachine:set(true)
			end
		end
	end

	local function WrapSetGiftMachine(orig_fn)
		local function wrapped(self, machine, ...)
			local target = machine ~= nil and machine or self.inst
			if orig_fn ~= nil then
				orig_fn(self, target, ...)
			else
				self.giftmachine = target
			end
			EnsureHasGiftMachineNetvar(self)
		end
		return wrapped
	end

	local patched_set_fns = {}

	local function PatchGiftReceiverClass()
		local GiftReceiver = require("components/giftreceiver")
		if GiftReceiver == nil then
			return
		end

		if not patched_set_fns[GiftReceiver.SetGiftMachine] then
			local wrapped_set = WrapSetGiftMachine(GiftReceiver.SetGiftMachine)
			patched_set_fns[wrapped_set] = true
			GiftReceiver.SetGiftMachine = wrapped_set
		end

		if not GiftReceiver._sa_open_patched then
			GiftReceiver._sa_open_patched = true

			local orig_open = GiftReceiver.OpenNextGift
			function GiftReceiver:OpenNextGift(...)
				if self.giftmachine == nil then
					self:SetGiftMachine(nil)
				end
				if orig_open ~= nil then
					return orig_open(self, ...)
				end
			end

			local orig_refresh = GiftReceiver.RefreshGiftCount
			function GiftReceiver:RefreshGiftCount(...)
				if self.giftmachine == nil then
					self:SetGiftMachine(nil)
				end
				if orig_refresh ~= nil then
					return orig_refresh(self, ...)
				end
			end
		end
	end

	local function HardenGiftReceiverInstance(comp)
		if comp == nil or comp.inst == nil then
			return
		end
		-- If another mod overrode SetGiftMachine directly on this instance, wrap that too
		if not patched_set_fns[comp.SetGiftMachine] then
			local wrapped_set = WrapSetGiftMachine(comp.SetGiftMachine)
			patched_set_fns[wrapped_set] = true
			comp.SetGiftMachine = wrapped_set
		end
		comp:SetGiftMachine(comp.giftmachine)
		EnsureHasGiftMachineNetvar(comp)
	end

	PatchGiftReceiverClass()
	AddSimPostInit(PatchGiftReceiverClass)
	AddComponentPostInit("giftreceiver", HardenGiftReceiverInstance)
	AddPlayerPostInit(function(player)
		player:DoTaskInTime(0, function(inst)
			if inst:IsValid() and inst.components ~= nil and inst.components.giftreceiver ~= nil then
				HardenGiftReceiverInstance(inst.components.giftreceiver)
			end
		end)
	end)
end

-- ============================================================================
-- God mode for players
-- ============================================================================
do
	local function ApplyGodMode(inst)
		if not inst:IsValid() or inst._sa_godmode_applying then
			return
		end
		local cmps = inst.components
		if cmps == nil then
			return
		end

		inst._sa_godmode_applying = true

		if cmps.health ~= nil then
			cmps.health:SetInvincible(true)
			if cmps.health:GetPercent() < 1 then
				cmps.health:SetPercent(1)
			end
		end

		if cmps.sanity ~= nil and cmps.sanity:GetRealPercent() < 1 then
			cmps.sanity:SetPercent(1)
		end

		if cmps.hunger ~= nil and cmps.hunger:GetPercent() < 1 then
			cmps.hunger:SetPercent(1)
		end

		if cmps.moisture ~= nil and cmps.moisture:GetMoisturePercent() > 0 then
			cmps.moisture:SetPercent(0)
		end

		if cmps.temperature ~= nil then
			cmps.temperature:SetTemperature(37)
		end

		inst._sa_godmode_applying = nil
	end

	AddPlayerPostInit(function(player)
		player:DoTaskInTime(0, function(inst)
			if inst:IsValid() then
				ApplyGodMode(inst)
				inst:ListenForEvent("healthdelta", ApplyGodMode)
				inst:ListenForEvent("hungerdelta", ApplyGodMode)
			end
		end)
	end)
end

-- ============================================================================
-- World structure & entity modifications
-- ============================================================================
AddPrefabPostInitAny(function(inst)
	if inst.prefab ~= "cotl_tabernacle_level1"
		and inst.prefab ~= "cotl_tabernacle_level2"
		and inst.prefab ~= "cotl_tabernacle_level3"
		and inst:HasTag("structure")
		and inst.components ~= nil
		and inst.components.burnable ~= nil then
		inst:RemoveComponent("burnable")
	end
end)

AddComponentPostInit("occupiable", function(occupiable)
	local old_occupy = occupiable.Occupy
	occupiable.Occupy = function(self, occupant, ...)
		local occupied = old_occupy(self, occupant, ...)
		if occupied and self.inst.prefab == "birdcage" and occupant ~= nil
			and occupant.components ~= nil and occupant.components.perishable ~= nil then
			occupant.components.perishable:SetLocalMultiplier(0)
		end
		return occupied
	end

	local old_harvest = occupiable.Harvest
	occupiable.Harvest = function(self, ...)
		if self.inst.prefab == "birdcage" then
			return nil
		end
		return old_harvest(self, ...)
	end
end)

AddPrefabPostInit("gemsocket", function(inst)
	inst:UnregisterComponentActions("pickable")
	if inst.components ~= nil and inst.components.pickable ~= nil then
		inst.components.pickable.Pick = function()
			return false
		end
	end
end)

AddPrefabPostInit("birdcage", function(inst)
	inst:UnregisterComponentActions("occupiable")
end)

AddComponentPostInit("terraformer", function(terraformer)
	local old_terraform = terraformer.Terraform
	terraformer.Terraform = function(self, point, doer, ...)
		local prefab = self.inst.prefab
		if (prefab == "pitchfork" or prefab == "goldenpitchfork") and not self.plow then
			local x, y, z = point:Get()
			if TheWorld.Map:GetTileAtPoint(x, y, z) == WORLD_TILES.ROAD then
				return false
			end
		end
		return old_terraform(self, point, doer, ...)
	end
end)

for _, prefab in ipairs({"icebox", "saltbox"}) do
	AddPrefabPostInit(prefab, function(inst)
		if inst.components ~= nil and inst.components.preserver ~= nil then
			inst.components.preserver:SetPerishRateMultiplier(-100)
		end
	end)
end

do
	local function new_remove_tag(inst, tag, ...)
		if tag == "NOCLICK" then
			return
		end
		return inst:_sa_old_RemoveTag(tag, ...)
	end

	AddPrefabPostInit("fireflies", function(inst)
		if inst._sa_old_RemoveTag == nil then
			inst._sa_old_RemoveTag = inst.RemoveTag
			inst.RemoveTag = new_remove_tag
		end
		inst:AddTag("NOCLICK")
	end)
end

if GetModConfigData("undestroyable") then
	local function false_fn()
		return false
	end
	local function SetWorkable(self)
		self.workable = false
	end
	local function SetWorkAction(self)
		self.action = nil
	end

	AddComponentPostInit("workable", function(workable)
		workable.CanBeWorked = false_fn
		workable.SetWorkable = SetWorkable
		workable.SetWorkAction = SetWorkAction
	end)
end

-- Woodie wereness lock
do
	local function SetWereMode(self)
		self.weremode = nil
	end
	local function DoDelta(self)
		self.current = self.max
		self._old = self.current
		self:StopDraining()
	end

	AddComponentPostInit("wereness", function(Wereness)
		Wereness.DoDelta = DoDelta
		Wereness.SetWereMode = SetWereMode
		Wereness.GetWereMode = SetWereMode
	end)
end

-- ============================================================================
-- Ground item cleaner, reroll_save management, portal removal, sharkboi stop
-- ============================================================================
do
	local function OnPickedUp(inst)
		inst._clean_count = nil
	end

	AddComponentPostInit("inventoryitem", function(_, inst)
		inst:ListenForEvent("onputininventory", OnPickedUp)
	end)

	local CLEAN_MUST_TAGS = {"_inventoryitem"}
	local CLEAN_CANT_TAGS = {"locomotor", "INLIMBO"}

	GLOBAL.sa_clean = function()
		local allitems = TheSim:FindEntities(0, 0, 0, 9001, CLEAN_MUST_TAGS, CLEAN_CANT_TAGS)
		if allitems ~= nil then
			for _, v in ipairs(allitems) do
				v:Remove()
			end
		end
	end

	local function do_clean()
		local allitems = TheSim:FindEntities(0, 0, 0, 9001, CLEAN_MUST_TAGS, CLEAN_CANT_TAGS)
		if allitems ~= nil then
			for _, v in ipairs(allitems) do
				local c = v._clean_count or 0
				if c >= 1 then
					v:Remove()
				else
					v._clean_count = c + 1
				end
			end
		end
	end

	local cleaning_interval = GetModConfigData("clean_interval") or 240
	local REROLL_ORPHAN_GRACE = 60
	local REROLL_MAX_TTL = 3600

	AddPrefabPostInit("world", function(inst)
		if inst == nil then
			return
		end

		inst:DoPeriodicTask(cleaning_interval, do_clean)
		inst.reroll_save = inst.reroll_save or {}

		local function CleanupOrphanedRerolls(world)
			if world.reroll_save == nil or next(world.reroll_save) == nil then
				if world._sa_reroll_cleanup_task ~= nil then
					world._sa_reroll_cleanup_task:Cancel()
					world._sa_reroll_cleanup_task = nil
				end
				return
			end

			local now = GetTime()
			for uid, entry in pairs(world.reroll_save) do
				if type(entry) == "table" and entry.saved_at ~= nil then
					local age = now - entry.saved_at
					local disconnected = TheNet.GetClientTableForUser ~= nil and TheNet:GetClientTableForUser(uid) == nil
					if (age > REROLL_ORPHAN_GRACE and disconnected) or age > REROLL_MAX_TTL then
						world.reroll_save[uid] = nil
					end
				end
			end

			if next(world.reroll_save) == nil and world._sa_reroll_cleanup_task ~= nil then
				world._sa_reroll_cleanup_task:Cancel()
				world._sa_reroll_cleanup_task = nil
			end
		end

		inst._sa_ensure_reroll_cleanup = function()
			if inst._sa_reroll_cleanup_task == nil and next(inst.reroll_save) ~= nil then
				inst._sa_reroll_cleanup_task = inst:DoPeriodicTask(30, CleanupOrphanedRerolls)
			end
		end

		inst:ListenForEvent("ms_newplayerspawned", function(world, player)
			if player == nil or player.userid == nil or world.reroll_save == nil then
				return
			end
			local entry = world.reroll_save[player.userid]
			if entry ~= nil then
				local saved_data = type(entry) == "table" and entry.data ~= nil and entry.data or entry
				if player.LoadForReroll ~= nil then
					player:LoadForReroll(saved_data)
				end
				world.reroll_save[player.userid] = nil
				if next(world.reroll_save) == nil and world._sa_reroll_cleanup_task ~= nil then
					world._sa_reroll_cleanup_task:Cancel()
					world._sa_reroll_cleanup_task = nil
				end
			end
		end)

		inst:ListenForEvent("ms_playerdisconnected", function(world, data)
			if data ~= nil and data.player ~= nil and data.player.userid ~= nil and world.reroll_save ~= nil then
				world.reroll_save[data.player.userid] = nil
			end
		end)
	end)
end

AddPrefabPostInit("multiplayer_portal", function(inst)
	inst:DoTaskInTime(0, function()
		if inst:IsValid() then
			inst:Remove()
		end
	end)
end)

AddSimPostInit(function()
	if TheWorld ~= nil and TheWorld.components ~= nil and TheWorld.components.sharkboimanager ~= nil
		and TheWorld.components.sharkboimanager.StopFindAndPlaceOceanArenaOverTime ~= nil then
		TheWorld.components.sharkboimanager:StopFindAndPlaceOceanArenaOverTime()
	end
end)

-- ============================================================================
-- New player starting tools (reskin_tool + infinite fishingrod)
-- ============================================================================
do
	local RESKIN_TOOL_SKINS = {
		"reskin_tool_brush",
		"reskin_tool_bouquet",
		"reskin_tool_wand",
		"reskin_tool_toilet",
	}

	local function OnPlayerSpawn(_, player)
		if player == nil or player._sa_spawn_hooked then
			return
		end
		player._sa_spawn_hooked = true
		local prev_on_new_spawn = player.OnNewSpawn or function()
			return true
		end

		player.OnNewSpawn = function(...)
			local inv = player.components ~= nil and player.components.inventory or nil
			if inv ~= nil then
				inv.ignoresound = true

				local skin = nil
				if TheInventory ~= nil and TheInventory.CheckClientOwnership ~= nil then
					for _, candidate in ipairs(RESKIN_TOOL_SKINS) do
						if TheInventory:CheckClientOwnership(player.userid, candidate) then
							skin = candidate
							break
						end
					end
				end

				local reskin_tool = SpawnPrefab("reskin_tool", skin, nil, player.userid)
				if reskin_tool ~= nil then
					if not inv:IsFull() then
						inv:Equip(reskin_tool)
					else
						reskin_tool:Remove()
					end
				end

				local rod = SpawnPrefab("fishingrod")
				if rod ~= nil then
					if not inv:IsFull() then
						inv:GiveItem(rod)
					else
						rod:Remove()
					end
				end

				inv.ignoresound = false
			end

			return prev_on_new_spawn(...)
		end
	end

	AddPrefabPostInit("world", function(inst)
		inst:ListenForEvent("ms_playerspawn", OnPlayerSpawn, inst)
	end)

	local DUMMY_FINITEUSES = {
		StartConsuming = function() end,
		StopConsuming = function() end,
	}

	AddPrefabPostInit("fishingrod", function(inst)
		if not TheWorld.ismastersim then
			return
		end

		inst:RemoveComponent("finiteuses")
		inst:RemoveComponent("weapon")

		local equippable = inst.components ~= nil and inst.components.equippable or nil
		if equippable == nil then
			return
		end

		local orig_onequip = equippable.onequipfn
		if orig_onequip ~= nil then
			equippable:SetOnEquip(function(rod, owner, ...)
				rod.components.finiteuses = DUMMY_FINITEUSES
				orig_onequip(rod, owner, ...)
				rod.components.finiteuses = nil
			end)
		end

		local orig_onunequip = equippable.onunequipfn
		if orig_onunequip ~= nil then
			equippable:SetOnUnequip(function(rod, owner, ...)
				rod.components.finiteuses = DUMMY_FINITEUSES
				orig_onunequip(rod, owner, ...)
				rod.components.finiteuses = nil
			end)
		end
	end)
end
