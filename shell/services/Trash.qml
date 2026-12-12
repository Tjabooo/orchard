pragma Singleton
import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import qs.config

Singleton {
    readonly property bool full: files.count > 0
    readonly property int count: files.count
    FolderListModel {
        id: files
        folder: "file://" + Settings.home + "/.local/share/Trash/files"
        showHidden: true
        showDirs: true
    }
    function empty() {
        Quickshell.execDetached(["sh", "-c", "rm -rf \"$HOME/.local/share/Trash/files/\"* \"$HOME/.local/share/Trash/files/\".[!.]* \"$HOME/.local/share/Trash/info/\"*"])
        Shell.sound("trash")
    }
}
