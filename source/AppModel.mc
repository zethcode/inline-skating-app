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

    // Elapsed time and distance when the current lap began (spec §3.3).
    private var _lapStartMs as Number = 0;
    private var _lapStartM  as Float  = 0.0;

    // Auto-lap by a learned loop (auto-lap spec). Each session is a new app
    // launch, so a new model, so every session starts with auto-lap off.
    private var _autoLap    as AutoLap = new AutoLap();
    private var _armedLoopM as Float?  = null;

    function initialize(controller as Controller, source as Source) {
        _controller = controller;
        _source = source;
        snapshot = new Snapshot();
        snapshot.state = controller.getState();
        pages = Pages.fromSettings(FieldSettings.read());
    }

    // Forwards an event to the controller. On success, updates what the
    // controller does not own: lap count and Paused-menu visibility.
    function send(event as Number) as Boolean {
        if (!_controller.handle(event)) {
            return false;
        }
        if (event == SessionState.EV_LAP) {
            _startLap();
            _armedLoopM = _autoLap.onManualLap(snapshot.distance) ? _autoLap.loopM() : null;
        } else if (event == SessionState.EV_PAUSE) {
            pausedMenuVisible = true;
        } else if (event == SessionState.EV_RESUME) {
            pausedMenuVisible = false;
        }
        snapshot.state = _controller.getState();
        return true;
    }

    // A lap was accepted, from the button or from auto-lap: count it and
    // restart the lap values.
    private function _startLap() as Void {
        snapshot.lapNumber += 1;
        // Read the lap boundary now, not from the last tick, which can be
        // up to a second old (real-recording spec §4.4).
        _source.fill(snapshot);
        var elapsed = snapshot.elapsedMs;
        var distance = snapshot.distance;
        _lapStartMs = elapsed == null ? 0 : elapsed;
        _lapStartM = distance == null ? 0.0 : distance;
        // The fill above cleared the lap values; recompute so they read 0
        // now rather than "--" until the next tick.
        _fillLap();
    }

    // Called once per second by the app timer. After a save or discard the
    // snapshot is frozen: the summary shows the session that was saved, not
    // whatever a live source reports once the session is gone.
    //
    // Returns true when it recorded an auto lap, so the caller can show the
    // banner and buzz. At most one per tick (auto-lap spec §2). The lap goes
    // to the controller directly, not through send(): it is not a press, so
    // it must not re-sync the count.
    function tick() as Boolean {
        var state = _controller.getState();
        snapshot.state = state;
        if (state == SessionState.STATE_SAVED || state == SessionState.STATE_DISCARDED) {
            return false;
        }
        _source.fill(snapshot);
        _fillLap();
        if (state != SessionState.STATE_RECORDING || !_autoLap.due(snapshot.distance)
                || !_controller.handle(SessionState.EV_LAP)) {
            return false;
        }
        _startLap();
        _autoLap.onAutoLap();
        _armedLoopM = null;
        snapshot.state = _controller.getState();
        return true;
    }

    // Lap values follow elapsed and distance; before the first lap the lap is
    // the whole session. A missing input leaves what depends on it null.
    private function _fillLap() as Void {
        var elapsed = snapshot.elapsedMs;
        var distance = snapshot.distance;
        var lapMs = elapsed == null ? null : elapsed - _lapStartMs;
        var lapM = distance == null ? null : distance - _lapStartM;
        snapshot.lapElapsedMs = lapMs;
        snapshot.lapDistance = lapM;
        snapshot.lapAvgSpeed = null;
        if (lapMs != null && lapM != null && lapMs > 0) {
            snapshot.lapAvgSpeed = lapM / (lapMs / 1000.0);
        }
    }

    // The system is closing the app: keep any session (spec §11).
    function saveOnExit() as Boolean {
        var saved = _controller.saveOnExit();
        snapshot.state = _controller.getState();
        return saved;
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

    // Re-reads the slot settings. Called when the Start screen shows, so a
    // change from the watch menu or the phone applies to the next session.
    function reloadPages() as Void {
        pages = Pages.fromSettings(FieldSettings.read());
    }

    // A settings change (e.g. a phone edit) applies between sessions only;
    // during one it waits for the next Start screen, so the pages never
    // rearrange under a moving skater.
    function settingsChanged() as Void {
        if (state() == SessionState.STATE_IDLE) {
            reloadPages();
            _source.applySettings();
        }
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

    // The loop the latest lap learned, when that lap was the press that
    // turned auto-lap on; null after any other lap. The banner shows it.
    function armedLoopM() as Float? {
        return _armedLoopM;
    }
}
