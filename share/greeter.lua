-- Hyprland config for the omarchy-greeter login screen (lib/greeter runs it
-- as greetd's greeter): Omarchy's own login screen settings
-- (default/splash/greeter.lua), plus the primary monitor, the last account's
-- monitor modes and turning the displays off. It runs our Quickshell login
-- screen and exits once that has handed greetd a session, or has died, so
-- greetd can start the session or a new login screen.
--
-- Everything but the basics fails soft: if an Omarchy or Hyprland update
-- changes the Lua API, that one piece is skipped (and logged) and the login
-- screen still comes up.
local function try(what, fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then print("omarchy-greeter: " .. what .. " skipped: " .. tostring(err)) end
  return ok
end

local share = os.getenv("OMARCHY_GREETER_SHARE") or "/usr/share/omarchy-greeter"
local state = os.getenv("OMARCHY_GREETER_STATE") or "/var/lib/omarchy-greeter/greeter"

-- Started first, so a mistake further down can't leave the screen empty.
hl.on("hyprland.start", function()
  hl.exec_cmd("quickshell --path " .. share .. "/greeter/shell.qml; hyprctl dispatch 'hl.dsp.exit()'")
end)

try("basics", function()
  hl.config({
    -- The layouts Omarchy's helper picked for the password (lib/greeter).
    input = {
      kb_layout = os.getenv("OMARCHY_SPLASH_XKBLAYOUT") or "us",
      kb_variant = os.getenv("OMARCHY_SPLASH_XKBVARIANT") or "",
      kb_options = "",
    },
    misc = {
      disable_hyprland_logo = true,
      disable_splash_rendering = true,
      background_color = "rgb(000000)",
      force_default_wallpaper = 0,
      disable_watchdog_warning = true,
    },
    animations = { enabled = false },
    cursor = { inactive_timeout = 3, hide_on_key_press = true },
    ecosystem = { no_update_news = true, no_donation_nag = true },
  })
end)

-- Keep the boot splash's last frame up until our window (namespace
-- omarchy-splash) is opaque, as Omarchy's own login screen does.
try("splash hold", function()
  if hl.get_config("misc.startup_hold_layer") ~= nil then
    hl.config({ misc = { startup_hold_layer = "overlay:omarchy-splash" } })
  end
end)

-- Ctrl+Alt+Backspace: Omarchy's own login screen, for one run. A Hyprland
-- binding, so it works even when our login screen is up but stuck (lib/greeter
-- reads the mark at its next start).
try("hand-over key", function()
  hl.bind("CTRL + ALT + BACKSPACE", hl.dsp.exec_cmd(
    ": > " .. state .. "/handover; hyprctl dispatch 'hl.dsp.exit()'"))
end)

local function read_setting(key)
  local file = io.open("/etc/omarchy-greeter.conf", "r")
  if not file then return "" end
  local found = ""
  for line in file:lines() do
    local value = line:match("^%s*" .. key .. "%s*=%s*(%S*)")
    if value then found = value end
  end
  file:close()
  return found
end

local primary = read_setting("primary")

-- Drive the displays exactly as the desktop does, so going between the login
-- screen and a session needs no mode change (which blanks monitors):
--  * SDR, like Omarchy's desktop (cm_auto_hdr = 0), not HDR for a fullscreen
--    window, which flipped the signal on HDR displays;
--  * the same mode, position and scale per monitor as the last account's
--    desktop, published by omarchy-greeter-sync and checked by publish-view
--    as "name WxH@R XxY scale transform".
try("SDR", function() hl.config({ render = { cm_auto_hdr = 0 } }) end)

local function last_user()
  local file = io.open(state .. "/last-user", "r")
  if not file then return nil end
  local user = file:read("*l")
  file:close()
  if user and user:match("^[%l_][%l%d_.-]*$") then return user end
  return nil
end

local function apply_user_monitors(user)
  if not user then return end
  -- The root-checked copy, never the account's own folder.
  local file = io.open("/var/lib/omarchy-greeter/.view/" .. user .. "/monitors", "r")
  if not file then return end
  local count = 0
  for line in file:lines() do
    count = count + 1
    if count > 16 then break end
    local name, mode, position, scale, transform = line:match("^([%w._-]+) (%d+x%d+@[%d.]+) (%-?%d+x%-?%d+) ([%d.]+) ?(%d?)$")
    local s = tonumber(scale)
    local w, h = (mode or ""):match("^(%d+)x(%d+)")
    w, h = tonumber(w), tonumber(h)
    -- Written by the account; only plausible values are applied.
    if name and s and s >= 0.5 and s <= 4 and w and h and w >= 640 and h >= 480 and w <= 15360 and h <= 8640 then
      local t = tonumber(transform)
      local settings = { output = name, mode = mode, position = position, scale = s }
      if t and t >= 0 and t <= 7 then settings.transform = t end
      hl.monitor(settings)
    end
  end
  file:close()
end

try("monitor layout", function() apply_user_monitors(last_user()) end)

local function primary_connected()
  for _, monitor in ipairs(hl.get_monitors()) do
    if monitor.name == primary then return true end
  end
  return false
end

-- Keyboard focus stays on the primary monitor, where the password field is.
if primary ~= "" then try("primary monitor", function()
  hl.config({
    input = { follow_mouse = 0 },
    cursor = { default_monitor = primary },
  })

  local function focus_primary()
    pcall(function()
      if not primary_connected() then return end
      local active = hl.get_active_monitor()
      if active and active.name == primary then return end
      hl.dispatch(hl.dsp.focus({ monitor = primary }))
    end)
  end

  hl.on("window.open", focus_primary)
  hl.on("monitor.focused", focus_primary)
  hl.on("monitor.added", focus_primary)
end) end

-- Turn the displays off after screen_off seconds without typing (default
-- 120; 0: never). A key press or mouse move turns them back on.
local screen_off = tonumber(read_setting("screen_off")) or 120
if screen_off > 0 then try("screen off", function()
  screen_off = math.min(math.max(screen_off, 15), 3600)
  hl.config({ misc = { key_press_enables_dpms = true, mouse_move_enables_dpms = true } })
  local last_input = os.time()
  local blanked = false
  hl.on("input.keyboard.key", function()
    last_input = os.time()
    blanked = false
  end)
  hl.timer(function()
    pcall(function()
      if blanked then
        -- Woken by the mouse (no event for that): count from now.
        for _, monitor in ipairs(hl.get_monitors()) do
          if monitor.dpms_status then
            blanked = false
            last_input = os.time()
            return
          end
        end
        return
      end
      if os.time() - last_input >= screen_off then
        hl.dispatch(hl.dsp.dpms({ action = "disable" }))
        blanked = true
      end
    end)
  end, { timeout = 5000, type = "repeat" })
end) end
