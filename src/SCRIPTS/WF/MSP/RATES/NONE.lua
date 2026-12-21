local function setRateDefaults(data)
    data.roll_rcRates = { value = 0, min = 1, max = 0 }
    data.roll_rcExpo = { value = 0, min = 0, max = 0 }
    data.pitch_rcRates = { value = 0 , min = 1, max = 0 }
    data.pitch_rcExpo = { value = 0, min = 0, max = 0 }
    data.yaw_rcRates = { value = 0, min = 1, max = 0 }
    data.yaw_rcExpo = { value = 0, min = 0, max = 0 }

    data.columnHeaders = { "", "Rate", "", "Expo" }

    return data
end

return setRateDefaults
