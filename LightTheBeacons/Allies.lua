local _,B=...
local C,P,G=B.Client,B.Protocol,B.Grudges
local A={prefix="LTBA1"};B.Allies=A
local function tableOK(v) return P.Plain(v) and type(v)=="table" end
local function integer(v,lo,hi) return P.Number(v,lo,hi) and v%1==0 end
local function idOK(v) return P.Text(v,68) and v:match("^[%w%.%-]+$")~=nil end
local function guidOK(v) return P.Text(v,80) and v:match("^Player%-%x+%-%x+$")~=nil end
local function textOK(v,chars,bytes) return P.Text(v,bytes) and v==G.Clean(v,chars,bytes) end
function A.Active() return A.store and A.scope==B.guild and G.Active() end
function A.GuildName()
    local name=C.Call(GetGuildInfo,"player")
    if P.Text(name,100) then return G.Clean(name,70,100) end
    local club=C_Club and C.Call(C_Club.GetGuildClubId)
    local info=P.Number(club,1,9007199254740991) and C.Call(C_Club.GetClubInfo,club)
    return tableOK(info) and P.Text(info.name,100) and G.Clean(info.name,70,100) or "your guild"
end
function A.Title() return "Ally of "..A.GuildName() end
function A.Initialize()
    local d=B.db
    if type(d.allyPopups)~="boolean" then d.allyPopups=true end
    if type(d.allyFlavor)~="boolean" then d.allyFlavor=true end
    if not integer(d.allyCooldown,60,3600) then d.allyCooldown=300 end
    if not integer(d.allyDuration,4,20) then d.allyDuration=8 end
    if not tableOK(d.allyHidden) then d.allyHidden={} end
    local p=d.allyPosition
    if not tableOK(p) or not P.Number(p.x,0,1) or not P.Number(p.y,0,1) then d.allyPosition=nil end
    A.GuildChanged()
end
function A.Encode(e)
    return table.concat({"1",e.kind,e.id,e.author,e.at,e.guild,e.target,e.name,e.guid,e.faction,e.note,e.where},"|")
end
function A.Parse(raw)
    if not P.Plain(raw) or type(raw)~="string" or #raw>1500 or raw:find("%c") then return end
    local f={};for s in (raw.."|"):gmatch("(.-)|") do f[#f+1]=s end
    if #f~=12 or f[1]~="1" or f[6]~=A.scope then return end
    local e={kind=f[2],id=f[3],author=f[4],at=tonumber(f[5]),guild=f[6],target=f[7],name=f[8],guid=f[9],faction=f[10],note=f[11],where=f[12]}
    if not idOK(e.id) or not textOK(e.author,70,100) or not integer(e.at,0,C.Now()+60)
        or e.id:sub(1,9)~=G.Hash(P.Identity(e.author)).."." then return end
    if e.kind=="N" then
        if e.target~="" or not textOK(e.name,70,100) or not guidOK(e.guid)
            or (e.faction~="Alliance" and e.faction~="Horde") or not textOK(e.note,160,640)
            or not textOK(e.where,70,100) then return end
    elseif e.kind=="A" or e.kind=="D" then
        if not idOK(e.target) or e.name~="" or e.guid~="" or e.faction~="" or e.note~="" or e.where~="" then return end
    else return end
    return e
end
function A.Rebuild()
    local log,records,people={},{},{}
    for _,e in pairs(A.store and A.store.events or {}) do log[#log+1]=e end
    table.sort(log,function(a,b) return a.at<b.at or a.at==b.at and a.id<b.id end)
    for _,e in ipairs(log) do if e.kind=="N" then records[e.id]={entry=e} end end
    for _,e in ipairs(log) do
        local r=records[e.target];local proof=A.store and A.store.proofs[e.id]
        if r and e.at>=r.entry.at and proof and proof.hash==G.Hash(A.Encode(e)) then
            if e.kind=="A" and proof.moderator then r.approval=e end
            -- Deletions are permanent tombstones, including author withdrawals.
            if e.kind=="D" and (proof.moderator or proof.author and P.Identity(e.author)==P.Identity(r.entry.author)) then r.deleted=true end
        end
    end
    for _,e in ipairs(log) do
        local r=records[e.id]
        if r and r.approval and not r.deleted then
            local key=P.Identity(e.name)
            -- A GUID remains authoritative even if another player has this name.
            people[e.guid]=r;people[key]=r
        end
    end
    A.log,A.records,A.people=log,records,people
    local parts={};for _,e in ipairs(log) do parts[#parts+1]=A.Encode(e) end
    A.digest=G.Hash(table.concat(parts,"\n"))
end
function A.Refresh()
    if B.AllyUI then B.AllyUI.Refresh() end
end
function A.GuildChanged()
    if not B.db or not G.options then return end
    if B.guildPending then return end
    if B.guild=="" then
        A.store=nil;A.scope=nil;A.ResetSync();A.Rebuild()
        if B.AllyUI then B.AllyUI.Reset() end;return
    end
    if A.store and A.scope==B.guild then A.Refresh();return end
    local saved=B.db.allies
    if not tableOK(saved) or saved.guild~=B.guild then saved={guild=B.guild,version=1}
    elseif saved.version~=1 then
        A.store=nil;A.scope=B.guild;A.ResetSync();A.Rebuild()
        A.status="Unrecognized ally save format. Update the addon; saved honors have been retained."
        if B.AllyUI then B.AllyUI.Reset() end;return
    end
    A.store=saved;A.scope=B.guild;B.db.allies=saved
    saved.events=tableOK(saved.events) and saved.events or {}
    saved.proofs=tableOK(saved.proofs) and saved.proofs or {}
    saved.outbox=tableOK(saved.outbox) and saved.outbox or {}
    local policy=saved.policy
    if not tableOK(policy) or not P.Text(policy.by,150) or not integer(policy.at,0,C.Now()+60)
        or not integer(policy.serial,1,1000000000) or not integer(policy.hours,1,720) then saved.policy=nil end
    if not integer(saved.sequence,0,1000000000) then saved.sequence=0 end
    local clean,proofs={},{}
    for id,e in pairs(saved.events) do
        local ok,raw=pcall(A.Encode,e);local parsed=ok and A.Parse(raw)
        if parsed and id==parsed.id then
            clean[id]=parsed
            local p=saved.proofs[id]
            if tableOK(p) and p.hash==G.Hash(raw) then proofs[id]={hash=p.hash,moderator=p.moderator==true,author=p.author==true} end
        end
    end
    saved.events,saved.proofs=clean,proofs
    for id in pairs(saved.outbox) do if not clean[id] or P.Identity(clean[id].author)~=B.me then saved.outbox[id]=nil end end
    A.ResetSync();A.Rebuild();A.status="Waiting for ally sync."
    if B.AllyUI then B.AllyUI.Reset() end
end
function A.CanApprove(key) return B.GrudgePermissions.CanManage(key or B.me,"edit") end
function A.CanRemove(r,key)
    key=key or B.me
    return r and (P.Identity(r.entry.author)==key or B.GrudgePermissions.CanManage(key,"delete")) or false
end
function A.CanRelay(e)
    if e.kind=="N" then return P.Identity(e.author)==B.me or A.CanApprove() end
    local proof=A.store.proofs[e.id]
    return proof and proof.hash==G.Hash(A.Encode(e)) and (e.kind=="A" and proof.moderator and A.CanApprove()
        or e.kind=="D" and (proof.moderator and B.GrudgePermissions.CanManage(B.me,"delete")
            or proof.author and P.Identity(e.author)==B.me)) or false
end
function A.Merge(e,sender,history)
    if not A.Active() then return false end
    local ok,raw=pcall(A.Encode,e);e=ok and A.Parse(raw)
    if not e or not B.members[sender] then return false end
    local author=P.Identity(e.author)
    if not history and author~=sender then return false end
    local moderator=e.kind=="D" and B.GrudgePermissions.CanManage(sender,"delete") or e.kind~="D" and A.CanApprove(sender)
    if history and sender~=author and not moderator then return false end
    if e.kind=="A" and not moderator then return false end
    local old=A.store.events[e.id]
    if old and A.Encode(old)~=raw then return false end
    local prior=A.store.proofs[e.id]
    local proof={hash=G.Hash(raw),moderator=moderator and true or prior and prior.moderator or false,author=sender==author or prior and prior.author or false}
    A.store.events[e.id]=e;A.store.proofs[e.id]=proof;A.Rebuild();A.Refresh()
    return not old
end
function A.New(kind,target,candidate,note)
    if not A.Active() then return nil,"Join a guild and enable the shared book first." end
    if A.lastWrite and GetTime()-A.lastWrite<2 then return nil,"Wait two seconds before writing again." end
    local s=A.store;s.sequence=s.sequence+1
    local e={kind=kind,id=G.Hash(B.me).."."..math.floor(C.Now()).."."..B.nonce.."."..s.sequence,
        author=B.name,at=math.floor(C.Now()),guild=A.scope,target=target or "",name=candidate and candidate.name or "",
        guid=candidate and candidate.guid or "",faction=candidate and candidate.faction or "",note=note or "",where=candidate and G.Place() or ""}
    if not A.Merge(e,B.me,false) then return nil,"The honor could not be recorded. Check the name and deed." end
    s.outbox[e.id]=true;A.lastWrite=GetTime();A.status="Saved locally. Queued for guild sharing.";A.Refresh();return e
end
function A.ReadUnit(unit)
    -- Do not touch restricted opponent identities in battlegrounds/arenas.
    if not C.IsOutdoor() then return end
    local player=C.Call(UnitIsPlayer,unit);local friendly=C.Call(UnitCanAttack,"player",unit)
    if not P.Plain(player) or player~=true or not P.Plain(friendly) or friendly~=false then return end
    local mine,myEnglish=C.Call(UnitFactionGroup,"player");local theirs,theirEnglish=C.Call(UnitFactionGroup,unit)
    mine=P.Text(myEnglish) and myEnglish or mine;theirs=P.Text(theirEnglish) and theirEnglish or theirs
    if not P.Text(mine) or not P.Text(theirs) or mine~=theirs or (mine~="Alliance" and mine~="Horde") then return end
    local guid=C.Call(UnitGUID,unit);local name=C.UnitName(unit)
    if not guidOK(guid) or not textOK(name,70,100) or P.Identity(name)==B.me then return end
    return {name=name,guid=guid,faction=mine,guild=A.scope}
end
function A.Nominate(candidate,note,exceptional)
    local remaining=A.NominationRemaining()
    if remaining>0 then return nil,"Your next nomination is available in "..math.ceil(remaining/3600).." hours." end
    for _,r in pairs(A.records or {}) do
        if not r.deleted and not r.approval and P.Identity(r.entry.author)==B.me then return nil,"Your previous nomination is still awaiting review." end
    end
    if not tableOK(candidate) or candidate.guild~=A.scope then return nil,"Use a same-faction player target in the outdoor world first." end
    if exceptional~=true then return nil,"Confirm that this was exceptional help beyond ordinary grouping or questing." end
    note=G.Clean(note,160,640);if #note<12 then return nil,"Describe the specific deed that earned this honor." end
    for _,r in pairs(A.records or {}) do
        if not r.deleted and (r.entry.guid==candidate.guid or P.Identity(r.entry.name)==P.Identity(candidate.name)) then
            return nil,"This player already has a nomination or an honor in your guild's book."
        end
    end
    return A.New("N",nil,candidate,note)
end
function A.NominationHours()
    local policy=A.store and A.store.policy
    return policy and policy.by==B.GrudgePermissions.leader and policy.hours or 48
end
function A.NominationRemaining()
    local latest=0
    for _,e in ipairs(A.log or {}) do if e.kind=="N" and P.Identity(e.author)==B.me then latest=math.max(latest,e.at) end end
    return math.max(0,latest+A.NominationHours()*3600-C.Now())
end
function A.SetNominationHours(hours)
    if not A.Active() or not B.GrudgePermissions.IsMaster() then return false,"Only the Guild Master can change the nomination interval." end
    if not integer(hours,1,720) then return false,"Choose an interval from 1 to 720 hours." end
    local old=A.store.policy
    A.store.policy={by=B.me,at=math.floor(C.Now()),serial=(old and old.serial or 0)+1,hours=hours}
    A.policyDue=0;A.Refresh();return true
end
function A.Approve(id)
    local r=A.records and A.records[id]
    if not r or r.deleted or r.approval then return nil,"That nomination is no longer awaiting approval." end
    if not A.CanApprove() then return nil,"Guild book Edit permission is required to approve an ally." end
    return A.New("A",id)
end
function A.Remove(id)
    local r=A.records and A.records[id]
    if not r or r.deleted or not A.CanRemove(r) then return nil,"Only the nominator or a guildmate with Delete permission can remove this record." end
    return A.New("D",id)
end
function A.List(pending,query)
    local list={};query=G.Clean(query or "",70,100):lower()
    for _,r in pairs(A.records or {}) do
        if not r.deleted and (not r.approval)==(pending==true) and (query=="" or r.entry.name:lower():find(query,1,true)) then list[#list+1]=r end
    end
    table.sort(list,function(a,b) return a.entry.name<b.entry.name or a.entry.name==b.entry.name and a.entry.id<b.entry.id end)
    return list
end
function A.ObserveUnit(unit)
    if not A.Active() or not B.db.allyPopups or B.db.muteBeacons or not C.IsOutdoor() then return end
    local p=A.ReadUnit(unit);if not p then return end
    local r=A.people and A.people[p.guid]
    if not r or r.entry.faction~=p.faction or B.db.allyHidden[P.Identity(r.entry.name)] then return end
    local now=GetTime()
    if A.seen[p.guid] and now-A.seen[p.guid]<B.db.allyCooldown or A.lastPopup and now-A.lastPopup<10 then return end
    if B.AllyUI and B.AllyUI.Notify(r) then A.seen[p.guid]=now;A.lastPopup=now end
end
