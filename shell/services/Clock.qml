pragma Singleton
import QtQuick
import Quickshell
import qs.config

Singleton {
    readonly property date now: clock.date
    SystemClock {
        id: clock
        precision: Settings.s.clockSeconds ? SystemClock.Seconds : SystemClock.Minutes
    }
}
