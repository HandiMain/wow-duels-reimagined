# Footer dock — approved, implemented / live untested

Approved design: selected full-window concept with plain lower-left corner and integrated lower-right grip (generation c4fe963c-3546-426c-9267-1563dafd25c9). Same header and sidebar; no gameplay or Hall content changes.

Layout: version/BETA/Discord; Handbook, Community, Patch Notes, Addon Status; Options, Studio; Edit Mode, Reset window, Reload UI. Header X remains the only Close. Footer owns responsive placement; Navigation owns destinations, Window owns resize and geometry. Shared single atlas and independent existing icons, native translated labels, tooltips, motion and actions. Extremely narrow controls use icon-only presentation; tooltips remain. Edit Mode remains direct action, not a new menu. Reset/reload preserve disabled predicates. Resize right-click reset and drag behavior unchanged, hitbox 36 and right reserve 46. No new settings, SavedVariables, API requirements, polling or peer behavior.

Test both clients at default and minimum window widths, scale 65–120%, change language/font scale, click all destinations and actions, verify disabled reset/reload, drag/right-click resize, fold/unfold, Escape, combat auto-hide and Studio Reduce Motion. Confirm no overlap or clipped resize grip. Artwork resized/cleaned to separate native controls; exact in-game pixel match and interaction still require owner verification.
