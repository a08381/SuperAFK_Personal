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
  }
}
