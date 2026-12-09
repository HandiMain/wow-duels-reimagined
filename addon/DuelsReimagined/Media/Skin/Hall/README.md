# Hall artwork

The TrainingRoom, panel textures, ornaments and icon pieces are crops from the owner-approved Unranked Hall concept. The visible source artwork is retained; occluded pixels cannot be recovered from a flattened concept, so concealed areas fade to the existing dark surface rather than bake in text or rank badges. The original rank artwork remains under `Media/Artwork/Ranks`. `Style.InformationPanel` composes independent corners, straight edges, header, body and divider; only straight runs stretch. The Hall's rank scene registry presently contains only Unranked; other ranks use existing atmospheric art until their artwork is approved.

The temporary `/duels hall preview` is a page-local fixture, clearly marked SIMULATED. It never writes to saved variables or peer data and clears on page hide. Remove the fixture and command before a release. No external reference-addon code or artwork was copied.
