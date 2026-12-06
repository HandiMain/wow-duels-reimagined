local _,ns=...
-- One optional, lazily built layout editor. A registered visual supplies its
-- own size and renderer; only Settings commits normalized layout coordinates.
local M={};ns.EditMode=M
local Settings,Style=ns.Settings,ns.Style
local C=Style.color
local specs,order={},{}
local guides,selectors={},{}
local selectorBar,coordinateText,overlapText,referenceNote
local alignX,alignY
local resultSample,notificationSample
local root,bar,box,tools,scaleText,slider,gridButton,snapButton,boxTitle
local gridLines={}
local scaleFill
local BAR_W,BAR_H=640,46
local TOOLS_W,TOOLS_H=444,42
local TRACK_W=126
-- The editor is a dark bronze overlay, not a Hall/red destination button.
-- Existing neutral masks and sculpted copper rim supply the house finish.
local function Panel(frame,corner)
    Style.Skin(frame,C.nav,{corner=corner,edge=C.shellEdge,light=C.goldDim,
        dark=C.window,shine=.25,shade=.36,rim=.72})
    Style.Plate(frame,"shellCopper",{corner=corner,layer="BORDER",sublevel=4})
end
local neutralAction={fill=C.hover,edge=C.shellEdge,light=C.goldDim,dark=C.window,
    hover=C.goldDim,text=C.buttonText}
local saveAction={fill=C.button,edge=C.goldDim,light=C.gold,dark=C.window,
    hover=C.gold,text=C.buttonText}
local session,drag,painting
local function Number(n)
    if type(issecretvalue)=="function" then
        local ok,secret=pcall(issecretvalue,n)
        if not ok or secret then return nil end
    end
    if type(n)=="number" and n==n and n~=math.huge and n~=-math.huge then return n end
end
local function Read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,v=pcall(fn,...)
    return ok and Number(v) or nil
end
local function Idle()
    if type(InCombatLockdown)~="function" then return false end
    local ok,combat=pcall(InCombatLockdown)
    if not ok or (issecretvalue and issecretvalue(combat)) or combat~=false then return false end
    local s=ns.DuelDetection.GetSnapshot()
    return s and s.state=="idle" and not s.active and not s.challenge
end
local function Screen()
    local w,h=Read(UIParent.GetWidth,UIParent),Read(UIParent.GetHeight,UIParent)
    if w and h and w>0 and h>0 then return w,h end
end
local function Cursor()
    local ratio=Read(UIParent.GetEffectiveScale,UIParent)
    if not ratio or ratio<=0 or type(GetCursorPosition)~="function" then return end
    local ok,x,y=pcall(GetCursorPosition)
    if ok then x,y=Number(x),Number(y);if x and y then return x/ratio,y/ratio end end
end
local function Clamp(x,y,s,w,h,bw,bh)
    return Settings.ClampVisualLayout(x,y,s,w,h,bw,bh)
end
local function GridStep(w,h)
    return math.max(48,math.ceil(math.max(w,h)/80/8)*8)
end
-- Snap centers and edges before the optional grid, in UIParent coordinates.
local function SnapAxis(center,half,total,grid)
    local best
    for _,target in ipairs({0,total/2,total}) do
        for _,edge in ipairs({-half,0,half}) do
            local delta=target-(center+edge)
            if math.abs(delta)<=8 and (not best or math.abs(delta)<math.abs(best)) then best=delta end
        end
    end
    if best then return center+best end
    if grid then return total/2+math.floor((center-total/2)/grid+.5)*grid end
    return center
end
function M.SnapPosition(x,y,s,w,h,bw,bh,grid,snap)
    if snap then
        local step=grid and GridStep(w,h) or nil
        x=SnapAxis(x*w,bw*s/2,w,step)/w
        y=SnapAxis(y*h,bh*s/2,h,step)/h
    end
    return Clamp(x,y,s,w,h,bw,bh)
end
function M.Register(spec)
    if type(spec)~="table" or type(spec.key)~="string" or specs[spec.key] then return false end
    if type(spec.size)~="function" or type(spec.draft)~="function" or type(spec.sample)~="function"
        or type(spec.preview)~="function" or type(spec.finish)~="function" then return false end
    specs[spec.key]=spec;order[#order+1]=spec.key
    return true
end
function M.IsActive() return session~=nil end
local function IsReference(spec)return spec.readonly or spec.attached and spec.attached()end
local function Get(spec)
    if spec.get then return spec.get()end
    return Settings.GetVisualLayout(spec.key)
end
local function Default(spec)
    if spec.default then return spec.default()end
    return Settings.DefaultVisualLayout(spec.key)
end
local function Entries()return session and session.entries or {}end
local function Selected()return session and session.selected end
local function Bound(entry,w,h)
    local spec=entry.spec
    if spec.bounds then return spec.bounds(entry,w,h)end
    local bw,bh=spec.size()
    return {x=entry.x*w,y=entry.y*h,w=bw*entry.scale,h=bh*entry.scale}
end
function M.FrameBounds(f)
    if not f or not f:IsShown() then return end
    local ratio=Read(f.GetEffectiveScale,f)
    local parentScale=Read(UIParent.GetEffectiveScale,UIParent)
    local ok,cx,cy=pcall(function()return f:GetCenter()end)
    local w,h=Read(f.GetWidth,f),Read(f.GetHeight,f)
    if not ok or not Number(cx) or not Number(cy) or not ratio or not parentScale or parentScale<=0 or not w or not h then return end
    ratio=ratio/parentScale
    return {x=cx*ratio,y=cy*ratio,w=w*ratio,h=h*ratio}
end
local function Simultaneous(a,b)
    if a==b then return false end
    if a=="countdown" and b=="duelResult" or a=="duelResult" and b=="countdown" then return false end
    if a=="widget" and b=="tournamentHUD" or a=="tournamentHUD" and b=="widget" then return false end
    if a=="notifications" and (b=="countdown" or b=="duelResult" or b=="widget") or b=="notifications" and (a=="countdown" or a=="duelResult" or a=="widget") then return false end
    if a=="boundaryCompass" and (b=="countdown" or b=="duelResult") or b=="boundaryCompass" and (a=="countdown" or a=="duelResult") then return false end
    return true
end
function M.Overlaps(a,b)
    return a and b and math.abs(a.x-b.x)<(a.w+b.w)/2-3 and math.abs(a.y-b.y)<(a.h+b.h)/2-3 or false
end
function M.CanOverlap(a,b)return Simultaneous(a,b)end
local function MarkDirty(e)e.dirty=true end
local function Limit(e,s)
    if e.spec.min then s=math.max(e.spec.min,math.min(e.spec.max,s))end
    return s
end
local function StopDrag()
    drag=nil
    if root then root:SetScript("OnUpdate",nil) end
end
local function DrawGrid(w,h)
    for _,line in ipairs(gridLines) do line:Hide() end
    if not session.grid then return end
    local count=0
    local function Line(vertical,offset,major)
        count=count+1
        local t=gridLines[count]
        if not t then t=root:CreateTexture(nil,"BACKGROUND");gridLines[count]=t end
        t:ClearAllPoints()
        t:SetColorTexture(.86,.67,.38,major and .34 or .055)
        if vertical then
            t:SetPoint("CENTER",root,"CENTER",offset,0)
            t:SetSize(1,h)
        else
            t:SetPoint("CENTER",root,"CENTER",0,offset)
            t:SetSize(w,1)
        end
        t:Show()
    end
    local step=GridStep(w,h)
    for i=-math.floor(w/step/2),math.floor(w/step/2) do Line(true,i*step,i==0) end
    for i=-math.floor(h/step/2),math.floor(h/step/2) do Line(false,i*step,i==0) end
end
local function HideGuides()
    if alignX then alignX:Hide();alignY:Hide()end
end
local function RefreshGeometry()
    if not session then return end
    local w,h=Screen();if not w then return end
    local chosen=Selected()
    bar:SetScale(math.min(1,math.max(.1,(w-24)/BAR_W)))
    selectorBar:SetScale(math.min(1,math.max(.1,(w-24)/selectorBar:GetWidth())))
    local bounds={}
    for _,e in ipairs(Entries())do bounds[e.spec.key]=Bound(e,w,h)end
    session.bounds=bounds
    local collisions,count={},0
    for i,a in ipairs(Entries())do
        for j=i+1,#session.entries do
            local b=session.entries[j]
            if Simultaneous(a.spec.key,b.spec.key) and M.Overlaps(bounds[a.spec.key],bounds[b.spec.key]) then
                -- The attached compass intentionally meets its widget edge.
                if not ((a.spec.key=="widget" and b.spec.key=="boundaryCompass" or b.spec.key=="widget" and a.spec.key=="boundaryCompass") and Settings.Get("boundaryCompass")==true) then
                    collisions[a.spec.key]=true;collisions[b.spec.key]=true;count=count+1
                end
            end
        end
    end
    overlapText:SetText(count>0 and (count.." possible overlap"..(count==1 and "" or "s").." during the same duel stage") or "No simultaneous overlaps detected")
    overlapText:SetTextColor(count>0 and 1 or .59,count>0 and .54 or .82,count>0 and .25 or .52)
    for _,e in ipairs(Entries())do
        local g=guides[e.spec.key]
        local b=bounds[e.spec.key]
        local selected=e==chosen
        if g then
            g:SetShown(b~=nil and (not selected or IsReference(e.spec)))
            if b then
                g:ClearAllPoints();g:SetPoint("CENTER",root,"BOTTOMLEFT",b.x,b.y);g:SetSize(math.max(1,b.w),math.max(1,b.h))
                for _,line in ipairs(g.edges)do
                    line:SetColorTexture(collisions[e.spec.key] and 1 or .80,collisions[e.spec.key] and .36 or .61,.29,.80)
                end
                g:EnableMouse(not IsReference(e.spec))
            end
        end
        local selector=selectors[e.spec.key]
        if selector then selector:SetAlpha(selected and 1 or .75)end
    end
    local b=chosen and bounds[chosen.spec.key]
    local reference=chosen and IsReference(chosen.spec)
    box:SetShown(b~=nil and not reference)
    tools:SetShown(b~=nil and not reference)
    referenceNote:SetShown(reference==true)
    if reference then referenceNote:SetText(chosen.spec.note or "This element follows its existing anchor.")end
    if not b then coordinateText:SetText("Position unavailable");return end
    coordinateText:SetText(reference and string.format("X: %.0f   Y: %.0f   •   Reference only",b.x-w/2,b.y-h/2) or
        string.format("X: %.0f   Y: %.0f   •   Arrow keys: 1 / Shift: 10",b.x-w/2,b.y-h/2))
    if reference then return end
    box:ClearAllPoints();box:SetPoint("CENTER",root,"BOTTOMLEFT",b.x,b.y);box:SetSize(b.w,b.h)
    tools:SetScale(math.min(1,math.max(.1,(w-24)/TOOLS_W)))
    tools:ClearAllPoints()
    if b.y-b.h/2>TOOLS_H+18 then tools:SetPoint("TOP",box,"BOTTOM",0,-10)
    else tools:SetPoint("BOTTOM",box,"TOP",0,10) end
    boxTitle:SetText(chosen.spec.label)
    local s=chosen.scale
    scaleText:SetText(string.format("Scale: %d%%",math.floor(s*100+.5)))
    scaleFill:SetWidth(math.max(1,TRACK_W*math.max(0,math.min(1,(s-.5)/1.5))))
    painting=true;slider:SetMinMaxValues(chosen.spec.min or .5,chosen.spec.max or 2);slider:SetValue(s);painting=false
end
function M.RefreshReferences()
    if session and not painting then RefreshGeometry()end
end
local function Apply(e,w,h)
    if IsReference(e.spec) then return end
    local bw,bh=e.spec.size()
    local x,y,s=Clamp(e.x,e.y,Limit(e,e.scale),w,h,bw,bh)
    if not x then return end
    e.x,e.y,e.scale=x,y,s
    e.spec.draft(x,y,s)
end
local function Paint(all)
    if not session then return end
    local w,h=Screen();if not w then return end
    if all then for _,e in ipairs(Entries())do Apply(e,w,h)end
    elseif Selected()then Apply(Selected(),w,h)end
    RefreshGeometry()
end
function M.RestoreSample()
    if session and Idle() then
        for _,e in ipairs(Entries())do e.spec.sample()end
        RefreshGeometry()
    end
end
function M.Select(key)
    if not session or not session.byKey[key] or not Idle() then return false end
    StopDrag();HideGuides();session.selected=session.byKey[key];Paint();return true
end
function M.Nudge(dx,dy)
    local e=Selected()
    local w,h=Screen()
    if not e or not w or not Idle() or IsReference(e.spec) then return false end
    e.x=e.x+dx/w;e.y=e.y+dy/h;MarkDirty(e);Paint();return true
end
local function SnapOthers(x,y,e,w,h,bw,bh)
    local gx,gy,bestX,bestY
    local function Nearest(center,half,target,best)
        local d
        for _,edge in ipairs({-half,0,half})do
            local delta=target-(center+edge)
            if math.abs(delta)<=8 and (not best or math.abs(delta)<math.abs(best)) then d=delta;best=delta end
        end
        return d,best
    end
    for key,b in pairs(session.bounds or {})do
        if key~=e.spec.key then
            for _,target in ipairs({b.x-b.w/2,b.x,b.x+b.w/2})do
                local delta;delta,bestX=Nearest(x*w,bw*e.scale/2,target,bestX);if delta then gx=target end
            end
            for _,target in ipairs({b.y-b.h/2,b.y,b.y+b.h/2})do
                local delta;delta,bestY=Nearest(y*h,bh*e.scale/2,target,bestY);if delta then gy=target end
            end
        end
    end
    local sx,sy,ss=M.SnapPosition(x,y,e.scale,w,h,bw,bh,session.grid,session.snap)
    if bestX then sx=x+bestX/w end;if bestY then sy=y+bestY/h end
    HideGuides()
    if gx then alignX:ClearAllPoints();alignX:SetPoint("CENTER",root,"BOTTOMLEFT",gx,h/2);alignX:SetSize(1,h);alignX:Show()end
    if gy then alignY:ClearAllPoints();alignY:SetPoint("CENTER",root,"BOTTOMLEFT",w/2,gy);alignY:SetSize(w,1);alignY:Show()end
    return Clamp(sx,sy,ss,w,h,bw,bh)
end
local function Finish(save,reopen)
    if not session then return end
    local old=session
    StopDrag()
    session=nil
    if save then
        for _,e in ipairs(old.entries)do
            if e.dirty and not IsReference(e.spec)then
                if e.spec.save then e.spec.save(e.x,e.y,e.scale)
                else Settings.SetVisualLayout(e.spec.key,e.x,e.y,e.scale)end
            end
        end
    end
    for _,e in ipairs(old.entries)do e.spec.finish()end
    HideGuides()
    for _,g in pairs(guides)do g:Hide()end
    root:UnregisterAllEvents()
    root:Hide()
    if reopen and old.wasOpen and Idle() and ns.Window and not ns.Window.frame:IsShown() then
        ns.Window.Toggle()
    end
end
function M.Cancel(reopen) Finish(false,reopen~=false) end
function M.Save()
    if session and Idle() then Finish(true,true)
    elseif session then M.Cancel(false) end
end
local function DragTick()
    if not session or not drag then StopDrag();return end
    if not Idle() then M.Cancel(false);return end
    if type(IsMouseButtonDown)=="function" and not IsMouseButtonDown("LeftButton") then StopDrag();HideGuides();return end
    local x,y=Cursor();local w,h=Screen()
    if not x or not w then StopDrag();return end
    local e=Selected();if not e or IsReference(e.spec)then StopDrag();return end
    local bw,bh=e.spec.size()
    local dx,dy=x-drag.cx,y-drag.cy
    if drag.resize then
        local change=2*(dx*bw-dy*bh)/(bw*bw+bh*bh)
        e.scale=Limit(e,math.floor((drag.scale+change)*100+.5)/100)
    elseif session.snap then
        e.x,e.y,e.scale=SnapOthers(drag.x+dx/w,drag.y+dy/h,e,w,h,bw,bh)
    else
        e.x,e.y,e.scale=Clamp(drag.x+dx/w,drag.y+dy/h,e.scale,w,h,bw,bh)
    end
    MarkDirty(e);Paint()
end
local function BeginDrag(resize,button)
    if button~="LeftButton" or not session or not Idle() then return end
    local x,y=Cursor();if not x then return end
    local e=Selected();if not e or IsReference(e.spec)then return end
    StopDrag();M.RestoreSample()
    drag={cx=x,cy=y,x=e.x,y=e.y,scale=e.scale,resize=resize}
    root:SetScript("OnUpdate",DragTick)
end
local function Button(parent,label,width,fn,primary)
    local b=Style.Action(parent,label,"footer",primary and saveAction or neutralAction)
    b:SetSize(width,28);b:SetScript("OnClick",fn)
    return b
end
local function Check(parent,text,x,handler)
    local b=CreateFrame("CheckButton",nil,parent,"UICheckButtonTemplate")
    b:SetSize(22,22);b:SetPoint("LEFT",parent,"LEFT",x,0)
    local label=Style.Text(parent,text,13,C.pale)
    label:SetPoint("LEFT",b,"RIGHT",2,0)
    b:SetScript("OnClick",function(self)
        if session then
            local checked=self:GetChecked() and true or false
            handler(checked)
            if ns.InterfaceAudio then ns.InterfaceAudio.Play(checked and "on" or "off") end
        end
    end)
    return b
end
local function Build()
    if root then return end
    root=CreateFrame("Frame","DuelsReimaginedEditMode",UIParent)
    root:SetAllPoints(UIParent);root:SetFrameStrata("FULLSCREEN_DIALOG");root:SetFrameLevel(50)
    root:EnableMouse(false);root:Hide()
    if type(UISpecialFrames)=="table" then table.insert(UISpecialFrames,"DuelsReimaginedEditMode") end
    if ns.DiagnosticAudit then ns.DiagnosticAudit.RegisterUIRoot("Duels Edit Mode",root) end
    box=CreateFrame("Frame",nil,root)
    box:SetFrameLevel(root:GetFrameLevel()+2)
    local tint=Style.Fill(box,{.68,.42,.13,.055});tint:SetAlpha(.055)
    Style.Border(box,{.84,.64,.30,.82},1)
    -- A fine selection rim with four short metallic corner highlights.
    for _,corner in ipairs({"TOPLEFT","TOPRIGHT","BOTTOMLEFT","BOTTOMRIGHT"}) do
        for _,horizontal in ipairs({true,false}) do
            local accent=box:CreateTexture(nil,"OVERLAY")
            accent:SetColorTexture(1,.79,.40,.95)
            accent:SetPoint(corner,box,corner)
            accent:SetSize(horizontal and 15 or 2,horizontal and 2 or 15)
        end
    end
    box:EnableMouse(true);box:SetScript("OnMouseDown",function(_,button)BeginDrag(false,button)end)
    box:SetScript("OnMouseUp",function()StopDrag();HideGuides()end)
    local titlePlate=CreateFrame("Frame",nil,box)
    titlePlate:SetSize(242,28);titlePlate:SetPoint("CENTER",box,"TOP",0,0)
    titlePlate:EnableMouse(false);Panel(titlePlate,10)
    boxTitle=Style.Text(titlePlate,"DUEL COUNTDOWN",15,C.pale,false,"display")
    boxTitle:SetAllPoints(titlePlate);boxTitle:SetJustifyH("CENTER")
    local grip=CreateFrame("Button",nil,box)
    grip:SetSize(34,34);grip:SetPoint("BOTTOMRIGHT",box,"BOTTOMRIGHT",3,-3)
    grip:SetFrameLevel(box:GetFrameLevel()+4)
    local icon=grip:CreateTexture(nil,"ARTWORK")
    icon:SetAllPoints(grip);icon:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelResizeCopper.png")
    local glow=grip:CreateTexture(nil,"OVERLAY")
    glow:SetAllPoints(grip);glow:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Skin\\DuelResizeHover.png")
    glow:SetAlpha(0);glow:SetBlendMode("ADD")
    grip:SetScript("OnEnter",function()glow:SetAlpha(.8)end)
    grip:SetScript("OnLeave",function()glow:SetAlpha(0)end)
    grip:SetScript("OnMouseDown",function(_,button)BeginDrag(true,button)end)
    grip:SetScript("OnMouseUp",function()StopDrag();HideGuides()end)
    if ns.Tooltips then ns.Tooltips.Bind(grip,{title="Resize selected element",detail="Drag to resize the entire effect proportionally."}) end

    bar=CreateFrame("Frame",nil,root)
    bar:SetSize(BAR_W,BAR_H);bar:SetPoint("TOP",root,"TOP",0,-22)
    bar:SetFrameLevel(root:GetFrameLevel()+15);bar:EnableMouse(true)
    Panel(bar,15)
    local crest=ns.Chrome.Icon(bar,"Hall");crest:SetSize(38,38);crest:SetPoint("LEFT",bar,"LEFT",10,0)
    local name=Style.Text(bar,"DUELS EDIT MODE",19,C.pale,false,"display")
    name:SetPoint("LEFT",bar,"LEFT",53,0);name:SetWidth(200)
    name:SetWordWrap(false);Style.ConstrainText(name,200,32,12)
    gridButton=Check(bar,"Grid",260,function(v)
        session.grid=v;local w,h=Screen();if w then DrawGrid(w,h) end
    end)
    snapButton=Check(bar,"Snap",326,function(v)session.snap=v end)
    local cancel=Button(bar,"Cancel",90,function()M.Cancel(true)end)
    cancel:SetPoint("LEFT",bar,"LEFT",402,0)
    local save=Button(bar,"Save & Exit",125,function()M.Save()end,true)
    save:SetPoint("RIGHT",bar,"RIGHT",-12,0)

    selectorBar=CreateFrame("Frame",nil,root)
    selectorBar:SetSize(780,79);selectorBar:SetPoint("TOP",bar,"BOTTOM",0,-5)
    selectorBar:SetFrameLevel(root:GetFrameLevel()+15);selectorBar:EnableMouse(true);Panel(selectorBar,13)
    coordinateText=Style.Text(selectorBar,"",12,C.pale);coordinateText:SetPoint("TOPLEFT",selectorBar,"TOPLEFT",12,-38)
    overlapText=Style.Text(selectorBar,"",11,C.pale);overlapText:SetPoint("TOPLEFT",coordinateText,"BOTTOMLEFT",0,-3)
    referenceNote=Style.Text(selectorBar,"",11,C.pale);referenceNote:SetPoint("RIGHT",coordinateText,"LEFT",0,0)
    referenceNote:ClearAllPoints();referenceNote:SetPoint("TOPRIGHT",selectorBar,"TOPRIGHT",-12,-38)
    referenceNote:SetWidth(390);referenceNote:SetWordWrap(false);referenceNote:SetJustifyH("RIGHT")
    Style.ConstrainText(referenceNote,390,18,9)
    referenceNote:Hide()
    alignX=root:CreateTexture(nil,"OVERLAY");alignY=root:CreateTexture(nil,"OVERLAY")
    for _,line in ipairs({alignX,alignY})do line:SetColorTexture(.55,.87,1,.65);line:Hide()end
    tools=CreateFrame("Frame",nil,root)
    tools:SetSize(TOOLS_W,TOOLS_H);tools:SetClampedToScreen(true)
    tools:SetFrameLevel(root:GetFrameLevel()+12);tools:EnableMouse(true)
    Panel(tools,13)
    scaleText=Style.Text(tools,"Scale: 100%",13,C.pale)
    scaleText:SetPoint("LEFT",tools,"LEFT",12,0);scaleText:SetWidth(92)
    scaleText:SetWordWrap(false);Style.ConstrainText(scaleText,92,25,10)
    slider=CreateFrame("Slider",nil,tools)
    slider:SetSize(TRACK_W,24);slider:SetPoint("LEFT",tools,"LEFT",106,0)
    slider:SetOrientation("HORIZONTAL");slider:SetMinMaxValues(.5,2);slider:SetValueStep(.01)
    if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
    local track=slider:CreateTexture(nil,"BACKGROUND")
    track:SetPoint("LEFT",slider,"LEFT");track:SetPoint("RIGHT",slider,"RIGHT")
    track:SetHeight(5);track:SetColorTexture(.11,.075,.045,1)
    local rim=slider:CreateTexture(nil,"BACKGROUND",nil,1)
    rim:SetPoint("LEFT",track,"LEFT",0,0);rim:SetPoint("RIGHT",track,"RIGHT",0,0)
    rim:SetHeight(3);rim:SetColorTexture(.48,.33,.17,.95)
    scaleFill=slider:CreateTexture(nil,"ARTWORK")
    scaleFill:SetPoint("LEFT",track,"LEFT");scaleFill:SetSize(1,3)
    scaleFill:SetColorTexture(.94,.69,.29,1)
    local thumb=slider:CreateTexture(nil,"OVERLAY")
    thumb:SetTexture("Interface\\AddOns\\DuelsReimagined\\Media\\Textures\\ToggleThumb.tga")
    thumb:SetSize(18,18);thumb:SetVertexColor(1,.78,.39,1)
    slider:SetThumbTexture(thumb)
    slider:SetScript("OnValueChanged",function(_,v)
        if painting or not session then return end
        v=Number(v);if not v or not Idle() then return end
        local e=Selected();if not e or IsReference(e.spec)then return end
        e.scale=Limit(e,v);MarkDirty(e);Paint();M.RestoreSample()
    end)
    local preview=Button(tools,"Preview",90,function()
        local e=Selected()
        if e and Idle() and not IsReference(e.spec) then StopDrag();e.spec.preview()end
    end)
    preview:SetPoint("LEFT",tools,"LEFT",246,0)
    local reset=Button(tools,"Reset",82,function()
        if not session then return end
        local e=Selected();if not e or IsReference(e.spec)then return end
        StopDrag();e.x,e.y,e.scale=Default(e.spec);MarkDirty(e);Paint();M.RestoreSample()
    end)
    reset:SetPoint("RIGHT",tools,"RIGHT",-10,0)
    root:SetScript("OnHide",function()if session then M.Cancel(true)end end)
    if type(root.SetPropagateKeyboardInput)=="function" then
        root:EnableKeyboard(true)
        root:SetPropagateKeyboardInput(true)
        root:SetScript("OnKeyDown",function(self,key)
            if not session or not Idle() then return end
            self:SetPropagateKeyboardInput(true)
            if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then return end
            local step=IsShiftKeyDown and IsShiftKeyDown() and 10 or 1
            local moves={LEFT={-step,0},RIGHT={step,0},UP={0,step},DOWN={0,-step}}
            local v=moves[key]
            if v and M.Nudge(v[1],v[2])then self:SetPropagateKeyboardInput(false)end
        end)
    end
    root:SetScript("OnEvent",function(_,event)
        if not session then return end
        if event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_ENTERING_WORLD" then M.Cancel(false)
        else
            StopDrag();HideGuides();local w,h=Screen();if w then DrawGrid(w,h);Paint(true);M.RestoreSample() end
        end
    end)
end
local function PlaceSample(f,e,w,h)
    f:SetScale(e.scale);f:ClearAllPoints();f:SetPoint("CENTER",root,"BOTTOMLEFT",w*e.x/e.scale,h*e.y/e.scale);f:Show()
end
local function RegisterExtras()
    local R=ns.DuelResult
    if R and R.LayoutSize and not specs.duelResult then
        M.Register({key="duelResult",label="DUEL RESULT",short="Result",size=R.LayoutSize,
            default=R.DefaultLayout,get=function()
                local x,y,s,saved=Settings.GetVisualLayout("duelResult")
                if saved then return x,y,s end
                return R.DefaultLayout()
            end,draft=function(x,y,s)
                if not resultSample then resultSample=R.CreateEmbedded(root,true);resultSample:SetFrameLevel(root:GetFrameLevel()+1)end
                local w,h=Screen();if w then PlaceSample(resultSample,{x=x,y=y,scale=s},w,h)end
            end,sample=function()if resultSample then resultSample.Paint("won",1,"unranked");resultSample:Show()end end,
            preview=function()if resultSample then resultSample.Paint("lost",1,"unranked")end end,
            finish=function()if resultSample then resultSample:Hide()end end})
    end
    local U=ns.DuelBoundaryUI
    if U and U.LayoutSize and not specs.boundaryCompass then
        M.Register({key="boundaryCompass",label="BOUNDARY COMPASS",short="Compass",size=U.LayoutSize,min=.75,max=1.25,
            attached=function()return Settings.Get("boundaryCompass")==true end,
            note="Attached to Duel Widget • change attachment in Options.",
            get=function()local x,y=Settings.GetVisualLayout("boundaryCompass");return x,y,Settings.Get("boundaryScale") or 1 end,
            default=function()local x,y=Settings.DefaultVisualLayout("boundaryCompass");return x,y,1 end,
            draft=U.SetLayoutDraft,sample=function()
                if Settings.Get("boundaryCompass")==true then
                    local x,y=Settings.GetVisualLayout("boundaryCompass");U.SetLayoutDraft(x,y,Settings.Get("boundaryScale") or 1)
                end
                U.ShowLayoutSample()
            end,preview=U.ShowLayoutSample,finish=U.EndLayoutDraft,
            bounds=function(e,w,h)
                if Settings.Get("boundaryCompass")==true then return M.FrameBounds(U.LayoutFrame())end
                local bw,bh=U.LayoutSize();return {x=e.x*w,y=e.y*h,w=bw*e.scale,h=bh*e.scale}
            end,save=function(x,y,s)Settings.SetVisualLayout("boundaryCompass",x,y,1);Settings.Set("boundaryScale",s)end})
    end
    local H=ns.DuelHUD
    if H and H.GetRegularNotificationAnchor and not specs.widget then
        M.Register({key="widget",label="DUEL WIDGET",short="Widget",readonly=true,
            note="Move the Widget normally • its own lock and position are unchanged.",
            size=function()return 336,310 end,draft=function()end,sample=function()end,preview=function()end,finish=function()end,
            bounds=function(_,w,h)
                local b=M.FrameBounds(H.GetRegularNotificationAnchor())
                if b then return b end
                local x,y=Settings.GetDuelHUDPosition();local scale=Settings.Get("duelHUDScale") or 1
                return {x=x*w,y=y*h,w=336*scale,h=310*scale}
            end})
    end
    local N=ns.Notifications
    if N and N.CreateEmbedded and H and H.GetRegularNotificationAnchor and not specs.notifications then
        M.Register({key="notifications",label="NOTIFICATIONS",short="Notices",readonly=true,
            note="Notifications follow the active Widget or tournament scoreboard.",
            size=function()return 340,200 end,draft=function()end,
            sample=function()
                if not notificationSample then notificationSample=N.CreateEmbedded(root,true);notificationSample:SetFrameLevel(root:GetFrameLevel()+1)end
                notificationSample.Paint("update",1);notificationSample:Show()
            end,preview=function()end,finish=function()if notificationSample then notificationSample:Hide()end end,
            bounds=function(_,w,h)
                local widget=M.FrameBounds(H.GetRegularNotificationAnchor())
                if not widget or not notificationSample then if notificationSample then notificationSample:Hide()end;return end
                local scale=H.GetNotificationScale and H.GetNotificationScale() or 1
                local nw,nh=notificationSample:GetWidth()*scale,notificationSample:GetHeight()*scale
                local y=widget.y+widget.h/2+nh/2+2
                if y+nh/2>h and widget.y-widget.h/2>nh+8 then y=widget.y-widget.h/2-nh/2-2 end
                notificationSample:SetScale(scale);notificationSample:ClearAllPoints()
                notificationSample:SetPoint("CENTER",root,"BOTTOMLEFT",widget.x/scale,y/scale);notificationSample:Show()
                return {x=widget.x,y=y,w=nw,h=nh}
            end})
    end
end
local function BuildGuide(spec)
    if guides[spec.key]then return end
    local g=CreateFrame("Frame",nil,root);g:SetFrameLevel(root:GetFrameLevel()+1);g.edges={}
    for i=1,4 do
        local t=g:CreateTexture(nil,"OVERLAY");g.edges[i]=t
        if i<=2 then
            local edge=i==1 and "TOP" or "BOTTOM"
            t:SetPoint(edge.."LEFT",g,edge.."LEFT");t:SetPoint(edge.."RIGHT",g,edge.."RIGHT");t:SetHeight(1)
        else
            local edge=i==3 and "LEFT" or "RIGHT"
            t:SetPoint("TOP"..edge,g,"TOP"..edge);t:SetPoint("BOTTOM"..edge,g,"BOTTOM"..edge);t:SetWidth(1)
        end
    end
    local label=Style.Text(g,spec.short or spec.label,12,C.pale)
    label:SetPoint("BOTTOM",g,"TOP",0,2);label:SetJustifyH("CENTER")
    g:SetScript("OnMouseDown",function(_,button)
        if M.Select(spec.key)then BeginDrag(false,button)end
    end)
    g:SetScript("OnMouseUp",function()StopDrag();HideGuides()end)
    g:Hide();guides[spec.key]=g
end
function M.Open(key)
    if not ns.Client.IsSupported() or not Idle() then return false,"Finish combat or your duel first" end
    RegisterExtras()
    local spec=specs[key or "countdown"]
    local w,h=Screen()
    if not spec or not w then return false,"Layout unavailable" end
    if session then return M.Select(spec.key) end
    Build()
    local wasOpen=ns.Window and ns.Window.frame:IsShown()
    session={entries={},byKey={},grid=true,snap=true,wasOpen=wasOpen}
    local buttonWidth=math.min(128,(760-(#order-1)*5)/#order)
    for i,k in ipairs(order)do
        local v=specs[k];local x,y,s=Get(v)
        local e={spec=v,x=x,y=y,scale=s};session.byKey[k]=e;session.entries[#session.entries+1]=e
        BuildGuide(v)
        if not selectors[k]then
            local selectKey=k
            local b=Button(selectorBar,v.short or (k=="tournamentHUD" and "Tournament" or "Countdown"),buttonWidth,function()M.Select(selectKey)end)
            selectors[k]=b
        end
        selectors[k]:ClearAllPoints();selectors[k]:SetSize(buttonWidth,28);selectors[k]:SetPoint("TOPLEFT",selectorBar,"TOPLEFT",10+(i-1)*(buttonWidth+5),-5)
    end
    session.selected=session.byKey[spec.key]
    if ns.Widgets then ns.Widgets.CloseChoices() end
    if wasOpen then ns.Window.frame:Hide() end
    if ns.DuelBoundary and ns.DuelBoundary.IsPreviewing and ns.DuelBoundary.IsPreviewing() then ns.DuelBoundary.TogglePreview()end
    gridButton:SetChecked(true);snapButton:SetChecked(true)
    for _,e in ipairs({"PLAYER_REGEN_DISABLED","PLAYER_ENTERING_WORLD","UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED"}) do root:RegisterEvent(e) end
    root:Show();DrawGrid(w,h);Paint(true);M.RestoreSample()
    return true
end
function M.GetDiagnosticResources()
    return {subscriptions=0,timers=0,dragDrivers=drag and 1 or 0}
end
local V=ns.DuelCountdown
M.Register({key="countdown",label="DUEL COUNTDOWN",size=V.LayoutSize,draft=V.SetLayoutDraft,
    sample=V.ShowLayoutSample,preview=V.Preview,finish=V.EndLayoutDraft})

local B=ns.TournamentHUD
M.Register({key="tournamentHUD",label="TOURNAMENT SCOREBOARD",size=B.LayoutSize,draft=B.SetLayoutDraft,
    sample=B.ShowLayoutSample,preview=B.ShowLayoutSample,finish=B.EndLayoutDraft})
