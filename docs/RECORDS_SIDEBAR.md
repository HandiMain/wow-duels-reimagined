# Hall of Records — sidebar
Approved visual source: owner-supplied corrected Hall of Records image, 2026-12-09.
This pass changes only the primary navigation rail. The original crimson flag is retained; the later faction blend and glass treatments are not part of this approval.

- The rail and selected relief are direct crops of the approved design with text and icon areas cleaned; icons are separated into one atlas. No labels are baked into textures.
- Style.MenuButton dispatches primary navigation rows to the same records renderer. Existing navigation, tooltip, input, controller, audio, localization, and motion owners remain intact. Footer, header, Hall content and data are outside this pass.
- Reference study: Polestar UI/TabStyles/Menu.lua and Atlas layout; EllesmereUI_Panel.lua shared sidebar decoration. Adopted separation of skin and input, not copied source or assets.
- Testing: open Hall, visit every destination, hover and click; test resize/minimum size, a long translated label, reduced motion, and Forever War Games disabled state. Visual and live input verification pending.
