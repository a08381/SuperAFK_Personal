local M = {}

local RPC_NS = "SuperAFK"

local state = {
	rpcs_registered = false,
	reroll_cd_mem = {},      -- [userid] = unix_ts
	reroll_saves = {},       -- [userid] = { data = table, saved_at = unix_ts }
	remote_shard_roles = {}, -- [shard_id_str] = boolean (is_afk)
	vault_backups = {},      -- [userid] = { [bucket] = { seq = number, inv = table } }
	consumed_seqs = {},      -- [userid] = { [bucket] = number }
	reroll_vaults = {},      -- [userid] = vault_table (survives /afkdespawn + disconnect)
	client_shard_flags = {
		synced = false,
		is_afk = false,
		reroll_allowed = false,
	},
	client_flag_listeners = {},
}

local function Trim(s)
	return (string.gsub(s, "^%s*(.-)%s*$", "%1"))
end

function M.GetShardRole()
	local role = GetModConfigData("shard_role")
	if role == "afk" or role == "survival" or role == "auto" then
		return role
	end
	return "auto"
end

function M.GetAFKShardIdSet()
	local raw = GetModConfigData("afk_shard_ids")
	if raw == nil or raw == "" or raw == "auto" then
		return true, {}, false
	end
	if raw == "none" then
		return false, {}, true
	end
	local set = {}
	for token in string.gmatch(tostring(raw), "([^,%s]+)") do
		local cleaned = Trim(token)
		if cleaned ~= "" then
			set[cleaned] = true
		end
	end
	if next(set) == nil then
		return true, {}, false
	end
	return false, set, false
end

function M.GetInventoryIsolation()
	local mode = GetModConfigData("inventory_isolation")
	if mode == "shared" then
		return "shared"
	end
	return "isolated"
end

function M.ShouldStripAfkTools()
	return GetModConfigData("strip_afk_tools_on_leave") == true
end

function M.GetRerollScope()
	local scope = GetModConfigData("reroll_scope")
	if scope == "all_shards" then
		return "all_shards"
	end
	return "afk_only"
end

function M.IsGlobalGiftOpenEnabled()
	return GetModConfigData("global_gift_open") ~= false
end

function M.ShouldEnableMigrationPortal()
	return GetModConfigData("enable_migration_portal") ~= false
end

function M.GetKeepMultiplayerPortalMode()
	local mode = GetModConfigData("keep_multiplayer_portal")
	if mode == "always" or mode == "afk_remove" or mode == "auto" then
		return mode
	end
	return "auto"
end

function M.GetCurrentShardId()
	if TheShard ~= nil and TheShard.GetShardId ~= nil then
		return tostring(TheShard:GetShardId())
	end
	return "1"
end

function M.IsMasterShard()
	if Shard_IsMaster ~= nil then
		return Shard_IsMaster()
	end
	if TheShard ~= nil and TheShard.IsMaster ~= nil then
		return TheShard:IsMaster()
	end
	return true
end

function M.IsStandaloneSingleWorld()
	if TheShard == nil then
		return true
	end
	if TheShard.IsMaster ~= nil or TheShard.IsSecondary ~= nil then
		local is_master = TheShard.IsMaster ~= nil and TheShard:IsMaster() == true
		local is_secondary = TheShard.IsSecondary ~= nil and TheShard:IsSecondary() == true
		if not is_master and not is_secondary then
			return true
		end
	end
	if TheShard.GetShardId ~= nil then
		local sid = TheShard:GetShardId()
		if sid == nil or sid == "" then
			return true
		end
		local sid_str = tostring(sid)
		if sid_str == "0" or (SHARDID ~= nil and SHARDID.INVALID ~= nil and sid_str == tostring(SHARDID.INVALID)) then
			return true
		end
	end
	return false
end

function M.IsWorldMetadataReady()
	if TheWorld == nil then
		return false
	end
	if TheWorld._sa_is_afk_shard ~= nil then
		return true
	end
	local role = M.GetShardRole()
	if role == "afk" or role == "survival" then
		return true
	end
	if TheWorld:HasTag("cave") then
		return true
	end
	local is_auto, _, is_none = M.GetAFKShardIdSet()
	if is_none or not is_auto then
		return true
	end
	if M.IsStandaloneSingleWorld() then
		return true
	end
	return TheWorld.meta ~= nil or TheWorld.topology ~= nil
end

function M.IsCurrentShardAFK()
	if TheWorld == nil then
		return false
	end
	if TheWorld._sa_is_afk_shard ~= nil then
		return TheWorld._sa_is_afk_shard
	end

	local result = false
	local role = M.GetShardRole()
	if role == "afk" then
		result = true
	elseif role == "survival" then
		result = false
	else
		if TheWorld:HasTag("cave") then
			result = false
		else
			local is_auto, id_set, is_none = M.GetAFKShardIdSet()
			if is_none then
				result = false
			elseif not is_auto then
				result = id_set[M.GetCurrentShardId()] == true
					or (id_set["1"] == true and M.IsStandaloneSingleWorld())
			else
				if M.IsStandaloneSingleWorld() then
					result = true
				elseif TheWorld.meta == nil and TheWorld.topology == nil then
					return false
				else
					local level_id = TheWorld.meta ~= nil and TheWorld.meta.level_id or nil
					local overrides = TheWorld.topology ~= nil and TheWorld.topology.overrides or nil
					if level_id == "SUPER_AFK_ISLAND" then
						result = true
					elseif overrides ~= nil and (overrides.task_set == "emptytaskset" or overrides.start_location == "EmptyStart") then
						result = true
					else
						result = false
					end
				end
			end
		end
	end

	TheWorld._sa_is_afk_shard = result
	return result
end

function M.IsAFKShardId(shard_id)
	if shard_id == nil then
		return false
	end
	local sid = tostring(shard_id)
	if sid == M.GetCurrentShardId() then
		return M.IsCurrentShardAFK()
	end

	local is_auto, id_set, is_none = M.GetAFKShardIdSet()
	if is_none then
		return false
	end
	if not is_auto then
		return id_set[sid] == true
	end

	if state.remote_shard_roles[sid] ~= nil then
		return state.remote_shard_roles[sid] == true
	end

	return false
end

function M.GetBucketForShard(shard_id)
	if M.IsAFKShardId(shard_id) then
		return "afk"
	end
	return "survival"
end

function M.GetCurrentBucket()
	if M.IsCurrentShardAFK() then
		return "afk"
	end
	return "survival"
end

function M.IsRerollAllowedOnCurrentShard()
	if M.GetRerollScope() == "all_shards" then
		return true
	end
	return M.IsCurrentShardAFK()
end

function M.EncodePayload(tbl)
	if tbl == nil then
		return ""
	end
	local raw = DataDumper(tbl, nil, true)
	if TheSim ~= nil and TheSim.ZipAndEncodeString ~= nil then
		local ok, zipped = pcall(function()
			return TheSim:ZipAndEncodeString(raw)
		end)
		if ok and type(zipped) == "string" and #zipped > 0 then
			return "Z:" .. zipped
		end
	end
	return "R:" .. raw
end

function M.DecodePayload(str)
	if type(str) ~= "string" or #str < 3 then
		return nil
	end
	local prefix = string.sub(str, 1, 2)
	local body = string.sub(str, 3)
	local raw = nil

	if prefix == "Z:" then
		if TheSim ~= nil and TheSim.DecodeAndUnzipString ~= nil then
			local ok, unzipped = pcall(function()
				return TheSim:DecodeAndUnzipString(body)
			end)
			if ok and type(unzipped) == "string" then
				raw = unzipped
			end
		end
	elseif prefix == "R:" then
		raw = body
	else
		raw = str
	end

	if type(raw) ~= "string" or #raw == 0 then
		return nil
	end
	local ok, tbl = RunInSandboxSafe(raw)
	if ok and type(tbl) == "table" then
		return tbl
	end
	return nil
end

local function HasConnectedShards()
	if Shard_GetConnectedShards ~= nil then
		local connected = Shard_GetConnectedShards()
		return connected ~= nil and next(connected) ~= nil
	end
	return false
end

function M.SafeSendToShard(rpc_name, target_shard, ...)
	if SendModRPCToShard == nil or GetShardModRPC == nil then
		return
	end
	if target_shard == nil and not HasConnectedShards() then
		return
	end
	local rpc = GetShardModRPC(RPC_NS, rpc_name)
	if rpc ~= nil then
		SendModRPCToShard(rpc, target_shard, ...)
	end
end

local function DeferredSendToShard(rpc_name, target_shard, ...)
	local args = {...}
	local argc = select("#", ...)
	if TheWorld ~= nil then
		TheWorld:DoTaskInTime(0, function()
			M.SafeSendToShard(rpc_name, target_shard, unpack(args, 1, argc))
		end)
	end
end

function M.BroadcastShardRole(target_shard)
	if TheWorld == nil or not TheWorld.ismastersim then
		return
	end
	M.SafeSendToShard("AnnounceShardRole", target_shard, M.GetCurrentShardId(), M.IsCurrentShardAFK())
end

function M.GetKnownRemoteShardRoles()
	return state.remote_shard_roles
end

function M.GetFirstAFKShardId()
	local is_auto, id_set, is_none = M.GetAFKShardIdSet()
	if not is_none and not is_auto then
		for sid in pairs(id_set) do
			if sid ~= M.GetCurrentShardId() and (Shard_IsWorldAvailable == nil or Shard_IsWorldAvailable(sid)) then
				return sid
			end
		end
	end
	for sid, is_afk in pairs(state.remote_shard_roles) do
		if is_afk and sid ~= M.GetCurrentShardId() and (Shard_IsWorldAvailable == nil or Shard_IsWorldAvailable(sid)) then
			return sid
		end
	end
	return nil
end

-- ============================================================================
-- Reroll Cooldown (os.time() based, synced across shards)
-- ============================================================================
function M.CanReroll(caller, reroll_cd)
	local userid = type(caller) == "table" and caller.IsValid ~= nil and caller:IsValid() and caller.userid or nil
	if userid == nil then
		return false
	end

	if not M.IsRerollAllowedOnCurrentShard() then
		if caller.components ~= nil and caller.components.talker ~= nil then
			caller.components.talker:Say("Reselect Character is only enabled in AFK shards.")
		end
		return false
	end

	local now = os.time()
	local last = state.reroll_cd_mem[userid]
	if last ~= nil then
		local elapsed = now - last
		if elapsed < 0 then
			elapsed = 0
		end
		local cd = reroll_cd - elapsed
		if cd > 0 then
			if caller.components ~= nil and caller.components.talker ~= nil then
				caller.components.talker:Say(string.format("Reselect Character (CD: %d seconds)", math.ceil(cd)))
			end
			return false
		end
	end

	state.reroll_cd_mem[userid] = now
	M.SafeSendToShard("SyncRerollCD", nil, userid, now)
	return true
end

-- ============================================================================
-- Reroll Save & Vault Backup Management
-- ============================================================================
local REROLL_ORPHAN_GRACE = 60
local REROLL_MAX_TTL = 3600

local function CleanupOrphanedRerolls(world)
	if next(state.reroll_saves) == nil then
		if world._sa_reroll_cleanup_task ~= nil then
			world._sa_reroll_cleanup_task:Cancel()
			world._sa_reroll_cleanup_task = nil
		end
		return
	end

	local now = os.time()
	for uid, entry in pairs(state.reroll_saves) do
		if type(entry) == "table" and entry.saved_at ~= nil then
			local age = now - entry.saved_at
			local disconnected = TheNet ~= nil and TheNet.GetClientTableForUser ~= nil and TheNet:GetClientTableForUser(uid) == nil
			if (age > REROLL_ORPHAN_GRACE and disconnected) or age > REROLL_MAX_TTL then
				state.reroll_saves[uid] = nil
			end
		end
	end

	if next(state.reroll_saves) == nil and world._sa_reroll_cleanup_task ~= nil then
		world._sa_reroll_cleanup_task:Cancel()
		world._sa_reroll_cleanup_task = nil
	end
end

function M.EnsureRerollCleanup(world)
	if world ~= nil and world._sa_reroll_cleanup_task == nil and next(state.reroll_saves) ~= nil then
		world._sa_reroll_cleanup_task = world:DoPeriodicTask(30, CleanupOrphanedRerolls)
	end
end

function M.SaveRerollState(userid, reroll_data, vault_data)
	if userid == nil then
		return
	end
	local now = os.time()
	if reroll_data ~= nil then
		state.reroll_saves[userid] = {
			data = reroll_data,
			saved_at = now,
		}
		M.SafeSendToShard("SyncRerollSave", nil, userid, M.EncodePayload(reroll_data), now)
		M.EnsureRerollCleanup(TheWorld)
	end

	if vault_data ~= nil then
		state.reroll_vaults[userid] = deepcopy(vault_data)
		M.SafeSendToShard("SaveRerollVault", nil, userid, M.EncodePayload(vault_data))
	end
end

function M.ConsumeRerollState(userid)
	if userid == nil then
		return nil, nil
	end
	local entry = state.reroll_saves[userid]
	local reroll_data = type(entry) == "table" and entry.data or nil
	state.reroll_saves[userid] = nil

	local reroll_vault = state.reroll_vaults[userid]
	state.reroll_vaults[userid] = nil

	if reroll_data ~= nil or reroll_vault ~= nil then
		M.SafeSendToShard("ClearRerollSave", nil, userid)
	end
	return reroll_data, reroll_vault
end

function M.ClearRerollSaveOnlyOnDisconnect(userid)
	if userid == nil then
		return
	end
	if state.reroll_saves[userid] ~= nil then
		state.reroll_saves[userid] = nil
		M.SafeSendToShard("ClearRerollSave", nil, userid)
	end
	-- NOTE: state.reroll_vaults[userid] is intentionally NOT cleared on disconnect,
	-- so a player who disconnects on the character select screen keeps their isolated gear!
end

function M.SaveVaultBackup(userid, bucket, seq, inv_data)
	if userid == nil or bucket == nil or seq == nil or inv_data == nil then
		return
	end
	state.vault_backups[userid] = state.vault_backups[userid] or {}
	local existing = state.vault_backups[userid][bucket]
	if existing == nil or seq >= (existing.seq or 0) then
		state.vault_backups[userid][bucket] = {
			seq = seq,
			inv = deepcopy(inv_data),
		}
	end
	if not M.IsMasterShard() then
		M.SafeSendToShard("SaveVaultBackup", SHARDID.MASTER, userid, bucket, seq, M.EncodePayload(inv_data))
	end
end

function M.ConsumeVaultBackup(userid, bucket, seq)
	if userid == nil or bucket == nil or seq == nil then
		return
	end
	state.consumed_seqs[userid] = state.consumed_seqs[userid] or {}
	local prev = state.consumed_seqs[userid][bucket] or 0
	if seq > prev then
		state.consumed_seqs[userid][bucket] = seq
	end
	if state.vault_backups[userid] ~= nil then
		local cur = state.vault_backups[userid][bucket]
		if cur ~= nil and (cur.seq or 0) <= seq then
			state.vault_backups[userid][bucket] = nil
			if next(state.vault_backups[userid]) == nil then
				state.vault_backups[userid] = nil
			end
		end
	end
	if not M.IsMasterShard() then
		M.SafeSendToShard("ConsumeVaultBackup", SHARDID.MASTER, userid, bucket, seq)
	end
end

function M.TryPopVaultBackup(userid, bucket)
	if userid == nil or bucket == nil then
		return nil
	end
	local user_backups = state.vault_backups[userid]
	if user_backups == nil then
		return nil
	end
	local entry = user_backups[bucket]
	if entry == nil or entry.inv == nil then
		return nil
	end
	local last_consumed = state.consumed_seqs[userid] ~= nil and state.consumed_seqs[userid][bucket] or 0
	if (entry.seq or 0) <= last_consumed then
		user_backups[bucket] = nil
		if next(user_backups) == nil then
			state.vault_backups[userid] = nil
		end
		return nil
	end
	state.consumed_seqs[userid] = state.consumed_seqs[userid] or {}
	state.consumed_seqs[userid][bucket] = entry.seq or 0
	user_backups[bucket] = nil
	if next(user_backups) == nil then
		state.vault_backups[userid] = nil
	end
	if not M.IsMasterShard() then
		M.SafeSendToShard("ConsumeVaultBackup", SHARDID.MASTER, userid, bucket, entry.seq or 0)
	end
	return entry
end

function M.RequestVaultSync(userid)
	if not M.IsMasterShard() and userid ~= nil then
		M.SafeSendToShard("RequestVaultSync", SHARDID.MASTER, userid)
	end
end

function M.PeekVaultState(userid)
	return {
		reroll_cd = state.reroll_cd_mem[userid],
		has_reroll_save = state.reroll_saves[userid] ~= nil,
		has_reroll_vault = state.reroll_vaults[userid] ~= nil,
		backups = state.vault_backups[userid],
		consumed_seqs = state.consumed_seqs[userid],
	}
end

-- ============================================================================
-- Client Shard Flag Sync
-- ============================================================================
local function NotifyClientShardFlagListeners()
	for _, fn in ipairs(state.client_flag_listeners) do
		fn(state.client_shard_flags)
	end
end

function M.ResetClientShardFlags()
	state.client_shard_flags.synced = false
	state.client_shard_flags.is_afk = false
	state.client_shard_flags.reroll_allowed = false
end

function M.GetClientShardFlags()
	if TheWorld ~= nil and TheWorld.ismastersim and M.IsWorldMetadataReady() then
		state.client_shard_flags.synced = true
		state.client_shard_flags.is_afk = M.IsCurrentShardAFK()
		state.client_shard_flags.reroll_allowed = M.IsRerollAllowedOnCurrentShard()
	end
	return state.client_shard_flags
end

function M.IsClientInAFKShard()
	if TheWorld == nil then
		return false
	end
	if TheWorld.ismastersim then
		return M.IsCurrentShardAFK()
	end
	if state.client_shard_flags.synced then
		return state.client_shard_flags.is_afk == true
	end
	local role = M.GetShardRole()
	if role == "afk" then
		return true
	elseif role == "survival" then
		return false
	end
	if TheWorld:HasTag("cave") then
		return false
	end
	return false
end

function M.OnClientShardFlags(fn)
	table.insert(state.client_flag_listeners, fn)
	local flags = M.GetClientShardFlags()
	if flags.synced then
		fn(flags)
	end
end

function M.RequestClientShardFlags()
	if TheWorld ~= nil and TheWorld.ismastersim then
		if M.IsWorldMetadataReady() then
			state.client_shard_flags.synced = true
			state.client_shard_flags.is_afk = M.IsCurrentShardAFK()
			state.client_shard_flags.reroll_allowed = M.IsRerollAllowedOnCurrentShard()
			NotifyClientShardFlagListeners()
		end
		return
	end
	if SendModRPCToServer ~= nil and GetModRPC ~= nil then
		local rpc = GetModRPC(RPC_NS, "RequestShardFlags")
		if rpc ~= nil then
			SendModRPCToServer(rpc)
		end
	end
end

function M.SendClientShardFlags(player)
	if player == nil or player.userid == nil or SendModRPCToClient == nil or GetClientModRPC == nil then
		return
	end
	local rpc = GetClientModRPC(RPC_NS, "SyncShardFlags")
	if rpc ~= nil then
		SendModRPCToClient(rpc, player.userid, M.IsCurrentShardAFK(), M.IsRerollAllowedOnCurrentShard())
	end
end

-- ============================================================================
-- RPC Registration (Must run identically on all shards / clients)
-- ============================================================================
function M.RegisterRPCs()
	if state.rpcs_registered then
		return
	end
	state.rpcs_registered = true

	AddModRPCHandler(RPC_NS, "RequestShardFlags", function(player)
		if TheWorld ~= nil and TheWorld.ismastersim and player ~= nil and (player.IsValid == nil or player:IsValid()) then
			M.SendClientShardFlags(player)
		end
	end)

	AddClientModRPCHandler(RPC_NS, "SyncShardFlags", function(is_afk, reroll_allowed)
		state.client_shard_flags.synced = true
		state.client_shard_flags.is_afk = is_afk == true
		state.client_shard_flags.reroll_allowed = reroll_allowed ~= false
		NotifyClientShardFlagListeners()
	end)

	AddShardModRPCHandler(RPC_NS, "AnnounceShardRole", function(sender_shard, shard_id_str, is_afk)
		local sid = tostring(shard_id_str or sender_shard)
		local afk_flag = is_afk == true
		local changed = state.remote_shard_roles[sid] ~= afk_flag
		state.remote_shard_roles[sid] = afk_flag
		if changed and TheWorld ~= nil and TheWorld.ismastersim then
			TheWorld:PushEvent("sa_shard_role_updated", { shard_id = sid, is_afk = afk_flag })
		end
	end)

	AddShardModRPCHandler(RPC_NS, "SyncRerollCD", function(_, userid, ts)
		if type(userid) == "string" and type(ts) == "number" then
			local prev = state.reroll_cd_mem[userid] or 0
			if ts > prev then
				state.reroll_cd_mem[userid] = ts
			end
		end
	end)

	AddShardModRPCHandler(RPC_NS, "SyncRerollSave", function(_, userid, encoded, saved_at)
		if type(userid) == "string" and type(encoded) == "string" then
			local decoded = M.DecodePayload(encoded)
			if decoded ~= nil then
				state.reroll_saves[userid] = {
					data = decoded,
					saved_at = type(saved_at) == "number" and saved_at or os.time(),
				}
				M.EnsureRerollCleanup(TheWorld)
			end
		end
	end)

	AddShardModRPCHandler(RPC_NS, "SaveRerollVault", function(_, userid, encoded)
		if type(userid) == "string" and type(encoded) == "string" then
			local decoded = M.DecodePayload(encoded)
			if decoded ~= nil then
				state.reroll_vaults[userid] = decoded
			end
		end
	end)

	AddShardModRPCHandler(RPC_NS, "ClearRerollSave", function(_, userid)
		if type(userid) == "string" then
			state.reroll_saves[userid] = nil
			state.reroll_vaults[userid] = nil
		end
	end)

	AddShardModRPCHandler(RPC_NS, "SaveVaultBackup", function(_, userid, bucket, seq, encoded_inv)
		if type(userid) == "string" and type(bucket) == "string" and type(seq) == "number" and type(encoded_inv) == "string" then
			local inv_data = M.DecodePayload(encoded_inv)
			if inv_data ~= nil then
				state.vault_backups[userid] = state.vault_backups[userid] or {}
				local existing = state.vault_backups[userid][bucket]
				if existing == nil or seq >= (existing.seq or 0) then
					state.vault_backups[userid][bucket] = {
						seq = seq,
						inv = inv_data,
					}
				end
			end
		end
	end)

	AddShardModRPCHandler(RPC_NS, "ConsumeVaultBackup", function(_, userid, bucket, seq)
		if type(userid) == "string" and type(bucket) == "string" and type(seq) == "number" then
			state.consumed_seqs[userid] = state.consumed_seqs[userid] or {}
			local prev = state.consumed_seqs[userid][bucket] or 0
			if seq > prev then
				state.consumed_seqs[userid][bucket] = seq
			end
			if state.vault_backups[userid] ~= nil then
				local cur = state.vault_backups[userid][bucket]
				if cur ~= nil and (cur.seq or 0) <= seq then
					state.vault_backups[userid][bucket] = nil
					if next(state.vault_backups[userid]) == nil then
						state.vault_backups[userid] = nil
					end
				end
			end
		end
	end)

	AddShardModRPCHandler(RPC_NS, "RequestVaultSync", function(sender_shard, userid)
		if not M.IsMasterShard() or type(userid) ~= "string" then
			return
		end
		local reroll_vault = state.reroll_vaults[userid]
		local user_backups = state.vault_backups[userid]
		local user_seqs = state.consumed_seqs[userid]
		if reroll_vault ~= nil or user_backups ~= nil then
			local payload = M.EncodePayload({
				reroll_vault = reroll_vault,
				backups = user_backups,
				consumed_seqs = user_seqs,
			})
			DeferredSendToShard("ReplyVaultSync", tostring(sender_shard), userid, payload)
		end
	end)

	AddShardModRPCHandler(RPC_NS, "ReplyVaultSync", function(_, userid, encoded)
		if type(userid) ~= "string" or type(encoded) ~= "string" then
			return
		end
		local payload = M.DecodePayload(encoded)
		if payload == nil then
			return
		end
		if payload.reroll_vault ~= nil then
			state.reroll_vaults[userid] = payload.reroll_vault
		end
		if payload.backups ~= nil then
			state.vault_backups[userid] = payload.backups
		end
		if payload.consumed_seqs ~= nil then
			state.consumed_seqs[userid] = payload.consumed_seqs
		end
		if TheWorld ~= nil and TheWorld.ismastersim then
			TheWorld:PushEvent("sa_vault_synced", { userid = userid })
		end
	end)
end

-- ============================================================================
-- World Save / Load Persistence for Shard State
-- ============================================================================
function M.AttachWorldPersistence(world)
	if world == nil or not world.ismastersim or world._sa_persistence_attached then
		return
	end
	world._sa_persistence_attached = true

	local orig_onsave = world.OnSave
	world.OnSave = function(inst, data, ...)
		if orig_onsave ~= nil then
			orig_onsave(inst, data, ...)
		end
		if data == nil then
			return
		end

		local reroll_cd = GetModConfigData("reroll_cd") or 600
		local now = os.time()
		local pruned_cd = {}
		for uid, ts in pairs(state.reroll_cd_mem) do
			if type(ts) == "number" and (now - ts) < reroll_cd and (now - ts) >= 0 then
				pruned_cd[uid] = ts
			end
		end

		local persist = {}
		if next(pruned_cd) ~= nil then
			persist.reroll_cd_mem = pruned_cd
		end
		if next(state.remote_shard_roles) ~= nil then
			persist.remote_shard_roles = state.remote_shard_roles
		end
		if next(state.vault_backups) ~= nil then
			persist.vault_backups = state.vault_backups
		end
		if next(state.consumed_seqs) ~= nil then
			persist.consumed_seqs = state.consumed_seqs
		end
		if next(state.reroll_vaults) ~= nil then
			persist.reroll_vaults = state.reroll_vaults
		end

		if next(persist) ~= nil then
			data.super_afk_shard = persist
		end
	end

	local orig_onload = world.OnLoad
	world.OnLoad = function(inst, data, ...)
		if orig_onload ~= nil then
			orig_onload(inst, data, ...)
		end
		if data ~= nil and type(data.super_afk_shard) == "table" then
			local persist = data.super_afk_shard
			if type(persist.reroll_cd_mem) == "table" then
				for uid, ts in pairs(persist.reroll_cd_mem) do
					if type(ts) == "number" and ts > (state.reroll_cd_mem[uid] or 0) then
						state.reroll_cd_mem[uid] = ts
					end
				end
			end
			if type(persist.remote_shard_roles) == "table" then
				for sid, is_afk in pairs(persist.remote_shard_roles) do
					if state.remote_shard_roles[sid] == nil then
						state.remote_shard_roles[sid] = is_afk == true
					end
				end
			end
			if type(persist.vault_backups) == "table" then
				for uid, buckets in pairs(persist.vault_backups) do
					state.vault_backups[uid] = state.vault_backups[uid] or buckets
				end
			end
			if type(persist.consumed_seqs) == "table" then
				for uid, seqs in pairs(persist.consumed_seqs) do
					state.consumed_seqs[uid] = state.consumed_seqs[uid] or seqs
				end
			end
			if type(persist.reroll_vaults) == "table" then
				for uid, v in pairs(persist.reroll_vaults) do
					if state.reroll_vaults[uid] == nil then
						state.reroll_vaults[uid] = v
					end
				end
			end
		end
	end
end

SuperAFKShard = M
return M
