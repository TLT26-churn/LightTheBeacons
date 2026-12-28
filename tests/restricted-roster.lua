-- A secret WoW result can still report type "table". Model the actual
-- exception at ipairs, plus inaccessible tables and individual fields.
local client,check=...
local c=client("Sample","Scribe")
local B,env=c.B,c.env
local A,frame=B.GrudgePermissions,B.eventFrame
local function fire(event) frame.scripts.OnEvent(frame,event) end
local function tick(n) c.advance(n);frame.scripts.OnUpdate(frame,n) end
local guarded,denied,secret={protected=true},{denied=true},{secret=true}
local function readable(t)
    return not (rawget(t,"secret") or rawget(t,"protected") or rawget(t,"denied"))
end
env.issecrettable=function(t) return rawget(t,"protected")==true end
env.canaccesstable=function(t) return not rawget(t,"denied") end
env.ipairs=function(t)
    if not readable(t) then error("bad argument #1 to 'ipairs' (table expected, got secret)") end
    return ipairs(t)
end
local roster={{name="Example Leader",guildRankOrder=1,guildRank="Master"},
    {name="Example Officer",guildRankOrder=2,guildRank="Council"}}
local e=assert(B.Grudges.Inscribe("Example Enemy","Restricted roster test"))
local ledger,allies,policy=B.db.grudges,B.db.allies,B.db.grudgePermissions
local ids,reads,lookups=secret,0,0
env.C_Club.GetClubMembers=function() reads=reads+1;return ids end
env.C_Club.GetMemberInfo=function(_,id)
    lookups=lookups+1
    assert(type(id)=="number","unreadable member ID reached the API")
    return roster[id]
end
env.GetNumGuildMembers=function() return 2 end
env.GetGuildRosterInfo=function(i)
    if i==1 then return "Fallback Member","Officer",1 end
    return secret,secret,secret
end
for _,value in ipairs({secret,guarded,denied}) do
    ids=value
    fire("GUILD_ROSTER_UPDATE")
    check(B.members["fallback member"] and B.members[B.me] and not B.members["example officer"],
        "Legacy roster still supplies membership when the club list is restricted")
    check(A.CanManage("fallback member","edit") and not A.CanManage("example officer","edit"),
        "Only readable guild rank evidence can grant permissions")
    A.GuildChanged()
end
check(lookups==0,"Restricted club lists were never indexed")
roster[3]=setmetatable({secret=true},{__index=function() error("accessed secret member row") end})
roster[4]=setmetatable({protected=true},{__index=function() error("accessed protected member row") end})
roster[5]=setmetatable({denied=true},{__index=function() error("accessed inaccessible member row") end})
roster[6]={name=secret,guildRankOrder=1}
roster[7]={name="No Rank",guildRankOrder=secret}
ids={1,secret,2,3,4,5,6,7}
local before=reads
fire("GUILD_ROSTER_UPDATE")
check(reads==before+1 and lookups==7,"Membership and permissions share one pass, skipping secret IDs")
check(A.leader=="example leader" and B.members["example officer"] and B.members["no rank"] and
    not A.CanManage("no rank","edit"),"Hidden rows and rank fields cannot grant authority")
env.GetNumGuildMembers=function() return 0 end
ids={7};fire("GUILD_ROSTER_UPDATE")
check(B.nextRosterRetry and B.members["no rank"] and not A.CanManage("no rank","edit"),
    "A restricted rank field schedules recovery without inventing permissions")
env.GetNumGuildMembers=function() return secret end
ids=secret
fire("GUILD_ROSTER_UPDATE")
check(not A.leader and not A.CanManage("example officer","edit") and not B.members["example officer"],
    "No stale names or moderation rights survive an unreadable roster")
before=reads
for i=1,928 do fire("CLUB_MEMBER_UPDATED") end
check(reads-before<5,"Repeated restricted presence events do not repeatedly rescan the roster")
check(B.db.grudges==ledger and ledger.events[e.id] and B.db.allies==allies and B.db.grudgePermissions==policy,
    "Roster restrictions leave guild data intact")
env.GetNumGuildMembers=function() return 0 end
ids={1,2}
fire("PLAYER_REGEN_ENABLED")
check(B.members["example officer"] and A.leader=="example leader","Roster refreshes when restrictions clear")
ids=secret
fire("GUILD_ROSTER_UPDATE")
ids={1,2}
tick(6)
check(B.members["example officer"] and A.CanManage("example officer","edit"),"Timed retry works without another event")
before=reads;tick(10)
check(reads==before,"Normal roster does not poll")
env.C_Club.GetClubMembers=function() error("Club unavailable") end
env.GetNumGuildMembers=function() return 1 end
fire("GUILD_ROSTER_UPDATE")
check(B.members["fallback member"] and A.CanManage("fallback member","edit"),
    "A failing optional API does not suppress the fallback roster")
env.C_Club.GetClubMembers=function() return ids end
env.GetNumGuildMembers=function() return 0 end
env.C_Club.GetGuildClubId=function() return secret end
before=reads;fire("PLAYER_GUILD_UPDATE")
check(B.guildPending and reads==before and not next(B.members),"A restricted guild identity pauses access")
env.C_Club.GetGuildClubId=function() return 77 end
ids=secret
fire("PLAYER_GUILD_UPDATE")
check(B.guild=="77" and B.db.grudges~=ledger and not B.members["example officer"],"New guild cannot inherit the previous roster")
