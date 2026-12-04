import Toybox.Lang;

// The single owner of UI state: the snapshot, the current page, and whether
// the Paused menu is showing. Delegates change it only through send() and the
// page/menu methods; views only read it.
class AppModel {

    const LAP_BANNER_MS = 2000;

    var snapshot          as Snapshot;
    var pages             as Array<PageSpec>;
    var pageIndex         as Number  = 0;
    var pausedMenuVisible as Boolean = false;

    private var _controller     as Controller;
    private var _source         as Source;
    private var _lapBannerUntil as Number = 0;

    function initialize(controller as Controller, source as Source) {
        _controller = controller;
        _source = source;
        snapshot = new Snapshot();
        snapshot.state = controller.getState();
        pages = Pages.all();
    }

    // Forwards an event to the controller. On success, updates what the
    // controller does not own: lap count and Paused-menu visibility.
    function send(event as Number) as Boolean {
        if (!_controller.handle(event)) {
            return false;
        }
        if (event == SessionState.EV_LAP) {
            snapshot.lapNumber += 1;
        } else if (event == SessionState.EV_PAUSE) {
            pausedMenuVisible = true;
        } else if (event == SessionState.EV_RESUME) {
            pausedMenuVisible = false;
        }
        snapshot.state = _controller.getState();
        return true;
    }

    // Called once per second by the app timer. After a save or discard the
    // snapshot is frozen: the summary shows the session that was saved, not
    // whatever a live source reports once the session is gone.
    function tick() as Void {
        var state = _controller.getState();
        snapshot.state = state;
        if (state == SessionState.STATE_SAVED || state == SessionState.STATE_DISCARDED) {
            return;
        }
        _source.fill(snapshot);
    }

    function state() as Number {
        return _controller.getState();
    }

    function lastError() as String? {
        return _controller.getLastError();
    }

    function source() as Source {
        return _source;
    }

    function currentPage() as PageSpec {
        return pages[pageIndex];
    }

    function nextPage() as Void {
        pageIndex = (pageIndex + 1) % pages.size();
    }

    function previousPage() as Void {
        pageIndex = (pageIndex + pages.size() - 1) % pages.size();
    }

    // `nowMs` is System.getTimer(); passed in so tests control time.
    function markLap(nowMs as Number) as Void {
        _lapBannerUntil = nowMs + LAP_BANNER_MS;
    }

    function lapBannerVisible(nowMs as Number) as Boolean {
        return nowMs < _lapBannerUntil;
    }
}
