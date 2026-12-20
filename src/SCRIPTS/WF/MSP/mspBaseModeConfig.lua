-- MSP2_WING_BASE_MODE_CONFIG (0x5F3E read / 0x5F3F write): the base mode
-- (DAMPED or RATE), the flap interlock, the throws of the current rate
-- profile and the per-axis damping of the current PID profile.
--
-- Reply: U8 payload version (1), U8 rate_default, U8 flap_channel (0 auto,
-- 255 none), S8 flap_retracted (%), U8 flap_threshold (%), U8 x3 throw (%)
-- and U8 x3 throw_expo (%) of the current rate profile, U8 x3 gyro_authority
-- and U8 x3 iterm_stick_limit (%) of the current PID profile, then U8 status
-- flags and S8 flap position (read only).
--
-- Write: the same settings without the version byte and status, 16 bytes.
-- Values are clamped and applied immediately by the firmware. The firmware
-- refuses the write while armed (errorCallback).

local function getDefaults()
    local defaults = {}
    defaults.rate_default = { min = 0, max = 1, value = 0, table = { [0] = "Off", "On" } }
    defaults.flap_channel = { min = 0, max = 255, value = 0 }
    defaults.flap_retracted = { min = -100, max = 100, value = -100, unit = wf.units.percentage }
    defaults.flap_threshold = { min = 1, max = 100, value = 10, unit = wf.units.percentage }

    defaults.roll_throw = { min = 10, max = 100, value = 41, unit = wf.units.percentage }
    defaults.pitch_throw = { min = 10, max = 100, value = 33, unit = wf.units.percentage }
    defaults.yaw_throw = { min = 10, max = 100, value = 30, unit = wf.units.percentage }
    defaults.roll_throw_expo = { min = 0, max = 100, value = 30, unit = wf.units.percentage }
    defaults.pitch_throw_expo = { min = 0, max = 100, value = 30, unit = wf.units.percentage }
    defaults.yaw_throw_expo = { min = 0, max = 100, value = 30, unit = wf.units.percentage }

    defaults.roll_gyro_authority = { min = 5, max = 100, value = 40, unit = wf.units.percentage }
    defaults.pitch_gyro_authority = { min = 5, max = 100, value = 40, unit = wf.units.percentage }
    defaults.yaw_gyro_authority = { min = 5, max = 100, value = 40, unit = wf.units.percentage }
    defaults.roll_iterm_stick_limit = { min = 0, max = 100, value = 0, unit = wf.units.percentage }
    defaults.pitch_iterm_stick_limit = { min = 0, max = 100, value = 0, unit = wf.units.percentage }
    defaults.yaw_iterm_stick_limit = { min = 0, max = 100, value = 0, unit = wf.units.percentage }

    -- Read-only status from the reply; not shown by the pages.
    defaults.status = { value = 0 }
    defaults.flap_position = { min = -100, max = 100, value = 0, unit = wf.units.percentage }
    return defaults
end

-- errorCallback runs on the FC's MSP error reply or an unknown payload:
-- firmware without the message.
local function getBaseModeConfig(callback, callbackParam, data, errorCallback)
    data = data or getDefaults()
    local message = {
        command = 0x5F3E, -- MSP2_WING_BASE_MODE_CONFIG
        processReply = function(self, buf)
            -- Payload version 1 is exactly 19 bytes; anything else is a
            -- layout this script does not know, so treat it as unsupported.
            if #buf ~= 19 or buf[1] ~= 1 then
                if errorCallback then errorCallback(callbackParam) end
                return
            end
            wf.mspHelper.readU8(buf) -- payload version 1
            data.rate_default.value = wf.mspHelper.readU8(buf)
            data.flap_channel.value = wf.mspHelper.readU8(buf)
            data.flap_retracted.value = wf.mspHelper.readS8(buf)
            data.flap_threshold.value = wf.mspHelper.readU8(buf)
            data.roll_throw.value = wf.mspHelper.readU8(buf)
            data.pitch_throw.value = wf.mspHelper.readU8(buf)
            data.yaw_throw.value = wf.mspHelper.readU8(buf)
            data.roll_throw_expo.value = wf.mspHelper.readU8(buf)
            data.pitch_throw_expo.value = wf.mspHelper.readU8(buf)
            data.yaw_throw_expo.value = wf.mspHelper.readU8(buf)
            data.roll_gyro_authority.value = wf.mspHelper.readU8(buf)
            data.pitch_gyro_authority.value = wf.mspHelper.readU8(buf)
            data.yaw_gyro_authority.value = wf.mspHelper.readU8(buf)
            data.roll_iterm_stick_limit.value = wf.mspHelper.readU8(buf)
            data.pitch_iterm_stick_limit.value = wf.mspHelper.readU8(buf)
            data.yaw_iterm_stick_limit.value = wf.mspHelper.readU8(buf)
            data.status.value = wf.mspHelper.readU8(buf)
            data.flap_position.value = wf.mspHelper.readS8(buf)
            callback(callbackParam, data)
        end,
        errorHandler = function(self)
            if errorCallback then errorCallback(callbackParam) end
        end,
        simulatorResponse = {
            1,      -- payload version
            0,      -- rate_default (DAMPED by default)
            0,      -- flap_channel (auto)
            156,    -- flap_retracted (-100)
            10,     -- flap_threshold
            41, 33, 30,   -- throw roll/pitch/yaw
            30, 30, 30,   -- throw_expo
            40, 40, 40,   -- gyro_authority
            0, 0, 0,      -- iterm_stick_limit
            0,      -- status
            156,    -- flap_position (-100)
        },
    }
    wf.mspQueue:add(message)
end

-- Exactly 16 bytes: the same settings without the version, status or flap
-- position.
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
    wf.mspHelper.writeU8(message.payload, data.rate_default.value)
    wf.mspHelper.writeU8(message.payload, data.flap_channel.value)
    wf.mspHelper.writeU8(message.payload, data.flap_retracted.value)
    wf.mspHelper.writeU8(message.payload, data.flap_threshold.value)
    wf.mspHelper.writeU8(message.payload, data.roll_throw.value)
    wf.mspHelper.writeU8(message.payload, data.pitch_throw.value)
    wf.mspHelper.writeU8(message.payload, data.yaw_throw.value)
    wf.mspHelper.writeU8(message.payload, data.roll_throw_expo.value)
    wf.mspHelper.writeU8(message.payload, data.pitch_throw_expo.value)
    wf.mspHelper.writeU8(message.payload, data.yaw_throw_expo.value)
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
