--[[

Library file for FWLXchecklist.lua
Licensed under the EUPL v1.2: https://eupl.eu/

]]
--[[

VARIABLES

]]
local FWLXCL_ImguiColors={Passive=0x33FFAE00,Active=0xBBFFAE00,Text=0xFFC8C8C8,Negative=0xFF0000FF,Positive=0xFF19CF17,Neutral=0xFFB6CDBA,Caution=0xFF40aee5} -- Imgui: Control elements passive, control elements active, text, negative, positive, neutral, caution
local FWLXCL_Menu_ID = nil                   -- ID of the FWLXchecklist menu
local FWLXCL_Menu_Pointer = FWLXCL_ffi.new("const char")
local FWLXCL_Menu_Items = {
    " Window",                  -- Item 1, ALWAYS FIRST
    "Check Current Item",       -- Item 2
    "[Separator]",              -- Item 3
    "Auto-Check Items",         -- Item 4
    "No Tooltips in VR",        -- Item 5
    "Hide in Ext. Views",       -- Item 6
    "Verbose Output",           -- Item 7
    "[Separator]",              -- Item 8
    "Reset Window Size & Pos.", -- Item 9
    "Reload Checklist",         -- Item 10
}
local FWLXCL_Menu_Indices = {}
for i=1,#FWLXCL_Menu_Items do FWLXCL_Menu_Indices[i] = 0 end -- Populate menu indices array
local FWLXCL_Window_ID = nil    -- Window ID
local FWLXCL_Window = {X=0,Y=0,W=0,H=0,Auto_Closed=0} -- Window properties
local FWLXCL_MainArea = {Mode="",ClistNum=-1,ClistNumOld=-1,CursorPos=-1,CursorPosOld=-1,LastCheckable=-1,LastItem=-1,LastTime=os.clock(),ActiveItem="",Dataref_Helper_Errors="",CListName=""}
--[[

DATAREFS

]]
local FWLXCL_DR_VR_Status = dataref_table("sim/graphics/VR/enabled")
local FWLXCL_DR_Ext_View = dataref_table("sim/graphics/view/view_is_external")
local FWLXCL_DR_Paused = dataref_table("sim/time/paused")
--[[

FWLXCHECKLIST MENU BUILDERS AND HANDLERS

]]
--[[ Menu item callbacks ]]
local function FWLXCL_Menu_Callback(itemref)
   if itemref == FWLXCL_Menu_Items[1] then
      if FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Window","Open",2) == 0 then FWLXCL_Window_Open() else FWLXCL_Window_Close(FWLXCL_Window_ID) end
      FWLXCL_Menu_Watchdog(1)
   end
   if itemref == FWLXCL_Menu_Items[4] then
      if FWLXCL_GetTableValue(FWLXCL_ConfigVars,"AutoCheck",0,2) == 0 then FWLXCL_SetTableValue(FWLXCL_ConfigVars,"AutoCheck",0,2,1) else FWLXCL_SetTableValue(FWLXCL_ConfigVars,"AutoCheck",0,2,0) end
      FWLXCL_Menu_Watchdog(4)
      FWLXCL_ConfigFileWrite(FWLXCL_ConfigVars,FWLXCL_ConfigFile)
   end
   if itemref == FWLXCL_Menu_Items[5] then
      if FWLXCL_GetTableValue(FWLXCL_ConfigVars,"NoVRTooltips",0,2) == 0 then FWLXCL_SetTableValue(FWLXCL_ConfigVars,"NoVRTooltips",0,2,1) else FWLXCL_SetTableValue(FWLXCL_ConfigVars,"NoVRTooltips",0,2,0) end
      FWLXCL_Menu_Watchdog(5)
      FWLXCL_ConfigFileWrite(FWLXCL_ConfigVars,FWLXCL_ConfigFile)
   end
   if itemref == FWLXCL_Menu_Items[6] then
      if FWLXCL_GetTableValue(FWLXCL_ConfigVars,"HideInExt",0,2) == 0 then FWLXCL_SetTableValue(FWLXCL_ConfigVars,"HideInExt",0,2,1) else FWLXCL_SetTableValue(FWLXCL_ConfigVars,"HideInExt",0,2,0) end
      FWLXCL_Menu_Watchdog(6)
      FWLXCL_ConfigFileWrite(FWLXCL_ConfigVars,FWLXCL_ConfigFile)
   end
   if itemref == FWLXCL_Menu_Items[7] then
      if FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Verbose",0,2) == 0 then FWLXCL_SetTableValue(FWLXCL_ConfigVars,"Verbose",0,2,1) else FWLXCL_SetTableValue(FWLXCL_ConfigVars,"Verbose",0,2,0) end
      FWLXCL_Menu_Watchdog(7)
      FWLXCL_ConfigFileWrite(FWLXCL_ConfigVars,FWLXCL_ConfigFile)
   end
   if itemref == FWLXCL_Menu_Items[9] then
      if FWLXCL_Window_ID ~= nil then
         float_wnd_set_geometry(FWLXCL_Window_ID,FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Window_Defaults","Pos_X",2),FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Window_Defaults","Pos_Y",2) + FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Window_Defaults","Size_H",2),FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Window_Defaults","Pos_X",2) + FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Window_Defaults","Size_W",2),FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Window_Defaults","Pos_Y",2))
      end
      FWLXCL_SetTableValue(FWLXCL_ConfigVars,"Window","Pos_X",2,FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Window_Defaults","Pos_X",2))
      FWLXCL_SetTableValue(FWLXCL_ConfigVars,"Window","Pos_Y",2,FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Window_Defaults","Pos_Y",2))
      FWLXCL_SetTableValue(FWLXCL_ConfigVars,"Window","Size_W",2,FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Window_Defaults","Size_W",2))
      FWLXCL_SetTableValue(FWLXCL_ConfigVars,"Window","Size_H",2,FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Window_Defaults","Size_H",2))
      FWLXCL_ConfigFileWrite(FWLXCL_ConfigVars,FWLXCL_ConfigFile)
   end
   if itemref == FWLXCL_Menu_Items[10] then
      FWLXCL_MainArea.Mode = "IndexPage"
      FWLXCL_Checklist_Reload()
   end
end
--[[ Menu initialization ]]
function FWLXCL_Menu_Init()
    if FWLXCL_XPLM ~= nil then
        FWLXCL_Menu_ID = FWLXCL_XPLM.XPLMCreateMenu(FWLXCL_UtilityName,nil,0,function(inMenuRef,inItemRef) FWLXCL_Menu_Callback(inItemRef) end,FWLXCL_ffi.cast("void *",FWLXCL_Menu_Pointer))
        local windowcommand = XPLMFindCommand(FWLXCL_UtilityName.."/Window/Toggle")
        if windowcommand ~= nil then FWLXCL_XPLM.XPLMAppendMenuItemWithCommand(FWLXCL_Menu_ID,FWLXCL_Menu_Items[1],windowcommand) end
        local checkcommand = XPLMFindCommand(FWLXCL_UtilityName.."/Item/Check")
        if checkcommand ~= nil then FWLXCL_XPLM.XPLMAppendMenuItemWithCommand(FWLXCL_Menu_ID,FWLXCL_Menu_Items[2],checkcommand) end
        for i=3,#FWLXCL_Menu_Items do
            if FWLXCL_Menu_Items[i] ~= "[Separator]" then
                FWLXCL_Menu_Pointer = FWLXCL_Menu_Items[i]
                FWLXCL_Menu_Indices[i] = FWLXCL_XPLM.XPLMAppendMenuItem(FWLXCL_Menu_ID,FWLXCL_Menu_Items[i],FWLXCL_ffi.cast("void *",FWLXCL_Menu_Pointer),1)
            else
                FWLXCL_XPLM.XPLMAppendMenuSeparator(FWLXCL_Menu_ID)
            end
        end
        FWLXCL_Menu_Watchdog(1)        -- Watchdog for menu item 1
        FWLXCL_Menu_Watchdog(4)        -- Watchdog for menu item 4
        FWLXCL_Menu_Watchdog(5)        -- Watchdog for menu item 5
        FWLXCL_Menu_Watchdog(6)        -- Watchdog for menu item 6
        FWLXCL_Menu_Watchdog(7)        -- Watchdog for menu item 7
        if FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Verbose",0,2) == 1 then print("FWLXchecklist menu built!") end
    end
end
--[[ Menu cleanup on script reload or session exit. Each menu created by FWL will have at minimum index 1, index 0 is the FWL menu itself. Since this function is only called at session exit, all menus created by FWL scripts can be shotgunned with a for loop. ]]
function FWLXCL_Menu_CleanUp()
    FWLXCL_XPLM.XPLMDestroyMenu(FWLXCL_Menu_ID)
    print("FWLXchecklist: The following 9 error messages are caused by a workaround for an X-Plane SDK deficiency.")
    for i=1,10 do
        FWLXCL_XPLM.XPLMRemoveMenuItem(FWLXCL_XPLM.XPLMFindPluginsMenu(),i)
    end
    if FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Verbose",0,2) == 1 then print("FWLXchecklist menu destroyed!") end
end
--[[ Menu item name change ]]
local function FWLXCL_Menu_ChangeItemPrefix(index,prefix)
    if FWLXCL_Menu_ID ~= nil then
        FWLXCL_XPLM.XPLMSetMenuItemName(FWLXCL_Menu_ID,index-1,prefix.." "..FWLXCL_Menu_Items[index],1)
    end
end
--[[ Menu item check status change ]]
function FWLXCL_Menu_CheckItem(index,state)
    if FWLXCL_Menu_ID ~= nil then
        --index = index - 1
        local out = FWLXCL_ffi.new("XPLMMenuCheck[1]")
        FWLXCL_XPLM.XPLMCheckMenuItemState(FWLXCL_Menu_ID,index-1,FWLXCL_ffi.cast("XPLMMenuCheck *",out))
        if tonumber(out[0]) == 0 then FWLXCL_XPLM.XPLMCheckMenuItem(FWLXCL_Menu_ID,index,1) end
        if state == "Activate" and tonumber(out[0]) ~= 2 then FWLXCL_XPLM.XPLMCheckMenuItem(FWLXCL_Menu_ID,index-1,2)
        elseif state == "Deactivate" and tonumber(out[0]) ~= 1 then FWLXCL_XPLM.XPLMCheckMenuItem(FWLXCL_Menu_ID,index-1,1)
        end
    end
end
--[[ Watchdog to track window state changes ]]
function FWLXCL_Menu_Watchdog(index)
    if index == 1 then
        if FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Window","Open",2) == 0 then FWLXCL_Menu_ChangeItemPrefix(index,"Open") else FWLXCL_Menu_ChangeItemPrefix(index,"Close") end
    end
    if index == 4 then
        if FWLXCL_GetTableValue(FWLXCL_ConfigVars,"AutoCheck",0,2) == 0 then FWLXCL_Menu_CheckItem(index,"Deactivate") else FWLXCL_Menu_CheckItem(index,"Activate") end
    end
    if index == 5 then
        if FWLXCL_GetTableValue(FWLXCL_ConfigVars,"NoVRTooltips",0,2) == 0 then FWLXCL_Menu_CheckItem(index,"Deactivate") else FWLXCL_Menu_CheckItem(index,"Activate") end
    end
    if index == 6 then
        if FWLXCL_GetTableValue(FWLXCL_ConfigVars,"HideInExt",0,2) == 0 then FWLXCL_Menu_CheckItem(index,"Deactivate") else FWLXCL_Menu_CheckItem(index,"Activate") end
    end
    if index == 7 then
        if FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Verbose",0,2) == 0 then FWLXCL_Menu_CheckItem(index,"Deactivate") else FWLXCL_Menu_CheckItem(index,"Activate") end
    end
end
--[[

FWLXCHECKLIST UI ELEMENTS

]]
--[[ Searches the checklist color table for a matching string and converts its RGB values into hex integer (ABGR) ]]
function FWLXCL_GetColor(colorcode)
    local out_color = 0xFFC8C8C8
    -- Loop through the checklist color table to find a matching color
    for i=1,#FWLXCL_Checklist_Colors do
        if FWLXCL_Checklist_Colors[i][1] == colorcode then
            -- Convert inputs to integer (alpha always 255), then combine to 32 bit integer (AABBGGRR) and then to hex
            out_color = string.format("0x%08X",(255 * 16777216) + (math.floor(FWLXCL_Checklist_Colors[i][2] * 255) * 65536) + (math.floor(FWLXCL_Checklist_Colors[i][3] * 255) * 256) + math.floor(FWLXCL_Checklist_Colors[i][4] * 255))
            break
        end
    end
    return out_color
end
--[[ Parses Strings that contain colored text, e.g. "\red\Red text, then \green\ green Text"]]
local function FWLXCL_ColoredStringParse(instring)
    local colors = {}
    local texts = {}
    for color,txt in instring:gmatch("\\([^\\]+)\\([^\\]*)") do -- Look for "\color\" until the next "\" or the end
        table.insert(colors,color) -- Insert into
        txt = txt:match"^%s*(.*)":match"(.-)%s*$"
        table.insert(texts,txt) -- Insert into table
    end
    return colors, texts
end
--[[ Handles Text, colorized or uncolorized ]]
local function FWLXCL_ChecklistText(intable,index)
   if intable[1][1] == "sw_item_c" or intable[1][1] == "sw_itemvoid_c" then -- Check if there is a colorization directive
      local colortbl,texttbl = FWLXCL_ColoredStringParse(intable[index])
      if #colortbl ~= 0 and #texttbl ~= 0 then -- Has color information
         for j=1,#texttbl do
               imgui.PushStyleColor(imgui.constant.Col.Text,FWLXCL_GetColor(colortbl[j]))
               imgui.TextUnformatted(texttbl[j])
               imgui.PopStyleColor(1)
               if j < #texttbl then imgui.SameLine() end
         end
      else -- Does not have color information
         local string = intable[index]:match"^%s*(.*)":match"(.-)%s*$"
         imgui.TextUnformatted(string)
      end
   else -- Text without colorization directive
      local string = intable[index]:match"^%s*(.*)":match"(.-)%s*$"
      imgui.TextUnformatted(string)
   end
end
--[[ Displays a tooltip ]]
function FWLXCL_ItemTooltip(string)
    if FWLXCL_GetTableValue(FWLXCL_ConfigVars,"NoVRTooltips",0,2) == 0 then
        if imgui.IsItemActive() or imgui.IsItemHovered() then
            imgui.BeginTooltip()
            imgui.PushTextWrapPos(imgui.GetFontSize() * 30)
            imgui.TextUnformatted(string)
            imgui.PopTextWrapPos()
            imgui.EndTooltip()
        end
    end
end
--[[ Reloads a Checklist ]]
function FWLXCL_Checklist_Reload()
   FWLXCL_Checklist_Colors = {}
   FWLXCL_Checklist_Pages = {}
   FWLXCL_ChecklistParse(FWLXCL_ChecklistFile) -- See FWLXchecklist_Core_Lib.lua
end
--[[ Manually checks an item, used for the key command ]]
function FWLXCL_Manual_Check()
    if FWLXCL_Checklist_Pages[FWLXCL_MainArea.ClistNum][FWLXCL_MainArea.CursorPos][1][2] > -1 then
        FWLXCL_Checklist_Pages[FWLXCL_MainArea.ClistNum][FWLXCL_MainArea.CursorPos][1][2] = 1
    end
end
--[[ Buttons for checkable items; checked items will have an invisible button ]]
local function FWLXCL_Checkable_Button(index_list,index_item,mode,tooltip)
    if FWLXCL_Checklist_Pages[index_list][index_item][1][2] == 0 then
        imgui.PushStyleColor(imgui.constant.Col.Button,FWLXCL_ImguiColors.Passive)
        imgui.PushStyleColor(imgui.constant.Col.ButtonHovered,FWLXCL_ImguiColors.Active)
        imgui.PushStyleColor(imgui.constant.Col.ButtonActive,FWLXCL_ImguiColors.Active)
        if imgui.Button(mode.."##"..index_item,20,20) then FWLXCL_Checklist_Pages[index_list][index_item][1][2] = 1 end
    end
    if FWLXCL_Checklist_Pages[index_list][index_item][1][2] == 1 then
        imgui.PushStyleColor(imgui.constant.Col.Button,0x00FFAE00)
        imgui.PushStyleColor(imgui.constant.Col.ButtonHovered,0x00FFAE00)
        imgui.PushStyleColor(imgui.constant.Col.ButtonActive,0x00FFAE00)
        if imgui.Button("OK##"..index_item,20,20) then end
    end
    imgui.PopStyleColor(3)
    FWLXCL_ItemTooltip(tooltip)
end
--[[ Determines the page's cursor position for checkable items ]]
local function FWLXCL_Checkable_Cursor(index)
    for i=2,#FWLXCL_Checklist_Pages[index] do
        if FWLXCL_Checklist_Pages[index][i][1][2] == 0 then
            FWLXCL_MainArea.CursorPos = i
            break
        elseif FWLXCL_Checklist_Pages[index][i][1][2] == 1 and FWLXCL_MainArea.CursorPos < #FWLXCL_Checklist_Pages[index] then
            FWLXCL_MainArea.CursorPos = FWLXCL_MainArea.CursorPos + 1
        end
    end
end
--[[ Resets the checked status of checklist items ]]
local function FWLXCL_Init_Clist_Page(index)
   --print("FWLXCL: New Checklist page: "..FWLXCL_Checklist_Pages[index][1][1])
   FWLXCL_MainArea.CListName = FWLXCL_Checklist_Pages[index][1][1]
   FWLXCL_Window_Title() -- Refresh the window title
   FWLXCL_MainArea.LastCheckable = -1     -- Reset the index of the last checkable item on the page
   FWLXCL_MainArea.LastItem = -1          -- Reset the index of the last item on the page
   FWLXCL_MainArea.CursorPos = -1         -- Reset the current cursor position
   FWLXCL_MainArea.CursorPosOld = -1      -- Reset the old cursor position
   FWLXCL_MainArea.Dataref_Errors = ""    -- Reset all dataref related error messages
   for i=2,#FWLXCL_Checklist_Pages[index] do
      if FWLXCL_Checklist_Pages[index][i][1][2] == 1 then FWLXCL_Checklist_Pages[index][i][1][2] = 0 end         -- Reset every checked item
      if FWLXCL_Checklist_Pages[index][i][1][2] > -1 then FWLXCL_MainArea.LastCheckable = i end                  -- Find the index of the last checkable item on the page
      if string.match(FWLXCL_Checklist_Pages[index][i][1][1],"^sw_item") then FWLXCL_MainArea.LastItem = i end   -- Find the index of the last item on the page
   end
end
--[[ Searches for a Checklist ]]
local function FWLXCL_Search_For_Checklist(search_term)
    local output = 0
    for i=1,#FWLXCL_Checklist_Pages do
        if search_term == FWLXCL_Checklist_Pages[i][1][2] then output = i end
    end
    return output
end
--[[ Auto-switches a checklist ]]
local function FWLXCL_AutoSwitch_Checklist(item_index)
   -- Look for the checklist specified in sw_continue and get its index; if none specified or clist not found, go to the next checklist
   local searchresult = FWLXCL_Search_For_Checklist(FWLXCL_Checklist_Pages[FWLXCL_MainArea.ClistNum][item_index][2])
   if searchresult == 0 then FWLXCL_MainArea.ClistNum = FWLXCL_MainArea.ClistNum + 1 else FWLXCL_MainArea.ClistNum = searchresult end
   FWLXCL_Init_Clist_Page(FWLXCL_MainArea.ClistNum)
end
--[[ Queries the checklist timer if an update tick has been reached, used to prevent execution of some items at every frame refresh ]]
local function FWLXCL_Query_Timer()
   if os.clock() > (FWLXCL_MainArea.LastTime + 0.5) and FWLXCL_DR_Paused[0] == 0 then return true else return false end
end
--[[ Updates the checklist timer ]]
local function FWLXCL_Update_Timer()
   if os.clock() > (FWLXCL_MainArea.LastTime + 0.5) and FWLXCL_DR_Paused[0] == 0 then FWLXCL_MainArea.LastTime = os.clock() --[[ print("Tick: "..os.clock()) ]] end
end

--[[ MAIN CHECKLIST DISPLAY AREA ]]
local function FWLXCL_UI_ClistPage()
   local Column_Widths = {30,math.floor((FWLXCL_Window.W-60)*FWLXCL_GetTableValue(FWLXCL_ConfigVars,"ClistPage","ColumnRatio",2)),(math.ceil(FWLXCL_Window.W-60)*(1-FWLXCL_GetTableValue(FWLXCL_ConfigVars,"ClistPage","ColumnRatio",2)))}
   imgui.Columns(3,nil,false) -- Define columns
   imgui.SetColumnWidth(0,Column_Widths[1]) -- Set width of column 1
   imgui.SetColumnWidth(1,Column_Widths[2]) -- Set width of column 2
   imgui.SetColumnWidth(2,Column_Widths[3]) -- Set width of column 3
   -- Detect a checklist change and initialize the new page
   if FWLXCL_MainArea.ClistNum ~= FWLXCL_MainArea.ClistNumOld then
      FWLXCL_Init_Clist_Page(FWLXCL_MainArea.ClistNum)
      FWLXCL_MainArea.ClistNumOld = FWLXCL_MainArea.ClistNum
   elseif FWLXCL_MainArea.LastItem > -1 then -- Check if the checklist has finished initializing
      FWLXCL_Checkable_Cursor(FWLXCL_MainArea.ClistNum) -- Controls the checkable item cursor
      for i=2,#FWLXCL_Checklist_Pages[FWLXCL_MainArea.ClistNum] do
         if FWLXCL_Checklist_Pages[FWLXCL_MainArea.ClistNum][i][1][1] ~= "sw_continue" then -- Ignore "sw_continue"
            if FWLXCL_Checklist_Pages[FWLXCL_MainArea.ClistNum][i][1][2] > -1 then -- Is the item checkable?
               if #FWLXCL_Checklist_Pages[FWLXCL_MainArea.ClistNum][i] > 3 then -- Does the item have datarefs attached?
                  if FWLXCL_MainArea.CursorPos == i and FWLXCL_GetTableValue(FWLXCL_ConfigVars,"AutoCheck",0,2) == 1 and FWLXCL_Query_Timer() then -- Only evaluate datarefs when the evaluation cursor is here and auto-checking is active
                     if FWLXCL_MainArea.CursorPos ~= FWLXCL_MainArea.CursorPosOld then -- Cursor has moved
                        FWLXCL_MainArea.Dataref_Errors = FWLXCL_Populate_Dref_Helper(FWLXCL_Checklist_Pages[FWLXCL_MainArea.ClistNum][i][4]) -- Populates thgge dataref helper table and echecks for dataref errors
                        FWLXCL_MainArea.ActiveItem = FWLXCL_Checklist_Pages[FWLXCL_MainArea.ClistNum][i][2]
                        FWLXCL_MainArea.CursorPosOld = FWLXCL_MainArea.CursorPos -- Update the old cursor position
                     elseif FWLXCL_MainArea.CursorPos == FWLXCL_MainArea.CursorPosOld and FWLXCL_MainArea.Dataref_Errors == "" then -- Item is to be evaluated
                        if FWLXCL_Evaluate_Condition_Tree(FWLXCL_Checklist_Pages[FWLXCL_MainArea.ClistNum][i][4]) and FWLXCL_Checklist_Pages[FWLXCL_MainArea.ClistNum][i][1][2] ~= 1 then FWLXCL_Checklist_Pages[FWLXCL_MainArea.ClistNum][i][1][2] = 1 end -- Evaluate the datarefs of the checklist item and if the result is true, check the item
                     end
                  end
                  if FWLXCL_MainArea.Dataref_Errors == "" then
                     FWLXCL_Checkable_Button(FWLXCL_MainArea.ClistNum,i,"A","Item dataref operations:\n"..FWLXCL_TableMergeAndPrint(FWLXCL_Checklist_Pages[FWLXCL_MainArea.ClistNum][i][4],",")) -- Draw a button to check this item or display its status
                  else
                     FWLXCL_Checkable_Button(FWLXCL_MainArea.ClistNum,i,"!","Item dataref errors:\n"..FWLXCL_MainArea.Dataref_Errors.."Fix the checklist or check this item manually!") -- Draw a button to check this item or display its status
                  end
               else -- Case: No datarefs, item must be checked manually
                  FWLXCL_Checkable_Button(FWLXCL_MainArea.ClistNum,i,"M","This item must be checked manually.") -- Draw a button to check this item or display its status
               end
            end
            imgui.NextColumn()
            -- LEFT COLUMN
            imgui.PushTextWrapPos(Column_Widths[2])
            FWLXCL_ChecklistText(FWLXCL_Checklist_Pages[FWLXCL_MainArea.ClistNum][i],2)
            imgui.PopTextWrapPos()
            imgui.NextColumn()
            -- RIGHT COLUMN
            imgui.PushTextWrapPos((FWLXCL_Window.W-40))
            FWLXCL_ChecklistText(FWLXCL_Checklist_Pages[FWLXCL_MainArea.ClistNum][i],3)
            imgui.PopTextWrapPos()
            imgui.NextColumn()
         elseif (FWLXCL_MainArea.LastCheckable == -1 or (i > FWLXCL_MainArea.LastItem and FWLXCL_MainArea.CursorPos > FWLXCL_MainArea.LastCheckable)) and FWLXCL_Query_Timer() then -- "sw_continue" and it's past the last item in the checklist and the cursor is past the last checkable item
            FWLXCL_MainArea.ActiveItem = "sw_continue"
            if FWLXCL_Checklist_Pages[FWLXCL_MainArea.ClistNum][i][4] ~= nil then -- Case: sw_continue has dataref conditions
               FWLXCL_MainArea.Dataref_Errors = FWLXCL_Populate_Dref_Helper(FWLXCL_Checklist_Pages[FWLXCL_MainArea.ClistNum][i][4])
               if FWLXCL_MainArea.Dataref_Errors == "" then
                  if FWLXCL_Evaluate_Condition_Tree(FWLXCL_Checklist_Pages[FWLXCL_MainArea.ClistNum][i][4]) then FWLXCL_AutoSwitch_Checklist(i) break end
               end
            else FWLXCL_AutoSwitch_Checklist(i) break end
         end
      end
      FWLXCL_Update_Timer()
   end
   imgui.Columns()
   --imgui.TextUnformatted("Cursor: "..FWLXCL_MainArea.CursorPos.." / "..FWLXCL_MainArea.LastCheckable)
   if FWLXCL_MainArea.Dataref_Errors ~= "" then
      imgui.Dummy(1,20)
      imgui.Separator()
      imgui.PushStyleColor(imgui.constant.Col.Text,FWLXCL_ImguiColors.Caution)
      imgui.TextUnformatted("Dataref errors found!\nActive Item: "..FWLXCL_MainArea.ActiveItem.."\nErrors:\n"..FWLXCL_MainArea.Dataref_Errors.."\nFix the checklist!")
      imgui.PopStyleColor(1)
      imgui.Separator()
   end
   --imgui.TextUnformatted(string.format("LC: %d, LI: %d, CP: %d, CPO: %d",FWLXCL_MainArea.LastCheckable,FWLXCL_MainArea.LastItem,FWLXCL_MainArea.CursorPos,FWLXCL_MainArea.CursorPosOld))
end
--[[ LIST INDEX ]]
local function FWLXCL_UI_IndexPage()
    for i=1,#FWLXCL_Checklist_Pages do
        if imgui.Button(FWLXCL_Checklist_Pages[i][1][1].."##"..i,(FWLXCL_Window.W-20),30) then
            FWLXCL_MainArea.Mode = "ClistPage"
            FWLXCL_MainArea.ClistNum = i
            FWLXCL_Init_Clist_Page(FWLXCL_MainArea.ClistNum)
        end
        FWLXCL_ItemTooltip("Open the \""..FWLXCL_Checklist_Pages[i][1][1].."\" checklist.")
        imgui.Dummy((FWLXCL_Window.W-20),5)
    end
end
--[[ Top Button Bar ]]
local function FWLXCL_UI_Top_Bar()
    -- [[ HEADER; Column width slider ]]
    imgui.Columns(2,nil,false)
    imgui.SetColumnWidth(0,30) imgui.SetColumnWidth(1,(FWLXCL_Window.W-60))
    if imgui.Button("E",20,20) then end
    FWLXCL_ItemTooltip("[Inop] Edit this page.")
    imgui.NextColumn()
    if FWLXCL_MainArea.Mode == "IndexPage" then
        if imgui.Button("RELOAD "..FWLXCL_ChecklistFile.." ("..(#FWLXCL_Checklist_Pages-1).." CHECKLISTS)",(FWLXCL_Window.W-80),20) then FWLXCL_Checklist_Reload() end
        FWLXCL_ItemTooltip("Click to reload "..FWLXCL_ChecklistFile)
    end
    if FWLXCL_MainArea.Mode == "ClistPage" then
        imgui.PushItemWidth((FWLXCL_Window.W-80))
        local changed, newVal = imgui.SliderFloat("##col_ratio",FWLXCL_GetTableValue(FWLXCL_ConfigVars,"ClistPage","ColumnRatio",2),0.2,0.9,"%.2f")
        if changed then FWLXCL_SetTableValue(FWLXCL_ConfigVars,"ClistPage","ColumnRatio",2,newVal) end
        imgui.PopItemWidth()
        FWLXCL_ItemTooltip("Set the fraction of the window width taken up by the left column.")
    end
    imgui.NextColumn()
    imgui.Columns()
end
--[[ Bottom Button Bar ]]
local function FWLXCL_UI_Bottom_Bar()
    local Buttons = {W=(FWLXCL_Window.W/3)-12,H=30}
    local ButtonText = {L="",L_TT="",C="",C_TT="",R="",R_TT=""}
    if FWLXCL_MainArea.Mode == "ClistPage" then
        if FWLXCL_MainArea.ClistNum > 1 then ButtonText.L = "Previous" ButtonText.L_TT = "Go to the previous checklist." else ButtonText.L = "[End]" ButtonText.L_TT = "Reached the first checklist." end
        ButtonText.C = "Index"
        ButtonText.C_TT = "Go to the checklist index."
        if FWLXCL_MainArea.ClistNum < #FWLXCL_Checklist_Pages then ButtonText.R = "Next" ButtonText.R_TT = "Go to the next checklist." else ButtonText.R = "[End]" ButtonText.R_TT = "Reached the last checklist." end
    else
        ButtonText.L = ""
        ButtonText.L_TT = "Nothing to do here."

        if FWLXCL_MainArea.ClistNum > 0 then ButtonText.C = "Back" ButtonText.C_TT = "Go back to the checklist." else ButtonText.C = "First CL" ButtonText.C_TT = "Go to the first Checklist." end
        ButtonText.R = ""
        ButtonText.R_TT = "Nothing to do here."
    end
    -- Previous page
    if imgui.Button(ButtonText.L,Buttons.W,Buttons.H) then
        if FWLXCL_MainArea.ClistNum > 1 then FWLXCL_MainArea.ClistNum = FWLXCL_MainArea.ClistNum - 1 end
    end
    FWLXCL_ItemTooltip(ButtonText.L_TT)
    imgui.SameLine()
    -- Index
    if imgui.Button(ButtonText.C,Buttons.W,Buttons.H) then
        if FWLXCL_MainArea.Mode == "ClistPage" then FWLXCL_MainArea.Mode = "IndexPage"
        elseif FWLXCL_MainArea.Mode == "IndexPage" then if FWLXCL_MainArea.ClistNum < 0 then FWLXCL_MainArea.ClistNum = 1 end FWLXCL_MainArea.Mode = "ClistPage" end
        FWLXCL_Window_Title()
    end
    FWLXCL_ItemTooltip(ButtonText.C_TT)
    imgui.SameLine()
    -- Next page
    if imgui.Button(ButtonText.R,Buttons.W,Buttons.H) then
        if FWLXCL_MainArea.ClistNum < #FWLXCL_Checklist_Pages then FWLXCL_MainArea.ClistNum = FWLXCL_MainArea.ClistNum + 1 end
    end
    FWLXCL_ItemTooltip(ButtonText.R_TT)
end
--[[

FWLXCHECKLIST WINDOW HANDLERS

]]
--[[ Refresh the window title ]]
function FWLXCL_Window_Title()
    if FWLXCL_MainArea.CListName ~= "" and FWLXCL_MainArea.Mode == "ClistPage" then
       float_wnd_set_title(FWLXCL_Window_ID,FWLXCL_UtilityName.." ("..FWLXCL_MainArea.CListName..")")
    else
       float_wnd_set_title(FWLXCL_Window_ID,FWLXCL_UtilityName)
    end
end
--[[ Show Window ]]
function FWLXCL_Window_Open()
    FWLXCL_Window.W = FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Window","Size_W",2)
    FWLXCL_Window.H = FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Window","Size_H",2)
    if FWLXCL_DR_VR_Status[0] == 0 then -- Check if X-Plane is in VR mode
        FWLXCL_Window.X = FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Window","Pos_X",2)
        FWLXCL_Window.Y = FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Window","Pos_Y",2)
    end
    -- Limit minimum width and height to default values
    if FWLXCL_Window.W == nil or FWLXCL_Window.W < FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Window_Defaults","Size_W",2) then FWLXCL_Window.W = FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Window_Defaults","Size_W",2) end
    if FWLXCL_Window.H == nil or FWLXCL_Window.H < FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Window_Defaults","Size_H",2) then FWLXCL_Window.H = FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Window_Defaults","Size_H",2) end
    --print(FWLXCL_Window.X..","..FWLXCL_Window.Y..","..FWLXCL_Window.W..","..FWLXCL_Window.H)
    -- Build the window
    FWLXCL_Window_ID = float_wnd_create(FWLXCL_Window.W,FWLXCL_Window.H,1,true)
    float_wnd_set_position(FWLXCL_Window_ID,FWLXCL_Window.X,FWLXCL_Window.Y)
    FWLXCL_Window_Title()
    float_wnd_set_imgui_builder(FWLXCL_Window_ID,"FWLXCL_Window_Build")
    float_wnd_set_onclose(FWLXCL_Window_ID, "FWLXCL_Window_Close")
    FWLXCL_SetTableValue(FWLXCL_ConfigVars,"Window","Open",2,1)
    if FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Verbose",0,2) == 1 then print("FWLXchecklist Window Opening") end
    FWLXCL_Menu_Watchdog(1)
    FWLXCL_ConfigFileWrite(FWLXCL_ConfigVars,FWLXCL_ConfigFile)
end
--[[ Hide Window ]]
function FWLXCL_Window_Close(FWLXCL_Window_ID)
    if FWLXCL_DR_VR_Status[0] == 0 then -- Check if X-Plane is in VR mode
        FWLXCL_SetTableValue(FWLXCL_ConfigVars,"Window","Pos_X",2,FWLXCL_Window.X) -- Store window x position
        FWLXCL_SetTableValue(FWLXCL_ConfigVars,"Window","Pos_Y",2,FWLXCL_Window.Y) -- Store window y position
    end
    FWLXCL_SetTableValue(FWLXCL_ConfigVars,"Window","Size_W",2,FWLXCL_Window.W) -- Store window width
    FWLXCL_SetTableValue(FWLXCL_ConfigVars,"Window","Size_H",2,FWLXCL_Window.H) -- Store window height
    if FWLXCL_Window_ID then float_wnd_destroy(FWLXCL_Window_ID) FWLXCL_Window_ID = nil end
    FWLXCL_SetTableValue(FWLXCL_ConfigVars,"Window","Open",2,0)
    if FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Verbose",0,2) == 1 then print("FWLXchecklist Window Closing") end
    FWLXCL_Menu_Watchdog(1)
    FWLXCL_ConfigFileWrite(FWLXCL_ConfigVars,FWLXCL_ConfigFile)
end
--[[ Toggle Window ]]
function FWLXCL_Window_Toggle()
    if FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Window","Open",2) == 0 then FWLXCL_Window_Open() else FWLXCL_Window_Close(FWLXCL_Window_ID) end
end
--[[

FWLXCHECKLIST CORE IMGUI WINDOW BUILDER

]]
--[[ Imgui window builder ]]
function FWLXCL_Window_Build(FWLXCL_Window_ID,xpos,ypos)
    --[[ Window properties ]]
    if FWLXCL_DR_VR_Status[0] == 0 then -- Check if X-Plane is in VR mode
       FWLXCL_Window.X = xpos -- Track window x position
       FWLXCL_Window.Y = ypos -- Track window x position
    end
    FWLXCL_Window.W = imgui.GetWindowWidth() -- Track window width
    FWLXCL_Window.H = imgui.GetWindowHeight() -- Track window height
    --[[ Window styling ]]
    imgui.PushStyleColor(imgui.constant.Col.Button,FWLXCL_ImguiColors.Passive)
    imgui.PushStyleColor(imgui.constant.Col.ButtonHovered,FWLXCL_ImguiColors.Active)
    imgui.PushStyleColor(imgui.constant.Col.ButtonActive,FWLXCL_ImguiColors.Active)
    imgui.PushStyleColor(imgui.constant.Col.Text,FWLXCL_ImguiColors.Text)
    imgui.PushStyleColor(imgui.constant.Col.TextSelectedBg,FWLXCL_ImguiColors.Active)
    imgui.PushStyleColor(imgui.constant.Col.FrameBg,FWLXCL_ImguiColors.Passive)
    imgui.PushStyleColor(imgui.constant.Col.FrameBgHovered,FWLXCL_ImguiColors.Active)
    imgui.PushStyleColor(imgui.constant.Col.FrameBgActive,FWLXCL_ImguiColors.Active)
    imgui.PushStyleColor(imgui.constant.Col.Header,FWLXCL_ImguiColors.Passive)
    imgui.PushStyleColor(imgui.constant.Col.HeaderActive,FWLXCL_ImguiColors.Active)
    imgui.PushStyleColor(imgui.constant.Col.HeaderHovered,FWLXCL_ImguiColors.Active)
    imgui.PushStyleColor(imgui.constant.Col.CheckMark,FWLXCL_ImguiColors.Text)
    imgui.PushTextWrapPos(FWLXCL_Window.W-30)
    --[[ Window Division ]]
    local FWLXCL_WinAreas = {Top=35, Bottom=35}
    if #FWLXCL_Checklist_Pages > 0 then
        --[[ TOP BAR ]]
        imgui.SetCursorPosY(10) -- Set cursor position to set top of first child window
        imgui.BeginChild("##TopBar",(FWLXCL_Window.W-20),FWLXCL_WinAreas.Top) -- Begin child window
            FWLXCL_UI_Top_Bar()
        imgui.EndChild() -- End of TOP BAR
        imgui.SetCursorPosY(FWLXCL_WinAreas.Top+10) -- Set cursor position to set top of second child window
        --[[ MAIN AREA ]]
        imgui.BeginChild("##MainArea",(FWLXCL_Window.W-20),(FWLXCL_Window.H - FWLXCL_WinAreas.Top - FWLXCL_WinAreas.Bottom - 30))
            --imgui.BeginChild("##MainArea",(FWLXCL_Window.W-20),(FWLXCL_Window.H - FWLXCL_WinAreas.Bottom - 30))
            if FWLXCL_MainArea.Mode == "" then FWLXCL_MainArea.Mode = "IndexPage" end
            if FWLXCL_MainArea.Mode == "IndexPage" then FWLXCL_UI_IndexPage() end
            if FWLXCL_MainArea.Mode == "ClistPage" then FWLXCL_UI_ClistPage() end
        imgui.EndChild()
        --[[ BOTTOM BAR ]]
        imgui.SetCursorPosY((FWLXCL_Window.H - FWLXCL_WinAreas.Bottom -10)) -- Set cursor position to set top of second child window
        imgui.BeginChild("##NavBar",(FWLXCL_Window.W-20),FWLXCL_WinAreas.Bottom)
            imgui.PushStyleColor(imgui.constant.Col.Button,FWLXCL_ImguiColors.Passive) -- Push button color because auto-checking items tend to overwrite them
            imgui.PushStyleColor(imgui.constant.Col.ButtonHovered,FWLXCL_ImguiColors.Active)
            imgui.PushStyleColor(imgui.constant.Col.ButtonActive,FWLXCL_ImguiColors.Active)
            FWLXCL_UI_Bottom_Bar()
            imgui.PopStyleColor(3)
        imgui.EndChild()
    else
        local button_h = 70
        imgui.SetCursorPosY((FWLXCL_Window.H / 2) - (button_h/2)) -- Set cursor position to set top of first child window
        if imgui.Button("Start New Checklist",(FWLXCL_Window.W-20),button_h) then end
        FWLXCL_ItemTooltip("No checklist for this aircraft was found. Click to start a new one.")
    end
    --[[ End Window Styling ]]
    imgui.PopStyleColor(12)
    imgui.PopTextWrapPos()
--[[ End of Imgui Window ]]
end
--[[

FWLXCHECKLIST FUNCTIONS

]]
--[[ Core, timed FWLXchecklist logic]]
function FWLXCL_Main_Loop()
   FWLXCL_Menu_Watchdog(1)
   -- Auto-hide FWLXCL window in external views when the option is enabled.
   if FWLXCL_Window_ID ~= nil then
      if not float_wnd_is_popped(FWLXCL_Window_ID) and FWLXCL_GetTableValue(FWLXCL_ConfigVars,"HideInExt",0,2) == 1 then
         if FWLXCL_DR_Ext_View[0] == 0 and FWLXCL_Window.Auto_Closed == 1 then float_wnd_set_visible(FWLXCL_Window_ID,1) FWLXCL_Window.Auto_Closed = 0 end
         if FWLXCL_DR_Ext_View[0] == 1 and float_wnd_get_visible(FWLXCL_Window_ID) then float_wnd_set_visible(FWLXCL_Window_ID,0) FWLXCL_Window.Auto_Closed = 1 end
      end
   end
end
