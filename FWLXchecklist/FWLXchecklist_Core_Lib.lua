--[[

Library file for FWLXchecklist.lua
Licensed under the EUPL v1.2: https://eupl.eu/

]]
--[[

VARIABLES

]]
FWLXCL_UtilityName = "FWLXchecklist"   -- Name of the script
FWLXCL_ConfigFile = MODULES_DIRECTORY.."FWLXchecklist/z_Config.cfg" -- Path to config file
FWLXCL_ChecklistFile = ""
-- Configuration variables for FWLXchecklist
FWLXCL_ConfigVars = {
    {"ClistPage",
        {"ColumnRatio",0.75},   -- The ratio of left to right column of the checklist window's width
    },
    {"Window",                  -- Current values for the window
        {"Pos_X",100},          -- Position X (from left edge of window)
        {"Pos_Y",410},          -- Position Y (from bottom of window)
        {"Size_W",500},         -- Size Width
        {"Size_H",600},         -- Size Height
        {"Open",1},             -- Is the window open?
    },
    {"Window_Defaults",         -- Default values for the window
        {"Pos_X",100},          -- Position X (from left edge of window)
        {"Pos_Y",410},          -- Position Y (from bottom of window)
        {"Size_W",500},         -- Size Width
        {"Size_H",600},         -- Size Height
    },
    {"AutoCheck",1}, -- Auto-Check Items
    {"NoVRTooltips",0}, -- Suppress tooltips in VR
    {"Verbose",1}, -- Verbose output (to developer console)
}
--[[ The container for FWLXCL color definition: {{white,1.0,1.0,1.0},{red,0.5,0.5,0.5},...} ]]
FWLXCL_Checklist_Colors = {}
--[[ The container for FWLXCL checklist: {
{{"Section name", "Name of first page"},
{{sw_..,value},left side, right side,{"dataref evaluation string","comparator","dataref evaluation string","comparator",...}},
{{sw_..,value},left side, right side,{"dataref evaluation string","comparator","dataref evaluation string","comparator",...}},
...
}
]]
FWLXCL_Checklist_Pages = {}
--[[

LUA FOREIGN FUNCTION INTERFACE (FFI)

]]
FWLXCL_XPLM = nil                              -- Define namespace for XPLM library
if SYSTEM == "IBM" then FWLXCL_XPLM = FWLXCL_ffi.load("XPLM_64")  -- Windows 64bit
    elseif SYSTEM == "LIN" then FWLXCL_XPLM = FWLXCL_ffi.load("Resources/plugins/XPLM_64.so")  -- Linux 64bit (Requires "Resources/plugins/" for some reason)
    elseif SYSTEM == "APL" then FWLXCL_XPLM = FWLXCL_ffi.load("Resources/plugins/XPLM.framework/XPLM") -- 64bit MacOS (Requires "Resources/plugins/" for some reason)
    else return
end
if FWLXCL_XPLM ~= nil then print(string.format("FWLXchecklist FFI successfully initialized for %s",FWLXCL_ffi.os)) end
-- C definitions for the FFI
FWLXCL_ffi.cdef([[
    /* XPLMUtilities */
    typedef void *XPLMCommandRef;
    /* XPLMMenus */
    typedef int XPLMMenuCheck;
    typedef void *XPLMMenuID;
    typedef void (*XPLMMenuHandler_f)(void *inMenuRef,void *inItemRef);
    XPLMMenuID XPLMFindPluginsMenu(void);
    XPLMMenuID XPLMFindAircraftMenu(void);
    XPLMMenuID XPLMCreateMenu(const char *inName, XPLMMenuID inParentMenu, int inParentItem, XPLMMenuHandler_f inHandler,void *inMenuRef);
    void XPLMDestroyMenu(XPLMMenuID inMenuID);
    void XPLMClearAllMenuItems(XPLMMenuID inMenuID);
    int XPLMAppendMenuItem(XPLMMenuID inMenu,const char *inItemName,void *inItemRef,int inDeprecatedAndIgnored);
    int XPLMAppendMenuItemWithCommand(XPLMMenuID inMenu,const char *inItemName,XPLMCommandRef inCommandToExecute);
    void XPLMAppendMenuSeparator(XPLMMenuID inMenu);
    void XPLMSetMenuItemName(XPLMMenuID inMenu,int inIndex,const char *inItemName,int inForceEnglish);
    void XPLMCheckMenuItem(XPLMMenuID inMenu,int index,XPLMMenuCheck inCheck);
    void XPLMCheckMenuItemState(XPLMMenuID inMenu,int index,XPLMMenuCheck *outCheck);
    void XPLMEnableMenuItem(XPLMMenuID inMenu,int index,int enabled);
    void XPLMRemoveMenuItem(XPLMMenuID inMenu,int inIndex);
    /* XPLMDataAccess */
    typedef void *XPLMDataRef;
    typedef int XPLMDataTypeID;
    XPLMDataRef XPLMFindDataRef(const char *inDataRefName);
    XPLMDataTypeID XPLMGetDataRefTypes(XPLMDataRef inDataRef);
    int XPLMCanWriteDataRef(XPLMDataRef inDataRef);
    int XPLMGetDatai(XPLMDataRef inDataRef);
    void XPLMSetDatai(XPLMDataRef inDataRef,int inValue);
    float XPLMGetDataf(XPLMDataRef inDataRef);
    void XPLMSetDataf(XPLMDataRef inDataRef,float inValue);
    double XPLMGetDatad(XPLMDataRef inDataRef);
    void XPLMSetDatad(XPLMDataRef inDataRef,double inValue);
    int XPLMGetDatavi(XPLMDataRef inDataRef,int *outValues,int inOffset,int inMax);
    void XPLMSetDatavi(XPLMDataRef inDataRef,int *inValues,int inoffset,int inCount);
    int XPLMGetDatavf(XPLMDataRef inDataRef,int *outValues,int inOffset,int inMax);
    void XPLMSetDatavf(XPLMDataRef inDataRef,float *inValues,int inoffset,int inCount);
    int XPLMGetDatab(XPLMDataRef inDataRef,void *outValue,int inOffset,int inMaxBytes);
    void XPLMSetDatab(XPLMDataRef inDataRef,void *inValue,int inOffset,int inLength);
    ]])
--[[

TABLE ACCESSOR FUNCTION LIBRARY

]]
--[[ Accessor: Get indexed sub-table value by finding the value in first field, consider further subtables ]]
function FWLXCL_GetTableValue(inputtable,target,subtabtarget,index)
    for i=1,#inputtable do
        if inputtable[i][1] == target then
            if subtabtarget == nil or subtabtarget == 0 then
                return inputtable[i][index]
            end
            if type(subtabtarget) == "number" and subtabtarget > 0 then
                --print(target..","..subtabtarget..","..index)
                return inputtable[i][subtabtarget][index]
            end
            if type(subtabtarget) == "string" and subtabtarget ~= nil then
                for j=2,#inputtable[i] do
                    if inputtable[i][j][1] == subtabtarget then
                        return inputtable[i][j][index]
                    end
                end
            end
        end
    end
end
--[[ Accessor: Set indexed sub-table value by finding the target value in first field, consider further subtables ]]
function FWLXCL_SetTableValue(outputtable,target,subtabtarget,index,newvalue)
    for i=1,#outputtable do
        if outputtable[i][1] == target then
            if subtabtarget == nil or subtabtarget == 0 then
                outputtable[i][index] = newvalue
            end
            if type(subtabtarget) == "number" and subtabtarget > 0 then
                outputtable[i][subtabtarget][index] = newvalue
            end
            if type(subtabtarget) == "string" and subtabtarget ~= nil then
                for j=2,#outputtable[i] do
                    if outputtable[i][j][1] == subtabtarget then
                        outputtable[i][j][index] = newvalue
                    end
                end
            end
        end
    end
end
--[[ Accessor: Merges subtables for printing ]]
function FWLXCL_TableMergeAndPrint(intable,delimiter)
    local tmp = {}
    if delimiter == nil then delimiter = "," end
    for i=1,#intable do
        if type(intable[i]) == "table" then
            tmp[i] = { }
            for j=1,#intable[i] do
                if type(intable[i][j]) == "table" then
                    tmp[i][j] = { }
                    for k=1,#intable[i][j] do
                        if type(intable[i][j][k]) == "table" then
                            tmp[i][j][k] = tostring("{"..table.concat(intable[i][j][k],delimiter).."}")
                        else
                            tmp[i][j][k] = tostring(intable[i][j][k])
                        end
                    end
                    tmp[i][j] = tostring("{"..table.concat(tmp[i][j],delimiter).."}")
                else
                    tmp[i][j] = tostring(intable[i][j])
                end
            end
            tmp[i] = tostring("{"..table.concat(tmp[i],delimiter).."}")
        else
            tmp[i] = tostring(intable[i])
        end
    end
    return tostring(table.concat(tmp,delimiter))
end
--[[

FILE READING AND WRITING

]]
--[[ Splits a line at the designated delimiter, returns a table ]]
function FWLXCL_SplitString(input,delim)
    local output = {}
    --print("Line splitting in: "..input)
    for i in string.gmatch(input,delim) do table.insert(output,i) end
    --print("Line splitting out: "..table.concat(output,",",1,#output))
    return output
end
--[[ Writes a configuration file to disk ]]
function FWLXCL_ConfigFileWrite(inputtable,outputfile)
    --if FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Verbose",0,2) == 1 then print("FWLXchecklist config file write start") end
    -- Start writing to output file
    file = io.open(outputfile,"w")
    file:write("FWLXchecklist configuration updated on ",os.date("%x, %H:%M:%S"),"\n")
    file:write("\n")
    for j=1,#inputtable do
        for k=1,#inputtable[j] do
            if type(inputtable[j][k]) == "string" or type(inputtable[j][k]) == "number" then file:write(inputtable[j][k]..":"..type(inputtable[j][k])) end
            if type(inputtable[j][k]) == "table" then
                file:write("{")
                for l=1,#inputtable[j][k] do
                    file:write(inputtable[j][k][l]..":"..type(inputtable[j][k][l]))
                    if l < #inputtable[j][k] then file:write(";") end
                end
                file:write("}")
            end
            if k < #inputtable[j] then file:write(",") else file:write("\n") end
        end
    end
    if FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Verbose",0,2) == 1 then
        if file:seek("end") > 0 then print("FWLXchecklist configuration file written") else print("FWLXchecklist failed to write configuration file to "..outputfile) end
    end
    file:close()
end
--[[ Reads a configuration file from disk ]]
function FWLXCL_ConfigFileRead(inputfile,outputtable)
    local file = io.open(inputfile,"r")
    if file then -- File exists
        --if FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Verbose",0,2) == 1 then print("FWLXchecklist config file read start") end
        local i = 0
        for line in file:lines() do
            local temptable = {}
            local splitline = FWLXCL_SplitString(line,"([^,]+)")
            for j=1,#splitline do
                if string.match(splitline[j],"{") then -- Handle tables
                    local tempsubtable = {}
                    local splittable = FWLXCL_SplitString(splitline[j],"{(.*)}") -- Strip brackets
                    local splittableelements = FWLXCL_SplitString(splittable[1],"([^;]+)") -- Split at ;
                    for k=1,#splittableelements do
                        local substringtemp = FWLXCL_SplitString(splittableelements[k],"([^:]+)")
                        if substringtemp[2] == "string" then tempsubtable[k] = tostring(substringtemp[1]) end
                        if substringtemp[2] == "number" then tempsubtable[k] = tonumber(substringtemp[1]) end
                    end
                    temptable[j] = tempsubtable
                    --print("Table: "..table.concat(temptable[j-1],"-"))
                else -- Handle regular variables
                    local substringtemp = FWLXCL_SplitString(splitline[j],"([^:]+)")
                    if substringtemp[2] == "string" then substringtemp[1] = tostring(substringtemp[1]) end
                    if substringtemp[2] == "number" then substringtemp[1] = tonumber(substringtemp[1]) end
                    temptable[j] = substringtemp[1]
                end
            end
            --print(FWLXCL_TableMergeAndPrint(temptable))
            -- Find matching line in output table
            for m=1,#outputtable do
                -- Handle string at index 1
                if type(temptable[1]) ~= "table" and temptable[1] == outputtable[m][1] then
                    --print("Old:\n"..FWLXCL_TableMergeAndPrint(outputtable[m]))
                    for n=2,#temptable do
                        outputtable[m][n] = temptable[n]
                    end
                    --print("New:\n"..FWLXCL_TableMergeAndPrint(outputtable[m]))
                elseif type(temptable[1]) == "table" and temptable[1][1] == outputtable[m][1][1] then
                    --print("Old:\n"..FWLXCL_TableMergeAndPrint(outputtable[m]))
                    for n=1,#temptable do
                        outputtable[m][n] = temptable[n]
                    end
                    --print("New:\n"..FWLXCL_TableMergeAndPrint(outputtable[m]))
                end
            end
            i = i+1
        end
        file:close()
        if FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Verbose",0,2) == 1 then
            if i ~= nil and i > 0 then print("FWLXchecklist configuration file read") else print("FWLXchecklist failed to read configuration file from "..inputfile) end
        end
    elseif FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Verbose",0,2) == 1 then print("FWLXchecklist configuration file not found at "..inputfile) end
end
--[[ Splits a line at the designated delimiter, returns a table ]]
function FWLXCL_SplitString(input,delim)
    local output = {}
    --print("Line splitting in: "..input)
    for i in string.gmatch(input,delim) do table.insert(output,i) end
    --print("Line splitting out: "..table.concat(output,",",1,#output))
    return output
end
 --[[ Gets a list of files from a directory using the specified filter and outputs them to a table ]]
function FWLXCL_GetFileList(inputdir,filter)
    local temptable = directory_to_table(inputdir)
    local out_table = { }
    --print(table.concat(temptable,","))
    if temptable ~= nil then
        for i=1,#temptable do
            if string.find(temptable[i],filter) then
                out_table[#out_table+1] = temptable[i]
            end
        end
        --print(table.concat(out_table,", "))
    end
    return out_table
end
--[[ Parses a clist.txt file ]]
function FWLXCL_ChecklistParse(inputfile)
    local file = io.open(AIRCRAFT_PATH..inputfile,"r")
    if file then -- File exists
        local i = 0
        for line in file:lines() do
        if string.match(line,"^[^#]") then -- Line must not be a comment
            line = line:gsub("[\r\n]","") -- Remove carriage returns and new lines
            -- Pick up color definitions
            if string.match(line,"^sw_define_colour:") then
                local splitline = FWLXCL_SplitString(line,"([^:]+)") -- Split the entire line
                FWLXCL_Checklist_Colors[#FWLXCL_Checklist_Colors+1] = {tostring(splitline[2]),1.0,1.0,1.0} -- Add new color definition table with a sub-table for the RGBA values
                local splitcolorvals = FWLXCL_SplitString(splitline[3],"([^,]+)") -- Split the color values
                for j=1,#splitcolorvals do -- Add
                    FWLXCL_Checklist_Colors[#FWLXCL_Checklist_Colors][j+1] = string.gsub(splitcolorvals[j],"%s+","")
                    FWLXCL_Checklist_Colors[#FWLXCL_Checklist_Colors][j+1] = tonumber(FWLXCL_Checklist_Colors[#FWLXCL_Checklist_Colors][j+1])
                end
                --logMsg(FWLXCL_TableMergeAndPrint(FWLXCL_Checklist_Colors[#FWLXCL_Checklist_Colors]))
            end
            -- Pick up a start of a checklist page or section
            if string.match(line,"^sw_checklist:") then
                local splitline = FWLXCL_SplitString(line,"([^:]+)") -- Split the entire line
                if #splitline == 3 then -- Three items means a new section
                    FWLXCL_Checklist_Pages[#FWLXCL_Checklist_Pages+1] = {{tostring(splitline[3]),tostring(splitline[2])}} -- Add a new section to the checklist table with the very first item being the name
                    --logMsg(FWLXCL_Checklist_Pages[#FWLXCL_Checklist_Pages][1])
                end
            end
            -- START ITEM LINES: Pick up checklist items, i.e. sw_item* (incl. void and _c, etc.), sw_show, sw_continue
            if FWLXCL_Checklist_Pages[#FWLXCL_Checklist_Pages] ~= nil and string.match(line,"^sw_item") or string.match(line,"^sw_show") or string.match(line,"^sw_continue") then
                local temptable = {{"",-1},"",""} -- Directive, left side, right side, after that all datarefs in a separate table
                -- 1) LINE DIRECTIVE :
                temptable[1][1] = string.sub(line,1,string.find(line,":")-1) -- Line element 1: sw_ directive until the first ":"
                if temptable[1][1] == "sw_item" or temptable[1][1] == "sw_item_c" then temptable[1][2] = 0 end -- Change variable for the item state if it's a checkable item'
                local line_rest1 = string.sub(line,string.find(line,":")+1) -- Remainder of the original line
                -- 2 & 3) ITEM (LEFT SIDE) | CHECK (RIGHT SIDE)
                if string.find(line_rest1,"|") ~= nil then -- Only proceed if there is a line rest
                    temptable[2] = string.sub(line_rest1,1,string.find(line_rest1,"|")-1) -- Line element 2: Between the first ":" and the "|"
                    local line_rest2 = string.sub(line_rest1,string.find(line_rest1,"|")+1) -- Extract string after the "|"
                    if string.find(line_rest2,":") ~= nil then -- Only proceed if there is a line rest
                    temptable[3] = string.sub(line_rest2,1,string.find(line_rest2,":")-1) -- Line element 3: Between the "|" and the next ":"
                    local line_rest3 = string.sub(line_rest2,string.find(line_rest2,":")+1) -- Extract string after the ":"
                    -- 4) DATAREFS AND OPERATORS
                    if line_rest3 ~= "" then -- Handle the dataref part of the lines
                        line_rest3 = (string.gsub(line_rest3, "^%s*(.-)%s*$", "%1")) -- Trim leading and trailing whitespace from input line
                        -- Split input line rest at the "&&" or "||" operators
                        local parts = {} -- Stores each condition part
                        local operators = {} -- Stores operators between parts
                        local current = line_rest3 -- Working copy of line rest
                        while true do -- Loop through line rest
                            -- Find positions of && and || operators
                            local andPos = string.find(current, "&&")
                            local orPos = string.find(current, "||")
                            local splitPos, operator = nil, nil
                            -- Determine which operator comes first in the loop (if both exist)
                            if andPos and orPos then
                                splitPos = andPos < orPos and andPos or orPos
                                operator = andPos < orPos and "&&" or "||"
                            elseif andPos then
                                splitPos, operator = andPos, "&&"
                            elseif orPos then
                                splitPos, operator = orPos, "||"
                            else
                                break -- No more operators found, exit loop
                            end
                            table.insert(parts, string.sub(current, 1, splitPos - 1)) -- Store part before operator
                            table.insert(operators, operator) -- Store the operator itself
                            current = string.sub(current, splitPos + #operator) -- Continue with remaining text after operator
                        end
                        table.insert(parts, current) -- Add final part (after last operator)
                        -- Parse each part into a {dataref, value} table
                        local temptable2 = {}
                        for i, part in ipairs(parts) do
                            part = string.gsub(part, "^%(", "")  -- Remove opening (, if present
                            part = string.gsub(part, "%)$", "")  -- Remove closing ), if present
                            --[[
                            -- Find position of last ":" (separator between dataref and value)
                            local colonPos = nil
                            for j = 1, #part do
                                if string.sub(part, j, j) == ":" then colonPos = j end
                            end
                            -- Extract the dataref and value from the part
                            if colonPos then
                                local dataref = string.sub(part, 1, colonPos - 1)
                                local valuePart = string.sub(part, colonPos + 1)
                                table.insert(temptable2,{tostring(dataref),tostring(valuePart)}) -- Create nested table {path, value}
                            else
                                table.insert(temptable2,{tostring(part),""}) -- No ":" found, store whole part as path with nil value
                            end
                            ]]
                            table.insert(temptable2,tostring(part))
                            -- Add operator after each part (except the last one)
                            if i <= #operators then
                                table.insert(temptable2, operators[i])
                            end
                        end
                        --logMsg(FWLXCL_TableMergeAndPrint(temptable2))
                        table.insert(temptable,temptable2)
                    end
                    else
                    if line_rest2 ~= "" then temptable[3] = line_rest2 end -- Any remainders that are not empty strings are added as the second element
                    end
                else
                    if line_rest1 ~= "" then temptable[2] = line_rest1 end -- Any remainders that are not empty strings are added as the second element
                end
                -- DONE PARSING; SAVE THE CLEANUP FOR LATER
                --logMsg(FWLXCL_TableMergeAndPrint(temptable))
                --FWLXCL_Checklist_Pages[#FWLXCL_Checklist_Pages][#FWLXCL_Checklist_Pages[#FWLXCL_Checklist_Pages]+1]
                table.insert(FWLXCL_Checklist_Pages[#FWLXCL_Checklist_Pages],temptable)
                --logMsg(FWLXCL_TableMergeAndPrint(FWLXCL_Checklist_Pages[#FWLXCL_Checklist_Pages][#FWLXCL_Checklist_Pages[#FWLXCL_Checklist_Pages]]))
            end -- End ITEM LINES
        end
        i=i+1
        end
        file:close()
        if FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Verbose",0,2) == 1 then
        if i ~= nil and i > 0 then logMsg("FWLXCL: Checklist "..inputfile.." parsed")
        else logMsg("FWLXCL: Failed to parse "..inputfile) end
        end
    else
    logMsg("FWLXCL: Error opening "..inputfile)
    end
end

