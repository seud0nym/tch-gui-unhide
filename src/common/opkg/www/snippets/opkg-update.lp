--pretranslated: do not change this file

gettext.textdomain('webui-core')

-- Update Now button, for the pages that show when the package lists were updated
ngx.print('\
<div class="control-group">\
  <label class="control-label">',T"Package Lists",'</label>\
  <div class="controls">\
    <div class="btn" id="opkg-update-now"><i class="icon-refresh"></i> ',T"Update Now",'</div>\
  </div>\
</div>\
<script>\
  $("#opkg-update-now").on("click",function(){\
    var busy_msg = $(".loading-wrapper");\
    busy_msg.removeClass("hide");\
    busy_msg[0].scrollIntoView();\
    tch.loadModal($(".modal form").attr("action"),[\
      {name:"action",value:"OPKG-UPDATE"},\
      {name:"CSRFtoken",value:$("meta[name=CSRFtoken]").attr("content")}\
    ]);\
  });\
</script>\
')
