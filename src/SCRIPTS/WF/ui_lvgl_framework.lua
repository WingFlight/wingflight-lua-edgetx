local waitMessage = wf.executeScript("LVGL/waitMessage")

local ui = {
    status =
    {
        init = 1,
        mainMenu = 2,
        pages = 3,
        exit = 4
    },
    state = 1,  -- ui.status.init
    previousState = nil
}

local PageFiles = nil
local Page = nil
local CurrentPageIndex = -1

ui.exit = function()
    ui.unloadPage()
    ui.state = ui.status.exit
end

ui.refresh = function()
    ui.previousState = nil
end

ui.setWaitMessage = function(message)
    local title = Page and Page.title or ""
    waitMessage.setWaitMessage(title, message, ui.exit)
end

ui.clearWaitMessage = function()
    waitMessage.clearWaitMessage()
    ui.refresh()
end

ui.loadMainMenu = function(setCurrentPageToLastPage)
    PageFiles = wf.executeScript("pages")
    if setCurrentPageToLastPage then
        CurrentPageIndex = #PageFiles
    end
end

ui.unloadPage = function()
    if Page and Page.unload then
        Page:unload()
    end
end

ui.loadPage = function()
    ui.unloadPage()
    Page = wf.executeScript("PAGES/" .. PageFiles[CurrentPageIndex].script)
    Page:read()
end

ui.showMainMenu = function()
    ui.unloadPage()
    Page = nil

    local menu = {
        title = "WingFlight " .. wf.luaVersion,
        subtitle = "Main Menu",
        items = {},
        back = ui.exit
    }

    local onMenuItemClick = function(index)
        wf.mspQueue:clear()
        CurrentPageIndex = index
        ui.loadPage()
    end

    for i = 1, #PageFiles do
        local page = PageFiles[i]
        local text = string.gsub(page.title, "^ESC %- ", "") -- remove leading 'ESC - ' from page title
        menu.items[#menu.items + 1] = {
            text = text,
            click = onMenuItemClick
        }
    end

    wf.executeScript("LVGL/mainMenu").show(menu)

    ui.state = ui.status.mainMenu
    ui.previousState = ui.status.mainMenu
end

local function rebootFc()
    --setWaitMessage("Rebooting FC...") -- Won't disappear since we don't get a response
    wf.mspQueue:add({
        command = 68, -- MSP_REBOOT
        processReply = function(self, buf)
            -- Won't ever get here
        end,
        simulatorResponse = {}
    })
    ui.refresh()
end

ui.showMessage = function(title, text)
    wf.executeScript("LVGL/messageBox").show(title, text)
end

ui.saveSettingsToEeprom = function(eepromWrite, reboot)
    if not eepromWrite then
        if ui.state == ui.status.pages then ui.refresh() end
        return
    end

    local mspEepromWrite =
    {
        command = 250, -- MSP_EEPROM_WRITE, fails when armed
        processReply = function(self, buf)
            if reboot then
                rebootFc()
            end
            if ui.state == ui.status.pages then ui.refresh() end
        end,
        errorHandler = function(self)
            if not ui.saveWarningShown then
                ui.saveWarningShown = true
                if wf.apiVersion >= 22.04 then
                    ui.showMessage("Save warning", "Settings will be saved\nafter disarming.")
                else
                    ui.showMessage("Save error", "Make sure your heli\nis disarmed.")
                end
                ui.refresh()
            end
        end,
        simulatorResponse = {}
    }
    wf.mspQueue:add(mspEepromWrite)
end

ui.showPopupMenu = function()
    local menu = { title = "Menu", items = {} }

    if Page then
        menu.items [#menu.items + 1] = {
            text = "Reload",
            click = function() Page:read() end
        }
    end

    menu.items[#menu.items + 1] = {
        text = "Reboot",
        click = function() rebootFc() end
    }

    wf.executeScript("LVGL/popupMenu").show(menu)
end

ui.showPage = function()
    if not Page then return end -- might happen if the user returned to the main menu right after saving.
    Page.back = function() ui.showMainMenu() end
    wf.executeScript("LVGL/page").show(Page)
    ui.state = ui.status.pages
    ui.previousState = ui.status.pages
end

ui.update = function()
    if getRSSI() == 0 then
        if not ui.showingNoTelemetry then
            ui.setWaitMessage("No telemetry")
            ui.showingNoTelemetry = true
        end
    elseif ui.showingNoTelemetry then
        ui.clearWaitMessage()
        ui.showingNoTelemetry = false
    end

    waitMessage.updateWaitMessage()

    if Page and Page.timer and (not Page.lastTimeTimerFired or Page.lastTimeTimerFired + 0.5 < wf.clock()) then
        Page.lastTimeTimerFired = wf.clock()
        Page:timer()
    end

    if ui.previousState == ui.state then return end
    ui.previousState = ui.state

    --wf.print("*** Loading UI for ui.state " .. tostring(ui.state))

    if ui.state == ui.status.mainMenu then
        ui.showMainMenu()
    elseif ui.state == ui.status.pages then
        ui.loadPage()
    end
end

ui.incPage = function(inc)
    if not PageFiles then return end
    CurrentPageIndex = wf.executeScript("F/incMax")(CurrentPageIndex, inc, #PageFiles)
    wf.mspQueue:clear()
    ui.loadPage()
end

ui.onPageReady = function(page)
    page.isReady = true
    ui.showPage()
end

ui.restart = function()
    ui.state = ui.status.init
    ui.clearWaitMessage()
end

return ui
