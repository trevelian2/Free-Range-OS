// The desktop a new user sees the first time they sign in.

// Taskbar: full width, slim, along the bottom, with the apps in the middle.
var panel = new Panel;
panel.location = "bottom";
panel.height = 2 * Math.ceil(gridUnit * 2.4 / 2);
panel.floating = false;

panel.addWidget("org.kde.plasma.panelspacer");

// Start button
var menu = panel.addWidget("org.kde.plasma.kickoff");
menu.currentConfigGroup = ["General"];
menu.writeConfig("icon", "freerange-menu");

// Pinned and open apps
var tasks = panel.addWidget("org.kde.plasma.icontasks");
tasks.currentConfigGroup = ["General"];
tasks.writeConfig("launchers", [
    "preferred://filemanager",
    "applications:__BROWSER__",
    "applications:freerange-store.desktop",
    "applications:steam.desktop"
]);

panel.addWidget("org.kde.plasma.panelspacer");
panel.addWidget("org.kde.plasma.systemtray");

// Clock: 3:45 PM and 12/28/2026
var clock = panel.addWidget("org.kde.plasma.digitalclock");
clock.currentConfigGroup = ["Appearance"];
clock.writeConfig("use24hFormat", 0);
clock.writeConfig("dateFormat", "custom");
clock.writeConfig("customDateFormat", "M/d/yyyy");

panel.addWidget("org.kde.plasma.showdesktop");

// Wallpaper
var all = desktopsForActivity(currentActivity());
for (var i = 0; i < all.length; i++) {
    all[i].wallpaperPlugin = "org.kde.image";
    all[i].currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    all[i].writeConfig("Image", "file:///usr/share/wallpapers/FreeRange/");
}
