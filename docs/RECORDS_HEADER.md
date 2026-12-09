# R02 — Records header
Approved visual source: owner-selected concept image 99b0848e-eeed-4f24-aee9-6fcbd55386fd.webp, 2026-12-09.
Scope: main header only. The approved R01 sidebar, footer, outer shell, Hall content and every gameplay/data system are unchanged.

- The diagonal copper/crimson transition and control faces come from the approved artwork. Removed baked labels/glyphs; reconstructed the cloth behind the original brand, with the original sidebar cloth detail as a source. The existing original brand, sword sweep, localized tagline, live icons and flag picker remain native to their current owners.
- One shared header control plate via Style.Plate; red close is a color-specific asset of the same family. Dialog and HUD buttons retain their existing visuals. One responsive dark field and brand face. No new update loop, dependencies, preferences or load-order changes.
- Reference audit: Polestar_Skins/Layouts/Atlas/Atlas.lua header(parts), guideTitle and navRow; EllesmereUIBags/EUI_Bags_Header.lua FitHeaderText/CreateHeader. Adopted separation of title fitting and native control ownership; no copied reference-addon assets or code.
- Fixed 72px header; right-to-left native anchors, bounded scale caption and search width. Existing reset, tooltip, localization, search focus, Escape, Fold/Peek, drag and controller contracts retained. Original language selector bezel retained to avoid altering handbook/popup styles.
- Verification: atlas blob hash, source structure and arithmetic width cases checked; live client appearance, localization and interaction testing remain pending. Test default/minimum size and scale, search text/results/Escape, Peek held/released, Fold/unfold, language popup, reset scale, drag and Close. No multiplayer or gameplay claims.
