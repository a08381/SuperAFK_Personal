GLOBAL.setmetatable(
	env,
	{
		__index = function(_, k)
			return GLOBAL.rawget(GLOBAL, k)
		end
	}
)

local Layouts = require("map/layouts").Layouts
local StaticLayout = require("map/static_layout")
require("constants")
require("map/tasks")
require("map/level")
require("map/lockandkey")

Layouts["TinyOasisLakeLayout"] = StaticLayout.Get(
	"map/static_layouts/room34",
	{
		start_mask = PLACE_MASK.IGNORE_IMPASSABLE_BARREN_RESERVED,
		fill_mask = PLACE_MASK.IGNORE_IMPASSABLE_BARREN_RESERVED,
		layout_position = LAYOUT_POSITION.CENTER
	}
)

AddStartLocation(
	"EmptyStart",
	{
		name = STRINGS.UI.SANDBOXMENU.DEFAULTSTART,
		location = "forest",
		start_setpeice = "TinyOasisLakeLayout",
		start_node = "Blank"
	}
)

AddTask(
	"EmptyMap",
	{
		locks = {},
		keys_given = {},
		room_choices = {
			["Blank"] = 1
		},
		room_bg = GROUND.IMPASSABLE,
		background_room = "Blank",
		colour = {r = 0, g = 1, b = 0, a = 1}
	}
)

AddTaskSet(
	"emptytaskset",
	{
		name = "",
		location = "forest",
		tasks = {
			"EmptyMap"
		},
		numoptionaltasks = 0,
		optionaltasks = {},
		valid_start_tasks = {"EmptyMap"},
		set_pieces = {},
		ocean_prefill_setpieces = {},
		ocean_population = {}
	}
)

local extraoverrides = {
	start_location = "EmptyStart",
	task_set = "emptytaskset",
	wormhole_prefab = "wormhole",
	layout_mode = "LinkNodesByKeys",
	keep_disconnected_tiles = false,
	world_size = "small",
	has_ocean = true,
	islands = "never",
	roads = "never",
	sharkboi = "never",
	sharks = "never",
	gnarwail = "never",
	deerclops = "never",
	dragonfly = "never",
	bearger = "never",
	goosemoose = "never",
	hounds = "never",
	hunt = "never",
	penguins = "never",
	boons = "never",
	lureplants = "never",
	frograin = "never",
	alternatehunt = "never",
	regrowth = "never",
	lightning = "never",
	seasonalstartingitems = "never",
	wildfires = "never",
	grassgekkos = "never",
	spiderqueen = "never",
	frogs = "never",
	perd = "never",
	bats_setting = "never",
	krampus = "never",
	birds = "never",
	deciduousmonster = "never",
	basicresource_regrowth = "never",
	extrastartingitems = "none",
	resettime = "none",
	creepyeyes = "always",
	day = "onlynight",
	wanderingtrader_enabled = "none",
	autumn = "noseason",
	winter = "noseason",
	spring = "noseason",
	summer = "default",
	season_start = "summer",
	weather = "never"
}

if LEVELTYPE ~= nil and AddLevel ~= nil then
	local preset_overrides = {}
	for k, v in pairs(extraoverrides) do
		preset_overrides[k] = v
	end
	AddLevel(LEVELTYPE.SURVIVAL, {
		id = "SUPER_AFK_ISLAND",
		name = "Super AFK Island",
		desc = "Minimal oasis island preset for Super AFK shards.",
		location = "forest",
		version = 4,
		overrides = preset_overrides,
		required_setpieces = {},
		numrandom_set_pieces = 0,
		random_set_pieces = {},
	})
end

local function Trim(s)
	return (string.gsub(s, "^%s*(.-)%s*$", "%1"))
end

local function IsShardIdInConfig(shard_id, raw)
	if shard_id == nil or raw == nil or raw == "" or raw == "auto" or raw == "none" then
		return false
	end
	local sid = tostring(shard_id)
	for token in string.gmatch(tostring(raw), "([^,%s]+)") do
		if Trim(token) == sid then
			return true
		end
	end
	return false
end

local function IsAfkLevelSignature(level_id, overrides)
	if level_id == "SUPER_AFK_ISLAND" then
		return true
	end
	if type(overrides) == "table" and (overrides.task_set == "emptytaskset" or overrides.start_location == "EmptyStart") then
		return true
	end
	return false
end

local function IsStandaloneSingleWorld()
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

local _worldgen_is_afk = nil

local function ShouldApplyAFKWorldgen(Level)
	-- Never override cave shards (prevents cave worldgen crash in multi-world clusters).
	if Level == nil or Level.location ~= "forest" then
		return false
	end

	local role = GetModConfigData("shard_role") or "auto"
	if role == "survival" then
		return false
	elseif role == "afk" then
		return true
	end

	if IsAfkLevelSignature(Level.id, Level.overrides) then
		return true
	end

	local afk_ids = GetModConfigData("afk_shard_ids") or "auto"
	if afk_ids ~= "auto" then
		-- Multi-shard explicit IDs configured: do not overwrite generic Forest presets during worldgen
		-- unless the shard explicitly uses the SUPER_AFK_ISLAND preset or shard_role = "afk".
		return false
	end

	-- Backward-compatible single-world / pure-AFK default
	return true
end

local function ShouldApplyAFKWorldSettings()
	if WORLDGEN_MAIN == 1 then
		return _worldgen_is_afk == true
	end

	local role = GetModConfigData("shard_role")
	if role ~= "afk" and role ~= "survival" then
		role = "auto"
	end
	if role == "survival" then
		return false
	end

	local afk_ids = GetModConfigData("afk_shard_ids")
	if afk_ids == nil or afk_ids == "" then
		afk_ids = "auto"
	end

	local function MatchExplicitShardId()
		if TheShard ~= nil and TheShard.GetShardId ~= nil and IsShardIdInConfig(TheShard:GetShardId(), afk_ids) then
			return true
		end
		if IsStandaloneSingleWorld() and IsShardIdInConfig("1", afk_ids) then
			return true
		end
		return false
	end

	if TheWorld ~= nil then
		if TheWorld:HasTag("cave") then
			return false
		end
		if role == "afk" then
			return true
		end
		if afk_ids == "none" then
			return false
		elseif afk_ids ~= "auto" then
			return MatchExplicitShardId()
		end
		local level_id = TheWorld.meta ~= nil and TheWorld.meta.level_id or nil
		local overrides = TheWorld.topology ~= nil and TheWorld.topology.overrides or nil
		if IsAfkLevelSignature(level_id, overrides) then
			return true
		end
		return IsStandaloneSingleWorld()
	end

	-- During WorldSettings_Overrides.Pre, TheWorld is nil; inspect ShardGameIndex if available.
	local gen = ShardGameIndex ~= nil and ShardGameIndex.GetGenOptions ~= nil and ShardGameIndex:GetGenOptions() or nil
	if type(gen) == "table" then
		if gen.location == "cave" then
			return false
		end
		if role == "afk" then
			return true
		end
		if afk_ids == "none" then
			return false
		elseif afk_ids ~= "auto" then
			return MatchExplicitShardId()
		end
		if IsAfkLevelSignature(gen.id, gen.overrides) then
			return true
		end
		return IsStandaloneSingleWorld()
	end

	if role == "afk" then
		return true
	end
	if afk_ids == "auto" then
		return IsStandaloneSingleWorld()
	end
	if afk_ids ~= "none" then
		return MatchExplicitShardId()
	end
	return false
end

local function Task(Level)
	local apply = ShouldApplyAFKWorldgen(Level)
	if WORLDGEN_MAIN == 1 then
		_worldgen_is_afk = apply
	end
	if not apply then
		return Level
	end

	local overrides = Level.overrides or {}
	for k, v in pairs(extraoverrides) do
		overrides[k] = v
	end
	Level.overrides = overrides
	Level.required_setpieces = {}
	Level.numrandom_set_pieces = 0
	Level.random_set_pieces = {}

	return Level
end

AddGlobalClassPostConstruct("map/level", "Level", Task)

-- Fix world settings (only when generating/running an AFK shard)
local WorldSettings_Overrides = require("worldsettings_overrides")

local Pre = WorldSettings_Overrides.Pre
local Post = WorldSettings_Overrides.Post

for k, v in pairs(extraoverrides) do
	local target = Pre
	local oldfn = target[k]
	if oldfn == nil then
		target = Post
		oldfn = target[k]
	end
	if oldfn then
		target[k] = function(difficulty, ...)
			if ShouldApplyAFKWorldSettings() then
				print("force overriding world setting", k, difficulty, "-->", v)
				return oldfn(v, ...)
			end
			return oldfn(difficulty, ...)
		end
	end
end
