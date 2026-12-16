# Version and release management — V01–V05

Approved 2026-12-16. The owner explicitly chose **1.0.0** throughout beta and the first release. No automatic version bumps, main writes, tags or publication. Both branches are public repositories; develop is intended for the developer's use, not access-controlled.

| Field | develop before launch | main after approval | develop after launch |
| --- | --- | --- | --- |
| TOC Version | 1.0.0 | 1.0.0 | 1.0.0 |
| TOC X-DR-Channel | beta | release | dev |
| Footer | v1.0.0 BETA | v1.0.0 | v1.0.0 DEV |
| Notes | candidate / Unreleased | reviewed release archive | archive + Unreleased |
| Distribution | developer testing | players | developer testing |

## V01 — one source
The shipped TOC declares the numeric version and channel on Retail and Forever. UpdateNotices is the runtime reader/parser and exposes GetBuild, GetBuildPresentation, PresenceToken, DecodePresence and LatestPublished. The release channel is accepted only with an exact latest reviewed release record (demo=false, not candidate, stable ID). Invalid/unknown metadata is never public. Diagnostics retains the numeric metadata and exact source fingerprint, with a validated structured Build channel line. BuildIdentity distinguishes exact packaged bytes, not installed-file attestation. CompetitiveManifest remains the independently regenerated competitive source identity.

## V02 — presence versus compatibility
Reuse P1 hello/announcement, current roster binding, restriction checks, throttles and session cleanup. A bounded suffixed token is backward-compatible with the old token grammar; old peers remain detected, but older clients do not count suffixed versions as numeric update claims. Legacy numeric or safe old tokens are channel unknown. Channel is self-reported, not proof of authenticity, and never enables a gameplay action. Same public version does not prove equal source, rules or capabilities.
**Important:** ranked challenge code currently requires exact scoped season descriptors including CompetitiveManifest. Keep that safety gate unchanged. Main and develop can play together when that descriptor and the existing per-feature protocols match. UI-only changes outside manifest inputs (including channel metadata and Patch Notes) keep the descriptor unchanged. Changes to protected competitive inputs can intentionally block ranked cross-build until the same reviewed changes are promoted or an explicitly designed, tested compatibility-contract migration is authorized. Do not copy/forge an old fingerprint to bypass a mismatch. Test both branches against each other before every competitive release. Unranked native duels and independent protocol-compatible features do not acquire a new version gate.

## V03 — safe update hints
Only two distinct current confirmed group members explicitly reporting a plausible newer release-channel version can trigger a hint on a locally declared matching release build. Beta/dev/unknown claims do not vote; no automatic download, external request or new network engine. Existing notification deferral, snooze and official release link retained. A peer can lie, so the wording remains peer-reported and directs players to official releases. Developer builds do not show ordinary release hints.

## V04 — permanent record
Update CHANGELOG.md Unreleased in the same commit as each approved player-facing change (Added, Improved, Fixed, Removed, Client-specific, Compatibility). Capture player value and verification limits, not every internal file edit. During beta, keep 1.0.0 unchanged. Reconcile this initial inventory with the actual code and verification evidence when preparing the launch notes. Preserve release entries and stable IDs forever. Candidate notes in the game are separate from an approved released archive. Only published catalogue entries drive the account-wide reminder.

## V05 — release preparation, manual authorization
1. Freeze a reviewed develop commit; resolve preflight failures, check build/source manifests, test both client packages and real mixed-build peers; satisfy all applicable release register and asset permissions.
2. Owner explicitly approves the scope and version. First release stays 1.0.0; later fixes increment patch, features minor, incompatible major changes require deliberate protocol/migration review. Keep the develop version equal to the latest shipped release until the next release candidate is explicitly approved. Use separate private isolated packages for unsafe protocol/ranking experiments.
3. Review Unreleased and archive under `## [1.0.0] - YYYY-MM-DD` (actual approved release date). Write/localize the matching release record in UI/PatchNotesData.lua with stable key/id, version, date, summary, entries and demo=false; omit candidate. Remove development-only rehearsal and candidate records from the public package. No fake published entries. Keep previous releases.
4. In the exact **approved release package only**, set X-DR-Channel: release, regenerate CompetitiveManifest if its inputs changed, then regenerate BuildIdentity after every packaged-byte change. Run `python3 tools/community/test_release_version.py --release` and the full preflight for that exact committed package; retain evidence. The guard checks metadata/archive consistency, not publication or safety by itself.
5. Only after explicit authorization promote verified files to main and create the matching tag/release. Never auto-merge develop, auto-tag or auto-publish. Review the exact release diff and package before distribution.
6. On develop retain the same public version, set X-DR-Channel: dev, restore Unreleased and development-only notes if needed, regenerate exact source identity, and confirm mixed-branch compatibility. Published notes remain identical and are never overwritten by candidates.

## References and evidence
Polestar 0.4.5: Core/Update.lua (64–132 release parsing/plausibility; 228 onward peer hints; 319 onward throttled version exchange), Quests/Party.lua (182–196 handshake). EllesmereUI 9.9.6: EllesmereUI.lua (3575–3628 shared version and account last-login stamp), EllesmereUIOptions/EUI__General_Options.lua (237 onward versioned authored records), EUI_WhatsNew_Options.lua (22–28 navigation, 512 onward rendering/reminder). Independent implementation; no source or media copied. Preserve exact identity and conservative rules rather than assuming a peer version is a compatibility certificate.

Status: implementation pending exact automated and in-game verification; prior preflight failed. No main promotion, release, or tag performed.

### Automated evidence — initial V01–V03 checkpoint
Commit 18c1b64fb3f96489caa9fe4c8df44e4e35ffbbce, workflow 49796190538, job 153416157055: update-notification Lua 5.1 runtime simulation PASS (including release-only peer voting and beta/dev guards), competitive manifest and full build identity tests PASS. Full preflight 52/58, FAIL. Existing compiler-headroom, diagnostics ownership, competitive UI, localization parity and discovery failures remain; two static tests expected pre-channel source strings and were revised to assert the stronger current contract. Final V04–V05 build has separate CI evidence pending. No multiplayer or native WoW claim.

## Patch Notes artwork rule (approved December 16)
Every future published update must own unique, theme-matched hero artwork and illustrated feature cards where useful, referenced by its release record and retained in the archive. Bug-fix-only releases may use one unique hero. Reuse Options category rail/buttons and shared visual components, keep text live and localizable, and verify image inventory/size/rights before publication. See PATCH_NOTES_TEMPLATE.md. The launch design is approved; the GitHub implementation initially uses existing owned placeholder artwork pending installation of the extracted concept art pack. Do not mark visual verification complete until the actual art is committed and tested.
