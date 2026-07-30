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
    {"HideInExt",1}, -- Auto-Hide FWLXCL in external views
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

local Error_String = "FWLXCL WARNING: Dataref evaluation string in line %d not parsed due to %s: %s"

--[[ Tests a dataref string for formatting, disassembles it and stores every "x:y" evaluation in a nested table.
Disclaimer: This is mostly AI generated code from Ecosia AI, with bugfixes by Lumo AI! ]]
local function Dataref_String_To_Table(in_string,numline)
   local reject_result = false -- Will flip when any error is encountered
   -- Remove all whitespace from the expression
   trimmed_str = in_string:gsub("%s+", "")
   -- This function validates the number of arguments in a function call
   local function validate_function_args(func_name, args_str)
      local arg_count = 0
      local in_arg = false
      local escaped = false

      -- Count the number of arguments (split by commas, ignoring escaped commas)
      for i = 1, #args_str do
         local c = args_str:sub(i, i)
         if c == '\\' then
               escaped = not escaped
         elseif c == ',' and not escaped then
               arg_count = arg_count + 1
               in_arg = false
         else
               in_arg = true
         end
         if escaped then escaped = false end
      end
      if in_arg then arg_count = arg_count + 1 end

      -- Validate the argument count
      if func_name == "closer_than" and arg_count ~= 3 then
         print(string.format(Error_String,numline,"wrong number of arguments (required:3) for 'closer_than'",in_string))
         return false
      elseif (func_name == "step" or func_name == "round") and arg_count ~= 1 then
         print(string.format(Error_String,numline,"wrong number of arguments  (required:1) for step/round",in_string))
         return false
      end
      return true
   end

   -- Helper function to parse a single term (e.g., "my/dataref/1:>1")
   local function parse_term(term)
      local delimiter_pos = term:find(":")
      if not delimiter_pos then
         print(string.format(Error_String,numline,"a missing ':'",in_string))
         return nil
      end
      local variable = term:sub(1, delimiter_pos - 1)
      local evaluation = term:sub(delimiter_pos + 1)
      if #evaluation == 0 then
         print(string.format(Error_String,numline,"a missing evaluation after ':'",in_string))
         return nil
      end

      -- Check if the evaluation is a function call
      local open_paren = evaluation:find("%(")
      if open_paren then
         local close_paren = evaluation:find("%)", open_paren)
         if not close_paren then
            print(string.format(Error_String,numline,"unclosed brackets in 'closer_than'/'step'/'round'",in_string))
            return nil
         end
         local func_name = evaluation:sub(1, open_paren - 1)
         local args_str = evaluation:sub(open_paren + 1, close_paren - 1)
         if not validate_function_args(func_name, args_str) then
            return nil
         end
      end

      return {variable, evaluation}
   end

   -- Recursive function to parse the expression
   local function parse(expr_part)
      local result = {}
      local i = 1
      local reject = false
      while i <= #expr_part do
         local c = expr_part:sub(i, i)
         if c == "(" then
            -- Find the matching closing bracket
            local bracket_count = 1
            local j = i + 1
            while j <= #expr_part and bracket_count > 0 do
               local char = expr_part:sub(j, j)
               if char == "(" then
                  bracket_count = bracket_count + 1
               elseif char == ")" then
                  bracket_count = bracket_count - 1
               end
               j = j + 1
            end
            if bracket_count ~= 0 then
               print(string.format(Error_String,numline,"mismatched brackets (opening without closing)",in_string))
               return nil -- Terminate function
            end
            -- Recursively parse the sub-expression inside the brackets
            local sub_expr = expr_part:sub(i + 1, j - 2)
            local parsed_sub_expr = parse(sub_expr)
            table.insert(result, parsed_sub_expr)
            i = j
         elseif c == ")" then
            print(string.format(Error_String,numline,"mismatched brackets (closing without opening)",in_string))
            return nil -- Terminate function
         elseif c == "&" or c == "|" then -- Check for "&&" or "||"
            if i + 1 <= #expr_part and expr_part:sub(i + 1, i + 1) == c then
               table.insert(result, c .. c)
               i = i + 2
            else
               print(string.format(Error_String,numline,"an invalid logical operator",in_string))
               return nil  -- Terminate function
            end
         else
            -- Parse a term (e.g., "my/dataref/1:>1" or "my/dataref/1:closer_than(some/other/dataref/1,some/other/dataref/2,0.05)")
            local term_end = i
            while term_end <= #expr_part do
               local char = expr_part:sub(term_end, term_end)
               if char == "(" then
                  -- Handle function calls with arguments
                  local open_paren = term_end
                  local close_paren = open_paren
                  local paren_count = 1
                  repeat
                        close_paren = close_paren + 1
                        local inner_char = expr_part:sub(close_paren, close_paren)
                        if inner_char == "(" then
                           paren_count = paren_count + 1
                        elseif inner_char == ")" then
                           paren_count = paren_count - 1
                        end
                  until paren_count == 0 or close_paren > #expr_part
                  if paren_count ~= 0 then
                     print(string.format(Error_String,numline,"mismatched brackets",in_string))
                     return nil -- Terminate function
                  end
                  term_end = close_paren
               else
                  -- Determine if this character is a boundary that stops the term
                  local is_boundary = false
                  if char == ")" then
                     is_boundary = true
                  elseif char == "&" then
                     if term_end + 1 <= #expr_part and expr_part:sub(term_end + 1, term_end + 1) == "&" then -- Only stop if it's part of "&&". Single '&' is invalid but breaks the term so outer loop catches it.
                        is_boundary = true
                     else
                        is_boundary = true -- Single &: Stop here so outer loop can flag the error
                     end
                  elseif char == "|" then -- Only stop if it's part of "||". If it's a single "|", it is a RANGE separator, so DO NOT stop.
                     if term_end + 1 <= #expr_part and expr_part:sub(term_end + 1, term_end + 1) == "|" then
                        is_boundary = true
                     else -- Single |: Continue parsing the term
                        is_boundary = false
                     end
                  end

                  if is_boundary then
                     break
                  end
               end
               term_end = term_end + 1
            end
            local term = expr_part:sub(i, term_end - 1)
            if #term > 0 then
               local term_parsed = parse_term(term)
               if term_parsed ~= nil then table.insert(result,term_parsed) else reject_result = true end
            end
            i = term_end
         end
      end
      -- Return nil if any error was encountered
      if reject_result == false then
         -- Fix needlessly double nested tables
         if #result == 1 and type(result[1]) == "table" and #result[1] == 2 then
            return result[1]
         end
         return result
      else
         return nil
      end
   end

   return parse(trimmed_str)
end
--[[ Parses a clist.txt file ]]
function FWLXCL_ChecklistParse(inputfile)
   local file = io.open(AIRCRAFT_PATH..inputfile,"r")
   if file then -- File exists
      local i = 0
      for line in file:lines() do
      i=i+1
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
               --print(FWLXCL_TableMergeAndPrint(FWLXCL_Checklist_Colors[#FWLXCL_Checklist_Colors]))
         end
         -- Pick up a start of a checklist page or section
         if string.match(line,"^sw_checklist:") then
               local splitline = FWLXCL_SplitString(line,"([^:]+)") -- Split the entire line
               if #splitline == 3 then -- Three items means a new section
                  FWLXCL_Checklist_Pages[#FWLXCL_Checklist_Pages+1] = {{tostring(splitline[3]),tostring(splitline[2])}} -- Add a new section to the checklist table with the very first item being the name
                  --print(FWLXCL_Checklist_Pages[#FWLXCL_Checklist_Pages][1])
               end
         end
         -- START ITEM LINES: Pick up checklist items, i.e. sw_item* (incl. void and _c, etc.), sw_show, sw_continue
         if FWLXCL_Checklist_Pages[#FWLXCL_Checklist_Pages] ~= nil and (string.match(line,"^sw_item:") or string.match(line,"^sw_item_c:") or string.match(line,"^sw_itemvoid:") or string.match(line,"^sw_itemvoid_c:") or string.match(line,"^sw_continue:")) then
               if string.find(line,":") ~= nil then -- Insurance against malformatted lines
                  local temptable = {{"",-1},"",""} -- Directive, left side, right side, after that all datarefs in a separate table
                  -- 1) LINE DIRECTIVE :
                  temptable[1][1] = string.sub(line,1,string.find(line,":")-1) -- Line element 1: sw_ directive until the first ":"
                  if temptable[1][1] == "sw_item" or temptable[1][1] == "sw_item_c" then temptable[1][2] = 0 end -- Change variable for the item state if it's a checkable item'
                  local line_rest1 = string.sub(line,string.find(line,":")+1) -- Remainder of the original line
                  -- 2 & 3) ITEM (LEFT SIDE) | CHECK (RIGHT SIDE)
                  if temptable[1][1] ~= "sw_continue" and temptable[1][1] ~= "sw_show" then
                     if string.find(line_rest1,"|") ~= nil then -- Only proceed if there is a line rest, do not parse sw_continue and sw_show
                        temptable[2] = string.sub(line_rest1,1,string.find(line_rest1,"|")-1) -- Line element 2: Between the first ":" and the "|"
                        local line_rest2 = string.sub(line_rest1,string.find(line_rest1,"|")+1) -- Extract string after the "|"
                        if string.find(line_rest2,":") ~= nil then -- Only proceed if there is a line rest
                           temptable[3] = string.sub(line_rest2,1,string.find(line_rest2,":")-1) -- Line element 3: Between the "|" and the next ":"
                           local line_rest3 = string.sub(line_rest2,string.find(line_rest2,":")+1) -- Extract string after the ":"
                           -- 4) DATAREFS AND OPERATORS
                           if line_rest3 ~= "" then -- Handle the dataref part of the lines
                              local some_table = Dataref_String_To_Table(line_rest3,i)
                              if some_table ~= nil then
                                 --print(FWLXCL_TableMergeAndPrint(some_table,","))
                                 table.insert(temptable,some_table)
                              end
                           end
                        else
                           if line_rest2 ~= "" then temptable[3] = line_rest2 end -- Any remainders that are not empty strings are added as the second element
                        end
                     else
                        temptable[2] = line_rest1 -- Collect the remainder of the original line
                        temptable[3] = "" -- Add an empty string in the right column
                     end
                  elseif line_rest1 ~= "" then -- Handle sw_continue and sw_show, if thesee have a line rest
                     if temptable[1][1] == "sw_continue" then
                        if string.find(line_rest1,":") ~= nil then -- Check if the line rest contains one or more datarefs
                           temptable[2] = string.sub(line_rest1,1,string.find(line_rest1,":")-1) -- Line element 2: Between the first ":" and the next ":"
                           local dref_string = string.sub(line_rest1,string.find(line_rest1,":")+1) -- Extract string after the ":"
                           if dref_string ~= "" then -- Handle the dataref part of the line
                              local some_table = Dataref_String_To_Table(dref_string,i)
                              if some_table ~= nil then
                                 --print(FWLXCL_TableMergeAndPrint(some_table,","))
                                 table.insert(temptable,some_table)
                              end
                           end
                        else
                           temptable[2] = line_rest1 -- Collect the remainder of the original line
                        end
                     else temptable[2] = line_rest1 end -- Any remainders that are not empty strings are added as the second element
                  end
                  -- DONE PARSING
                  --print(FWLXCL_TableMergeAndPrint(temptable))
                  --FWLXCL_Checklist_Pages[#FWLXCL_Checklist_Pages][#FWLXCL_Checklist_Pages[#FWLXCL_Checklist_Pages]+1]
                  table.insert(FWLXCL_Checklist_Pages[#FWLXCL_Checklist_Pages],temptable)
               end
         elseif FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Verbose",0,2) == 1 and not string.match(line,"^sw_checklist:") and not string.match(line,"") then
            print("FWLXCL Warning: Line "..i.." rejected due to bad formatting: "..line)
         end -- End ITEM LINES
      end
      end
      file:close()
      if FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Verbose",0,2) == 1 then
      if i ~= nil and i > 0 then print("FWLXCL: Checklist "..inputfile.." parsed")
      else print("FWLXCL: Failed to parse "..inputfile) end
      end
   else
   print("FWLXCL: Error opening "..inputfile)
   end
end

