pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Services.Pipewire
import qs.config

// The notification daemon (org.freedesktop.Notifications): banners + Notification Center.
Singleton {
    id: root

    // newest first; each: { id, n (Notification), app, title, body, icon, image, time, urgency, actions }
    property var list: []
    property var banners: []          // currently showing as banners (subset of list ids)

    // Screen sharing = the Hyprland portal feeds a video stream to something other than an
    // always-on recorder (OBS keeps a capture running on some machines, so "any cast" is useless).
    readonly property var recorders: /^(obs|gpu-screen-recorder|wf-recorder)/i
    readonly property var screenReaders: Pipewire.linkGroups.values
        .filter(g => g.source && g.target && /xdg-desktop-portal/i.test(g.source.name)).map(g => g.target.name)
    readonly property bool screenShared: screenReaders.some(name => !root.recorders.test(name))
    // apps whose banners stay quiet while the screen is shared (they still land in Notification Center)
    function hiddenWhileSharing(n) {
        if (!Settings.s.hideChatWhenSharing || !root.screenShared) return false
        return /^(discord|vesktop|webcord|vencord)/i.test(n.desktopEntry || n.appName || "")
    }

    function appIcon(n) {
        if (n.appIcon) return n.appIcon.startsWith("/") || n.appIcon.startsWith("file:") || n.appIcon.startsWith("image:")
            ? n.appIcon : Quickshell.iconPath(n.appIcon, true)
        const e = n.desktopEntry ? DesktopEntries.byId(n.desktopEntry) : DesktopEntries.heuristicLookup(n.appName)
        return e ? Apps.entryIcon(e) : ""
    }

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true
        onNotification: n => {
            n.tracked = true
            const item = {
                id: n.id, n: n,
                app: n.appName || "Notification",
                title: n.summary, body: n.body,
                icon: root.appIcon(n), image: n.image || "",
                time: new Date(), urgency: n.urgency,
                actions: n.actions
            }
            root.list = [item].concat(root.list.filter(x => x.id !== n.id)).slice(0, 80)
            if ((!Settings.s.doNotDisturb || n.urgency === NotificationUrgency.Critical) && !root.hiddenWhileSharing(n)) {
                root.banners = [n.id].concat(root.banners.filter(x => x !== n.id)).slice(0, 4)
                Shell.sound("message")
            }
            n.closed.connect(() => root.forget(n.id))
        }
    }

    function forget(id) {
        list = list.filter(x => x.id !== id)
        banners = banners.filter(x => x !== id)
    }
    function hideBanner(id) { banners = banners.filter(x => x !== id) }
    function dismiss(item) {
        if (!item) return
        try { item.n.dismiss() } catch (e) {}
        forget(item.id)
    }
    function clearApp(app) { for (const it of list.filter(x => x.app === app)) dismiss(it) }
    function clearAll() { for (const it of list.slice()) dismiss(it) }
    function invoke(item, action) {
        try {
            if (action) action.invoke()
            else if (item.actions && item.actions.length) {
                const d = item.actions.find(a => a.identifier === "default")
                if (d) d.invoke()
            }
        } catch (e) {}
        if (item.n && !item.n.resident) dismiss(item)
        else hideBanner(item.id)
    }
    function get(id) { return list.find(x => x.id === id) ?? null }

    // grouped for Notification Center: [{ app, items: [...] }]
    readonly property var groups: {
        const g = []
        for (const it of list) {
            let grp = g.find(x => x.app === it.app)
            if (!grp) { grp = { app: it.app, icon: it.icon, items: [] }; g.push(grp) }
            grp.items.push(it)
        }
        return g
    }

    function ago(d) {
        const s = Math.floor((Clock.now - d) / 1000)
        if (s < 60) return "now"
        if (s < 3600) return Math.floor(s / 60) + "m ago"
        if (s < 86400) return Math.floor(s / 3600) + "h ago"
        return Qt.formatDate(d, "ddd")
    }
}
