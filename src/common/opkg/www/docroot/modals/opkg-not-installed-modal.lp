--pretranslated: do not change this file

-- Localization
gettext.textdomain('webui-core')

local ui_helper = require("web.ui_helper")
local message_helper = require("web.uimessage_helper")
local content_helper = require("web.content_helper")

local lp = require("web.lp")
lp.setpath("/www/snippets/")

local opkg_helper = require("opkg_helper")
opkg_helper.handleUpdate()
if ngx.req.get_method() == "POST" then
  local install = ngx.req.get_post_args().install_pkg
  if install then
    opkg_helper.runAction("available",install,"install")
  end
end

local opkg_data = {
  last_update = "rpc.gui.opkg.last_update",
  available = "rpc.gui.opkg.availableNumberOfEntries",
  feeds = "rpc.gui.opkg.feedNumberOfEntries",
}
content_helper.getExactContent(opkg_data)

ngx.print(ui_helper.createHeader(T"Packages",true,false))   ngx.print('\
<div class="modal-body update">\
'); lp.include("tabs-opkg.lp"); ngx.print('\
  <form class="form-horizontal" method="post" action="modals/opkg-not-installed-modal.lp">\
    ');
    ngx.print(ui_helper.createMessages(message_helper.popMessages()))
    ngx.print('<legend>');  ngx.print( T"Available Packages" ); ngx.print('</legend>');
    local alert_info = {
      alert = {
        class = "alert alert-info"
      },
    }
    if opkg_data["feeds"] == "0" then
      ngx.print(ui_helper.createAlertBlock(T"No package feeds. Add one on the Configuration tab.",alert_info))
    elseif opkg_data["last_update"] == "-1" then
      ngx.print(ui_helper.createAlertBlock(T"No package lists yet. They are kept in memory, so they have to be downloaded again after each restart.",alert_info))
      lp.include("opkg-update.lp");
    else
      if opkg_data["available"] == "0" then
        ngx.print(ui_helper.createAlertBlock(T"Nothing to install: every package of the feeds is already installed.",alert_info))
      end
      lp.include("opkg-update.lp");
      if opkg_data["available"] ~= "0" then
        lp.include("opkg-form.lp");
      end
    end
    ngx.print('\
  </form>\
  ');
  lp.include("opkg-post.lp");
  ngx.print('\
</div>\
');  ngx.print(ui_helper.createFooter());
if opkg_data["last_update"] ~= "-1" and opkg_data["available"] ~= "0" then
  ngx.print('\
<script>\
  $.post("/ajax/opkg-list.lua?group=available",[tch.elementCSRFtoken()],function(data){\
    $("#opkgs_place_holder").html(data["html"]);\
    $("#searchControlGroup").removeClass("hide");\
    $(".btn-Install").on("click",function(){\
      postAction("install",$(this).data("index"),$(this).data("name"));\
    });\
    $(".opkg_cb").on("change",function(){\
      $("#modal-no-change").addClass("hide");\
      $("#modal-changes").removeClass("hide");\
    });\
  },"json")\
  .fail(function(response){\
    if(response.status==403||response.status==404){alert("Error retrieving packages?");}\
  });\
</script>\
  ')
end