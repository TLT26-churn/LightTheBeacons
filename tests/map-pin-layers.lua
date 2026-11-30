local client,check=...
local c=client("Example","Watcher");local B,e=c.B,c.env
local map=e.CreateFrame("Frame","WorldMapFrame",e.UIParent);e.WorldMapFrame=map
map.current=947;map.canvas=e.CreateFrame("Frame",nil,map);map.canvas:SetSize(900,600)
map.GetCanvas=function(self) return self.canvas end
map.GetMapID=function(self) return self.current end
map.SetMapID=function(self,id) self.current=id end
-- Representative native ordering: exploration and fog are themselves pins,
-- above the canvas and below group members. These are not map-addon overlays.
local manager={groupLevel=2800}
manager.GetValidFrameLevel=function(self,kind)
    assert(kind=="PIN_FRAME_LEVEL_GROUP_MEMBER");return self.groupLevel
end
map.GetPinFrameLevelsManager=function() return manager end
local exploration=e.CreateFrame("Frame",nil,map.canvas);exploration:SetAllPoints(map.canvas);exploration:SetFrameLevel(2002)
local fog=e.CreateFrame("Frame",nil,map.canvas);fog:SetAllPoints(map.canvas);fog:SetFrameLevel(2006)
local atlas={
    [1452]={name="Winterspring",parentMapID=1414,rect={.5,.7,.1,.3}},
    [1448]={name="Felwood",parentMapID=1414,rect={.3,.5,.2,.5}},
    [1457]={name="Darnassus",parentMapID=1414,rect={.1,.2,.1,.2}},
}
local info,rect=e.C_Map.GetMapInfo,e.C_Map.GetMapRectOnMap
e.C_Map.GetMapInfo=function(id) return atlas[id] or info(id) end
e.C_Map.GetMapRectOnMap=function(id,parent)
    if atlas[id] and parent==1414 then return unpack(atlas[id].rect) end
    return rect(id,parent)
end
local function location(name,id,x)
    B.members[B.Protocol.Identity(name)]=true
    B.Receive(string.format("1|L|%d|%d|%.5f|.45",c.s.time,id,x),name,"GUILD")
end
location("Sample Winterguard",1452,.3);location("Example Snowwatch",1452,.7)
location("Sample Forestguard",1448,.4);location("Example Cityguard",1457,.5)
location("Training Scout",1429,.2)
local function selectMap(id,hasOverlays)
    exploration:SetShown(hasOverlays);fog:SetShown(hasOverlays);map:SetMapID(id);B.UI.MapPins()
end
local function visibleCount()
    local count=0
    for _,pin in ipairs(B.UI.locationPins or {}) do
        if pin:IsShown() then
            check(not exploration:IsShown() or pin:GetFrameLevel()>exploration:GetFrameLevel(),
                "Guildmate markers must render above native zone exploration artwork")
            check(not fog:IsShown() or pin:GetFrameLevel()>fog:GetFrameLevel(),
                "Guildmate markers must render above native zone fog")
            count=count+1
        end
    end
    return count
end
selectMap(947,false);check(visibleCount()==5,"All five guild locations are available on the world map")
selectMap(1452,true);check(visibleCount()==2,"Both Winterspring markers survive zone artwork")
selectMap(1448,true);check(visibleCount()==1,"Felwood markers survive the same native overlays")
selectMap(1457,false);check(visibleCount()==1,"City markers still display without zone overlays")
selectMap(1452,true)
local caller="Sample Winterguard"
B.Receive(B.Protocol.Encode({id="winter.1",sent=c.s.time,map=1452,px=.3,py=.45,reason="aid"}),caller,"GUILD")
B.UI.MapPins()
local beacon=B.UI.pins[1]
check(beacon and beacon:IsShown() and beacon:GetFrameLevel()>fog:GetFrameLevel(),
    "Beacon markers also remain above native zone overlays")
check(beacon:GetFrameLevel()>B.UI.locationPins[1]:GetFrameLevel(),
    "A beacon stays above a guildmate marker at the same position")
manager.groupLevel=3100;B.UI.MapPins()
check(beacon:GetFrameLevel()==3101 and B.UI.locationPins[1]:GetFrameLevel()==3100,
    "Refresh follows native frame-level changes instead of caching the first layer")
local replacement=e.CreateFrame("Frame",nil,map);replacement:SetSize(500,400);map.canvas=replacement
selectMap(1452,true)
check(beacon.parent==replacement and B.UI.locationPins[1].parent==replacement and visibleCount()==2,
    "Reparenting to a replacement canvas retains the correct native pin layer")
B.SetPlayerFilter(caller,"hidden",true)
check(not beacon:IsShown() and visibleCount()==1,"Raising layers does not bypass player visibility filters")
map.GetPinFrameLevelsManager=nil;B.UI.MapPins()
check(B.UI.locationPins[1]:GetFrameLevel()==replacement:GetFrameLevel()+14,
    "Maps without a native layer manager keep the existing canvas fallback")
map.GetPinFrameLevelsManager=function() error("unavailable") end
check(pcall(B.UI.MapPins),"An unavailable optional manager cannot break map updates")
map.GetPinFrameLevelsManager=function() return manager end
manager.groupLevel=0/0;B.UI.MapPins()
check(B.UI.locationPins[1]:GetFrameLevel()==replacement:GetFrameLevel()+14,
    "Invalid native layer values fall back safely")
