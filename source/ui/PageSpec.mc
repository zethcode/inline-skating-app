import Toybox.Lang;

// One data page: a hero field and three footer fields, by Fields id.
class PageSpec {
    var titleId as ResourceId;
    var hero    as Number;
    var footer  as Array<Number>;

    function initialize(titleId as ResourceId, hero as Number, footer as Array<Number>) {
        self.titleId = titleId;
        self.hero = hero;
        self.footer = footer;
    }
}

module Pages {
    // Called once by AppModel. Adding a page is adding an entry here.
    function all() as Array<PageSpec> {
        return [
            new PageSpec(Rez.Strings.PageSkate, Fields.SPEED,
                [Fields.DISTANCE, Fields.HEART_RATE, Fields.AVG_SPEED] as Array<Number>),
            new PageSpec(Rez.Strings.PageTechnique, Fields.PUSH_CADENCE,
                [Fields.GLIDE, Fields.PUSH_INDEX, Fields.BALANCE] as Array<Number>)
        ] as Array<PageSpec>;
    }
}
