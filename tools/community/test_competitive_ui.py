from pathlib import Path
import unittest
ROOT=Path(__file__).resolve().parents[2]
ADDON=ROOT/"addon"/"DuelsReimagined"
def read(path):return (ADDON/path).read_text(encoding="utf-8")
class CompetitiveUI(unittest.TestCase):
    def test_approved_sidebar_order_and_single_paint_owner(self):
        n=read("UI/Navigation.lua")
        self.assertLess(n.index('key = "hall"'),n.index('key = "leaderboard"'))
        self.assertLess(n.index('key = "leaderboard"'),n.index('key = "matchhistory"'))
        self.assertLess(n.index('key = "matchhistory"'),n.index('key = "review"'))
        self.assertLess(n.index('key = "review"'),n.index('key = "achievements"'))
        self.assertLess(n.index('key = "achievements"'),n.index('key = "tournaments"'))
        self.assertLess(n.index('key = "achievements"'),n.index('key = "wargames"'))
        self.assertIn('if section.key == "wargames" then return ns.Client.IsRetail() end',n)
        self.assertIn('if section.key == "wargames" and not ns.Client.IsRetail() then return end',n)
        self.assertIn('local pitch=h*.060',n)
        self.assertIn('if key=="wargames" or key=="studio" then divider:Hide() end',read("UI/Style.lua"))
        self.assertIn('Style.MenuButton(button, section.key, section.label, menuOpts)',n)
        self.assertNotIn('{ key = "profile", label = "Player Profile"',n)
        self.assertNotIn('CompetitiveUI.Plaque',n)
        self.assertNotIn('DuelWarGamesPlate.png',n)
        self.assertNotIn('label:Hide()',n)
        self.assertIn('wargames={263,67,114,47}',read("UI/Style.lua"))
        self.assertIn('backButton:SetShown(can or (page and (page.competitive or page.achievements or page.tournament)) or false)',n)
        self.assertIn('backButton:SetEnabled(can)',n)
        self.assertIn('page and (page.achievements or (page.competitive and page.key~="overview")) then Select(1,1,false,false,true)',n)
        import struct
        style=read("UI/Style.lua")
        for name in ("Unranked","Aspirant","Contender","Veteran","Duelist","Master","Grandmaster"):
            art=ADDON/"Media/Artwork/Ranks"/(name+".png")
            data=art.read_bytes()
            self.assertEqual(data[:8],b"\x89PNG\r\n\x1a\n")
            self.assertEqual(struct.unpack(">II",data[16:24]),(512,512))
            self.assertIn(name+".png",style)
        self.assertNotIn("DuelCompetitiveAtlas.png",read("UI/CompetitiveUI.lua"))
        self.assertNotIn("DuelCompetitiveAtlas.png",read("UI/Tooltips.lua"))
    def test_navigation_keeps_shared_owner_and_deferred_review_gate(self):
        n=read("UI/Navigation.lua")
        self.assertIn('local menuOpts={primary=isPrimary,selectionGlow=true,recordsSidebar=isPrimary,footerDock=not isPrimary}',n)
        self.assertIn('local visual=Style.MenuButton(button, section.key, section.label, menuOpts)',n)
        self.assertIn('if not ns.CombatReviewPage then',n)
        self.assertIn('if sections[i].key == "review" then table.remove(sections, i) end',n)
        self.assertLess(n.index('if not ns.CombatReviewPage then'),n.index('local primaryKeys ='))
        self.assertIn('if showTabs then EnsureSubTabs(sectionIndex) end',n)
        self.assertIn('Window.nav:SetShown(showTabs)',n)

    def test_competitive_symbols_do_not_depend_on_unsupported_font_glyphs(self):
        ui=read("UI/CompetitiveUI.lua")
        self.assertNotIn("⌕",ui)
        self.assertNotIn("→",ui)
        self.assertIn('Media\\\\Artwork\\\\Header\\\\Search.png',ui)
        self.assertTrue((ADDON/"Media/Artwork/Header/Search.png").is_file())
        recap=read("UI/HistoryRecapUI.lua")
        self.assertIn('F("%s to %s",ns.PersonalRecords.Format("rating",m.before),ns.PersonalRecords.Format("rating",m.after))',recap)
        self.assertNotIn("→",recap)
        self.assertIn('local confirmed=m.confirmed and not m.placement and type(m.before)=="number" and type(m.after)=="number" and type(m.delta)=="number"',recap)
        self.assertIn('rating.sub:SetText(confirmed and',recap)
        self.assertIn('m.placement and "Placement"',recap)
        self.assertIn('not item.placement and item.delta',ui)
        self.assertIn('not item.placement and item.category=="Ranked"',ui)
        self.assertIn('local boardSearch=Search(board,',ui)
        self.assertIn('local historySearch=Search(history,',ui)

    def test_local_view_remains_isolated_from_preview(self):
        ui=read("UI/CompetitiveUI.lua")
        p=read("UI/CompetitivePreview.lua")
        storage=read("Core/CompetitiveStorage.lua")
        history=read("Core/PersonalHistory.lua")
        self.assertIn('LOCAL_RECORDING_ENABLED=true',storage)
        self.assertIn('function P.OpenLocal(',history)
        self.assertIn('function D.ReadLocalHistory()',storage)
        self.assertIn('function P.Local()',p)
        self.assertIn('storage.ReadLocalHistory()',p)
        self.assertIn('preview.scope~=wanted',ui)
        self.assertNotIn('competitivePreview',read("Core/Settings.lua"))
        self.assertNotIn('competitivePreview',read("UI/Options.lua"))
        self.assertIn('ns.CompetitivePreview.IsActive()',ui)
        fixture=(ROOT/"tools/community/fixtures/competitive_preview.lua").read_text(encoding="utf-8")
        self.assertIn('function P.TestEnabled() return false end',p)
        self.assertIn('function P.IsActive() return false end',p)
        self.assertNotIn('function P.Command(command)',p)
        self.assertIn('function P.Command(command)',fixture)
        self.assertIn('local TEST_ENABLED=true',fixture)
        self.assertIn('session,cached=nil,nil',fixture)
        self.assertIn('SOLO TEST - SIMULATED',ui)
        self.assertIn('Placement Matches',ui)
        self.assertIn('rules.PLACEMENT_CREDIT',ui)
        self.assertIn('Rematches may count less',ui)
        self.assertNotIn('Unique opponents: %d / %d',ui)
        self.assertNotIn('Voidreign',p)
        self.assertNotIn('function U.LowerRim(parent)',ui)
        self.assertIn('Style.MenuButton(button, section.key, section.label, menuOpts)',read("UI/Navigation.lua"))

    def test_duel_mode_isolated_and_explained(self):
        ui=read("UI/CompetitiveUI.lua")
        for label in ("Rating capped","MatchExplanation","Awaiting the other player's matching result"):
            self.assertIn(label,ui)
        self.assertIn('practiceDuels = false',read("Core/Settings.lua"))
        self.assertNotIn('practiceDuels',read("UI/Options.lua"))
        self.assertIn('practice_cannot_rank',read("Core/PersonalHistory.lua"))
        self.assertIn('r.duelMode=="practice"',read("Core/ResultConfirmation.lua"))
        self.assertIn('IsResultPending(row.matchID)',read("UI/CompetitivePreview.lua"))

    def test_approved_placement_plate_and_shared_animation(self):
        ui=read("UI/CompetitiveUI.lua")
        self.assertIn("DuelPlacementPanel.png",read("UI/Style.lua"))
        self.assertIn("PanelFadeMask.png",read("UI/Style.lua"))
        for token in ("DuelPlacementEffects.png",
                      "Placement(d,p,d.current,true)", "Rematches may count less",
                      "M.Fade(s.fill,1,.28)","M.Stop(s.fill,1);s.fill:Hide()",
                      "hall:HookScript(\"OnHide\"","placement.total/5",
                      "1-fraction,1","p.rank.provisional"):
            self.assertIn(token,ui)
        self.assertNotIn("local placementBars={}",ui)
        for name,dimensions in (("DuelPlacementPanel.png",(2048,512)),("DuelPlacementEffects.png",(128,64))):
            import struct
            data=(ADDON/"Media/Skin"/name).read_bytes()
            self.assertEqual(data[:8],b"\x89PNG\r\n\x1a\n")
            self.assertEqual(struct.unpack(">II",data[16:24]),dimensions)
        self.assertNotIn('SetScript("OnUpdate"',ui)

    def test_gated_production_paths_and_peer_evidence_scope(self):
        store=read("Core/CompetitiveStorage.lua")
        life=read("Core/CompetitiveLifecycle.lua")
        results=read("Core/ResultConfirmation.lua")
        transport=read("Core/Communication.lua")
        provider=read("UI/CompetitivePreview.lua")
        for token in ("LOCAL_RECORDING_ENABLED=true","RANKED_ENABLED=true","PEER_EPOCH=1798416000",
                      "function D.OpenPeerNode()","function D.CommitPeerNode(node)","stale_or_incomplete_evidence",
                      "OpenCompactPeer","function D.ReadLocalCapacity()"):
            self.assertIn(token,store)
        for token in ("function P.Initialize()","Store.LocalRecordingEnabled()",
                      "Store.RecordLocalObservation(id,r,body and candidate or nil)",
                      "NewCatchupPeer","NormalizeSender","competitiveConsent"):
            self.assertIn(token,life)
        self.assertIn('scope=="PEER" and "2" or VERSION',results)
        self.assertIn('fields[#fields+1]=tostring(r.observedAt)',results)
        self.assertIn("function P.ReviewLatePeerStatement(record,body,sender)",results)
        for token in ("peer.settledRecord","at>=peer.resultUntil","me.guid~=peer.settledLocal",
                      "node.Observe(alternative,alternative.time1,alternative.time2)",
                      'why=="merged" and CommitNode()'):
            self.assertIn(token,life)
        self.assertIn('ns.CompetitiveLifecycle.CanCommunicate()',transport)
        self.assertIn('storage.ReadPeerView(asOf)',provider)
        self.assertIn('own==row.statement',provider)

    def test_live_widgets_and_isolated_data(self):
        ui=read("UI/CompetitiveUI.lua");p=read("UI/CompetitivePreview.lua")
        for key in ("overview","standings","profile","history"):
            self.assertIn('Page("'+key+'"',ui)
        for token in ("SOLO TEST - SIMULATED","W.ScrollBar","W.ChoiceControl","W.OpenChoices","W.PressFeedback",
                      "OnEscapePressed","OnEnterPressed","RegisterUIRoot","ProfileSummary","view.Progression","view.Leaderboard"):
            self.assertIn(token,ui)
        fixture=(ROOT/"tools/community/fixtures/competitive_preview.lua").read_text(encoding="utf-8")
        for token in ("NewSimulated","OpenSeasonSimulated","OpenCompetitiveView","preview is read-only"):
            self.assertIn(token,fixture)
            self.assertNotIn(token,p)
        for source in (ui,p):
            for token in ("SendAddonMessage(","AcceptDuel(","StartDuel(","_G.DuelsReimaginedCompetitiveDB","SetScript(\"OnUpdate\""):
                self.assertNotIn(token,source)
        toc=read("DuelsReimagined.toc")
        self.assertLess(toc.index("UI\\CompetitivePreview.lua"),toc.index("UI\\CompetitiveUI.lua"))
        self.assertLess(toc.index("UI\\CompetitiveUI.lua"),toc.index("UI\\Navigation.lua"))
    def test_floating_profile_reuses_native_controls(self):
        ui=read("UI/CompetitiveUI.lua")
        widgets=read("UI/Widgets.lua")
        for token in ('CreateFrame("Frame","DuelsReimaginedPlayerCard",UIParent)',
                      'card:SetMovable(true)', 'card:SetClampedToScreen(true)',
                      'card:StartMoving()', 'card:StopMovingOrSizing()',
                      'ns.Header.CreateCloseButton(card,true)', 'U.OpenPlayerCard=OpenProfile',
                      'RemoveSpecial("DuelsReimaginedWindow")',
                      'ns.Window.frame:HookScript("OnHide",function()if card and (tournamentCard or privateTournament or ns.CompetitivePreview.IsActive()) then card:Hide() end end)',
                      'profileSeason=v;profile.Render()end,card)'):
            self.assertIn(token,ui)
        self.assertNotIn('ns.Navigation.SelectKey("leaderboard","profile")',ui)
        self.assertIn('popup:SetParent(host)',widgets)
        self.assertIn('ChoiceCatcher(host):Show()',widgets)
        self.assertIn('local parent=owner or ns.Window.frame',widgets)
    def test_profile_shell_is_deferred_and_close_is_safe(self):
        ui=read("UI/CompetitiveUI.lua")
        self.assertIn('ns.DiagnosticAudit.RegisterDeferredUIRoot("Competitive / Duelist Profile")',ui)
        self.assertIn('local function EnsureProfileShell()',ui)
        self.assertLess(ui.index('local function EnsureProfileShell()'),ui.index('CreateFrame("Frame","DuelsReimaginedPlayerCard",UIParent)'))
        self.assertIn('function U.ClosePlayerCard()if card then card:Hide() end end',ui)
        self.assertIn('function U.IsPlayerCardOpen()return card~=nil and card:IsShown() or false end',ui)
        self.assertIn('card:HookScript("OnShow",function()profile:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")end)',ui)
        self.assertIn('card:HookScript("OnHide",function()profile:UnregisterEvent("PLAYER_SPECIALIZATION_CHANGED")end)',ui)
        self.assertIn('if profileChoice then profileChoice.SetValues(values,profileSeason) end',ui)
        self.assertIn('if profile and not privateCard and not tournamentCard then Set(profile.dataCaption,Caption(),nil,"source") end',ui)
        self.assertIn('if not CanOpenLocalProfile(id) then return false end\n    EnsureProfileShell()',ui)

    def test_public_profile_routes_are_identity_bound(self):
        ui=read("UI/CompetitiveUI.lua")
        profile=read("Core/PublicProfile.lua")
        self.assertIn('function D.HasReceipt(id)',profile)
        self.assertIn('received.peer.guid~=id',profile)
        self.assertIn('if HasPrivateReceipt(id) and U.OpenPrivateProfile(id) then return true end',ui)
        self.assertIn('scope=="TOURNAMENT" and ((HasPrivateReceipt(member.guid)',ui)
        self.assertIn('shared.scope=="PUBLIC_PROFILE"',profile)
        self.assertNotIn('function P.Command(',profile)
        self.assertNotIn('function P.Start(',profile)
        self.assertIn('local TAG="V2"',profile)
        self.assertIn('if tag=="V1" then return false end',read("Core/Communication.lua"))
        self.assertIn('(expectedId==nil or shared.peer.guid==expectedId)',profile)
        self.assertIn('function D.CanRequest(id,known)',profile)
        self.assertIn('peer.guid==id',profile)
        self.assertIn('return AddressPair(id,known)~=nil',profile)
        self.assertIn('session.peer.key==key',profile.replace('key==session.peer.key','session.peer.key==key'))
        self.assertIn('from==session.peer.guid and to==session.me.guid',profile)
        self.assertIn('pcall(api.send,response,sender)',profile)
        self.assertNotIn('"PLAYER_TARGET_CHANGED"',profile)
        self.assertIn('if not Active(now) or session.peer.guid~=id then',profile)
        self.assertIn('if pending then return true,"Profile request pending." end',profile)
        self.assertIn('if CanRequestPrivate(id) and U.RequestPrivateProfile(id) then return true end',ui)
        self.assertIn('owner.RequestFor(id,U.RetainedProfileIdentity(id))',ui)
        self.assertNotIn('RequestFor(',ui.split('function profile.Render()',1)[1].split('card:HookScript("OnHide"',1)[0])
        self.assertIn('not ns.CompetitivePreview.IsActive()',ui)
        self.assertNotIn('PublicProfile.Request(',ui)

    def test_inspect_rating_is_optional_display_only(self):
        profile=read("Core/PublicProfile.lua")
        ui=read("UI/CompetitiveUI.lua")
        self.assertIn('data.view.ProfileSummary(data.me,data.current)',profile)
        self.assertIn('if not data.peerEvidence',profile)
        self.assertIn('nonce:sub(1,9)=="s1-e2-r1-"',profile)
        self.assertIn('local budget=237-#suffix',profile)
        self.assertIn('if #extended<=budget then response=extended end',profile)
        self.assertIn('response=response..suffix',profile)
        self.assertIn('if #response<=237 then pcall(api.send,response,sender) end',profile)
        self.assertIn('shared.duelLevel',ui)
        self.assertIn('p.duelLevel',read("UI/InspectCompanion.lua"))
        self.assertIn('rating=DecodeRating(fields[15])',profile)
        self.assertIn('p.rank,p.rating,p.peakRating,p.displaySeason=ns.PublicProfile.DisplayRank(shared)',ui)
        self.assertIn('profileView.profileGraph:SetShown(not shared)',ui)
        self.assertIn('rules.Rank(r.rating',profile)
        self.assertIn('ns.PublicProfile.DisplayRank(p)',read("UI/InspectCompanion.lua"))

    def test_public_profile_sharing_has_no_preference(self):
        settings=read("Core/Settings.lua")
        options=read("UI/Options.lua")
        profile=read("Core/PublicProfile.lua")
        self.assertIn('db.shareDuelistProfile = nil',settings)
        self.assertNotIn('shareDuelistProfile = false',settings)
        self.assertNotIn('shareProfileRow',options)
        self.assertNotIn('shareDuelistProfile',options)
        self.assertNotIn('shareDuelistProfile',profile)
        self.assertNotIn('api.canShare',profile)
        self.assertLess(profile.index('if not me or to~=me.guid or from==me.guid or key==me.key then return end'),profile.index('local data=api.read()'))
        self.assertLess(profile.index('if now-lastReply<GAP then return end'),profile.index('local data=api.read()'))

    def test_profile_cache_is_bounded_and_display_only(self):
        profile=read("Core/PublicProfile.lua")
        ui=read("UI/CompetitiveUI.lua")
        self.assertIn("CACHE_TTL=600,8,60,3,300",profile)
        self.assertIn("cached={profile=archived,viewer=Copy(session.me)",profile)
        self.assertIn("D.EndTargetSession();cached=nil",profile)
        self.assertIn("now>=cached.untilTime",profile)
        self.assertIn("Last received profile",ui)
        self.assertIn("card.heldProfile=shared",ui)
        self.assertNotIn("if shared then card:Hide()",ui)
        self.assertIn('ns.CompetitiveUI.OpenContextProfile(side.id)',read("UI/DuelHUD.lua"))
        self.assertIn('shared and not privateCached and "LOCAL" or d.scope',ui)
        self.assertNotIn("SavedVariables",profile.split("local function Build(api)",1)[0].replace("-- Private, target-bound profile transport rehearsal. No progression or storage writes.",""))
        self.assertNotIn("DuelsReimaginedDB",profile)

    def test_sidebar_compact_geometry(self):
        for h in (400,510,636,850):
            for count in (5,6,7):
                compact=h<590
                top=16 if compact else 24
                gap=8 if compact else 10
                height=max(1,min(68,(h-top-21-12-(count-1)*gap)/count))
                end_of_duel_buttons=top+(count-1)*height+(count-2)*gap
                divider_top=end_of_duel_buttons+3
                war_top=end_of_duel_buttons+gap+21
                self.assertLessEqual(divider_top+14,war_top)
                self.assertLessEqual(war_top+height,h-12+1e-8)
                if h>=636:
                    self.assertEqual(height,68) # two future slots at full intended size

if __name__=="__main__":unittest.main()
