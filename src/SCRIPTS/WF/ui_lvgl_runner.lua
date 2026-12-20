local ui = wf.executeScript("ui_lvgl_framework")

local IsInitialized = false
local InitTask
local IgnoreNextKeyEvent = false

local function run(event, touchState, noUi)
    if not noUi then ui.update() end

    if not IsInitialized then
        InitTask = InitTask or wf.executeScript("ui_init")
        local gotApiVersion = InitTask.f()
        ui.setWaitMessage(InitTask.t)
        if not gotApiVersion then
            if ui.state == ui.status.exit then return 2 end
            return 0
        end
        InitTask = nil
        ui.clearWaitMessage()
        if not noUi then
            ui.loadMainMenu()
            ui.showMainMenu()
        end
        IsInitialized = true
    end

    if ui.state == ui.status.exit then
        return 2
    end

    -- if event and event ~= 0 then
    --     wf.print(" Event: " .. string.format("0x%X", event))
    -- end

    if event then
        if event == EVT_EXIT_BREAK then
            if ui.state == ui.status.pages then
                -- Always enable exiting a page with the return key.
                wf.mspQueue:clear()
                ui.showMainMenu()
            elseif ui.state == ui.status.mainMenu then
                ui.exit()
                return 2
            end
        end

        if event == 0x20D or event == EVT_VIRTUAL_PREV_PAGE or event == EVT_VIRTUAL_NEXT_PAGE then
            -- For some reason the tool gets all key events twice, so we need to ignore the second one.
            if not IgnoreNextKeyEvent then
                if wf.isTool then IgnoreNextKeyEvent = true end
                if event == 0x20D then -- SYS break
                    ui.showPopupMenu()
                elseif event == EVT_VIRTUAL_PREV_PAGE then
                    ui.incPage(-1)
                elseif event == EVT_VIRTUAL_NEXT_PAGE then
                    ui.incPage(1)
                end
            else
                IgnoreNextKeyEvent = false
            end
        end
    end

    wf.mspQueue:processQueue() -- Note: if a Lua error occurs here, an error message will be shown by EdgeTX and run_ui will not be called anymore.

    return 0
end

-- Implement required functions for the WF interface
wf.reloadPage = ui.loadPage
wf.reloadMainMenu = ui.loadMainMenu
wf.setWaitMessage = ui.setWaitMessage
wf.clearWaitMessage = ui.clearWaitMessage
wf.showMessage = ui.showMessage
wf.settingsSaved = ui.saveSettingsToEeprom
wf.onPageReady = ui.onPageReady
wf.restartUi = function()
    IsInitialized = false
    ui.restart()
end

-- Return the run function to be called by the WF tool
return run
