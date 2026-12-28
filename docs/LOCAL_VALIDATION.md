# Local validation and Lua compiler headroom

Run from the repository root before installing a development update.

## Windows verification

Run one of these commands from PowerShell.

```powershell
# Current files, including uncommitted changes
.\Verify.ps1

# Same checks without updating the laptop sync folder
.\Verify.ps1 -LocalOnly

# Exact migrated baseline, independent of local edits
.\Verify.ps1 -Ref 5276cd7

# A committed build after several commits, compared to the last verified SHA
.\Verify.ps1 -Ref HEAD -BaselineRef 5276cd7
```

The runner reads local history and uses a temporary repository with a private
index. It verifies every snapshot file against its Git blob before testing.
The installed addon stays untouched. A successful working-tree run on develop
also updates the verified Retail copy when local sync is enabled. Use
`-LocalOnly` to skip that copy for one run. Windows CRLF checkouts otherwise fail
the raw-byte competitive and package identity tests. Never regenerate those
identities just to compensate for checkout line endings.

The default snapshot includes current tracked and non-ignored untracked
files. Its tree ID appears in the summary. With edits, HEAD remains the
base for the committed private ZIP test. Rerun with `-Ref HEAD` after
committing for exact-build evidence. The compiler always compares with the
fixed checkpoint below and also the first parent (or `-BaselineRef`).
Local edits add HEAD as a comparison.

Each run writes to `%LOCALAPPDATA%\DuelsReimagined\reports\<UTC timestamp>\`.
Start with `summary.txt`. Inspect `preflight.log` for full check output and
tracebacks, `preflight.json` or `preflight.md` for per-command exits,
`inventory.log` and the four localization files for inventory, and
`standalone.log` for additional mocks. Setup exceptions go in `error.log`.
Exit 0 requires the inventory, full preflight, clean Python discovery without
skips, and all seven standalone checks. A drop below 60 preflight checks or
474 discovered tests also fails the run. The Python suite is one preflight
step. The standalone checks have a separate count.

The configured tools are Python 3.12 and Git for Windows from the local Codex
runtime, with no external Python packages required. Override discovery with
`-Python`, `-Git` (full executable paths) or `-LuaDir` (the 5.1 directory).
Under `%LOCALAPPDATA%\DuelsReimagined`, `lua51\lua.exe` and `lua51\luac.exe`
are stock Lua 5.1.5 for all original preflight checks and the Studio and
Versus standalone scripts. Five standalone tournament mocks use the newer
environment arguments to load/loadfile and run under `lua54\lua.exe` (5.4.8).
Both were built from checksum-verified [Lua source archives](https://www.lua.org/ftp/)
using [Zig 0.13.0](https://ziglang.org/download/) as the C compiler.

The offline run excludes remote credit refresh and publication. Credits
regressions use local fixtures. The approved-release-only metadata guard,
live client and peer testing, and approval rules remain in
[release management](RELEASE_MANAGEMENT.md) and the [register](RELEASE_VERIFICATION.md).

## Direct preflight on an LF checkout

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

The shared preflight runs the compiler audit, 58 runtime contracts and Python test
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
