local client,check=...
local function copy(t) if type(t)~="table" then return t end;local o={};for k,v in pairs(t) do o[k]=copy(v) end;return o end
local function native(c,attacker,victim)
    c.B.eventFrame.scripts.OnEvent(c.B.eventFrame,"PARTY_KILL",attacker or c.env.UnitGUID("player"),victim)
end
local victim="Player-2-00AA"
local c=client("Example","Avenger");local G=c.B.Grudges
check(c.B.eventFrame.events.PARTY_KILL and not c.env.CombatLogGetCurrentEventInfo and not c.env.C_CombatLog.GetCurrentEventInfo,
    "The native Forever kill event registers without any legacy combat-log reader")
local first=assert(G.Inscribe("Sample Rival","First debt.",victim));c.advance(3)
local second=assert(G.Inscribe("Sample Rival","Second debt.",victim));c.advance(3)
native(c,"Player-1-SomeoneElse",victim)
check(not G.entries[first.id].seal,"A native groupmate kill never credits the local player")
native(c,nil,"Creature-2-00AA")
check(not G.entries[first.id].seal,"Native NPC kills do not resolve grudges")
for _,pair in ipairs({{{secret=true},victim},{c.env.UnitGUID("player"),{secret=true}},{nil,victim}}) do
    if pair[1] then check(pcall(native,c,pair[1],pair[2]) and not G.entries[first.id].seal,"Restricted native identities are ignored safely") end
end
c.s.combatRestricted=true;native(c,nil,victim)
check(G.entries[first.id].seal and G.entries[first.id].seal.evidence=="kill" and G.Leaderboard()[1].count==1,
    "A readable native killing blow resolves the oldest debt even while the legacy log is restricted")
native(c,nil,victim)
c.B.Client.CombatEvent(0,"PARTY_KILL",false,c.env.UnitGUID("player"),c.B.name,0x410,0,victim,"Sample Rival",0x440,0)
check(not G.entries[second.id].seal and G.Leaderboard()[1].count==1,"Native and legacy delivery of the same kill cannot award twice")
c.advance(9);native(c,nil,victim)
check(G.entries[second.id].seal and G.Leaderboard()[1].count==2,"A later distinct native kill resolves the next debt")

local named=client("Example","Avenger");local N=named.B.Grudges
local manual=assert(N.Inscribe("Sample Rival","Name-only entry."))
named.env.GetPlayerInfoByGUID=function(guid) if guid==victim then return "Warrior","WARRIOR","Orc","Orc",2,"Sample","Rival",60 end end
native(named,nil,victim)
check(N.entries[manual.id].seal and N.entries[manual.id].seal.guid==victim,"Native GUID lookup resolves a manual entry with a Forever surname")
named.advance(9);local mismatch=assert(N.Inscribe("Sample Rival","Another identity.","Player-2-00BB"));native(named,nil,victim)
check(not N.entries[mismatch.id].seal,"A matching name cannot override a different recorded player GUID")
local unavailable=client("Example","Avenger");local X=unavailable.B.Grudges
local unknown=assert(X.Inscribe("Sample Rival","Missing lookup."));native(unavailable,nil,victim)
check(not X.entries[unknown.id].seal,"An unresolvable native victim never guesses a matching grudge")
unavailable.env.GetPlayerInfoByGUID=function() return nil,nil,nil,nil,nil,{secret=true},{secret=true} end
check(pcall(native,unavailable,nil,victim) and not X.entries[unknown.id].seal,"Restricted GUID lookup does not fabricate identity")
unavailable.env.UnitGUID=function(unit) return unit=="target" and victim or "Player-1-Example" end
unavailable.env.UnitNameUnmodified=function(unit) return unit=="target" and "Sample" or "Example",unit=="target" and "Rival" or "Avenger" end
unavailable.env.UnitIsPlayer=function() return true end;unavailable.env.UnitCanAttack=function() return true end
X.ObserveUnit("target")
unavailable.env.UnitGUID=function() return "Player-1-Example" end
native(unavailable,nil,victim)
check(X.entries[unknown.id].seal,"A recently observed exact GUID/name match survives losing the target before the kill event")
for _,mode in ipairs({"instance","disabled","autoOff","pendingGuild"}) do
    local blocked=client("Sample","Scribe");local E=blocked.B.Grudges
    local e=assert(E.Inscribe("Example Enemy","No automatic completion here.",victim))
    if mode=="instance" then blocked.s.outdoor=false elseif mode=="disabled" then E.options.enabled=false
    elseif mode=="autoOff" then E.options.autoAvenge=false else blocked.B.guildPending=true end
    native(blocked,nil,victim);check(not E.entries[e.id].seal,"Native kills respect "..mode.." exclusion")
end

-- Historical manual completions now count without changing their evidence or IDs.
local honor=client("Sample","Scribe");local H=honor.B.Grudges
local entry=assert(H.Inscribe("Example Enemy","Honor-system resolution."));honor.advance(3)
local done=assert(H.Avenge(entry.id));local snapshot=copy(honor.B.db)
local restored=client("Sample","Scribe",snapshot,honor.s.time)
check(restored.B.Grudges.Leaderboard()[1].count==1 and restored.B.Grudges.entries[entry.id].seal.evidence=="manual",
    "Existing manual completions earn a point on reload while remaining labeled manual")
restored.B.GrudgeUI.Toggle(true);restored.B.GrudgeUI.Mode("leaderboard")
check(restored.B.GrudgeUI.resolutionRows[1].when:GetText():find("Manual completion",1,true)
    and restored.B.GrudgeUI.leaderSummary:GetText():find("Honor system",1,true),"The book accurately labels honor-system points and manual completions")
check(not H.Avenge(entry.id) and H.Leaderboard()[1].count==1,"Marking an already completed grudge cannot farm a second point")
honor.advance(3);assert(H.Withdraw(entry.id))
check(#H.Leaderboard()==0,"Deletion removes a manual completion's point too")
local peer=client("Other","Reader",nil,honor.s.time)
peer.B.Grudges.Merge(done,honor.B.me,true);peer.B.Grudges.Merge(entry,honor.B.me,true)
check(peer.B.Grudges.Leaderboard()[1].count==1,"Out-of-order shared history includes honor-system manual credit")

local function watcher(saved)
    local w=client("Example","Watcher",saved,nil,nil,nil,true);local W=w.B.Grudges
    if not next(W.people) then assert(W.Inscribe("Sample Rival","Seen near the road."));w.advance(3);assert(W.Inscribe("Training Rival","Seen near the bridge.")) end
    w.env.UnitIsPlayer=function() return true end;w.env.UnitCanAttack=function() return true end
    w.env.UnitNameUnmodified=function(unit) if unit=="target" then return w.s.foe or "Sample","Rival" end;return "Example","Watcher" end
    w.env.UnitGUID=function(unit) if unit=="target" then return w.s.foe=="Training" and "Player-2-00BB" or victim end;return "Player-1-Example" end
    w.s.sounds={};w.s.soundFiles={};return w
end
local w=watcher();local W,U=w.B.Grudges,w.B.GrudgeUI
W.ObserveUnit("target")
check(#w.s.soundFiles==1 and w.s.soundFiles[1][1]==567397 and U.toast:IsShown(),"A sighting plays the native raid-warning file and displays its popup")
W.ObserveUnit("target");check(#w.s.soundFiles==1,"Repeated target observations do not repeat the sighting sound")
w.s.foe="Training";W.ObserveUnit("target")
check(#w.s.soundFiles==1,"The default global sighting cooldown suppresses closely timed different enemies")
w.advance(61);W.ObserveUnit("target");check(#w.s.soundFiles==2,"A later eligible sighting can sound again")
for _,mode in ipairs({"globalMute","soundOff","sightingsOff","hidden","disabled"}) do
    local quiet=watcher();local Q=quiet.B.Grudges
    if mode=="globalMute" then quiet.B.db.muteBeacons=true elseif mode=="soundOff" then Q.options.sightingSound=false
    elseif mode=="sightingsOff" then Q.options.sightingAlerts=false elseif mode=="disabled" then Q.options.enabled=false
    else Q.options.hidden[quiet.B.Protocol.Identity("Sample Rival")]=true end
    Q.ObserveUnit("target");check(#quiet.s.sounds==0,"Sighting sound respects "..mode)
end
local noPopup=watcher();noPopup.B.Grudges.options.notices=false;noPopup.B.db.sound=false
noPopup.B.GrudgeUI.Toggle(true);noPopup.B.Grudges.ObserveUnit("target")
check(#noPopup.s.sounds==1,"Sighting audio works with the book open and independently of beacon horns or popup visibility")
local zero=watcher();zero.B.Settings.settings.sightingSoundCooldown:SetValue(0)
zero.B.Grudges.ObserveUnit("target");zero.s.foe="Training";zero.B.Grudges.ObserveUnit("target")
check(#zero.s.sounds==2,"Players can remove the cross-enemy sound cooldown while retaining same-enemy rate limits")

U.toast.centerX=900;U.toast.centerY=700
U.toast.scripts.OnDragStart(U.toast);check(not U.toast.dragging,"Ordinary clicks do not start dragging a grudge popup")
w.s.shift=true;U.toast.scripts.OnDragStart(U.toast);check(U.toast.dragging,"Shift-drag unlocks an ordinary grudge popup")
w.advance(9);U.toast.scripts.OnUpdate();check(U.toast:IsShown(),"The popup cannot time out in the middle of a drag")
U.toast.scripts.OnDragStop(U.toast);w.s.shift=false;U.toast.scripts.OnClick(U.toast,"LeftButton")
check(W.options.popupPosition.x==900/1440 and W.options.popupPosition.y==.7 and not U.frame:IsShown(),"Dragging saves a normalized position without also opening the book")
local positioned=watcher(copy(w.B.db));positioned.B.GrudgeUI.Create()
check(positioned.B.Grudges.options.popupPosition.x==900/1440 and positioned.B.GrudgeUI.toast.anchor[1]=="CENTER","Popup position survives reload")
U.MovePopup();w.advance(30);U.toast.scripts.OnUpdate()
check(U.toast:IsShown() and U.positioningPopup,"Settings positioning mode remains open until the player finishes")
U.toast.scripts.OnClick(U.toast,"LeftButton")
check(not U.toast:IsShown() and not U.positioningPopup and not U.frame:IsShown(),"Closing positioning mode does not open the book")
W.options.popupPosition=nil;U.RestorePopupPosition()
check(U.toast.anchor[1]=="BOTTOM","Resetting the popup restores the original bottom-center anchor")
local invalid=watcher({grudgeOptions={popupPosition={x=0/0,y=3},sightingSound=false,sightingSoundCooldown=999}})
check(not invalid.B.Grudges.options.popupPosition and invalid.B.Grudges.options.sightingSoundCooldown==10
    and not invalid.B.Grudges.options.sightingSound,"Invalid saved positions/cooldowns reset safely without re-enabling an opted-out sound")
