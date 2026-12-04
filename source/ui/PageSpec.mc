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
    // Builds the two pages from the 8 slot ids (FieldSettings order).
    function fromSettings(ids as Array<Number>) as Array<PageSpec> {
        return [
            new PageSpec(Rez.Strings.PageSkate, ids[0], [ids[1], ids[2], ids[3]] as Array<Number>),
            new PageSpec(Rez.Strings.PageTechnique, ids[4], [ids[5], ids[6], ids[7]] as Array<Number>)
        ] as Array<PageSpec>;
    }
}
