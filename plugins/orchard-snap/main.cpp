// orchard-snap: window handling Hyprland 0.57 doesn't do the Mac way, and Lua can't reach.
//  - X11 apps that draw their own title bar (Steam, …) can be dragged and resized by it: Hyprland
//    advertises _NET_WM_MOVERESIZE to X clients but never handles the request
//  - floating windows resize from the edge you grab (one axis on a side, both on a corner), with
//    the matching cursor, measured around the whole window including its title bar. Hyprland's
//    own resize_on_border always takes the nearest corner and stops at the title bar.
//  - a window dragged by its title bar stops at the menu bar
//  - letting go at the very top of a screen calls the Lua function `orchard_snap_top(address)`
//    (orchard.lua maximises the window there)
//  - focusing a fullscreen app puts the other windows of its screen back behind it: Hyprland lets
//    every new floating window (all of them, in orchard) stay above fullscreen forever
//  - an app's own minimise button (xdg set_minimized / X11 iconify) posts the same `minimized`
//    event a taskbar's request does; Hyprland 0.57 drops the app's request on the floor
#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/Compositor.hpp>
#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/desktop/view/window/WindowPresentation.hpp>
#include <hyprland/src/desktop/state/WindowState.hpp>
#include <hyprland/src/workspace/HLWorkspace.hpp>
#include <hyprland/src/output/Monitor.hpp>
#include <hyprland/src/state/MonitorState.hpp>
#include <hyprland/src/event/EventBus.hpp>
#include <hyprland/src/layout/LayoutManager.hpp>
#include <hyprland/src/layout/supplementary/DragController.hpp>
#include <hyprland/src/layout/target/Target.hpp>
#include <hyprland/src/managers/input/InputManager.hpp>
#include <hyprland/src/managers/fullscreen/FullscreenController.hpp>
#include <hyprland/src/managers/eventLoop/EventLoopManager.hpp>
#include <hyprland/src/pointer/cursor/CursorShapeOverrideController.hpp>
#include <hyprland/src/render/decorations/DecorationPositioner.hpp>
#include <hyprland/src/ipc/s2/S2.hpp>
#include <hyprland/src/xwayland/XWayland.hpp>
#include <hyprland/src/xwayland/XSurface.hpp>
#include <hyprland/src/protocols/core/Compositor.hpp>
#include <linux/input-event-codes.h>
#include <xcb/xcb.h>
#include <format>

inline HANDLE PHANDLE = nullptr;

using namespace Layout;

namespace {
    constexpr double    GRAB   = 10; // px outside the window that grab its edge
    constexpr double    CORNER = 20; // px along each edge, from a corner, that grab the corner

    PHLWINDOWREF        g_window; // the window being moved, while a move-drag runs
    bool                g_queued    = false;
    uint8_t             g_hoverEdge = CORNER_NONE;
    CHyprSignalListener g_move, g_button, g_ended;
    CFunctionHook*      g_clientMessageHook = nullptr;
    CHyprSignalListener g_open, g_active;
    std::vector<std::pair<PHLWINDOWREF, CHyprSignalListener>> g_stateListeners;
    void*               g_windowForXID      = nullptr;

    bool                usable(const PHLWINDOW& w) {
        return validMapped(w) && !w->isHidden() && w->m_workspace && w->m_workspace->visible() && !Fullscreen::controller()->isFullscreen(w);
    }

    // the window as you see its frame: surface + title bar (reserved decorations) + border.
    // getFullWindowBoundingBox also counts the drop shadow, which reaches far beyond the frame.
    CBox frameBox(const PHLWINDOW& w) {
        const auto MAIN = w->getWindowMainSurfaceBox();
        const auto RES  = g_pDecorationPositioner->getWindowDecorationReserved(w);
        const auto B    = sc<double>(w->presentation().borderSize());
        return {MAIN.x - RES.topLeft.x - B, MAIN.y - RES.topLeft.y - B, MAIN.width + RES.topLeft.x + RES.bottomRight.x + 2 * B,
                MAIN.height + RES.topLeft.y + RES.bottomRight.y + 2 * B};
    }

    const char* cursorFor(uint8_t edge) {
        switch (edge) {
            case CORNER_TOP: return "n-resize";
            case CORNER_BOTTOM: return "s-resize";
            case CORNER_LEFT: return "w-resize";
            case CORNER_RIGHT: return "e-resize";
            case CORNER_TOPLEFT: return "nw-resize";
            case CORNER_TOPRIGHT: return "ne-resize";
            case CORNER_BOTTOMLEFT: return "sw-resize";
            case CORNER_BOTTOMRIGHT: return "se-resize";
            default: return "default";
        }
    }

    // the floating window whose edge zone is under the pointer, and which edge; a window drawn on
    // top of that spot wins (its content covers the zone)
    std::pair<PHLWINDOW, uint8_t> edgeAt(const Vector2D& p) {
        const auto& WINDOWS = Desktop::windowState()->windows();
        for (auto it = WINDOWS.rbegin(); it != WINDOWS.rend(); ++it) {
            const auto& w = *it;
            if (!usable(w) || !w->isFloating())
                continue;
            const auto FULL = frameBox(w);
            if (FULL.containsPoint(p))
                return {nullptr, CORNER_NONE};
            const CBox OUTER = {FULL.x - GRAB, FULL.y - GRAB, FULL.width + 2 * GRAB, FULL.height + 2 * GRAB};
            if (!OUTER.containsPoint(p))
                continue;
            uint8_t edge = CORNER_NONE;
            if (p.y < FULL.y + CORNER)
                edge |= CORNER_TOP;
            else if (p.y > FULL.y + FULL.height - CORNER)
                edge |= CORNER_BOTTOM;
            if (p.x < FULL.x + CORNER)
                edge |= CORNER_LEFT;
            else if (p.x > FULL.x + FULL.width - CORNER)
                edge |= CORNER_RIGHT;
            return {w, edge};
        }
        return {nullptr, CORNER_NONE};
    }

    void setHover(uint8_t edge) {
        if (edge == g_hoverEdge)
            return;
        g_hoverEdge = edge;
        if (edge == CORNER_NONE)
            Pointer::Cursor::overrideController->unsetOverride(Pointer::Cursor::CURSOR_OVERRIDE_WINDOW_EDGE);
        else
            Pointer::Cursor::overrideController->setOverride(cursorFor(edge), Pointer::Cursor::CURSOR_OVERRIDE_WINDOW_EDGE);
    }

    // keep the top of the window (title bar included) at or below the top of the work area
    void clamp(const PHLWINDOW& w) {
        if (!validMapped(w) || !w->isFloating())
            return;
        const auto MON = w->m_monitor.lock();
        if (!MON)
            return;
        const auto WORK = MON->logicalBoxMinusReserved();
        const auto FULL = frameBox(w);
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
        if (!TARGET) {
            setHover(edgeAt(g_pInputManager->getMouseCoordsInternal()).second);
            return;
        }
        if (DRAG->mode() != MBIND_MOVE)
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

    void onButton(const IPointer::SButtonEvent& e, Event::SCallbackInfo& info) {
        if (e.button != BTN_LEFT || e.state != WL_POINTER_BUTTON_STATE_PRESSED || g_layoutManager->dragController()->target())
            return;
        const auto [w, edge] = edgeAt(g_pInputManager->getMouseCoordsInternal());
        if (!w || edge == CORNER_NONE)
            return;
        g_layoutManager->beginDragTarget(w->layoutTarget(), MBIND_RESIZE, sc<eRectCorner>(edge));
        info.cancelled = true;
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

    // ---- fullscreen apps cover the screen again when you return to them ---------------------
    void onActive(const PHLWINDOW& w) {
        if (!validMapped(w) || !w->m_workspace)
            return;
        const auto FS = Fullscreen::controller()->getFullscreenWindow(w->m_workspace);
        if (!FS || FS != w)
            return;
        std::vector<PHLWINDOW> over;
        for (const auto& o : Desktop::windowState()->windows())
            if (o != w && validMapped(o) && o->m_workspace == w->m_workspace && o->isAllowedOverFullscreen() && !(o->m_state & Desktop::View::WINDOW_STATE_PINNED))
                over.push_back(o);
        for (const auto& o : over)
            Desktop::windowState()->lower(o); // also clears "allowed over fullscreen" and fades it out
    }

    // ---- app-requested minimise ----------------------------------------------------------------
    void watchState(const PHLWINDOW& w) {
        std::erase_if(g_stateListeners, [](const auto& p) { return p.first.expired(); });
        const PHLWINDOWREF REF = w;
        g_stateListeners.emplace_back(REF, w->backend().m_events.stateRequest.listen([REF](const Desktop::View::SBackendStateRequest& r) {
            const auto W = REF.lock();
            if (!W || !r.minimized.value_or(false) || !validMapped(W))
                return;
            IPC::Socket2::sock()->postEvent({.event = "minimized", .data = std::format("{:x},1", reinterpret_cast<uintptr_t>(W.get()))});
            Event::bus()->m_events.window.minimize.emit(W, true);
        }));
    }

    // ---- X11 _NET_WM_MOVERESIZE --------------------------------------------------------------
    // EWMH directions: 0 top-left … 7 left clockwise, 8 move, 9/10 keyboard size/move, 11 cancel
    constexpr uint8_t EWMH_EDGES[8] = {CORNER_TOPLEFT, CORNER_TOP, CORNER_TOPRIGHT, CORNER_RIGHT, CORNER_BOTTOMRIGHT, CORNER_BOTTOM, CORNER_BOTTOMLEFT, CORNER_LEFT};

    PHLWINDOW windowForX11(void* xwm, xcb_window_t xid) {
        if (!g_windowForXID)
            return nullptr;
        // CXWM::windowForXID(xid) called through its address: the hidden return slot comes first,
        // then `this`, which is exactly a free function's layout (Itanium C++ ABI)
        using Fn         = SP<CXWaylandSurface> (*)(void*, xcb_window_t);
        const auto XSURF = reinterpret_cast<Fn>(g_windowForXID)(xwm, xid);
        if (!XSURF)
            return nullptr;
        const auto SURFACE = XSURF->m_surface.lock();
        if (!SURFACE)
            return nullptr;
        for (const auto& w : Desktop::windowState()->windows())
            if (w->resource() == SURFACE)
                return w;
        return nullptr;
    }

    void hkHandleClientMessage(void* xwm, xcb_client_message_event_t* e) {
        if (e->type == HYPRATOMS["_NET_WM_MOVERESIZE"]) {
            const uint32_t DIR = e->data.data32[2];
            if (DIR == 11) {
                g_layoutManager->endDragTarget();
                return;
            }
            const auto W = windowForX11(xwm, e->window);
            if (!W || !usable(W) || g_layoutManager->dragController()->target())
                return;
            if (DIR == 8)
                g_layoutManager->beginDragTarget(W->layoutTarget(), MBIND_MOVE, std::nullopt, true);
            else if (DIR < 8)
                g_layoutManager->beginDragTarget(W->layoutTarget(), MBIND_RESIZE, sc<eRectCorner>(EWMH_EDGES[DIR]), true);
            return;
        }
        reinterpret_cast<void (*)(void*, xcb_client_message_event_t*)>(g_clientMessageHook->m_original)(xwm, e);
    }

    void* findFn(const std::string& name, const std::string& demangled) {
        for (const auto& m : HyprlandAPI::findFunctionsByName(PHANDLE, name))
            if (m.demangled.contains(demangled))
                return m.address;
        return nullptr;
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

    g_move   = Event::bus()->m_events.input.mouse.move.listen([](Vector2D, Event::SCallbackInfo&) { onMove(); });
    g_button = Event::bus()->m_events.input.mouse.button.listen([](IPointer::SButtonEvent e, Event::SCallbackInfo& info) { onButton(e, info); });
    g_ended  = g_layoutManager->dragController()->m_events.ended.listen([] { onEnded(); });
    g_open   = Event::bus()->m_events.window.open.listen([](PHLWINDOW w) { watchState(w); });
    g_active = Event::bus()->m_events.window.active.listen([](PHLWINDOW w, Desktop::eFocusReason) { onActive(w); });
    for (const auto& w : Desktop::windowState()->windows())
        watchState(w);

    // X11 move/resize requests: only when both functions are found, otherwise leave X11 alone
    const auto HCM  = findFn("handleClientMessage", "CXWM::handleClientMessage");
    g_windowForXID  = findFn("windowForXID", "CXWM::windowForXID");
    if (HCM && g_windowForXID) {
        g_clientMessageHook = HyprlandAPI::createFunctionHook(PHANDLE, HCM, reinterpret_cast<void*>(&hkHandleClientMessage));
        if (!g_clientMessageHook || !g_clientMessageHook->hook())
            g_clientMessageHook = nullptr;
    }

    return {"orchard-snap", "Mac-style window edges and drags for orchard", "orchard", "0.2"};
}

APICALL EXPORT void PLUGIN_EXIT() {
    g_move.reset();
    g_button.reset();
    g_ended.reset();
    g_open.reset();
    g_active.reset();
    g_stateListeners.clear();
    if (g_hoverEdge != CORNER_NONE)
        Pointer::Cursor::overrideController->unsetOverride(Pointer::Cursor::CURSOR_OVERRIDE_WINDOW_EDGE);
}
