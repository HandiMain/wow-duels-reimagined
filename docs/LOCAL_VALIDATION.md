# Local validation and Lua compiler headroom

Run from the repository root before installing a development update.

Requirements: Python 3, Git with the repository history, and stock Lua 5.1
interpreter/compiler. On Windows, add both executables to PATH or specify their
full paths. The test tools do not load WoW or change SavedVariables.

```powershell
python tools/community/preflight.py --lua lua5.1 --compiler luac5.1
```

If editing an existing checkout, add `--baseline-ref HEAD` to compare against
the currently committed version as well as the fixed pre-V25 checkpoint.
For compiler-only measurements, run `python tools/community/audit_lua_limits.py
--enforce`. The preflight exits nonzero for any failed check.

The shared preflight runs the existing 29 runtime contracts and Python test
discovery. GitHub Actions uses the same runner, checks the exact triggering
commit, and additionally compares headroom against the preceding pushed SHA.
It does not bypass known failing tests.

Budgets: 40 captured variables, 150 debug-lifetime live locals, 180 register
slots. Every Lua file must compile under stock 5.1. Existing above-budget
resource use can stay unchanged or decrease; increasing the sorted per-file
above-budget resource distribution is rejected, including additional
above-budget functions. The fixed baseline is 18792b6b4d253534dd93fdebe3247c7474ffe129.
This comparison is per-file/per-resource, not a proof of function identity:
redistribution between functions can escape detection if the distribution
does not increase. Debug local lifetimes approximate active locals. Review
warnings individually and reduce headroom pressure during O04. WoW-specific
client behavior still requires live checks.

No branch protection or install hook is configured by this change. A failed
preflight must be treated as a stop signal, not as permission to pull into WoW.
If GitHub has no matching-SHA result, the build is unverified.

## Private installation package

After matching-commit preflight passes, make a private ZIP from that exact
revision (not from uncommitted changes):

```powershell
python tools/community/package_private.py --ref HEAD --output DuelsReimagined-private.zip
```

Use the printed commit and SHA256 in test evidence. The ZIP contains one
`DuelsReimagined/` folder, tracked runtime files, the repository GPL license
and the asset provenance record. It rejects unexpected files, symlinks,
case-conflicting paths and mismatched TOC inventory. It refuses to overwrite
an existing ZIP. The regression suite checks exact contents and reproducibility.
Do not extract over an existing installation without backing up the old addon
and SavedVariables first. This tool neither publishes nor activates anything.
The current TOC still lacks approved release version metadata; public epoch,
final notices review and real-client installation/peer tests remain open.

## Single-folder sound library upgrade

The main addon now contains the complete sound library in Media/Sounds/Packs and loads its internal Core/SoundPacks.lua catalogue. The old companion folders are retired. With WoW closed, back them up outside Interface/AddOns and replace the main addon with the complete matching tested folder. Keep all SavedVariables and saved sound selections; no reset required. The private ZIP includes every bundled audio clip and notices. No public distribution until redistribution rights are confirmed, including future clips. New audio assets belong in the existing category paths and catalogue; update inventory and provenance and repeat native playback tests. Optional integrations remain optional.
