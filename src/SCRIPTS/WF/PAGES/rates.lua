--wf.showMemoryUsage(">>>>> PAGE LOAD <<<<<<")
local template = wf.executeScript(wf.radio.template)
--wf.showMemoryUsage("after template")
local mspStatus = wf.useApi("mspStatus")
--wf.showMemoryUsage("after mspStatus")
local margin = template.margin
local indent = template.indent
local lineSpacing = template.lineSpacing
local tableSpacing = template.tableSpacing
local sp = template.listSpacing.field
template = nil
local yMinLim = wf.radio.yMinLimit
local narrow = LCD_W < 300
local x = margin
local y = yMinLim - lineSpacing
local function incY(val) y = y + val return y end
local labels = {}
local fields = {}
local rcTuning = wf.useApi("mspRcTuning").getDefaults()
local baseMode = wf.useApi("mspBaseModeConfig").getDefaults()
local modeRanges = wf.useApi("mspModeRanges")
--wf.showMemoryUsage("after getDefaults")
collectgarbage()
local editing = false
local profileAdjustmentTS = nil
local profileFieldIndex = nil
local destFieldIndex = nil
local fullStickFields = {}
local baseModeSupported = nil
local modeState = { ranges = {}, extras = {} }

local startEditing = function(field, page)
    editing = true
end

local endRateEditing = function(field, page)
    wf.useApi("mspSetProfile").setRateProfile(field.data.value, function() wf.reloadPage() end, nil)
end

local function copyProfile(field, page)
    local currentField = page.fields[profileFieldIndex]
    local destField = page.fields[destFieldIndex]
    if not currentField or not destField then return end
    local source = currentField.data.value
    local dest = destField.data.value
    if source == nil or dest == nil or source == dest then return end

    local mspCopyProfile = {
        command = 183, -- MSP_COPY_PROFILE
        payload = { 1, dest, source } -- 1 = copy rates
    }

    wf.mspQueue:add(mspCopyProfile)
    wf.settingsSaved(true, false)
end

local function onRateChange(index)
    return function(field, valueOrPage)
        -- LVGL calls change before storing the new value; LCD calls it after.
        if type(valueOrPage) == "number" then
            field.data.value = valueOrPage
        end
        local full = fullStickFields[index]
        if full then
            full.data.value = (field.data.value or 0) * 5
        end
    end
end

local function buildForm()
    --wf.showMemoryUsage("before buildform")
    y = yMinLim - lineSpacing
    x = margin
    labels = {}
    fields = {}
    fullStickFields = {}

    fields[#fields + 1] = { t = "Current rate profile", x = x, y = incY(lineSpacing), sp = x + sp * 1.17, data = { value = rcTuning.currentRateProfile, min = 0, max = 5, table = { [0] = "1", "2", "3", "4", "5", "6" } }, preEdit = startEditing, postEdit = endRateEditing }
    profileFieldIndex = #fields
    fields[#fields + 1] = { t = "Destination profile", x = x, y = incY(lineSpacing), sp = x + sp * 1.17, data = { value = rcTuning.destRateProfile, min = 0, max = 5, table = { [0] = "1", "2", "3", "4", "5", "6" } } }
    destFieldIndex = #fields
    fields[#fields + 1] = { t = "[Copy Current to Dest]", x = x + indent, y = incY(lineSpacing), preEdit = copyProfile }

    incY(lineSpacing * 0.5)
    local labelX = margin
    local colSpacing = tableSpacing.col
    local firstColX = narrow and (margin + colSpacing) or (margin + colSpacing * 1.8)
    local colX = { firstColX, firstColX + colSpacing, firstColX + colSpacing * 2 }

    local headerY = incY(tableSpacing.header)
    labels[#labels + 1] = { t = "Roll",  x = colX[1], y = headerY }
    labels[#labels + 1] = { t = "Pitch", x = colX[2], y = headerY }
    labels[#labels + 1] = { t = "Yaw",   x = colX[3], y = headerY }

    if baseModeSupported ~= false then
        local rowY = incY(tableSpacing.row)
        labels[#labels + 1] = { t = "Throw", x = labelX, y = rowY }
        fields[#fields + 1] = { x = colX[1], y = rowY, data = baseMode.roll_throw }
        fields[#fields + 1] = { x = colX[2], y = rowY, data = baseMode.pitch_throw }
        fields[#fields + 1] = { x = colX[3], y = rowY, data = baseMode.yaw_throw }
    end

    if modeRanges.rateInUse(baseMode, baseModeSupported, modeState) then
        local rowY = incY(tableSpacing.row)
        labels[#labels + 1] = { t = "Rate", x = labelX, y = rowY }
        fields[#fields + 1] = { x = colX[1], y = rowY, data = rcTuning.roll_rcRates, change = onRateChange(1) }
        fields[#fields + 1] = { x = colX[2], y = rowY, data = rcTuning.pitch_rcRates, change = onRateChange(2) }
        fields[#fields + 1] = { x = colX[3], y = rowY, data = rcTuning.yaw_rcRates, change = onRateChange(3) }

        local fullY = incY(tableSpacing.row)
        if narrow then
            labels[#labels + 1] = { t = wf.units.degreesPerSecond, x = labelX, y = fullY }
        else
            labels[#labels + 1] = { t = "Full stick", x = labelX, y = fullY }
        end
        local rateFields = { rcTuning.roll_rcRates, rcTuning.pitch_rcRates, rcTuning.yaw_rcRates }
        for i = 1, 3 do
            local data = { value = (rateFields[i].value or 0) * 5 }
            if not narrow then data.unit = wf.units.degreesPerSecond end
            local fullField = { x = colX[i], y = fullY, data = data, readOnly = true }
            fields[#fields + 1] = fullField
            fullStickFields[i] = fullField
        end
    end

    local rowY = incY(tableSpacing.row)
    labels[#labels + 1] = { t = "Expo", x = labelX, y = rowY }
    fields[#fields + 1] = { x = colX[1], y = rowY, data = rcTuning.roll_rcExpo }
    fields[#fields + 1] = { x = colX[2], y = rowY, data = rcTuning.pitch_rcExpo }
    fields[#fields + 1] = { x = colX[3], y = rowY, data = rcTuning.yaw_rcExpo }
    --wf.showMemoryUsage("after buildform")
end

buildForm()

local function rebuildForm(page)
    labels = nil
    fields = nil
    page.labels = nil
    page.fields = nil
    collectgarbage()
    buildForm()
    page.labels = labels
    page.fields = fields
end

local function finishPage(page)
    rebuildForm(page)
    wf.onPageReady(page)
end

local function receivedModes(page, data)
    modeState = data or { ranges = {}, extras = {} }
    finishPage(page)
end

local function onModesError(page)
    modeState = { ranges = {}, extras = {} }
    finishPage(page)
end

local function readModes(page)
    modeRanges.read(receivedModes, page, onModesError)
end

local function receivedBaseMode(page)
    baseModeSupported = true
    readModes(page)
end

local function onBaseModeUnsupported(page)
    baseModeSupported = false
    readModes(page)
end

local function receivedRcTuning(page)
    wf.useApi("mspBaseModeConfig").read(receivedBaseMode, page, baseMode, onBaseModeUnsupported)
end

return {
    read = function(self)
        self.isReady = false
        baseModeSupported = nil
        modeState = { ranges = {}, extras = {} }
        mspStatus.getStatus(self.onProcessedMspStatus, self)
        wf.useApi("mspRcTuning").read(receivedRcTuning, self, rcTuning)
    end,
    write = function(self)
        local function writeRcTuning()
            if rcTuning.roll_rcRates.value then
                wf.useApi("mspRcTuning").write(rcTuning)
                wf.settingsSaved(true, false)
            end
        end
        if baseModeSupported and baseMode.roll_throw.value then
            wf.useApi("mspBaseModeConfig").write(baseMode, writeRcTuning, nil,
                function()
                    wf.settingsSaved(false, false)
                    wf.showMessage("Save error", "Disarm to save.\nNothing was saved.")
                end)
        else
            writeRcTuning()
        end
    end,
    title       = "Rates",
    labels      = labels,
    fields      = fields,

    timer = function(self)
        if profileAdjustmentTS and wf.clock() - profileAdjustmentTS > 0.35 then
            wf.reloadPage()
        elseif wf.mspQueue:isProcessed() and not editing then
            mspStatus.getStatus(self.onProcessedMspStatus, self)
        end
    end,

    onProcessedMspStatus = function(self, status)
        local currentField = self.fields and self.fields[profileFieldIndex]
        if currentField and currentField.data.value ~= status.rateProfile and not editing then
            if currentField.data.value ~= nil then
                profileAdjustmentTS = wf.clock()
            end
            currentField.data.value = status.rateProfile
            rcTuning.currentRateProfile = status.rateProfile
        end
        local destField = self.fields and self.fields[destFieldIndex]
        if destField and destField.data.value == nil then
            local dest
            if status.rateProfile < 5 then
                dest = status.rateProfile + 1
            else
                dest = 4
            end
            destField.data.value = dest
            rcTuning.destRateProfile = dest
        end
        wf.lcdNeedsInvalidate = true
    end,
}
