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
local mspLockLive = wf.useApi("mspLockLive")
local supported = nil
-- The lock strength the FC is using, which a knob sets in place of the saved one. nil: not sent
local LIVE_PERIOD = 2 -- seconds
local lockLive = { value = nil, unit = wf.units.percentage }
local knobChannel = nil
local liveReadTS = nil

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

-- DAMPED lock: shown only when the FC sends it. The DAMPED stick rate in the same message is
-- not shown: it is in deg/s, and the Tune Advisor page measures and writes it.
local baseFieldCount = #fields
local baseLabelCount = #labels
local dampedY = y

local function showDamped(lock)
    if #fields < baseFieldCount then return end -- cleared by onUnsupported
    for i = #fields, baseFieldCount + 1, -1 do fields[i] = nil end
    for i = #labels, baseLabelCount + 1, -1 do labels[i] = nil end
    if not lock then return end
    y = dampedY
    incY(lineSpacing * 0.25)
    labels[#labels + 1] = { t = "DAMPED Lock", x = x, y = incY(lineSpacing) }
    fields[#fields + 1] = { t = "Saved strength",   x = x + indent, y = incY(lineSpacing), sp = x + sp, data = baseMode.damped_lock_strength }
    if lockLive.value == nil then return end
    local label = knobChannel and "In force (CH" .. knobChannel .. ")" or "In force"
    fields[#fields + 1] = { t = label, x = x + indent, y = incY(lineSpacing), sp = x + sp, data = lockLive, readOnly = true }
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
    if baseMode.version < 5 then
        showDamped(false)
        wf.onPageReady(page)
        return
    end
    mspLockLive.getStrength(function(_, strength)
        lockLive.value = strength
        liveReadTS = wf.clock()
        local function show(_, channel)
            knobChannel = channel
            showDamped(true)
            wf.onPageReady(page)
        end
        if strength == nil then show() else mspLockLive.getKnobChannel(show) end
    end)
end

local function onLiveStrength(_, strength)
    if strength then
        lockLive.value = strength
        wf.lcdNeedsInvalidate = true
    end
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
        if lockLive.value and wf.mspQueue:isProcessed() and wf.clock() - liveReadTS >= LIVE_PERIOD then
            liveReadTS = wf.clock()
            mspLockLive.getStrength(onLiveStrength)
        end
        self.profileSwitcher.checkStatus(self)
    end,
}
