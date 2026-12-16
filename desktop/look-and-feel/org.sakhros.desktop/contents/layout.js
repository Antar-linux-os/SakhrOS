// The DeX-style desktop: one panel along the bottom edge, launcher first, then the window list, the tray and the
// clock, with the first applications pinned. Plasma expands this file into a real containment when the look-and-feel
// is applied, which is the difference between a panel Plasma owns and a hand-written appletsrc that only looks like
// one (measured 2026-12-16: without a layout the shell runs and the screen stays black).
var panel = new Panel("org.kde.panel")
panel.location = "bottom"
panel.height = 44
panel.addWidget("org.kde.plasma.kickoff")
var tasks = panel.addWidget("org.kde.plasma.taskmanager")
tasks.currentConfigGroup = ["General"]
tasks.writeConfig("launchers", "applications:firefox-esr.desktop,applications:org.kde.dolphin.desktop,applications:org.kde.konsole.desktop,applications:org.kde.kate.desktop")
panel.addWidget("org.kde.plasma.systemtray")
panel.addWidget("org.kde.plasma.digitalclock")
