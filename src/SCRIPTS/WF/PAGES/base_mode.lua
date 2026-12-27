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

fields[1] = { t = "Current PID profile", x = x, y = incY(lineSpacing), sp = x + sp * 1.17, data = { value = nil, min = 0, max = 5, table = { [0] = "1", "2", "3", "4", "5", "6" } }, preEdit = profileSwitcher.startPidEditing, postEdit = profileSwitcher.endPidEditing }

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

-- DAMPED lock and stick rate: each shown only when the FC sends it.
local baseFieldCount = #fields
local baseLabelCount = #labels
local dampedY = y

local function showDamped(lock, stickRate)
    if #fields < baseFieldCount then return end -- cleared by onUnsupported
    for i = #fields, baseFieldCount + 1, -1 do fields[i] = nil end
    for i = #labels, baseLabelCount + 1, -1 do labels[i] = nil end
    if not lock then return end
    y = dampedY
    incY(lineSpacing * 0.25)
    labels[#labels + 1] = { t = "DAMPED Lock", x = x, y = incY(lineSpacing) }
    fields[#fields + 1] = { t = "Strength (0=Off)",   x = x + indent, y = incY(lineSpacing), sp = x + sp, data = baseMode.damped_lock_strength }

    if not stickRate then return end
    incY(lineSpacing * 0.25)
    labels[#labels + 1] = { t = "DAMPED Stick Rate", x = x, y = incY(lineSpacing) }
    fields[#fields + 1] = { t = "Roll",  x = x + indent, y = incY(lineSpacing), sp = x + sp, data = baseMode.roll_damped_stick_rate }
    fields[#fields + 1] = { t = "Pitch", x = x + indent, y = incY(lineSpacing), sp = x + sp, data = baseMode.pitch_damped_stick_rate }
    fields[#fields + 1] = { t = "Yaw",   x = x + indent, y = incY(lineSpacing), sp = x + sp, data = baseMode.yaw_damped_stick_rate }
end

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
    showDamped(baseMode.version >= 5, baseMode.hasStickRate)
    wf.onPageReady(page)
end

return {
    read = function(self)
        self.profileSwitcher.getStatus(self)
        wf.useApi("mspBaseModeConfig").read(receivedBaseMode, self, baseMode, onUnsupported)
    end,
    write = function(self)
        if supported then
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
