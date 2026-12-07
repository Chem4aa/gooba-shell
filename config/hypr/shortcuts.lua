-- Capture configured bindings without serializing Lua action callbacks.
-- Loaded before user bindings; finish restores the API and applies saved keys.
local M = {}
local bind, unbind = hl.bind, hl.unbind
local rows = {}
local function normal(key)
 local parts = {}; for p in key:gmatch('[^+]+') do parts[#parts+1]=p:gsub('%s+',''):lower():gsub('control','ctrl') end
 local last=table.remove(parts); table.sort(parts); parts[#parts+1]=last; return table.concat(parts,'+')
end
hl.bind=function(key,action,flags)
 local id=normal(key)
 if not rows[id] then rows[id]={key=key,actions={}} end
 table.insert(rows[id].actions,{action=action,flags=flags})
 return bind(key,action,flags)
end
hl.unbind=function(key)
 rows[normal(key)]=nil
 return unbind(key)
end
function M.finish()
 -- Register before the catalog is written so the clip shortcut is remappable.
 if not rows['alt+super+r'] then
  local ctl=os.getenv('HOME')..'/.config/gooba-shell/app/bin/islectl'
  local quoted="'"..ctl:gsub("'", "'\\''").."'"
  hl.bind('SUPER + ALT + R',hl.dsp.exec_cmd(quoted..' replay-save'))
 end
 hl.bind=bind;hl.unbind=unbind
 local base=os.getenv('HOME')..'/.config/gooba-shell/'
 local overrides={}
 local ok,result=pcall(dofile,base..'hypr/shortcuts-overrides.lua')
 if ok and type(result)=='table' then overrides=result end
 local names={}
 local vok,vars=pcall(require,'variables')
 if vok then
  local function label(v,k)
   if type(v)=='string' then names[normal(v)]=k elseif type(v)=='table' then for _,x in ipairs(v) do label(x,k) end end
  end
  for k,v in pairs(vars) do if k:sub(1,2)=='kb' then label(v,k:sub(3)) end end
 end
 local fixed={['alt+super+r']='Save Instant Replay clip',['super+super_l']='Home / Spotlight',['super+space']='Home / Spotlight',['ctrl+super+i']='Settings',['super+g']='Game bar',['ctrl+super+s']='Special workspace manager',['super+w']='Default browser',['super+e']='Default file manager',['super+t']='Default terminal',['super+n']='Gooba notepad',['print']='Screenshot region',['shift+super+s']='Screenshot region',['alt+w']='Wallpaper gallery'}
 local ids={};for id in pairs(rows) do ids[#ids+1]=id end;table.sort(ids)
 local f=io.open(base..'hypr/shortcuts-catalog.tsv.tmp','w')
 for _,id in ipairs(ids) do
  local row=rows[id]
  local title=fixed[id] or names[id]
  local friendly={SpecialWs='Toggle special workspace',SystemMonitorWs='Toggle system monitor workspace',MusicWs='Toggle music workspace',CommunicationWs='Toggle communication workspace (Discord)',TodoWs='Toggle to-do workspace'}
  title=friendly[title] or title
  if not title then
   local mods,num=id:match('^(.*)%+(%d)$')
   local ops={super='Go to workspace ',['alt+super']='Move window to workspace ',['ctrl+super']='Go to workspace group ',['alt+ctrl+super']='Move window to workspace group '}
   if num and ops[mods] then title=ops[mods]..(num=='0' and '10' or num) end
   local dir=id:match('^super%+(%a+)$');local move=id:match('^shift%+super%+(%a+)$')
   if dir=='left' or dir=='right' or dir=='up' or dir=='down' then title='Focus window '..dir end
   if move=='left' or move=='right' or move=='up' or move=='down' then title='Move window '..move end
  end
  title=title or ('Desktop action: '..row.key)
  if f then f:write(id,'\t',row.key,'\t',title,'\n') end
  if overrides[id]~=nil then unbind(row.key) end
 end
 for _,id in ipairs(ids) do
  local value=overrides[id]
  if value and value~='' then for _,a in ipairs(rows[id].actions) do bind(value,a.action,a.flags) end end
 end
 if f then f:close();os.rename(base..'hypr/shortcuts-catalog.tsv.tmp',base..'hypr/shortcuts-catalog.tsv') end
 local applied=io.open(base..'hypr/shortcuts-applied.tsv.tmp','w')
 if applied then
  for _,id in ipairs(ids) do applied:write(id,'\t',overrides[id] or rows[id].key,'\n') end
  applied:close();os.rename(base..'hypr/shortcuts-applied.tsv.tmp',base..'hypr/shortcuts-applied.tsv')
 end
end
return M
