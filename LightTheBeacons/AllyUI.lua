local _,B=...
local A,C,P,T=B.Allies,B.Client,B.Protocol,B.Theme
local U={page=1,rows={}};B.AllyUI=U
local function notice(text) U.notice=text;U.noticeUntil=GetTime()+12;U.Refresh() end
function U.Reset()
    U.selected=nil;U.candidate=nil;U.page=1;U.composing=nil;U.confirming=nil;U.pending=false
    if U.toast then U.toast:Hide() end
    if U.note then U.note:SetText("");U.exceptional:SetChecked(false) end
    U.Refresh()
end
function U.CreateBook(parent)
    if U.panel then return end
    local W=B.GrudgeUI.Widgets
    local label,button,field=W.bookLabel,W.nativeButton,W.field
    local ink,faded,accent={.15,.11,.075},{.30,.22,.14},{.45,.12,.08}
    local f=CreateFrame("Frame",nil,parent);U.panel=f;f:SetAllPoints(parent)
    label(f,32,28,410,42,30,"title",ink,"CENTER"):SetText("Allies")
    U.summary=label(f,32,72,410,26,12,"body",faded,"CENTER")
    U.honors=button(f,"Honor roll",44,105,184,28,function() U.pending=false;U.page=1;U.selected=nil;U.Refresh() end)
    U.nominations=button(f,"Nominations",236,105,198,28,function() U.pending=true;U.page=1;U.selected=nil;U.Refresh() end)
    for i=1,6 do
        local row=CreateFrame("Button",nil,f);U.rows[i]=row;row:SetPoint("TOPLEFT",40,-146-(i-1)*50);row:SetSize(398,48)
        row.name=label(row,7,2,384,21,16,"body",ink)
        row.by=label(row,7,25,384,18,11,"body",faded)
        row.selected=W.fill(row,0,0,398,47,{.70,.59,.42},.22);row.selected:Hide()
        row:SetScript("OnClick",function() U.selected=row.recordID;U.composing=false;U.confirming=nil;U.Refresh() end)
    end
    U.empty=label(f,60,200,350,150,16,"body",faded,"CENTER")
    U.new=button(f,"Nominate an ally",44,458,184,28,function() U.composing=true;U.confirming=nil;U.Refresh() end)
    button(f,"Ally settings",236,458,198,28,function() B.GrudgeUI.frame:Hide();B.UI.OpenSettingsPage("allies") end)
    U.prev=button(f,"<",100,500,40,26,function() U.page=U.page-1;U.Refresh() end)
    U.pages=label(f,148,506,180,22,12,"body",faded,"CENTER")
    U.next=button(f,">",336,500,40,26,function() U.page=U.page+1;U.Refresh() end)
    U.detail=CreateFrame("Frame",nil,f);U.detail:SetAllPoints(f)
    U.name=label(U.detail,515,38,410,66,25,"title",ink,"CENTER")
    U.title=label(U.detail,515,108,410,46,13,"body",accent,"CENTER")
    U.deed=label(U.detail,530,170,380,120,16,"body",ink)
    U.by=label(U.detail,530,300,380,64,12,"body",faded)
    U.approve=button(U.detail,"Approve honor",530,382,180,30,function()
        local e,why=A.Approve(U.selected);notice(e and "Honor approved. Queued for guild sharing." or why)
    end)
    U.remove=button(U.detail,"Remove",724,382,186,30,function() U.confirming=U.selected;U.Refresh() end)
    U.hide=button(U.detail,"Mute this ally",530,426,180,28,function()
        local r=A.records[U.selected];if not r then return end
        local key=P.Identity(r.entry.name);B.db.allyHidden[key]=not B.db.allyHidden[key] or nil;U.Refresh()
    end)
    U.confirm=label(U.detail,530,466,380,42,12,"body",accent)
    U.accept=button(U.detail,"Confirm removal",530,508,180,26,function()
        local e,why=A.Remove(U.confirming);U.confirming=nil;notice(e and "Record removed. Queued for guild sharing." or why)
    end)
    U.cancel=button(U.detail,"Cancel",724,508,186,26,function() U.confirming=nil;U.Refresh() end)
    U.compose=CreateFrame("Frame",nil,f);U.compose:SetAllPoints(f)
    label(U.compose,515,32,410,44,27,"title",ink,"CENTER"):SetText("An Honor Earned")
    U.help=label(U.compose,530,84,380,94,13,"body",faded)
    U.candidateName=label(U.compose,530,190,380,42,17,"body",ink)
    button(U.compose,"Use same-faction target",530,236,250,28,function()
        U.candidate=A.ReadUnit("target")
        if not U.candidate then notice("Target a readable same-faction player in the outdoor world.") else U.Refresh() end
    end)
    label(U.compose,530,278,380,20,13,"body",accent):SetText("Their exceptional deed")
    U.note=field(U.compose,530,304,380,92,true,160,"Describe what they did to help")
    U.count=label(U.compose,730,400,180,18,11,"body",faded,"RIGHT")
    U.note:HookScript("OnTextChanged",function(self) local _,n=P.Message(self:GetText(),true,160);U.count:SetText(n.." / 160 characters") end)
    U.exceptional=CreateFrame("CheckButton",nil,U.compose,"UICheckButtonTemplate");U.exceptional:SetPoint("TOPLEFT",527,-423);U.exceptional:SetSize(26,26)
    label(U.compose,560,424,350,38,12,"body",ink):SetText("This was exceptional aid beyond ordinary grouping or questing.")
    U.submit=button(U.compose,"Submit nomination",530,478,210,30,function()
        local e,why=A.Nominate(U.candidate,U.note:GetText(),U.exceptional:GetChecked()==true)
        if e then U.pending=true;U.selected=e.id;U.composing=false;U.note:SetText("");U.exceptional:SetChecked(false);U.candidate=nil end
        notice(e and "Nominated. A guild officer must approve the honor." or why)
    end)
    U.limit=label(U.compose,530,514,380,20,11,"body",faded)
    U.note:SetText("");U.Refresh()
end
function U.Refresh()
    if U.permissionRefresh then U.permissionRefresh() end
    if not U.panel then return end
    local visible=B.GrudgeUI.mode=="allies";U.panel:SetShown(visible)
    if not visible then return end
    local list=A.List(U.pending);local pages=math.max(1,math.ceil(#list/6));U.page=math.max(1,math.min(pages,U.page))
    U.summary:SetText(#A.List(false).." honored allies  |  "..#A.List(true).." awaiting approval")
    local selected=A.records and A.records[U.selected]
    if not selected or selected.deleted or (not selected.approval)~=(U.pending==true) then
        selected=list[(U.page-1)*6+1];U.selected=selected and selected.entry.id
    end
    for i,row in ipairs(U.rows) do
        local r=list[(U.page-1)*6+i];row:SetShown(r~=nil);row.recordID=r and r.entry.id;row.selected:SetShown(r and r.entry.id==U.selected or false)
        if r then row.name:SetText(r.entry.name);row.by:SetText((r.approval and "Honored" or "Nominated").." · "..r.entry.author) end
    end
    U.empty:SetShown(#list==0);U.empty:SetText(U.pending and "No nominations awaiting review." or "Remember those who went above and beyond.\n\nNominate a same-faction player who stood with your guild in a moment of need.")
    U.prev:SetEnabled(U.page>1);U.next:SetEnabled(U.page<pages);U.pages:SetText(U.page.." / "..pages)
    U.honors:SetEnabled(U.pending==true);U.nominations:SetEnabled(not U.pending)
    U.detail:SetShown(not U.composing);U.compose:SetShown(U.composing==true)
    U.name:SetText(selected and selected.entry.name or "Our Gratitude, Remembered")
    U.title:SetText(selected and (selected.approval and A.Title() or "Nomination awaiting approval") or "A title earned through exceptional aid")
    U.deed:SetText(selected and selected.entry.note or "Saved a guildmate from enemy players. Held the line so others could escape. Answered a desperate call when nobody else would.")
    U.by:SetText(selected and ("Nominated by "..selected.entry.author.."\n"..B.GrudgeUI.RecordAge(selected.entry.at).." · "..selected.entry.where..
        (selected.approval and ("\nApproved by "..selected.approval.author) or "")) or "Honors are shared only within your guild.")
    U.approve:SetShown(selected and not selected.approval and A.CanApprove() or false);U.approve:SetEnabled(A.Active() and true or false)
    U.remove:SetShown(selected and A.CanRemove(selected) or false);U.remove:SetEnabled(A.Active() and true or false)
    U.hide:SetShown(selected and selected.approval and true or false)
    local hidden=selected and B.db.allyHidden[P.Identity(selected.entry.name)]
    U.hide:SetText(hidden and "Unmute this ally" or "Mute this ally");if U.hide.caption then U.hide.caption:SetText(hidden and "Unmute this ally" or "Mute this ally") end
    local confirm=selected and U.confirming==selected.entry.id and A.CanRemove(selected)
    U.confirm:SetShown(confirm and true or false);U.accept:SetShown(confirm and true or false);U.cancel:SetShown(confirm and true or false)
    U.confirm:SetText("Remove this record from the guild honor roll? The nomination cooldown is not refunded.")
    local enemy=C.Faction()=="H" and "Alliance" or "Horde"
    U.help:SetText("Reserve this title for someone who went above and beyond: saved you from "..enemy..", protected your guildmates, or answered a desperate call. Ordinary questing or grouping does not qualify.")
    U.candidateName:SetText(U.candidate and U.candidate.name or "Choose a same-faction player")
    local remaining=A.NominationRemaining()
    U.limit:SetText(remaining>0 and ("Next nomination in "..math.ceil(remaining/3600).." hours.") or ("One nomination every "..A.NominationHours().." hours; officer approval required."))
    U.submit:SetEnabled(A.Active() and remaining==0 and true or false)
    if B.GrudgeUI.status then B.GrudgeUI.status:SetText(U.noticeUntil and GetTime()<U.noticeUntil and U.notice or A.status or "Guild honor roll") end
end
function U.RestorePosition()
    if not U.toast then return end
    U.toast:ClearAllPoints();local p=B.db.allyPosition
    if p then U.toast:SetPoint("CENTER",UIParent,"BOTTOMLEFT",p.x*UIParent:GetWidth(),p.y*UIParent:GetHeight())
    else U.toast:SetPoint("TOP",UIParent,"TOP",0,-150) end
end
function U.CreateToast()
    if U.toast then return end
    local f=CreateFrame("Button","LightTheBeaconsAllySighting",UIParent,"BackdropTemplate");U.toast=f
    f:SetSize(450,204);f:SetFrameStrata("DIALOG");f:SetClampedToScreen(true);f:SetMovable(true);f:RegisterForDrag("LeftButton");f:RegisterForClicks("LeftButtonUp","RightButtonUp")
    local backdrop={bgFile=B.MediaPaths.FlatBlank,edgeFile=B.MediaPaths["UI-DialogBox-Border"],tile=false,edgeSize=20,insets={left=5,right=5,top=5,bottom=5}}
    T.TrackBackdrop(f,backdrop)
    U.paper=f:CreateTexture(nil,"BACKGROUND");U.paper:SetPoint("TOPLEFT",10,-10);U.paper:SetSize(430,184)
    local info=C_Texture and C.Call(C_Texture.GetAtlasInfo,"QuestBG-Parchment")
    if U.paper.SetAtlas and info and P.Plain(info) then U.paper:SetAtlas("QuestBG-Parchment",false)
    else U.paper:SetTexture("Interface\\QuestFrame\\QuestBG");U.paper:SetTexCoord(0,.586,.02,.655) end
    U.icon=f:CreateTexture(nil,"ARTWORK");U.icon:SetPoint("TOPLEFT",23,-24);U.icon:SetSize(46,54);T.ApplyIcon(U.icon,"crest")
    local label=B.GrudgeUI.Widgets.label
    U.kicker=label(f,85,17,338,16,11,"body",T.colors.gold);U.kicker:SetText("HONORED ALLY SIGHTED")
    U.toastName=label(f,85,36,338,27,20,"body",T.colors.pale)
    U.toastTitle=label(f,85,64,338,31,12,"body",T.colors.muted)
    U.toastNote=label(f,23,103,404,58,14,"body",T.colors.pale)
    U.flavor=label(f,23,169,404,17,12,"body",T.colors.gold)
    for _,item in ipairs({{U.kicker,11},{U.toastName,20},{U.toastTitle,12},{U.toastNote,14},{U.flavor,12}}) do
        T.TrackFont(item[1],item[2],"Fonts\\FRIZQT__.TTF","")
    end
    f:SetScript("OnDragStart",function(self) if U.positioning or IsShiftKeyDown and IsShiftKeyDown() then U.dragging=true;self:StartMoving() end end)
    f:SetScript("OnDragStop",function(self)
        if not U.dragging then return end
        self:StopMovingOrSizing();U.dragging=nil;U.ignoreUntil=GetTime()+.3
        local x,y=self:GetCenter();local w,h=UIParent:GetWidth(),UIParent:GetHeight()
        if P.Number(x,0,w) and P.Number(y,0,h) and w>0 and h>0 then B.db.allyPosition={x=x/w,y=y/h} end
    end)
    f:SetScript("OnClick",function(_,mouse)
        if U.ignoreUntil and GetTime()<U.ignoreUntil then return end
        if U.positioning then U.positioning=nil;f:Hide();return end
        f:Hide()
        if mouse~="RightButton" and U.popupID then U.Open(U.popupID) end
    end)
    U.RestorePosition();U.ApplyTheme();f:Hide()
end
function U.ApplyTheme()
    if not U.toast then return end
    local id=T.current;local paper=id=="alliance" or id=="horde"
    U.paper:SetShown(paper)
    U.paper:SetVertexColor(id=="horde" and .82 or .95,id=="horde" and .72 or .88,id=="horde" and .59 or .72,1)
    if paper then
        U.toast:SetBackdropColor(id=="horde" and .66 or .77,id=="horde" and .51 or .67,id=="horde" and .36 or .48,1)
        U.toast:SetBackdropBorderColor(id=="horde" and .49 or .22,id=="horde" and .13 or .31,id=="horde" and .08 or .49,1)
        for _,t in ipairs({U.toastName,U.toastNote}) do t:SetTextColor(.14,.10,.06,1) end
        for _,t in ipairs({U.toastTitle,U.flavor,U.kicker}) do t:SetTextColor(.29,.18,.09,1) end
    else
        U.toast:SetBackdropColor(unpack(T.colors.panel));U.toast:SetBackdropBorderColor(unpack(T.colors.controlBorder))
        U.toastName:SetTextColor(unpack(T.colors.gold));U.toastNote:SetTextColor(unpack(T.colors.pale))
        U.kicker:SetTextColor(unpack(T.colors.gold));U.toastTitle:SetTextColor(unpack(T.colors.muted));U.flavor:SetTextColor(unpack(T.colors.muted))
    end
    T.ApplyIcon(U.icon,"crest")
    if U.flavor and not U.positioning then U.flavor:SetText(id=="horde" and "Those who stood with us are not forgotten." or "They stood with us when it mattered.") end
    if U.flavor then U.flavor:SetShown(U.positioning or B.db and B.db.allyFlavor or false) end
end
function U.Open(id)
    B.GrudgeUI.Toggle(true);B.GrudgeUI.Mode("allies");U.pending=false;U.composing=false;U.selected=id;U.Refresh()
end
function U.Notify(r)
    if U.positioning or U.dragging or B.DeathUI.active and not B.DeathUI.dismissed then return false end
    U.CreateToast();U.popupID=r.entry.id;U.toastName:SetText(r.entry.name);U.toastTitle:SetText(A.Title())
    U.toastNote:SetText(r.entry.note);U.kicker:SetText("HONORED ALLY SIGHTED");U.ApplyTheme()
    B.UI.Widgets.tip(U.toast,r.entry.name,r.entry.note.."\n\n"..A.Title().."\nLeft-click: open the honor. Right-click: dismiss. Shift-drag: move.")
    U.untilTime=GetTime()+B.db.allyDuration;U.toast:Show();return true
end
function U.MovePopup()
    if SettingsPanel then C.Call(HideUIPanel,SettingsPanel) end
    U.CreateToast();U.positioning=true;U.toastName:SetText("Ally popup position");U.toastTitle:SetText("Drag to move; click when done.")
    U.toastNote:SetText("An honored ally's deed appears here.");U.flavor:SetText("You can also Shift-drag a sighting popup.");U.flavor:Show();U.toast:Show()
end
function U.Tick()
    if U.toast and U.toast:IsShown() and not U.positioning then
        local r=A.records and A.records[U.popupID]
        if not A.Active() or not C.IsOutdoor() or not B.db.allyPopups or B.db.muteBeacons or not r or r.deleted
            or B.db.allyHidden[P.Identity(r.entry.name)] or not U.dragging and GetTime()>=(U.untilTime or 0) then U.toast:Hide() end
    end
    if U.panel and B.GrudgeUI.mode=="allies" and B.GrudgeUI.frame:IsShown() then
        B.GrudgeUI.status:SetText(U.noticeUntil and GetTime()<U.noticeUntil and U.notice or A.status or "Guild honor roll")
    end
end
function U.PermissionCanvas()
    local f=CreateFrame("Frame",nil,UIParent);f:SetSize(650,220)
    local W=B.GrudgeUI.Widgets
    W.label(f,18,18,610,28,18,"body",T.colors.gold):SetText("Ally nominations")
    W.label(f,18,58,610,64,13,"body",T.colors.pale):SetText("One pending nomination per member. Everyone, including officers, waits between nominations. Withdrawal or rejection does not refund the timer. Only the Guild Master can change this guild-wide interval.")
    local edit=CreateFrame("EditBox",nil,f,"InputBoxTemplate");edit:SetPoint("TOPLEFT",24,-139);edit:SetSize(100,28);edit:SetAutoFocus(false);edit:SetMaxLetters(3)
    W.label(f,135,143,60,24,13,"body",T.colors.pale):SetText("hours")
    local button=CreateFrame("Button",nil,f,"UIPanelButtonTemplate");button:SetPoint("TOPLEFT",210,-139);button:SetSize(150,28);button:SetText("Save interval")
    local status=W.label(f,18,182,610,32,12,"body",T.colors.pale)
    button:SetScript("OnClick",function() local ok,why=A.SetNominationHours(tonumber(edit:GetText()));status:SetText(ok and "Saved. Queued for guild sharing." or why);edit:ClearFocus() end)
    U.permissionRefresh=function() button:SetEnabled(A.Active() and B.GrudgePermissions.IsMaster() and true or false) end
    f:SetScript("OnShow",function() edit:SetText(tostring(A.NominationHours()));U.permissionRefresh();status:SetText("Default: 48 hours. Allowed range: 1–720 hours.") end)
    U.permissionRefresh();return f
end
