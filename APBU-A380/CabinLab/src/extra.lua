-- Additional local passengers travel to the seats generated from the chosen version.
local first={'Perry','Sam','Sky','Dev','Bao','Lulu','Kit','Kai','Jo','Ada','Remi','Suki','Kim','Harper','Zoe','Billy','Mika','Andy','Lily','Lin','Bo','Harry','Judy','Max'}
local last={'Sky','Grant','Gale','Sun','Lark','Terry','Fox','Cruz','Watt','Pine','Lake','Frost','Reed','Bee','Bell','Storm','Wang','Hart','East','Lin','Leung','Miles','Chan','Cook'}
local function passenger(p,i,x,y,z)
 return spawn(p,'TJPassenger',x,y,z,function(o)
  o.Arch=({1,3,2,6,5,9,7,2,3,8,1,6,5,7,9,3,8,6,2,1,3,5,7,8})[i] or 2
  o.LookSeed=378129+23947*i; o.DisplayName=(first[i] or 'Alex')..' '..(last[(i*7)%24+1] or 'West')
  o.FreightLot=-1; o.SeatIndex=-1; o.PState=0; o.bSelected=false
 end)
end
