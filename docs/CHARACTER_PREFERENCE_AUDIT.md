# Character preference ownership audit

Approved: character-specific settings by default, explicit account exceptions, one Settings owner. No new profile manager. Existing account settings become a frozen migration template; each character inherits a detached bounded copy on first load, and subsequent resets cannot fall back to the template. New characters use that template if present. Last workspace and support history/reports/baselines are deliberately not inherited. Existing title, showcase, review, cosmetic and objective data remain under their existing character-specific accessors. Fixed production gates are not player settings.

## Scope
- Account: addon/Handbook language, Reduce Motion, diagnostic-history permission, feature-hint preference and seen markers, tutorial acknowledgement, patch-note/update acknowledgement. Retired keys are cleanup-only.
- Character: every registered nonfixed gameplay and visual setting, access and menu layout, Studio palettes and selected sounds, wheel layout (still separately keyed by client), quick action favorites, War Games arena favorites, navigation workspace, diagnostic history/reports/baselines.
- CompetitiveStorage: unchanged by this preferences checkpoint. Account competitive evidence/challenges and character histories remain separate. Blizzard owns keybinding scope.
- Unknown keys cannot write through the preference view. The view is private and never serialized. Existing normalized getters, setters, callbacks, layout validators and reset functions remain the behavioral authority.
- Corrupt or unsupported preference roots are preserved and use session-only defaults. No historical records or diagnostic exports are copied across characters.

## Reference audit
Polestar 0.4.5 Core/Profiles.lua (deepCopy, ForCharacter, UseForCharacter, runMigration); EllesmereUI 9.9.6 EllesmereUI_Profiles.lua (DeepCopy, ResolveSpecProfile); Cinematic 2.1.48 Profiles/Profiles.lua (IsProfileKey, CopyTable, IsCharacterProfile). Adopt detached copies and explicit ownership; avoid profile switching, class/spec selection, external dependencies and UI changes.

## Verification
Dedicated actual Settings runtime test: migration, reload, alt isolation, default/reset, account exceptions, nested table detachment, invalid roots, and untouched competitive data. Live UI and compatibility with integrations require Retail/Forever testing. Older tests expecting account-wide preferences must be updated to assert the new ownership. No release/version bump.
