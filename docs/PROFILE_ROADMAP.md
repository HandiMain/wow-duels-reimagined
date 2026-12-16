# Duelist Profile roadmap

## Approved foundation
- Personal profile is a normal main-window page; existing main chrome and Hall stay intact.
- Detailed opponent inspection remains a separate read-only window.
- A later compact panel will attach to Blizzard's InspectFrame, with automatic positioning, an Options toggle, and Narcissus, Chonky Character Sheet, and EllesmereUI compatibility checks. No attached-panel code is included here.

## P02.1 — personal Overview (implemented, in-game unverified)
Approved concept: large left live-character showcase and identity plate; right identity/rank banner, four metrics, three achievement highlights; full-width lower records and recent activity panels. Use the actual main content dimensions, not the mockup's oversize shell. Reuse shipped ProfilePlates, ProfileMarks, ProfileHeader scenery, InfoPanel art and equipped PlayerShowcase backgrounds/borders/effects. The concept's new castle and character scenery are not supplied as separate clean assets; existing scenery is retained. No mock statistics, fictional titles, or manufactured achievement pins.
- Five personal tabs: Overview, Statistics, Career, Challenges, Customization. Existing Statistics, Career journey and rating graph, Challenges, Titles, Collections and achievement showcase editor are retained as reusable components pending their individual redesigns.
- CompetitiveUI remains the only provider and refresh scheduler. MyProfile owns personal presentation and tab state. The old inspect card keeps its existing renderer and request lifecycle; its independent close behavior is a later stage.
- Existing commands, bindings, Search, quick actions and rivalry links use the real profile route. No new storage or communication owner. No change to rank, results, achievements, history, cosmetics entitlement or peer protocol.
- Options/Studio move down .020 rail height while keeping original row size and upper-row anchors.
- Reference audit: Polestar 0.4.5 UI/GuideFrameTabs.lua, UI/GuideFrameLayout.lua, UI/TabStyles/Menu.lua, Polestar_Options/UI/Profiles.lua (shared route/skin, layout and view-state ownership); EllesmereUI 9.9.6 EllesmereUIBags/EUI_Bags_Sidebar.lua and character sheet skin; MyRolePlay UI_Browser.lua and UI_EditFrames.lua (separation of browsing and editing). No external code or artwork copied.
- Verify default and minimum window sizes, empty data, actual earned pins, model toggle, equipment/spec changes, all tabs, title/collection equip, rivalry deep link, history row, slash command, wheel/keybinding, Back, close/reopen, reduced motion, controller, Retail and Forever. Multiplayer inspection remains unverified.

## Remaining stages
P02.2 Live Overview polish; P05–P09 individual personal-tab and customization visual passes; P03 standalone inspection visual design and independent lifecycle; P04 attached inspection design, Options and integration adapters; P10 history together/optional notes; P11 availability/cache UX; P12 optimization, localization and client testing. New features remain proposals unless separately approved.

## P02.2 — first in-game fidelity correction
User screenshots show a height-sensitive model and stretched overview sections. The shared showcase now performs a one-shot post-load/resize camera fit without rebinding the unit, with cleanup on hide; the personal view uses an inset nameplate and the existing model/cosmetic border. The Overview caps its body height to the approved composition aspect, centers extra space on tall layouts, groups achievement content, uses larger typography and replaces mismatched stat icons. The existing banner art now spans the identity surface with an aspect-preserving crop and gradient; it is still not the exact concept castle. Reference review: Polestar GuideFrameLayout.lua and Options Profiles.lua (layout ownership and dirty show); EllesmereUIBlizzardSkin_CharacterSheet.lua (asynchronous model load and recenter); Narcissus PlayerModel.lua (camera placement). Live first-open/reopen, resize, zoom, model toggle, equipment changes, collection preview, inspect and both clients remain pending. No new gameplay or persistence changes.
