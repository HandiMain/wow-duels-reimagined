# Hall of Records — sidebar
Approved visual source: owner-supplied corrected Hall of Records image, 2026-12-09.
This pass changes only the primary navigation rail. The original crimson flag is retained; the later faction blend and glass treatments are not part of this approval.

- The rail and selected relief are direct crops of the approved design with text and icon areas cleaned; icons are separated into one atlas. No labels are baked into textures.
- Style.MenuButton dispatches primary navigation rows to the same records renderer. Existing navigation, tooltip, input, controller, audio, localization, and motion owners remain intact. Footer, header, Hall content and data are outside this pass.
- Reference study: Polestar UI/TabStyles/Menu.lua and Atlas layout; EllesmereUI_Panel.lua shared sidebar decoration. Adopted separation of skin and input, not copied source or assets.
- Testing: open Hall, visit every destination, hover and click; test resize/minimum size, a long translated label, reduced motion, and Forever War Games disabled state. Visual and live input verification pending.

## Selection artwork correction
Live screenshots exposed leftover Hall selection edges embedded in the static rail, rectangular corner remnants on the shared selected plate, and an uneven upper rim. The rail correction replaces only the affected upper strip with clean cloth from the same asset. The selected plate uses the reflected lower rim for the top edge and a transparent chamfered silhouette. Native selection, routing, geometry, icon atlas, footer, and all other controls are unchanged.
Local pixel checks: affected side strips contain zero remaining bright gold selection pixels (previously 110 per side); rail pixels outside the repair region and all alpha values are unchanged; four outer corner regions are transparent; upper/lower rim alignment is within one source pixel. Asset hashes are pinned in the regression test. Live confirmation on both clients remains pending.
