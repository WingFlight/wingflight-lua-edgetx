-- Tune Advisor: reads the FC's in-flight statistics on how the gyro damps the model
-- (MSP/mspTuneAdvisor.lua, wingflight-firmware flight/tune_advisor.c) and turns them into
-- concrete changes, one axis at a time: what was measured in DAMPED, which setting to change
-- (named by the page it lives on), and why. The FC only measures; the rules below are the
-- advice. They match the Ethos suite's Tune Advisor page, which also knows the pilot's own
-- values and stops raising or lowering a gain too far from them.
--
-- The page changes one setting itself, with [Match gyro to stick]: how fast the model turns at
-- full stick (damped_stick_rate), so the gyro does not work against the turn asked for. That is
-- in deg/s, which pilots are not asked to understand, so it is not shown.
--
-- Every text line is a read-only field so the page scrolls on small screens (the LCD
-- page scrolls with the focused field). The lines are rebuilt when new data arrives.

local template = wf.executeScript(wf.radio.template)
local mspTuneAdvisor = wf.useApi("mspTuneAdvisor")
local mspStatus = wf.useApi("mspStatus")
local mspBaseModeConfig = wf.useApi("mspBaseModeConfig")
local margin = template.margin
local indent = template.indent
local lineSpacing = template.lineSpacing
local sp = template.listSpacing.field
local yMinLim = wf.radio.yMinLimit
local x = margin
local narrow = LCD_W < 300          -- 128/212 wide: labels and values on separate lines

local labels = {}
local fields = {}
local axisNames = { [0] = "Roll", "Pitch", "Yaw" }
local selectedAxis = 0
local stickMatch = nil              -- the stick rate to write, nil when there is none to give
local stickMatchData = nil          -- the statistics it was worked out from
local lastSignature = nil
local unsupported = false
local matching = false              -- [Match gyro to stick] is writing
local lastPoll = 0
local POLL_INTERVAL = 2

-- Wobble, in 100 Hz samples with the stick held still
local STEADY_MIN = 1000
local WOBBLE_BAD = 0.05
local HIGH_THROTTLE_RATIO = 2       -- wobble share at 60%+ throttle against the whole flight's
-- Stick releases
local STOPS_MIN = 10
local REBOUND_BAD = 0.12
local CAPPED_SHARE = 0.5
-- Stick: the turn it gives and what the gyro takes of it
local TURN_MIN_COUNT = 1000         -- 10 s of flight with the stick out
local TURN_MIN_CORR = 0.85
local STICK_LOSS_BAD = 0.1
local STICK_RATE_SLACK = 0.85       -- set already, and within 15% of the turn: left alone
local STICK_RATE_STEP = 10          -- deg/s
local STICK_RATE_FIRST = 0.5        -- share of the turn set first: set too high, it feels loose
local STICK_RATE_MAX = 2000

local STEP_UP = 1.2
local STEP_DOWN = 0.8
local AUTHORITY_STEP = 1.25
local P_MAX = 1000
local AUTHORITY_MAX = 100

local axisFields = { [0] = "roll", "pitch", "yaw" }

local function round(v) return math.floor(v + 0.5) end

local function percentDone(count, needed)
    return string.format("Needs more flying (%d%%)", math.floor(100 * count / needed))
end

-- The share of the steady flight spent in a wobble, the steady samples, and whether it is
-- mostly at high throttle
local function wobbleOf(a)
    local steady, wobble = 0, 0
    for i = 1, #a.wobBands do
        steady = steady + a.wobBands[i].steady
        wobble = wobble + a.wobBands[i].wobble
    end
    if steady == 0 then return 0, 0, false end
    local share, high = wobble / steady, a.wobBands[#a.wobBands]
    return share, steady, high.steady > 0 and high.steady < steady
        and high.wobble / high.steady >= HIGH_THROTTLE_RATIO * share
end

-- Returns the Wobble, Stops and Stick values, actions, whys and the stick rate to write (nil:
-- leave it) for one axis (0 roll, 1 pitch, 2 yaw). At most one of the wobble and stop rules
-- gives changes (P with D), and the stick rule one more.
local function advise(a, axis)
    local name = axisNames[axis]
    local actions, whys = {}, {}
    local function act(s) actions[#actions + 1] = s end
    local function why(s) whys[#whys + 1] = s end

    -- Wobble: too much gain. First, as it is the one that can get worse in the air
    local share, steady, high = wobbleOf(a)
    local wobbling = steady >= STEADY_MIN and share >= WOBBLE_BAD
    local wobble
    if steady < STEADY_MIN then
        wobble = percentDone(steady, STEADY_MIN)
    elseif not wobbling then
        wobble = "None"
    else
        wobble = string.format("%d%% of the time, %d Hz", round(share * 100), round(a.wobbleHz))
        why(string.format("It swings at %d Hz with the stick held still: too much gain.", round(a.wobbleHz)))
        if a.P > 0 then
            act(string.format("PID Gains > %s > P: %d -> %d", name, a.P, math.min(round(a.P * STEP_DOWN), a.P - 1)))
        end
        if a.D > 0 then
            act(string.format("PID Gains > %s > D: %d -> %d", name, a.D, math.min(round(a.D * STEP_DOWN), a.D - 1)))
        end
        if high then why("It wobbles most at high throttle.") end
    end

    -- Stops: rebound after a release. Too little damping
    local stops
    if a.releases < STOPS_MIN then
        stops = string.format("Needs more stops (%d/%d)", a.releases, STOPS_MIN)
    else
        local rebound = round(a.meanRebound * 100)
        stops = string.format("%d%% bounce-back", rebound)
        if a.meanRebound >= REBOUND_BAD and not wobbling then
            local new, max, text
            if a.cappedStops >= CAPPED_SHARE * a.releases then
                -- The gyro was at its limit: more P does nothing
                new, max = math.max(round(a.authority * AUTHORITY_STEP), a.authority + 1), AUTHORITY_MAX
                text = string.format("Base Mode > Gyro Authority > %s: %d -> %d", name, a.authority, new)
                why(string.format("Stops bounce back %d%% with the gyro at its limit.", rebound))
            else
                new, max = math.max(round(a.P * STEP_UP), a.P + 1), P_MAX
                text = string.format("PID Gains > %s > P: %d -> %d", name, a.P, new)
                why(string.format("Stops bounce back %d%%. More P damps them.", rebound))
            end
            if new <= max then act(text) else why("The change needed goes past a setting's limit.") end
        end
    end

    -- Stick: what the gyro takes of it in a turn
    local stick, match
    local uneven = false
    if a.turnCount < TURN_MIN_COUNT then
        stick = percentDone(a.turnCount, TURN_MIN_COUNT)
    else
        local loss = round(a.stickLoss * 100)
        stick = string.format("Gyro takes %d%% in turns", loss)
        if a.stickLoss >= STICK_LOSS_BAD then
            local turn = round(a.turnRate / STICK_RATE_STEP) * STICK_RATE_STEP
            local new = round(STICK_RATE_FIRST * turn / STICK_RATE_STEP) * STICK_RATE_STEP
            if a.stickRate >= STICK_RATE_SLACK * new then new = turn end
            if a.turnCorr < TURN_MIN_CORR then
                stick = "Too uneven to judge"
                uneven = true
            elseif a.stickRate < STICK_RATE_SLACK * new and turn <= STICK_RATE_MAX then
                match = new
                act("Press [Match gyro to stick] below")
                why(string.format("The gyro works against %d%% of your stick in turns.", loss))
            end
        end
    end

    if #actions == 0 then
        if #whys == 0 and (a.turnCount < TURN_MIN_COUNT or a.releases < STOPS_MIN or steady < STEADY_MIN) then
            act(string.format("Fly %s in DAMPED, centre the stick after each, then fly straight",
                axis == 0 and "rolls" or axis == 1 and "pitch inputs" or "rudder inputs"))
            why("Data builds up while you fly in DAMPED.")
        else
            act("No change suggested")
            if #whys == 0 then
                why(uneven and "The response varies too much to judge. Common in 3D."
                    or "The gyro damps well and leaves the stick free.")
            end
        end
    end
    return wobble, stops, stick, actions, whys, match
end

-- Text width: lcd.sizeText where the radio has it, else an average character width
local charW = narrow and 5 or 9
local function textWidth(s)
    if lcd.sizeText then
        local w = lcd.sizeText(s, wf.radio.textSize)
        if w then return w end
    end
    return #s * charW
end

-- A word too wide for a line of its own is cut into pieces that fit
local function wrap(text, maxW, out)
    local line = ""
    for word in string.gmatch(text, "%S+") do
        local candidate = (line == "") and word or (line .. " " .. word)
        if textWidth(candidate) <= maxW then
            line = candidate
        else
            if line ~= "" then out[#out + 1] = line end
            while #word > 1 and textWidth(word) > maxW do
                local n = #word - 1
                while n > 1 and textWidth(string.sub(word, 1, n)) > maxW do n = n - 1 end
                out[#out + 1] = string.sub(word, 1, n)
                word = string.sub(word, n + 1)
            end
            line = word
        end
    end
    if line ~= "" then out[#out + 1] = line end
end

local page

local function requestAxis()
    lastPoll = wf.clock()
    mspTuneAdvisor.getAxis(selectedAxis, page.onReceived, page, page.onError)
end

-- Rebuilds every field after the Axis selector from the latest data
local function buildLines(data, wobble, stops, stick, actions, whys)
    for i = #fields, 2, -1 do fields[i] = nil end
    local y = fields[1].y
    local function incY(val) y = y + val return y end
    local textX = x + indent
    local maxW = LCD_W - textX - margin

    local function text(s, xPos)
        fields[#fields + 1] = { x = xPos, y = incY(lineSpacing), data = { value = s }, readOnly = true }
    end
    local function pair(label, value)
        if narrow then
            text(label, x)
            text(value, textX)
        else
            fields[#fields + 1] = { t = label, x = x, y = incY(lineSpacing), sp = x + sp, data = { value = value }, readOnly = true }
        end
    end
    local function section(title, items)
        if #items == 0 then return end
        incY(lineSpacing * 0.25)
        text(title, x)
        for _, s in ipairs(items) do
            local lines = {}
            wrap(s, maxW, lines)
            for _, l in ipairs(lines) do text(l, textX) end
        end
    end

    if unsupported then
        pair("Flight data", "Needs newer firmware")
    else
        pair("Flight data", string.format("%dm %02ds, %s", math.floor(data.seconds / 60), data.seconds % 60,
            data.collecting and "collecting" or "paused"))
        pair("Wobble", wobble)
        pair("Stops", stops)
        pair("Stick", stick)
        section("Suggested changes", actions)
        section("Why", whys)
    end

    incY(lineSpacing * 0.25)
    if stickMatch and not unsupported then
        fields[#fields + 1] = { t = "[Match gyro to stick]", x = x, y = incY(lineSpacing), preEdit = page.onClickMatch }
    end
    fields[#fields + 1] = { t = "[Clear data]", x = x, y = incY(lineSpacing), preEdit = page.onClickClear }
end

fields[1] = { t = "Axis", x = x, y = yMinLim, sp = x + (narrow and sp * 0.6 or sp),
    data = { value = 0, min = 0, max = 2, table = axisNames },
    postEdit = function(field, self)
        selectedAxis = field.data.value
        lastSignature = nil
        requestAxis()
    end }

page = {
    read = function(self)
        requestAxis()
    end,
    write       = nil,
    title       = "Tune Advisor",
    labels      = labels,
    fields      = fields,
    readOnly    = true,

    timer = function(self)
        if not unsupported and wf.mspQueue:isProcessed() and wf.clock() - lastPoll >= POLL_INTERVAL then
            requestAxis()
        end
    end,

    onReceived = function(self, d)
        unsupported = false
        if d.axis ~= selectedAxis then
            requestAxis()           -- the axis changed while this request was out
            return
        end
        local signature = table.concat({ d.axis, d.seconds, d.collecting and 1 or 0, d.hash, d.turnCount,
            d.releases }, ",")
        if signature == lastSignature then return end
        lastSignature = signature
        local wobble, stops, stick, actions, whys
        wobble, stops, stick, actions, whys, stickMatch = advise(d, selectedAxis)
        stickMatchData = d
        buildLines(d, wobble, stops, stick, actions, whys)
        wf.onPageReady(self)        -- rebuild the page (important for ui_lvgl)
        wf.lcdNeedsInvalidate = true
    end,

    -- The queue retries without limit, so an error here is the FC's MSP error reply:
    -- firmware without the command. Say so once and stop polling; changing Axis asks again.
    onError = function(self)
        if unsupported then return end
        unsupported = true
        lastSignature = nil
        buildLines(nil)
        wf.onPageReady(self)
        wf.lcdNeedsInvalidate = true
    end,

    -- Writes the stick rate for the axis shown. It goes into the PID profile that is active, so
    -- only when that is the one flown, still holding the tune the statistics were measured on.
    onClickMatch = function(field, self)
        local rate, flownData = stickMatch, stickMatchData
        if not rate or matching then return end
        matching = true
        local function fail(text)
            matching = false
            wf.showMessage("Not saved", text)
        end
        local function noAnswer() fail("Nothing was changed.\nTry again.") end

        local function write(_, config)
            local name = axisFields[flownData.axis]
            if not config.hasStickRate
                    or config[name .. "_gyro_authority"].value ~= flownData.authority
                    or config[name .. "_damped_stick_rate"].value ~= flownData.stickRate then
                fail("The tune changed since\nthis flight. Fly again.")
                return
            end
            config[name .. "_damped_stick_rate"].value = rate
            mspBaseModeConfig.write(config, function()
                matching = false
                wf.settingsSaved(true, false)
            end, nil, function() fail("Disarm to save.\nNothing was saved.") end)
        end

        mspTuneAdvisor.getFlown(function(_, flown)
            mspStatus.getStatus(function(_, status)
                if status.profile ~= flown.pidProfile or status.rateProfile ~= flown.rateProfile then
                    fail(string.format("Flown on PID %d, rates %d.\nSwitch to them first.",
                        flown.pidProfile + 1, flown.rateProfile + 1))
                    return
                end
                mspBaseModeConfig.read(write, nil, nil, noAnswer)
            end)
        end, nil, noAnswer)
    end,

    onClickClear = function(field, self)
        mspTuneAdvisor.clear(function()
            lastSignature = nil
            requestAxis()
        end, page, page.onError)
    end,
}

return page
