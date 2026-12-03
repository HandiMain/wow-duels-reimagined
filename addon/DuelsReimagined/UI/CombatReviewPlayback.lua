local _,ns=...
-- Presentation of the validated personal recording and an optional, explicitly
-- shared private-test pair. Neither playback nor the timeline writes records.
local P={};ns.CombatReviewPlayback=P
local S,C=ns.Style,ns.Style.color
local SPEEDS={.5,1,2,4}
local LABELS={success="Successful cast",start="Cast started",stop="Cast stopped",
    interrupted="Cast interrupted",channel_start="Channel started",channel_stop="Channel stopped",
    empower_start="Empower started",empower_stop="Empower stopped"}
local UNKNOWN="Interface\\Icons\\INV_Misc_QuestionMark"
local function At(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Time(ms)return string.format("%.1fs",ms/1000)end
local function Read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...);if not ok then return nil end
    if type(issecretvalue)=="function" then local good,secret=pcall(issecretvalue,v);if not good or secret then return nil end end
    if type(canaccessvalue)=="function" then local good,allowed=pcall(canaccessvalue,v);if not good or not allowed then return nil end end
    return v
end
local function Spell(row)
    local name,icon=row.name,row.icon
    if not name or not icon then
        local info=Read(C_Spell and C_Spell.GetSpellInfo,row.id)
        if type(info)=="table" then
            local n=Read(function()return info.name end)
            local i=Read(function()return info.iconID end)
            if type(n)=="string" then name=n:gsub("[%c|]"," "):sub(1,80) end
            if type(i)=="number" and i>0 then icon=i end
        elseif type(GetSpellInfo)=="function" then
            local n=Read(GetSpellInfo,row.id)
            if type(n)=="string" then name=n:gsub("[%c|]"," "):sub(1,80) end
            local i=Read(GetSpellTexture,row.id);if type(i)=="number" and i>0 then icon=i end
        end
    end
    return name or "Spell "..row.id,type(icon)=="number" and icon>0 and icon or UNKNOWN
end
-- Use the local countdown clock. Peer observations outside that window
-- are omitted, never moved to an endpoint or fabricated.
function P.Project(record,pair)
    local out,peer,clipped={},{},0
    if not record then return out,peer,clipped end
    for i,r in ipairs(record.rows)do out[#out+1]={row=r,ms=r.ms,side=1,order=i} end
    if pair then
        local offset=(pair.localCountdown-pair.peerCountdown)*1000
        for i,r in ipairs(pair.rows)do
            local ms=r.ms+offset
            if ms>=0 and ms<=record.elapsed then
                local e={row=r,ms=ms,side=2,order=i};out[#out+1]=e;peer[#peer+1]=e
            else clipped=clipped+1 end
        end
    end
    table.sort(out,function(a,b)
        if a.ms~=b.ms then return a.ms<b.ms end
        if a.side~=b.side then return a.side<b.side end
        return a.order<b.order
    end)
    return out,peer,clipped
end
function P.New(parent)
    local D={};local f=CreateFrame("Frame",nil,parent);D.frame=f
    S.Skin(f,C.body,{corner=10,edge=C.goldDim,light=C.goldDim,dark=C.window,shine=.12,shade=.16,rim=.9})
    local record,revision,timer,started,last,index,position,speed,playing=nil,nil,nil,nil,nil,0,0,2,false
    local events,peerEvents,clipped={}, {},0
    local pair,expires,expiry,unsubscribe,refreshing,nextCheck
    local began,lastLocal,lastPeer=false,nil,nil
    local timeline,follow,view,head,peerLine,peerLabel,peerStatus
    local peerMarkers={}
    local Toggle,Reset,ChangeSpeed,Tick,RefreshPeer,Paint,RenderPeer
    local function Button(text,fn)
        local b=S.Action(f,text,"footer",{fill=C.nav,edge=C.goldDim,light=C.goldDim,dark=C.window,hover=C.gold,text=C.text,fontSize=13,tooltip=false})
        b:SetScript("OnClick",fn);return b
    end
    local title=S.Text(f,"Spell playback",15,C.pale)
    local time=S.Text(f,"",12,C.muted);time:SetJustifyH("RIGHT")
    local name=S.Text(f,"",13,C.text)
    local meta=S.Text(f,"",11,C.muted)
    local play=Button("Play",function()Toggle()end)
    local restart=Button("Restart",function()Reset()end)
    local rate=Button("1x",function()ChangeSpeed()end)
    local track=f:CreateTexture(nil,"BACKGROUND");track:SetColorTexture(.18,.13,.07,.8)
    local fill=f:CreateTexture(nil,"ARTWORK");fill:SetColorTexture(.83,.59,.22,.85)
    local icons={}
    for i=1,3 do
        local t=f:CreateTexture(nil,"ARTWORK");ns.Chrome.Sharp(t);t:Hide();icons[i]=t
    end
    local width=620
    local function Stop()
        playing=false
        if timer then timer:Cancel();timer=nil end
        started,last=nil,nil
        play.label:SetText("Play")
    end
    local function ClearExpiry()
        if expiry then expiry:Cancel();expiry=nil end
    end
    local function SameRow(a,b)
        return a and b and (a==b or (a.ms==b.ms and a.id==b.id and a.event==b.event and a.ref==b.ref))
    end
    local function DrawTimeline(highlight)
        if not timeline or not view then return end
        local start,span,tw=view.start,view.span,view.tw
        local visible=began and record and f:IsVisible() and position>=start and position<=start+span
        head:SetShown(visible==true)
        if visible then At(head,timeline,100+(position-start)/span*tw,52,2,260) end
        if not highlight then return end
        for _,b in ipairs(view.markers)do
            local hit=false
            if began and lastLocal and b.items then
                for _,it in ipairs(b.items)do
                    if SameRow(it.row,lastLocal.row) then hit=true;break end
                    for _,row in ipairs(it.group.rows)do if SameRow(row,lastLocal.row) then hit=true;break end end
                    if hit then break end
                end
            end
            if b.playbackRim then b.playbackRim:SetShown(hit) end
        end
        for _,b in ipairs(peerMarkers)do
            local hit=false
            if began and lastPeer and b.items then
                for _,e in ipairs(b.items)do if e==lastPeer then hit=true;b.icon:SetTexture(e.icon);break end end
            end
            b.edge:SetShown(hit)
        end
    end
    function D.AttachTimeline(panel,onFollow)
        timeline,follow=panel,onFollow
        head=timeline:CreateTexture(nil,"OVERLAY",nil,3);head:SetColorTexture(1,.80,.36,.78);head:Hide()
        peerLine=timeline:CreateTexture(nil,"ARTWORK");peerLine:SetColorTexture(.55,.65,.90,.48)
        peerLabel=S.Text(timeline,"Opponent",11,C.muted)
        peerStatus=S.Text(timeline,"Opponent data unavailable",11,C.muted)
    end
    local function PeerMarker(i)
        if peerMarkers[i] then return peerMarkers[i] end
        local b=CreateFrame("Frame",nil,timeline)
        S.Skin(b,C.nav,{corner=5,edge=C.goldDim,shine=.12,shade=.10})
        b.icon=b:CreateTexture(nil,"ARTWORK");ns.Chrome.Sharp(b.icon)
        At(b.icon,b,2,2,24,24)
        b.count=S.Text(b,"",10,C.pale);b.count:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",0,0)
        b.edge=b:CreateTexture(nil,"OVERLAY",nil,3);b.edge:SetColorTexture(.60,.78,1,1)
        b.edge:SetPoint("TOPLEFT",b,"TOPLEFT");b.edge:SetPoint("TOPRIGHT",b,"TOPRIGHT");b.edge:SetHeight(3);b.edge:Hide()
        if ns.Tooltips then
            b:EnableMouse(true)
            ns.Tooltips.Bind(b,function(owner)
                local e=owner.items and owner.items[1];if not e then return nil end
                return {title=e.name,detail="Opponent - peer reported | "..Time(e.ms).." | "..(LABELS[e.row.event] or "Observed event").." | Approximate countdown alignment"..(#owner.items>1 and (" | "..#owner.items.." nearby events") or "")}
            end)
        end
        peerMarkers[i]=b;return b
    end
    RenderPeer=function()
        if not timeline or not view then return end
        local used=0
        At(peerLabel,timeline,10,282,88,30)
        peerLabel:SetText(pair and "Opponent*" or "Opponent")
        At(peerLine,timeline,100,297,view.tw,1)
        At(peerStatus,timeline,105,282,math.max(1,view.tw-12),28)
        local bins,n,_,_,positions
        if record and pair then
            bins,n,_,_,positions=ns.CombatReviewUI.Bins(peerEvents,record.elapsed,view.zoom,view.start,view.tw)
            for i=1,n do
                local b=PeerMarker(i);b.items=bins[i];b.icon:SetTexture(b.items[1].icon)
                b.count:SetText(#b.items>1 and "+"..(#b.items-1) or "")
                At(b,timeline,100+positions[i]-14,282,28,30);b:Show();used=i
            end
        end
        for i=used+1,#peerMarkers do
            local b=peerMarkers[i];b.items=nil;b:Hide()
            if ns.Tooltips then ns.Tooltips.Hide(b,true) end
        end
        peerStatus:SetText(not pair and "Opponent data unavailable - shared recording required" or
            #peerEvents==0 and "No shared events inside the local recording" or "No shared events in this view")
        peerStatus:SetShown(used==0)
        DrawTimeline(true)
    end
    function D.SetViewport(start,span,tw,markers,zoom)
        view={start=start,span=span,tw=tw,markers=markers,zoom=zoom}
        RenderPeer()
    end
    local function DrawEvents()
        for i,t in ipairs(icons) do
            local e=events[index-3+i]
            t:SetTexture(e and e.icon or UNKNOWN);t:SetShown(e~=nil)
        end
        local e=events[index]
        name:SetText(e and (e.side==2 and "Opponent: " or "")..e.name or "Waiting for recorded events")
        meta:SetText(e and (Time(e.ms).." | "..(LABELS[e.row.event] or "Observed event")..(e.side==2 and " | Peer reported" or "")) or
            "Personal observations only; no reconstructed combat.")
    end
    local function DrawTime()
        local elapsed=record and record.elapsed or 0
        local fraction=elapsed>0 and math.max(0,math.min(1,position/elapsed)) or 0
        fill:SetWidth(math.max(1,(width-24)*fraction));fill:SetShown(fraction>0)
        time:SetText(Time(position).." / "..Time(elapsed).."  |  "..index.."/"..#events)
        DrawTimeline(false)
    end
    local function Consume()
        while events[index+1] and events[index+1].ms<=position do
            index=index+1;local e=events[index]
            if e.side==1 then lastLocal=e else lastPeer=e end
        end
    end
    local function Rebuild()
        events,peerEvents,clipped=P.Project(record,pair)
        for _,e in ipairs(events)do e.name,e.icon=Spell(e.row) end
        index,lastLocal,lastPeer=0,nil,nil
        if began then Consume() end
        Paint();RenderPeer()
    end
    Paint=function()
        DrawEvents();DrawTime()
        local usable=record and record.elapsed>0 and #events>0 and C_Timer and type(C_Timer.NewTimer)=="function"
        play:SetEnabled(usable==true);restart:SetEnabled(usable==true);rate:SetEnabled(usable==true)
        if not usable then
            if playing then Stop() end
            name:SetText("No recorded events to play")
            meta:SetText("Complete an eligible duel with readable spell observations.")
        end
        if timeline and peerLabel then
            local note=pair and ("Spell playback - peer timing approximate"..(clipped>0 and (" ("..clipped.." outside window)") or "")) or "Spell playback"
            title:SetText(note)
        end
    end
    RefreshPeer=function()
        if refreshing then return end
        refreshing=true
        local nextPair,deadline
        if record and f:IsVisible() and ns.DualReview and ns.DualReview.GetPair then
            nextPair,deadline=ns.DualReview.GetPair(revision)
        end
        if type(deadline)~="number" or deadline<=GetTime() or not C_Timer or type(C_Timer.NewTimer)~="function" then nextPair=nil;deadline=nil end
        if (pair~=nil)~=(nextPair~=nil) or expires~=deadline then
            ClearExpiry();pair,expires=nextPair,deadline;Rebuild()
            if pair then
                expiry=C_Timer.NewTimer(math.max(.05,expires-GetTime()+.02),function()
                    expiry=nil;RefreshPeer()
                end)
            end
        end
        refreshing=false
    end
    local function Advance(now)
        if not record or not started then return end
        position=math.min(record.elapsed,math.max(position,last+(now-started)*1000*SPEEDS[speed]))
        local prior=index;Consume()
        if follow then follow(position) end
        if index~=prior then DrawEvents();DrawTimeline(true) end
        DrawTime()
        if position>=record.elapsed then Stop();play.label:SetText("Replay") end
    end
    Tick=function()
        timer=nil
        if not playing or not record or not f:IsVisible() then Stop();return end
        local now=GetTime()
        if now>=(nextCheck or 0) then
            nextCheck=now+1
            if pair and ns.DualReview.HasPair and not ns.DualReview.HasPair(revision) then RefreshPeer() end
        end
        Advance(now)
        if playing then timer=C_Timer.NewTimer(.10,Tick) end
    end
    Reset=function()
        Stop();position,index,began,lastLocal,lastPeer=0,0,false,nil,nil
        Paint();DrawTimeline(true)
    end
    Toggle=function()
        if playing then Advance(GetTime());Stop();return end
        RefreshPeer()
        if not record or record.elapsed<=0 or #events==0 or not f:IsVisible()
            or not C_Timer or type(C_Timer.NewTimer)~="function" then return end
        if position>=record.elapsed then Reset() end
        playing,began=true,true;started,last,nextCheck=GetTime(),position,0;play.label:SetText("Pause");Tick()
    end
    ChangeSpeed=function()
        if playing then Advance(GetTime()) end
        speed=speed%#SPEEDS+1
        rate.label:SetText(tostring(SPEEDS[speed]).."x")
        if playing then started,last=GetTime(),position end
    end
    function D.SetRecord(value,rev)
        if value and record and revision==rev then RefreshPeer();return end
        Stop();ClearExpiry();pair,expires=nil,nil
        record,revision=value,rev;position,index,began,lastLocal,lastPeer=0,0,false,nil,nil
        Rebuild();RefreshPeer()
    end
    function D.Layout(w)
        width=math.max(620,w)
        f:SetSize(width,96)
        At(title,f,12,5,width-280,22);S.ConstrainText(title,width-280,22,10)
        At(time,f,width-260,5,248,22)
        At(play,f,12,35,74,28);At(restart,f,92,35,80,28);At(rate,f,178,35,52,28)
        for i,t in ipairs(icons) do At(t,f,246+(i-1)*32,34,28,28) end
        At(name,f,350,29,width-362,22);S.ConstrainText(name,width-362,22,10)
        At(meta,f,350,51,width-362,18);S.ConstrainText(meta,width-362,18,9)
        At(track,f,12,78,width-24,4)
        At(fill,f,12,78,1,4);DrawTime()
        return 96
    end
    f:HookScript("OnShow",function()
        if not unsubscribe and ns.DualReview and ns.DualReview.SubscribePairChanged then
            unsubscribe=ns.DualReview.SubscribePairChanged(RefreshPeer)
        end
        RefreshPeer();DrawTimeline(true)
    end)
    f:HookScript("OnHide",function()
        Stop();ClearExpiry()
        if unsubscribe then unsubscribe();unsubscribe=nil end
        if pair then pair,expires=nil,nil;Rebuild() end
        if head then head:Hide() end
    end)
    Paint()
    return D
end
