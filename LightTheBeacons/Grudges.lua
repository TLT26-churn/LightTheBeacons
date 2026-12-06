local _,B=...
local P,C=B.Protocol,B.Client
local G={prefix="LTBGR1",cleanupAge=90*86400,pageSize=4};B.Grudges=G
local deathBatch={}
G.defaultPhrases={incurred="Grudge recorded.",sighted="Known enemy sighted.",avenged="Grudge avenged."}
G.phrases={
    incurred={"A debt is entered. Let stone remember.","Ink the wrong. Name the debtor.","Another wrong. Another reckoning.","The ledger grows.","Set this grievance down in iron and ink."},
    sighted={"A debtor stands before us.","That name is known.","The debt remains unpaid.","An oathbreaker approaches.","The book remembers this one."},
    avenged={"The debt is paid.","Strike the line.","One wrong answered.","Cross it out—but never forget it."},
}
local function plainTable(t) return P.Plain(t) and type(t)=="table" end
local function integer(n,lo,hi) return P.Number(n,lo,hi) and n%1==0 end
local function idOK(s) return P.Text(s,68) and s:match("^[%w%.%-]+$")~=nil end
local function syncID(s) return idOK(s) or P.Text(s,70) and (s:sub(1,2)=="r." or s:sub(1,2)=="x.") and idOK(s:sub(3)) end
local function nonceOK(s) return P.Text(s,28) and s:match("^[%d%.]+$")~=nil end
function G.Hash(s)
    local h=5381;for i=1,#s do h=(h*33+s:byte(i))%2147483647 end
    return string.format("%08x",h)
end
-- All fields are plain single-line UTF-8. Pipes and WoW formatting never survive.
function G.Clean(s,chars,bytes)
    local value=P.Message(s,false,chars or 160)
    if #value>(bytes or 640) then
        local stop=bytes or 640
        while stop>0 and value:byte(stop+1)>=128 and value:byte(stop+1)<=191 do stop=stop-1 end
        value=value:sub(1,stop)
    end
    return value
end
local function nameOK(s) return P.Text(s,100) and s==G.Clean(s,70,100) and P.Identity(s) end
local function optional(s,max) return s=="" or P.Text(s,max) end
local function guidOK(s) return s=="" or P.Text(s,80) and s:match("^Player%-%x+%-%x+$")~=nil end
local function fields(s)
    local f={};for part in (s.."|"):gmatch("(.-)|") do f[#f+1]=part end;return f
end
function G.Encode(e)
    return table.concat({"1",e.kind,e.id,e.author,tostring(e.at),e.target or "",e.enemy or "",e.guid or "",e.where or "",e.note or "",e.evidence or "manual",e.guild},"|")
end
function G.Parse(raw,now)
    if not P.Plain(raw) or type(raw)~="string" or #raw>1500 or raw:find("%c") then return end
    local f=fields(raw);if #f~=12 or f[1]~="1" or f[12]~=G.scope or not P.Text(f[12],100) then return end
    if f[2]=="R" or f[2]=="X" then return B.LedgerCredits.Parse(f,now) end
    local e={kind=f[2],id=f[3],author=f[4],at=tonumber(f[5]),target=f[6],enemy=f[7],guid=f[8],where=f[9],note=f[10],evidence=f[11],guild=f[12]}
    if not nameOK(e.author) or not idOK(e.id) or not integer(e.at,0,now+60)
        or e.id:sub(1,9)~=G.Hash(P.Identity(e.author)).."." then return end
    if not optional(e.where,100) or e.where~=G.Clean(e.where,70,100) or not guidOK(e.guid) then return end
    if e.kind=="I" then
        if e.target~="" or not nameOK(e.enemy) or not P.Text(e.note,640) or e.note~=G.Clean(e.note)
            or (e.evidence~="manual" and e.evidence~="pvp") then return end
    elseif e.kind=="V" then
        if not idOK(e.target) or e.enemy~="" or e.note~="" or (e.evidence~="manual" and e.evidence~="kill")
            or e.evidence=="kill" and e.guid=="" then return end
    elseif e.kind=="D" then
        if not idOK(e.target) or e.enemy~="" or e.guid~="" or e.note~="" or e.where~="" or e.evidence~="manual" then return end
    elseif e.kind=="U" then
        if not idOK(e.target) or e.enemy~="" or e.guid~="" or e.where~="" or e.evidence~="manual"
            or not P.Text(e.note,640) or e.note~=G.Clean(e.note) then return end
    elseif e.kind=="L" then
        if not idOK(e.target) or e.enemy~="" or e.guid~="" or e.where~="" or e.evidence~="manual"
            or not e.note:match("^%d+$") or not integer(tonumber(e.note),1,1000) then return end
    else return end
    return e
end
function G.Active() return G.store and G.options.enabled and P.Text(B.me) and P.Text(B.name,100) and not B.guildPending and B.guild and B.guild~="" and IsInGuild and IsInGuild() end
function G.Initialize()
    B.db.grudgeOptions=plainTable(B.db.grudgeOptions) and B.db.grudgeOptions or {}
    B.db.grudgeSightings=plainTable(B.db.grudgeSightings) and B.db.grudgeSightings or {}
    G.options=B.db.grudgeOptions
    for k,v in pairs({enabled=true,autoRecord=true,autoAvenge=true,sightingAlerts=true,sightingSound=true,notices=true}) do
        if type(G.options[k])~="boolean" then G.options[k]=v end
    end
    if not P.Number(G.options.sightingSoundCooldown,0,120) then G.options.sightingSoundCooldown=10 end
    local pos=G.options.popupPosition
    if not plainTable(pos) or not P.Number(pos.x,0,1) or not P.Number(pos.y,0,1) then G.options.popupPosition=nil end
    -- Older builds silently saved confirmed deaths. Introduce the requested
    -- confirmation flow without re-enabling a previously disabled death option.
    if G.options.deathMode~="prompt" and G.options.deathMode~="auto" and G.options.deathMode~="off" then
        G.options.deathMode=G.options.autoRecord and "prompt" or "off"
    end
    G.options.hidden=plainTable(G.options.hidden) and G.options.hidden or {}
    G.options.phrases=plainTable(G.options.phrases) and G.options.phrases or {}
    G.GuildChanged()
end
local function resetSession()
    G.queue={};G.queued={};G.pending={};G.budgets={};G.offers={};G.served={};G.sightings={};G.seenAlert={};G.killSeen={};G.creditPeers={}
    G.observedNames={};G.lastSightingSound=nil
    G.request=nil;G.offerDue=nil;G.nextQuery=GetTime()+7;G.lastTick=nil;G.deathActive=nil;G.deathSerial=(G.deathSerial or 0)+1
    G.nextSend=nil;G.retryDelay=nil;G.sendError=nil
    G.pendingDeath=nil
    C.ClearAttackers()
    if B.DeathUI then B.DeathUI.Reset() end
end
function G.GuildChanged()
    if not B.db or not G.options or not B.guild then return end
    if B.guild=="" then
        -- An absent roster is not proof of a different guild. Hide the book
        -- and discard session traffic without erasing the last saved ledger.
        -- A confirmed different guild ID still replaces the cache below.
        G.store=nil;G.scope=nil;resetSession();G.Rebuild()
        G.status="Join a guild to open its shared book."
        if B.GrudgeUI then B.GrudgeUI.Reset() end
        return
    end
    local old=B.db.grudges
    if not plainTable(old) or old.guild~=B.guild or old.version~=1 then old={version=1,guild=B.guild,events={},outbox={}} end
    if G.store==old and G.scope==B.guild then return end
    G.scope=B.guild;G.store=old;B.db.grudges=old
    B.LedgerCredits.Initialize(old)
    if not integer(old.sequence,0,1000000000) then old.sequence=0 end
    old.events=plainTable(old.events) and old.events or {};old.outbox=plainTable(old.outbox) and old.outbox or {}
    local clean={}
    -- Reloaded saves are validated just like received records.
    for id,e in pairs(old.events) do
        if plainTable(e) and P.Text(e.kind,1) and P.Text(e.author,100) and integer(e.at,0,C.Now()+60) and idOK(e.id) then
            local ok,raw=pcall(G.Encode,e);local parsed=ok and G.Parse(raw,C.Now())
            if parsed and parsed.kind~="R" and parsed.kind~="X" and parsed.id==id then clean[id]=parsed end
        end
    end
    old.events=clean;for id in pairs(old.outbox) do if not clean[id] or P.Identity(clean[id].author)~=B.me then old.outbox[id]=nil end end
    local access=B.GrudgePermissions
    for _,receipts in ipairs({access.store.accepted,access.store.authored}) do for id in pairs(receipts) do if not clean[id] then receipts[id]=nil end end end
    if access.migrateWithdrawals then
        -- Preserve owner withdrawals already trusted by an older installed
        -- version. New network history must pass author/moderator verification.
        for id,e in pairs(clean) do
            local original=clean[e.target]
            if e.kind=="D" and original and original.kind=="I" and P.Identity(e.author)==P.Identity(original.author) then
                access.store.authored[id]=G.Hash(G.Encode(e))
            end
        end
        access.migrateWithdrawals=nil
    end
    local savedSightings=plainTable(B.db.grudgeSightings[B.guild]) and B.db.grudgeSightings[B.guild] or {}
    local sightings={}
    for key,seen in pairs(savedSightings) do
        if P.Text(key,100) and plainTable(seen) and P.Text(seen.where,100) and
            integer(seen.at,0,C.Now()+60) then
            sightings[key]={where=G.Clean(seen.where,70,100),at=seen.at}
        end
    end
    B.db.grudgeSightings[B.guild]=sightings
    resetSession();G.sightings=sightings
    -- Preserve every valid saved record, regardless of age or ledger size.
    G.Rebuild()
    G.status=B.guild=="" and "Join a guild to open its shared book." or "Waiting for guild sync."
    if B.GrudgeUI then B.GrudgeUI.Reset() end
end
function G.Rebuild()
    local log={};for _,e in pairs(G.store and G.store.events or {}) do log[#log+1]=e end
    table.sort(log,function(a,b) if a.at~=b.at then return a.at<b.at end;return a.id<b.id end)
    local entries,deleted={},{}
    for _,e in ipairs(log) do if e.kind=="I" then entries[e.id]={entry=e} end end
    for _,e in ipairs(log) do
        local r=entries[e.target]
        if r and e.at>=r.entry.at and (e.kind=="D" or e.kind=="U") and B.GrudgePermissions.Authorized(e,r) then
            if e.kind=="D" then deleted[e.target]=true else r.revision=e end
        end
        if e.kind=="L" and r and not r.level and e.at>=r.entry.at and e.at<=r.entry.at+5
            and P.Identity(e.author)==P.Identity(r.entry.author) then r.level=tonumber(e.note) end
    end
    for _,e in pairs(G.store and G.store.lifetime or {}) do
        local r=entries[e.target]
        if e.kind=="X" and r and e.where==r.entry.author and e.note==tostring(r.entry.at)..":"..r.entry.guid then
            deleted[e.target]=true
        end
    end
    local kills={}
    for _,e in ipairs(log) do
        local r=entries[e.target]
        if e.kind=="V" and r and not deleted[e.target] and e.at>=r.entry.at then
            local duplicate=false
            if e.evidence=="kill" then
                for _,at in ipairs(kills[e.guid] or {}) do if math.abs(e.at-at)<=8 then duplicate=true;break end end
                if not duplicate then kills[e.guid]=kills[e.guid] or {};table.insert(kills[e.guid],e.at) end
            end
            if not duplicate and not r.seal and (e.guid=="" or r.entry.guid=="" or e.guid==r.entry.guid) then r.seal=e end
        end
    end
    local people={}
    for id,r in pairs(entries) do if not deleted[id] then
        local key=P.Identity(r.entry.enemy);local person=people[key]
        if not person then person={key=key,name=r.entry.enemy,debts={},open=0};people[key]=person end
        person.debts[#person.debts+1]=r;if not r.seal then person.open=person.open+1 end
    end end
    for _,p in pairs(people) do
        table.sort(p.debts,function(a,b) if a.entry.at~=b.entry.at then return a.entry.at<b.entry.at end;return a.entry.id<b.entry.id end)
        p.firstAt=p.debts[1] and p.debts[1].entry.at
        p.latestAt=p.debts[#p.debts] and p.debts[#p.debts].entry.at
    end
    G.entries,G.people,G.log=entries,people,log;G.deleted=deleted
    B.LedgerCredits.Capture(entries,log)
    local ids={};for _,e in ipairs(log) do ids[#ids+1]=e.id end;table.sort(ids)
    local approvals={}
    for _,e in ipairs(log) do
        local r=entries[e.target]
        if (e.kind=="U" or e.kind=="D") and r then
            approvals[#approvals+1]=e.id..":"..(B.GrudgePermissions.Authorized(e,r) and "1" or "0")
        end
    end
    G.ids=ids;G.syncIDs={};for _,id in ipairs(ids) do G.syncIDs[#G.syncIDs+1]=id end
    local credits={}
    for id,e in pairs(G.store and G.store.lifetime or {}) do
        G.syncIDs[#G.syncIDs+1]=id;credits[#credits+1]=id..":"..G.Hash(G.Encode(e))
    end
    table.sort(G.syncIDs);table.sort(credits)
    local ledger=table.concat(ids,",")..(#approvals>0 and ("|"..table.concat(approvals,",")) or "")
    G.ledgerDigest=G.Hash(ledger)
    G.digest=G.Hash(ledger..(#credits>0 and ("|credits|"..table.concat(credits,",")) or ""))
end
function G.Contributors(query)
    local people={};query=(query or ""):lower()
    for id,r in pairs(G.entries or {}) do if not G.deleted[id] then
        local e=r.entry;local key=P.Identity(e.author);local p=people[key]
        if not p then p={key=key,name=e.author,count=0,open=0,latestAt=0};people[key]=p end
        p.count=p.count+1;p.open=p.open+(r.seal and 0 or 1);p.latestAt=math.max(p.latestAt,e.at)
    end end
    local list={};for _,p in pairs(people) do if query=="" or p.name:lower():find(query,1,true) then list[#list+1]=p end end
    table.sort(list,function(a,b) return a.count>b.count or a.count==b.count and a.name<b.name end)
    return list
end
function G.List(query,author,sort)
    local out={};query=(query or ""):lower()
    for key,p in pairs(G.people or {}) do if not G.options.hidden[key] and (query=="" or p.name:lower():find(query,1,true)) then
        if author then
            local filtered={key=p.key,name=p.name,debts={},open=0,firstAt=math.huge,latestAt=0}
            for _,r in ipairs(p.debts) do if P.Identity(r.entry.author)==author then
                filtered.debts[#filtered.debts+1]=r;filtered.open=filtered.open+(r.seal and 0 or 1)
                filtered.firstAt=math.min(filtered.firstAt,r.entry.at);filtered.latestAt=math.max(filtered.latestAt,r.entry.at)
            end end
            if #filtered.debts>0 then out[#out+1]=filtered end
        else out[#out+1]=p end
    end end
    table.sort(out,function(a,b)
        if sort=="most" or sort=="fewest" then
            if #a.debts~=#b.debts then return sort=="most" and #a.debts>#b.debts or sort=="fewest" and #a.debts<#b.debts end
            return a.name<b.name
        end
        if sort=="name" then return a.name<b.name end
        if (a.open>0)~=(b.open>0) then return a.open>0 end
        if a.latestAt~=b.latestAt then return (a.latestAt or 0)>(b.latestAt or 0) end
        return a.name<b.name
    end)
    return out
end
-- Compact credits also preserve scores imported from older, age-limited clients.
function G.Leaderboard()
    return B.LedgerCredits.Leaderboard()
end
function G.Phrase(kind,balanced)
    if balanced then return "All grudges avenged." end
    local lines=G.phrases[kind];local chosen=G.options.phrases[kind]
    if integer(chosen,1,#lines) then return lines[chosen] end
    return G.defaultPhrases[kind]
end
function G.Notify(kind,e)
    local r=e.kind=="I" and G.entries[e.id] or G.entries[e.target]
    local enemy=r and r.entry.enemy or e.enemy;local key=enemy and P.Identity(enemy)
    if not key or G.options.hidden[key] then return end
    B.Chat.Grudge(kind,e,enemy,r and r.entry)
    local balanced=kind=="avenged" and G.people[key] and G.people[key].open==0
    local title=G.Phrase(kind,balanced)
    if B.GrudgeUI then B.GrudgeUI.Notify(title,(enemy or "").." - "..e.author,kind) end
end
function G.Merge(e,sender,history,quiet)
    if not G.Active() or e.guild~=G.scope then return false end
    if e.kind=="R" or e.kind=="X" then return B.LedgerCredits.Merge(e,sender,history) end
    if not history and P.Identity(e.author)~=sender then return false end
    if G.store.events[e.id] then
        local existing=G.store.events[e.id]
        if G.Encode(existing)==G.Encode(e) then
            local before=B.GrudgePermissions.store.accepted[e.id];local authored=B.GrudgePermissions.store.authored[e.id]
            B.GrudgePermissions.RecordAuthorization(e,sender,history)
            if before~=B.GrudgePermissions.store.accepted[e.id] or authored~=B.GrudgePermissions.store.authored[e.id] then G.Rebuild();if B.GrudgeUI then B.GrudgeUI.Refresh() end end
        end
        return false
    end
    local previous=G.entries[e.target]
    local wasVisible=previous and not G.deleted[e.target]
    local wasOpen=e.kind=="V" and wasVisible and not previous.seal
    B.GrudgePermissions.RecordAuthorization(e,sender,history)
    G.store.events[e.id]=e;G.Rebuild()
    if not history and not quiet and ((e.kind=="I" and not G.deleted[e.id]) or
        (wasOpen and G.entries[e.target].seal and G.entries[e.target].seal.id==e.id)) then
        G.Notify(e.kind=="I" and "incurred" or "avenged",e)
    end
    if e.kind=="D" and not history and not quiet and wasVisible and G.deleted[e.target] then
        B.Chat.Grudge("withdrawn",e,previous.entry.enemy,previous.entry)
    end
    if e.kind=="U" and not history and not quiet and wasVisible and G.entries[e.target].revision==e then
        B.Chat.Grudge("edited",e,previous.entry.enemy,previous.entry)
    end
    if B.GrudgeUI then B.GrudgeUI.Refresh() end
    return true
end
local function splitUTF8(s,max)
    local out={};while #s>max do
        local cut=max;while cut>0 and s:byte(cut+1)>=128 and s:byte(cut+1)<=191 do cut=cut-1 end
        out[#out+1]=s:sub(1,cut);s=s:sub(cut+1)
    end;out[#out+1]=s;return out
end
function G.Packets(e,nonce,target)
    local parts=splitUTF8(G.Encode(e),128);local packets={}
    for i,part in ipairs(parts) do
        packets[i]=nonce and table.concat({"1","S",nonce,target,e.id,i,#parts,part},"|") or table.concat({"1","E",e.id,i,#parts,part},"|")
        assert(#packets[i]<=250,"Grudge packet too long")
    end
    return packets
end
function G.Queue(msg,done,request,timeout)
    if #G.queue>=256 then return false end
    local item={msg=msg,done=done,request=request,timeout=timeout}
    -- Inventory offers/requests must not sit behind a full history page: older
    -- clients only wait eight seconds for an offer. Data and page-end markers
    -- retain FIFO order, including the final fragment of an outbox entry.
    if msg:match("^1|[BQOW]|") then
        local at=1;while G.queue[at] and G.queue[at].msg:match("^1|[BQOW]|") do at=at+1 end
        table.insert(G.queue,at,item)
    else G.queue[#G.queue+1]=item end
    return true
end
function G.New(kind,enemy,note,target,guid,evidence,where,batch)
    if not G.Active() then return nil,"Enable the shared book and join a guild first." end
    if batch~=deathBatch and (not evidence or evidence=="manual") and G.lastWrite and GetTime()-G.lastWrite<2 then return nil,"Wait two seconds before adding another entry." end
    G.store.sequence=(tonumber(G.store.sequence) or 0)+1
    local at=math.floor(C.Now());local id=G.Hash(B.me).."."..at.."."..B.nonce.."."..G.store.sequence
    local e={kind=kind,id=id,author=B.name,at=at,guild=G.scope,enemy=enemy or "",note=note or "",target=target or "",guid=guid or "",where=where or "",evidence=evidence or "manual"}
    local parsed=G.Parse(G.Encode(e),C.Now())
    if not parsed then return nil,"Use a full player name and a short, plain-text grievance." end
    if not G.Merge(parsed,B.me,false,batch==deathBatch) then return nil,"The entry could not be written." end
    G.store.outbox[id]=true;G.lastWrite=GetTime();G.status="Written. Waiting to share with the guild."
    return parsed
end
function G.Place()
    local p=C.Location();return p and G.Clean(C.Zone(p.map),70,100) or "Unknown location"
end
function G.Inscribe(enemy,note,guid,evidence,where,batch)
    enemy=G.Clean(enemy,70,100);note=G.Clean(note)
    if P.Identity(enemy)==B.me then return nil,"The book records your enemies, not yourself." end
    if B.members[P.Identity(enemy)] then return nil,"This name belongs to your guild." end
    local level=C.EnemyLevelAtRecording(enemy,guid)
    local e,why=G.New("I",enemy,note,nil,guid,evidence,where and G.Clean(where,70,100) or G.Place(),batch)
    -- Keep the base inscription wire format compatible. Optional level metadata
    -- is a separate owner-authored event; old clients still receive the grudge.
    if e and level then G.New("L",nil,tostring(level),e.id,nil,nil,nil,deathBatch) end
    return e,why
end
function G.Avenge(id,guid,evidence)
    local r=G.entries[id]
    if not r or r.seal or G.deleted[id] then return nil,"That debt is already answered or withdrawn." end
    return G.New("V",nil,nil,id,guid,evidence,G.Place())
end
function G.Withdraw(id)
    local r=G.entries[id]
    if not r or G.deleted[id] or not B.GrudgePermissions.CanChange(r,"delete") then return nil,"Only the author or a guildmate with delete permission can delete this entry." end
    return G.New("D",nil,nil,id)
end
function G.Edit(id,note)
    local r=G.entries[id]
    if not r or G.deleted[id] or not B.GrudgePermissions.CanChange(r,"edit") then return nil,"Only the author or a permitted guild rank can edit this entry." end
    note=G.Clean(note)
    if note=="" then return nil,"Write a grievance before saving changes." end
    if note==(r.revision and r.revision.note or r.entry.note) then return nil,"No changes to save." end
    return G.New("U",nil,note,id)
end
function G.SetEnabled(value)
    G.options.enabled=value==true;G.queue={};G.queued={};G.pending={};G.request=nil;G.offerDue=nil
    G.sendError=nil
    G.nextQuery=GetTime()+2;G.status=value and "Waiting for guild sync." or "Sharing paused. The saved book is read-only."
    if not value then G.CancelDeathPrompt();C.ClearAttackers() end
    if B.GrudgeUI then B.GrudgeUI.Refresh() end
end
local function requestPage(peer,cursor)
    local q=G.request;q.peer=peer;q.deadline=nil
    if not G.Queue("1|W|"..q.nonce.."|"..G.Hash(peer).."|"..(cursor or ""),nil,q,150) then
        G.request=nil;G.nextQuery=GetTime()+15
    end
end
function G.Sync()
    if not G.Active() or G.request then return end
    if #G.queue>254 then return end
    local nonce=tostring(math.floor(C.Now())).."."..B.nonce
    local q={nonce=nonce,offers={}};G.request=q
    -- Old addons ignore this capability announcement and keep receiving only
    -- the ordinary ledger. Lifetime history never crowds their receive queue.
    G.Queue("1|B|"..G.scope.."|credits1")
    if not G.Queue("1|Q|"..nonce.."|"..G.digest,nil,q,8) then G.request=nil;return end
    G.nextQuery=GetTime()+180
    G.status="Syncing guild records."
end
function G.Receive(msg,sender,channel)
    if not G.Active() or not P.Plain(channel) or channel~="GUILD" or not P.Plain(msg) or type(msg)~="string" or #msg>250 or msg:find("%c") then return end
    local key=P.Identity(sender);if not key or key==B.me or not B.members[key] then return end
    local now=GetTime();local b=G.budgets[key]
    if not b or now-b.at>=10 then b={at=now,count=0};G.budgets[key]=b end
    b.count=b.count+1;if b.count>40 then return end
    local f=fields(msg);if f[1]~="1" then return end
    if f[2]=="B" and #f==4 and f[3]==G.scope and f[4]=="credits1" then G.creditPeers[key]=now+600;return end
    if f[2]=="Q" and #f==4 and nonceOK(f[3]) and f[4]:match("^%x%x%x%x%x%x%x%x$") then
        local supportsCredits=(G.creditPeers[key] or 0)>=now
        local ids=supportsCredits and G.syncIDs or G.ids
        local digest=supportsCredits and G.digest or G.ledgerDigest
        if f[4]~=digest and #ids>0 and (not G.offers[key] or now-G.offers[key]>30) then
            G.offers[key]=now
            G.Queue("1|O|"..f[3].."|"..G.Hash(key).."|"..digest.."|"..#ids)
        end;return
    end
    local q=G.request
    if f[2]=="O" and #f==6 and q and not q.peer and q.nonce==f[3] and f[4]==G.Hash(B.me) and integer(tonumber(f[6]),1,1000000000) then
        q.offers[key]=tonumber(f[6]);return
    end
    if f[2]=="W" and #f==5 and nonceOK(f[3]) and f[4]==G.Hash(B.me) and (f[5]=="" or syncID(f[5])) then
        if G.served[key] and now-G.served[key]<5 then return end
        if #G.queue>16 then return end
        G.served[key]=now
        local ids=(G.creditPeers[key] or 0)>=now and G.syncIDs or G.ids
        local page={};for _,id in ipairs(ids) do if id>f[5] and #page<G.pageSize then page[#page+1]=id end end
        local last=page[#page] or f[5];local more=ids[#ids] and last<ids[#ids]
        for _,id in ipairs(page) do
            local event=G.store.events[id] or G.store.lifetime[id];local record=G.entries[event.target]
            -- Never turn an ignored claim into an approved change by relaying it
            -- from a moderator's client. Only applied/authorized mutations travel.
            local allowed=event.kind~="U" and event.kind~="D" or record and B.GrudgePermissions.Authorized(event,record)
            if event.kind=="X" then allowed=B.LedgerCredits.CanRelay(event) end
            if allowed then for _,packet in ipairs(G.Packets(event,f[3],G.Hash(key))) do G.Queue(packet) end end
        end
        G.Queue("1|Z|"..f[3].."|"..G.Hash(key).."|"..last.."|"..(more and "1" or "0"));return
    end
    if f[2]=="Z" and #f==6 and q and q.peer==key and q.nonce==f[3] and f[4]==G.Hash(B.me) and (f[5]=="" or syncID(f[5])) then
        if f[6]=="1" and f[5]~=(q.cursor or "") then q.cursor=f[5];requestPage(key,f[5])
        elseif f[6]=="0" then G.request=nil;G.status="Guild pages received. Listening for further entries." end
        if B.GrudgeUI then B.GrudgeUI.Refresh() end;return
    end
    local id,part,total,chunk,history
    if f[2]=="E" then
        id,part,total,chunk=msg:match("^1|E|([^|]+)|(%d+)|(%d+)|(.*)$")
    elseif f[2]=="S" and q and q.peer==key and q.nonce==f[3] and f[4]==G.Hash(B.me) then
        id,part,total,chunk=msg:match("^1|S|[^|]+|[^|]+|([^|]+)|(%d+)|(%d+)|(.*)$");history=true
    end
    part,total=tonumber(part),tonumber(total)
    if not syncID(id) or not integer(total,1,12) or not integer(part,1,total) or not chunk or #chunk>128 then return end
    -- Keep a slow but progressing history transfer alive. Old peers retain
    -- their existing timeout; smaller outgoing pages fit their receive window.
    if history then q.deadline=now+150 end
    local existing=G.store.events[id]
    if existing then
        local action=existing.kind=="U" and "edit" or existing.kind=="D" and "delete"
        local record=G.entries[existing.target]
        if not action or record and B.GrudgePermissions.Authorized(existing,record)
            or key~=P.Identity(existing.author) and not B.GrudgePermissions.CanVouch(key,action) then return end
    end
    local token=key..":"..(history and q.nonce or "live")..":"..id
    local assembly=G.pending[token]
    if not assembly then
        local count,owned=0,0;for _,a in pairs(G.pending) do count=count+1;if a.sender==key then owned=owned+1 end end
        if count>=64 or owned>=16 then return end
        assembly={sender=key,total=total,parts={},at=now};G.pending[token]=assembly
    end
    if assembly.total~=total or assembly.parts[part] and assembly.parts[part]~=chunk then G.pending[token]=nil;return end
    assembly.parts[part]=chunk
    for i=1,total do if not assembly.parts[i] then return end end
    G.pending[token]=nil
    local e=G.Parse(table.concat(assembly.parts),C.Now())
    if e and e.id==id then G.Merge(e,key,history) end
end
function G.Tick()
    if not G.store then return end
    B.GrudgePermissions.Tick()
    local now=GetTime()
    if G.lastTick and now-G.lastTick<.25 then return end;G.lastTick=now
    for token,a in pairs(G.pending) do if now-a.at>150 then G.pending[token]=nil end end
    for key,b in pairs(G.budgets) do if now-b.at>30 then G.budgets[key]=nil end end
    if not G.Active() then return end
    if not G.lastPrune or now-G.lastPrune>60 then
        G.lastPrune=now
        for key in pairs(G.sightings) do if not G.people[key] then G.sightings[key]=nil end end
    end
    if not G.request and now>=(G.nextQuery or 0) then G.Sync() end
    local q=G.request
    if q and q.deadline and now>=q.deadline then
        local peer,count,authority=nil,-1,-1
        if not q.peer then for k,n in pairs(q.offers) do
            local score=(B.GrudgePermissions.CanVouch(k,"edit") and 1 or 0)+(B.GrudgePermissions.CanVouch(k,"delete") and 1 or 0)
            for _,event in ipairs(G.log) do
                local record=G.entries[event.target]
                if (event.kind=="U" or event.kind=="D") and record and not B.GrudgePermissions.Authorized(event,record)
                    and P.Identity(event.author)==k then score=score+1;break end
            end
            if score>authority or score==authority and (n>count or n==count and k<(peer or k)) then peer,count,authority=k,n,score end
        end end
        if peer then requestPage(peer)
        else G.request=nil;G.status=q.peer and "A page was delayed. Sync will retry." or "Listening for guild pages." end
    end
    if #G.queue<16 then for id in pairs(G.store.outbox) do
        if not G.queued[id] and G.store.events[id] then
            G.queued[id]=true;local packets=G.Packets(G.store.events[id])
            for i,packet in ipairs(packets) do G.Queue(packet,i==#packets and id or nil) end
            break
        end
    end end
    if #G.queue>0 and now>=(G.nextSend or 0) then
        G.lastSend=now;local item=G.queue[1]
        local ok,why=C.Send(item.msg,G.prefix)
        if ok then
            table.remove(G.queue,1)
            G.nextSend=now+1.25;G.retryDelay=nil;G.sendError=nil
            if item.request and item.request==G.request then item.request.deadline=now+item.timeout end
            if item.done then G.store.outbox[item.done]=nil;G.queued[item.done]=nil end
            G.status=G.request and "Waiting for guild pages." or "Guild messages sent. Listening for guild pages."
        else
            -- Failed sends never consume the queued packet or saved outbox.
            -- Leave the game's token bucket time to refill instead of retrying
            -- twice a second. Continued refusal backs off to one try a minute.
            G.retryDelay=math.min(60,(G.retryDelay or 2.5)*2)
            G.nextSend=now+G.retryDelay;G.sendError=why or "Guild messaging is unavailable."
        end
    end
    if #G.queue>0 then
        if G.sendError then
            G.status=G.sendError.." "..#G.queue.." pending; retry in "..math.max(0,math.ceil((G.nextSend or now)-now)).."s."
        else G.status="Sharing guild records: "..#G.queue.." messages pending." end
    end
end
function G.CancelDeathPrompt()
    G.pendingDeath=nil
    if B.DeathUI then B.DeathUI.RemoveGrudge() end
end
function G.InscribeDeathSelection(draft)
    if not draft or draft~=G.pendingDeath or not draft.handled or draft.scope~=G.scope or not G.Active()
        or G.options.deathMode=="off" or not C.IsOutdoor() then return 0,"This death is no longer available." end
    local chosen={}
    for _,entry in ipairs(draft.attackers or {}) do
        if draft.selected[entry.key] and not draft.saved[entry.key] then chosen[#chosen+1]=entry end
    end
    if #chosen==0 then return 0,"Select at least one attacker." end
    for _,entry in ipairs(chosen) do
        if entry.key==B.me or B.members[entry.key] then return 0,"A selected name now belongs to your guild. Deselect it before saving." end
    end
    local count,recorded=0,{}
    for _,entry in ipairs(chosen) do
        local note=(entry.killingBlow and "Killed me in " or "Attacked me before my death in ")..draft.where.."."
        local saved,why=G.Inscribe(entry.name,note,entry.guid,entry.killingBlow and "pvp" or "manual",draft.where,deathBatch)
        if not saved then B.Chat.GrudgeBatch(recorded);return count,why end
        recorded[#recorded+1]=saved
        draft.saved[entry.key]=saved.id;draft.selected[entry.key]=false;count=count+1
    end
    B.Chat.GrudgeBatch(recorded);return count
end
function G.SetDeathMode(mode)
    if mode~="prompt" and mode~="auto" and mode~="off" then return end
    G.options.deathMode=mode;G.options.autoRecord=mode~="off"
    if mode=="off" then C.ClearAttackers() end
    G.CancelDeathPrompt()
end
function G.OnDeath()
    if G.deathActive or not G.Active() or G.options.deathMode=="off" or not C.IsOutdoor() then return end
    G.deathActive=true
    G.deathSerial=(G.deathSerial or 0)+1;local serial,scope=G.deathSerial,G.scope
    local draft={serial=serial,scope=scope,at=GetTime(),where=G.Place(),enemy="",guid="",evidence="manual",selected={},saved={}}
    G.pendingDeath=draft
    local function attempt(fallback,finished)
        local dead=C.Call(UnitIsDeadOrGhost,"player")
        if G.pendingDeath~=draft or serial~=G.deathSerial or scope~=G.scope
            or not G.Active() or G.options.deathMode=="off" or not C.IsOutdoor()
            or not P.Plain(dead) or dead~=true then return end
        local confirmed,evidence=C.ConfirmedDeath()
        local incoming=C.DeathAttackers(draft.at,confirmed and evidence or nil)
        if not C.DeathHasPvP(confirmed,incoming) then
            if finished then G.CancelDeathPrompt() end
            return
        end
        local incomingByGUID={};for _,entry in ipairs(incoming) do incomingByGUID[entry.guid]=entry end
        local list,seen,newNames={}, {},0
        -- Keep visible rows in place while the player is clicking. Late recap
        -- results may enrich a row or append an unchecked one, never reorder it.
        for _,old in ipairs(draft.attackers or {}) do
            local entry=incomingByGUID[old.guid] or old;entry.key=old.key;entry.name=old.name
            list[#list+1]=entry;seen[entry.guid]=true
        end
        for _,entry in ipairs(incoming) do
            if not seen[entry.guid] and #list<32 then
                if draft.selected[entry.key]==nil then
                    draft.selected[entry.key]=not draft.handled;newNames=newNames+1
                end
                list[#list+1]=entry;seen[entry.guid]=true
            end
        end
        draft.attackers=list;draft.collecting=not finished
        local first=draft.attackers[1]
        if first then
            draft.enemy=first.name;draft.guid=first.guid;draft.evidence=first.killingBlow and "pvp" or "manual"
            draft.note=(first.killingBlow and "Killed me in " or "Attacked me before my death in ")..draft.where.."."
            if G.options.deathMode=="auto" then
                local lethal;for _,entry in ipairs(list) do if entry.killingBlow then lethal=entry;break end end
                if lethal and not draft.saved[lethal.key] then
                    local entry=G.Inscribe(lethal.name,"Killed me in "..draft.where..".",lethal.guid,"pvp",draft.where)
                    if entry then
                        draft.saved[lethal.key]=entry.id;draft.selected[lethal.key]=false
                    end
                end
            end
        elseif not fallback then return end
        if fallback or first then
            if draft.handled and newNames>0 then B.DeathUI.message="Recap updated. New names are unchecked." end
            draft.handled=true;draft.note=draft.note or "PvP death in "..draft.where.."."
            local remaining=0;for _,entry in ipairs(draft.attackers) do if not draft.saved[entry.key] then remaining=remaining+1 end end
            if #draft.attackers>0 and remaining==0 and not B.DeathUI.draft then B.DeathUI.RemoveGrudge()
            else B.GrudgeUI.PromptDeath(draft) end
        end
    end
    if C_Timer then
        C_Timer.After(.7,function() attempt(false) end)
        C_Timer.After(1.8,function() attempt(false) end)
        C_Timer.After(3.2,function() attempt(true,false) end)
        C_Timer.After(5.5,function() attempt(true,true) end)
    else attempt(true,true) end
end
-- Some Forever recaps expose only a given name. Preserve that readable label
-- but match subsequent sightings/kills by the stored player GUID as well.
function G.PersonFor(name,guid)
    if guidOK(guid) and guid~="" then
        for _,record in ipairs(G.log or {}) do
            local person=record.kind=="I" and record.guid==guid and G.people[P.Identity(record.enemy)]
            local debt=person and G.entries[record.id]
            if debt and not debt.seal and not G.deleted[record.id] then return person,P.Identity(record.enemy) end
        end
    end
    local key=P.Identity(name);local person=key and G.people[key]
    for _,debt in ipairs(person and person.debts or {}) do
        if not debt.seal and (debt.entry.guid=="" or debt.entry.guid==guid) then return person,key end
    end
end
-- Forever supplies PARTY_KILL directly with attacker and victim GUIDs. It is
-- independent of the legacy combat-log reader, which may be unavailable.
function G.PartyKill(attacker,victim,name)
    if not G.Active() or not G.options.autoAvenge or not C.IsOutdoor() then return end
    local me=C.Call(UnitGUID,"player")
    if not P.Text(me) or not P.Text(attacker) or attacker~=me or not guidOK(victim) or victim=="" or victim==me then return end
    local now=GetTime();local old=G.killSeen[victim]
    if old and now-old<=8 then return end
    local person=G.PersonFor(nil,victim)
    if not person then
        local seen=G.observedNames[victim]
        name=nameOK(name) and name or seen and now-seen.at<=600 and seen.name or C.PlayerNameFromGUID(victim)
        person=nameOK(name) and G.PersonFor(name,victim)
    end
    for _,r in ipairs(person and person.debts or {}) do
        if not r.seal and (r.entry.guid=="" or r.entry.guid==victim) then
            local event=G.Avenge(r.entry.id,victim,"kill")
            if event then
                for id,at in pairs(G.killSeen) do if now-at>60 then G.killSeen[id]=nil end end
                G.killSeen[victim]=now
            end
            return event
        end
    end
end
function G.Combat(e)
    if P.Text(e[2]) and e[2]=="PARTY_KILL" and C.HostilePlayer(e[8],e[10]) then G.PartyKill(e[4],e[8],e[9]) end
end
function G.SightingSound()
    if not G.Active() or not G.options.sightingAlerts or not G.options.sightingSound or B.db.muteBeacons then return end
    local now=GetTime()
    if G.lastSightingSound and now-G.lastSightingSound<G.options.sightingSoundCooldown then return end
    local success,handle=C.PlayAlertSound(567397,8959) -- Native RaidWarning; no recording bundled.
    if success then
        G.lastSightingSound=now
        B.soundHandles=B.soundHandles or {}
        for id,expiry in pairs(B.soundHandles) do if expiry<=now then B.soundHandles[id]=nil end end
        if P.Number(handle,0,2147483647) then B.soundHandles[handle]=now+5 end
    end
end
function G.ObserveUnit(unit)
    if not G.Active() then return end
    local player,attack=C.Call(UnitIsPlayer,unit),C.Call(UnitCanAttack,"player",unit)
    if not P.Plain(player) or not P.Plain(attack) or player~=true or attack~=true then return end
    local name=C.UnitName(unit);local guid=C.Call(UnitGUID,unit)
    if not P.Plain(guid) then guid=nil end
    local person,key=G.PersonFor(name,guid)
    if not person or person.open==0 then return end
    if not P.Text(name,100) then name=person.name end
    if guidOK(guid) and guid~="" then
        local count,oldest=0,nil
        for id,seen in pairs(G.observedNames) do
            if GetTime()-seen.at>600 then G.observedNames[id]=nil
            else count=count+1;if not oldest or seen.at<G.observedNames[oldest].at then oldest=id end end
        end
        if count>=64 and not G.observedNames[guid] then G.observedNames[oldest]=nil end
        G.observedNames[guid]={name=name,at=GetTime()}
    end
    if G.options.hidden[key] then return end
    G.sightings[key]={where=G.Place(),at=C.Now()}
    if G.options.sightingAlerts and (not G.seenAlert[key] or GetTime()-G.seenAlert[key]>60) then
        G.seenAlert[key]=GetTime()
        G.SightingSound()
        B.Chat.Sighted(name,G.sightings[key].where,person.open)
        if B.GrudgeUI then B.GrudgeUI.Notify(G.Phrase("sighted"),name.." - "..person.open.." debts unpaid","sighted") end
    end
    if B.GrudgeUI then B.GrudgeUI.Refresh() end
end
