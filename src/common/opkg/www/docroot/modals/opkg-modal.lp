--pretranslated: do not change this file

-- Enable localization
gettext.textdomain('webui-core')

local ngx = ngx
local ui_helper = require("web.ui_helper")
local content_helper = require("web.content_helper")
local post_helper = require("web.post_helper")
local message_helper = require("web.uimessage_helper")
---@diagnostic disable-next-line: undefined-field
local untaint = string.untaint

local lp = require("web.lp")
lp.setpath("/www/snippets/")

local opkg_helper = require("opkg_helper")
opkg_helper.handleUpdate()

local feed_columns = {
  {
    header = T"Name",
    name = "name",
    param = "name",
    type = "text",
    unique = true,
    attr = { input = { class="span2 no-save",maxlength="32",placeholder="my_feed" } },
  },
  {
    header = T"Address",
    name = "url",
    param = "url",
    type = "text",
    attr = { input = { class="span5 no-save",placeholder="https://" } },
  },
  {
    header = T"Signature",
    name = "signed",
    param = "signed",
    type = "text",
    readonly = true,
  },
  {
    header = T"Package List",
    name = "updated",
    param = "updated",
    type = "text",
    readonly = true,
  },
  {
    header = "",
    name = "own",
    param = "own",
    type = "hidden",
    readonly = true,
  },
}

local feed_valid = {
  name = function(value)
    if not value or not string.match(untaint(value),"^%w[%w_-]*$") then
      return nil,T"Only letters, digits, - and _ are allowed"
    end
    return true
  end,
  url = function(value)
    if not value or not string.match(untaint(value),"^https?://[%w%-._~:/%%?=&+@,]+$") then
      return nil,T"Enter the http or https address of the directory that holds the Packages.gz file"
    end
    return true
  end,
}

local feed_options = {
  tableid = "opkg_feeds",
  basepath = "rpc.gui.opkg.feed.@.",
  createMsg = T"Add Feed",
  addNamedObject = true,
  canEdit = false,
  canAdd = true,
  canDelete = true,
}

local function feed_filter(data)
  local signed = untaint(data.signed) == "1"
  local updated = tonumber(untaint(data.updated))
  data.signed = signed and T"Checked" or T"Not checked"
  data.updated = updated and updated > 0 and os.date("%d/%m/%Y %H:%M:%S",updated) or T"None"
  -- a feed with its own configuration is managed by its package
  return { canEdit = false,canDelete = untaint(data.own) ~= "1" }
end

local feed_data,feed_helpmsg = post_helper.handleTableQuery(feed_columns,feed_options,feed_filter,nil,feed_valid)

local opkg_data = {
  feeds = "rpc.gui.opkg.feedNumberOfEntries",
  check_signature = "rpc.gui.opkg.check_signature",
  check_packages = "rpc.gui.opkg.check_packages",
  last_update = "rpc.gui.opkg.last_update",
  log = "rpc.gui.opkg.log",
}
content_helper.getExactContent(opkg_data)

local last_update
if opkg_data["last_update"] == "-1" then
  last_update = T"Not since last reboot"
else
  last_update = T(os.date("%d/%m/%Y %H:%M:%S",tonumber(opkg_data["last_update"])))
end

ngx.print(ui_helper.createHeader(T"Packages",false,true,nil),'\
<div class="modal-body update">\
'); lp.include("tabs-opkg.lp"); ngx.print('\
  <form class="form-horizontal" method="post" action="modals/opkg-modal.lp">\
    ',ui_helper.createMessages(message_helper.popMessages()),'\
    <fieldset><legend>',T"Package Feeds",'</legend> \
      ');
      local alert_info = {
        alert = {
          class = "alert alert-info",
        }
      }
      local html = {}
      local warning = T"Packages are installed with full control of this device: only add feeds that you trust, and use https addresses."
      if opkg_data["check_signature"] == "1" then
        warning = warning.." "..T"This device checks the signatures of all feeds: a feed needs a signature and its key in /etc/opkg/keys."
      else
        warning = warning.." "..T"The signature is only checked for feeds that bring their own signed configuration."
      end
      if opkg_data["check_packages"] == "0" then
        warning = warning.." "..T"The opkg version of this device does not notice a package that was changed on the way, not even in a signed feed."
      end
      html[#html+1] = ui_helper.createAlertBlock(warning,alert_info)
      html[#html+1] = ui_helper.createTable(feed_columns,feed_data,feed_options,nil,feed_helpmsg)
      if opkg_data["feeds"] ~= "0" then
        local opkg_log_attr = {
          span = {
            id = "opkg_log",
            style = "display:block;white-space:pre;",
          },
        }
        local opkg_last_update_attr = {
          span = {
            id = "opkg_last_update",
          },
        }
        ngx.print(html)
        html = {}
        lp.include("opkg-update.lp")
        html[#html+1] = ui_helper.createLabel(T"Last Update",last_update,opkg_last_update_attr)
        html[#html+1] = ui_helper.createLabel(T"Log Messages",untaint(opkg_data["log"]),opkg_log_attr)
      end
      ngx.print(html,'\
    </fieldset>\
  </form>\
</div>\
<script src="/js/modal-busy.js"></script>\
',ui_helper.createFooter(),'\
<script>\
  var opkgLogFuncID;\
  function updateAcmeLog(){\
    if ($("#opkg_log").length) {\
      $.post("/ajax/opkg-cfg.lua",[tch.elementCSRFtoken()],function(data){\
        $("#opkg_log").html(data["text"]);\
        $("#opkg_last_update").html(data["updated"]);\
      },"json")\
      .fail(function(response){\
        if(response.status==403||response.status==404){clearInterval(opkgLogFuncID);}\
      });\
    }\
  }\
  updateAcmeLog();\
  $().ready(function(){opkgLogFuncID=setInterval(updateAcmeLog,2000);});\
</script>\
');