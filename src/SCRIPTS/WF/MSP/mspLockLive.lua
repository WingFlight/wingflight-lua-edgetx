-- The DAMPED lock strength in force and the channel of the knob that sets it, read only.
--
-- MSP2_WING_EFFECTIVE_PID_GAINS (0x5F06) carries the strength in use, before the firmware's
-- quarter strength on the ground, as the last byte of payload version 4 (134 bytes). The gains
-- before it are not decoded.

local LOCK_ADJUSTMENT = 126 -- wingflight-firmware ADJUSTMENT_DAMPED_LOCK
local STRENGTH_BYTE = 134

-- callback(callbackParam, strength): percent, nil on firmware that does not send it
local function getStrength(callback, callbackParam)
    local simulatorResponse = { 4 }
    for i = 2, STRENGTH_BYTE do simulatorResponse[i] = 0 end
    simulatorResponse[STRENGTH_BYTE] = 40
    wf.mspQueue:add({
        command = 0x5F06, -- MSP2_WING_EFFECTIVE_PID_GAINS
        processReply = function(self, buf)
            callback(callbackParam, (buf[1] or 0) >= 4 and buf[STRENGTH_BYTE] or nil)
        end,
        errorHandler = function(self) callback(callbackParam, nil) end,
        simulatorResponse = simulatorResponse,
    })
end

-- callback(callbackParam, channel): the receiver channel from 1, nil without a lock knob
local function getKnobChannel(callback, callbackParam)
    local function none() callback(callbackParam, nil) end
    wf.mspQueue:add({
        command = 167, -- MSP_GET_ADJUSTMENT_FUNCTION_IDS: one per slot
        processReply = function(self, buf)
            local slot = nil
            for i = 1, #buf do
                if buf[i] == LOCK_ADJUSTMENT then slot = i - 1 break end
            end
            if not slot then return none() end
            wf.mspQueue:add({
                command = 156, -- MSP_GET_ADJUSTMENT_RANGE
                payload = { slot },
                processReply = function(self, range)
                    -- Byte 5 is the value channel; AUX1 is 0, and CH5
                    if range[1] ~= LOCK_ADJUSTMENT or not range[5] then return none() end
                    callback(callbackParam, range[5] + 5)
                end,
                errorHandler = none,
                simulatorResponse = { LOCK_ADJUSTMENT, 255, 0, 0, 3, 151, 105, 0, 0, 0, 0, 100, 0, 0 },
            })
        end,
        errorHandler = none,
        simulatorResponse = { 0, LOCK_ADJUSTMENT },
    })
end

return {
    getStrength = getStrength,
    getKnobChannel = getKnobChannel,
}
