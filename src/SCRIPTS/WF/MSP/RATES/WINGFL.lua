local function setRateDefaults(data)
    -- rcRates is Rate % on the wire; scale 0.2 shows/edits full-stick deg/s
    -- (raw / 0.2 = Rate % x 5, one wire step = 5 deg/s).
    data.roll_rcRates = { value = 50, min = 1, max = 200, scale = 0.2 }
    data.roll_rcExpo = { value = 30, min = 0, max = 100, scale = 1 }
    data.pitch_rcRates = { value = 40, min = 1, max = 200, scale = 0.2 }
    data.pitch_rcExpo = { value = 30, min = 0, max = 100, scale = 1 }
    data.yaw_rcRates = { value = 30, min = 1, max = 200, scale = 0.2 }
    data.yaw_rcExpo = { value = 30, min = 0, max = 100, scale = 1 }

    data.columnHeaders = { "", "Rate", "", "Expo" }

    return data
end

return setRateDefaults