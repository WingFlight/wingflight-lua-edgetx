# 0.0.48

Use with the 0.0.48 firmware (MSP API 22.17, unchanged).
Remove the stick rates in deg/s from Rates: every model flies DAMPED, and the page shows Throw and Expo. The stored rates are kept.
Rebuild the Tune Advisor for DAMPED: it advises from wobble, stops and turn rate, and Match gyro to stick saves the measured turn rate. It needs the 0.0.48 firmware. Not flight tested yet, so treat its advice with care.
Show the DAMPED lock strength in force and the knob's channel on Base Mode, next to the saved strength.

# 0.0.47

Use with the 0.0.47 firmware (MSP API 22.17); older firmware is not supported. Before you update a model, read https://doc.wingflight.org/getting-started/upgrading-to-damped/.
Add a Base Mode page: gyro authority, I-term stick limit and DAMPED lock strength.
Change Rates to show the active rate profile's Throw, Rate in deg/s and one Expo per axis, shared by RATE and the throws. The Rate row is hidden when RATE is not in use.
Change the F gain range to 0 to 200%, and the Tune Advisor to refer to RATE, the only mode it collects data in.
Raise the master gain limit to 300%.
Name the DAMPED Lock adjustment in the Adjustment Teller, and the missing ARM switch arming block on the Status page.
Fix a base mode save refused while armed being shown as saved.
Fix every package reporting version 2.3.0; it now reports its own version.

# 0.0.46

Version bump for release alignment; no EdgeTX Lua-relevant changes this cycle.

# 0.0.45

Fix the mixer config save being refused on boards built without F.Bus master (F411, G47X).
Fix Bluejay low RPM power protection turning off on every save.
Add FBUS and CRSF to the voltage and current meter sources and all 10 LPF types to Filters, and match the Filters, Rates and Mixer input ranges to the firmware's limits.

# 0.0.44

Version bump for release alignment; no EdgeTX Lua-relevant changes this cycle.

# 0.0.43

Use with the 0.0.43 firmware (MSP API 22.16); the 0.0.42 firmware works too, without servo names.
Add servo names to the Servos and Mixer Rules pages (left out of Mixer Rules on 128 px screens). Firmware without names shows numbers as before.

# 0.0.42

Use with the 0.0.42 firmware (MSP API 22.16); the servo and mixer pages do not match older firmware.
Rework the Servos page for the firmware's 24 servos: servo numbers are the same on PWM outputs and on the bus, the clone option and the per-servo rate are gone, and mixer rule outputs show as Servo 1 to 24 and Motor 1 to 4. The PWM rate is set in the Configurator.
Change the SRXL2 motor 2 channel choices to Off and 2 to 32, following the firmware.

# 0.0.41

Use with the 0.0.41 firmware (MSP API 22.15); the 0.0.38 to 0.0.40 firmware work too.
Add the SRXL2 ESC settings to the ESC Sensor page: the telemetry poll interval and the motor 2 channel for dual-motor Smart ESCs. Needs the 0.0.41 firmware; older firmware shows the page without them.

# 0.0.40

Use with the 0.0.40 firmware (MSP API 22.15); the 0.0.38 and 0.0.39 firmware work too.
Fix the scripts refusing the 0.0.38 and 0.0.39 firmware as unsupported: they asked for MSP API 22.14.
Start every link in the standard MSP framing and switch to the compact framing only when the firmware has it, so 0.0.38 boards work again.
Fix a page waiting out its retry when a late reply to an earlier request arrives.

# 0.0.39

Use with the 0.0.39 firmware.
Switch MSP over telemetry to the compact framing (version 3): one frame fewer on most messages. Needs the 0.0.39 firmware or later; these scripts no longer work with older firmware.
Read the packed Tune Advisor reply (payload version 2), and still read the older layout from firmware 0.0.32 to 0.0.38.

# 0.0.38

Version bump for release alignment; no EdgeTX Lua-relevant changes this cycle.

# 0.0.37

Keep the AM32 30° timing advance: it showed as 22.5° and any save from the AM32 page lowered it. 30° is now one of the timing choices.

# 0.0.36

Fix the servo override moving the wrong servo when bus servos are set up with fewer than 8 PWM servos.
Offer mixer inputs for RC channels 19-24 and rule outputs up to servo 32, matching the firmware.
Show the backup RX and arm switch arming flags correctly.

# 0.0.35

Version bump for release alignment; no EdgeTX Lua-relevant changes this cycle.

# 0.0.34

Version bump for release alignment; no EdgeTX Lua-relevant changes this cycle.

# 0.0.33

Require MSP API 22.14 (0.0.33 firmware). Flashing keeps your settings.

# 0.0.32

Require MSP API 22.13 (0.0.32 firmware). The firmware update resets every PID, thrust-vector and rate profile to defaults, so note your tune and rates before flashing.
Add a Tune Advisor page: per axis it shows how the model follows the sticks and its bounce-back after a stop, and up to three suggested changes named by page and setting, with the reason. Clear data resets the statistics. Older firmware shows "Needs newer firmware". Shown by default; hide it in Settings.
Add Prop-Hang Relax (strength, angle, fade-out) to Profile - Various.
Limit master gain to 0-200% (was 25-1000%). 0% turns the stabilizer off on that axis.

# 0.0.30

Require MSP API 22.13 (0.0.30 firmware). The firmware update resets every PID and thrust-vector profile to defaults, so note your tune before flashing.
Add Snap Relax (strength, stick threshold, entry window, fade-out) and Angle Mode damping to Profile - Various.
Remove the Auto Hover, Throttle Assist and Horizon settings, matching the firmware.
Name the CRSF GPS course sensor GCrs instead of GHdg.

# 0.0.29

Require MSP API 22.10 (0.0.29 firmware). The firmware update resets every PID and thrust-vector profile to defaults, so note your tune before flashing.
Rename the Master Gains block on Profile - Various to Flight Feel, with per-axis Master Gain, I-term Decay (0.01-1.00 s) and I-term Relax (1-10 score, higher = less bounce-back) groups. The relax type field is replaced by the per-axis relax level on the PID page because relax is always on. Adjustment functions 114-116 and 120-122 are announced by the same names.
Move the gain curve assignments (Roll, Pitch, Yaw, Throttle) into their own Gain Curves group.
Add GPS speed attenuation (SPA): a GPS Speed gain, and the Speed curve and Speed range under Gain Curves.
Set the F gain minimum to 50 to match the firmware.

# 0.0.28

Read FC status from the 0.0.28 firmware's SYSTEM_STATUS (120) and SYSTEM_CONFIG (121) telemetry sensors, shown as STAT and SCFG, and read the armed state from STAT in the WfTool widget. Drop the removed ARM/PID#/RTE#/LED#/BAT# sensors. Select both sensors on the FC: set telemetry_sensors = 3,4,5,6,15,43,50,52,58,59,60,89,91,99,120,121 and save.
Alias DBG7 from S.Port 0x52F7, where the 0.0.28 firmware now sends DEBUG_7.

# 0.0.27

Require MSP API 22.4 and show the required version when connected to other firmware. Replace the old Rotorflight 12.x version checks with 22.4 for the battery, model, SmartFuel and filter settings.
Read and write the per-profile battery cell count and cell voltages, so saving the Battery page keeps every profile's cell settings.
Fix the Mixer Inputs page missing the three thrust-vector inputs (27-29), and add the SRXL2 and RECORD ESC telemetry protocols.

# 0.0.26

Align PID-profile MSP reads/writes with API 22.4: include Auto Hover roll deadband, throttle assist and independent Trainer/Angle bank and pitch limits. Profile - Various shows fields supported by the received payload; older 22.03 firmware keeps shared angle limits. Preserve inherited limits when saving unrelated settings and update the simulator to API 22.4.

# 0.0.25

Rebase onto the Wingflight 22.x MSP API and drop the heli placeholder bytes.

# 0.0.24

Version bump for release alignment; no EdgeTX Lua-relevant changes this cycle.

# 0.0.21

Version bump for release alignment; no EdgeTX Lua-relevant changes this cycle.

# 0.0.20

Version bump for release alignment; no EdgeTX Lua-relevant changes this cycle.

# 0.0.19

Version bump for release alignment; no EdgeTX Lua-relevant changes this cycle.

# 0.0.18

Version bump for release alignment; no EdgeTX Lua-relevant changes this cycle.

# 0.0.17

Version bump for release alignment; no EdgeTX Lua-relevant changes this cycle.

# 0.0.16

Version bump for release alignment; no EdgeTX Lua-relevant changes this cycle.

# 0.0.15

Version bump for release alignment; no EdgeTX Lua-relevant changes this cycle.

# 0.0.14

Version bump for release alignment; no EdgeTX Lua-relevant changes this cycle.

# 0.0.13

Version bump for release alignment; no EdgeTX Lua-relevant changes this cycle.

# 0.0.12

Version bump for release alignment; no EdgeTX Lua-relevant changes this cycle.

# 0.0.11

Version bump for release alignment; no EdgeTX Lua-relevant changes this cycle.

# 0.0.10

This is the first _development snapshot_ of the Wingflight Lua Scripts for EdgeTX and OpenTX.

## Notes

Wingflight is a fork of Rotorflight, refocused exclusively on fixed-wing aircraft. This
tool is the fixed-wing counterpart of Rotorflight's EdgeTX/OpenTX Lua scripts, rebuilt
against wingflight-firmware and entering the shared Wingflight release numbering already
at 0.0.10, alongside the firmware and the Ethos Lua suite.

This version is intended to be used for beta-testing only. It is not fully working nor
stable, and should not be used by end-users.

For more information, please join the [Wingflight Discord](https://discord.gg/aEyyAJTXRw/) chat.

## Changes since forking from Rotorflight

- Renamed the tool and its Lua namespace from `RF2`/`rf2` to `WF`/`wf`, and the Tools-menu
  entry from *Rotorflight 2* to *WingFlight*.
- Removed the *Governor*, *Profile - Governor* and *Profile - Rescue* pages and their MSP
  calls: the corresponding heli-only MSP commands no longer exist on wingflight-firmware.
- Rebuilt the *Mixer* page and MSP layer for wingflight-firmware's rule-based mixer
  (replacing Rotorflight's helicopter swashplate mixer): added *Mixer Inputs* and
  *Mixer Rules* pages backed by the firmware's `MSP_MIXER_INPUTS`/`MSP_MIXER_RULES` API.
- Realigned the PID profile fields with the firmware's current wire format: renamed fields
  the firmware repurposed for fixed-wing use (I-term decay, Attitude Hold gain/deadband),
  dropped now-dead heli-only fields (cyclic cross-coupling, tail-rotor stop gains, etc.)
  from the UI, and added the new fixed-wing fields the firmware sends (TPA gain/curve,
  master gains, auto-hover, cross-axis relax).
- Fixed the Rates page to stop relying on the firmware's now-inert rate-curve-flavor
  selector, and removed the dead heli collective-axis and cyclic ring/polar fields.
- Added a VS Code deploy workflow for copying the scripts straight to an EdgeTX radio's
  SD card during development.

## Downloads

The download locations are:

- [Wingflight Firmware](https://github.com/WingFlight/wingflight-firmware/releases/tag/snapshot/0.0.10)
- [Wingflight Configurator](https://github.com/WingFlight/wingflight-configurator/releases/tag/snapshot/0.0.10)
- [Wingflight Lua Suite for FrSky Ethos](https://github.com/WingFlight/wingflight-lua-ethos-suite/releases/tag/snapshot/0.0.10)
