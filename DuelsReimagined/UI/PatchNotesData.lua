local _,ns=...
local review=ns.Client and ns.Client.CombatReviewEnabled==true
ns.PatchNotesData={
    {
        key="release-1-2-0", id="release-1-2-0",
        version="v1.2.0", navTitle="A new look", date="2027-01-02", demo=false,
        title="A new look for duels",
        summary="From the first challenge to the final blow.",
        overview="From the first challenge to the final blow.",
        hero={
            left={path="Artwork\\PatchNotes\\1.2.0\\Crest.png",aspect=2,fit="contain"},
            right={path="Artwork\\PatchNotes\\1.2.0\\Clash.png",aspect=2},
        },
        features={
            {title="Turning Point",description="Open Replay in Combat Review. Slow down a key exchange or compare your timing across two fights.",
             art={path="Artwork\\PatchNotes\\1.2.0\\Timing.png",aspect=2},target="page:review:combat-review"},
            {title="The Spectral Duel Widget",description="Keep your rank and XP in sight, even when folded. A new compass warns you when you stray too far.",
             art={path="Artwork\\PatchNotes\\1.2.0\\Spectral.png",aspect=2}},
        },
        entries={
            {category="Duels",title="Three, two, one",symbol="swords",description="Unranked keeps it simple. Ranked and Showdown introductions show both players. Change them in Studio."},
            {category="Results",title="A crown for the winner",symbol="swords",description="Check your rewards, open a replay or ask for a rematch. Pick a Showdown round to see the score."},
            {category="The Hall",title="Your climb comes alive",symbol="swords",description="See each rank come to life. Click your latest rating change to revisit the fight.",target="page:hall:overview"},
            {category="Profile",title="All 11 effects refreshed",symbol="gear",description="Try the new animations in Collections, even before you unlock them.",target="page:profile:profile"},
            {category="Studio",title="Alerts on your terms",symbol="gear",description="Keep alerts above the widget or detach them in Studio. Move and resize detached alerts in Edit Mode."},
            {category="Options",title="Prefer less movement?",symbol="gear",description="Turn on Reduce Motion for calmer effects. Your countdown font now works in previews and duels."},
        },
    },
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
-- Keep release history intact as new notes are added at the top.
for _,release in ipairs(ns.PatchNotesData) do
    if not review or release.id=="release-1-0-0" then
        for i=#release.features,1,-1 do
            if release.features[i].target=="page:review:combat-review" then table.remove(release.features,i) end
        end
    end
end
