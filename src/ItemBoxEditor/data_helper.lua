local state = require("ItemBoxEditor.state")
local coreApi = require("ItemBoxEditor.utils")
local i18n = require("ItemBoxEditor.i18n")
local config = require("ItemBoxEditor.config")

local M = {}

local function getItemDataCData(runtimeId)
    if state.itemDef ~= nil then
        local dataFunc = state.itemDef:get_method("Data(app.ItemDef.ID)")
        if dataFunc ~= nil then
            local cData = dataFunc(nil, runtimeId)
            if cData ~= nil then
                return {
                    runtimeId = runtimeId,
                    fixedId = cData:get_field("_ItemId"),
                    nameGuid = cData:get_field("_RawName"),
                    sortId = cData:get_field("_SortId"),
                    rareFixedId = cData:get_field("_Rare"),
                    typeFixedId = cData:get_field("_Type"),
                    isFix = cData:get_field("_Fix"),
                    isShikyu = cData:get_field("_Shikyu"),
                    isInfinit = cData:get_field("_Infinit"),
                    isHeal = cData:get_field("_Heal"),
                    isBattle = cData:get_field("_Battle"),
                    isSpecial = cData:get_field("_Special"),
                    isForMoney = cData:get_field("_ForMoney"),
                    isOutBox = cData:get_field("_OutBox")
                }
            end
        end
    end
    return nil
end

local function getItemName(nameGuid)
    local itemName = tostring(i18n.getTextLanguage(nameGuid))
    -- check if "Reject" keyword in name
    for _, keyword in ipairs(config.IGNORED_KEYWORDS) do
        if string.find(itemName, keyword) then
            return nil
        end
    end
    return itemName
end

local function isEditableItem(itemCData)
    return not itemCData.isFix and not itemCData.isInfinit and not itemCData.isOutBox
end

local function matchesTypeFilter(item)
    local filter = state.currentSelectedFilterTypeIdx
    if filter == 1 then
        return true
    elseif filter == 2 then
        return item.typeFixedId == 0 and item.isHeal
    elseif filter == 3 then
        return item.typeFixedId == 0 and item.isBattle
    elseif filter == 4 then
        return item.typeFixedId == 0
    elseif filter == 5 then
        return item.typeFixedId == 2
    elseif filter == 6 then
        return item.typeFixedId == 3
    elseif filter == 7 then
        return item.typeFixedId == 5
    elseif filter == 8 then
        return item.typeFixedId == 2 and item.isForMoney
    end
    return false
end

local function matchesRareFilter(item)
    if state.currentSelectedRareIdx == 1 then
        return true
    end
    for i = 1, state.currentSelectedRareIdx - 1 do
        if item.rareFixedId == state.rareEnum.values[i] then
            return true
        end
    end
    return false
end

function M.initBaseItemList()
    if state.itemEnum ~= nil and state.itemDef ~= nil then
        state.baseItemList = {}
        for _, runtimeId in ipairs(state.itemEnum.values) do
            local itemCData = getItemDataCData(runtimeId)
            if itemCData ~= nil and isEditableItem(itemCData) then
                local itemName = getItemName(itemCData.nameGuid)
                if itemName ~= nil and itemName ~= "" then
                    itemCData.name = itemName
                    state.baseItemList[itemCData.fixedId] = itemCData
                end
            end
        end
    else
        state.baseItemList = nil
        coreApi.log("Error: app.ItemDef.ID or app.ItemDef is not found")
    end
end

function M.isInBaseListInfo(itemObj, searchKeyword)
    searchKeyword = string.lower(tostring(searchKeyword) or "")
    if searchKeyword == "" then
        return true
    end

    local runtimeId = tostring(itemObj.runtimeId)
    local name = string.lower(tostring(itemObj.name))
    if string.find(runtimeId, searchKeyword, 1, true) or
        string.find(name, searchKeyword, 1, true) then
        return true
    end

    return false
end

local function readItemBoxCounts()
    if state.cItemParam == nil then
        coreApi.log("Error: cItemParam is not found")
        return nil
    end
    local itemBox = state.cItemParam:get_field("_BoxItem")
    if itemBox == nil then
        coreApi.log("Error: cItemWork[] is not found")
        return nil
    end

    local counts = {}
    -- C# arrays start at index 0.
    for idx = 0, #itemBox - 1 do
        local cItemWork = itemBox[idx]
        counts[cItemWork:get_field("ItemIdFixed")] = cItemWork:get_field("Num")
    end
    return counts
end

function M.selectItemComboIndex(index)
    state.currentSelectedItemIdx = state.itemCombo.cData[index] and index or 0
    state.currentInputItemNewNum = state.itemCombo.itemNum[state.currentSelectedItemIdx] or 0
end

local function updateItemCombo(counts, preferredFixedId)
    local selectedItem = state.itemCombo.cData[state.currentSelectedItemIdx]
    local selectedFixedId = preferredFixedId or (selectedItem and selectedItem.fixedId)
    local combo = {
        displayText = {},
        itemNum = {},
        cData = {}
    }
    local selectedIndex = 1
    if counts ~= nil and state.baseItemList ~= nil then
        for fixedId, item in pairs(state.baseItemList) do
            if matchesTypeFilter(item) and matchesRareFilter(item) and
                M.isInBaseListInfo(item, state.mainWindowSearchText)
            then
                local num = counts[fixedId] or 0
                local displayText = item.name .. " - " .. num .. "##itemCombo_" .. tostring(fixedId)
                table.insert(combo.displayText, displayText)
                table.insert(combo.itemNum, num)
                table.insert(combo.cData, item)
                if fixedId == selectedFixedId then
                    selectedIndex = #combo.cData
                end
            end
        end
    end
    state.itemCombo = combo
    M.selectItemComboIndex(selectedIndex)
end

function M.getItemBoxInfo()
    updateItemCombo(readItemBoxCounts())
end

function M.selectItemFromTable(item)
    if not matchesTypeFilter(item) then
        state.currentSelectedFilterTypeIdx = 1
    end
    if not matchesRareFilter(item) then
        state.currentSelectedRareIdx = 1
    end
    if not M.isInBaseListInfo(item, state.mainWindowSearchText) then
        state.mainWindowSearchText = ""
    end
    updateItemCombo(readItemBoxCounts(), item.fixedId)
end

function M.loadUserConfigJson(jsonPath)
    if json ~= nil then
        local jsonFile = json.load_file(jsonPath)
        if jsonFile then
            state.userConfig.mainWindowOpen = jsonFile.mainWindowOpen
            state.userConfig.itemWindowOpen = jsonFile.itemWindowOpen
            state.userConfig.aboutWindowOpen = jsonFile.aboutWindowOpen
        else
            json.dump_file(jsonPath, state.userConfig)
        end
    else
        coreApi.log("Error: Cannot load json lib")
    end
end

function M.saveUserConfigJson(jsonPath)
    if json ~= nil then
        json.dump_file(jsonPath, state.userConfig)
    else
        coreApi.log("Error: Cannot load json lib")
    end
end

function M.getMoneyAndPts()
    if state.cBasicParam ~= nil then
        state.currentMoney = state.cBasicParam:call("getMoney()")
        state.currentPts = state.cBasicParam:call("getPoint()")
        state.syncMoneyStr = nil
        state.syncPtsStr = nil
    else
        coreApi.log("Error: cBasicParam is not found")
    end
end

function M.changeItemNum(item, targetNum)
    local counts = readItemBoxCounts()
    if counts == nil then
        updateItemCombo(nil)
        return
    end

    local changedNumDiff = targetNum - (counts[item.fixedId] or 0)
    if changedNumDiff == 0 then
        updateItemCombo(counts)
        return
    end
    state.cItemParam:call("changeItemBoxNum(app.ItemDef.ID, System.Int16)", item.runtimeId, changedNumDiff)
    M.getItemBoxInfo()
end

-- mode: 1 = money, 2 = pts
function M.changeMoneyAndPts(mode, changedDiff)
    if state.cBasicParam ~= nil and state.payMoneyFunc ~= nil and state.payPtsFunc ~= nil then
        if mode == 1 then
            coreApi.log("Money changed diff = " .. tostring(changedDiff))
            if changedDiff >= 0 then
                coreApi.executeUserCmd(function()
                    state.cBasicParam:call("addMoney(System.Int32, System.Boolean)", math.abs(changedDiff), false)
                    M.getMoneyAndPts()
                end)
            else
                coreApi.executeUserCmd(function()
                    state.payMoneyFunc(nil, math.abs(changedDiff))
                    M.getMoneyAndPts()
                end)
            end
        elseif mode == 2 then
            coreApi.log("PTS changed diff = " .. tostring(changedDiff))
            if changedDiff >= 0 then
                coreApi.executeUserCmd(function()
                    state.cBasicParam:call("addPoint(System.Int32, System.Boolean)", math.abs(changedDiff), false)
                    M.getMoneyAndPts()
                end)
            else
                coreApi.executeUserCmd(function()
                    state.payPointFunc(nil, math.abs(changedDiff))
                    M.getMoneyAndPts()
                end)
            end
        end
    else
        coreApi.log("Error: cItemParam/payMoneyFunc/payPtsFunc is not found")
    end
end

function M.resetHunterName(newHunterName)
    if state.cBasicParam ~= nil then
        coreApi.executeUserCmd(function()
            state.cBasicParam:call("setHunterName(System.String)", newHunterName)
        end)
    else
        coreApi.log("Error: cBasicParam is not found")
    end
end

function M.resetOtomoName(newOtomoName)
    if state.cBasicParam ~= nil then
        coreApi.executeUserCmd(function()
            state.cBasicParam:call("setOtomoName(System.String)", newOtomoName)
        end)
    else
        coreApi.log("Error: cBasicParam is not found")
    end
end

return M
