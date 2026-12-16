// The DeX-style desktop: one panel along the bottom edge, launcher first, then the window list, the tray and the
// clock, with the first applications pinned; and the desktop itself carrying the owner's own wallpaper.
//
// Plasma expands this file into real containments when the look-and-feel is applied, which is the difference between
// a panel Plasma owns and a hand-written appletsrc that only looked like one (measured 2026-12-16).
var panel = new Panel("org.kde.panel")
panel.location = "bottom"
panel.height = 44
panel.addWidget("org.kde.plasma.kickoff")
var tasks = panel.addWidget("org.kde.plasma.taskmanager")
tasks.currentConfigGroup = ["General"]
tasks.writeConfig("launchers", "applications:firefox-esr.desktop,applications:org.kde.dolphin.desktop,applications:org.kde.konsole.desktop,applications:org.kde.kate.desktop")
panel.addWidget("org.kde.plasma.systemtray")
// Our own clock, not Plasma's digitalclock: the stock widget drew the time twice ("1:31 PM" over "١:٣١ م") and
// neither showDate nor LC_TIME changed it on the c41f6a0 and 8a6326d images. The replacement is a plasmoid we ship
// (desktop/plasma-applets/org.sakhros.clock): one row, the time only, Arabic-Indic digits in an Arabic session.
panel.addWidget("org.sakhros.clock")

// The desktop background: the owner's own image - a palm with Arabic calligraphy on dark grey - cropped to 16:10 and
// 16:9 with the palm centred. Color is the palette tone (#23262a, written as its three components), so that if the
// image is ever missing Plasma paints our dark grey rather than falling back to Debian's purple.
//
// Measured on the bbe718a image at 1280x800: the wallpaperPlugin and Color writes below take effect, but the Image
// write does not persist - the live containment came up with wallpaperplugin=org.kde.image and no Image key, and the
// desktop painted Plasma's default purple. The image is landed by /usr/local/bin/sakhros-wallpaper, run from
// /etc/xdg/autostart once the session is up. Both are kept: this sets the plugin, that sets the picture.
var desktops = desktopsForActivity(currentActivity())
for (var i = 0; i < desktops.length; i++) {
    desktops[i].wallpaperPlugin = "org.kde.image"
    desktops[i].currentConfigGroup = ["Wallpaper", "org.kde.image", "General"]
    desktops[i].writeConfig("Color", "35,38,42")
    desktops[i].writeConfig("Image", "file:///usr/share/wallpapers/sakhr/sakhr-wall-1920x1080.jpg")
}
