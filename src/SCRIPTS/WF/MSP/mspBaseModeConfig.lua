-- MSP2_WING_BASE_MODE_CONFIG (0x5F3E read / 0x5F3F write): the throws of
-- the current rate profile and the per-axis damping of the current PID
-- profile. RATE is selected by the RATE switch.
--
-- Reply: U8 payload version (4), U8 x3 throw (%) of the current rate
-- profile, U8 x3 gyro_authority and U8 x3 iterm_stick_limit (%) of the
-- current PID profile, then U8 status flags. Firmware built before payload
-- version 4 replies version 3, with the removed rate_default byte after the
-- version (12 bytes total); it is decoded for compatibility and saved back
-- with rate_default 0, so saving a legacy board migrates it to DAMPED.
--
-- Write: the same settings without the version byte and status, 9 bytes
-- (10 with the legacy rate_default byte for version 3 firmware). Values are
-- clamped and applied immediately by the firmware. The firmware refuses the
-- write while armed (errorCallback).

local function getDefaults()
    local defaults = {}
    defaults.roll_throw = { min = 10, max = 100, value = 41, unit = wf.units.percentage }
    defaults.pitch_throw = { min = 10, max = 100, value = 33, unit = wf.units.percentage }
    defaults.yaw_throw = { min = 10, max = 100, value = 30, unit = wf.units.percentage }

    defaults.roll_gyro_authority = { min = 5, max = 100, value = 40, unit = wf.units.percentage }
    defaults.pitch_gyro_authority = { min = 5, max = 100, value = 40, unit = wf.units.percentage }
    defaults.yaw_gyro_authority = { min = 5, max = 100, value = 40, unit = wf.units.percentage }
    defaults.roll_iterm_stick_limit = { min = 0, max = 100, value = 0, unit = wf.units.percentage }
    defaults.pitch_iterm_stick_limit = { min = 0, max = 100, value = 0, unit = wf.units.percentage }
    defaults.yaw_iterm_stick_limit = { min = 0, max = 100, value = 0, unit = wf.units.percentage }

    -- Read-only status from the reply; not shown by the pages.
    defaults.status = { value = 0 }
    -- Payload version of the last reply (3 = legacy with rate_default).
    defaults.version = 4
    return defaults
end

-- errorCallback runs on the FC's MSP error reply or an unknown payload:
-- firmware without the message.
local function getBaseModeConfig(callback, callbackParam, data, errorCallback)
    data = data or getDefaults()
    local message = {
        command = 0x5F3E, -- MSP2_WING_BASE_MODE_CONFIG
        processReply = function(self, buf)
            -- Version 4 is 11 bytes; legacy version 3 is 12 bytes with the
            -- removed rate_default byte after the version. Anything else is a
            -- layout this script does not know, so treat it as unsupported.
            local version = buf[1]
            local expected = version == 4 and 11 or (version == 3 and 12 or 0)
            if expected == 0 or #buf ~= expected then
                if errorCallback then errorCallback(callbackParam) end
                return
            end
            wf.mspHelper.readU8(buf) -- payload version
            if version == 3 then
                wf.mspHelper.readU8(buf) -- legacy rate_default, ignored
            end
            data.version = version
            data.roll_throw.value = wf.mspHelper.readU8(buf)
            data.pitch_throw.value = wf.mspHelper.readU8(buf)
            data.yaw_throw.value = wf.mspHelper.readU8(buf)
            data.roll_gyro_authority.value = wf.mspHelper.readU8(buf)
            data.pitch_gyro_authority.value = wf.mspHelper.readU8(buf)
            data.yaw_gyro_authority.value = wf.mspHelper.readU8(buf)
            data.roll_iterm_stick_limit.value = wf.mspHelper.readU8(buf)
            data.pitch_iterm_stick_limit.value = wf.mspHelper.readU8(buf)
            data.yaw_iterm_stick_limit.value = wf.mspHelper.readU8(buf)
            data.status.value = wf.mspHelper.readU8(buf)
            callback(callbackParam, data)
        end,
        errorHandler = function(self)
            if errorCallback then errorCallback(callbackParam) end
        end,
        simulatorResponse = {
            4,      -- payload version
            41, 33, 30,   -- throw roll/pitch/yaw
            40, 40, 40,   -- gyro_authority
            0, 0, 0,      -- iterm_stick_limit
            0,      -- status
        },
    }
    wf.mspQueue:add(message)
end

-- 9 bytes (10 for legacy version 3 firmware): the same settings without the
-- version or status, plus rate_default 0 when the board still expects it.
local function setBaseModeConfig(data, callback, callbackParam, errorCallback)
    local message = {
        command = 0x5F3F, -- MSP2_WING_SET_BASE_MODE_CONFIG
        payload = {},
        processReply = function(self, buf)
            if callback then callback(callbackParam) end
        end,
        errorHandler = function(self)
            if errorCallback then errorCallback(callbackParam) end
        end,
        simulatorResponse = {}
    }
    if data.version == 3 then
        wf.mspHelper.writeU8(message.payload, 0) -- legacy rate_default: force DAMPED
    end
    wf.mspHelper.writeU8(message.payload, data.roll_throw.value)
    wf.mspHelper.writeU8(message.payload, data.pitch_throw.value)
    wf.mspHelper.writeU8(message.payload, data.yaw_throw.value)
    wf.mspHelper.writeU8(message.payload, data.roll_gyro_authority.value)
    wf.mspHelper.writeU8(message.payload, data.pitch_gyro_authority.value)
    wf.mspHelper.writeU8(message.payload, data.yaw_gyro_authority.value)
    wf.mspHelper.writeU8(message.payload, data.roll_iterm_stick_limit.value)
    wf.mspHelper.writeU8(message.payload, data.pitch_iterm_stick_limit.value)
    wf.mspHelper.writeU8(message.payload, data.yaw_iterm_stick_limit.value)
    wf.mspQueue:add(message)
end

return {
    read = getBaseModeConfig,
    write = setBaseModeConfig,
    getDefaults = getDefaults
}
