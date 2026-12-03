local _,ns=...
-- Presentation of the validated personal recording, never a new recorder.
-- One cancellable timer runs only during intentional visible playback.
local P={};ns.CombatReviewPlayback=P
local S,C=ns.Style,ns.Style.color
local SPEEDS={.5,1,2,4}
local LABELS={success="Successful cast",start="Cast started",stop="Cast stopped",
    interrupted="Cast interrupted",channel_start="Channel started",channel_stop="Channel stopped",
    empower_start="Empower started",empower_stop="Empower stopped"}
local function At(f,p,x,y,w,h)
    f:ClearAllPoints();f:SetPoint("TOPLEFT",p,"TOPLEFT",x,-y);f:SetSize(math.max(1,w),math.max(1,h))
end
local function Time(ms)return string.format("%.1fs",ms/1000)end
function P.New(parent)
    local D={};local f=CreateFrame("Frame",nil,parent);D.frame=f
    S.Skin(f,C.body,{corner=10,edge=C.goldDim,light=C.goldDim,dark=C.window,shine=.12,shade=.16,rim=.9})
    local record,revision,timer,started,last,index,position,speed,playing=nil,nil,nil,nil,nil,0,0,2,false
    local Toggle,Reset,ChangeSpeed,Tick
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
    local function DrawEvents()
        for i,t in ipairs(icons) do
            local row=record and record.rows[index-3+i]
            if index-3+i<1 then row=nil end
            t:SetTexture(row and row.icon and row.icon>0 and row.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            t:SetShown(row~=nil)
        end
        local row=record and record.rows[index]
        name:SetText(row and row.name or "Waiting for recorded events")
        meta:SetText(row and (Time(row.ms).."  |  "..(LABELS[row.event] or "Observed event")) or "Personal observations only; no reconstructed combat.")
    end
    local function DrawTime()
        local elapsed=record and record.elapsed or 0
        local fraction=elapsed>0 and math.max(0,math.min(1,position/elapsed)) or 0
        fill:SetWidth(math.max(1,(width-24)*fraction));fill:SetShown(fraction>0)
        time:SetText(Time(position).." / "..Time(elapsed).."  |  "..index.."/"..(record and #record.rows or 0))
    end
    local function Paint()
        DrawEvents();DrawTime()
        local usable=record and record.elapsed>0 and #record.rows>0 and C_Timer and type(C_Timer.NewTimer)=="function"
        play:SetEnabled(usable==true);restart:SetEnabled(usable==true);rate:SetEnabled(usable==true)
        if not usable then
            name:SetText("No recorded events to play")
            meta:SetText("Complete an eligible duel with readable spell observations.")
        end
    end
    local function Advance(now)
        if not record or not started then return end
        position=math.min(record.elapsed,math.max(position,last+(now-started)*1000*SPEEDS[speed]))
        local prior=index
        while record.rows[index+1] and record.rows[index+1].ms<=position do index=index+1 end
        if index~=prior then DrawEvents() end
        DrawTime()
        if position>=record.elapsed then Stop();play.label:SetText("Replay") end
    end
    Tick=function()
        timer=nil
        if not playing or not record or not f:IsVisible() then Stop();return end
        Advance(GetTime())
        if playing then timer=C_Timer.NewTimer(.10,Tick) end
    end
    Reset=function()
        Stop();position,index=0,0;Paint()
    end
    Toggle=function()
        if playing then Advance(GetTime());Stop();return end
        if not record or record.elapsed<=0 or #record.rows==0 or not f:IsVisible()
            or not C_Timer or type(C_Timer.NewTimer)~="function" then return end
        if position>=record.elapsed then Reset() end
        playing=true;started,last=GetTime(),position;play.label:SetText("Pause");Tick()
    end
    ChangeSpeed=function()
        if playing then Advance(GetTime()) end
        speed=speed%#SPEEDS+1
        rate.label:SetText(tostring(SPEEDS[speed]).."x")
        if playing then started,last=GetTime(),position end
    end
    function D.SetRecord(value,rev)
        if value and record and revision==rev then return end
        Stop();record,revision=value,rev;position,index=0,0;Paint()
    end
    function D.Layout(w)
        width=math.max(620,w)
        f:SetSize(width,96)
        At(title,f,12,5,190,22);At(time,f,width-260,5,248,22)
        At(play,f,12,35,74,28);At(restart,f,92,35,80,28);At(rate,f,178,35,52,28)
        for i,t in ipairs(icons) do At(t,f,246+(i-1)*32,34,28,28) end
        At(name,f,350,29,width-362,22);S.ConstrainText(name,width-362,22,10)
        At(meta,f,350,51,width-362,18);S.ConstrainText(meta,width-362,18,9)
        At(track,f,12,78,width-24,4)
        At(fill,f,12,78,1,4);DrawTime()
        return 96
    end
    f:HookScript("OnHide",Stop)
    Paint()
    return D
end
