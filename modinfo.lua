local a=locale~="zh"and locale~="zhr"and locale~="zht"
name = a and " 󰀮 Super AFK 󰀮 (Personal)" or " 󰀮 Super AFK 󰀮 (自用)"
version = "1.0.7-SNAPSHOT-03-04"
description = a and "Current Version: "..version.."\n\n"..[[
This mod have all for you need to drop yours skins!
- Godmode (without creative mode)
- Disable idle kick (afk forever)
- Auto open Gifts (without machine machine)
- Use small memory (3s to generating world)
- Displays the number of gifts received when afk
- Change clothes immediately with Wardrobe
- Have fun with an infinite fishing rod.

Modifications:
- Smaller map (only one island now)
- Narwhals and sharks do not spawn
- Ice boxes and salt boxes preserve food at a -100 perish rate
- Birds cannot be taken from birdcages and do not starve while caged
- Purple gems cannot be taken from gem sockets
- Pitchforks cannot dig up cobblestone roads
- Fireflies are unclickable
- Clean items on the ground automatically (or use sa_clean() manually)
- Remove sound effects from scientific machines
- Remove starting items of characters
- Add a reselect character button
- Woodie no longer becomes a monster
- Move the spawn point to outside the oasis lake.
- Make architectures undestroyable (disabled by default)

original mod: https://steamcommunity.com/sharedfiles/filedetails/?id=1981709850

]] or "当前版本: "..version.."\n\n"..[[
这个模组能让你自动开启礼物
你只需进入游戏，无需任何操作
- 上帝模式（无需创造模式）
- 禁用挂机踢出（永久在线）
- 自动开启礼物（无需科学机器）
- 低内存占用（3秒生成世界）
- 显示收到礼物数量
- 立即使用衣柜更换新皮肤
- 钓竿无限耐久

修改内容：
- 缩小地图（现仅包含一座岛屿）
- 禁止一角鲸和鲨鱼生成
- 冰箱和盐盒的腐烂速率设为 -100
- 禁止从鸟笼取出鸟，且笼中鸟不会饿死
- 禁止从宝石插槽取出紫宝石
- 草叉不能挖掘卵石路
- 萤火虫无法点击
- 自动清理地面物品（或手动输入 sa_clean()指令）
- 移除科学机器的音效
- 移除角色的初始物品
- 新增“重新选择角色”按钮
- 伍迪（Woodie）不再变身怪物
- 将出生点移至绿洲湖泊外
- 建筑设为不可破坏（默认禁用）

original mod: https://steamcommunity.com/sharedfiles/filedetails/?id=1981709850

]]
author = "Nana ツ & Instant Noodles & other excellent modders"
version_compatible = "1.0.6"
all_clients_require_mod = true
dst_compatible = true
client_only_mod = false
api_version = 10
priority = -100
icon_atlas = "modicon.xml"
icon = "modicon.tex"
server_filter_tags = {"nanasora", "superX", "afk1", "idle"}
folder_name = folder_name or "workshop-"
if not folder_name:find("workshop-") then
  name = name .. " - dev"
end
configuration_options = {
  {
    name = "dsc",
    label = "Drops Reset Countdown ",
    options = {
      {description = "Enable", data = true, hover = ""},
      {description = "Disable", data = false, hover = ""}
    },
    default = true
  },
  {
    name = "showcounter",
    label = "Show Skin Counter",
    options = {
      {description = "Enable", data = true, hover = ""},
      {description = "Disable", data = false, hover = ""}
    },
    default = true
  },
  {
    name = "undestroyable",
    label = "Structures Undestroyable",
    options = {
      {description = "Enable", data = true, hover = ""},
      {description = "Disable", data = false, hover = ""}
    },
    default = false
  },
  {
    -- The time interval between when an item is dropped on the ground and when it is cleaned may be 1 to 2 times this value.
    name = "clean_interval",
    label = "Cleaning Interval",
    options = {
      {description = "30s", data = 30},
      {description = "1min", data = 60},
      {description = "2min", data = 120},
      {description = "3min", data = 180},
      {description = "4min", data = 240},
      {description = "5min", data = 300},
      {description = "8min", data = 480},
      {description = "10min", data = 600},
      {description = "15min", data = 900},
      {description = "20min", data = 1200}
    },
    default = 240
  },
  {
    name = "reroll_cd",
    label = "Reroll Cooldown",
    options = {
      {description = "30s", data = 30},
      {description = "1min", data = 60},
      {description = "2min", data = 120},
      {description = "3min", data = 180},
      {description = "4min", data = 240},
      {description = "5min", data = 300},
      {description = "8min", data = 480},
      {description = "10min", data = 600},
      {description = "15min", data = 900},
      {description = "20min", data = 1200},
      {description = "30min", data = 1800},
      {description = "45min", data = 2700},
      {description = "60min", data = 3600}
    },
    default = 600
  },
  {
    name = "language",
    label="Language/Язык/语言/Idioma/언어",
    options={
      {description="English (US)", data="EN", hover="Sets the interface to English (US Date Format)"},
      {description="English (UK)", data="EU", hover="Sets the interface to English (UK Date Format)"},
      {description="Русский", data="RU", hover="Sets the interface to Russian"},
      {description="简体中文", data="ZH", hover="Sets the interface to Simplified Chinese"},
      {description="繁體中文", data="ZT", hover="Sets the interface to Traditional Chinese"},
      {description="Português do Brasil", data="PT", hover="Sets the interface to Brazilian Portuguese"},
      {description="한국어", data="KO", hover="Sets the interface to Korean"}
    },
    default = "EN"
  },
  {
    name = "shard_role",
    label = a and "Shard Role (Multi-World)" or "分片角色（多世界模式）",
    hover = a and "Auto: keeps caves vanilla, detects AFK island automatically. Dedicated multi-world servers can set 'survival' on Master/Caves and 'afk' on the AFK shard."
      or "自动：洞穴保持原版，自动识别挂机岛；混合多世界专服建议主世界/洞穴设为生存分片，挂机分片设为挂机岛。",
    options = {
      {description = a and "Auto (Compatible)" or "自动兼容", data = "auto"},
      {description = a and "AFK Island Shard" or "挂机岛分片", data = "afk"},
      {description = a and "Survival Shard" or "正常生存分片", data = "survival"}
    },
    default = "auto"
  },
  {
    name = "afk_shard_ids",
    label = a and "AFK Shard IDs" or "挂机分片 ID 列表",
    hover = a and "Used when sharing one modoverrides across shards. 'auto' detects preset/single-world; or specify shard IDs (e.g. 2, 3, or edit modoverrides to '3,4')."
      or "多世界共用同一份 modoverrides 时生效。auto 为自动识别；也可指定分片 ID（或手写逗号分隔如 '3,4'）。",
    options = {
      {description = a and "Auto" or "自动识别", data = "auto"},
      {description = "Shard 1 (Master)", data = "1"},
      {description = "Shard 2", data = "2"},
      {description = "Shard 3", data = "3"},
      {description = "Shard 4", data = "4"},
      {description = "Shard 5", data = "5"},
      {description = "Shards 2,3", data = "2,3"},
      {description = "Shards 3,4", data = "3,4"},
      {description = a and "None" or "无（全生存）", data = "none"}
    },
    default = "auto"
  },
  {
    name = "inventory_isolation",
    label = a and "Inventory Isolation" or "跨分片背包隔离",
    hover = a and "Isolated: keeps Survival gear separate from AFK shard gear on migration. Shared: carries inventory across shards."
      or "隔离模式：生存世界与挂机分片背包完全隔离，切入挂机岛自动封存生存装备，返回时原样恢复；共享模式：直接携带背包跨世界。",
    options = {
      {description = a and "Isolated (Safe)" or "隔离背包（推荐）", data = "isolated"},
      {description = a and "Shared" or "共享背包（不隔离）", data = "shared"}
    },
    default = "isolated"
  },
  {
    name = "strip_afk_tools_on_leave",
    label = a and "Strip AFK Tools on Leave" or "离开挂机岛剥离挂机工具",
    hover = a and "Only applies in Shared inventory mode. If enabled, AFK-issued infinite fishing rods and disguise rods are removed when migrating back to Survival."
      or "仅在“共享背包”模式下生效。开启后离开挂机分片返回生存世界时，会剥离挂机岛发放的无限钓竿和变身法杖。",
    options = {
      {description = a and "No (Lenient)" or "否（默认宽松）", data = false},
      {description = a and "Yes (Anti-Exploit)" or "是（防带出）", data = true}
    },
    default = false
  },
  {
    name = "enable_migration_portal",
    label = a and "AFK Migration Portal" or "挂机岛跨世界传送门",
    hover = a and "Automatically spawns a migration portal on the AFK shard when connected to other shards (compatible with Multi-Worlds Selector)."
      or "检测到多世界连接时，在挂机岛自动生成跨世界朋友之门（兼容《多层世界选择器》）。",
    options = {
      {description = a and "Enable" or "启用", data = true},
      {description = a and "Disable" or "禁用", data = false}
    },
    default = true
  },
  {
    name = "keep_multiplayer_portal",
    label = a and "Florid Postern Handling" or "绚丽之门保留策略",
    hover = a and "Auto: keeps Florid Postern on Survival shards and removes it on AFK shards when Migration Portal is active."
      or "自动：生存世界保留绚丽之门，挂机分片移除；也可强制保留。",
    options = {
      {description = a and "Auto" or "自动（仅挂机岛移除）", data = "auto"},
      {description = a and "Always Keep" or "全部保留", data = "always"},
      {description = a and "Remove on AFK" or "挂机岛移除", data = "afk_remove"}
    },
    default = "auto"
  },
  {
    name = "reroll_scope",
    label = a and "Reselect Character Scope" or "重选角色生效范围",
    hover = a and "AFK Only: /afkdespawn and the reselect button only work on AFK shards (recommended for mixed Survival + AFK clusters)."
      or "仅挂机分片：防止在正常生存世界/洞穴战斗中误触或逃课（单世界纯挂机下仍正常可用）。",
    options = {
      {description = a and "AFK Shards Only" or "仅挂机分片", data = "afk_only"},
      {description = a and "All Shards" or "所有分片", data = "all_shards"}
    },
    default = "afk_only"
  },
  {
    name = "global_gift_open",
    label = a and "Open Gifts Anywhere" or "全局免科技开礼物",
    hover = a and "Allow opening skin gifts without a Science Machine on Survival shards too."
      or "在正常生存分片也允许无需科学机器随时开皮肤礼盒。",
    options = {
      {description = a and "Enable" or "启用", data = true},
      {description = a and "AFK Shards Only" or "仅挂机分片", data = false}
    },
    default = true
  }
}
