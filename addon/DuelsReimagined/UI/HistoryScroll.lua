local _,ns=...
-- One history-specific variable-height viewport. Reuses the table's row
-- factory, shared scrollbar and motion driver; no per-match frames or polling.
local H={};ns.HistoryScroll=H
local function L(s)return ns.Localization and ns.Localization.Text(s) or s end
function H.Create(parent,rowHeight,makeRow,click,place)
    local f=CreateFrame("Frame",nil,parent)
    f:SetClipsChildren(true)
    local rows={}
    local empty=ns.Style.Text(f,L("No matching results"),15,ns.Style.color.muted)
    empty:SetJustifyH("CENTER");empty:SetJustifyV("MIDDLE");empty:SetAllPoints(f);empty:Hide()
    local clip=CreateFrame("Frame",nil,f);clip:SetClipsChildren(true);clip:Hide()
    f.DetailParent=clip
    local items,fetch,paint,extra={},nil,nil,nil
    local index,height,fullHeight,targetHeight=0,0,0,0
    local offset,target,view,width=0,0,0,1
    local scrollKey,expandKey={},{}
    local revealPending=false
    local bar,revision= nil,0
    local function Range()return math.max(0,#items*rowHeight+height-view)end
    local function Clamp(v)return math.max(0,math.min(v,Range()))end
    local function Wheel(_,delta)f.Wheel(delta)end
    local function AddRow()
        local r=makeRow(f,click);r:Hide()
        r:EnableMouseWheel(true);r:SetScript("OnMouseWheel",Wheel)
        if r.profileHit then r.profileHit:EnableMouseWheel(true);r.profileHit:SetScript("OnMouseWheel",Wheel)end
        rows[#rows+1]=r
    end
    -- Grow to the viewport plus one partial scroll row, never to the
    -- record count. Empty histories allocate no rows; the warmed pool stays.
    local function Warm()
        if #items==0 then return end
        local capacity=math.ceil(view/rowHeight)+1
        while #rows<capacity do AddRow() end
    end
    local function Release(row)
        if not row.item and not row:IsShown() then return end
        row.item=nil;row.historyRevision=nil
        row:Hide()
        if type(row.ResetForReuse)=="function" then
            local ok=pcall(row.ResetForReuse,row)
            if not ok and ns.Diagnostics and ns.Diagnostics.Record then
                pcall(ns.Diagnostics.Record,"History row","Row reset failed")
            end
        end
    end
    function f.GetPoolState()
        local visible=0
        for _,r in ipairs(rows)do if r:IsShown() then visible=visible+1 end end
        return #rows,visible
    end
    local function Y(i)return (i-1)*rowHeight+(index>0 and i>index and height or 0)end
    local function Layout()
        offset=Clamp(offset)
        local count=#items
        -- Invert the single inserted interval; if scrolling inside the recap,
        -- start with the following match, not a row that is already offscreen.
        local gap=index*rowHeight
        local first
        if index>0 and offset>=gap then
            first=offset<gap+height and index+1 or math.floor((offset-height)/rowHeight)+1
        else first=math.floor(offset/rowHeight)+1 end
        local slot=0
        for i=first,count do
            local y=Y(i)-offset
            if y>=view then break end
            slot=slot+1;if not rows[slot] then AddRow() end
            local row=rows[slot];local item=items[i]
            if row.item and row.item~=item then Release(row) end
            place(row,f,0,y,width,rowHeight)
            if row.item~=item or row.historyRevision~=revision then
                paint(row,item,width,rowHeight);row.historyRevision=revision
            end
            row:Show()
        end
        for i=slot+1,#rows do
            Release(rows[i])
        end
        local top=gap-offset
        local shown=index>0 and height>.01 and top<view and top+height>0
        if shown then
            place(clip,f,0,top,width,height)
            extra.frame:Show();clip:Show()
        else clip:Hide() end
        empty:SetShown(count==0)
        if bar then bar:Refresh() end
    end
    function f.Offset()return offset end
    function f.SetOffset(v)
        revealPending=false;ns.Motion.Stop(scrollKey);target=Clamp(v);offset=target;Layout()
    end
    function f.Wheel(delta)
        if not fetch then return end
        revealPending=false
        target=Clamp(target-delta*64)
        ns.Motion.Value(scrollKey,offset,target,ns.Motion.Duration("normal"),function(_,v)
            offset=Clamp(v);Layout()
        end)
    end
    function f.SetEmptyText(v)empty:SetText(L(v or "No matching results"))end
    function f.Configure(provider,painter,expanded)
        fetch,paint,extra=provider,painter,expanded
    end
    local function SetHeight(v)
        height=math.max(0,v)
        if height<.01 and targetHeight==0 then height=0;index=0;extra.frame:Hide() end
        offset=Clamp(offset);target=Clamp(target);Layout()
    end
    function f.Render(animate,reveal)
        if not fetch then return end
        ns.Motion.Stop(scrollKey);ns.Motion.Stop(expandKey)
        local oldItem=items[index];local oldHeight=height
        local desired
        items,desired=fetch();desired=desired or 0
        view=math.max(1,f:GetHeight());width=math.max(1,f:GetWidth()-18)
        Warm()
        revision=revision+1
        local want=desired>0 and extra.Height() or 0
        if want<=0 then desired=0 end
        local same=desired>0 and oldItem and items[desired]==oldItem
        -- When collapsing keep the old detail during the short animation;
        -- a filter/data refresh instead snaps to the new coherent layout.
        local closing=animate and desired==0 and oldHeight>0 and oldItem and items[index]==oldItem
        if closing then
            targetHeight=0
        else
            index=desired;targetHeight=want
            height=animate and (same and oldHeight or 0) or want
            if index>0 then
                fullHeight=want
                place(extra.frame,clip,0,0,width,fullHeight)
                extra.Paint(items[index],width,fullHeight)
                extra.frame:Show()
            else extra.frame:Hide() end
        end
        if reveal and reveal==index and index>0 then
            local rowTop=(index-1)*rowHeight
            -- Full recap plus its row fit by construction. Reserve the
            -- final height when deciding where to bring the match into view.
            local bottom=rowTop+rowHeight+targetHeight
            if rowTop<offset then offset=rowTop
            elseif bottom>offset+view then offset=math.max(rowTop, bottom-view) end
        end
        -- When opening near the end, the final desired offset may exceed
        -- today's range. Grow toward it with the expansion rather than jump.
        revealPending=not not reveal
        local revealOffset=offset
        offset=Clamp(offset);target=offset
        Layout()
        if animate and math.abs(height-targetHeight)>.01 then
            local from=height;local to=targetHeight
            ns.Motion.Value(expandKey,from,to,ns.Motion.Duration("normal"),function(_,v)
                if revealPending then offset=math.max(offset,math.min(revealOffset,math.max(0,#items*rowHeight+v-view)));target=offset end
                SetHeight(v)
                if math.abs(v-to)<.01 then revealPending=false end
            end)
        else SetHeight(targetHeight);revealPending=false end
    end
    f:EnableMouseWheel(true);f:SetScript("OnMouseWheel",Wheel)
    clip:EnableMouseWheel(true);clip:SetScript("OnMouseWheel",Wheel)
    bar=ns.Widgets.ScrollBar(f,function()return view,#items*rowHeight+height,offset end,f.SetOffset,{})
    f:HookScript("OnHide",function()
        ns.Motion.Stop(scrollKey);ns.Motion.Stop(expandKey)
        revealPending=false;target=offset
        for _,row in ipairs(rows)do Release(row)end
        clip:Hide()
        if extra and extra.frame then extra.frame:Hide() end
        -- Next visible render re-derives the expansion from the selection.
    end)
    return f
end
