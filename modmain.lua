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

-- Disable Wormwood's "livinglog" recipe
if AllRecipes ~= nil then
	AllRecipes["livinglog"] = nil
end

-- Keep player online via sending dummy RPC
AddModRPCHandler("NOP", "NOP", function() end)

-- Despawn / reselect character command (shared registration; serverfn runs on master sim)
do
	local reroll_cd = GetModConfigData("reroll_cd") or 600
	local time_mem = {}

	local function can_reroll(caller)
		local userid = type(caller) == "table" and caller.IsValid ~= nil and caller:IsValid() and caller.userid or nil
		if userid == nil then
			return false
		end
		local age = caller.components ~= nil and caller.components.age ~= nil and caller.components.age:GetAge() or nil
		if age == nil then
			return false
		end

		local saved = time_mem[userid] or 0
		if age < saved then
			-- Handle cases where age was reset (e.g. despawn from caves without reroll_save)
			saved = 0
			time_mem[userid] = nil
		end

		local cd = reroll_cd - age + saved
		if cd <= 0 then
			time_mem[userid] = age
			return true
		elseif caller.components.talker ~= nil then
			caller.components.talker:Say(string.format("Reselect Character (CD: %d seconds)", cd))
		end
		return false
	end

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
				if TheWorld ~= nil and TheWorld.ismastersim and can_reroll(caller) then
					if not TheWorld:HasTag("cave") then
						caller:PushEvent("ms_playerreroll")
						local reroll_save = TheWorld.reroll_save or {}
						if caller.SaveForReroll ~= nil then
							reroll_save[caller.userid] = {
								data = caller:SaveForReroll(),
								saved_at = GetTime(),
							}
						end
						TheWorld.reroll_save = reroll_save
						if TheWorld._sa_ensure_reroll_cleanup ~= nil then
							TheWorld._sa_ensure_reroll_cleanup()
						end
					end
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
