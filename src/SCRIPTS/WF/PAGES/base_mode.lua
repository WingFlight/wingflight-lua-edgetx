local template = wf.executeScript(wf.radio.template)
local margin = template.margin
local indent = template.indent
local lineSpacing = template.lineSpacing
local sp = template.listSpacing.field
template = nil
local yMinLim = wf.radio.yMinLimit
local x = margin
local y = yMinLim - lineSpacing
local function incY(val) y = y + val return y end
local labels = {}
local fields = {}
local profileSwitcher = wf.executeScript("PAGES/helpers/profileSwitcher.lua")
local baseMode = wf.useApi("mspBaseModeConfig").getDefaults()
local supported = nil

-- The page selects flap_channel as Auto, CH1..CH24 or None; the firmware's
-- raw value is 0 (auto), 1..24 (channel) or 255 (none).
local flapChannelChoice = { value = 0, min = 0, max = 25, table = { [0] = "Auto" } }
for ch = 1, 24 do
    flapChannelChoice.table[ch] = "CH" .. ch
end
flapChannelChoice.table[25] = "None"
local FLAP_CHANNEL_NONE = 25

fields[1] = { t = "Current PID profile", x = x, y = incY(lineSpacing), sp = x + sp * 1.17, data = { value = nil, min = 0, max = 5, table = { [0] = "1", "2", "3", "4", "5", "6" } }, preEdit = profileSwitcher.startPidEditing, postEdit = profileSwitcher.endPidEditing }

incY(lineSpacing * 0.25)
labels[#labels + 1] = { t = "Base Mode", x = x, y = incY(lineSpacing) }
fields[#fields + 1] = { t = "Rate default",   x = x + indent, y = incY(lineSpacing), sp = x + sp, data = baseMode.rate_default }
fields[#fields + 1] = { t = "Flap channel",   x = x + indent, y = incY(lineSpacing), sp = x + sp, data = flapChannelChoice }
fields[#fields + 1] = { t = "Flap retracted", x = x + indent, y = incY(lineSpacing), sp = x + sp, data = baseMode.flap_retracted }
fields[#fields + 1] = { t = "Flap threshold", x = x + indent, y = incY(lineSpacing), sp = x + sp, data = baseMode.flap_threshold }

incY(lineSpacing * 0.25)
labels[#labels + 1] = { t = "Gyro Authority", x = x, y = incY(lineSpacing) }
fields[#fields + 1] = { t = "Roll",  x = x + indent, y = incY(lineSpacing), sp = x + sp, data = baseMode.roll_gyro_authority }
fields[#fields + 1] = { t = "Pitch", x = x + indent, y = incY(lineSpacing), sp = x + sp, data = baseMode.pitch_gyro_authority }
fields[#fields + 1] = { t = "Yaw",   x = x + indent, y = incY(lineSpacing), sp = x + sp, data = baseMode.yaw_gyro_authority }

incY(lineSpacing * 0.25)
labels[#labels + 1] = { t = "I-term Stick Limit", x = x, y = incY(lineSpacing) }
fields[#fields + 1] = { t = "Roll",  x = x + indent, y = incY(lineSpacing), sp = x + sp, data = baseMode.roll_iterm_stick_limit }
fields[#fields + 1] = { t = "Pitch", x = x + indent, y = incY(lineSpacing), sp = x + sp, data = baseMode.pitch_iterm_stick_limit }
fields[#fields + 1] = { t = "Yaw",   x = x + indent, y = incY(lineSpacing), sp = x + sp, data = baseMode.yaw_iterm_stick_limit }

local function onUnsupported(page)
    if supported ~= false then
        supported = false
        for i = #labels, 1, -1 do labels[i] = nil end
        for i = #fields, 2, -1 do fields[i] = nil end
        labels[1] = { t = "Needs newer firmware", x = x, y = fields[1].y + lineSpacing, bold = false }
    end
    wf.onPageReady(page)
end

local function receivedBaseMode(page)
    supported = true
    local raw = baseMode.flap_channel.value or 0
    if raw == 255 then
        flapChannelChoice.value = FLAP_CHANNEL_NONE
    elseif raw >= 0 and raw <= 24 then
        flapChannelChoice.value = raw
    else
        flapChannelChoice.value = 0
    end
    wf.onPageReady(page)
end

return {
    read = function(self)
        self.profileSwitcher.getStatus(self)
        wf.useApi("mspBaseModeConfig").read(receivedBaseMode, self, baseMode, onUnsupported)
    end,
    write = function(self)
        if supported and baseMode.rate_default.value then
            baseMode.flap_channel.value = flapChannelChoice.value == FLAP_CHANNEL_NONE and 255 or flapChannelChoice.value
            wf.useApi("mspBaseModeConfig").write(baseMode,
                function() wf.settingsSaved(true, false) end, nil,
                function()
                    wf.settingsSaved(false, false)
                    wf.showMessage("Save error", "Disarm to save.\nNothing was saved.")
                end)
        end
    end,
    title       = "Base Mode",
    labels      = labels,
    fields      = fields,
    profileSwitcher = profileSwitcher,

    timer = function(self)
        self.profileSwitcher.checkStatus(self)
    end,
}
