// orchard-snap: two small things Hyprland's Lua config can't do on its own, because Lua never
// hears about window drags.
//  - a window dragged by its title bar can't go up under the menu bar (it stops at the edge,
//    like on a Mac)
//  - letting go with the pointer at the very top of a screen fills the screen (Windows'
//    drag-to-top): it calls the Lua function `orchard_snap_top(address)` if the config has one
#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/Compositor.hpp>
#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/output/Monitor.hpp>
#include <hyprland/src/state/MonitorState.hpp>
#include <hyprland/src/event/EventBus.hpp>
#include <hyprland/src/layout/LayoutManager.hpp>
#include <hyprland/src/layout/supplementary/DragController.hpp>
#include <hyprland/src/layout/target/Target.hpp>
#include <hyprland/src/managers/input/InputManager.hpp>
#include <hyprland/src/managers/eventLoop/EventLoopManager.hpp>
#include <format>

inline HANDLE PHANDLE = nullptr;

namespace {
    PHLWINDOWREF        g_window;   // the window being moved, while a move-drag runs
    bool                g_queued = false;
    CHyprSignalListener g_move, g_ended;

    // keep the top of the window (title bar included) at or below the top of the work area
    void clamp(const PHLWINDOW& w) {
        if (!validMapped(w) || !w->isFloating())
            return;
        const auto MON = w->m_monitor.lock();
        if (!MON)
            return;
        const auto WORK = MON->logicalBoxMinusReserved();
        const auto FULL = w->getFullWindowBoundingBox();
        const auto OVER = WORK.y - FULL.y;
        if (OVER <= 0.5)
            return;
        auto target = w->layoutTarget();
        if (!target)
            return;
        auto box = target->position();
        box.y += OVER;
        target->setPositionGlobal(box);
        target->warpPositionSize();
    }

    void onMove() {
        const auto& DRAG   = g_layoutManager->dragController();
        const auto  TARGET = DRAG->target();
        if (!TARGET || DRAG->mode() != MBIND_MOVE)
            return;
        const auto W = TARGET->window();
        if (!W || !W->isFloating())
            return;
        g_window = W;
        // the drag sets the new position after this event; correct it right after
        if (g_queued)
            return;
        g_queued = true;
        g_pEventLoopManager->doLater([] {
            g_queued = false;
            if (auto w = g_window.lock())
                clamp(w);
        });
    }

    void onEnded() {
        auto w = g_window.lock();
        g_window.reset();
        if (!validMapped(w))
            return;
        const auto MOUSE = g_pInputManager->getMouseCoordsInternal();
        const auto MON   = State::monitorState()->query().vec(MOUSE).run();
        if (MON && MOUSE.y <= MON->m_position.y + 2) {
            const auto ADDR = std::format("0x{:x}", reinterpret_cast<uintptr_t>(w.get()));
            g_pEventLoopManager->doLater([ADDR] {
                HyprlandAPI::invokeHyprctlCommand("eval", std::format("if orchard_snap_top then orchard_snap_top(\"{}\") end", ADDR));
            });
            return;
        }
        clamp(w);
    }
}

APICALL EXPORT std::string PLUGIN_API_VERSION() {
    return HYPRLAND_API_VERSION;
}

APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE handle) {
    PHANDLE = handle;
    if (std::string{__hyprland_api_get_hash()} != std::string{__hyprland_api_get_client_hash()}) {
        HyprlandAPI::addNotification(PHANDLE, "[orchard-snap] built for another Hyprland: run `orchard build-plugins`", CHyprColor{1.0, 0.2, 0.2, 1.0}, 5000);
        throw std::runtime_error("[orchard-snap] version mismatch");
    }
    g_move  = Event::bus()->m_events.input.mouse.move.listen([](Vector2D, Event::SCallbackInfo&) { onMove(); });
    g_ended = g_layoutManager->dragController()->m_events.ended.listen([] { onEnded(); });
    return {"orchard-snap", "Keeps dragged windows below the menu bar; drag to the top to fill the screen", "orchard", "0.1"};
}

APICALL EXPORT void PLUGIN_EXIT() {
    g_move.reset();
    g_ended.reset();
}
