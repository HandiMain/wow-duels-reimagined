# Hall artwork

The Hall uses the existing Unranked TrainingRoom, the approved rank crests, shared information panels, and one fixed layout. Six full-quality rank textures (HallAspirant.png through HallGrandmaster.png) are bundled in Media/Skin/Hall. Their original 1672x941 pixels are centered in 2048x1024 canvases and cropped proportionally at runtime. The asset marker UI/HallSceneAssets.lua is enabled in the same commit as the six assets. Packaging tests require all six textures. Duelist uses the approved-set waterfall terrace provisionally. No third-party reference art was copied.

The Hall uses the live competitive data provider only. Rank progression emblems retain informational tooltips; they do not change the player's rank. Temporary Hall simulation commands and their page-local fixture have been removed. Offline layout and artwork regression coverage remains.
