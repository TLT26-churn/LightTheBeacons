local client,check=...
local roster={{name="Example Warden",guildRankOrder=1,guildRank="Guild Master"},{name="Example Captain",guildRankOrder=2,guildRank="Officer"},
    {name="Sample Scribe",guildRankOrder=3,guildRank="Member"},{name="Sample Reader",guildRankOrder=3,guildRank="Member"}}
local function copy(v) if type(v)~="table" then return v end;local t={};for k,x in pairs(v) do t[k]=copy(x) end;return t end
local function make(first,last,saved,time)
    local c=client(first,last,saved,time,nil,nil,true,{guildRoster=roster});local e=c.env
    local name,guid=e.UnitNameUnmodified,e.UnitGUID
    e.UnitNameUnmodified=function(unit) if unit=="target" or unit=="mouseover" then return "Elara","Dawnshield" end;return name(unit) end
    e.UnitGUID=function(unit) if unit=="target" or unit=="mouseover" then return "Player-2-00AA" end;return guid(unit) end
    e.UnitIsPlayer=function() return true end;e.UnitCanAttack=function() return false end
    return c
end
local gm=make("Example","Warden");local officer=make("Example","Captain");local member=make("Sample","Scribe");local reader=make("Sample","Reader")
local peers={gm,officer,member,reader}
local function advance(n) for _,c in ipairs(peers) do c.advance(n or 3) end end
local function deliver(from,to,event)
    for _,packet in ipairs(from.B.Allies.Packets(event)) do
        check(#packet<=250,"Ally packets fit the guild-addon channel")
        to.B.eventFrame.scripts.OnEvent(to.B.eventFrame,"CHAT_MSG_ADDON",from.B.Allies.prefix,packet,"GUILD",from.B.name)
    end
end
local function share(from,event) for _,c in ipairs(peers) do if from~=c then deliver(from,c,event) end end end
local A=member.B.Allies
check(A.Active() and A.NominationHours()==48,"Allies initialize alongside the book with a 48-hour interval")
local candidate=assert(A.ReadUnit("target"))
check(not A.Nominate(candidate,"Saved our guildmates from an ambush.",false),"Exceptional aid requires explicit confirmation")
local e=assert(A.Nominate(candidate,"Held off enemy players while our wounded escaped.",true));share(member,e)
check(#A.List(true)==1 and #reader.B.Allies.List(true)==1 and #A.List(false)==0,"Nominations are guild-shared without becoming approved honors")
check(not A.Approve(e.id),"Ordinary members cannot approve honors")
local approved=assert(officer.B.Allies.Approve(e.id));share(officer,approved)
check(#A.List(false)==1 and #reader.B.Allies.List(false)==1,"Officer approval creates a shared honor")
local forged=copy(approved);forged.id=forged.id.."1";forged.author=reader.B.name
check(not A.Merge(forged,reader.B.me,false),"A forged approval cannot use an ordinary guild member as author")
local late=make("Sample","Reader",nil,member.s.time)
check(not late.B.Allies.Merge(approved,member.B.me,true),"An ordinary history relay cannot invent or vouch for approvals")
check(late.B.Allies.Merge(approved,officer.B.me,true) and late.B.Allies.Merge(e,officer.B.me,true) and #late.B.Allies.List(false)==1,
    "A permitted moderator can relay approval before its nomination without losing the honor")

member.B.GrudgeUI.Toggle(true);member.B.GrudgeUI.Mode("allies")
check(member.B.AllyUI.panel:IsShown() and not member.B.GrudgeUI.index:IsShown(),"Allies have a dedicated tab in the book")
check(member.B.AllyUI.name:GetText()==e.name and not member.B.AllyUI.approve:IsShown(),"Ordinary members see the honor and no unauthorized approval button")
for _,theme in ipairs({"alliance","horde","dark","ellesmere"}) do
    member.B.Theme.Apply(theme);member.B.Allies.seen={};member.B.Allies.lastPopup=nil
    member.B.Allies.ObserveUnit("target")
    check(member.B.AllyUI.toast:IsShown() and member.B.AllyUI.toastName:GetText()==e.name and member.B.AllyUI.toastNote:GetText()==e.note,
        theme.." shows the approved identity and exceptional deed")
    check(member.B.AllyUI.icon.file==member.B.Theme.Asset("crest"),theme.." uses the current theme's insignia")
    member.B.Allies.ObserveUnit("mouseover");local expires=member.B.AllyUI.untilTime
    member.advance(2);member.B.Allies.ObserveUnit("target")
    check(member.B.AllyUI.untilTime==expires,"Target/mouseover duplicates respect the per-ally cooldown")
end
local U=member.B.AllyUI
check(#member.s.soundFiles==0,"Ally sightings do not add an unrequested alert sound")
U.toast.centerX=300;U.toast.centerY=320;member.env.IsShiftKeyDown=function() return true end
U.toast.scripts.OnDragStart(U.toast);U.toast.scripts.OnDragStop(U.toast)
check(member.B.db.allyPosition and not U.dragging,"Shift-drag saves the ally popup position")
member.advance(20);A.Tick();check(not U.toast:IsShown(),"Sighting popups expire without needing an open book")
for _,kind in ipairs({"pvp","arena","party","raid"}) do
    member.env.IsInInstance=function() return true,kind end
    member.env.UnitIsPlayer=function() error("Instance identity must not be read") end
    A.seen={};A.lastPopup=nil
    check(pcall(A.ObserveUnit,"target") and not U.toast:IsShown(),"Ally sightings never read identities or open popups in "..kind)
end
member.env.IsInInstance=function() return false,"none" end;member.env.UnitIsPlayer=function() return true end
local name=member.env.UnitNameUnmodified;member.env.UnitNameUnmodified=function() return {secret=true},{secret=true} end
check(pcall(A.ObserveUnit,"target") and not U.toast:IsShown(),"Restricted names cannot create sightings")
member.env.UnitNameUnmodified=name
for _,mode in ipairs({"muted","disabled","hidden"}) do
    member.B.db.muteBeacons=mode=="muted";member.B.db.allyPopups=mode~="disabled";member.B.db.allyHidden[member.B.Protocol.Identity(e.name)]=mode=="hidden"
    A.seen={};A.lastPopup=nil;A.ObserveUnit("target");check(not U.toast:IsShown(),"Sighting respects "..mode)
end
member.B.db.muteBeacons=false;member.B.db.allyPopups=true;member.B.db.allyHidden={}
member.env.UnitFactionGroup=function(unit) return unit=="player" and "Alliance" or "Horde" end
check(not A.ReadUnit("target"),"Enemy-faction players cannot be nominated")
member.env.UnitFactionGroup=function() return "Alliance" end
local other=copy(candidate);other.guid="Player-2-00BB";other.name="Thoren Ashmantle"
check(not A.Nominate(other,"Saved our guildmates from a second ambush.",true),"A second ally cannot bypass the 48-hour nomination limit")
advance();local removed=assert(A.Remove(e.id));share(member,removed)
check(#A.List(false)==0 and #reader.B.Allies.List(false)==0,"Author withdrawal removes the honor across the guild")
check(not A.Nominate(other,"Saved our guildmates from a second ambush.",true),"Withdrawal does not refund the nomination interval")
local saved=copy(member.B.db);local reload=make("Sample","Scribe",saved,member.s.time)
check(reload.B.Allies.NominationRemaining()>47*3600 and #reload.B.Allies.List(false)==0,"Reload preserves the nomination cooldown and tombstone")
advance(48*3600);local second=assert(A.Nominate(other,"Answered a desperate call and held the road.",true));share(member,second)
advance(48*3600);local third=copy(other);third.guid="Player-2-00CC";third.name="Example Sentinel"
check(not A.Nominate(third,"Returned to protect us from an ambush.",true),"Only one pending nomination per member, even after the time limit")
check(not member.B.Allies.SetNominationHours(24) and gm.B.Allies.SetNominationHours(24),"Only the Guild Master can change the interval")
gm.B.Allies.Tick()
local packet
for _,m in ipairs(gm.s.sent) do if m[1]==gm.B.Allies.prefix and m[2]:match("^1|P|") then packet=m[2] end end
check(packet~=nil,"Guild Master broadcasts the nomination policy")
A.Receive(packet,gm.B.name,"GUILD");check(A.NominationHours()==24,"Guild policy changes propagate to members")
A.Receive(packet:gsub("|24|hours","|1|hours"),reader.B.name,"GUILD");check(A.NominationHours()==24,"Ordinary members cannot lower the guild interval")

local oldGrudges=member.B.db.grudges;local oldAllies=member.B.db.allies
member.B.guildPending=true;A.GuildChanged();check(member.B.db.allies==oldAllies and not A.Active(),"Pending guild identity pauses allies without erasing saves")
member.B.guildPending=false;member.B.guild="";A.GuildChanged();check(member.B.db.allies==oldAllies and not A.store,"Temporary guild absence preserves ally history")
member.B.guild=oldAllies.guild;A.GuildChanged();check(A.store==oldAllies and A.records[second.id],"The same guild restores its honor roll")
member.B.guild="different-guild";A.GuildChanged()
check(#A.List(false)==0 and #A.List(true)==0 and member.B.db.grudges==oldGrudges,"Switching guild scopes isolates allies without rewriting grudge storage")
check(not A.Merge(e,officer.B.me,true),"Another guild's ally records cannot cross scopes")

-- Exercise the actual paced history protocol, including multiple pages.
local source=make("Example","Captain");local dest=make("Sample","Reader")
for n=1,6 do
    source.advance(48*3600+3);dest.advance(48*3600+3)
    local p={name="Sample Ally "..n,guid=string.format("Player-2-%04X",n),faction="Alliance",guild=source.B.Allies.scope}
    local nomination=assert(source.B.Allies.Nominate(p,"Protected guildmates during an enemy ambush.",true))
    source.advance(3);dest.advance(3);assert(source.B.Allies.Approve(nomination.id))
end
source.B.Allies.store.outbox={};source.B.Allies.ResetSync();source.B.Allies.nextQuery=math.huge
source.s.sent={};dest.s.sent={};dest.B.Allies.Sync()
local cursors={[source]=0,[dest]=0}
for tick=1,450 do
    for _,c in ipairs({source,dest}) do c.advance(1);c.B.Allies.Tick() end
    for _,pair in ipairs({{source,dest},{dest,source}}) do
        local from,to=pair[1],pair[2]
        for i=cursors[from]+1,#from.s.sent do local m=from.s.sent[i];if m[1]==from.B.Allies.prefix then to.B.Allies.Receive(m[2],from.B.name,m[3]) end end
        cursors[from]=#from.s.sent
    end
end
check(#dest.B.Allies.List(false)==6 and dest.B.Allies.digest==source.B.Allies.digest,"Paced multi-page guild sync recovers all six approved honors")
local blocked=make("Sample","Scribe");local BA=blocked.B.Allies
local n=assert(BA.Nominate(BA.ReadUnit("target"),"Rescued guildmates from hostile players.",true));blocked.s.sendResult=3
BA.Tick();check(BA.store.outbox[n.id] and #BA.queue>0 and BA.retry==5,"Throttled sends retain the saved outbox and back off")
local before=#blocked.s.sent;blocked.advance(1);BA.Tick();check(#blocked.s.sent==before,"Ally sync does not retry before the backoff ends")
local policySave=copy(reader.B.db);policySave.allies.policy={hours="bad"}
local corrupt=make("Sample","Reader",policySave,reader.s.time)
check(corrupt.B.Allies.NominationHours()==48,"Malformed saved nomination policies fall back safely")
local futureSave=copy(reader.B.db);futureSave.allies.version=2;local futureHistory=futureSave.allies.events
local future=make("Sample","Reader",futureSave,reader.s.time)
check(not future.B.Allies.Active() and future.B.db.allies.events==futureHistory and future.B.db.allies.version==2,
    "An unknown future ally schema is preserved read-only rather than erased by an older addon")
local nameReader=make("Sample","Reader");nameReader.env.GetGuildInfo=function() return "Dawnwatch" end
check(nameReader.B.Allies.Title()=="Ally of Dawnwatch","The honor title displays the actual guild name, not its numeric identifier")
local before=#dest.B.Allies.log
for _,channel in ipairs({"PARTY","WHISPER","RAID"}) do dest.B.Allies.Receive(source.B.Allies.Packets(source.B.Allies.List(false)[1].entry)[1],source.B.name,channel) end
check(#dest.B.Allies.log==before and next(dest.B.Allies.pending)==nil,"Ally data is accepted only on the guild addon-data channel")
local paused=make("Sample","Reader");paused.B.Grudges.SetEnabled(false)
check(not paused.B.Allies.Active(),"Pausing the shared book pauses allies too")
return source
