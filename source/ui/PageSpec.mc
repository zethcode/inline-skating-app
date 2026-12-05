import Toybox.Lang;

// One data page (pages-v2 spec §2). `top` holds the large values (one for
// HERO, two for DUO, the heart rate for HEART); `footer` the small ones below
// (three, or two on HEART).
class PageSpec {
    var kind    as Number;
    var titleId as ResourceId;
    var top     as Array<Number>;
    var footer  as Array<Number>;

    function initialize(kind as Number, titleId as ResourceId, top as Array<Number>, footer as Array<Number>) {
        self.kind = kind;
        self.titleId = titleId;
        self.top = top;
        self.footer = footer;
    }
}

module Pages {

    const HERO  = 0;   // one big value over three small ones
    const DUO   = 1;   // two medium values over three small ones
    const HEART = 2;   // heart rate on a zone-coloured band; fixed

    // Builds the three pages from the nine slot ids (FieldSettings order).
    // HEART is fixed and takes no slots.
    function fromSettings(ids as Array<Number>) as Array<PageSpec> {
        return [
            new PageSpec(HERO, Rez.Strings.PageSkate,
                [ids[0]] as Array<Number>, [ids[1], ids[2], ids[3]] as Array<Number>),
            new PageSpec(DUO, Rez.Strings.PageStats,
                [ids[4], ids[5]] as Array<Number>, [ids[6], ids[7], ids[8]] as Array<Number>),
            new PageSpec(HEART, Rez.Strings.PageHeart,
                [Fields.HEART_RATE] as Array<Number>, [Fields.AVG_HR, Fields.MAX_HR] as Array<Number>)
        ] as Array<PageSpec>;
    }
}
