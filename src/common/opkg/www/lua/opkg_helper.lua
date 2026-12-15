local message_helper = require("web.uimessage_helper")
local proxy = require("datamodel")
local find,format,gmatch,gsub = string.find,string.format,string.gmatch,string.gsub
---@diagnostic disable-next-line: undefined-field
local untaint = string.untaint

local M = {}

local function escape(text)
  return (gsub(gsub(gsub(text,"&","&amp;"),"<","&lt;"),">","&gt;"))
end

-- Sets the parameter and returns what went wrong, or "", and whether an unsigned entry was removed
local function run(path,value)
  local ok,errors = proxy.set(path,value)
  if not ok then
    return escape((gsub(untaint(errors and errors[1] and errors[1].errmsg or "failed"),"^set%(%) failed: ",""))),true
  end
  local notice = proxy.get("rpc.gui.opkg.last_notice")
  local dropped = false
  for feed in gmatch(notice and untaint(notice[1].value) or "","[^\n]+") do
    dropped = true
    message_helper.pushMessage(format(T"Feed %s now has its own signed configuration, so its unsigned entry was removed.",escape(feed)),"info")
  end
  local result = proxy.get("rpc.gui.opkg.last_error")
  if not result then
    return T"The result is unknown. See the log messages on the Configuration tab.",true,dropped
  end
  return escape(untaint(result[1].value)),false,dropped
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
  local ok,stop,skipped = true,false,{}
  for _,pkg in pairs(packages) do
    pkg = untaint(pkg)
    local path = "rpc.gui.opkg."..group..".@"..pkg.."."
    if stop then
      skipped[#skipped+1] = escape((gsub(pkg,":",".")))
    -- a package can be gone already, removed together with another one
    elseif action ~= "remove" or proxy.get(path.."name") then
      local failed,refused,dropped = run(path.."action",action)
      for err in gmatch(failed,"[^\n]+") do
        ok = false
        message_helper.pushMessage(format("%s %s: %s",action,escape((gsub(pkg,":","."))),err),"error")
      end
      if refused and find(failed,"Use Update Now first",1,true) then -- the others were chosen from the same old list
        break
      end
      if dropped then -- this package brought the signed configuration: the others were chosen from the old list
        stop = true
      end
    end
  end
  if #skipped > 0 then
    ok = false
    message_helper.pushMessage(format(T"Not done, use Update Now first: %s",table.concat(skipped,", ")),"error")
  end
  if ok then
    message_helper.pushMessage(T"Done","success")
  end
end

return M
