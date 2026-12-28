local _,ns=...
-- Every version owns its authored text, its artwork and real Search targets.
-- This launch preview is not a public release. The changelog owns development
-- history; published records must use stable IDs and an approved release date.
ns.PatchNotesData={
    {
        key="player-testing", id="development-2026-12-09",
        version="v1.0.0", navTitle="Launch preview", candidate = true,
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
-- The initial release does not advertise the postponed feature.
if ns.Client and ns.Client.CombatReviewEnabled==false then
    for _,release in ipairs(ns.PatchNotesData)do
        for i=#(release.features or {}),1,-1 do
            if release.features[i].target=="page:review:combat-review" then table.remove(release.features,i) end
        end
    end
end
