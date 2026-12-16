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
            left={path="Artwork\\PatchNotesHero.png",uv={.028,.27,.15,.85}},
            right={path="Artwork\\Backgrounds\\coliseum.tga"},
        },
        features={
            {title="Ranked & Unranked Duels",description="Challenge rivals and track your progress.",
             art={path="Artwork\\Landing\\LandingArena.png"},target="page:hall:overview"},
            {title="Duelist Profiles",description="Build your identity and showcase achievements.",
             art={path="Artwork\\Backgrounds\\glory.tga"},target="page:profile:profile"},
            {title="Combat Review",description="Review your fights and learn from each duel.",
             art={path="Artwork\\Atmosphere\\HallActivity.png"},target="page:review:combat-review"},
            {title="Community Competition",description="Organize tournaments and explore War Games on Retail.",
             art={path="Artwork\\Backgrounds\\gladiator.tga"},target="page:tournaments:overview"},
        },
        entries={},
        gettingStarted=true,
    },
}
