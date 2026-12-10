# Footer dock — approved, implemented / live untested

Approved design: selected full-window concept with plain lower-left corner and integrated lower-right grip (generation c4fe963c-3546-426c-9267-1563dafd25c9). Same header and sidebar; no gameplay or Hall content changes.

Layout: version/BETA/Discord; Handbook, Community, Patch Notes, Addon Status; Options, Studio; Edit Mode, Reset window, Reload UI. Header X remains the only Close. Footer owns responsive placement; Navigation owns destinations, Window owns resize and geometry. Shared single atlas and independent existing icons, native translated labels, tooltips, motion and actions. Extremely narrow controls use icon-only presentation; tooltips remain. Edit Mode remains direct action, not a new menu. Reset/reload preserve disabled predicates. Resize right-click reset and drag behavior unchanged, hitbox 36 and right reserve 46. No new settings, SavedVariables, API requirements, polling or peer behavior.

Test both clients at default and minimum window widths, scale 65–120%, change language/font scale, click all destinations and actions, verify disabled reset/reload, drag/right-click resize, fold/unfold, Escape, combat auto-hide and Studio Reduce Motion. Confirm no overlap or clipped resize grip. Artwork resized/cleaned to separate native controls; exact in-game pixel match and interaction still require owner verification.


## 2026-12-10 — move Options and Studio to lower sidebar

Owner requested a staged layout change after rejecting the footer's live artwork quality. Both destinations now use the existing Records sidebar row renderer in a lower group; there are no duplicate buttons or new images. The seven gameplay rows use slightly tighter proportional pitch; the lower group starts at 65.5% and ends at 76.45% of rail height to leave the existing crest visible. Options uses its existing menu emblem; Studio reuses its existing emblem with the same visibility/Reduce Motion lifecycle and a localized additive icon accent instead of the former footer border animation. Remaining footer groups keep their existing art; spare width separates the left navigation group and the right tools group rather than stretching buttons indefinitely. Full footer artwork extraction correction remains deferred. Polestar 0.4.5 UI/GuideFrameLayout.lua 528–577 and UI/GuideFrameTabs.lua 160–174,279–287 reviewed: shared controls and independently anchored groups; no code/assets copied. Implemented / live untested.


## 2026-12-10 — shared minimalist icons
Owner selected the gold minimalist icon concept and authorized exact extraction. Both rail groups and the four visible footer destinations plus Discord use one 256x256 transparent native-resolution atlas, with measured aspect ratios. No layout, button plate, banner, header, page-routing, localization or gameplay changes. Existing footer tool icons not shown in the selected image remain. Studio retains a subtle gold-only pulse; Reduce Motion restores the unmodified glyph. Asset extraction and blob identity verified; in-game appearance pending.
