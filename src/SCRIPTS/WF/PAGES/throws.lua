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
local rateSwitcher = wf.executeScript("PAGES/helpers/rateSwitcher.lua")
local baseMode = wf.useApi("mspBaseModeConfig").getDefaults()
local supported = nil

fields[1] = { t = "Current rate profile", x = x, y = incY(lineSpacing), sp = x + sp * 1.17, data = { value = nil, min = 0, max = 5, table = { [0] = "1", "2", "3", "4", "5", "6" } }, preEdit = rateSwitcher.startPidEditing, postEdit = rateSwitcher.endPidEditing }

incY(lineSpacing * 0.25)
labels[#labels + 1] = { t = "Throws", x = x, y = incY(lineSpacing) }
fields[#fields + 1] = { t = "Roll",  x = x + indent, y = incY(lineSpacing), sp = x + sp, data = baseMode.roll_throw }
fields[#fields + 1] = { t = "Pitch", x = x + indent, y = incY(lineSpacing), sp = x + sp, data = baseMode.pitch_throw }
fields[#fields + 1] = { t = "Yaw",   x = x + indent, y = incY(lineSpacing), sp = x + sp, data = baseMode.yaw_throw }

incY(lineSpacing * 0.25)
labels[#labels + 1] = { t = "Throw Expo", x = x, y = incY(lineSpacing) }
fields[#fields + 1] = { t = "Roll",  x = x + indent, y = incY(lineSpacing), sp = x + sp, data = baseMode.roll_throw_expo }
fields[#fields + 1] = { t = "Pitch", x = x + indent, y = incY(lineSpacing), sp = x + sp, data = baseMode.pitch_throw_expo }
fields[#fields + 1] = { t = "Yaw",   x = x + indent, y = incY(lineSpacing), sp = x + sp, data = baseMode.yaw_throw_expo }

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
    wf.onPageReady(page)
end

return {
    read = function(self)
        self.rateSwitcher.getStatus(self)
        wf.useApi("mspBaseModeConfig").read(receivedBaseMode, self, baseMode, onUnsupported)
    end,
    write = function(self)
        if supported and baseMode.roll_throw.value then
            wf.useApi("mspBaseModeConfig").write(baseMode,
                function() wf.settingsSaved(true, false) end, nil,
                function()
                    wf.settingsSaved(false, false)
                    wf.showMessage("Save error", "Disarm to save.\nNothing was saved.")
                end)
        end
    end,
    title       = "Throws",
    labels      = labels,
    fields      = fields,
    rateSwitcher = rateSwitcher,

    timer = function(self)
        self.rateSwitcher.checkStatus(self)
    end,
}
