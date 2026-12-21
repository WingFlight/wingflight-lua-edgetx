local function setRateDefaults(data)
    data.roll_rcRates = { value = 36, min = 1, max = 200, scale = 0.1 }
    data.roll_rcExpo = { value = 0, min = 0, max = 100, scale = 100 }
    data.pitch_rcRates = { value = 36 , min = 1, max = 200, scale = 0.1 }
    data.pitch_rcExpo = { value = 0, min = 0, max = 100, scale = 100 }
    data.yaw_rcRates = { value = 36, min = 1, max = 200, scale = 0.1 }
    data.yaw_rcExpo = { value = 0, min = 0, max = 100, scale = 100 }

    data.columnHeaders = { "", "Rate", "", "Expo" }

    return data
end

return setRateDefaults
