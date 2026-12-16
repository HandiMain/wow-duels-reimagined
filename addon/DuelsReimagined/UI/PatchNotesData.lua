local _, ns = ...

-- Actual development changes only. A candidate is not a public release or
-- an advertised semantic version. Add a released record after approval.
ns.PatchNotesData = {
    {
        key = "player-testing", id = "development-2026-12-09",
        version = "v1.0.0", navTitle = "Latest Update", candidate = true,
        title = "Player testing build",
        date = "2026-12-09",
        summary = "Combat safety and interface reliability improvements.",
        overview = "Combat safety and interface reliability improvements.",
        highlights = {
            "Combat safety",
            "Interface performance",
            "Ranked duels",
        },
        entries = {
            { category = "IMPROVED", title = "Combat safety",
              description = "Duel range checks now wait until combat ends.",
              symbol = "swords" },
            { category = "IMPROVED", title = "Interface performance",
              description = "Reduced redundant page refreshes and model loading.",
              symbol = "gear" },
            { category = "UPDATE", title = "Ranked duels",
              description = "The ranked season opens December 25, 2026 at 00:00 UTC.",
              symbol = "scroll" },
        },
    },
}
