local _,B=...
local A,C,P,G=B.Allies,B.Client,B.Protocol,B.Grudges
local function nonceOK(s) return P.Text(s,28) and s:match("^[%d%.]+$") end
local function idOK(s) return P.Text(s,68) and s:match("^[%w%.%-]+$") end
function A.ResetSync()
    A.queue={};A.queued={};A.pending={};A.budgets={};A.offers={};A.served={};A.seen={}
    A.request=nil;A.lastWrite=nil;A.lastPopup=nil;A.nextQuery=GetTime()+12;A.nextSend=nil;A.retry=nil;A.policyDue=0
end
function A.Queue(msg,done,request)
    if #msg>250 or #A.queue>=256 then return false end
    local q={msg=msg,done=done,request=request}
    if msg:match("^1|[QOWP]|") then
        local i=1;while A.queue[i] and A.queue[i].msg:match("^1|[QOWP]|") do i=i+1 end
        table.insert(A.queue,i,q)
    else A.queue[#A.queue+1]=q end
    return true
end
function A.Packets(e,nonce,target)
    local raw=A.Encode(e);local parts={}
    while #raw>100 do
        local n=100;while n>0 and raw:byte(n+1)>=128 and raw:byte(n+1)<=191 do n=n-1 end
        parts[#parts+1]=raw:sub(1,n);raw=raw:sub(n+1)
    end
    parts[#parts+1]=raw;local out={}
    for i,s in ipairs(parts) do
        out[i]=nonce and table.concat({"1","S",nonce,target,e.id,i,#parts,s},"|") or table.concat({"1","E",e.id,i,#parts,s},"|")
    end
    return out
end
local function relayIDs()
    local ids={};for id,e in pairs(A.store.events) do if A.CanRelay(e) then ids[#ids+1]=id end end
    table.sort(ids);return ids
end
local function ask(peer,cursor)
    local q=A.request;q.peer=peer;q.deadline=nil
    if not A.Queue("1|W|"..q.nonce.."|"..G.Hash(peer).."|"..(cursor or ""),nil,q) then A.request=nil end
end
function A.Sync()
    if not A.Active() or A.request then return end
    local q={nonce=math.floor(C.Now()).."."..B.nonce,offers={}};A.request=q
    if not A.Queue("1|Q|"..A.scope.."|"..q.nonce.."|"..A.digest,nil,q) then A.request=nil;return end
    A.nextQuery=GetTime()+180;A.status="Requesting guild allies."
end
function A.Receive(msg,sender,channel)
    if not A.Active() or not P.Plain(channel) or channel~="GUILD" or not P.Plain(msg) or type(msg)~="string" or #msg>250 or msg:find("%c") then return end
    local key=P.Identity(sender);if not key or key==B.me or not B.members[key] then return end
    local now=GetTime();local budget=A.budgets[key]
    if not budget or now-budget.at>=10 then budget={at=now,n=0};A.budgets[key]=budget end
    budget.n=budget.n+1;if budget.n>40 then return end
    local f={};for s in (msg.."|"):gmatch("(.-)|") do f[#f+1]=s end
    if f[1]~="1" then return end
    if f[2]=="P" and #f==7 then
        local at,serial,hours=tonumber(f[4]),tonumber(f[5]),tonumber(f[6])
        if f[3]~=A.scope or f[7]~="hours" or not B.GrudgePermissions.IsMaster(key)
            or not P.Number(at,0,C.Now()+60) or at%1~=0 or not P.Number(serial,1,1e9) or serial%1~=0
            or not P.Number(hours,1,720) or hours%1~=0 then return end
        local old=A.store.policy
        if not old or old.by~=key or at>old.at or at==old.at and serial>old.serial then A.store.policy={by=key,at=at,serial=serial,hours=hours};A.Refresh() end
        return
    end
    if f[2]=="Q" and #f==5 and f[3]==A.scope and nonceOK(f[4]) then
        if B.GrudgePermissions.IsMaster() then A.policyDue=0 end
        if f[5]~=A.digest and (not A.offers[key] or now-A.offers[key]>=30) then
            local ids=relayIDs();if #ids>0 then A.offers[key]=now;A.Queue("1|O|"..f[4].."|"..G.Hash(key).."|"..#ids) end
        end;return
    end
    local q=A.request
    if f[2]=="O" and #f==5 and q and not q.peer and f[3]==q.nonce and f[4]==G.Hash(B.me) then
        local count=tonumber(f[5]);if P.Number(count,1,10000000) then q.offers[key]=count end;return
    end
    if f[2]=="W" and #f==5 and nonceOK(f[3]) and f[4]==G.Hash(B.me) and (f[5]=="" or idOK(f[5])) then
        if #A.queue>176 then return end
        local token=key..":"..f[3]..":"..f[5]
        if A.served[token] and now-A.served[token]<20 then return end
        A.served[token]=now;local ids=relayIDs();local picked={};local more=false
        for _,id in ipairs(ids) do if id>f[5] then if #picked<4 then picked[#picked+1]=id else more=true;break end end end
        for _,id in ipairs(picked) do for _,packet in ipairs(A.Packets(A.store.events[id],f[3],G.Hash(key))) do A.Queue(packet) end end
        A.Queue("1|T|"..f[3].."|"..G.Hash(key).."|"..(more and picked[#picked] or ""));return
    end
    if f[2]=="T" and #f==5 and q and q.peer==key and f[3]==q.nonce and f[4]==G.Hash(B.me) then
        if f[5]=="" then A.request=nil;A.status="Guild allies synced."
        elseif idOK(f[5]) then ask(key,f[5]) end
        A.Refresh();return
    end
    local id,part,total,chunk,history
    if f[2]=="E" then id,part,total,chunk=msg:match("^1|E|([^|]+)|(%d+)|(%d+)|(.*)$")
    elseif f[2]=="S" and q and q.peer==key and f[3]==q.nonce and f[4]==G.Hash(B.me) then
        id,part,total,chunk=msg:match("^1|S|[^|]+|[^|]+|([^|]+)|(%d+)|(%d+)|(.*)$");history=true;q.deadline=now+180
    end
    part,total=tonumber(part),tonumber(total)
    if not idOK(id) or not P.Number(total,1,16) or total%1~=0 or not P.Number(part,1,total) or part%1~=0 or not chunk or #chunk>100 then return end
    local token=key..":"..(history and q.nonce or "live")..":"..id
    local assembly=A.pending[token]
    if not assembly then
        local count,owned=0,0;for _,v in pairs(A.pending) do count=count+1;if v.sender==key then owned=owned+1 end end
        if count>=64 or owned>=8 then return end
        assembly={sender=key,total=total,parts={},at=now};A.pending[token]=assembly
    end
    if assembly.total~=total or assembly.parts[part] and assembly.parts[part]~=chunk then A.pending[token]=nil;return end
    assembly.parts[part]=chunk
    for i=1,total do if not assembly.parts[i] then return end end
    A.pending[token]=nil
    local e=A.Parse(table.concat(assembly.parts));if e and e.id==id then A.Merge(e,key,history) end
end
function A.Tick()
    if B.AllyUI then B.AllyUI.Tick() end
    if not A.Active() then return end
    local now=GetTime();if A.lastTick and now-A.lastTick<.5 then return end;A.lastTick=now
    for key,v in pairs(A.pending) do if now-v.at>180 then A.pending[key]=nil end end
    for key,v in pairs(A.budgets) do if now-v.at>30 then A.budgets[key]=nil end end
    for key,at in pairs(A.served) do if now-at>180 then A.served[key]=nil end end
    for key,at in pairs(A.seen) do if now-at>3600 then A.seen[key]=nil end end
    if B.GrudgePermissions.IsMaster() and now>=(A.policyDue or 0) then
        local p=A.store.policy
        if not p or p.by~=B.me then A.SetNominationHours(48);p=A.store.policy end
        if A.Queue(table.concat({"1","P",A.scope,p.at,p.serial,p.hours,"hours"},"|")) then A.policyDue=now+180 end
    end
    if not A.request and now>=(A.nextQuery or 0) then A.Sync() end
    local q=A.request
    if q and q.deadline and now>=q.deadline then
        local peer,count,priority=nil,0,-1
        if not q.peer then for key,n in pairs(q.offers) do
            local rank=A.CanApprove(key) and 1 or 0
            if rank>priority or rank==priority and (n>count or n==count and key<(peer or key)) then peer,count,priority=key,n,rank end
        end end
        if peer then ask(peer) else A.request=nil;A.status="Listening for guild allies; sync will retry." end
    end
    if #A.queue<16 then for id in pairs(A.store.outbox) do if not A.queued[id] then
        A.queued[id]=true;local packets=A.Packets(A.store.events[id])
        for i,packet in ipairs(packets) do A.Queue(packet,i==#packets and id or nil) end;break
    end end end
    if #A.queue>0 and now>=(A.nextSend or 0) then
        local item=A.queue[1];local ok,why=C.Send(item.msg,A.prefix)
        if ok then
            table.remove(A.queue,1);A.nextSend=now+2;A.retry=nil
            if item.done then A.store.outbox[item.done]=nil;A.queued[item.done]=nil end
            if item.request and item.request==A.request then item.request.deadline=now+(item.request.peer and 180 or 10) end
            A.status=A.request and "Syncing guild allies." or "Listening for guild allies."
        else A.retry=math.min(60,(A.retry or 2.5)*2);A.nextSend=now+A.retry;A.status=why or "Guild sharing will retry." end
    end
end
