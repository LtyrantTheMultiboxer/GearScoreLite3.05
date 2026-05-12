
-------------------------------------------------------------------------------
--                            GearScoreLite                                  --
--                             Version 3x06                                   --
--									xLT69x	                           	        --
-------------------------------------------------------------------------------


--Change Log 3x06
--Transmog safety confirmed: GetInventoryItemLink and GetItemInfo always return
--  the real equipped item ID and item level. Warmane transmog is a visual-only
--  layer and cannot affect GearScore calculations.
--Fixed INVTYPE_RANGEDRIGHT Enchantable (bows/guns/crossbows CAN have scopes).
--Fixed INVTYPE_RANGED Enchantable (wands CANNOT be enchanted in WotLK).
--Fixed -1 sentinel return from GetItemScore being added to GearScore total.
--  Unrecognized item types (e.g. tabards) no longer drag down scores.

--Change Log 3x05
--Fixed division by zero when a target has no loaded items.
--Fixed GS_ItemLinkTable being reset on every loop iteration (broke detail view).
--Fixed nil check order in GearScore_GetQuality (was checked after first use).
--Fixed GearScore_GetEnchantInfo crashing on unexpected item link patterns.
--Fixed TempScore and ItemLink leaking as globals in GearScore_GetScore.
--Fixed ItemName/ItemLink leaking as globals in tooltip hook functions.
--Removed always-false PVPScale == 0.75 dead code branch.
--Implemented /gs reset command (was listed in help but never handled).
--Added /gs detail command to toggle per-slot item score detail.
--Fixed .toc title missing | on second color code.
--Removed duplicate keys in GS_Special table.

--Change Log 3x04
--Fixed an error with GS less over 6000.
--GS will now be reduced on un-enchanted items that are enchantable.

------------------------------------------------------------------------------

function GearScore_OnEvent(GS_Nil, GS_EventName, GS_Prefix, GS_AddonMessage, GS_Whisper, GS_Sender)
	if ( GS_EventName == "PLAYER_REGEN_ENABLED" ) then GS_PlayerIsInCombat = false; return; end
	if ( GS_EventName == "PLAYER_REGEN_DISABLED" ) then GS_PlayerIsInCombat = true; return; end
	if ( GS_EventName == "PLAYER_EQUIPMENT_CHANGED" ) then
		local MyGearScore = GearScore_GetScore(UnitName("player"), "player");
		local Red, Blue, Green = GearScore_GetQuality(MyGearScore)
		PersonalGearScore:SetText(MyGearScore); PersonalGearScore:SetTextColor(Red, Green, Blue, 1)
	end
	if ( GS_EventName == "ADDON_LOADED" ) then
		if ( GS_Prefix == "GearScoreLite" ) then
			if not ( GS_Settings ) then GS_Settings = GS_DefaultSettings end
			if not ( GS_Data ) then GS_Data = {}; end
			if not ( GS_Data[GetRealmName()] ) then GS_Data[GetRealmName()] = { ["Players"] = {} }; end
			for i, v in pairs(GS_DefaultSettings) do
				if not ( GS_Settings[i] ) then GS_Settings[i] = GS_DefaultSettings[i]; end
			end
		end
	end
end

-------------------------- Get Score -----------------------------------
-- TRANSMOG NOTE: GetInventoryItemLink returns the link for the ACTUAL equipped
-- item (real item ID, real item level, real enchant ID). Warmane transmog is
-- a server-side visual replacement only and does not alter these values.
-- This function will always score the real gear, never the transmog appearance.
function GearScore_GetScore(Name, Target)
	if ( UnitIsPlayer(Target) ) then
		local PlayerClass, PlayerEnglishClass = UnitClass(Target);
		local GearScore = 0; local ItemCount = 0; local LevelTotal = 0; local TitanGrip = 1

		-- Check for Titan Grip (2H in main hand while offhand is also occupied)
		if ( GetInventoryItemLink(Target, 16) ) and ( GetInventoryItemLink(Target, 17) ) then
			local ItemName, ItemLink, ItemRarity, ItemLevel, ItemMinLevel, ItemType, ItemSubType, ItemStackCount, ItemEquipLoc, ItemTexture = GetItemInfo(GetInventoryItemLink(Target, 16))
			if ( ItemEquipLoc == "INVTYPE_2HWEAPON" ) then TitanGrip = 0.5; end
		end

		-- Score offhand (slot 17) separately so Titan Grip scaling applies correctly
		if ( GetInventoryItemLink(Target, 17) ) then
			local ItemName, ItemLink, ItemRarity, ItemLevel, ItemMinLevel, ItemType, ItemSubType, ItemStackCount, ItemEquipLoc, ItemTexture = GetItemInfo(GetInventoryItemLink(Target, 17))
			if ( ItemEquipLoc == "INVTYPE_2HWEAPON" ) then TitanGrip = 0.5; end
			local TempScore, TempItemLevel = GearScore_GetItemScore(GetInventoryItemLink(Target, 17));
			-- FIX: skip unrecognised item types (sentinel -1) so they don't drag down score
			if ( TempScore >= 0 ) then
				if ( PlayerEnglishClass == "HUNTER" ) then TempScore = TempScore * 0.3164; end
				GearScore = GearScore + TempScore * TitanGrip; ItemCount = ItemCount + 1; LevelTotal = LevelTotal + TempItemLevel
			end
		end

		-- Reset detail table once before the loop (not inside it)
		GS_ItemLinkTable = {}

		for i = 1, 18 do
			if ( i ~= 4 ) and ( i ~= 17 ) then
				local ItemLink = GetInventoryItemLink(Target, i)
				if ( ItemLink ) then
					local ItemName, ItemLink2, ItemRarity, ItemLevel, ItemMinLevel, ItemType, ItemSubType, ItemStackCount, ItemEquipLoc, ItemTexture = GetItemInfo(ItemLink)
					if ( GS_Settings["Detail"] == 1 ) then GS_ItemLinkTable[i] = ItemLink2; end
					local TempScore = GearScore_GetItemScore(ItemLink);
					-- FIX: skip unrecognised item types (sentinel -1) — e.g. tabards, non-gear items
					if ( TempScore >= 0 ) then
						if ( i == 16 ) and ( PlayerEnglishClass == "HUNTER" ) then TempScore = TempScore * 0.3164; end
						if ( i == 18 ) and ( PlayerEnglishClass == "HUNTER" ) then TempScore = TempScore * 5.3224; end
						if ( i == 16 ) then TempScore = TempScore * TitanGrip; end
						GearScore = GearScore + TempScore; ItemCount = ItemCount + 1; LevelTotal = LevelTotal + ItemLevel
					end
				end
			end
		end

		if ( GearScore <= 0 ) and ( Name ~= UnitName("player") ) then
			return 0, 0;
		elseif ( Name == UnitName("player") ) and ( GearScore <= 0 ) then
			GearScore = 0;
		end

		-- Guard against division by zero when a target has no loaded/recognised items
		return floor(GearScore), (ItemCount > 0 and floor(LevelTotal / ItemCount) or 0)
	end
end

-------------------------------------------------------------------------------

function GearScore_GetEnchantInfo(ItemLink, ItemEquipLoc)
	-- Guard against a non-matching pattern returning nil
	local found, _, ItemSubString = string.find(ItemLink, "^|c%x+|H(.+)|h%[.*%]");
	if not ItemSubString then return 1; end

	-- TRANSMOG NOTE: the enchant ID read here is field [3] of the real item link
	-- string (item:ID:ENCHANTID:...). Transmog does not modify this field.
	local ItemSubStringTable = {}
	for v in string.gmatch(ItemSubString, "[^:]+") do tinsert(ItemSubStringTable, v); end

	ItemSubString = ItemSubStringTable[2] .. ":" .. ItemSubStringTable[3]
	local StringStart, StringEnd = string.find(ItemSubString, ":")
	ItemSubString = string.sub(ItemSubString, StringStart + 1)

	if ( ItemSubString == "0" ) and ( GS_ItemTypes[ItemEquipLoc]["Enchantable"] ) then
		local percent = ( floor((-2 * ( GS_ItemTypes[ItemEquipLoc]["SlotMOD"] )) * 100) / 100 );
		return (1 + (percent / 100));
	else
		return 1;
	end
end

------------------------------ Get Item Score ---------------------------------
-- TRANSMOG NOTE: GetItemInfo reads item data (ilvl, rarity, equip location)
-- from the item link's item ID. The item ID is always the real equipped item.
-- Transmog appearance IDs are stored separately and are never exposed via this
-- API in WotLK 3.3.5. It is impossible for this function to score a transmog.
function GearScore_GetItemScore(ItemLink)
	local QualityScale = 1; local PVPScore = 0; local GearScore = 0
	if not ( ItemLink ) then return 0, 0; end
	local ItemName, ItemLink, ItemRarity, ItemLevel, ItemMinLevel, ItemType, ItemSubType, ItemStackCount, ItemEquipLoc, ItemTexture = GetItemInfo(ItemLink)
	local Table = {}; local Scale = 1.8618

	if ( ItemRarity == 5 ) then QualityScale = 1.3; ItemRarity = 4;
	elseif ( ItemRarity == 1 ) then QualityScale = 0.005; ItemRarity = 2
	elseif ( ItemRarity == 0 ) then QualityScale = 0.005; ItemRarity = 2 end
	if ( ItemRarity == 7 ) then ItemRarity = 3; ItemLevel = 187.05; end

	if ( GS_ItemTypes[ItemEquipLoc] ) then
		if ( ItemLevel > 120 ) then Table = GS_Formula["A"]; else Table = GS_Formula["B"]; end
		if ( ItemRarity >= 2 ) and ( ItemRarity <= 4 ) then
			local Red, Green, Blue = GearScore_GetQuality((floor(((ItemLevel - Table[ItemRarity].A) / Table[ItemRarity].B) * 1 * Scale)) * 11.25)
			GearScore = floor(((ItemLevel - Table[ItemRarity].A) / Table[ItemRarity].B) * GS_ItemTypes[ItemEquipLoc].SlotMOD * Scale * QualityScale)
			if ( ItemLevel == 187.05 ) then ItemLevel = 0; end
			if ( GearScore < 0 ) then GearScore = 0; Red, Green, Blue = GearScore_GetQuality(1); end
			local percent = (GearScore_GetEnchantInfo(ItemLink, ItemEquipLoc) or 1)
			GearScore = floor(GearScore * percent)
			return GearScore, ItemLevel, GS_ItemTypes[ItemEquipLoc].ItemSlot, Red, Green, Blue, PVPScore, ItemEquipLoc, percent;
		end
	end
	-- Returns -1 as a sentinel for unrecognised/unscoreable item types.
	-- Callers must check for >= 0 before using the score.
	return -1, ItemLevel, 50, 1, 1, 1, PVPScore, ItemEquipLoc, 1
end

-------------------------------- Get Quality ----------------------------------

function GearScore_GetQuality(ItemScore)
	-- Nil check must come before any use of ItemScore
	if not ( ItemScore ) then return 0, 0, 0, "Trash"; end
	if ( ItemScore > 5999 ) then ItemScore = 5999; end
	for i = 0, 6 do
		if ( ItemScore > i * 1000 ) and ( ItemScore <= ( ( i + 1 ) * 1000 ) ) then
			local Red   = GS_Quality[( i + 1 ) * 1000].Red["A"]   + (((ItemScore - GS_Quality[( i + 1 ) * 1000].Red["B"])   * GS_Quality[( i + 1 ) * 1000].Red["C"])   * GS_Quality[( i + 1 ) * 1000].Red["D"])
			local Blue  = GS_Quality[( i + 1 ) * 1000].Green["A"] + (((ItemScore - GS_Quality[( i + 1 ) * 1000].Green["B"]) * GS_Quality[( i + 1 ) * 1000].Green["C"]) * GS_Quality[( i + 1 ) * 1000].Green["D"])
			local Green = GS_Quality[( i + 1 ) * 1000].Blue["A"]  + (((ItemScore - GS_Quality[( i + 1 ) * 1000].Blue["B"])  * GS_Quality[( i + 1 ) * 1000].Blue["C"])  * GS_Quality[( i + 1 ) * 1000].Blue["D"])
			return Red, Green, Blue, GS_Quality[( i + 1 ) * 1000].Description
		end
	end
	return 0.1, 0.1, 0.1
end

----------------------------- Hook Set Unit -----------------------------------

function GearScore_HookSetUnit(arg1, arg2)
	if ( GS_PlayerIsInCombat ) then return; end
	local Name = GameTooltip:GetUnit()
	local MouseOverGearScore, MouseOverAverage = 0, 0
	if ( CanInspect("mouseover") ) and ( UnitName("mouseover") == Name ) and not ( GS_PlayerIsInCombat ) then
		NotifyInspect("mouseover")
		MouseOverGearScore, MouseOverAverage = GearScore_GetScore(Name, "mouseover");
	end
	if ( MouseOverGearScore ) and ( MouseOverGearScore > 0 ) and ( GS_Settings["Player"] == 1 ) then
		local Red, Blue, Green = GearScore_GetQuality(MouseOverGearScore)
		if ( GS_Settings["Level"] == 1 ) then
			GameTooltip:AddDoubleLine("GearScore: " .. MouseOverGearScore, "(iLevel: " .. MouseOverAverage .. ")", Red, Green, Blue, Red, Green, Blue)
		else
			GameTooltip:AddLine("GearScore: " .. MouseOverGearScore, Red, Green, Blue)
		end
		if ( GS_Settings["Compare"] == 1 ) then
			local MyGearScore = GearScore_GetScore(UnitName("player"), "player");
			local TheirGearScore = MouseOverGearScore
			if ( MyGearScore > TheirGearScore ) then GameTooltip:AddDoubleLine("YourScore: " .. MyGearScore, "(+" .. (MyGearScore - TheirGearScore) .. ")", 0, 1, 0, 0, 1, 0); end
			if ( MyGearScore < TheirGearScore ) then GameTooltip:AddDoubleLine("YourScore: " .. MyGearScore, "(-" .. (TheirGearScore - MyGearScore) .. ")", 1, 0, 0, 1, 0, 0); end
			if ( MyGearScore == TheirGearScore ) then GameTooltip:AddDoubleLine("YourScore: " .. MyGearScore, "(+0)", 0, 1, 1, 0, 1, 1); end
		end
		if ( GS_Settings["Special"] == 1 ) and ( GS_Special[Name] ) then
			GameTooltip:AddLine(GS_Special[GS_Special[Name].Type], 1, 0, 0)
		end
	end
end

function GearScore_SetDetails(tooltip, Name)
	if not ( UnitName("mouseover") ) or ( UnitName("mouseover") ~= Name ) then return; end
	for i = 1, 18 do
		if not ( i == 4 ) then
			local ItemName, ItemLink, ItemRarity, ItemLevel, ItemMinLevel, ItemType, ItemSubType, ItemStackCount, ItemEquipLoc, ItemTexture = GetItemInfo(GS_ItemLinkTable[i])
			if ( ItemLink ) then
				local GearScore, ItemLevel, ItemType, Red, Green, Blue = GearScore_GetItemScore(ItemLink)
				if ( GearScore ) and ( GearScore >= 0 ) and ( i ~= 4 ) then
					local Add = ""
					if ( GS_Settings["Level"] == 1 ) then Add = " (iLevel " .. tostring(ItemLevel) .. ")"; end
					tooltip:AddDoubleLine("[" .. ItemName .. "]", tostring(GearScore) .. Add, GS_Rarity[ItemRarity].Red, GS_Rarity[ItemRarity].Green, GS_Rarity[ItemRarity].Blue, Red, Blue, Green)
				end
			end
		end
	end
end

-------------------------------------------------------------------------------

-- Use local variables in all hook functions to avoid global pollution
function GearScore_HookSetItem()     local ItemName, ItemLink = GameTooltip:GetItem();     GearScore_HookItem(ItemName, ItemLink, GameTooltip); end
function GearScore_HookRefItem()     local ItemName, ItemLink = ItemRefTooltip:GetItem();   GearScore_HookItem(ItemName, ItemLink, ItemRefTooltip); end
function GearScore_HookCompareItem()  local ItemName, ItemLink = ShoppingTooltip1:GetItem(); GearScore_HookItem(ItemName, ItemLink, ShoppingTooltip1); end
function GearScore_HookCompareItem2() local ItemName, ItemLink = ShoppingTooltip2:GetItem(); GearScore_HookItem(ItemName, ItemLink, ShoppingTooltip2); end

function GearScore_HookItem(ItemName, ItemLink, Tooltip)
	if ( GS_PlayerIsInCombat ) then return; end
	local PlayerClass, PlayerEnglishClass = UnitClass("player");
	if not ( IsEquippableItem(ItemLink) ) then return; end
	local ItemScore, ItemLevel, EquipLoc, Red, Green, Blue, PVPScore, ItemEquipLoc, enchantPercent = GearScore_GetItemScore(ItemLink);
	if ( ItemScore >= 0 ) then
		if ( GS_Settings["Item"] == 1 ) then
			if ( ItemLevel ) and ( GS_Settings["Level"] == 1 ) then
				Tooltip:AddDoubleLine("GearScore: " .. ItemScore, "(iLevel " .. ItemLevel .. ")", Red, Blue, Green, Red, Blue, Green);
				if ( PlayerEnglishClass == "HUNTER" ) then
					if ( ItemEquipLoc == "INVTYPE_RANGEDRIGHT" ) or ( ItemEquipLoc == "INVTYPE_RANGED" ) then
						Tooltip:AddLine("HunterScore: " .. floor(ItemScore * 5.3224), Red, Blue, Green)
					end
					if ( ItemEquipLoc == "INVTYPE_2HWEAPON" ) or ( ItemEquipLoc == "INVTYPE_WEAPONMAINHAND" ) or ( ItemEquipLoc == "INVTYPE_WEAPONOFFHAND" ) or ( ItemEquipLoc == "INVTYPE_WEAPON" ) or ( ItemEquipLoc == "INVTYPE_HOLDABLE" ) then
						Tooltip:AddLine("HunterScore: " .. floor(ItemScore * 0.3164), Red, Blue, Green)
					end
				end
			else
				Tooltip:AddLine("GearScore: " .. ItemScore, Red, Blue, Green)
				if ( PlayerEnglishClass == "HUNTER" ) then
					if ( ItemEquipLoc == "INVTYPE_RANGEDRIGHT" ) or ( ItemEquipLoc == "INVTYPE_RANGED" ) then
						Tooltip:AddLine("HunterScore: " .. floor(ItemScore * 5.3224), Red, Blue, Green)
					end
					if ( ItemEquipLoc == "INVTYPE_2HWEAPON" ) or ( ItemEquipLoc == "INVTYPE_WEAPONMAINHAND" ) or ( ItemEquipLoc == "INVTYPE_WEAPONOFFHAND" ) or ( ItemEquipLoc == "INVTYPE_WEAPON" ) or ( ItemEquipLoc == "INVTYPE_HOLDABLE" ) then
						Tooltip:AddLine("HunterScore: " .. floor(ItemScore * 0.3164), Red, Blue, Green)
					end
				end
			end
		end
	else
		if ( GS_Settings["Level"] == 1 ) and ( ItemLevel ) then
			Tooltip:AddLine("iLevel " .. ItemLevel)
		end
	end
end

function GearScore_OnEnter(Name, ItemSlot, Argument)
	if ( UnitName("target") ) then NotifyInspect("target"); GS_LastNotified = UnitName("target"); end
	local OriginalOnEnter = GearScore_Original_SetInventoryItem(Name, ItemSlot, Argument); return OriginalOnEnter
end

function MyPaperDoll()
	if ( GS_PlayerIsInCombat ) then return; end
	local MyGearScore = GearScore_GetScore(UnitName("player"), "player");
	local Red, Blue, Green = GearScore_GetQuality(MyGearScore)
	PersonalGearScore:SetText(MyGearScore); PersonalGearScore:SetTextColor(Red, Green, Blue, 1)
end

----------------------------- Slash Commands ----------------------------------

function GS_MANSET(Command)
	local cmd = strlower(Command)
	if ( cmd == "" ) or ( cmd == "options" ) or ( cmd == "option" ) or ( cmd == "help" ) then
		for i, v in ipairs(GS_CommandList) do print(v); end
		return
	end
	if ( cmd == "show" ) or ( cmd == "player" ) then
		GS_Settings["Player"] = GS_ShowSwitch[GS_Settings["Player"]]
		if ( GS_Settings["Player"] == 1 ) or ( GS_Settings["Player"] == 2 ) then print("Player Scores: On"); else print("Player Scores: Off"); end
		return
	end
	if ( cmd == "item" ) then
		GS_Settings["Item"] = GS_ItemSwitch[GS_Settings["Item"]]
		if ( GS_Settings["Item"] == 1 ) or ( GS_Settings["Item"] == 3 ) then print("Item Scores: On"); else print("Item Scores: Off"); end
		return
	end
	if ( cmd == "level" ) then
		GS_Settings["Level"] = GS_Settings["Level"] * -1
		if ( GS_Settings["Level"] == 1 ) then print("Item Levels: On"); else print("Item Levels: Off"); end
		return
	end
	if ( cmd == "compare" ) then
		GS_Settings["Compare"] = GS_Settings["Compare"] * -1
		if ( GS_Settings["Compare"] == 1 ) then print("Comparisons: On"); else print("Comparisons: Off"); end
		return
	end
	if ( cmd == "detail" ) then
		GS_Settings["Detail"] = GS_Settings["Detail"] * -1
		if ( GS_Settings["Detail"] == 1 ) then print("Item Detail: On"); else print("Item Detail: Off"); end
		return
	end
	if ( cmd == "reset" ) then
		for i, v in pairs(GS_DefaultSettings) do GS_Settings[i] = v; end
		print("GearScore: Settings reset to defaults.")
		return
	end
	print("GearScore: Unknown Command. Type '/gs' for a list of options")
end

------------------------ GUI SETUP --------------------------------------------

local f = CreateFrame("Frame", "GearScore", UIParent);
f:SetScript("OnEvent", GearScore_OnEvent);
f:RegisterEvent("PLAYER_EQUIPMENT_CHANGED");
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:RegisterEvent("PLAYER_REGEN_DISABLED")
GameTooltip:HookScript("OnTooltipSetUnit", GearScore_HookSetUnit)
GameTooltip:HookScript("OnTooltipSetItem", GearScore_HookSetItem)
ShoppingTooltip1:HookScript("OnTooltipSetItem", GearScore_HookCompareItem)
ShoppingTooltip2:HookScript("OnTooltipSetItem", GearScore_HookCompareItem2)
ItemRefTooltip:HookScript("OnTooltipSetItem", GearScore_HookRefItem)
PaperDollFrame:HookScript("OnShow", MyPaperDoll)
PaperDollFrame:CreateFontString("PersonalGearScore")

PersonalGearScore:SetFont("Fonts\\FRIZQT__.TTF", 10)
PersonalGearScore:SetText("GS: 0")
PersonalGearScore:SetPoint("BOTTOMLEFT", PaperDollFrame, "TOPLEFT", 72, -253)
PersonalGearScore:Show()
PaperDollFrame:CreateFontString("GearScore2")
GearScore2:SetFont("Fonts\\FRIZQT__.TTF", 10)
GearScore2:SetText("GearScore")
GearScore2:SetPoint("BOTTOMLEFT", PaperDollFrame, "TOPLEFT", 72, -265)
GearScore2:Show()
GearScore_Original_SetInventoryItem = GameTooltip.SetInventoryItem
GameTooltip.SetInventoryItem = GearScore_OnEnter

SlashCmdList["MY2SCRIPT"] = GS_MANSET
SLASH_MY2SCRIPT1 = "/gset"
SLASH_MY2SCRIPT2 = "/gs"
SLASH_MY2SCRIPT3 = "/gearscore"
