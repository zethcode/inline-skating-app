import Toybox.Lang;
import Toybox.WatchUi;

// The on-watch "Data fields" menu (configurable-fields §4): root, one menu per
// page, one picker per slot. Built from Menu2 so it scrolls like the watch's
// own settings. Opened only from the Start screen.
module FieldMenus {

    const ROOT_PAGE0 = 0;
    const ROOT_PAGE1 = 1;
    const ROOT_RESET = 2;
    const ROOT_UNITS = 3;
    const ROOT_SATELLITES = 4;

    function root() as WatchUi.Menu2 {
        var menu = new WatchUi.Menu2({:title => Rez.Strings.MenuDataFields});
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.PageSkate, null, ROOT_PAGE0, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.PageStats, null, ROOT_PAGE1, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.SettingDistanceUnits, unitsName(), ROOT_UNITS, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.SettingSatellites, satellitesName(), ROOT_SATELLITES, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.MenuReset, null, ROOT_RESET, null));
        return menu;
    }

    // Page `p`'s rows, one per slot (FieldSettings.pageSlots). Each row's id
    // is its slot; its sublabel names the field in it now.
    function page(p as Number) as WatchUi.Menu2 {
        var ids = FieldSettings.read();
        var menu = new WatchUi.Menu2({:title => p == 0 ? Rez.Strings.PageSkate : Rez.Strings.PageStats});
        var slots = FieldSettings.pageSlots(p);
        var rowNames = p == 0
            ? [Rez.Strings.MenuSlotBig, Rez.Strings.MenuSlotLeft,
               Rez.Strings.MenuSlotMiddle, Rez.Strings.MenuSlotRight] as Array<ResourceId>
            : [Rez.Strings.MenuSlotTopLeft, Rez.Strings.MenuSlotTopRight, Rez.Strings.MenuSlotLeft,
               Rez.Strings.MenuSlotMiddle, Rez.Strings.MenuSlotRight] as Array<ResourceId>;
        for (var i = 0; i < slots.size(); i += 1) {
            menu.addItem(new WatchUi.MenuItem(rowNames[i], name(ids[slots[i]]), slots[i], null));
        }
        return menu;
    }

    // Every field in picker order; the one in `slot` now is marked and focused.
    function picker(slot as Number) as WatchUi.Menu2 {
        var current = FieldSettings.read()[slot];
        var marker = WatchUi.loadResource(Rez.Strings.MenuCurrent) as String;
        var menu = new WatchUi.Menu2({:title => Rez.Strings.MenuChooseField});
        var order = Fields.pickerOrder();
        for (var i = 0; i < order.size(); i += 1) {
            var id = order[i];
            menu.addItem(new WatchUi.MenuItem(Fields.nameId(id), id == current ? marker : null, id, null));
        }
        menu.setFocus(order.indexOf(current));
        return menu;
    }

    // Saves the choice and refreshes the page-menu row it came from.
    function choose(slot as Number, fieldId as Number, row as WatchUi.MenuItem?) as Void {
        FieldSettings.write(slot, fieldId);
        if (row != null) {
            row.setSubLabel(name(fieldId));
        }
    }

    // Km <-> miles; the row's sublabel shows the new choice. Applies from
    // the next page shown, like every other setting (pages-v2 spec §3).
    function toggleUnits(row as WatchUi.MenuItem?) as Void {
        FieldSettings.setStatute(!FieldSettings.statute());
        if (row != null) {
            row.setSubLabel(unitsName());
        }
    }

    function unitsName() as String {
        return WatchUi.loadResource(FieldSettings.statute() ? Rez.Strings.UnitsMi : Rez.Strings.UnitsKm) as String;
    }

    // The next satellites choice (Satellites.next); the row's sublabel shows
    // it. GPS restarts with it when the Start screen is shown again
    // (satellites spec §2).
    function cycleSatellites(row as WatchUi.MenuItem?) as Void {
        Satellites.write(Satellites.next(Satellites.read()));
        if (row != null) {
            row.setSubLabel(satellitesName());
        }
    }

    function satellitesName() as String {
        return WatchUi.loadResource(Satellites.nameId(Satellites.read())) as String;
    }

    function name(fieldId as Number) as String {
        return WatchUi.loadResource(Fields.nameId(fieldId)) as String;
    }
}

class FieldRootDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId() as Number;
        if (id == FieldMenus.ROOT_UNITS) {
            FieldMenus.toggleUnits(item);
            WatchUi.requestUpdate();
            return;
        }
        if (id == FieldMenus.ROOT_SATELLITES) {
            FieldMenus.cycleSatellites(item);
            WatchUi.requestUpdate();
            return;
        }
        if (id == FieldMenus.ROOT_RESET) {
            var prompt = WatchUi.loadResource(Rez.Strings.ConfirmReset) as String;
            WatchUi.pushView(new WatchUi.Confirmation(prompt), new ResetConfirmDelegate(),
                WatchUi.SLIDE_IMMEDIATE);
            return;
        }
        WatchUi.pushView(FieldMenus.page(id), new FieldPageDelegate(), WatchUi.SLIDE_LEFT);
    }
}

class FieldPageDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var slot = item.getId() as Number;
        WatchUi.pushView(FieldMenus.picker(slot), new FieldPickerDelegate(slot, item),
            WatchUi.SLIDE_LEFT);
    }
}

class FieldPickerDelegate extends WatchUi.Menu2InputDelegate {

    private var _slot as Number;
    private var _row  as WatchUi.MenuItem;

    function initialize(slot as Number, row as WatchUi.MenuItem) {
        Menu2InputDelegate.initialize();
        _slot = slot;
        _row = row;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        FieldMenus.choose(_slot, item.getId() as Number, _row);
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

// Only an explicit "yes" resets; "no" or a dismissal changes nothing.
class ResetConfirmDelegate extends WatchUi.ConfirmationDelegate {

    function initialize() {
        ConfirmationDelegate.initialize();
    }

    function onResponse(response as WatchUi.Confirm) as Boolean {
        if (response == WatchUi.CONFIRM_YES) {
            FieldSettings.resetDefaults();
        }
        return true;
    }
}
