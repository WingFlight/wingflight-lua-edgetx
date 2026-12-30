-- MSP2_WING_TUNE_ADVISOR (0x5F18, read one axis) and MSP2_WING_TUNE_ADVISOR_CLEAR (0x5F19).
-- One axis per request. Layout: see wingflight-firmware src/main/msp/msp.c. Firmware without
-- them answers with an error.
--
-- Payload version 3 (41 bytes, one CRSF frame), measured in DAMPED:
--   U8 version, U8 flags (bits 0-1 axis, bit 2 collecting), U16 seconds,
--   U16 tune hash, U16 P, U16 D, U8 gyro authority, U16 DAMPED stick rate,
--   U16 turnCount, U16 turnRate (deg/s at full stick), S8 turnCorr x100, U8 turnLagMs,
--   U8 stickLoss x100, U16 releases, U16 bigRebounds, U16 cappedStops,
--   U8 meanRebound x100, U8 meanCounter x100,
--   3 x {U16 steady, U16 wobble} samples (100 Hz) by throttle, U8 wobbleHz x10
-- Axis 3 answers with 6 bytes: version, flags, U16 seconds, and the PID and rate profile the
-- statistics were measured on (from 1).
--
-- Versions 1 and 2 measured the removed RATE mode. They, and a reply of another length, go to
-- the error callback rather than being decoded into plausible wrong numbers.

local VERSION = 3
local REPLY_BYTES = 41
local FLOWN_AXIS = 3
local FLOWN_BYTES = 6

local function decode(buf)
    local h = wf.mspHelper
    local d = {}
    h.readU8(buf) -- version
    local flags = h.readU8(buf)
    d.axis = flags % 4
    d.collecting = math.floor(flags / 4) % 2 == 1
    d.seconds = h.readU16(buf)
    d.hash = h.readU16(buf)
    d.P = h.readU16(buf)
    d.D = h.readU16(buf)
    d.authority = h.readU8(buf)
    d.stickRate = h.readU16(buf)
    d.turnCount = h.readU16(buf)
    d.turnRate = h.readU16(buf)
    d.turnCorr = h.readS8(buf) / 100
    d.turnLagMs = h.readU8(buf)
    d.stickLoss = h.readU8(buf) / 100
    d.releases = h.readU16(buf)
    d.bigRebounds = h.readU16(buf)
    d.cappedStops = h.readU16(buf)
    d.meanRebound = h.readU8(buf) / 100
    d.meanCounter = h.readU8(buf) / 100
    d.wobBands = {}
    for i = 1, 3 do
        local steady = h.readU16(buf)
        d.wobBands[i] = { steady = steady, wobble = h.readU16(buf) }
    end
    d.wobbleHz = h.readU8(buf) / 10
    return d
end

-- axis: 0 roll, 1 pitch, 2 yaw
local function getAxis(axis, callback, callbackParam, errorCallback)
    local message = {
        command = 0x5F18,
        payload = { axis },
        processReply = function(self, buf)
            if buf[1] ~= VERSION or #buf ~= REPLY_BYTES then
                if errorCallback then errorCallback(callbackParam) end
                return
            end
            callback(callbackParam, decode(buf))
        end,
        errorHandler = function(self)
            if errorCallback then errorCallback(callbackParam) end
        end,
        -- Stops bounce back 15%, and the gyro takes 31% of the stick in turns
        simulatorResponse = { 3, axis, 147, 0,
            52, 18, 105, 0, 0, 0, 40, 0, 0,
            187, 9, 56, 1, 97, 90, 31,
            35, 0, 18, 0, 0, 0, 15, 6,
            186, 4, 11, 0, 70, 10, 22, 0, 72, 3, 9, 0, 52 },
    }
    wf.mspQueue:add(message)
end

-- The profiles the statistics were measured on, from 0 as mspStatus.lua has them
local function getFlown(callback, callbackParam, errorCallback)
    local message = {
        command = 0x5F18,
        payload = { FLOWN_AXIS },
        processReply = function(self, buf)
            if buf[1] ~= VERSION or #buf ~= FLOWN_BYTES then
                if errorCallback then errorCallback(callbackParam) end
                return
            end
            callback(callbackParam, { pidProfile = buf[5] - 1, rateProfile = buf[6] - 1 })
        end,
        errorHandler = function(self)
            if errorCallback then errorCallback(callbackParam) end
        end,
        simulatorResponse = { 3, 3, 147, 0, 1, 1 },
    }
    wf.mspQueue:add(message)
end

local function clear(callback, callbackParam, errorCallback)
    local message = {
        command = 0x5F19,
        payload = {},
        processReply = function(self, buf)
            if callback then callback(callbackParam) end
        end,
        errorHandler = function(self)
            if errorCallback then errorCallback(callbackParam) end
        end,
        simulatorResponse = {},
    }
    wf.mspQueue:add(message)
end

return {
    getAxis = getAxis,
    getFlown = getFlown,
    clear = clear,
}
