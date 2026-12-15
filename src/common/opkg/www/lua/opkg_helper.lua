local message_helper = require("web.uimessage_helper")
local proxy = require("datamodel")
local find,format,gmatch,gsub = string.find,string.format,string.gmatch,string.gsub
---@diagnostic disable-next-line: undefined-field
local untaint = string.untaint

local M = {}

local function escape(text)
  return (gsub(gsub(gsub(text,"&","&amp;"),"<","&lt;"),">","&gt;"))
end

-- Sets the parameter. Returns what went wrong (or ""), whether it was refused, and why other packages chosen with it
-- must not follow: "update" if an unsigned entry was removed (they were chosen from the old list), "feed" if one can't
-- be removed, "unknown" if that or the result can't be read (unless "update" applies anyway), nil otherwise. A removal
-- changes no feed, so it never stops the others.
local function run(path,value)
  local ok,errors = proxy.set(path,value)
  if not ok then
    local errmsg = untaint(errors and errors[1] and errors[1].errmsg or "failed")
    -- the feed check before an install or upgrade: an entry was removed, or can't be
    local halt = find(errmsg,"Use Update Now first",1,true) and "update" or find(errmsg,"unsigned entry",1,true) and "feed" or nil
    return escape((gsub(errmsg,"^set%(%) failed: ",""))),true,halt
  end
  local feeds = value ~= "remove"
  local notice = feeds and proxy.get("rpc.gui.opkg.last_notice")
  local halt
  if feeds and not notice then
    halt = "unknown"
    message_helper.pushMessage(T"Whether a feed was changed is unknown. See the log messages on the Configuration tab.","error")
  end
  for feed in gmatch(notice and untaint(notice[1].value) or "","[^\n]+") do
    halt = "update"
    message_helper.pushMessage(format(T"Feed %s now has its own signed configuration, so its unsigned entry was removed.",escape(feed)),"info")
  end
  local result = proxy.get("rpc.gui.opkg.last_error")
  if not result then
    return T"The result is unknown. See the log messages on the Configuration tab.",true,feeds and (halt or "unknown") or nil
  end
  result = untaint(result[1].value)
  if feeds and find(result,"unsigned entry",1,true) then -- the check after the action couldn't remove one: Update Now won't help
    halt = "feed"
  end
  return escape(result),false,halt
end

-- Handles the Update Now button of opkg-update.lp
function M.handleUpdate()
  if ngx.req.get_method() == "POST" and untaint(ngx.req.get_post_args().action) == "OPKG-UPDATE" then
    local failed,refused = run("rpc.gui.opkg.update","1")
    if failed == "" then
      message_helper.pushMessage(T"Package lists updated","success")
    elseif refused then
      message_helper.pushMessage(failed,"error")
    else
      message_helper.pushMessage(format(T"No package list from: %s. See the log messages on the Configuration tab.",failed),"error")
    end
  end
end

-- Runs the action on the packages and reports each error
function M.runAction(group,packages,action)
  if type(packages) ~= "table" then
    packages = { packages }
  end
  local ok,stop,skipped = true,nil,{}
  for _,pkg in pairs(packages) do
    pkg = untaint(pkg)
    local path = "rpc.gui.opkg."..group..".@"..pkg.."."
    if stop then
      skipped[#skipped+1] = escape((gsub(pkg,":",".")))
    -- a package can be gone already, removed together with another one
    elseif action ~= "remove" or proxy.get(path.."name") then
      local failed,_,halt = run(path.."action",action)
      for err in gmatch(failed,"[^\n]+") do
        ok = false
        message_helper.pushMessage(format("%s %s: %s",action,escape((gsub(pkg,":","."))),err),"error")
      end
      if halt == "unknown" then
        ok = false
      end
      stop = halt
    end
  end
  if #skipped > 0 then
    ok = false
    if stop == "update" then
      message_helper.pushMessage(format(T"Not done, use Update Now first: %s",table.concat(skipped,", ")),"error")
    else
      message_helper.pushMessage(format(T"Not done: %s",table.concat(skipped,", ")),"error")
    end
  end
  if ok then
    message_helper.pushMessage(T"Done","success")
  end
end

return M
