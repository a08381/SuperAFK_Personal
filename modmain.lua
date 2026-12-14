GLOBAL.setmetatable(
	env,
	{
		__index = function(_, k)
			return GLOBAL.rawget(GLOBAL, k)
		end
	}
)

PrefabFiles = {
	"disguiserod"
}

Assets = {
	Asset("ANIM", "anim/swap_numbers.zip")
}

local is_server = TheNet ~= nil and TheNet:GetIsServer()
local is_client = TheNet ~= nil and not TheNet:IsDedicated()

-- Shared multi-world / shard coordination module (exposes `SuperAFKShard` in mod env)
modimport("scripts/super_afk_shard.lua")

-- Register all Shard + Client RPCs identically across all shards and clients
SuperAFKShard.RegisterRPCs()

-- Disable Wormwood's "livinglog" recipe globally only if explicitly configured as pure AFK;
-- in mixed/auto clusters, server enforces this per-shard on AFK shards only.
if SuperAFKShard.GetShardRole() == "afk" and AllRecipes ~= nil then
	AllRecipes["livinglog"] = nil
end

-- Keep player online via sending dummy RPC
AddModRPCHandler("NOP", "NOP", function() end)

-- Despawn / reselect character command (cross-shard synced cooldown & reroll_save)
do
	local reroll_cd = GetModConfigData("reroll_cd") or 600

	AddUserCommand(
		"afkdespawn",
		{
			permission = GLOBAL.COMMAND_PERMISSION.USER,
			params = {},
			emote = false,
			slash = true,
			usermenu = false,
			servermenu = false,
			vote = false,
			serverfn = function(_, caller)
				if TheWorld ~= nil and TheWorld.ismastersim and SuperAFKShard.CanReroll(caller, reroll_cd) then
					local reroll_data = nil
					if caller.PushEvent ~= nil then
						caller:PushEvent("ms_playerreroll")
					end
					if caller.SaveForReroll ~= nil then
						reroll_data = caller:SaveForReroll()
					end
					local vault_data = caller._sa_vault ~= nil and deepcopy(caller._sa_vault) or nil
					SuperAFKShard.SaveRerollState(caller.userid, reroll_data, vault_data)
					TheWorld:PushEvent("ms_playerdespawnanddelete", caller)
				end
			end
		}
	)
end

-- Disguise Rod <-> Fishing Rod conversion recipes & action
do
	AddRecipe(
		"disguiserod",
		{Ingredient("fishingrod", 1)},
		GLOBAL.RECIPETABS.MAGIC,
		GLOBAL.TECH.NONE,
		nil, nil, nil, nil, nil,
		"images/inventoryimages/disguiserod.xml",
		"disguiserod.tex"
	)
	AddRecipe(
		"fishingrod",
		{Ingredient("disguiserod", 1, "images/inventoryimages/disguiserod.xml")},
		GLOBAL.RECIPETABS.MAGIC,
		GLOBAL.TECH.NONE,
		nil, nil, nil, nil, nil,
		"images/inventoryimages.xml",
		"fishingrod.tex"
	)

	AddComponentAction(
		"EQUIPPED",
		"disguiserod_component",
		function(_, _, target, actions, right)
			if right and target ~= nil and target:HasTag("character") then
				table.insert(actions, GLOBAL.ACTIONS.DISGUISEROD)
			end
		end
	)

	local DISGUISEROD = GLOBAL.Action({priority = 10, rmb = true, distance = 20, mount_valid = true})
	DISGUISEROD.str = "Disguise"
	DISGUISEROD.id = "DISGUISEROD"
	DISGUISEROD.fn = function(act)
		if act.doer ~= nil and act.invobject ~= nil and act.target ~= nil
			and act.invobject.components ~= nil and act.invobject.components.disguiserod_component ~= nil then
			act.invobject.components.disguiserod_component:DoCopy(act.doer, act.target)
			return true
		end
		return false
	end
	AddAction(DISGUISEROD)

	AddStategraphActionHandler("wilson", GLOBAL.ActionHandler(GLOBAL.ACTIONS.DISGUISEROD, "quickcastspell"))
	AddStategraphActionHandler("wilson_client", GLOBAL.ActionHandler(GLOBAL.ACTIONS.DISGUISEROD, "quickcastspell"))
end

if is_server then
	modimport("scripts/super_afk_server.lua")
end

if is_client then
	modimport("scripts/super_afk_client.lua")
end
