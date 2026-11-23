#!/usr/bin/osascript

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Open 1Password Menu
# @raycast.mode silent

# Optional parameters:
# @raycast.icon 🔑
# @raycast.description Open the 1Password menu bar item, e.g. to approve a pending SSH key request.

# Needs Raycast in System Settings → Privacy & Security → Accessibility.

# An Accessibility "click" on a menu bar item blocks until the menu closes, so
# post a real mouse click instead and put the cursor back.
try
	tell application "System Events" to tell process "1Password"
		set {ex, ey} to position of menu bar item 1 of menu bar 2
		set {ew, eh} to size of menu bar item 1 of menu bar 2
	end tell
	-- Whole numbers, so the shell command never gets a locale's decimal comma.
	set cx to round (ex + ew / 2)
	set cy to round (ey + eh / 2)
	do shell script "osascript -l JavaScript -e 'ObjC.import(\"CoreGraphics\"); const back = $.CGEventGetLocation($.CGEventCreate(null)); const p = {x: " & cx & ", y: " & cy & "}; [5, 1, 2].forEach(t => $.CGEventPost(0, $.CGEventCreateMouseEvent(null, t, p, 0))); $.CGWarpMouseCursorPosition(back)'"
on error errMsg number errNum
	return "Error " & errNum & ": " & errMsg
end try
