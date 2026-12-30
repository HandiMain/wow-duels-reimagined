local _,ns=...
local review=ns.Client and ns.Client.CombatReviewEnabled==true
ns.PatchNotesData={
    {
        key="release-1-1-0", id="release-1-1-0",
        version="v1.1.0", navTitle=review and "Combat Review" or "Ranked duels", date="2026-12-30", demo=false,
        title=review and "Combat Review" or "The Rating Ladder",
        summary="Both players need this update for Ranked.",
        overview="Both players need this update for Ranked.",
        hero={
            left={path="Artwork\\PatchNotes\\1.1.0\\Crest.png",uv={0,1,0,.625},aspect=1.6,fit="contain"},
            right={path="Artwork\\PatchNotes\\1.1.0\\Battle.png",uv={.33,1,0,1},aspect=2.68},
        },
        features={
            {title="Combat Review",description="Experimental. Replay your spells or compare two duels.",
             art={path="Artwork\\PatchNotes\\1.1.0\\Review.png",aspect=2},target="page:review:combat-review"},
            {title="The Rating Ladder",description="See why a rematch earned less credit in the Ranked chapter of the Handbook.",
             art={path="Artwork\\PatchNotes\\1.1.0\\Ranked.png",uv={.5,1,0,1},aspect=2},target="page:hall:overview"},
        },
        entries={
            {category="Ranked",title="From Season 2",symbol="swords",description="Place with one friend. Beat established rivals to climb past 2,199."},
            {category="Update",title="Get update",symbol="gear",description="Copy a download link when two players report a newer version."},
        },
    },
    {
        key="release-1-0-0", id="release-1-0-0",
        version="v1.0.0", navTitle="Season 1", date="2026-12-28", demo=false,
        title="Welcome to Duels Reimagined",
        summary="A new home for competitive dueling.",
        overview="A new home for competitive dueling.",
        hero={
            left={path="Artwork\\PatchNotes\\1.0.0\\HeroLeft.png",uv={0,1,0,.625},aspect=1.6,fit="contain"},
            right={path="Artwork\\PatchNotes\\1.0.0\\HeroRight.png",uv={0,1,0,.75},aspect=8/3},
        },
        features={
            {title="Ranked & Unranked Duels",description="Challenge rivals and track your progress.",
             art={path="Artwork\\PatchNotes\\1.0.0\\Duels.png",aspect=2},target="page:hall:overview"},
            {title="Duelist Profiles",description="Build your identity and showcase achievements.",
             art={path="Artwork\\PatchNotes\\1.0.0\\Profiles.png",aspect=2},target="page:profile:profile"},
            {title="Combat Review",description="Review your fights and learn from each duel.",
             art={path="Artwork\\PatchNotes\\1.0.0\\CombatReview.png",aspect=2},target="page:review:combat-review"},
            {title="Community Competition",description="Organize tournaments and explore War Games on Retail.",
             art={path="Artwork\\PatchNotes\\1.0.0\\Community.png",aspect=2},target="page:tournaments:overview"},
        },
        entries={},
        gettingStarted=true,
        gettingStartedArt={path="Artwork\\PatchNotes\\1.0.0\\GettingStarted.png"},
    },
}
-- Launch notes never offered Combat Review. Keep the two releases independent.
table.remove(ns.PatchNotesData[2].features,3)
if not review then table.remove(ns.PatchNotesData[1].features,1) end
