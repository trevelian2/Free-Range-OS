// The desktop a new user sees the first time they sign in.

// Taskbar: full width, slim, along the bottom, with the apps in the middle.
var panel = new Panel;
panel.location = "bottom";
panel.height = 44;
panel.floating = false;

panel.addWidget("org.kde.plasma.panelspacer");

var start = panel.addWidget("org.freerange.start");
start.globalShortcut = "Alt+F1";

// Pinned and open apps
var tasks = panel.addWidget("org.kde.plasma.icontasks");
tasks.currentConfigGroup = ["General"];
tasks.writeConfig("launchers", [
    "applications:org.kde.dolphin.desktop",
    "applications:__BROWSER__",
    "applications:freerange-store.desktop",
    "applications:freerange-games.desktop",
    "applications:__MAIL__"
]);
tasks.writeConfig("iconSpacing", 1);

panel.addWidget("org.kde.plasma.panelspacer");

// Sound and network by the clock. Everything else waits behind the arrow.
var tray = panel.addWidget("org.kde.plasma.systemtray");
var inside = desktopById(tray.readConfig("SystrayContainmentId"));
if (inside) {
    inside.currentConfigGroup = ["General"];
    inside.writeConfig("shownItems", ["org.kde.plasma.networkmanagement", "org.kde.plasma.volume", "org.kde.plasma.battery"]);
    inside.writeConfig("hiddenItems", ["org.kde.plasma.brightness", "org.kde.plasma.clipboard", "org.kde.plasma.keyboardlayout", "org.kde.plasma.devicenotifier", "org.kde.plasma.printmanager", "org.kde.kscreen", "org.kde.plasma.cameraindicator", "org.kde.plasma.manage-inputmethod", "org.kde.plasma.weather"]);
}

panel.addWidget("org.freerange.clock");

// Wallpaper and desktop icons
var all = desktopsForActivity(currentActivity());
for (var i = 0; i < all.length; i++) {
    all[i].wallpaperPlugin = "org.kde.image";
    all[i].currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    all[i].writeConfig("Image", "file:///usr/share/wallpapers/FreeRange/");
    all[i].currentConfigGroup = ["General"];
    all[i].writeConfig("iconSize", 2);
    all[i].writeConfig("sortMode", 2);
    all[i].writeConfig("sortDesc", false);
    all[i].writeConfig("sortDirsFirst", false);
    all[i].writeConfig("arrangement", 1);
    all[i].writeConfig("alignment", 0);
    all[i].writeConfig("toolTips", false);
}
