-- Read-only MODE_RANGES + MODE_RANGES_EXTRA, and the rateInUse() rule that
-- decides whether the RATE settings (box 66) can be flown.
--
-- Same rule as the Configurator's Rates tab and the Ethos suite: RATE is in
-- use when the base mode's rate_default is on, when the FC reports RATE as
-- the mode currently flown (base-mode status bit 0), or when Modes has a
-- non-empty RATE range, directly or linked to another mode.

local RATE_BOX_ID = 66

local function parseModeRanges(buf)
    local ranges = {}
    buf.offset = 1
    local total = #buf
    while (buf.offset or 1) + 3 <= total do
        local id = wf.mspHelper.readU8(buf)
        local auxChannelIndex = wf.mspHelper.readU8(buf)
        local startStep = wf.mspHelper.readS8(buf)
        local endStep = wf.mspHelper.readS8(buf)
        ranges[#ranges + 1] = {
            id = id,
            auxChannelIndex = auxChannelIndex,
            start = startStep,
            ["end"] = endStep,
        }
    end
    return ranges
end

local function parseModeRangesExtra(buf)
    local extras = {}
    buf.offset = 1
    local total = #buf
    local count = wf.mspHelper.readU8(buf) or 0
    for _ = 1, count do
        if (buf.offset or 1) + 2 > total then break end
        local id = wf.mspHelper.readU8(buf)
        local modeLogic = wf.mspHelper.readU8(buf)
        local linkedTo = wf.mspHelper.readU8(buf)
        extras[#extras + 1] = { id = id, modeLogic = modeLogic, linkedTo = linkedTo }
    end
    return extras
end

local function rateInUse(baseMode, supported, modeState)
    if supported == false then
        return true
    end
    if not baseMode or not baseMode.rate_default or baseMode.rate_default.value == nil then
        return true
    end
    if baseMode.rate_default.value == 1 then
        return true
    end

    local status = (baseMode.status and baseMode.status.value) or 0
    if status % 2 == 1 then
        return true
    end

    local ranges = (modeState and modeState.ranges) or {}
    local extras = (modeState and modeState.extras) or {}
    for index, entry in ipairs(ranges) do
        if entry.id == RATE_BOX_ID then
            local extra = extras[index]
            local linked = extra and extra.id == entry.id and (extra.linkedTo or 0) > 0
            if (entry.start or 0) < (entry["end"] or 0) or linked then
                return true
            end
        end
    end
    return false
end

-- ANGLE on AUX1, ARM on AUX1, RATE (box 66) on AUX3.
local function readModeRanges(callback, callbackParam, errorCallback)
    local message = {
        command = 34, -- MSP_MODE_RANGES
        processReply = function(self, buf)
            local ranges = parseModeRanges(buf)
            local extraMessage = {
                command = 238, -- MSP_MODE_RANGES_EXTRA
                processReply = function(self, buf)
                    callback(callbackParam, { ranges = ranges, extras = parseModeRangesExtra(buf) })
                end,
                errorHandler = function(self)
                    callback(callbackParam, { ranges = ranges, extras = {} })
                end,
                simulatorResponse = {3, 1, 0, 0, 0, 0, 0, 66, 0, 0}
            }
            wf.mspQueue:add(extraMessage)
        end,
        errorHandler = function(self)
            if errorCallback then errorCallback(callbackParam) end
        end,
        simulatorResponse = {1, 0, 216, 40, 0, 0, 80, 120, 66, 2, 20, 60}
    }
    wf.mspQueue:add(message)
end

return {
    read = readModeRanges,
    rateInUse = rateInUse,
    RATE_BOX_ID = RATE_BOX_ID,
}
