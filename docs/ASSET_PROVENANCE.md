# Third-party asset provenance

Duels Reimagined uses its own branding, interface architecture and asset naming. The project preserves provenance for directly reused third-party material, as required by license obligations and author permissions. Runtime paths are never a substitute for attribution.

## Polestar source assets
- Source: Polestar 0.4.1.1, `Polestar/Media/UI/reset.tga` and `Polestar/Media/UI/discord.tga`
- Authors: the Polestar authors, copyright © 2026
- New shipped paths: `addon/DuelsReimagined/Media/Controls/reset.tga` and `addon/DuelsReimagined/Media/Controls/discord.tga`.
- These two TGA files are unchanged byte-for-byte. Their license and copyright obligations survive file renaming. See the upstream `Polestar/LICENSE` (GNU GPL), and this repository's `LICENSE`.

A future replacement with newly authored art should be documented here, rather than silently erasing this history.

## Reference-only influences
Polestar, EllesmereUI, Horizon Suite, and Handi's BurstFX have been studied for design and engineering patterns. Study alone does not imply copied assets or code. EllesmereUI's optional integration necessarily retains its external addon name in code and the TOC so it can detect that plugin at runtime.

The public interface itself has no third-party branding or internal `Concept` / `Polestar` media directories.

## Duels Reimagined War Games coliseum plaque
- Source: the project's approved 2026-11-23 coliseum concept, chosen by the project owner.
- Original artwork was cropped and fitted into an RGBA 256x128 power-of-two plate, with transparent corners and the full gold WAR GAMES title safely inside the copper frame.
- Master: `tools/community/artwork/WarGamesColiseumPlate.png`. Runtime: `addon/DuelsReimagined/Media/Skin/DuelWarGamesPlate.png`.
- The War Games button retains its existing game-frame behavior and hover/press feedback; only the baked visual plate changed. No other addon's artwork was used.

## Retail War Games arena thumbnail browser (2026-11-23)

No arena thumbnails are distributed in the addon. The visual arena picker (`UI/WarGamesArenaPicker.lua`) queries the **player's own installed World of Warcraft Retail client** for Blizzard arena-specific loading screen art. The only mapped loading-screen candidates are the eight entries explicitly documented in Details! (`boot.lua`, `_detalhes.arena_info`): Nagrand, Blade's Edge, Ruins of Lordaeron, Dalaran Sewers, Tol'viron, Tiger's Peak, Ashamane's Fall and Black Rook Hold. Older Blizzard `PVPFrame.lua` documents the specific arena LFG icons that can act as fallbacks for Nagrand, Blade's Edge, Ruins and Dalaran. Runtime texture fileIDs are required: nonexistent paths or newer arenas without corroborated game art receive the honest **PREVIEW UNAVAILABLE** treatment. The entire arena list remains selectable.

No third-party screenshot files were downloaded or rehosted; no generated concept images or synthetic map artwork were bundled or labeled as real arenas. The screenshot concept remains UI design inspiration only. Game artwork is the property of Blizzard Entertainment and remains in the user's WoW installation. The path mapping derives from publicly accessible reference tables only; no reference addon code was copied. The Retail client must verify those fileIDs in-game before any thumbnail resolution is marked VERIFIED.

## War Games arena chooser glyph atlas — 2026-11-23

`addon/DuelsReimagined/Media/Skin/WarGamesPickerGlyphs.tga`: independently authored 128×32 RGBA8 uncompressed top-origin TGA. Cells 0, 1 and 2 hold a gold outline star, solid favorite star and gold check on dark copper enamel. Created programmatically from basic geometric shapes for this addon to prevent missing Unicode favorite/checkmark glyphs when Blizzard fonts or optional EllesmereUI fonts lack the characters; no third-party artwork, AI-generated arena image or font is included. All WoW arena thumbnails remain sourced at runtime from the installed Blizzard client, never from this atlas.

## War Games arena fallback illustrations — 2026-11-23

`addon/DuelsReimagined/Media/Arenas/WarGamesArenaFallback.png` is a **generated** 1024x512 eight-bit indexed PNG atlas, using a nine-scene original AI illustration created from publicly viewable World of Warcraft arena screenshot references. The artwork cells are 256x128 arranged left-to-right then top-to-bottom: (0,0) Nagrand Arena; (1,0) Cage of Carnage; (2,0) Empyrean Domain; (3,0) Enigma Crucible; (0,1) Hook Point; (1,1) Maldraxxus Coliseum; (2,1) Mugambala; (3,1) Nokhudon Proving Grounds; (0,2) The Robodrome. The remaining atlas cells are blank. SHA256: `029f3a70d4dba215a87bd3fcacb15ec5798cb0e6fbe800dd1485fb9833b22265`.

These are visual interpretations, **not game screenshots, exact arena geometry, native Blizzard textures, or gameplay evidence**. Reference sources included Blizzard's official Cage of Carnage release notes and Enigma arena announcement, Warcraft Wiki/Liquipedia arena descriptions, and in-game screenshots from Wowhead, Blizzard's galleries, and arena articles. The images were generated anew; no source screenshot was redistributed or directly copied into the atlas. Genuine Blizzard client's own textures always take priority where present; this atlas is the fallback for documented maps only. This entry supersedes the previous "no generated map artwork" policy for these nine user-authorized exceptions.


## Placement panel — 2026-11-24

- `Media/Skin/DuelPlacementPanel.png` (512x256 RGB PNG; git blob 1908c10e80228c758b185d81b9440c4c5ab2f68a): derived from the user's explicitly approved generated Hall placement image supplied 2026-11-24. Cropped the placement-only art and removed all baked text, preserving decorative shield, sockets, track, laurels, plate and border. No screenshot of the surrounding game or third-party addon included in package.
- `Media/Skin/DuelPlacementEffects.png` (128x64 RGBA PNG; git blob 51fd7e095baccc85e31c7e3e1bcf68ce06be3f39): gold shield treatment derived from an approved socket, transparent mask and original soft radial glow. No baked result or rank. Both assets have active references in CompetitiveUI.lua. Live visual verification pending.


### Duel HUD artwork (2026-11-24)
Media/Skin/DuelHUDArt.png — 512x512 RGBA atlas extracted from the user's selected in-game concept (631405e1-c2b6-419e-91a4-254006456208.webp). Crop/cleaned copper rim, crest, buttons, swords, timer, stat inset and controls; dynamic content removed. Original generated concept art, not Blizzard source extraction or third-party asset reuse. Blob 42af346a7870cf1c90c10e95f59b5a0dc2a980c2. No in-game background or fictional values used as live data.


DuelHUDArt.png refined (blob c9a462c1fb549e757844b6dce1f27b3ffb60923d): clean antialiased timer plaque and source gold ornament isolated from rough background; new circular bronze/red portrait bezels. DuelHUDPortraitMask.png (64x64 RGBA, blob b9aed331f31e17c374535ab66a1a276c55741820) is original geometric alpha mask. Dynamic portrait and all text remain native. No third-party art or screenshot data used as live values.


### Notification card (2026-11-24)
Media/Skin/NotificationArt.png (512x256 RGBA, Git blob 33bd44d51d26f194bbb05fe318d849b28a28dc45) extracted from user-approved image 0e6f1239-a380-4b55-868b-0004a0915678.webp: exact bronze frame, header motifs, connector and buttons; remove fictional rank text and emblem from the interior, mask away game background, add separate alpha glow. Runtime icon/text are native dynamic content. Media/Sounds/Notifications/General.mp3 (129024 bytes, blob 6cd6a693a28d882b1f99ebfcb085096cc3b27d1a) is the exact user-supplied general_notification.mp3, renamed with no edits. User explicitly authorized private implementation; redistribution rights not independently established and must be confirmed before release. Achievement, promotion and warning uploads are not packaged in this milestone.


### Notification artwork refinement (2026-11-24)
Supersedes the initial notification atlas described above: NotificationArt.png is now 1024x512 RGBA, blob f086464fc0edcd5e75d4af2d546fe194f7c1a047. Preserves extracted source ornaments and connector; header motif backgrounds reblended, pale rim chips toned down, continuous antialiased outline and padded texture cells. Removes original label-erased button crops entirely: notification buttons now use existing DuelHUDArt.png normal/selected regions. Existing DR emblem retained, slightly smaller, close affordance inset from rim. No new audio or changes to audio, Motion timing, event logic, notification positions, update evidence or persistence. Screenshot of initial preview identified patchy button interiors and border. Visual verification still requires live WoW.


### Notification edge and spacing polish (2026-11-24)
NotificationArt.png remains 1024x512 RGBA; new blob 0f9a4dcb8be7193e0f999da9affaba97e1f09a32. The second live screenshot revealed residual rectangular backgrounds under the header motifs and a hard cutoff around the selected button. Separate source-derived alpha ornaments from the shell, blend the original motif background back to the body gradient, feather the outer shell pixel edge, and derive two independent alpha-padded button cells from the already packaged DuelHUDArt.png (c9a462c1fb549e757844b6dce1f27b3ffb60923d). Inset the close affordance, lower and center the header, and give body/button labels additional safe spacing. No HUD texture changes. Sound, animation timing, notification queue, and update detection untouched. Live visual check still required.

### Duel Achievements (2026-11-24)
`Media/Skin/DuelAchievementArt.png` (512x512 RGBA; blob `7098d7a424e67f950f69fc76aca9207bc0627d76`) is extracted from the user-approved generated artwork `0664c77d-b675-4882-a5a5-7bf6c753ced8.webp`. Sidebar plaque, title trophy, laurel edges and first four achievement icons are used as separate texture regions. The central example points number and text in the laurel source cell are not sampled. Other entries use native client icon references, not extracted client files. Dynamic achievement values and dates are derived from validated observations. No notification sounds or War Games data included.

Achievement art polish: replaces DuelAchievementArt.png with a 512x1024 RGBA atlas (346375 bytes, Git blob efcb19538395a035a469e2490fe8d098632510a8). Retains the four approved row icon crops, attenuates the approved sidebar plaque's edge glow, and includes original vector-drawn 26 additional achievement emblems, five category glyphs, hidden icon, title trophy, total plaque and row medallion. No native client icon files, third-party assets, text numbers or external data incorporated. Reference Polestar_Options/UI/Profiles.lua for shared card artwork/presentation ownership only; no copied implementation. Existing artwork file replaced rather than retaining an unused duplicate.

Premium achievement artwork replacement: DuelAchievementArt.png, 1024x1024 RGBA, 1369993 bytes, Git blob b61e3b9afc29c8114fabffb1f6042f612a3cfc93. Source generated icon sheet 9059fd2d-4ace-4e83-80e0-755f051e10ad and rendered trophy/wreath artwork b1c2ef10-e295-4642-a0ae-01c8a69d4fb3, cropped and alpha-processed into atlas cells. Prior approved compact sidebar plaque retained. Sample point values/title removed from ribbon and wreath; live text only. Reference Polestar Theme/Anim.lua, Theme/Widgets.lua and UI/GuideFrameLook.lua for shared reduced-motion ownership and small icon legibility; no reference code/assets copied.

Achievement notification: AchievementNotificationArt.png, 1024x512 RGBA, blob 3fe53bb5c77bccfda64ae9c0ef253ff4526be1df; extracted from user-approved generated concept b340e12b-a5a4-49b4-abaa-7e4ad3ec2dfa, alpha-isolated shell, glow and connector. Sample text and fixed icon removed; shared achievement icons remain dynamic. Achievement.mp3 original user-provided 205635 bytes, blob ef355c8d9ba8721fad79df44a03f581bfdb0be81, measured 6.426094 seconds. Polestar UI/Toasts.lua inspected for shared toast lifecycle; no code/assets copied. User-provided sound redistribution rights not independently verified.

Premium HUD (2026-11-25): DuelHUDPremium.png (1024x1024, 304555 bytes, blob 6fd4670b4b21b1859dee9d54fa782a6e8b997dac) uses cropped and alpha-processed rendered sculpture from approved concept b6f6fdcf-783f-43ea-ad07-0a8334b6e49b, removing all sample labels, portraits and numbers. Pill track and green gradient are original geometric UI elements. DuelHUDHealthFill.png (256x32, blob 77aa11d7b1e264d25b1e7b03ac2fd36d9027536d) and DuelHUDHealthMask.png (256x32, blob 953bba2639425582fe6b138f9ca083ad77a3e412) are original alpha-shaped textures. No reference addon artwork copied. Shared original HUD atlas intentionally retained for notification and small control references.

HUD modular art correction: DuelHUDPremiumParts.png (1024x512 RGBA, 166937 bytes, blob 586f3b8e5c525e0ea3623060d152938d34c2b631) separates rendered corner/rail/crest/gem/timer and individual blank control surfaces from previous approved assets, with original plain background material. No complete frame/screenshot sampled or retained. Supersedes DuelHUDPremium.png. Existing independent rounded health fill/mask unchanged. Polestar UI/GuideFrameLook.lua and Theme/Widgets.lua inspected for distinct theme pieces, font handling and control anchors; no reference code copied.

Modular HUD cleanup: DuelHUDPremiumParts.png replaced in place with 1024x512 RGBA, 150375 bytes, blob ef13136df2a270171e43968c1fa2820ed7899309. Existing separate corner and button assets cleaned; stats border completed from its own top edge; contaminated crest cell removed. Existing HUD swords art reused. No new flattened screenshot.

WarningNotificationArt.png (1024x256 RGBA, 82554 bytes, blob d40e0f76abfdc885ea5fb71321cc625611f18003): separate alpha-isolated blank plaque, medallion, connector, and close control extracted from approved generated concept 74fd7a8a-f368-40e3-9db6-240301181cb3. No sample text or complete UI screenshot. Audio not packaged; original raw bytes unavailable.

### Custom profile backgrounds (2026-11-28)

Nineteen original generated fantasy game-art scenes, 512x256 24-bit TGA, are packaged in `addon/DuelsReimagined/Media/Artwork/Backgrounds/`: Classic Bronze, Alliance, Horde, and all sixteen existing achievement reward scenes. These are artistic interpretations, not exact screenshots or extracted game files. Faction Pride (Auto) uses the matching custom faction scene, or Classic Bronze for unknown faction. The existing forty class/spec entries deliberately retain their native client artwork; no generated spec textures are packaged. Selection IDs, unlock conditions, and client restrictions remain unchanged. No native figure or crest is layered on the custom scenes. Generated art is not gameplay evidence. In-game visual verification and fresh reference-addon source inspection remain outstanding.

Git blob hashes of the packaged scenes:

- `alliance.tga` — `4a283a3382742f7c07afac5a42c25556d73d9c73`
- `black-temple.tga` — `6bde09e81fd7114d365b5f124fff59cea3cfb63e`
- `blood.tga` — `9084f42a7eb7eb876a6afdad17298b314662b738`
- `bronze.tga` — `57e3203d3ad5d5a8e664d4cb1469c1a3811e4351`
- `celestial.tga` — `19f621fe8c0c902f945e3a8fa0c240d5fd6d4594`
- `coliseum.tga` — `5efd81e7174debd4d9fd3e9662f51ff6fe225bca`
- `dalaran.tga` — `6ad063a89555961ced17b0b87f40ee6510417d21`
- `frost.tga` — `ee78ee9863af4c7d77b318e1baef585c464b5e0b`
- `gladiator.tga` — `faf0199b033fe263c37b0eb03fd9e9b8f46dc973`
- `glory.tga` — `73f977d832238e8a8260677f187a02ef2c21d3ff`
- `grandmaster.tga` — `929903f1966dbdf44ddf3142ddcbaedff6de5284`
- `horde.tga` — `b5b7069bfe7ee79c8f0f25f7b1c0922b7b4cac32`
- `inferno.tga` — `5632fab5f15d182d7e67a19f2679850795550775`
- `molten-core.tga` — `4989643809794e7deafeacfa49c3e180bccf6d00`
- `naxxramas.tga` — `2f6fa6c9b9781f392d5fd22b723fc0fabe672aca`
- `nether.tga` — `21b39cfa7955205a28629f7b56449c793120799d`
- `shadow.tga` — `b651f780ea2db7f2f7de8cf5ac90a17a5b52bbda`
- `sunwell.tga` — `901ab077e0c621e428bad59edb2eba2e45efd206`
- `ulduar.tga` — `ce40731354b1d25fe6b22ead0bad1c9766e9cc90`

Correction: class/spec entries were retired entirely after the above milestone at the user's request. The 19 custom assets and the adaptive faction option remain unchanged; no native specialization backgrounds are selectable. Previously saved spec IDs resolve to the normal default without deleting other cosmetic preferences.

### Portrait showcase artwork — partial test set (2026-11-28)

Seven original generated portrait scenes (Classic Bronze, Alliance, Horde, Blackrock Depths, Frozen Throne, Icecrown Citadel, Banshee's Fall) are stored as 512x1024 opaque BLP2/DXT1 assets. Generated source triptych `4d98ca51-951b-4aa9-8a56-e755b2f9fdb9` and four-panel sheet `f3fc58fa-d9b5-410a-86e0-cc6eb2c4146e`; each panel cropped free of seams and converted to game texture. Original 19 landscape thumbnails unchanged. Portraits use a centered aspect-preserving preview and shared showcase painter. Other 12 reward scenes retain the previous landscape fallback because further generated sheets were unsuitable. No new collectible IDs or changed unlock requirements. Local decoding and Git blob hashes checked; client rendering not yet verified.

- `bronze-showcase.blp` — `c6e5d0e334aa2433c15cfa222bc950e9f1fa84f1`
- `alliance-showcase.blp` — `513b61a1bda089bc330e7c3a90b891a8c1f5fae5`
- `horde-showcase.blp` — `c0462c309fbccd3b2805d2d7d789f0ef42d80b9e`
- `blood-showcase.blp` — `738a43cbd26405922386d4b3ff95bd9a7844523b`
- `inferno-showcase.blp` — `046433540576483cfd4868585b12e7593b431945`
- `frost-showcase.blp` — `35f5c8b430cdfb35f030c50b893121666002741f`
- `shadow-showcase.blp` — `f8748384c5b03fadf134c9898658b1dacac2eb0d`

### Portrait showcase artwork — full collection (2026-11-29)

Twelve additional original generated, opaque 512x1024 BLP2/DXT1 portrait scenes complete the 19 unique backgrounds (20 collectible choices including automatic faction). No pre-rendered player, UI, text or native extracted game artwork; previous 19 landscape thumbnails unchanged. Source art is interpretive, not exact in-game captures: Eternal Glory uses a luminous Bastion-like ceremonial court, Champion's Coliseum a snowy Argent-style tournament ground, Grandmaster's Legacy a Tol'vir-inspired courtyard, Gladiator's Arena a battle-worn ruin, and Dalaran Arena an arcane city plaza rather than the sewer map. Four scenes are isolated from the generated four-panel sheet `b3db5610-2920-4b01-8ab9-a0df4324ae27` (coliseum, molten-core, naxxramas, ulduar); other source generation IDs: celestial `3cf6aafb-2d73-44b2-889c-5c19b27ccf32`, glory `65d5a54f-e634-42d2-b3a9-d760a6157fb7`, black-temple `179d98cc-dff4-48c9-93e9-fb1fe002e955`, sunwell `0c1bbef7-a0ef-4383-b3eb-e39ed9e6e401`, nether `d060b231-2d5b-444f-b875-519923cbd804`, dalaran `345c7e11-80d7-48e7-9505-a8cc21da11ea`, grandmaster `aae97906-8112-41cb-b890-d7c5af2cbe58`, gladiator `61ca643f-15e9-4534-903a-8076bc775fa3`. All 12 decoded locally and blob hashes matched. Existing portrait renderer and selection IDs unchanged; explicit filenames ensure asset-reference checks can recognize all portraits. In-game verification pending.

- `celestial-showcase.blp` — `8be80a02d2896a8d28c5ec087edc9ebb428af523`
- `glory-showcase.blp` — `d5963528726f57a08ab94ab0f0bbf3309f907341`
- `black-temple-showcase.blp` — `f27ca9283d676fe17dd671edc2eb775a19be3d47`
- `sunwell-showcase.blp` — `59634a891105dcb760f9f86f9ff379d190e1f5a7`
- `nether-showcase.blp` — `9af29be1eae6d8b48f84435cb34915ee3d5e76df`
- `dalaran-showcase.blp` — `f329934afd1c191169a469482234a33d674697e8`
- `grandmaster-showcase.blp` — `195c956b478301fff9c09f743d0e1e6f75983ed0`
- `gladiator-showcase.blp` — `dd301da983e034cee2e4b7676b8121e57f5f0397`
- `coliseum-showcase.blp` — `858fdad1b64d97a760336e475271ce28b191bec6`
- `molten-core-showcase.blp` — `d47579515b4eb4f598ab4dd053cd98cb560518fc`
- `naxxramas-showcase.blp` — `88156edd2760251d796091c8c5e8c78a4a429cbe`
- `ulduar-showcase.blp` — `3716968bb05b6e0661392ff9db74a50b0e0254b0`

### Profile effect masks (2026-11-29)
Four original 64x64 RGBA TGA masks (ProfileEffectGlow, ProfileEffectSpark, ProfileEffectMist, ProfileEffectArc) produced procedurally from radial/line gradients. No extracted game art or copied reference code. Palette and movement are rendered in the shared character display. All prior portrait and tile art unchanged.

Profile effect visibility revision: same four original 64x64 masks, regenerated with broader brighter alpha cores and halos; no added media files or external art. Existing animation phase also drives one ambient layer per active sample.

### Collectible result styles (2026-11-29)
The original Classic result banner, vignette and stat icon atlas are unchanged. Seven alternative styles reuse our packaged landscape scene artwork and ProfileEffect masks; no extracted game assets, no new artwork files and no baked text. Result screen uses a darkened crop with the live existing labels, tinted victory heading and subdued defeat. The in-game visual concept is the theme reference, not a pixel-identical asset. No new audio.

### Transparent result ornament family (2026-11-29)
Eight original, text-free 1024x512 BLP2 DXT5 alpha textures created using hand-authored vector paths, metallic gradients, colored highlights and soft alpha halos, rendered and encoded locally. Each has a distinct motif and integrated stat surround. No screenshot crops, scenery, reference-addon art, or baked labels. Generated concept sheets informed the silhouettes only; final hand-drawn ornaments are simpler interpretations, with procedural result-specific particle motion. Decoded all eight files locally; corners and central information area transparent, 65–72% near-transparent pixels. Git blob hashes checked. Existing result banner retained solely for tournament presentation.

- `ResultClassic.blp` — `464a6a2b6d5f28606acae38116ee42bb9e885dab`
- `ResultFrozen.blp` — `b44342737d2b31ad53098e93c693c49b054d4171`
- `ResultInfernal.blp` — `89ced83b03ce2feaef7dd8a9168f23d5a90cdcb6`
- `ResultArcane.blp` — `bbb3d9f7bbda21c0040a19e442acf2f7ecb407b2`
- `ResultFel.blp` — `e93ef905b372bb6ef802efc29920aa145257e3d7`
- `ResultCelestial.blp` — `e74ec95be1d9736b73675e2281ab0c32e5c85c67`
- `ResultHorde.blp` — `16f87cfaea23cf5fbcb8a92a116bb3a07104e0ee`
- `ResultAlliance.blp` — `5b49ebaa6e52e0b8a1d00b94090f35b44b2fac5f`

Classic correction: retire ResultClassic.blp and use the original DuelResultBanner.tga, Hall crest, bronze stat surround and original reveal/hold/fade for both default outcomes. Seven other result ornaments remain pending higher fidelity replacement.

### Painted result reward replacement (2026-11-29)
Seven original generated concept illustrations were used as source art for isolated crests, banners, wings, gems, rails and colored wisps. Manually traced masks and pixel-level matte extraction remove lettering, scene background and sample numbers; stat interiors are translucent dark fills beneath live labels. Source images: Frozen `9489bcc7-0595-4a63-b531-8afddcaf3288`, Infernal `e7a87211-bfba-446b-bf77-486c395ee832`, Arcane `03903e17-2c5f-4444-b740-d518d0b2ba29`, Fel `fd5bda5d-6c74-4fa9-8b71-30b73cd25062`, Celestial `73b76b36-3b07-4c7d-a48d-9bea522648ac`, Horde and Alliance `464a703e-bdaf-43eb-ade0-de0bb877bb41`. These are generated painted elements rather than native game assets or a screenshot used as a background. Seven replacement BLP2 DXT5 textures decode at 1024x512; central and corner alpha zero, near-transparent coverage 69–77%. Original Classic art remains untouched. Final alignment and motion require live verification.

- `ResultFrozen.blp` — `4060ad1c15f58c2aafeb8ec2159c1500e008cf44`
- `ResultInfernal.blp` — `d6d9695949e1cc68e8718c7490b33b22d4963c82`
- `ResultArcane.blp` — `6593861dc4e62c23db14f799d9fa795597cc59f1`
- `ResultFel.blp` — `e8e24ac9fe42a7e448f8c0f5e4bf99702842192b`
- `ResultCelestial.blp` — `cfa52fd4b6fec9e6b155d456c653a291648214f4`
- `ResultHorde.blp` — `6c97683104c131245b4f32356d2e40a40373d799`
- `ResultAlliance.blp` — `019a7a1ff3da1a083d95e2047d5c681408ae4a26`


### Frozen Triumph high-resolution animation pilot (2026-11-29)

- Original custom generated transparent artwork (source 1774×887 RGBA, source SHA-256 `24efbd0683e567808d5778f050c010d4901f7c40da291d4ae896618647d2b49a`, generation ID `70918128-d460-47b1-b372-3ee5dd731cf4`); remapped for the existing live title/stat layout. No reference-addon or extracted game art was reused.
- `ResultFrozen.blp` — `5eff361d993eaca08ac25cde36750c4f52686fdf`; 2048×1024 BLP2 DXT5 static source, not a simple enlargement of the previous painted file.
- `ResultFrozenGrow.blp` — `20c0790195de4f061d382ee612b761e44189f832`; `ResultFrozenIdle.blp` — `ce2f600cc2b3022053ae40ef64ba37f6c4d26a4c`; two 2048×1024 DXT5 atlases, each 16 crown frames at 1024×128. Crystal-tip geometry is deformed and intrinsic refraction baked into the frames; the full-size lower ornament remains static. The matching transition frame joins the growth and ping-pong idle sequences. Defeat reverses growth; Reduce Motion restores the full static artwork.
- Runtime uses the existing result presentation and shared Motion driver, no duplicated crown, additive pulse or particle overlay for Frozen. Existing Classic and other collectible designs, unlocks, preview actions and gameplay untouched. Study references: Polestar `addon/Polestar/UI/GuideEnd.lua` (presentation ownership), EllesmereUI `EllesmereUI_Glows.lua` (flipbook region lifecycle); independently adapted, no copied reference code. The atlas player uses existing cross-client texture coordinates instead of a new animation engine.
- Local asset decode, Git blob hash and distinct-frame checks passed; the new renderer fragment passed mocked Lua 5.4 growth, idle, defeat, Reduce Motion and cleanup checks. Live WoW Retail/Forever visual quality, texture memory and playback are unverified. Full repository regression suite has not been run in this environment.


### High-resolution result ornaments and shared faction reward (2026-11-29)

- The Frozen Triumph static artwork remains byte-identical (`5eff361d993eaca08ac25cde36750c4f52686fdf`). User approved its artwork in-game but rejected the crown deformation. The renderer is restored to the exact pre-pilot overlay implementation; the two experimental crown atlases are removed. Victory uses the original theme-specific glow and particles; defeat retains the original subdued static treatment. Classic/tournament presentation remains unchanged.
- Six new custom generated high-detail RGBA artworks, source 1774×887, remapped offline to the existing live title/stat layout, then encoded as 2048×1024 BLP2 DXT5 with transparent center and edges. Celestial artwork received cleanup of unintended lettering and faction motifs; no reference-addon assets or extracted game art used. Source SHA-256 and packaged Git blob IDs:
  - `ResultInfernal.blp` — `86c660079190c1d6548951e382b5addbd40026ac`; source SHA-256 `739fa5c4a71e18a81b060dd77ac089e3e114964db1d8bf97b77735aca5b630e6`.
  - `ResultArcane.blp` — `214dc20654a06045f41f881bded29c7a9507b809`; source SHA-256 `aa920fd5543bb36c6405013e243d8f2cf0f7cf5ff8746552b20682fd0c72a128`.
  - `ResultFel.blp` — `30b7b6851d0be8f77f1d5d60347ceaa3f5b99225`; source SHA-256 `faa430b3b14f3833408e91572b2936668b35a651da16a75ba9c85760300d4681`.
  - `ResultCelestial.blp` — `7e935cfd254228d733e6ef4ded4e2aec95197a29`; source SHA-256 `1a79e40298ba04afc781b5a8eacef350d9e1ff2c16a23f10279dcca6e5bee28e`.
  - `ResultHorde.blp` — `027f2f66702f1a873caa8cd89759732f13938540`; source SHA-256 `705b77abbc73ecdb60a018a2c10af64f1bc7828e66b524499056c59410a84912`.
  - `ResultAlliance.blp` — `b9758b0ba34bdd68b264c757864ee0aa952874c9`; source SHA-256 `3d7d64eacdf9ea33a4b01358d2fdd3bdc4909217e528dba82ff7f48118ac2af8`.
- Horde Glory and Alliance Glory both now use the existing Born to Duel (500 duel wins) requirement. The achievement evaluator, saved cosmetic IDs, progression ledger and all other rewards remain unchanged. Previously selected Horde Glory may fall back to Classic until the shared requirement is earned; the saved selection is retained.
- Local decoded asset dimensions, sampled alpha/transparency and source/blob hashes checked. Regression assertions updated for all seven high-resolution textures, removal of experimental animation and shared unlock thresholds. Retail/Forever live visuals and full repository regression suite remain unverified.


Handbook visual preview: custom generated open-book image, owner-approved 2026-12-01; 32-bit TGA conversion with transparent padding. Intended path Media/Artwork/Handbook/Book.tga; asset delivered separately, not yet committed. See HANDBOOK.md. No third-party artwork copied.


Handbook manuscript illustrations: original generated custom concept artwork, cropped into twelve distinct motifs and converted to transparent sepia ink (1024x512 RGBA PNG). Media/Artwork/Handbook/HandbookSketches.png; exact Git blob 4f2e20e090d3d3ee1389d50e7a90a61d287f6e1f. No third-party artwork copied. No interactive text baked into the atlas. Book.tga is already tracked at the owner-installed checkpoint 5284136.

- `Media/Artwork/Handbook/HandbookTabs.png`: independently extracted from the owner-approved custom handbook concept. Two blank leather tab silhouettes and 12 isolated gold emblems, transparent 256x256 RGBA; baked lettering removed, all labels drawn in game. No reference-addon material copied.

Achievement badge silhouette correction (2026-12-02): `Media/Skin/AchievementBadgeMask.tga` is an original 128x128 RGBA geometric alpha mask traced around the existing shared badge rim (blob c67e3f9796a8c9937973a7d9b52855574e143a04). Existing illustrated atlas, gold rim, notification shell and challenge artwork retained. Mask clips only outer matte and is shared by the illustration and rim; no extracted game or third-party artwork. Client rendering verification pending.

2026-12-02 — O02 asset cleanup: six retired pre-Arena landing assets removed from the shipped Media/Artwork/Landing folder: LandingPrimary.png, LandingRule.png, LandingSecondary.png, LandingBattlefield.jpg, LandingWordmark.png, LandingCrest.png. Earlier CI run 46927639137 flagged each as unreferenced; current BlizzardSettings.lua uses the eight LandingArena assets, and comparison from the tested SHA shows no intervening landing references in changed runtime files. Original art recoverable from Git history; current Arena art and separate main-window DuelBrand artwork unchanged.

2026-12-03 — Studio button surface refinement: `Media/Skin/StudioButtons.png` (blob `3b260306f0421b602d869fa8fb6d154a6987a215`) is an original 256x256 RGBA atlas with four padded 120x120 rounded bronze, selected gold, red primary and neutral control surfaces. Each state shares the same 32px source corner geometry. Fill and rim are independently calculated and composited into the art; no labels or reference artwork are baked in. Study references: Polestar 0.4.4.1 `Theme/Widgets.lua` and `Theme/Looks/GameSkins.lua` (separate fill/edge and cap geometry); EllesmereUI pixel sizing, Narcissus nine-slice and BurstFX interaction-skin ownership. No reference code or assets copied. Existing Studio panel artwork, layout, input and motion owners retained. Generated horizontal join equality and image decode checked; live client scaling/appearance and full suite pending.


### Hall visual integration refinement — 2026-12-04

Replaces the old 512×256 placement plate with independently generated shield-and-arena illustration `Media/Skin/DuelPlacementPanel.png` (2048×512 RGB, 1,018,296 bytes, Git blob `ad2b372a9ce0d455f41884a5ff4dd9e4d886ef63`). The 3:1 source composition is restored via its shared scene aspect metadata; left-side shield is preserved by aspect-aware cropping. Five sockets, rail, credit plaque, progress text and fractional fills are independent runtime elements using existing approved assets and native geometry. `Media/Artwork/Atmosphere/PanelFadeMask.png` (256×256 RGBA, Git blob `9ea2d0c9e46a5c6d65a3bff10d91c5a452fe3d27`) is an original mathematical alpha feather, not scene artwork. Hall and Profile panel headers share their underlying scenery instead of using an inset image. Reference: Polestar Theme/Looks/Parts.lua and Theme/Widgets.lua 697–719, original separation of material, border and glyph; no reference code or assets copied. Live rendering verification remains pending.


### Rank emblems — 2026-12-04

Seven owner-approved 512×512 RGBA PNG emblems in Media/Artwork/Ranks/ replace the previous small rank atlas. These are byte-identical to the approved extracted collection, upscaled from the approved original sheet (generation e280d4e2-729e-4589-aa4c-4d293a1e2407); transparent edges and empty division plaques are preserved. No new rendering of the designs, reference-addon artwork or extracted game files. Shared Style.PaintRankArt selects full or aspect-correct compact crop. Live division text appears only for actual Aspirant–Master divisions; Grandmaster and Unranked have none under existing rank rules. Asset hashes verified; live rendering and client compatibility pending.

### Duelist Profile composition — 2026-12-04

Source: owner-approved generated Profile concept a7a237ed-fa60-482c-bf5d-1d4f6dd6dc4c. Seven independent runtime assets in Media/Artwork/Profile/ (all PNG): ProfilePlates (512×256, eight text-free nine-slice materials), ProfileCrest (128×128), ProfileMarks (256×256, isolated gold glyphs, blank laurel, portrait ornaments and footer/graph symbols), ProfileHeader (1024×256), ProfileHero (256×128), ProfileGraph (1024×256), and ProfileFooter (512×64). Extracted from the approved composition; alpha feathering, local removal of sample text, and texture resampling are the only artwork processing. No screenshot of the complete window, sample statistics, character portrait or fake player data is used. Native model, rank projection, selectable tabs, achievement controls and collectible appearance remain the existing owners. Polestar Theme/Looks/Parts.lua and Theme/SkinApi.lua consulted for separation of skin and layout; Social Diary UI/Paper/Surface.lua consulted for compositional placement. No reference-addon artwork or code copied. Client rendering verification pending.


#### Profile visual refinement

The ProfilePlates atlas is now 1024×512 with separated padded cells; tabs use text-free strips from the same approved concept, and matching corner edge samples remove abrupt joins on the portrait and panel frames. Rank, rating progression and achievement showcase use one profilePanel material. ProfileMarks remains 256×256, re-isolated from the approved artwork with closer transparent cropping; the sample laurel number is removed and the game draws its actual slot number. New Git blobs: ProfilePlates `2bdb17120c0456adcdf15a99674c4c65ab9bde15`, ProfileMarks `c62dfa47ab8e2dc1abc969e6cdf8bd40ad6c50d1`. Profile frame and collection behavior are preserved. No new scene or rank artwork. In-game verification pending.

### Objective bookmark glyphs — 2026-12-06

`Media/Skin/ObjectiveBookmarks.png` is a new original 64×32 RGBA atlas, independently drawn from a simple geometric ribbon silhouette with antialiased outline and solid variants on transparent 32×32 cells. White tintable glyphs, no text or third-party assets. Git blob `0f17bfc8fc26bc7f75280db5b0862c30adfc7d1d`. Shared source-page bookmark renderer owns tint/UV; the widget does not display this control. PNG dimensions and blob hash checked locally; actual in-game rendering pending.

### Compact Quick Actions glyphs — 2026-12-06

`Media/Skin/QuickActionGlyphs.png`: 256×32 RGBA, seven isolated gold pictograms extracted from the owner-approved compact Quick Actions concept d962e714-d4db-4c02-9e5-7c6e6f27fe02. Original screenshot background, labels and example data excluded; alpha isolation, resizing and restrained gold tint only. SHA-256 `9653bce0b7784909f09c0349a2823d42af4f7466ea07346177fefdecd9787572`; Git blob `eb47d5bcb1afb8e07f0cdc6027996eedb07d1af3`. PNG decoded and hash checked locally. Existing shared skin, fonts, favorite glyph atlas and popup input owner retained. No reference-addon graphics copied. Live rendering pending.

### Quick Actions surface correction — 2026-12-06

`Media/Skin/QuickActionSurfaces.png` (256×256 indexed RGBA PNG, 3690 bytes; SHA256 `8f228480818f9aff9119bcdb177f0ae92994b98beae8fcb91fa86c2db17023fd`, blob `b30aed8591f96f6c71f53813fc41f370921715b5`) contains six text-free, separately extracted material regions from approved concept d962e714-d4db-4c02-9ee5-7c6e6f27fe02: top header cap, bottom cap, left/right rails, normal row and recommended glow. Source lettering, icon pixels and sample duel data removed by local material sampling; exterior masked. Actual label/glyph/control regions remain native. No reference-addon graphics. Fixed 280px popup width with variable rail length and separate row height. Local atlas decoded and visually inspected; live rendering not yet verified.

### Quick Actions glyph refinement — 2026-12-06

Replaces QuickActionGlyphs.png with a 256×64 indexed transparent PNG (3365 bytes, Git blob 14b84ff6b107c45d9f93ed9146bd7470bea4ba52; SHA256 6d81ac86da4014ccfcc57bc020bd94fdb2085413f841ac8e757f3fcf76a154e8). Original approved concept d962e714-d4db-4c02-9ee5-7c6e6f27fe02, direct tight crops of the seven existing gold pictograms plus filled star, single chevron and Quick Access diamond; cropped alpha isolation, resampling, and palette reduction. No sample text, third-party art or whole-window screenshot. Shared source glyph texture now supplies arrows and favorites as well. Existing surface atlas is unchanged. Actual WoW rendering pending.

### H11 Tournament Journey — 2026-12-06

Media/Skin/TournamentJourneyAtlas.png: 256×128 indexed transparent PNG, 4587 bytes. SHA256 848c4c35c5ca5cdae6d071a2c20dd3456e5f2f668fa5a0472ef25d1457269461; Git blob 1925bfab23bfd013d45c26f1e69c317ab4787be4, matched against locally generated exact bytes. Direct crop of owner-approved concept 1583728c-ae3b-4c00-aaae-13e19855fb4a: text-free left banner region and three round emblem crops, resized and palette reduced with circular alpha masking. No sample names, portrait identities or scores. Existing right banner and gold panel skins retained. Live proportions remain unverified.

### H11 matched banner artwork — 2026-12-06

`Media/Skin/TournamentJourneyBanner.png` is a 512×128 indexed PNG (23,671 bytes; SHA256 `70fbb473e9148faf186aa14fdb5e00ffd3749805f9b800405495aca149ade31b`, Git blob `b9601185b3dcf2bf8142b1a19a388b82f6b1c0f0`). Source: owner-approved H11 concept 1583728c-ae3b-4c00-aaae-13e19855fb4a, reopened original 1672×941 image. Two text-free camp-scene crops separated into 352×128 and 160×128 regions, Lanczos resized, smoothly blended into a common (19,16,24) purple ground, 96-color palette. Decoded and visually inspected locally, complete Git blob SHA matches the local PNG. No sample lettering, buttons, portraits or copied reference-addon assets. Existing progression atlas retained. Supersedes the interim overview-scene reuse in ab5be51368c30e88e2aa0427363604ce96c1ba1b; preserves its centered geometry and action layout. Live appearance pending.

## Distribution rights checkpoint — 2026-12-09

Source inspection at fd4b377af7c7b47ef096cb3f5d9ebe4064207b04. This is a release hold, not a declaration that all media are licensed. No new media acquired or copied.

| Main-addon audio | Git blob | Public redistribution status |
|---|---|---|
| Media/Sounds/CountdownTick.mp3 | 20255e7347b6761b443efceccd4918fb30fc77da | Retired from current package December 16; historical blob remains in Git history |
| Media/Sounds/Notifications/Achievement.mp3 | ef355c8d9ba8721fad79df44a03f581bfdb0be81 | User-supplied; public rights not established |
| Media/Sounds/Notifications/General.mp3 | 6cd6a693a28d882b1f99ebfcb085096cc3b27d1a | User-supplied; private implementation approved, public rights not established |
| Media/Sounds/Notifications/RankPromotion.mp3 | 80476e35942961d0dd732b78d81fc4637239c927 | Source and permission evidence still needed |
| Media/Sounds/Notifications/Warning.mp3 | 11bf2980e268ab6d738878d92a28429ae11f030e | Source and permission evidence still needed |

Optional DuelsReimagined_SoundPacks is a separate development addon: 412 Ogg files, including 381 countdown clips (127 named packs), five fight cues, seven defeat, ten victory and nine interface cues. The manifest contains names referring to third-party games and performers; neither those labels nor possession of audio files establishes a right to redistribute. The root GPL text does not grant rights to recordings owned by others. Do not publish this optional addon or assume third-party audio is included in the main GPL grant. Obtain specific rights or use cleared replacements with owner approval. Do not delete existing development files, rewrite Git history or repackage audio as part of this audit. Repository access itself is separate from releasing ZIPs; owner must review existing public exposure as well as future releases.

Direct reference review: Polestar 0.4.4.1 Polestar.toc lines 22–33 and LICENSE lines 1–14, 51–53 explicitly identify GPL-3.0-only and separate third-party material. The two historically reused control textures are already recorded above; retain notices and corresponding source obligations. EllesmereUI 9.9.6 license.txt lines 1–5 reserves rights in its own material; this audit copies no reference code, fonts, textures or sounds. Review recorded permissions and all remaining artwork before public approval. The existing private package embeds LICENSE.txt and ASSET_PROVENANCE.md, but package integrity is not rights clearance.

### F06 — Owner-authorized single-addon sound library (2026-12-09)

Owner explicitly requested the complete uploaded sound folder be combined into the main addon, with no companion dependency. Owner will contact sound owners for redistribution authorization before public release, and plans further sound additions. This supersedes the earlier separation recommendation, not the rights hold. No ownership or public rights inferred from upload, possession, relocation or approval to develop.

All 412 original Ogg clips are relocated byte-for-byte from addon/DuelsReimagined_SoundPacks/ to addon/DuelsReimagined/Media/Sounds/Packs/ (Countdown 381, Fight 5, Defeat 7, Victory 10, Interface 9), retaining case, paths relative to category, labels and saved selection IDs. Five original main MP3s remain unchanged. Core/SoundPacks.lua now owns the private namespace manifest and loads before playback consumers. No new or altered recordings. Original source baseline 975bb2bfc94398795d737803484515830912bdc5. Regression checks exact old Git blob identities and new ZIP membership. Rights for every unresolved recording, artwork and upstream attribution remain blocked; the main package now includes all 417 audio files. Do not distribute it publicly until clearance or explicitly approved cleared replacements. Existing public repository exposure still needs owner review; no history rewrite or visibility change performed. New audio additions must update the catalogue, evidence/inventory checks, rights log and actual client playback tests. Keep all notices.

Fresh reference inspection: Polestar 0.4.4.1 Core/Init.lua 599–601, Nav/Alerts.lua 333/400, UI/WhileHere.lua 275 (own media playback wrapper), Polestar_Arcade/src/sound.lua 9–18, 19–49 (local media root and bounded native handle ownership; separate licensed module, not copied); EllesmereUI 9.9.6 EllesmereUI.lua 1683–1688 and EllesmereUI_PartyMode.lua 295 (native playback from registered media paths). Preserve existing DR single AudioPlayback owner and built-in/SharedMedia options; no reference code/assets copied.

### Winter Veil Classic — owner-approved exact extraction, 2026-12-09

Source: approved concept generation 2dff3b8c-c8d7-4266-ad1f-e32a96f68170, original full-resolution 1672x941 PNG (SHA-256 fb877b9b56fb54a77a8dbeae8c6b44df275731ace37a9b12dd95981cf2e46159), matching the owner's selected screenshot. Media/Skin/WinterVeilAtlas.png is a 512x512 RGBA atlas, 140803 bytes, SHA-256 af9995fb90992625b78317b43ffce166ccdb814b3defa90d7eba69c47731f708, Git blob bf0fadb15f782d529fdb95ee4aaab013da1e37cf; exact repository blob verified against local extracted bytes. Actual source pixels isolated with hand-traced alpha masks, pale-snow/wordmark isolation and subpixel alpha feathering. Eleven independent cells: frost, crossed-swords crest, left and right lantern/ribbon foliage, static product wordmark, widget top frost, top ribbon, bottom rail/ribbon, main left/right corner snow and a small independently generated radial alpha flake. No regenerated ornaments, full-window screenshot, captured tooltips, game background, numbers or fixed translated labels included. Header caption is live localized text. The layout and current decorations remain separate from controls. Source art masks and cropping may remove some shadows; aspect and anchors are adapted to the real resizable frame.

Fresh reference audit: Polestar 0.4.4.1 Theme/Looks/Hearth.lua 6–9,23–45,76–90 (separate skin pieces and cleanup) and Theme/Anim.lua 3–10,90–99,118–147; then Christmas Snowfall 1.0.0 by AtlasDev, ChristmasSnowfall.lua 1–3,8–12,31–56,90–111 (native translation groups, depth and bounded visibility lifecycle); EllesmereUI 9.9.6 EllesmereUI_Glows.lua 70–74,93–114 (central cleanup). The provided Christmas Snowfall archive contains no express license; no source code or textures copied. Independently authored native animation-group snow owner, 24 main/6 widget maximum, no screen-wide overlay or per-frame Lua. Live client appearance/animation remains unverified. Existing audio rights hold unaffected.


2026-12-09 — Owner deferred the seasonal feature. WinterVeilAtlas.png removed from the installable source; prior extraction and attribution preserved in commit 06292531337335d81ab6965bfad3a7bdbdb54913. Not part of current release inventory. No change to bundled audio or any unresolved rights hold.


2026-12-09 — FooterMedallions.tga (256x64, straight RGBA, top-origin, original vector relief shapes rasterized with supersampling; Git blob bc2dbf2c4340d84caff33bb55d6646f7cff79c9e). Three 64px gold medallions (book, four-direction movement, scroll) and round unread jewel. Independently authored for approved footer refinement; no external image, screenshot pixels or copied reference asset. Shared runtime texture owner, no baked text. Actual small-scale render pending.


### Footer dock — approved 2026-12-09
Source: owner-approved footer revision, generation c4fe963c-3546-426c-9267-1563dafd25c9. A single 128×128 RGBA atlas, Media/Skin/FooterDock.png, Git blob c0c9babf7d7459d877b2bba71ca811d754c71727, SHA-256 913545b2ffcb01dd15dd36d17d6b7ad21a1e8764d21ab09d0a54f9294c62fccc. Cropped and cleaned ornamental group/button relief, burgundy Studio relief, utility face, bottom glint and lower-right grip from the approved artwork; reduced texture resolution/palette and cleaned interior pixels/alpha to isolate reusable surfaces. No fixed text or full screenshot. Existing native icon atlases and localization remain separate. Existing resize art superseded (historical Git objects retained). Reviewed supplied Polestar 0.4.5 Theme/Widgets.lua, UI/GuideFrameLayout.lua and UI/GuideFrameTabStyles.lua for common reusable skins, event-driven reflow and native control ownership; no external source or assets copied. No header or primary rail artwork changes. Live fidelity unverified.


### Unified minimal navigation icons — owner-approved 2026-12-10
Selected source: generation b5b62fdd-d4d8-48b5-a28c-bfda6eeb8604; original 1448x1086 PNG SHA-256 1b352254c84d85f88c3d550e7c7c3a2f9862a53c7759ed47f6f98ee3860629b3, matched to supplied WebP (same layout and artwork; PNG used to avoid WebP compression). Media/Skin/UnifiedMenuIcons.png, 256x256 straight RGBA, 33946 bytes, SHA-256 49a4a4a016e2d7e940c3260cfc5c23a5e5bb324a33a2ff9e2aae0c2e60d7376a; exact Git blob 01ca90b17000d305247b724f5d1c07f87c8da657 verified. Fourteen separate original-resolution glyphs (Hall, Leaderboard, Match History, Combat Review, Achievements, Tournaments, War Games, Options, Studio, Discord, Handbook, Community, Patch Notes, Addon Status). Tight original crops, local background estimation, alpha isolation, edge unmatting and disconnected edge reflection cleanup; opaque symbol pixels retain original source RGB, partially transparent boundary pixels necessarily adjusted. No redraw, palette quantization, source downsampling, baked labels or full screenshot. Existing native controls and proportional layout remain. Edit Mode, Reset window and Reload UI are absent from selected image, so their existing glyphs remain unchanged. Discord modal retains original brand-color glyph. Studio additive accent uses the same extracted cell, with restrained gold pulse and existing Reduce Motion handling. Previous RecordsIcons.png replaced in runtime; old source preserved in Git history. Fresh Polestar 0.4.5 UI/GuideFrameTabs.lua lines 153–166,223 and shared Theme/Widgets.lua inspected: native tab controls, separate texture and state ownership. No reference code or assets copied. Live render unverified.


2026-12-10 — RecordsRail.png cloth-only clarity correction: original asset fe19a976923321481ef23b7eb67fca4824a240c9; new lossless 512x2048 RGBA blob 3c79054ebb4de6de16b2a6c9880d738e70815851 (935707 bytes). Existing cloth detail retained and enhanced; broad inpainting smudges reduced, feathered repair. Zero alpha changes or changes to protected trim, crest and lower banner regions. No new artwork, reference texture, or external material. Studio reuses RecordsSelected.png and UnifiedMenuIcons.png; native gradient adds reflection. Live appearance pending.


2026-12-10 — RecordsClothMatte.png: original-source-independent corrective cloth mask, 512x2048 RGBA, 14853 bytes, SHA-256 54e99e74e4380fb2f1c58b85e224a14dd2dfec29932660a54890e65969c3beaf, Git blob ece9fd55039c8db9b1f623fe36a56ac33f4a3392. Colors sampled from owner-supplied live screenshot (upper approximately 34/12/11, lower 43/16/14); subtle woven variation, feathered alpha confines layer to the upper cloth. Not a new banner, not an icon extraction. Existing original art preserved unchanged. Single reusable companion texture; no baked text or controls.


2026-12-10 — rejected matte-cloth and compressed banner layout rolled back. RecordsRail.png restored byte-for-byte to the pre-animation blob fe19a976923321481ef23b7eb67fca4824a240c9; RecordsClothMatte.png removed. No newly created artwork. Existing RecordsSelected.png sampled for border-only transient illumination, original selected plate retained.


2026-12-10 — owner-approved replacement RecordsRail.png: source generation 027112f2-2387-4a09-af21-d8022e08db42, 724x2172 RGBA source SHA-256 1cf8eecd0eaa4a5b2012f4adbb30fade9300a278c26c2fee6ac4ecb1124cd411. Direct crop (27,13)-(698,2128), removes only stray pixels of alpha <=1 outside crop; Lanczos fit to 478x1560, placed at (2,2) in existing 512x2048 RGBA texture. Existing 482x1564 sampling rectangle retained. New visible alpha bounds (2,5)-(477,1562) remain within sampling region, no clipped metal edges. Transparent surroundings expose existing rail backing instead of the old baked masonry. No redraw, palette quantization, added effects or baked text; modest aspect fit to existing canvas. Final PNG 1098122 bytes, SHA-256 17a1b890a1a5620502669a958ff2e2c67e8b7efb5e0ff26ca12f800602803c66, Git blob e0452a82f87a65a87548ee1d56731a86d1c11110. Supersedes fe19a976923321481ef23b7eb67fca4824a240c9; original retained in Git history. PNG round-trip and exact upload identity verified; live appearance pending.


### Featured command rail — approved 2026-12-10
Owner-selected generation d8bebc22-8e58-46fd-abc9-e3d5d744d331, original `duels_reimagined_modern_hall_footer.png` (1672x941). One 1024x128 RGBA native-resolution atlas `Media/Skin/FooterCommandRail.png`, 67619 bytes, SHA-256 19ca1d43acaa028a9fc87d2c79042cbc78d1620e5a0252218872963df0e113a7, Git blob 771ba642d5cb53a056ad5d6748839559f37d412a. Direct central rail crop (380,836)-(1150,907), beta capsule (215,856)-(274,884), triangular resize ornament (1562,850)-(1613,899). Alpha silhouettes isolated; baked text/icons/dividers removed from dark face using adjacent same-row source pixels; original decorative metal and wing detail retained, no downsampling or redraw. Five sections preserve end caps and center crest at responsive widths; two simple spans stretch. Original native icon atlas, label localization, click handlers and resize ownership reused. No full screenshot in runtime, no external art or code copied. Supersedes and removes FooterDock.png. Source extraction and upload identity checked; exact in-game appearance pending.


### Seamless crimson footer — Concept 1, 2026-12-10
Owner-approved source f8b353af-d2ce-482c-960b-f7dd76e72a90, `duels_reimagined_sleek_crimson_footer.png` (1672x941), SHA-256 c305ef29983ae45bde70ec72f50790f2e76a8520a5692ab35c85b88adb39a0a9. Replaced FooterCommandRail.png with a 2048x128 RGBA atlas, 80231 bytes, SHA-256 82069a4600c93f2db8fc2fd515cf6c2dc9e0cfda831d82b507274182eabf6535, Git blob 673cacc6bb4946c848df7deac20d9c7604f5b282. Original crop (44,782)-(1558,841), 1514x59. Native pixels for the full-width black-to-crimson background, central plate, gold trim and crests retained; only baked labels, icons, badge and divider pixels removed with local same-row interpolation. Upper crest isolated by alpha; existing approved badge and resize ornament copied byte-for-byte at the same atlas offsets (0,76,59,28) and (68,76,51,49). Native labels, icons and dividers rendered separately. Original Discord glyph restored from Controls/discord.tga, with original blue-purple tint. No new runtime artwork file or external media; previous atlas remains in Git history. Exact upload checked; live visual verification pending.


### Minimal Prestige duel widget — Concept 06, 2026-12-10
Owner-approved generation 239b430e-f547-4854-9022-a25306b3adcf, 1672x941 PNG concept sheet, sixth concept crop (418,470)-(836,941). New 128x64 straight-RGBA atlas Media/Skin/MinimalPrestigeParts.png, 7729 bytes, SHA-256 f3e58284a1f7ddf5d40c507d4e865cbcea24dcaea5b7a5abb711e2195644bd06, Git blob 6a77ce7257ebf80d8b29f4e4d8967a9058c4f838. Four corner crops, separate rails, unobstructed glass color samples and extracted button bevels; outside scenery alpha-masked, lettering and stray icon pixels cleaned, pieces downsampled into compact cells. No baked controls or reference-addon code/assets. Existing timer, health track and fill, red forfeit, native icons and localization retained. Polestar 0.4.5 Sheen.lua (separate bevel/gloss layers) and GuideFrameWindow.lua (resize/layout ownership), and EllesmereUI 9.9.6 SKINNING_API.md (independent painting) inspected. Exact asset blob verified; live appearance pending.


### Smooth Minimal Prestige revision — 2026-12-10
Owner-approved revised concept generation 7e2032dc-6311-4960-ac09-6c13c6c83254, lossless counterpart minimal_prestige_duel_interface.png (1254x1254). Replaced Media/Skin/MinimalPrestigeParts.png with 128x128 straight RGBA, 14953 bytes, SHA-256 3be3e4d75cb61bbff1df2adf6d084776e19565008c2d00ce80545abee4e71037, Git blob ea4ba6ad0f89a81730cc69f92ae6593504cb841a. Source crops: left upper (135,111)-(187,163), left lower (135,1021)-(187,1073), crest (488,101)-(592,142) and (480,1028)-(584,1073), unobstructed reflection (590,120)-(717,197), three left button caps from (214,214), (534,214), (233,766), each 42px wide, full button height. Rounded alpha silhouette isolation, small inner-edge blending into sampled source glass color, mirrored right caps and corners, matched repeated source boundary pixels for spans, feathered reflection and crests. Lanczos sampling and lossless PNG optimization; no baked text or screenshots, no reference-addon artwork or code. 36px corners render at 20 UI units, separate pill caps preserve geometry as width changes. Polestar 0.4.5 Sheen.lua lines 60–149, 237–243 and GuideFrameWindow.lua resize path inspected; EllesmereUI 9.9.6 SKINNING_API.md inspected. Existing native health, timer, red forfeit, text, controls and interaction eligibility unchanged. Local chrome-only texture composition inspected; not a live game capture. Previous asset remains in Git history.


### Options Command Center (2026-12-10)
Source: owner-approved corrected concept 8dbc99c3-f1d7-41fd-8c47-090c3d99357c, 1671x941. CommandCenterParts.png 1024x512 full-color RGBA, Git blob e2b30adfef84af3694624e6b316915d0a6c21ba0. Unobstructed monitor crop (620,225)-(850,342), crimson scenery (1250,225)-(1548,342), rail fabric (353,484)-(583,767), and selected pill rim (350,231)-(582,294), live text/arrow/icon removed with adjacent face sample and rounded alpha mask. Feathered decorative inlay edges, independent native nine-slice rim. No screenshot-backed controls, palette reduction or reference assets. Other category banners reuse existing owned Coliseum, Ulduar and War Games arena art and native glyphs. Actual visual match at all scales pending in-game review.


### Command Center visual correction (2026-12-10)
First in-game pass showed missing art and inactive button outlines. CommandCenterFinish.png (1024x256 full-color RGBA, Git blob 35e45debf56011c35e5ff934c17221cad4ba011b) directly extracts the approved concept's entire 960x136 banner at (605,216)-(1565,352); text-only masks with feathered reconstruction remove baked title/caption. Three contiguous spans preserve scene and monitor proportions. Card rim samples from (604,365)-(1067,534), 4x34 header gradient sampled from an unobstructed column, rail symbols isolated by brightness mask and soft alpha. No new reference code or art copied. Existing CommandCenterParts.png still supplies rail fabric and selected plate. Full-color upload verified against local bytes; visual matching at runtime remains unverified.


### Command Center detail finish (2026-12-10)
Owner-marked live review requested concept-accurate rail, category rows, card headings, action button, scrollbar. CommandCenterPolish.png (1024x512 RGBA, Git blob 61e72fd519bc03ae2de6faae0ae5b3e192b51bfc) contains full cleaned rail (0,0,241,512), selected button (244,0,244,75), header (244,80,462,40), red utility face (244,126,298,33), and isolated card glyphs. Extracted from the same corrected approved concept; live text and source icon traces removed; original rim samples preserved. Scroll track and thumb are original authored rounded metal shapes at (420,170,24,48) and (456,170,24,48), not extracted from the reference addon. Existing hero artwork unchanged. Full-color upload verified; no visual acceptance claim until WoW review.


### Duel Finale (2026-12-11)
Source: owner-approved paired Victory/Defeat concept 72dde2a1-50ec-4449-b443-8efb45c25bf1 (1672x941 original). Victory source crop (830,5)-(1420,335); Defeat crop (830,480)-(1420,815). Upper crest, lateral laurels/pennants and lower ornamental sweep isolated by feathered spatial and luminance/color masks; central result lettering, opponent/rating text, character, scenery and HUD excluded. Isolated ornaments sampled at 320x122 and palette-quantized for transfer only; verified compressed transfer checksums 2234030713 and 2121760858; interpolated into uncompressed 512x128 BGRA true-color alpha TGA, fully transparent one-pixel outer border, zero RGB for zero alpha. DuelFinaleVictory.tga Git blob 0a393d041f2ef39b35f90ec633411151ae207c4b; DuelFinaleDefeat.tga Git blob 5b9e8ae79d510315d48acf9b3ff746a48cd1e955. Text remains native and editable; existing owned Showdown haze/ribbon/divider assets reused. No Cinematic code, media, scripts or dependency. Extraction is actual original ornamental art, not a pixel-exact flattened screenshot; live world/character angle and typography vary. In-game visual fidelity unverified.


### Duel Finale artwork rollback

The owner rejected the extracted Victory/Defeat ornaments in Forever. Both new TGA files removed from the current installable tree, preserved in commit bbfadaebc19d96a02c9db03b2568e57c987f0d2c. Original result artwork restored. No additional reference artwork used.

### Original result audio restoration — 2026-12-16
Owner re-supplied the original 2026-11-25 archive vicdef.rar, explicitly requesting untrimmed source files and runtime-only fades. All seventeen original MP3 files were recovered, inspected using ffprobe, and transferred byte-for-byte; each Git blob SHA matched the locally extracted original. Runtime paths: Media/Sounds/Packs/Victory/victory1.mp3 through victory10.mp3 and Media/Sounds/Packs/Defeat/defeat1.mp3 through defeat7.mp3. The seventeen previously processed OGG counterparts are removed from the current package (historical Git objects remain). No re-encoding, normalization, audio trimming, or synthetic endings. Duration metadata measured from originals; longest 10.214s. Playback limits belong to the existing AudioPlayback / DuelResult lifecycle. Studio standalone bundled preview receives complete source duration plus 0.25s cleanup margin; actual result sound fades through existing 550ms exit. Total sound-pack inventory unchanged at 412 files (395 OGG, 17 MP3). Original-hash regression test pins the source bytes. User supplied and authorized restoration; underlying third-party redistribution rights are not independently established and must be cleared before release. Earlier processed-result-audio descriptions are superseded by this entry only.
