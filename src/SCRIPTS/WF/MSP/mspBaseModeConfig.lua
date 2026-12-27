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
-- Version 5 appends the DAMPED lock of the current PID profile after the
-- status (15 bytes total): U8 strength (%, 0 = off), U8 leak_time (0.1 s),
-- U8 deadband (%), U8 relax_time (10 ms). Newer firmware adds more bytes to
-- version 5: U8 rate_mode (the axes the RATE switch applies to; kept, not
-- shown), then U16 x3 DAMPED stick rate in deg/s (22 bytes total). Later bytes
-- are ignored; the firmware keeps the value of anything a write leaves out.
--
-- Write: the same settings without the version byte and status, 9 bytes
-- (10 with the legacy rate_default byte for version 3 firmware, 13 with the
-- DAMPED lock appended for version 5 firmware, 20 with rate_mode and the
-- DAMPED stick rate when the reply had them). Values are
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

    -- DAMPED lock (payload version 5): 0 strength is plain DAMPED.
    defaults.damped_lock_strength = { min = 0, max = 100, value = 0, unit = wf.units.percentage }
    defaults.damped_lock_leak_time = { min = 5, max = 250, value = 30, scale = 10, unit = wf.units.seconds }
    defaults.damped_lock_deadband = { min = 0, max = 100, value = 5, unit = wf.units.percentage }
    defaults.damped_lock_relax_time = { min = 1, max = 250, value = 20, scale = 100, unit = wf.units.seconds }

    -- DAMPED stick rate (22 byte version 5 reply): 0 damps all rotation.
    defaults.roll_damped_stick_rate = { min = 0, max = 2000, value = 0, unit = wf.units.degreesPerSecond }
    defaults.pitch_damped_stick_rate = { min = 0, max = 2000, value = 0, unit = wf.units.degreesPerSecond }
    defaults.yaw_damped_stick_rate = { min = 0, max = 2000, value = 0, unit = wf.units.degreesPerSecond }
    -- True when the last reply had the DAMPED stick rate.
    defaults.hasStickRate = false
    defaults.rate_mode = { value = 0 }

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
            -- Version 5 is 15 bytes or more, version 4 without the DAMPED lock is 11;
            -- legacy version 3 is 12 bytes with the removed rate_default byte
            -- after the version. Anything else is a layout this script does
            -- not know, so treat it as unsupported.
            local version = buf[1]
            local expected = version == 5 and 15 or (version == 4 and 11 or (version == 3 and 12 or 0))
            if expected == 0 or #buf < expected or (version ~= 5 and #buf ~= expected) then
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
            if version >= 5 then
                data.damped_lock_strength.value = wf.mspHelper.readU8(buf)
                data.damped_lock_leak_time.value = wf.mspHelper.readU8(buf)
                data.damped_lock_deadband.value = wf.mspHelper.readU8(buf)
                data.damped_lock_relax_time.value = wf.mspHelper.readU8(buf)
            end
            data.hasStickRate = version == 5 and #buf >= 22
            if data.hasStickRate then
                data.rate_mode.value = wf.mspHelper.readU8(buf)
                data.roll_damped_stick_rate.value = wf.mspHelper.readU16(buf)
                data.pitch_damped_stick_rate.value = wf.mspHelper.readU16(buf)
                data.yaw_damped_stick_rate.value = wf.mspHelper.readU16(buf)
            end
            callback(callbackParam, data)
        end,
        errorHandler = function(self)
            if errorCallback then errorCallback(callbackParam) end
        end,
        simulatorResponse = {
            5,      -- payload version
            41, 33, 30,   -- throw roll/pitch/yaw
            40, 40, 40,   -- gyro_authority
            0, 0, 0,      -- iterm_stick_limit
            0,      -- status
            0, 30, 5, 20, -- DAMPED lock strength, leak (3.0 s), deadband, relax (0.2 s)
            7,      -- rate_mode
            0, 0, 0, 0, 0, 0, -- DAMPED stick rate roll/pitch/yaw (U16)
        },
    }
    wf.mspQueue:add(message)
end

-- 9 bytes (10 for legacy version 3 firmware, 13 or 20 for version 5): the
-- same settings without the version or status, plus rate_default 0 when the
-- board still expects it, or the DAMPED lock and stick rate when the board
-- reported them.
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
    if data.version >= 5 then
        wf.mspHelper.writeU8(message.payload, data.damped_lock_strength.value)
        wf.mspHelper.writeU8(message.payload, data.damped_lock_leak_time.value)
        wf.mspHelper.writeU8(message.payload, data.damped_lock_deadband.value)
        wf.mspHelper.writeU8(message.payload, data.damped_lock_relax_time.value)
    end
    if data.hasStickRate then
        wf.mspHelper.writeU8(message.payload, data.rate_mode.value)
        wf.mspHelper.writeU16(message.payload, data.roll_damped_stick_rate.value)
        wf.mspHelper.writeU16(message.payload, data.pitch_damped_stick_rate.value)
        wf.mspHelper.writeU16(message.payload, data.yaw_damped_stick_rate.value)
    end
    wf.mspQueue:add(message)
end

return {
    read = getBaseModeConfig,
    write = setBaseModeConfig,
    getDefaults = getDefaults
}
