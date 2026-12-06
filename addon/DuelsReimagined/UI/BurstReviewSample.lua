local _,ns=...
-- TEMPORARY B08 visual sample. Never passed to the recorder or SavedVariables.
local B={};ns.BurstReviewSample=B
function B.New()
    local rows={}
    local function Row(ms,id,name,icon,event)
        rows[#rows+1]={ms=ms,id=id,name=name,icon=icon,event=event or "success",category="unclassified",ref=#rows+1}
    end
    Row(3540,589,"Shadow Word: Pain",136207)
    Row(7700,17,"Power Word: Shield",135940)
    Row(9230,2061,"Flash Heal",135907)
    Row(12000,228260,"Voidform",1386548)
    Row(13200,8092,"Mind Blast",136224)
    Row(15000,335467,"Shadow Word: Madness",136123)
    Row(16500,263165,"Void Torrent",1386551,"channel_start")
    Row(18100,263165,"Void Torrent",1386551,"interrupted")
    Row(20000,10060,"Power Infusion",135939)
    Row(21500,1242173,"Void Volley",1386550)
    Row(24000,8122,"Psychic Scream",136184)
    Row(26700,8092,"Mind Blast",136224)
    Row(28800,335467,"Shadow Word: Madness",136123)
    Row(31500,1242173,"Void Volley",1386550)
    Row(35000,228260,"Voidform",1386548)
    Row(36500,8092,"Mind Blast",136224)
    local samples={}
    for i=0,38 do
        samples[#samples+1]={ms=i*1000,health=math.max(12,math.min(100,99-i*2.15+math.sin(i*.65)*8)),
            power=math.max(0,math.min(100,45+math.sin(i*.57)*32)),powerType=13}
    end
    return {version=1,scope="SIMULATED",state="Completed",client="retail",outcome="lost",elapsed=38400,rows=rows,
        failed=0,duplicates=0,restricted=0,omitted=0,unavailable=0,registered=0,
        evidence={class="PRIEST",opponentClass="MAGE",samples=samples,cooldowns={},
            burst={version=1,reads=9,gaps=0,omitted=0,windows={
                {id=194249,start=12000,finish=33000,started=true,status="ended"},
                {id=10060,start=20000,finish=30000,started=true,status="ended"},
                {id=194249,start=35000,finish=38400,started=true,status="boundary"},
            }}}}
end
