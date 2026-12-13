--Drops Reset Countdown Steam Workshop Page: https://steamcommunity.com/sharedfiles/filedetails/?id=1688661034
--Website Version: https://dst-skins-checklist.firebaseapp.com/drops
--Created by Instant Noodles: https://steamcommunity.com/id/instant-noodles
--This mod may not be copied, altered, or reproduced in any way without the explicit and prior permission of the author

local DropsFunc = require("super_afk_drops_func")
local Image = require("widgets/image")
local Text = require("widgets/text")
local UIAnim = require("widgets/uianim")
local Widget = require("widgets/widget")

local locScale = DropsFunc.locScale

local boxW, boxH = 600, 400
local font = NUMBERFONT

local DropsPreviewWidget = Class(Widget, function(self, options)
  Widget._ctor(self, "DropsPreviewWidget")
  self.root = self:AddChild(Widget("root"))

  self._lang = options.language
  self._imagebackupbool = false
  self._fallbackfailed = {}
  self._ismainscreen = nil
  self._missingprefabs = {}

  local lang = self._lang

  self.box = self.root:AddChild(Image("images/ui.xml", "black.tex"))
  self.box:SetTint(1, 1, 1, 0.75)
  self.box:SetSize(boxW / 3.5, boxH)

  self.name = self.box:AddChild(Text(font, locScale(20, lang), ""))
  self.name:SetPosition(0, boxH / 2 - 40)

  self.hr = self.box:AddChild(Image("images/ui.xml", "white.tex"))
  self.hr:SetTint(1, 1, 1, 0.5)
  self.hr:SetSize(boxW / 4, 1)
  self.hr:SetPosition(0, boxH / 2 - 55)

  self.rarity = self.box:AddChild(Text(font, locScale(20, lang), ""))
  self.rarity:SetPosition(0, boxH / 2 - 70)

  self.image = self.box:AddChild(UIAnim())
  self.image:SetPosition(0, 50)
  self.image:GetAnimState():SetBuild("frames_comp")
  self.image:GetAnimState():SetBank("frames_comp")
  self.image:GetAnimState():Hide("NEW")
  self.image:GetAnimState():PlayAnimation("idle_on", true)

  self.imagebackup = self.box:AddChild(Image("images/ui.xml", "1percent_clickbox.tex"))
  self.imagebackup:SetPosition(0, 50)
  self.imagebackup:SetSize(self.image:GetBoundingBoxSize())
  self.imagebackup:SetScale(1.25)

  self.description = self.box:AddChild(Text(font, locScale(16, lang), ""))
  self.description:SetPosition(0, -60)

  self.hr2 = self.box:AddChild(Image("images/ui.xml", "white.tex"))
  self.hr2:SetTint(1, 1, 1, 0.5)
  self.hr2:SetSize(boxW / 4, 1)
  self.hr2:SetPosition(0, -boxH / 2 + 55)

  self.prefabname = self.box:AddChild(Text(font, locScale(14, lang), ""))
  self.prefabname:SetPosition(0, -boxH / 2 + 40)
end)

function DropsPreviewWidget:SetSkin(prefab)
  if prefab == nil or prefab == "" then
    return
  end

  local lang = self._lang
  local skin = STRINGS.SKIN_NAMES[prefab] or prefab
  local rari_key = GetRarityForItem(prefab)
  local rari = (rari_key ~= nil and STRINGS.UI.RARITY[rari_key]) or ""
  local desc = STRINGS.SKIN_DESCRIPTIONS[prefab] or ""
  local build = GetBuildForItem(prefab)

  if self._ismainscreen == nil then
    local screen = TheFrontEnd and TheFrontEnd:GetActiveScreen()
    self._ismainscreen = screen ~= nil and screen.name == "MultiplayerMainScreen" or false
  end

  if self._ismainscreen and self._missingprefabs[build] == nil then
    if string.sub(prefab, -5) == "_none" and string.sub(build, -6) == "_build" then
      local missingprefab = Prefabs[prefab] ~= nil and Prefabs[prefab]["base_prefab"] or string.gsub(build, "(.+)_build$", "%1")
      self._missingprefabs[build] = true

      if PrefabExists(missingprefab) and TheSim then
        TheSim:LoadPrefabs({missingprefab})
        print("[Drops Reset Countdown] Loaded missing texture for " .. skin .. " (" .. prefab .. ") from " .. missingprefab .. " (" .. build .. ")")
      else
        print("[Drops Reset Countdown] Could not find missing texture for " .. skin .. " (" .. prefab .. ") from " .. missingprefab .. " (" .. build .. ")")
      end
    else
      self._missingprefabs[build] = false
    end
  end

  if (skin:len() >= 25) then
    self.name:SetAutoSizingString(skin, boxW / 3.5 - 10, false)
  else
    self.name:SetString(skin)
    self.name:SetSize(locScale(20, lang))
  end

  if (rari:len() >= 25) then
    self.rarity:SetAutoSizingString(rari, boxW / 3.5 - 10, false)
  else
    self.rarity:SetString(rari)
    self.rarity:SetSize(locScale(20, lang))
  end
  self.rarity:SetColour(GetColorForItem(prefab))

  self.description:SetMultilineTruncatedString(desc, 6, boxW / 3.5 - 10, 40, true, false)
  self.prefabname:SetAutoSizingString(prefab, boxW / 3.5 - 10, false)

  self.image:GetAnimState():OverrideSkinSymbol("SWAP_ICON", build, "SWAP_ICON")
  self.image:GetAnimState():OverrideSymbol("SWAP_frameBG", "frame_BG", GetFrameSymbolForRarity(rari_key))

  if self._imagebackupbool then
    self.imagebackup:SetTexture("images/ui.xml", "1percent_clickbox.tex")
    self._imagebackupbool = false

    if self.imagebackup.layers then
      for _, v in ipairs(self.imagebackup.layers) do
        v:Kill()
      end
      self.imagebackup.layers = nil
    end
  end

  if desc == "n/a" or skin == "n/a" or (HIDE_SKIN_DECORATIONS[prefab] and ITEM_DISPLAY_BLACKLIST[prefab]) then
    local image = GetSkinInvIconName(prefab)
    local prefab_constr = string.gsub(prefab, "^(.+_)(.+)", "%1constr_%2")
    local image_constr = GetSkinInvIconName(prefab_constr)

    if GetInventoryItemAtlas(prefab .. ".tex", true) ~= nil then
      self.imagebackup:SetTexture(resolvefilepath(GetInventoryItemAtlas(image .. ".tex")), image .. ".tex")
      self._imagebackupbool = true
    elseif GetInventoryItemAtlas(prefab_constr .. ".tex", true) ~= nil then
      self.imagebackup:SetTexture(resolvefilepath(GetInventoryItemAtlas(image_constr .. ".tex")), image_constr .. ".tex")
      self._imagebackupbool = true
    elseif self._fallbackfailed[prefab] == nil then
      local missingprefab = Prefabs and Prefabs[prefab] and Prefabs[prefab]["base_prefab"] or nil
      local recipe = missingprefab and GetValidRecipe(missingprefab) or nil
      local unlockableskins = TheInventory:GetUnlockableItems()
      local skin_custom = unlockableskins and unlockableskins[prefab] ~= nil and unlockableskins[prefab]["skin_custom"] or nil
      local layers = recipe and recipe.layeredimagefn ~= nil and recipe.layeredimagefn(prefab, skin_custom) or nil

      if layers and #layers > 0 then
        if self._ismainscreen and self._missingprefabs[missingprefab] == nil then
          if PrefabExists(missingprefab) and TheSim then
            TheSim:LoadPrefabs({missingprefab})
            print("[Drops Reset Countdown] Loaded missing texture for " .. skin .. " (" .. prefab .. ") from " .. missingprefab .. " (" .. build .. ")")
          else
            print("[Drops Reset Countdown] Could not find missing texture for " .. skin .. " (" .. prefab .. ") from " .. missingprefab .. " (" .. build .. ")")
          end
          self._missingprefabs[missingprefab] = true
        end

        local row = layers[1]
        self.imagebackup:SetTexture(row["atlas"] or resolvefilepath(GetInventoryItemAtlas(row["image"])), row["image"])

        local j = 1

        if #layers > 1 then
          self.imagebackup.layers = self.imagebackup.layers or {}

          for i = 2, #layers do
            row = layers[i]
            local layer = self.imagebackup.layers[j]

            if layer then
              layer:SetTexture(row["atlas"] or resolvefilepath(GetInventoryItemAtlas(row["image"])), row["image"])
            else
              layer = self.imagebackup:AddChild(Image(row["atlas"] or resolvefilepath(GetInventoryItemAtlas(row["image"])), row["image"]))
              self.imagebackup.layers[j] = layer
            end

            if row.offset then
              layer:SetPosition(row["offset"])
            else
              layer:SetPosition(0, 0)
            end

            j = j + 1
          end
        end

        if self.imagebackup.layers then
          for i = j, #self.imagebackup.layers do
            self.imagebackup.layers[i]:Kill()
            self.imagebackup.layers[i] = nil
          end
        end
        self._imagebackupbool = true
      else
        self._fallbackfailed[prefab] = true
        print("[Drops Reset Countdown] Fallback image for " .. skin .. " (" .. prefab .. ") not found")
      end
    end
  end
end

return DropsPreviewWidget
