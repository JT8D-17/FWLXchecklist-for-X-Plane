--[[

Library file for FWLXchecklist.lua
Licensed under the EUPL v1.2: https://eupl.eu/

Disclaimer: Contains AI generated code from Ecosia AI (Mistral) and Lumo AI (various models)!

]]
--[[

VARIABLES

]]
--[[

DATAREFS

]]
local FWLXCL_DR_Paused = dataref_table("sim/time/paused")
local FWLXCL_Dataref_Helpers = {} -- {{string,handle,old value},{string,handle,old value}}
--[[

FUNCTIONS

]]
--[[ Helper: Dataref accessor, using a handle and index as an input. Had to use LuaJIT's FFI because the FWL functions are partially broken. ]]
local function FWLXCL_Dataref_Accessor(handle,index)
   local num_index = tonumber(index) -- Safety
   if handle ~= nil then
      local dref_type = XPLMGetDataRefTypes(handle) -- Converts the dataref type integer into a bit field
      if dref_type ~= nil and dref_type > 0 then -- Only proceed if the dataref returned a bit field.
         if dref_type >= 32  then -- Dataref author wanted this to be a data field (== 32) or is an idiot (>32)
            print("FWLXCL: Dataref types >= 32 are not supported.")
         elseif dref_type >= 24 and dref_type < 32 then -- Dataref is binned primarily as type floar array
            local value = FWLXCL_ffi.new("float[1]") -- Define a float array with a dimension of 1
            FWLXCL_XPLM.XPLMGetDatavf(handle,FWLXCL_ffi.cast("int *",value),num_index,1) -- Get 1 value at the index from the dataref handle
            return value[0] -- Return first value from array
         elseif dref_type >= 16 and dref_type < 24 then -- Dataref is primarily of type integer array
            local value = FWLXCL_ffi.new("int[1]") -- Define an integer array with a dimension of 1
            FWLXCL_XPLM.XPLMGetDatavi(handle,FWLXCL_ffi.cast("int *",value),num_index,1) -- Get 1 value at the index from the dataref handle
            return value[0] -- Return first value from array
         elseif dref_type >= 8 and dref_type < 16 then -- Dataref is primarily of type float array
            local value = FWLXCL_ffi.new("float[1]") -- Define a float array with a dimension of 1
            FWLXCL_XPLM.XPLMGetDatavf(handle,FWLXCL_ffi.cast("int *",value),num_index,1) -- Get 1 value at the index from the dataref handle
            return value[0] -- Return first value from array
         elseif dref_type >= 4 and dref_type < 8 then -- Dataref is primarily of type double
            return FWLXCL_XPLM.XPLMGetDatad(handle)
         elseif dref_type >= 2 and dref_type < 4 then -- Dataref is primarily of type float
            return FWLXCL_XPLM.XPLMGetDataf(handle)
         elseif dref_type == 1 then -- Dataref is of type integer
            return FWLXCL_XPLM.XPLMGetDatai(handle)
         end
      else
         print("FWLXCL Warning: Unknown dataref type detected, returning zero.")
         return 0
      end
   else
      print("FWLXCL Warning: No dataref handle provided!")
   end
end

--[[ Helper: Extracts and returns the base name and index from a dataref string ]]
local function FWLXCL_Dataref_Base_And_Index(dref_string)
   local base_name = dref_string
   local dataref_index = 0
   local bracket_open = string.find(dref_string,"%[")
   local bracket_close = string.find(dref_string,"%]")
   if bracket_open then
      base_name = string.sub(dref_string,1,bracket_open-1)
      dataref_index = string.sub(dref_string,bracket_open+1,bracket_close-1)
   end
   --print(base_name..","..dataref_index)
   return base_name, dataref_index
end

--[[ Helper: Recursive helper to traverse the table structure. tbl = input table (can be nested), collected = output table ]]
local function FWLXCL_Dataref_Scan_Recursive(tbl,collected)
   -- Ensure we are working with a table
   if type(tbl) ~= "table" then return end
   -- Iterate over all items in the table
   for _, item in ipairs(tbl) do
      local t_type = type(item)
      if t_type == "table" then -- Recurse into nested tables
         FWLXCL_Dataref_Scan_Recursive(item, collected)
      elseif t_type == "string" then -- We found a string. Now we need to extract datarefs from it. They might be inside round(...), closer_than(...), or surrounded by { }.
         local str = item
         -- Strategy: Use a pattern match to find valid dataref substrings within the noisy string. Pattern breakdown: [%a][%w_/%[%]]*, where [:%a%] starts with a letter (valid start of namespace) and [%w_/%[%]]* is followed by alphanumeric, underscore, slash, or brackets. We use gmatch to find all occurrences.
         -- Note: This assumes datarefs don't contain special chars other than letters, numbers, _, /, and [].
         local potential_refs = {}
         -- Match standard dataref patterns: word/word/word or word/word/word[num]. We specifically look for the sequence that looks like a path. To avoid matching "round(" or "closer_than(", we rely on the fact that those functions usually have a specific structure, but a simple regex for paths usually works because function names don't typically have slashes. Regex: Look for a letter, then any combination of alphanum, underscore, slash, bracket, ensuring it contains at least one slash (to confirm it's a path).
         for matched in string.gmatch(str,"[%a%d][%w_/%[%]-]*") do
            -- Filter candidates: must contain a slash to be a valid X-Plane dataref path
            if string.find(matched, "/") then
               -- Additional validation: Ensure it doesn't look like a function name attached (e.g. "round(" shouldn't match if it's just the word round without slash). Since we require "/", this filters out most false positives. Clean up any trailing characters that aren't part of the name/index e.g. if the regex grabbed "my/data[0]," -> strip comma
               matched = string.gsub(matched, "%s+", "") -- trim whitespace
               matched = string.gsub(matched, "^%(", "") -- remove leading paren if captured weirdly
               matched = string.gsub(matched, "[(%)><!]+$", "") -- Remove trailing noise like ), >, ! etc that might be attached if the regex was looser, but our regex is strict. Let's just ensure it doesn't end with punctuation
               if #matched > 0 then
                  local not_found = true
                  for i=1,#collected do if collected[i] == matched then not_found = false end end -- Dataref is already in table
                  if not_found == true then table.insert(collected,matched) end
               end
            end
         end
      end
      -- Ignore other types (numbers, booleans) as per "non-table elements are strings" rule (though standard Lua tables can hold numbers, your prompt says non-tables are strings)
   end
end

--[[ Populates the table for dataref helpers ]]
function FWLXCL_Populate_Dref_Helper(input_table)
   FWLXCL_Dataref_Helpers = {} -- Reset the table
   local error_string = ""
   if type(input_table) ~= "table" then
      error_string = error_string.."- Dataref table is malformed; no dataref helpers collected\n"
   else
      -- 2. Extract unique dataref names
      local unique_datarefs = {} -- Used as a set: key=dataref_name,value=true
      FWLXCL_Dataref_Scan_Recursive(input_table, unique_datarefs)
      if #unique_datarefs == 0 then
         error_string = error_string.."- No datarefs extracted from input table.\n"
      end
      -- 3. Process each unique dataref to get the handle
      for i=1,#unique_datarefs do
         -- Get the dataref base and index
         local dref_base, dref_index = FWLXCL_Dataref_Base_And_Index(unique_datarefs[i])
         -- Call XPLMFindDataRef. Note: XPLMFindDataRef returns a handle (opaque pointer) or nil
         local dataref_handle = XPLMFindDataRef(dref_base)
         -- Check if the handle was found and if yes, store it.
         if dataref_handle == nil then
            error_string = error_string..string.format("- Dataref '%s' not found.\n",unique_datarefs[i])
         else
            table.insert(FWLXCL_Dataref_Helpers,{unique_datarefs[i],dataref_handle,FWLXCL_Dataref_Accessor(dataref_handle,dref_index)})
         end
      end
      --print(string.format("FWLXCL: Populated %d dataref helpers.", #FWLXCL_Dataref_Helpers))
      --print(FWLXCL_TableMergeAndPrint(FWLXCL_Dataref_Helpers))
      return error_string
   end
end
--[[ Helper: Gets a dataref value from the simulator ("now") or from its old value helper table ("old") ]]
local function FWLXCL_Get_Dataref_Value(dataref_string,mode)
   local dref_base,dref_index = FWLXCL_Dataref_Base_And_Index(dataref_string)
   --print("BASE: "..dref_base..", INDEX: "..dref_index)
   for i=1,#FWLXCL_Dataref_Helpers do
      if FWLXCL_Dataref_Helpers[i][1] == dataref_string then
         if mode == "now" or mode == nil then
            return FWLXCL_Dataref_Accessor(FWLXCL_Dataref_Helpers[i][2],dref_index)
         end
         if mode == "old" then
            return FWLXCL_Dataref_Helpers[i][3]
         end
      end
   end
end
--[[ Helper: Sets a dataref value in its old value helper table ("old"). ]]
local function FWLXCL_Set_Dataref_Value(dataref_string,mode,in_value)
   for i=1,#FWLXCL_Dataref_Helpers do
      if FWLXCL_Dataref_Helpers[i][1] == dataref_string then
         if mode == "old" then
            FWLXCL_Dataref_Helpers[i][3] = in_value
         end
      end
   end
end
--[[ Helper: Extract value from a tree node string which might be a number, dataref, or a wrapped dataref ]]
local function FWLXCL_Resolve_Tree_Value(in_string,mode)
   in_string = tostring(in_string):gsub("%s", "") -- Remove whitespace
   --print("IN: "..in_string)
   -- Check if it's a plain number and if yes, return it
   if tonumber(in_string) then
      --print("N: "..in_string)
      return tonumber(in_string)
   end
   -- Check if it's a wrapped dataref e.g., "(my/dataref/1)"
   if string.match(in_string, "^%(.+%)$") or string.match(in_string, "^%{.+%}$") then
      --print("DR1: "..in_string)
      return FWLXCL_Get_Dataref_Value(in_string:sub(2, -2),mode)
   end
   -- Check if it's a raw dataref (based on your example "some/other/dataref/1" inside closer_than)
   if string.match(in_string, ".+/.+") then
      --print("DR2: "..in_string)
      return FWLXCL_Get_Dataref_Value(in_string,mode)
   end
   print("FWLXCL Warning: Cannot resolve value of " .. in_string)
end
--[[ Helper: Core logic to evaluate a single condition pair: {variable, comparator_string} ]]
local function FWLXCL_Evaluate_Tree_Node_Condition(conditionTable)
   local result = false
   -- Condition table integrity check
   if #conditionTable ~= 2 then
      print("FWLXCL Error: Evaluation table must have exactly 2 members: {variable, comparator}")
   else
      -- STEP 1: Get the value and old value of whatever is on the left side
      local varVal = FWLXCL_Resolve_Tree_Value(conditionTable[1]) -- Get the value of whatever is of the left side (dataref or number)
      local oldVal = FWLXCL_Resolve_Tree_Value(conditionTable[1],"old") -- Fetch old dataref value for delta operations
      --print(varVal..","..oldVal)

      -- STEP 2: Extract operators from comparator string
      local op, rawVal
      if string.match(conditionTable[2], "^+>") then     op = "+>" rawVal = conditionTable[2]:sub(3)
      elseif string.match(conditionTable[2], "^-<") then op = "-<" rawVal = conditionTable[2]:sub(3)
      elseif string.match(conditionTable[2], "^><") then op = "><" rawVal = conditionTable[2]:sub(3)
      elseif string.match(conditionTable[2], "^>=") then op = ">=" rawVal = conditionTable[2]:sub(3)
      elseif string.match(conditionTable[2], "^<=") then op = "<=" rawVal = conditionTable[2]:sub(3)
      elseif string.match(conditionTable[2], "^==") then op = "="  rawVal = conditionTable[2]:sub(3)
      elseif string.match(conditionTable[2], "^>") then  op = ">"  rawVal = conditionTable[2]:sub(2)
      elseif string.match(conditionTable[2], "^<") then  op = "<"  rawVal = conditionTable[2]:sub(2)
      elseif string.match(conditionTable[2], "^!") then  op = "!"  rawVal = conditionTable[2]:sub(2)
      else op = "=" rawVal = conditionTable[2]
      end

      -- STEP 3: Resolve target values (handling functions and ranges)
      local targetVal
      if string.find(rawVal, "%|") then -- Check for operator: Range ("|")
        local p1, p2 = rawVal:match("^(.+)%|(.+)$")
        targetVal = {FWLXCL_Resolve_Tree_Value(p1), FWLXCL_Resolve_Tree_Value(p2)}
      elseif string.find(rawVal, ":") then -- Check for operator: Sequential (":")
        local p1, p2 = rawVal:match("^(.+):(.+)$")
        targetVal = {FWLXCL_Resolve_Tree_Value(p1), FWLXCL_Resolve_Tree_Value(p2)}
      elseif string.match(rawVal, "^round%((.+)%)$") then -- Check for round()
         local inner = rawVal:match("^round%((.+)%)$")
         targetVal = math.floor(FWLXCL_Resolve_Tree_Value(inner) + 0.5)
      elseif string.match(rawVal, "^step%((.+)%)$") then -- Check for step()
         local inner = rawVal:match("^step%((.+)%)$")
         targetVal = (FWLXCL_Resolve_Tree_Value(inner) >= 0) and 1 or 0
      elseif string.match(rawVal, "^closer_than%((.*),(.*),(.*)%)$") then -- Check for closer_than()
         local v1,v2,eps = rawVal:match("^closer_than%((.*),(.*),(.*)%)$")
         v1 = FWLXCL_Resolve_Tree_Value(v1)
         v2 = FWLXCL_Resolve_Tree_Value(v2)
         eps = FWLXCL_Resolve_Tree_Value(eps)
         targetVal = (math.abs(v1 - v2) < eps) and 1 or 0
      else
         targetVal = FWLXCL_Resolve_Tree_Value(rawVal)
      end

      -- STEP 4: Execute Comparison based on operator
      if type(targetVal) ~= "table" then -- Check if target values are not a table
         if op == "+>" and oldVal ~= nil then -- "Increased by more than" requires an old value
            result = (varVal - oldVal) > targetVal
            FWLXCL_Set_Dataref_Value(conditionTable[1],"old",varVal) -- Update the dataref's old value
         elseif op == "-<" and oldVal ~= nil then -- "Decreased by more than" requires an old value
            result = (oldVal - varVal) > targetVal
            FWLXCL_Set_Dataref_Value(conditionTable[1],"old",varVal) -- Update the dataref's old value
         elseif op == "><" and oldVal ~= nil then -- "Changed by more than (absolute difference)" requires an old value
            result = math.abs(varVal - oldVal) > targetVal
            FWLXCL_Set_Dataref_Value(conditionTable[1],"old",varVal) -- Update the dataref's old value
         elseif op == ">" then -- Greater than
            result = varVal > targetVal
         elseif op == "<" then -- Lower than
            result = varVal < targetVal
         elseif op == "!" then -- Not
            result = varVal ~= targetVal
         elseif op == ">=" then -- Greater than or equal
            result = varVal >= targetVal
         elseif op == "<=" then -- Lower than or equal
            result = varVal <= targetVal
         else -- Equal or unknown
            result = varVal == targetVal
         end
      elseif #targetVal == 2 then -- Table integrity check
         if rawVal:find("%|") then -- Range
            result = (varVal >= targetVal[1]) and (varVal <= targetVal[2])
         elseif rawVal:find(":") then -- Sequence
            if varVal < targetVal[1] and oldVal ~= 999 then FWLXCL_Set_Dataref_Value(conditionTable[1],"old",999) end
            result = varVal > targetVal[2] and oldVal == 999
         end
      end
   end
   return result
end
--[[ Main Recursive Evaluator for a nested table ]]
function FWLXCL_Evaluate_Condition_Tree(node)
   --print(FWLXCL_TableMergeAndPrint(node),",")
   -- Base Case 1: Standard {variable, comparator_string}
   if type(node) == "table" and #node == 2 then
      if (type(node[1]) == "string" or type(node[1]) == "number") and type(node[2]) == "string" then
         return FWLXCL_Evaluate_Tree_Node_Condition(node)
      end
   else
      -- Recursive Case: Process logical operators, the structure is { LeftOperand, Operator, RightOperand } or a similar flattened list, e.g. { {{a,b}, &&, {c,d}}, ||, {{e,f}, &&, {g,h}} }
      local result = nil
      local lastOp = nil
      -- Recurse through the nested table
      for i, item in ipairs(node) do
         if item == "&&" or item == "||" then
            lastOp = item
         elseif type(item) == "table" then
            local val = FWLXCL_Evaluate_Condition_Tree(item)
            if result == nil then
               result = val
            else
               if lastOp == "&&" then
                  result = result and val
               elseif lastOp == "||" then
                  result = result or val
               else
                  -- Implicit AND if no explicit operator?
                  -- Usually in these DSLs, adjacency might imply AND.
                  -- But your example shows explicit operators.
                  -- Fallback to AND
                  result = result and val
               end
            end
            lastOp = nil -- Reset after applying
         elseif type(item) == "boolean" then
            -- Direct boolean value (rare but possible)
            if result == nil then
               result = item
            else
               if lastOp == "&&" then result = result and item
               elseif lastOp == "||" then result = result or item
               end
            end
         end
      end
      return result or false
   end
end
