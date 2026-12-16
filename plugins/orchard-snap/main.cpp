// orchard-snap: window handling Hyprland 0.57 doesn't do the Mac way, and Lua can't reach.
//  - floating windows resize from the edge you grab (one axis on a side, both at a corner), with
//    the matching cursor. The grab band follows the visible frame (title bar included): a few px
//    outside it and a few px in, a little more at the corners. Hyprland's own resize_on_border
//    always takes the nearest corner and stops at the title bar.
//  - X11 apps that draw their own title bar (Steam, …) can be dragged and resized by it: Hyprland
//    advertises _NET_WM_MOVERESIZE to X clients but never handles the request
//  - a window dragged by its title bar stops at the menu bar
//  - letting go of a title-bar drag on the menu bar (the screen's reserved top) calls the Lua
//    function `orchard_snap_top(address)` (orchard.lua fills the screen with the window)
//  - picking a fullscreen app puts the other windows of its workspace behind it: Hyprland draws
//    every floating window it once allowed over fullscreen above it forever
//  - an app's own minimise button (xdg set_minimized / X11 iconify) posts the same `minimized`
//    event a taskbar's request does; Hyprland 0.57 drops the app's request on the floor. Apps
//    are told they can minimise (GTK4 greys the button out otherwise)
//  - an app's own maximise button keeps working after the first click (Chromium/Electron wait
//    for a state change Hyprland never sends)
#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/Compositor.hpp>
#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/desktop/view/window/WindowPresentation.hpp>
#include <hyprland/src/desktop/view/LayerSurface.hpp>
#include <hyprland/src/desktop/state/WindowState.hpp>
#include <hyprland/src/desktop/state/FocusState.hpp>
#include <hyprland/src/desktop/state/ViewState.hpp>
#include <hyprland/src/workspace/HLWorkspace.hpp>
#include <hyprland/src/output/Monitor.hpp>
#include <hyprland/src/state/MonitorState.hpp>
#include <hyprland/src/event/EventBus.hpp>
#include <hyprland/src/layout/LayoutManager.hpp>
#include <hyprland/src/layout/supplementary/DragController.hpp>
#include <hyprland/src/layout/target/Target.hpp>
#include <hyprland/src/managers/input/InputManager.hpp>
#include <hyprland/src/managers/SeatManager.hpp>
#include <hyprland/src/managers/SessionLockManager.hpp>
#include <hyprland/src/managers/fullscreen/FullscreenController.hpp>
#include <hyprland/src/managers/eventLoop/EventLoopManager.hpp>
#include <hyprland/src/pointer/cursor/CursorShapeOverrideController.hpp>
#include <hyprland/src/render/Renderer.hpp>
#include <hyprland/src/render/decorations/DecorationPositioner.hpp>
#include <hyprland/src/ipc/s2/S2.hpp>
#include <hyprland/src/xwayland/XWayland.hpp>
#include <hyprland/src/xwayland/XSurface.hpp>
#include <hyprland/src/protocols/core/Compositor.hpp>
#include <hyprland/src/protocols/XDGShell.hpp>
#include <hyprland/protocols/wlr-layer-shell-unstable-v1.hpp>
#include <linux/input-event-codes.h>
#include <xcb/xcb.h>
#include <algorithm>
#include <format>

static HANDLE PHANDLE = nullptr;

using namespace Layout;

namespace {
    // the grab band, in logical px. Measured from the frame's outer edge (border included): it
    // reaches OUT px outside and IN px past the border into the window (its title bar on top)
    constexpr double OUT        = 5;
    constexpr double IN         = 4;
    constexpr double CORNER_OUT = 8;  // corners reach a little further out
    constexpr double CORNER_LEN = 16; // px along an edge, from a corner, that grab the corner

    PHLWINDOWREF        g_window; // the window being moved, while a move-drag runs
    bool                g_queued    = false;
    bool                g_ownPress  = false; // we took the left press: its release is ours too
    uint8_t             g_hoverEdge = CORNER_NONE;
    bool                g_hoverQueued = false;
    CHyprSignalListener g_move, g_button, g_ended;
    CFunctionHook*      g_clientMessageHook = nullptr;
    CFunctionHook*      g_buttonHook        = nullptr;
    CHyprSignalListener g_open, g_active;
    std::vector<std::pair<PHLWINDOWREF, CHyprSignalListener>> g_stateListeners;
    void*               g_windowForXID = nullptr;

    // the window as you see its frame: surface + title bar (reserved decorations) + border.
    // getFullWindowBoundingBox also counts the drop shadow, which reaches far beyond the frame.
    CBox frameBox(const PHLWINDOW& w) {
        const auto MAIN = w->getWindowMainSurfaceBox();
        const auto RES  = g_pDecorationPositioner->getWindowDecorationReserved(w);
        const auto B    = sc<double>(w->presentation().borderSize());
        return {MAIN.x - RES.topLeft.x - B, MAIN.y - RES.topLeft.y - B, MAIN.width + RES.topLeft.x + RES.bottomRight.x + 2 * B,
                MAIN.height + RES.topLeft.y + RES.bottomRight.y + 2 * B};
    }

    // drawn and taking input right now. A window behind a fullscreen/maximised one that isn't
    // allowed over it is invisible and input-blocked: its edges must not catch anything.
    bool onScreen(const PHLWINDOW& w) {
        return validMapped(w) && !w->isHidden() && w->m_workspace && w->m_workspace->visible() && !w->isBlockedByFullscreen();
    }

    bool resizable(const PHLWINDOW& w) {
        if (!w->isFloating() || Fullscreen::controller()->isFullscreen(w) || (w->backend().isX11() && w->backend().traits().overrideRedirect))
            return false;
        const auto T = w->layoutTarget();
        if (!T)
            return false;
        const auto MIN = T->minSize(), MAX = T->maxSize();
        return !(MIN && MAX && MIN->x >= MAX->x && MIN->y >= MAX->y);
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

    enum eHit : uint8_t {
        HIT_NONE,    // p is not near or on this window
        HIT_CONTENT, // p is on the window, away from its edges: the window gets the click
        HIT_EDGE,    // p is in the grab band
    };

    // where p falls on the frame F of a window with border B: the edge it grabs, or why not
    std::pair<eHit, uint8_t> hitFrame(const CBox& F, double B, const Vector2D& p) {
        // distance inside each outer edge; negative = outside the frame
        const double L = p.x - F.x, R = F.x + F.width - p.x, T = p.y - F.y, BOT = F.y + F.height - p.y;
        if (std::min({L, R, T, BOT}) < -CORNER_OUT)
            return {HIT_NONE, CORNER_NONE};

        const double BAND  = B + IN;
        const bool   NEARX = L < BAND || R < BAND, NEARY = T < BAND || BOT < BAND;
        const bool   INSIDE = L >= 0 && R >= 0 && T >= 0 && BOT >= 0;

        // a corner: close to both edges, and in the band of at least one of them
        const uint8_t CX = L < CORNER_LEN && L <= R ? CORNER_LEFT : (R < CORNER_LEN ? CORNER_RIGHT : CORNER_NONE);
        const uint8_t CY = T < CORNER_LEN && T <= BOT ? CORNER_TOP : (BOT < CORNER_LEN ? CORNER_BOTTOM : CORNER_NONE);
        if (CX && CY && (NEARX || NEARY))
            return {HIT_EDGE, sc<uint8_t>(CX | CY)};

        // past the corners only the corners reach out that far
        if (std::min({L, R, T, BOT}) < -OUT)
            return {HIT_NONE, CORNER_NONE};

        uint8_t edge = CORNER_NONE;
        if (NEARX)
            edge = L <= R ? CORNER_LEFT : CORNER_RIGHT;
        else if (NEARY)
            edge = T <= BOT ? CORNER_TOP : CORNER_BOTTOM;
        if (edge != CORNER_NONE)
            return {HIT_EDGE, edge};
        return {INSIDE ? HIT_CONTENT : HIT_NONE, CORNER_NONE};
    }

    struct SEdge {
        PHLWINDOW w;
        uint8_t   edge    = CORNER_NONE;
        bool      desktop = false; // nothing at p: no window, no layer that takes input above windows
    };

    // the window whose grab band is under the pointer, and which edge. Whatever is drawn on top at
    // that spot wins: a layer above the windows (menu bar, Dock, notifications), a popup, or a
    // window above covering it with its content.
    SEdge edgeAt(const Vector2D& p) {
        if (g_pSessionLockManager->isSessionLocked() || g_pSeatManager->m_seatGrab)
            return {};

        if (const auto MON = State::monitorState()->query().vec(p).run()) {
            PHLLS    ls;
            Vector2D local;
            const auto HIT = Desktop::viewState()->hitTest();
            if (HIT.layerPopupSurfaceAt(p, MON, &local, &ls) || HIT.layerSurfaceAt(p, &MON->m_layerSurfaceLayers[ZWLR_LAYER_SHELL_V1_LAYER_OVERLAY], &local, &ls) ||
                HIT.layerSurfaceAt(p, &MON->m_layerSurfaceLayers[ZWLR_LAYER_SHELL_V1_LAYER_TOP], &local, &ls))
                return {};
        }

        // floating windows draw above tiled ones, and a shown special workspace above the rest
        const auto& WINDOWS = Desktop::windowState()->windows();
        for (const bool SPECIAL : {true, false}) {
            for (auto it = WINDOWS.rbegin(); it != WINDOWS.rend(); ++it) {
                const auto& w = *it;
                if (!onScreen(w) || !w->isFloating() || w->onSpecialWorkspace() != SPECIAL)
                    continue;
                if (w->hasPopupAt(p))
                    return {};
                const auto [HIT, EDGE] = hitFrame(frameBox(w), w->presentation().borderSize(), p);
                if (HIT == HIT_NONE)
                    continue;
                if (HIT == HIT_CONTENT || !resizable(w))
                    return {}; // this window's content (or a window you can't resize) is on top here
                return {w, EDGE};
            }
        }
        return {.desktop = true};
    }

    void showHover(const SEdge& at) {
        const uint8_t EDGE = at.w ? at.edge : CORNER_NONE;
        if (EDGE == g_hoverEdge)
            return;
        g_hoverEdge = EDGE;
        if (EDGE != CORNER_NONE) {
            Pointer::Cursor::overrideController->setOverride(cursorFor(EDGE), Pointer::Cursor::CURSOR_OVERRIDE_WINDOW_EDGE);
            return;
        }
        Pointer::Cursor::overrideController->unsetOverride(Pointer::Cursor::CURSOR_OVERRIDE_WINDOW_EDGE);
        // unsetting brings back the last cursor any app asked for. Over the bare desktop that is
        // stale (the app you just left); a window sends its own again when the pointer is on it
        if (at.desktop)
            g_pHyprRenderer->setCursorFromName("left_ptr");
    }

    void clearHover() {
        showHover({});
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
            const bool WASEMPTY = g_pInputManager->m_emptyFocusCursorSet;
            showHover(edgeAt(g_pInputManager->getMouseCoordsInternal()));
            // Hyprland sets left_ptr itself when the pointer leaves every surface, right after
            // this event; put the resize cursor back over it
            if (g_hoverEdge != CORNER_NONE && !WASEMPTY && !g_hoverQueued) {
                g_hoverQueued = true;
                g_pEventLoopManager->doLater([] {
                    g_hoverQueued = false;
                    if (g_hoverEdge != CORNER_NONE && g_pInputManager->m_emptyFocusCursorSet && !g_layoutManager->dragController()->target())
                        g_pHyprRenderer->setCursorFromName(cursorFor(g_hoverEdge));
                });
            }
            return;
        }
        // a drag shows its own cursor (grabbing / the edge it resizes)
        clearHover();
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

    // a left press in a grab band starts the resize and goes nowhere else
    bool takePress(const IPointer::SButtonEvent& e) {
        if (e.button != BTN_LEFT || e.state != WL_POINTER_BUTTON_STATE_PRESSED || g_layoutManager->dragController()->target())
            return false;
        if (g_pInputManager->getModsFromAllKBs()) // SUPER+drag and friends stay Hyprland's
            return false;
        const auto AT = edgeAt(g_pInputManager->getMouseCoordsInternal());
        if (!AT.w || AT.edge == CORNER_NONE)
            return false;
        clearHover();
        g_layoutManager->beginDragTarget(AT.w->layoutTarget(), MBIND_RESIZE, sc<eRectCorner>(AT.edge));
        return g_layoutManager->dragController()->target() != nullptr;
    }

    // CInputManager::onMouseButton runs before anything else sees a button, the event bus
    // included: hyprbars listens there too and would also take a press on its bar, so the band
    // that reaches into a title bar is only possible from here
    void hkOnMouseButton(CInputManager* self, IPointer::SButtonEvent e, SP<IPointer> mouse) {
        if (e.button == BTN_LEFT) {
            // a new press means any release we were waiting for went missing: forget it, so the
            // release of this press can't be swallowed
            if (e.state == WL_POINTER_BUTTON_STATE_PRESSED && (g_ownPress = takePress(e)))
                return;
            if (e.state == WL_POINTER_BUTTON_STATE_RELEASED && g_ownPress) {
                g_ownPress = false;
                g_layoutManager->endDragTarget();
                return;
            }
        }
        reinterpret_cast<void (*)(CInputManager*, IPointer::SButtonEvent, SP<IPointer>)>(g_buttonHook->m_original)(self, e, mouse);
    }

    void onEnded() {
        // the pointer may now rest in a band (or have left one) without moving
        g_pEventLoopManager->doLater([] {
            if (!g_layoutManager->dragController()->target())
                showHover(edgeAt(g_pInputManager->getMouseCoordsInternal()));
        });

        auto w = g_window.lock();
        g_window.reset();
        if (!validMapped(w))
            return;
        const auto MOUSE = g_pInputManager->getMouseCoordsInternal();
        const auto MON   = State::monitorState()->query().vec(MOUSE).run();
        // the menu bar is the drop zone: anywhere from the top of the screen down to its bottom edge
        // (the monitor's reserved top; 2 px when nothing reserves any)
        if (MON && MOUSE.y <= std::max(MON->logicalBoxMinusReserved().y, MON->m_position.y + 2)) {
            const auto ADDR = std::format("0x{:x}", reinterpret_cast<uintptr_t>(w.get()));
            g_pEventLoopManager->doLater([ADDR] {
                HyprlandAPI::invokeHyprctlCommand("eval", std::format("if orchard_snap_top then orchard_snap_top(\"{}\") end", ADDR));
            });
            return;
        }
        clamp(w);
    }

    // ---- a fullscreen app comes to the front when you pick it --------------------------------
    // Hyprland draws the fullscreen window first and every floating window still "allowed over
    // fullscreen" on top of it, whatever the stacking order: raising it alone changes nothing
    // you can see. Lowering the others clears that flag (and fades them out behind it); picking
    // one of them again lets it back over. Only real fullscreen: orchard turns maximise into a
    // plain screen-filling floating window.
    bool childOf(PHLWINDOW o, const PHLWINDOW& parent) {
        for (int i = 0; i < 16 && o; ++i) {
            o = o->backend().parent();
            if (o == parent)
                return true;
        }
        return false;
    }

    void onActive(const PHLWINDOW& w, Desktop::eFocusReason reason) {
        // only when you pick it (click, Alt+Tab, keybind), not when focus falls back to it
        constexpr uint32_t PICKED = Desktop::FOCUS_REASON_CLICK | Desktop::FOCUS_REASON_KEYBIND | Desktop::FOCUS_REASON_DISPATCH_FOCUSWINDOW |
            Desktop::FOCUS_REASON_SWITCH_TO_WINDOW_SOFT | Desktop::FOCUS_REASON_SWITCH_TO_WINDOW_HARD;
        if (!(reason & PICKED) || !validMapped(w) || !w->m_workspace || !Fullscreen::controller()->isFullscreen(w, Fullscreen::FSMODE_FULLSCREEN))
            return;
        if (Fullscreen::controller()->getFullscreenWindow(w->m_workspace) != w)
            return;
        std::vector<PHLWINDOW> over;
        for (const auto& o : Desktop::windowState()->windows())
            if (o != w && validMapped(o) && o->m_workspace == w->m_workspace && o->isAllowedOverFullscreen() && !(o->m_state & Desktop::View::WINDOW_STATE_PINNED) &&
                !childOf(o, w))
                over.push_back(o);
        for (const auto& o : over)
            Desktop::windowState()->lower(o); // also clears "allowed over fullscreen" and fades it out
        if (!over.empty())
            showHover(edgeAt(g_pInputManager->getMouseCoordsInternal()));
    }

    // ---- app-requested minimise and maximise ---------------------------------------------------
    // The window's xdg_toplevel and its wl_resource (Hyprland keeps the resource private): the
    // client's xdg_toplevel resource that belongs to this window. Null for X11 windows.
    std::pair<SP<CXDGToplevelResource>, wl_resource*> xdgToplevel(const PHLWINDOW& w) {
        const auto SURFACE = w->resource();
        if (!SURFACE || !SURFACE->client())
            return {};
        struct SFind {
            PHLWINDOW                w;
            SP<CXDGToplevelResource> toplevel;
            wl_resource*             res = nullptr;
        } find{.w = w};
        wl_client_for_each_resource(
            SURFACE->client(),
            [](wl_resource* r, void* data) -> wl_iterator_result {
                auto* f = static_cast<SFind*>(data);
                if (std::string_view{wl_resource_get_class(r)} != "xdg_toplevel")
                    return WL_ITERATOR_CONTINUE;
                const auto T = CXDGToplevelResource::fromResource(r);
                if (!T || T->m_window.lock() != f->w)
                    return WL_ITERATOR_CONTINUE;
                f->toplevel = T;
                f->res      = r;
                return WL_ITERATOR_STOP;
            },
            &find);
        return {find.toplevel, find.res};
    }

    // Hyprland 0.57 advertises only fullscreen and maximize in xdg_toplevel.wm_capabilities, so
    // GTK4 greys out its minimise button and never asks. Advertise minimize too (this plugin
    // handles the request), then configure so the client applies it.
    void advertiseMinimize(const PHLWINDOW& w) {
        const auto [TOPLEVEL, RES] = xdgToplevel(w);
        if (!TOPLEVEL || !RES || wl_resource_get_version(RES) < 5)
            return;
        wl_array caps;
        wl_array_init(&caps);
        for (const uint32_t CAP : {XDG_TOPLEVEL_WM_CAPABILITIES_FULLSCREEN, XDG_TOPLEVEL_WM_CAPABILITIES_MAXIMIZE, XDG_TOPLEVEL_WM_CAPABILITIES_MINIMIZE})
            *static_cast<uint32_t*>(wl_array_add(&caps, sizeof(uint32_t))) = CAP;
        wl_resource_post_event(RES, 3, &caps); // xdg_toplevel.wm_capabilities (opcode 3, since v5)
        wl_array_release(&caps);
        TOPLEVEL->setSize(TOPLEVEL->m_pendingApply.size); // any configure carries it
    }

    // Hyprland always tells Wayland apps they're maximised (so they skip their own decorations)
    // and orchard turns maximise into a plain floating window, so an app that asked to
    // (un)maximise never sees its state change. Chromium/Electron then waits for it and ignores
    // every later click. Answer each request with a configure without maximised, then put it
    // back on the next loop turn (one tick: both in one turn would merge into no change).
    void pongMaximize(const PHLWINDOW& w) {
        const auto [TOPLEVEL, RES] = xdgToplevel(w);
        if (!TOPLEVEL)
            return;
        TOPLEVEL->setMaximized(false);
        g_pEventLoopManager->doLater([WEAK = WP<CXDGToplevelResource>{TOPLEVEL}] {
            if (const auto T = WEAK.lock(); T && T->good())
                T->setMaximized(true);
        });
    }

    void watchState(const PHLWINDOW& w) {
        std::erase_if(g_stateListeners, [](const auto& p) { return p.first.expired(); });
        const PHLWINDOWREF REF = w;
        g_stateListeners.emplace_back(REF, w->backend().m_events.stateRequest.listen([REF](const Desktop::View::SBackendStateRequest& r) {
            const auto W = REF.lock();
            if (!W || !validMapped(W))
                return;
            if (r.maximized.has_value())
                pongMaximize(W);
            if (!r.minimized.value_or(false))
                return;
            IPC::Socket2::sock()->postEvent({.event = "minimized", .data = std::format("{:x},1", reinterpret_cast<uintptr_t>(W.get()))});
            Event::bus()->m_events.window.minimize.emit(W, true);
        }));
        advertiseMinimize(w);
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
            if (!W || !onScreen(W) || Fullscreen::controller()->isFullscreen(W) || g_layoutManager->dragController()->target())
                return;
            clearHover();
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
            if (m.demangled.starts_with(demangled))
                return m.address;
        return nullptr;
    }

    CFunctionHook* hook(void* fn, void* replacement) {
        if (!fn)
            return nullptr;
        auto* h = HyprlandAPI::createFunctionHook(PHANDLE, fn, replacement);
        if (!h || !h->hook())
            return nullptr;
        return h;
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
    g_open  = Event::bus()->m_events.window.open.listen([](PHLWINDOW w) { watchState(w); });
    g_active = Event::bus()->m_events.window.active.listen([](PHLWINDOW w, Desktop::eFocusReason reason) { onActive(w, reason); });
    for (const auto& w : Desktop::windowState()->windows())
        watchState(w);

    // presses: hook the input manager; if that fails, the event bus still works, but hyprbars
    // then also sees a press in the band over its title bar
    g_buttonHook = hook(findFn("onMouseButton", "CInputManager::onMouseButton("), reinterpret_cast<void*>(&hkOnMouseButton));
    if (!g_buttonHook)
        g_button = Event::bus()->m_events.input.mouse.button.listen([](IPointer::SButtonEvent e, Event::SCallbackInfo& info) {
            if (e.button != BTN_LEFT)
                return;
            if (e.state == WL_POINTER_BUTTON_STATE_PRESSED) {
                g_ownPress     = takePress(e);
                info.cancelled = g_ownPress;
            } else if (e.state == WL_POINTER_BUTTON_STATE_RELEASED && g_ownPress) {
                g_ownPress     = false;
                info.cancelled = true;
                g_layoutManager->endDragTarget();
            }
        });

    // X11 move/resize requests: only when both functions are found, otherwise leave X11 alone
    g_windowForXID = findFn("windowForXID", "CXWM::windowForXID(");
    if (g_windowForXID)
        g_clientMessageHook = hook(findFn("handleClientMessage", "CXWM::handleClientMessage("), reinterpret_cast<void*>(&hkHandleClientMessage));

    return {"orchard-snap", "Mac-style window edges and drags for orchard", "orchard", "0.4"};
}

APICALL EXPORT void PLUGIN_EXIT() {
    g_move.reset();
    g_button.reset();
    g_ended.reset();
    g_open.reset();
    g_active.reset();
    g_stateListeners.clear();
    if (g_ownPress)
        g_layoutManager->endDragTarget();
    if (g_hoverEdge != CORNER_NONE)
        Pointer::Cursor::overrideController->unsetOverride(Pointer::Cursor::CURSOR_OVERRIDE_WINDOW_EDGE);
    // Hyprland removes the function hooks itself
}
