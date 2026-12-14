#!/bin/bash
# Insomnia for macOS — keeps your Mac awake with the lid closed.
# Run:  curl -fsSL https://raw.githubusercontent.com/Bharathshiva24/Insomnia/main/scripts/mac.sh | bash
# Off:  curl -fsSL https://raw.githubusercontent.com/Bharathshiva24/Insomnia/main/scripts/mac-off.sh | bash
#
# What it does (nothing is installed system-wide):
#   1. Writes two small files to ~/.insomnia
#   2. Runs `pmset -a disablesleep 1` (needs your password once)
#   3. Starts a menu bar eye icon so you can see it is on and turn it off
#   4. A tiny watcher turns sleep back on when you quit the icon,
#      or when you are on battery and it drops to 20%.

set -euo pipefail

DIR="$HOME/.insomnia"
FLAG="$DIR/on"
mkdir -p "$DIR"
rm -f "$DIR/reason"

echo ""
echo "  ◉  Insomnia"
echo "     Your Mac will stay awake with the lid closed."
echo ""

# ---------- watcher (runs as root, restores sleep when the flag file goes away) ----------
cat > "$DIR/watchdog.sh" <<'WATCHDOG'
#!/bin/bash
# $1 = flag file, $2 = menu bar PID, $3 = reason file
FLAG="$1"; PID="$2"; REASON="$3"
/usr/bin/pmset -a disablesleep 1
while [ -f "$FLAG" ]; do
  if ! kill -0 "$PID" 2>/dev/null; then rm -f "$FLAG"; break; fi
  BATT="$(/usr/bin/pmset -g batt)"
  if echo "$BATT" | grep -q "Battery Power"; then
    PCT="$(echo "$BATT" | grep -Eo '[0-9]+%' | head -1 | tr -d '%')"
    if [ -n "$PCT" ] && [ "$PCT" -le 20 ]; then
      echo "battery" > "$REASON"; chmod 666 "$REASON" 2>/dev/null
      rm -f "$FLAG"; break
    fi
  fi
  sleep 5
done
/usr/bin/pmset -a disablesleep 0
WATCHDOG

# ---------- menu bar icon (JavaScript for Automation, built into macOS) ----------
cat > "$DIR/menubar.js" <<'MENUBAR'
ObjC.import('Cocoa');

const DIR = $.NSHomeDirectory().js + '/.insomnia';
const FLAG = DIR + '/on';
const REASON = DIR + '/reason';
const fm = $.NSFileManager.defaultManager;
const sys = Application.currentApplication();
sys.includeStandardAdditions = true;

const app = $.NSApplication.sharedApplication;
app.setActivationPolicy($.NSApplicationActivationPolicyAccessory);

const item = $.NSStatusBar.systemStatusBar.statusItemWithLength($.NSVariableStatusItemLength);
let since = new Date();

function isOn() { return fm.fileExistsAtPath(FLAG); }
function reason() {
  if (!fm.fileExistsAtPath(REASON)) return '';
  return $.NSString.stringWithContentsOfFileEncodingError(REASON, $.NSUTF8StringEncoding, null).js.trim();
}
function timeStr(d) {
  return d.toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' });
}

function setIcon(on) {
  let img = null;
  try { img = $.NSImage.imageWithSystemSymbolNameAccessibilityDescription(on ? 'eye' : 'eye.slash', 'Insomnia'); } catch (e) {}
  if (img && !img.isNil()) {
    img.setTemplate(true);
    item.button.setImage(img);
    item.button.setTitle('');
  } else {
    item.button.setTitle(on ? '◉' : '◌');
  }
}

ObjC.registerSubclass({
  name: 'InsomniaTarget',
  methods: {
    'toggle:': { types: ['void', ['id']], implementation: function () {
      if (isOn()) {
        fm.removeItemAtPathError(FLAG, null);      // watcher restores sleep within ~5s
      } else {
        turnOn();
      }
      refresh();
    }},
    'quit:': { types: ['void', ['id']], implementation: function () {
      fm.removeItemAtPathError(FLAG, null);
      app.terminate(null);
    }},
    'tick:': { types: ['void', ['id']], implementation: function () { refresh(); } }
  }
});
const target = $.InsomniaTarget.alloc.init;

function turnOn() {
  const pid = $.NSProcessInfo.processInfo.processIdentifier;
  fm.removeItemAtPathError(REASON, null);
  $('').writeToFileAtomicallyEncodingError(FLAG, true, $.NSUTF8StringEncoding, null);
  try {
    sys.doShellScript(
      "nohup /bin/bash '" + DIR + "/watchdog.sh' '" + FLAG + "' " + pid + " '" + REASON + "' >/dev/null 2>&1 &",
      { administratorPrivileges: true, withPrompt: 'Insomnia needs your password to keep your Mac awake with the lid closed.' }
    );
    since = new Date();
  } catch (e) {
    fm.removeItemAtPathError(FLAG, null);        // cancelled
  }
}

// ----- menu -----
const menu = $.NSMenu.alloc.init;
menu.setAutoenablesItems(false);
try { menu.setAppearance($.NSAppearance.appearanceNamed($.NSAppearanceNameAqua)); } catch (e) {}

function addItem(title, action, enabled) {
  const mi = $.NSMenuItem.alloc.initWithTitleActionKeyEquivalent(title, action || null, '');
  if (action) mi.setTarget(target);
  mi.setEnabled(enabled !== false);
  menu.addItem(mi);
  return mi;
}

function rgb(r, g, b, a) { return $.NSColor.colorWithSRGBRedGreenBlueAlpha(r / 255, g / 255, b / 255, a === undefined ? 1 : a); }
const INK = rgb(12, 12, 20), MUTED = rgb(144, 144, 160), GREEN = rgb(24, 160, 88), GREY = rgb(150, 150, 165);

function makeLabel(text, size, weight, color, x, y, w, h) {
  const f = $.NSTextField.labelWithString(text);
  f.setFont($.NSFont.systemFontOfSizeWeight(size, weight));
  f.setTextColor(color);
  f.setFrame($.NSMakeRect(x, y, w, h));
  return f;
}

// Custom header card (falls back to plain text rows if anything fails)
let ui = null;
try {
  const W = 264, H = 98;
  const view = $.NSView.alloc.initWithFrame($.NSMakeRect(0, 0, W, H));

  // Title in a serif face, like the website
  const title = $.NSTextField.labelWithString('Insomnia');
  let serif = null;
  ['NewYork-Regular', 'Georgia', 'TimesNewRomanPSMT'].forEach(function (n) {
    if (!serif || serif.isNil()) serif = $.NSFont.fontWithNameSize(n, 23);
  });
  title.setFont(serif && !serif.isNil() ? serif : $.NSFont.systemFontOfSizeWeight(21, 0.4));
  title.setTextColor(INK);
  title.setFrame($.NSMakeRect(16, 60, W - 32, 30));

  const dot = makeLabel('\u25CF', 13, 0.0, GREY, 15, 36, 18, 20);

  const statusL = makeLabel('', 13.5, 0.0, INK, 33, 36, W - 49, 20);
  const detailL = makeLabel('', 11.5, 0.0, MUTED, 16, 14, W - 32, 16);

  view.addSubview(title);
  view.addSubview(dot);
  view.addSubview(statusL);
  view.addSubview(detailL);

  const hi = $.NSMenuItem.alloc.init;
  hi.setView(view);
  menu.addItem(hi);

  ui = {
    set: function (on, statusText, detailText) {
      dot.setTextColor(on ? GREEN : GREY);
      statusL.setStringValue(statusText);
      detailL.setStringValue(detailText);
    }
  };
} catch (e) {
  const header = addItem('Insomnia', null, false);
  const st = addItem('', null, false);
  const dt = addItem('', null, false);
  ui = {
    set: function (on, statusText, detailText) {
      st.setTitle((on ? '●  ' : '○  ') + statusText);
      dt.setTitle(detailText);
    }
  };
}

menu.addItem($.NSMenuItem.separatorItem);
const toggle = addItem('', 'toggle:');
menu.addItem($.NSMenuItem.separatorItem);
addItem('Quit and let it sleep', 'quit:');
item.setMenu(menu);

function refresh() {
  const on = isOn();
  setIcon(on);
  if (on) {
    ui.set(true, 'Awake: lid can close', 'Since ' + timeStr(since) + ' \u00b7 turns off at 20% battery');
    toggle.setTitle('Let it sleep');
  } else {
    const r = reason();
    ui.set(false, 'Sleeping normally', r === 'battery' ? 'Turned off: battery reached 20%' : 'Closing the lid will sleep your Mac');
    toggle.setTitle('Keep awake\u2026');
  }
}

refresh();
$.NSTimer.scheduledTimerWithTimeIntervalTargetSelectorUserInfoRepeats(3, target, 'tick:', $(), true);
app.run;
MENUBAR

# ---------- start ----------
# Stop an older Insomnia icon if one is running
pkill -f "$DIR/menubar.js" 2>/dev/null || true
sleep 0.3

touch "$FLAG"
nohup /usr/bin/osascript -l JavaScript "$DIR/menubar.js" >/dev/null 2>&1 &
MENU_PID=$!
disown "$MENU_PID" 2>/dev/null || true

echo "  Enter your Mac password (it won't show as you type):"
if ! sudo -v < /dev/tty; then
  rm -f "$FLAG"; kill "$MENU_PID" 2>/dev/null || true
  echo "  Cancelled. Nothing was changed."; exit 1
fi
sudo -b nohup /bin/bash "$DIR/watchdog.sh" "$FLAG" "$MENU_PID" "$DIR/reason" >/dev/null 2>&1

sleep 2
if [ "$(pmset -g | awk '/SleepDisabled/{print $2}')" != "1" ] || ! kill -0 "$MENU_PID" 2>/dev/null; then
  echo ""
  echo "  ✗ Insomnia did not start. Running the menu bar icon to show the error:"
  /usr/bin/osascript -l JavaScript "$DIR/menubar.js" >"$DIR/error.log" 2>&1 &
  DPID=$!
  sleep 3
  kill "$DPID" 2>/dev/null || true
  head -8 "$DIR/error.log" | sed 's/^/    /'
  sudo pmset -a disablesleep 0 2>/dev/null || true
  rm -f "$FLAG"
  exit 1
fi

echo ""
echo "  ✓ Insomnia is on. Look for the eye icon in your menu bar."
echo "    Close the lid whenever you like. Your tasks keep running."
echo "    Turns itself off at 20% battery. Click the eye to turn it off."
echo ""
