-- Execute the actual compact factory and shared feedback with a mock texture.
-- This catches runtime constructor errors that source-string checks miss.
local path = arg[1] or 'addon/DuelsReimagined/UI/Style.lua'
local file = assert(io.open(path, 'r'))
local source = file:read('*a'); file:close()
local first = assert(source:find('local function RecordsCommandFeedback(plate)', 1, true))
local last = assert(source:find('function Style.RecordsCommandSearch(parent)', first, true))
local block = source:sub(first,last-1)
local prefix = [[
local Style={}
local PLATE_ROOT='Media/Skin/'
local unpack=unpack or table.unpack
local function MenuTexture(parent,path,layer,level)
    local face={path=path,layer=layer,level=level}
    function face:SetAllPoints(target) self.anchor=target end
    function face:SetVertexColor(r,g,b,a) self.tint={r,g,b,a} end
    parent.face=face
    return face
end
local function MenuUV(face,x,y,w,h,aw,ah)
    face.uv={x,y,w,h,aw,ah}
end
]]
local suffix = [[
return Style
]]
local compile = loadstring or load
local style = assert(compile(prefix..block..suffix))()
local cases={utility={2,2,80,56},language={86,2,112,56},close={2,62,64,64}}
local total=0
for kind,rect in pairs(cases) do
    local parent={}
    local hover,chosen,flash=style.RecordsCompactButton(parent,kind)
    local face=assert(parent.face)
    assert(face.anchor==parent and face.path=='Media/Skin/RecordsCompact.png')
    for i=1,4 do assert(face.uv[i]==rect[i]) end
    assert(face.uv[5]==256 and face.uv[6]==128)
    assert(hover:GetAlpha()==0 and chosen:GetAlpha()==0 and flash:GetAlpha()==0)
    assert(math.abs(face.tint[1]-.83)<.00001 and face.tint[4]==1)
    hover:SetAlpha(.5); assert(face.tint[1]==1)
    hover:SetAlpha(0); chosen:SetAlpha(.5); assert(face.tint[1]==1)
    chosen:SetAlpha(0); flash:SetAlpha(1); assert(face.tint[1]==1)
    flash:SetAlpha(0); assert(math.abs(face.tint[1]-.83)<.00001)
    total=total+1
end
local ok,err=pcall(style.RecordsCompactButton,{},'invalid')
assert(not ok and tostring(err):find('Unknown compact header face',1,true))
print('PASS: '..total..' compact constructors, feedback states and invalid-kind rejection')
