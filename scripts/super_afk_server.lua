if TheNet == nil or not TheNet:GetIsServer() then
	return
end

-- ============================================================================
-- Helpers: Recursive cleanup, inventory serialization & isolation vault
-- ============================================================================
local function DestroyItemRecursively(item)
	if item == nil or not item:IsValid() then
		return
	end
	if item.components ~= nil and item.components.container ~= nil then
		item.components.container:Close()
		local slots = item.components.container.slots
		if slots ~= nil then
			local keys = {}
			for k in pairs(slots) do
				table.insert(keys, k)
			end
			for _, k in ipairs(keys) do
				local inner = slots[k]
				slots[k] = nil
				DestroyItemRecursively(inner)
			end
		end
	end
	item:Remove()
end

local function MarkAfkTool(item)
	if item ~= nil then
		item._sa_afk_tool = true
	end
end

local function IsAfkTool(item)
	return item ~= nil and item._sa_afk_tool == true
end

local function StripAfkToolsFromContainer(container)
	if container == nil or container.slots == nil then
		return
	end
	local keys = {}
	for k in pairs(container.slots) do
		table.insert(keys, k)
	end
	for _, k in ipairs(keys) do
		local inner = container.slots[k]
		if inner ~= nil then
			if IsAfkTool(inner) then
				local removed = container:RemoveItemBySlot(k)
				DestroyItemRecursively(removed or inner)
			elseif inner.components ~= nil and inner.components.container ~= nil then
				StripAfkToolsFromContainer(inner.components.container)
			end
		end
	end
end

local function StripAfkToolsFromPlayer(player)
	local inv = player ~= nil and player.components ~= nil and player.components.inventory or nil
	if inv == nil then
		return
	end

	local active = inv:GetActiveItem()
	if active ~= nil then
		if IsAfkTool(active) then
			inv:SetActiveItem(nil)
			DestroyItemRecursively(active)
		elseif active.components ~= nil and active.components.container ~= nil then
			StripAfkToolsFromContainer(active.components.container)
		end
	end

	local slot_keys = {}
	for k in pairs(inv.itemslots) do
		table.insert(slot_keys, k)
	end
	for _, k in ipairs(slot_keys) do
		local item = inv.itemslots[k]
		if item ~= nil then
			if IsAfkTool(item) then
				local removed = inv:RemoveItemBySlot(k)
				DestroyItemRecursively(removed or item)
			elseif item.components ~= nil and item.components.container ~= nil then
				StripAfkToolsFromContainer(item.components.container)
			end
		end
	end

	local equip_keys = {}
	for k in pairs(inv.equipslots) do
		table.insert(equip_keys, k)
	end
	for _, k in ipairs(equip_keys) do
		local eq = inv.equipslots[k]
		if eq ~= nil then
			if IsAfkTool(eq) then
				local unequipped = inv:Unequip(k)
				if unequipped == nil and inv.equipslots[k] == eq then
					if eq.components ~= nil and eq.components.equippable ~= nil then
						eq.components.equippable:Unequip(player)
					end
					inv.equipslots[k] = nil
					player:PushEvent("unequip", { item = eq, eslot = k })
					unequipped = eq
				end
				DestroyItemRecursively(unequipped)
			elseif eq.components ~= nil and eq.components.container ~= nil then
				StripAfkToolsFromContainer(eq.components.container)
			end
		end
	end
end

local function InventoryIsEmpty(player)
	local inv = player ~= nil and player.components ~= nil and player.components.inventory or nil
	if inv == nil then
		return true
	end
	if inv:GetActiveItem() ~= nil then
		return false
	end
	if next(inv.itemslots) ~= nil then
		return false
	end
	if next(inv.equipslots) ~= nil then
		return false
	end
	return true
end

local function SerializeInventory(player)
	local inv = player ~= nil and player.components ~= nil and player.components.inventory or nil
	if inv == nil then
		return { items = {}, equip = {} }
	end
	local data = inv:OnSave()
	return data or { items = {}, equip = {} }
end

local function ClearInventory(player)
	local inv = player ~= nil and player.components ~= nil and player.components.inventory or nil
	if inv == nil then
		return
	end

	local active = inv:GetActiveItem()
	if active ~= nil then
		inv:SetActiveItem(nil)
		if active:IsValid() and active.persists then
			DestroyItemRecursively(active)
		end
	end

	local slot_keys = {}
	for k in pairs(inv.itemslots) do
		table.insert(slot_keys, k)
	end
	for _, k in ipairs(slot_keys) do
		local item = inv.itemslots[k]
		if item ~= nil and item:IsValid() and item.persists then
			local removed = inv:RemoveItemBySlot(k)
			DestroyItemRecursively(removed or item)
		end
	end

	local equip_keys = {}
	for k in pairs(inv.equipslots) do
		table.insert(equip_keys, k)
	end
	for _, k in ipairs(equip_keys) do
		local eq = inv.equipslots[k]
		if eq ~= nil and eq:IsValid() and eq.persists then
			local unequipped = inv:Unequip(k)
			if unequipped == nil and inv.equipslots[k] == eq then
				-- Handle cursed/locked equippables that reject normal Unequip()
				if eq.components ~= nil and eq.components.equippable ~= nil then
					eq.components.equippable:Unequip(player)
				end
				inv.equipslots[k] = nil
				player:PushEvent("unequip", { item = eq, eslot = k })
				unequipped = eq
			end
			DestroyItemRecursively(unequipped)
		end
	end
end

local function SafeSpawnSaveRecord(rec)
	if type(rec) ~= "table" or type(rec.prefab) ~= "string" then
		return nil
	end
	local ok, item = xpcall(function()
		return SpawnSaveRecord(rec)
	end, function(err)
		print("[SuperAFK] SpawnSaveRecord error for prefab", tostring(rec.prefab), ":", tostring(err))
	end)
	if ok then
		return item
	end
	return nil
end

local function RestoreInventory(player, inv_data, clear_existing)
	local inv = player ~= nil and player.components ~= nil and player.components.inventory or nil
	if inv == nil or type(inv_data) ~= "table" then
		return
	end

	if clear_existing then
		ClearInventory(player)
	end

	local prev_isloading = inv.isloading
	local prev_silentfull = inv.silentfull
	local prev_ignoresound = inv.ignoresound

	inv.isloading = true
	inv.silentfull = true
	inv.ignoresound = true

	if type(inv_data.items) == "table" then
		for k, rec in pairs(inv_data.items) do
			local item = SafeSpawnSaveRecord(rec)
			if item ~= nil then
				inv:GiveItem(item, k)
			end
		end
	end

	if type(inv_data.equip) == "table" then
		for _, rec in pairs(inv_data.equip) do
			local item = SafeSpawnSaveRecord(rec)
			if item ~= nil then
				if item.components ~= nil and item.components.equippable ~= nil and not item.components.equippable:IsRestricted(player) then
					inv:Equip(item)
				else
					inv:GiveItem(item)
				end
			end
		end
	end

	if type(inv_data.activeitem) == "table" then
		local item = SafeSpawnSaveRecord(inv_data.activeitem)
		if item ~= nil then
			inv:GiveItem(item)
		end
	end

	inv.isloading = prev_isloading
	inv.silentfull = prev_silentfull
	inv.ignoresound = prev_ignoresound
end

local RESKIN_TOOL_SKINS = {
	"reskin_tool_brush",
	"reskin_tool_bouquet",
	"reskin_tool_wand",
	"reskin_tool_toilet",
}

local function HasPrefabInInventory(player, prefab_name)
	local inv = player ~= nil and player.components ~= nil and player.components.inventory or nil
	if inv == nil then
		return false
	end
	return inv:Has(prefab_name, 1, true)
end

local function GrantAfkStarterTools(player)
	local inv = player ~= nil and player.components ~= nil and player.components.inventory or nil
	if inv == nil then
		return
	end

	local prev_ignoresound = inv.ignoresound
	inv.ignoresound = true

	if not HasPrefabInInventory(player, "reskin_tool") then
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
			MarkAfkTool(reskin_tool)
			if not inv:IsFull() then
				inv:Equip(reskin_tool)
			else
				reskin_tool:Remove()
			end
		end
	end

	if not HasPrefabInInventory(player, "fishingrod") then
		local rod = SpawnPrefab("fishingrod")
		if rod ~= nil then
			MarkAfkTool(rod)
			if not inv:IsFull() then
				inv:GiveItem(rod)
			else
				rod:Remove()
			end
		end
	end

	inv.ignoresound = prev_ignoresound
end

-- Persist _sa_afk_tool flag on AFK starter / disguise tools for Shared+Strip mode
for _, tool_prefab in ipairs({"fishingrod", "reskin_tool", "disguiserod"}) do
	AddPrefabPostInit(tool_prefab, function(inst)
		if TheWorld == nil or not TheWorld.ismastersim then
			return
		end
		local orig_onsave = inst.OnSave
		inst.OnSave = function(ent, data, ...)
			if orig_onsave ~= nil then
				orig_onsave(ent, data, ...)
			end
			if ent._sa_afk_tool and data ~= nil then
				data.sa_afk_tool = true
			end
		end
		local orig_onload = inst.OnLoad
		inst.OnLoad = function(ent, data, ...)
			if orig_onload ~= nil then
				orig_onload(ent, data, ...)
			end
			if data ~= nil and data.sa_afk_tool then
				ent._sa_afk_tool = true
			end
		end
	end)
end

-- ============================================================================
-- Global Profile: GiftReceiver (controlled by global_gift_open or AFK shard)
-- ============================================================================
do
	local function ShouldAllowGiftOpen()
		return SuperAFKShard.IsGlobalGiftOpenEnabled() or SuperAFKShard.IsCurrentShardAFK()
	end

	local function EnsureHasGiftMachineNetvar(self)
		if not ShouldAllowGiftOpen() then
			return
		end
		local inst = self and self.inst or nil
		if inst ~= nil and inst.player_classified ~= nil and self.giftmachine ~= nil then
			if not inst.player_classified.hasgiftmachine:value() then
				inst.player_classified.hasgiftmachine:set(true)
			end
		end
	end

	local function WrapSetGiftMachine(orig_fn)
		local function wrapped(self, machine, ...)
			if not ShouldAllowGiftOpen() then
				if orig_fn ~= nil then
					return orig_fn(self, machine, ...)
				end
				self.giftmachine = machine
				return
			end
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
				if ShouldAllowGiftOpen() and self.giftmachine == nil then
					self:SetGiftMachine(nil)
				end
				if orig_open ~= nil then
					return orig_open(self, ...)
				end
			end

			local orig_refresh = GiftReceiver.RefreshGiftCount
			function GiftReceiver:RefreshGiftCount(...)
				if ShouldAllowGiftOpen() and self.giftmachine == nil then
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
		if not patched_set_fns[comp.SetGiftMachine] then
			local wrapped_set = WrapSetGiftMachine(comp.SetGiftMachine)
			patched_set_fns[wrapped_set] = true
			comp.SetGiftMachine = wrapped_set
		end
		if ShouldAllowGiftOpen() then
			comp:SetGiftMachine(comp.giftmachine)
			EnsureHasGiftMachineNetvar(comp)
		end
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
-- AFK-Shard Profile: God Mode (AFK shards only)
-- ============================================================================
do
	local function ApplyGodMode(inst)
		if not SuperAFKShard.IsCurrentShardAFK() then
			return
		end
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

		if cmps.sanity ~= nil then
			cmps.sanity.night_drain_mult = 0
			if cmps.sanity:GetRealPercent() < 1 then
				cmps.sanity:SetPercent(1)
			end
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
			if inst:IsValid() and SuperAFKShard.IsCurrentShardAFK() then
				ApplyGodMode(inst)
				inst:ListenForEvent("healthdelta", ApplyGodMode)
				inst:ListenForEvent("hungerdelta", ApplyGodMode)
				inst:ListenForEvent("sanitydelta", ApplyGodMode)
				inst:ListenForEvent("ms_respawnedfromghost", ApplyGodMode)
			end
		end)
	end)
end

-- ============================================================================
-- AFK-Shard Profile: World structure, builder & entity modifications
-- ============================================================================
local function RunWhenShardRoleReady(inst, fn)
	if inst == nil or fn == nil then
		return
	end
	if SuperAFKShard.IsWorldMetadataReady() then
		if SuperAFKShard.IsCurrentShardAFK() then
			fn(inst)
		end
		return
	end
	inst:DoTaskInTime(0, function(ent)
		if ent ~= nil and ent:IsValid() and SuperAFKShard.IsCurrentShardAFK() then
			fn(ent)
		end
	end)
end

local function IsLivingLogRecipe(recipe)
	if type(recipe) == "string" then
		return recipe == "livinglog"
	end
	if type(recipe) == "table" then
		return recipe.name == "livinglog"
	end
	return false
end

AddPrefabPostInitAny(function(inst)
	if inst == nil
		or not inst:HasTag("structure")
		or inst.components == nil
		or inst.components.burnable == nil then
		return
	end
	if inst.prefab ~= "cotl_tabernacle_level1"
		and inst.prefab ~= "cotl_tabernacle_level2"
		and inst.prefab ~= "cotl_tabernacle_level3" then
		RunWhenShardRoleReady(inst, function(ent)
			if ent.components ~= nil and ent.components.burnable ~= nil then
				ent:RemoveComponent("burnable")
			end
		end)
	end
end)

AddComponentPostInit("occupiable", function(occupiable)
	local old_occupy = occupiable.Occupy
	occupiable.Occupy = function(self, occupant, ...)
		local occupied = old_occupy(self, occupant, ...)
		if SuperAFKShard.IsCurrentShardAFK() and occupied and self.inst.prefab == "birdcage" and occupant ~= nil
			and occupant.components ~= nil and occupant.components.perishable ~= nil then
			occupant.components.perishable:SetLocalMultiplier(0)
		end
		return occupied
	end

	local old_harvest = occupiable.Harvest
	occupiable.Harvest = function(self, ...)
		if SuperAFKShard.IsCurrentShardAFK() and self.inst.prefab == "birdcage" then
			return nil
		end
		return old_harvest(self, ...)
	end
end)

AddPrefabPostInit("gemsocket", function(inst)
	if inst == nil then
		return
	end
	if inst.components ~= nil and inst.components.pickable ~= nil then
		local orig_pick = inst.components.pickable.Pick
		inst.components.pickable.Pick = function(self, ...)
			if SuperAFKShard.IsCurrentShardAFK() then
				return false
			end
			if orig_pick ~= nil then
				return orig_pick(self, ...)
			end
			return false
		end
	end
	RunWhenShardRoleReady(inst, function(ent)
		ent:UnregisterComponentActions("pickable")
	end)
end)

AddPrefabPostInit("birdcage", function(inst)
	RunWhenShardRoleReady(inst, function(ent)
		ent:UnregisterComponentActions("occupiable")
	end)
end)

AddComponentPostInit("terraformer", function(terraformer)
	local old_terraform = terraformer.Terraform
	terraformer.Terraform = function(self, point, doer, ...)
		if SuperAFKShard.IsCurrentShardAFK() then
			local prefab = self.inst.prefab
			if (prefab == "pitchfork" or prefab == "goldenpitchfork") and not self.plow then
				local x, y, z = point:Get()
				if TheWorld.Map:GetTileAtPoint(x, y, z) == WORLD_TILES.ROAD then
					return false
				end
			end
		end
		return old_terraform(self, point, doer, ...)
	end
end)

for _, prefab in ipairs({"icebox", "saltbox"}) do
	AddPrefabPostInit(prefab, function(inst)
		RunWhenShardRoleReady(inst, function(ent)
			if ent.components ~= nil and ent.components.preserver ~= nil then
				ent.components.preserver:SetPerishRateMultiplier(-100)
			end
		end)
	end)
end

do
	local function new_remove_tag(inst, tag, ...)
		if tag == "NOCLICK" and SuperAFKShard.IsCurrentShardAFK() then
			return
		end
		return inst:_sa_old_RemoveTag(tag, ...)
	end

	AddPrefabPostInit("fireflies", function(inst)
		if inst == nil then
			return
		end
		if inst._sa_old_RemoveTag == nil then
			inst._sa_old_RemoveTag = inst.RemoveTag
			inst.RemoveTag = new_remove_tag
		end
		RunWhenShardRoleReady(inst, function(ent)
			ent:AddTag("NOCLICK")
		end)
	end)
end

if GetModConfigData("undestroyable") then
	local function false_fn()
		return false
	end

	AddComponentPostInit("workable", function(workable, inst)
		local orig_can = workable.CanBeWorked
		workable.CanBeWorked = function(self, ...)
			if SuperAFKShard.IsCurrentShardAFK() then
				return false_fn()
			end
			return orig_can(self, ...)
		end

		local orig_setworkable = workable.SetWorkable
		workable.SetWorkable = function(self, able, ...)
			if SuperAFKShard.IsCurrentShardAFK() then
				self.workable = false
				return
			end
			return orig_setworkable(self, able, ...)
		end

		local orig_setaction = workable.SetWorkAction
		workable.SetWorkAction = function(self, action, ...)
			if SuperAFKShard.IsCurrentShardAFK() then
				self.action = nil
				return
			end
			return orig_setaction(self, action, ...)
		end

		local orig_setworkleft = workable.SetWorkLeft
		if orig_setworkleft ~= nil then
			workable.SetWorkLeft = function(self, work, ...)
				local ret = orig_setworkleft(self, work, ...)
				if SuperAFKShard.IsCurrentShardAFK() then
					self.workable = false
				end
				return ret
			end
		end

		RunWhenShardRoleReady(inst or workable.inst, function(ent)
			local comp = ent.components ~= nil and ent.components.workable or workable
			if comp ~= nil then
				comp.workable = false
				comp.action = nil
			end
		end)
	end)
end

-- Woodie wereness lock (AFK shards only)
do
	AddComponentPostInit("wereness", function(Wereness)
		local orig_dodelta = Wereness.DoDelta
		Wereness.DoDelta = function(self, delta, ...)
			if SuperAFKShard.IsCurrentShardAFK() then
				self.current = self.max
				self._old = self.current
				self:StopDraining()
				return
			end
			return orig_dodelta(self, delta, ...)
		end

		local orig_set = Wereness.SetWereMode
		Wereness.SetWereMode = function(self, mode, ...)
			if SuperAFKShard.IsCurrentShardAFK() then
				self.weremode = nil
				return
			end
			return orig_set(self, mode, ...)
		end

		local orig_get = Wereness.GetWereMode
		Wereness.GetWereMode = function(self, ...)
			if SuperAFKShard.IsCurrentShardAFK() then
				return nil
			end
			return orig_get(self, ...)
		end
	end)
end

-- Block Wormwood's livinglog crafting on AFK shards only (keeps Survival shards normal)
AddComponentPostInit("builder", function(builder)
	if builder == nil or builder._sa_livinglog_builder_hooked then
		return
	end
	builder._sa_livinglog_builder_hooked = true

	for _, method_name in ipairs({"CanBuild", "HasIngredients", "KnowsRecipe", "CanLearn"}) do
		local orig_fn = builder[method_name]
		if orig_fn ~= nil then
			builder[method_name] = function(self, recipe, ...)
				if IsLivingLogRecipe(recipe) and SuperAFKShard.IsCurrentShardAFK() then
					return false
				end
				return orig_fn(self, recipe, ...)
			end
		end
	end

	for _, method_name in ipairs({"MakeRecipeFromMenu", "MakeRecipeAtPoint", "DoBuild"}) do
		local orig_fn = builder[method_name]
		if orig_fn ~= nil then
			builder[method_name] = function(self, recipe, ...)
				if IsLivingLogRecipe(recipe) and SuperAFKShard.IsCurrentShardAFK() then
					return false
				end
				return orig_fn(self, recipe, ...)
			end
		end
	end
end)

-- ============================================================================
-- Multi-World Portals, World Persistence, Cleaner & Reroll Recovery
-- ============================================================================
do
	local function FindExistingMigrationPortal()
		if ShardPortals ~= nil then
			for _, portal in pairs(ShardPortals) do
				if portal ~= nil and portal:IsValid() then
					return portal
				end
			end
		end
		local found = TheSim:FindEntities(0, 0, 0, 9001, {"migrator"})
		if found ~= nil and #found > 0 then
			return found[1]
		end
		return nil
	end

	local function FindWalkablePortalSpot(world)
		local sx, sy, sz = 0, 0, 0
		if world.components ~= nil and world.components.playerspawner ~= nil and world.components.playerspawner.GetAnySpawnPoint ~= nil then
			sx, sy, sz = world.components.playerspawner:GetAnySpawnPoint()
		end
		local base = Vector3(sx or 0, 0, sz or 0)
		local offset = FindWalkableOffset(base, math.pi * 0.75, 4, 16, false, true)
		if offset ~= nil then
			return base.x + offset.x, 0, base.z + offset.z
		end
		return base.x, 0, base.z
	end

	local function ShouldHaveMultiShardPortal()
		if not SuperAFKShard.ShouldEnableMigrationPortal() then
			return false
		end
		if TheShard ~= nil and TheShard.IsSecondary ~= nil and TheShard:IsSecondary() then
			return true
		end
		if Shard_GetConnectedShards ~= nil then
			local connected = Shard_GetConnectedShards()
			if connected ~= nil and next(connected) ~= nil then
				return true
			end
		end
		return false
	end

	local function EnsureAfkMigrationPortal(world)
		if world == nil or not SuperAFKShard.IsCurrentShardAFK() then
			return
		end
		if not ShouldHaveMultiShardPortal() then
			return
		end
		if FindExistingMigrationPortal() ~= nil then
			return
		end
		local px, py, pz = FindWalkablePortalSpot(world)
		local portal = SpawnPrefab("migration_portal")
		if portal ~= nil then
			portal.Transform:SetPosition(px, py, pz)
			portal._sa_afk_portal = true
			print(string.format("[SuperAFK] Spawned migration_portal on AFK shard %s at (%.1f, %.1f, %.1f)",
				SuperAFKShard.GetCurrentShardId(), px, py, pz))
		end
	end

	-- Optional admin helper to spawn a portal in Master/Survival pointing straight to AFK shard
	GLOBAL.sa_spawn_portal = function(target_shard_id)
		if TheWorld == nil or not TheWorld.ismastersim then
			return nil
		end
		local dest_id = target_shard_id ~= nil and tostring(target_shard_id) or SuperAFKShard.GetFirstAFKShardId()
		local player = ConsoleCommandPlayer()
		local px, py, pz
		if player ~= nil and player:IsValid() then
			local pos = player:GetPosition()
			local offset = FindWalkableOffset(pos, 0, 3, 12, false, true)
			if offset ~= nil then
				px, py, pz = pos.x + offset.x, 0, pos.z + offset.z
			else
				px, py, pz = pos.x, 0, pos.z
			end
		else
			px, py, pz = FindWalkablePortalSpot(TheWorld)
		end

		local portal = SpawnPrefab("migration_portal")
		if portal ~= nil then
			portal.Transform:SetPosition(px, py, pz)
			if dest_id ~= nil and portal.components ~= nil and portal.components.worldmigrator ~= nil then
				portal.components.worldmigrator:SetDestinationWorld(dest_id, true)
			end
			print(string.format("[SuperAFK] Spawned migration_portal at (%.1f, %.1f, %.1f) -> shard %s",
				px, py, pz, tostring(dest_id or "auto")))
		end
		return portal
	end

	-- Admin read-only diagnostic command for vault / shard state
	GLOBAL.sa_vault_status = function(userid)
		local uid = userid
		if uid == nil then
			local p = ConsoleCommandPlayer()
			uid = p ~= nil and p.userid or nil
		end
		local info = {
			shard_id = SuperAFKShard.GetCurrentShardId(),
			is_master = SuperAFKShard.IsMasterShard(),
			is_afk = SuperAFKShard.IsCurrentShardAFK(),
			isolation = SuperAFKShard.GetInventoryIsolation(),
			remote_roles = SuperAFKShard.GetKnownRemoteShardRoles(),
			user = uid ~= nil and SuperAFKShard.PeekVaultState(uid) or nil,
		}
		if dumptable ~= nil then
			dumptable(info)
		end
		return info
	end

	local function OnPickedUp(inst)
		inst._clean_count = nil
	end

	AddComponentPostInit("inventoryitem", function(_, inst)
		inst:ListenForEvent("onputininventory", OnPickedUp)
	end)

	local CLEAN_MUST_TAGS = {"_inventoryitem"}
	local CLEAN_CANT_TAGS = {"locomotor", "INLIMBO", "firefly", "irreplaceable"}

	GLOBAL.sa_clean = function()
		if not SuperAFKShard.IsCurrentShardAFK() then
			print("[SuperAFK] sa_clean() is disabled on non-AFK survival shards.")
			return
		end
		local allitems = TheSim:FindEntities(0, 0, 0, 9001, CLEAN_MUST_TAGS, CLEAN_CANT_TAGS)
		if allitems ~= nil then
			for _, v in ipairs(allitems) do
				v:Remove()
			end
		end
	end

	local function do_clean()
		if not SuperAFKShard.IsCurrentShardAFK() then
			return
		end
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

	-- Wrap Shard_OnShardConnected so newly connected shards exchange AFK/Survival roles
	if GLOBAL.Shard_OnShardConnected ~= nil then
		local orig_on_connected = GLOBAL.Shard_OnShardConnected
		GLOBAL.Shard_OnShardConnected = function(world_id, tags, world_data, ...)
			orig_on_connected(world_id, tags, world_data, ...)
			if TheWorld ~= nil and TheWorld.ismastersim then
				TheWorld:DoTaskInTime(0, function()
					SuperAFKShard.BroadcastShardRole(tostring(world_id))
					EnsureAfkMigrationPortal(TheWorld)
				end)
			end
		end
	end

	AddPrefabPostInit("world", function(inst)
		if inst == nil or not inst.ismastersim then
			return
		end

		SuperAFKShard.AttachWorldPersistence(inst)

		inst:DoTaskInTime(0, function(world)
			if SuperAFKShard.IsCurrentShardAFK() then
				-- Clear default starting items only on AFK shards
				if TUNING ~= nil and TUNING.GAMEMODE_STARTING_ITEMS ~= nil and TUNING.GAMEMODE_STARTING_ITEMS.DEFAULT ~= nil then
					for _, items in pairs(TUNING.GAMEMODE_STARTING_ITEMS.DEFAULT) do
						for i = #items, 1, -1 do
							table.remove(items, i)
						end
					end
				end
				world:DoPeriodicTask(cleaning_interval, do_clean)
				-- Ensure existing saves switch to perpetual night immediately on standalone / master AFK shards
				-- (secondary shards follow master shard_clock and must not override a Survival master's clock)
				if world.ismastershard then
					world:PushEvent("ms_setseasonsegmodifier", { day = 0, dusk = 0, night = 3 })
					world:PushEvent("ms_setclocksegs", { day = 0, dusk = 0, night = 16 })
					if world.state == nil or not world.state.isnight then
						world:PushEvent("ms_setphase", "night")
					end
				end
			end
			SuperAFKShard.BroadcastShardRole(nil)
			EnsureAfkMigrationPortal(world)
		end)

		inst:ListenForEvent("sa_shard_role_updated", function(world)
			EnsureAfkMigrationPortal(world)
		end)

		inst:ListenForEvent("ms_newplayerspawned", function(_, player)
			if player == nil or player.userid == nil then
				return
			end
			local reroll_data, reroll_vault = SuperAFKShard.ConsumeRerollState(player.userid)
			if reroll_vault ~= nil then
				player._sa_vault = deepcopy(reroll_vault)
			end
			if reroll_data ~= nil and player.LoadForReroll ~= nil then
				player:LoadForReroll(reroll_data)
			end
			if SuperAFKShard.GetInventoryIsolation() == "isolated" and player._sa_vault ~= nil then
				local cur_bucket = SuperAFKShard.GetCurrentBucket()
				local entry = player._sa_vault.buckets ~= nil and player._sa_vault.buckets[cur_bucket] or nil
				if entry ~= nil and (player._sa_vault.active_bucket ~= cur_bucket or InventoryIsEmpty(player)) then
					RestoreInventory(player, entry.inv, false)
					player._sa_vault.buckets[cur_bucket] = nil
					player._sa_vault.active_bucket = cur_bucket
					SuperAFKShard.ConsumeVaultBackup(player.userid, cur_bucket, entry.seq or 0)
				end
			end
			if SuperAFKShard.IsCurrentShardAFK() and not HasPrefabInInventory(player, "fishingrod") then
				GrantAfkStarterTools(player)
			end
			player:DoTaskInTime(0, function(p)
				if p:IsValid() then
					SuperAFKShard.SendClientShardFlags(p)
				end
			end)
		end)

		inst:ListenForEvent("ms_playerjoined", function(_, player)
			if player ~= nil and player.userid ~= nil then
				player:DoTaskInTime(0, function(p)
					if p:IsValid() then
						SuperAFKShard.SendClientShardFlags(p)
					end
				end)
			end
		end)

		inst:ListenForEvent("ms_playerdisconnected", function(_, data)
			if data ~= nil and data.player ~= nil and data.player.userid ~= nil then
				SuperAFKShard.ClearRerollSaveOnlyOnDisconnect(data.player.userid)
			end
		end)

		-- Fallback restore when a secondary shard receives async vault sync from Master
		inst:ListenForEvent("sa_vault_synced", function(_, data)
			if data == nil or data.userid == nil or SuperAFKShard.GetInventoryIsolation() ~= "isolated" then
				return
			end
			local target_player = nil
			for _, p in ipairs(AllPlayers) do
				if p ~= nil and p:IsValid() and p.userid == data.userid then
					target_player = p
					break
				end
			end
			if target_player == nil then
				return
			end
			local cur_bucket = SuperAFKShard.GetCurrentBucket()
			local _, reroll_vault = SuperAFKShard.ConsumeRerollState(data.userid)
			if reroll_vault ~= nil then
				target_player._sa_vault = deepcopy(reroll_vault)
				local entry = target_player._sa_vault.buckets ~= nil and target_player._sa_vault.buckets[cur_bucket] or nil
				if entry ~= nil and InventoryIsEmpty(target_player) then
					RestoreInventory(target_player, entry.inv, false)
					target_player._sa_vault.buckets[cur_bucket] = nil
					target_player._sa_vault.active_bucket = cur_bucket
					SuperAFKShard.ConsumeVaultBackup(data.userid, cur_bucket, entry.seq or 0)
					return
				end
			end
			local backup = SuperAFKShard.TryPopVaultBackup(data.userid, cur_bucket)
			if backup ~= nil and InventoryIsEmpty(target_player) then
				RestoreInventory(target_player, backup.inv, false)
				target_player._sa_vault = target_player._sa_vault or { active_bucket = cur_bucket, seq = backup.seq or 1, buckets = {} }
				target_player._sa_vault.active_bucket = cur_bucket
			end
		end)
	end)
end

AddPrefabPostInit("multiplayer_portal", function(inst)
	inst:DoTaskInTime(0, function()
		if not inst:IsValid() then
			return
		end
		local keep_mode = SuperAFKShard.GetKeepMultiplayerPortalMode()
		if keep_mode == "always" then
			return
		end
		if SuperAFKShard.IsCurrentShardAFK() then
			inst:Remove()
		end
	end)
end)

AddSimPostInit(function()
	if not SuperAFKShard.IsCurrentShardAFK() then
		return
	end
	if TheWorld ~= nil and TheWorld.components ~= nil and TheWorld.components.sharkboimanager ~= nil
		and TheWorld.components.sharkboimanager.StopFindAndPlaceOceanArenaOverTime ~= nil then
		TheWorld.components.sharkboimanager:StopFindAndPlaceOceanArenaOverTime()
	end
end)

-- ============================================================================
-- Inventory Isolation, Player Lifecycle Hooks & AFK Starter Tools
-- ============================================================================
do
	local function ReconcilePlayerVaultOnArrival(player, isloading, was_failed_migration)
		if player == nil or not player:IsValid() then
			return
		end

		local cur_bucket = SuperAFKShard.GetCurrentBucket()
		local isolation = SuperAFKShard.GetInventoryIsolation()

		if isolation == "isolated" then
			if player._sa_vault == nil then
				local _, reroll_vault = SuperAFKShard.ConsumeRerollState(player.userid)
				if reroll_vault ~= nil then
					player._sa_vault = deepcopy(reroll_vault)
				else
					local backup = SuperAFKShard.TryPopVaultBackup(player.userid, cur_bucket)
					if backup ~= nil then
						RestoreInventory(player, backup.inv, false)
						player._sa_vault = {
							active_bucket = cur_bucket,
							seq = backup.seq or 1,
							buckets = {},
						}
					else
						player._sa_vault = {
							active_bucket = cur_bucket,
							seq = 0,
							buckets = {},
						}
						if not SuperAFKShard.IsMasterShard() and player.userid ~= nil then
							SuperAFKShard.RequestVaultSync(player.userid)
						end
					end
				end
			end

			local vault = player._sa_vault
			if vault ~= nil then
				local prev_bucket = vault.active_bucket
				local entry = vault.buckets ~= nil and vault.buckets[cur_bucket] or nil
				local bucket_changed = prev_bucket ~= nil and prev_bucket ~= cur_bucket

				if entry ~= nil and (bucket_changed or was_failed_migration or InventoryIsEmpty(player)) then
					RestoreInventory(player, entry.inv, false)
					vault.buckets[cur_bucket] = nil
					SuperAFKShard.ConsumeVaultBackup(player.userid, cur_bucket, entry.seq or 0)
				elseif cur_bucket == "afk" and entry == nil and bucket_changed and isloading then
					-- First-ever migration arrival into AFK shard: grant AFK starter tools
					GrantAfkStarterTools(player)
				end
				vault.active_bucket = cur_bucket
			end
		else
			-- Shared mode: defensive strip on arrival in survival shard, or grant AFK tools on arrival in AFK shard
			if cur_bucket == "afk" and isloading and not HasPrefabInInventory(player, "fishingrod") then
				GrantAfkStarterTools(player)
			elseif cur_bucket == "survival" and SuperAFKShard.ShouldStripAfkTools() then
				StripAfkToolsFromPlayer(player)
			end
		end

		player:DoTaskInTime(0, function(inst)
			if inst:IsValid() then
				SuperAFKShard.SendClientShardFlags(inst)
			end
		end)
	end

	AddComponentPostInit("playerspawner", function(spawner)
		local orig_spawn = spawner.SpawnAtLocation
		spawner.SpawnAtLocation = function(self, inst, player, x, y, z, isloading, ...)
			local was_failed_migration = false
			if player ~= nil and player.migration ~= nil then
				was_failed_migration = tostring(player.migration.worldid) == SuperAFKShard.GetCurrentShardId()
			end
			local ret = orig_spawn(self, inst, player, x, y, z, isloading, ...)
			ReconcilePlayerVaultOnArrival(player, isloading, was_failed_migration)
			return ret
		end
	end)

	AddPlayerPostInit(function(player)
		if player == nil or player._sa_player_hooked then
			return
		end
		player._sa_player_hooked = true

		-- OnNewSpawn: grant starter tools only on AFK shards
		local prev_on_new_spawn = player.OnNewSpawn
		player.OnNewSpawn = function(inst, ...)
			if SuperAFKShard.IsCurrentShardAFK() then
				inst.starting_inventory = nil
				GrantAfkStarterTools(inst)
			end
			if prev_on_new_spawn ~= nil then
				return prev_on_new_spawn(inst, ...)
			end
		end

		-- Persist _sa_vault in user session across shard migrations
		local orig_onsave = player.OnSave
		player.OnSave = function(inst, data, ...)
			local refs = nil
			if orig_onsave ~= nil then
				refs = orig_onsave(inst, data, ...)
			end
			if data ~= nil and inst._sa_vault ~= nil then
				data.sa_vault = deepcopy(inst._sa_vault)
			end
			return refs
		end

		local orig_onload = player.OnLoad
		player.OnLoad = function(inst, data, ...)
			if data ~= nil and type(data.sa_vault) == "table" then
				inst._sa_vault = deepcopy(data.sa_vault)
			end
			if orig_onload ~= nil then
				return orig_onload(inst, data, ...)
			end
		end

		-- Preserve _sa_vault across /afkdespawn character rerolls
		local orig_saveforreroll = player.SaveForReroll
		player.SaveForReroll = function(inst, ...)
			local data = orig_saveforreroll ~= nil and orig_saveforreroll(inst, ...) or {}
			if type(data) ~= "table" then
				data = {}
			end
			if inst._sa_vault ~= nil then
				data.sa_vault = deepcopy(inst._sa_vault)
			end
			return next(data) ~= nil and data or nil
		end

		local orig_loadforreroll = player.LoadForReroll
		player.LoadForReroll = function(inst, data, ...)
			if type(data) == "table" and type(data.sa_vault) == "table" then
				inst._sa_vault = deepcopy(data.sa_vault)
			end
			if orig_loadforreroll ~= nil then
				return orig_loadforreroll(inst, data, ...)
			end
		end

		-- Snapshot & isolate inventory right after OnWakeUp/irreplaceable drop and BEFORE SerializeUserSession
		local orig_ondespawn = player.OnDespawn
		player.OnDespawn = function(inst, migrationdata, ...)
			if orig_ondespawn ~= nil then
				orig_ondespawn(inst, migrationdata, ...)
			end

			if migrationdata == nil or migrationdata.worldid == nil then
				return
			end

			local cur_bucket = SuperAFKShard.GetCurrentBucket()
			local target_bucket = SuperAFKShard.GetBucketForShard(migrationdata.worldid)
			local isolation = SuperAFKShard.GetInventoryIsolation()

			if isolation == "isolated" and target_bucket ~= cur_bucket then
				local vault = inst._sa_vault or { active_bucket = cur_bucket, seq = 0, buckets = {} }
				local inv_data = SerializeInventory(inst)
				vault.seq = (vault.seq or 0) + 1
				local seq = vault.seq
				vault.buckets = vault.buckets or {}
				vault.buckets[cur_bucket] = {
					seq = seq,
					inv = inv_data,
				}
				vault.active_bucket = cur_bucket
				inst._sa_vault = vault

				SuperAFKShard.SaveVaultBackup(inst.userid, cur_bucket, seq, inv_data)
				ClearInventory(inst)
			elseif isolation == "shared" and SuperAFKShard.ShouldStripAfkTools() and cur_bucket == "afk" and target_bucket ~= "afk" then
				StripAfkToolsFromPlayer(inst)
			end
		end

		-- Tag crafted AFK tools (e.g. fishingrod <-> disguiserod) on AFK shards for Shared+Strip mode
		player:ListenForEvent("builditem", function(inst, data)
			if data ~= nil and data.item ~= nil and SuperAFKShard.IsCurrentShardAFK() then
				local prefab = data.item.prefab
				if prefab == "fishingrod" or prefab == "disguiserod" then
					MarkAfkTool(data.item)
				end
			end
		end)
	end)

	local DUMMY_FINITEUSES = {
		StartConsuming = function() end,
		StopConsuming = function() end,
	}

	AddPrefabPostInit("fishingrod", function(inst)
		if TheWorld == nil or not TheWorld.ismastersim then
			return
		end

		RunWhenShardRoleReady(inst, function(rod)
			rod:RemoveComponent("finiteuses")
			rod:RemoveComponent("weapon")

			local equippable = rod.components ~= nil and rod.components.equippable or nil
			if equippable == nil then
				return
			end

			local orig_onequip = equippable.onequipfn
			if orig_onequip ~= nil then
				equippable:SetOnEquip(function(r, owner, ...)
					r.components.finiteuses = DUMMY_FINITEUSES
					orig_onequip(r, owner, ...)
					r.components.finiteuses = nil
				end)
			end

			local orig_onunequip = equippable.onunequipfn
			if orig_onunequip ~= nil then
				equippable:SetOnUnequip(function(r, owner, ...)
					r.components.finiteuses = DUMMY_FINITEUSES
					orig_onunequip(r, owner, ...)
					r.components.finiteuses = nil
				end)
			end
		end)
	end)
end
