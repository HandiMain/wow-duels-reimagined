# Reference-only studies

Historical research notes, separate from the packaged asset credits.

- **Reference-only influences** — Polestar, EllesmereUI, Horizon Suite, and Handi's BurstFX have been studied for design and engineering patterns.

- **Reference-only influences** — EllesmereUI's optional integration necessarily retains its external addon name in code and the TOC so it can detect that plugin at runtime.

- **Reference-only influences** — The public interface itself has no third-party branding or internal `Concept` / `Polestar` media directories.

- **Retail War Games arena thumbnail browser (2026-11-23)** — The only mapped loading-screen candidates are the eight entries explicitly documented in Details! (`boot.lua`, `_detalhes.arena_info`): Nagrand, Blade's Edge, Ruins of Lordaeron, Dalaran Sewers, Tol'viron, Tiger's Peak, Ashamane's Fall and Black Rook Hold.

- **Duel Achievements (2026-11-24)** — Reference Polestar_Options/UI/Profiles.lua for shared card artwork/presentation ownership only; no copied implementation.

- **Duel Achievements (2026-11-24)** — Reference Polestar Theme/Anim.lua, Theme/Widgets.lua and UI/GuideFrameLook.lua for shared reduced-motion ownership and small icon legibility; no reference code/assets copied.

- **Duel Achievements (2026-11-24)** — Polestar UI/Toasts.lua inspected for shared toast lifecycle; no code/assets copied.

- **Duel Achievements (2026-11-24)** — Polestar UI/GuideFrameLook.lua and Theme/Widgets.lua inspected for distinct theme pieces, font handling and control anchors; no reference code copied.

- **Frozen Triumph high-resolution animation pilot (2026-11-29)** — Study references: Polestar `addon/Polestar/UI/GuideEnd.lua` (presentation ownership), EllesmereUI `EllesmereUI_Glows.lua` (flipbook region lifecycle); independently adapted, no copied reference code.

- **High-resolution result ornaments and shared faction reward (2026-11-29)** — Study references: Polestar 0.4.4.1 `Theme/Widgets.lua` and `Theme/Looks/GameSkins.lua` (separate fill/edge and cap geometry); EllesmereUI pixel sizing, Narcissus nine-slice and BurstFX interaction-skin ownership.

- **Hall visual integration refinement — 2026-12-04** — Reference: Polestar Theme/Looks/Parts.lua and Theme/Widgets.lua 697–719, original separation of material, border and glyph; no reference code or assets copied.

- **Duelist Profile composition — 2026-12-04** — Polestar Theme/Looks/Parts.lua and Theme/SkinApi.lua consulted for separation of skin and layout; Social Diary UI/Paper/Surface.lua consulted for compositional placement.

- **F06 — Owner-authorized single-addon sound library (2026-12-09)** — Fresh reference inspection: Polestar 0.4.4.1 Core/Init.lua 599–601, Nav/Alerts.lua 333/400, UI/WhileHere.lua 275 (own media playback wrapper), Polestar_Arcade/src/sound.lua 9–18, 19–49 (local media root and bounded native handle ownership; separate licensed module, not copied); EllesmereUI 9.9.6 EllesmereUI.lua 1683–1688 and EllesmereUI_PartyMode.lua 295 (native playback from registered media paths).

- **Winter Veil Classic — owner-approved exact extraction, 2026-12-09** — Fresh reference audit: Polestar 0.4.4.1 Theme/Looks/Hearth.lua 6–9,23–45,76–90 (separate skin pieces and cleanup) and Theme/Anim.lua 3–10,90–99,118–147; then Christmas Snowfall 1.0.0 by AtlasDev, ChristmasSnowfall.lua 1–3,8–12,31–56,90–111 (native translation groups, depth and bounded visibility lifecycle); EllesmereUI 9.9.6 EllesmereUI_Glows.lua 70–74,93–114 (central cleanup).

- **Footer dock — approved 2026-12-09** — Reviewed supplied Polestar 0.4.5 Theme/Widgets.lua, UI/GuideFrameLayout.lua and UI/GuideFrameTabStyles.lua for common reusable skins, event-driven reflow and native control ownership; no external source or assets copied.

- **Unified minimal navigation icons — owner-approved 2026-12-10** — Fresh Polestar 0.4.5 UI/GuideFrameTabs.lua lines 153–166,223 and shared Theme/Widgets.lua inspected: native tab controls, separate texture and state ownership.

- **Minimal Prestige duel widget — Concept 06, 2026-12-10** — Polestar 0.4.5 Sheen.lua (separate bevel/gloss layers) and GuideFrameWindow.lua (resize/layout ownership), and EllesmereUI 9.9.6 SKINNING_API.md (independent painting) inspected.

- **Smooth Minimal Prestige revision — 2026-12-10** — Polestar 0.4.5 Sheen.lua lines 60–149, 237–243 and GuideFrameWindow.lua resize path inspected; EllesmereUI 9.9.6 SKINNING_API.md inspected.
