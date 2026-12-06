local client,check=...
local a=client("Sample","Scribe");local b=client("Example","Author")
local function add(c,enemy)
    c.advance(3);local e=assert(c.B.Grudges.Inscribe(enemy,"A recorded grievance."))
    if c~=a then a.B.Grudges.Merge(e,c.B.me,true) end;return e
end
local e=add(a,"Sample Rival");add(a,"Sample Rival");add(a,"Training Foe")
add(b,"Training Foe");local toDelete=add(b,"Training Foe");add(b,"Another Enemy")
a.advance(20);b.advance(20)
assert(a.B.Grudges.Avenge(e.id))
local G=a.B.Grudges
local authors=G.Contributors()
check(#authors==2 and authors[1].count==3 and authors[2].count==3,"Author totals include every undeleted open or resolved inscription")
local own=G.Contributors("Sample")[1]
check(own.count==3 and own.open==2,"Resolved grudges remain in the author's total with an accurate open count")
local most=G.List(nil,nil,"most");local fewest=G.List(nil,nil,"fewest")
check(most[1].name=="Training Foe" and #most[1].debts==3 and fewest[1].name=="Another Enemy","Enemy count sorting orders most and fewest correctly")
local filtered=G.List(nil,a.B.me,"most")
check(#filtered==2 and filtered[1].name=="Sample Rival" and #filtered[1].debts==2,"Author filtering and enemy-count sorting compose")
local deleted=assert(b.B.Grudges.Withdraw(toDelete.id));G.Merge(deleted,b.B.me,false)
check(G.Contributors("Example")[1].count==2 and #G.List("Training",nil,"most")[1].debts==2,"Deletion reduces both author and enemy totals")
local U=a.B.GrudgeUI;U.Toggle(true);U.authorsView.scripts.OnClick()
check(U.authorMode and U.rows[1].state:GetText()=="3 ENTERED","By author view shows entered counts and sorts largest first")
U.rows[1].scripts.OnClick(U.rows[1])
check(U.authorFilter==a.B.me and not U.authorMode and U.clearAuthor:IsShown(),"Selecting an author filters the enemy ledger")
U.sortButton.scripts.OnClick();check(U.grudgeSort=="most" and U.rows[1].name:GetText()=="Sample Rival","Count sorting works through the actual book control")
U.rows[1].scripts.OnClick(U.rows[1]);check(#U.Person().debts==2,"Enemy detail respects the chosen author")
U.Mode("index");U.clearAuthor.scripts.OnClick();check(not U.authorFilter,"The author filter can be cleared")
local hidden=a.B.Protocol.Identity("Sample Rival");G.options.hidden[hidden]=true
check(#G.List(nil,a.B.me,"most")==1 and G.Contributors("Sample")[1].count==3,"Author totals preserve attribution while enemy lists respect local hiding")
U.authorsView.scripts.OnClick();U.search:SetText("Nobody")
check(U.emptyIndex:IsShown(),"Unmatched author searches have a clear empty state")
