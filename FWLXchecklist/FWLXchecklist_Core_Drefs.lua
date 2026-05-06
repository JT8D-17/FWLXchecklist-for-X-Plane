--[[

Library file for FWLXchecklist.lua
Licensed under the EUPL v1.2: https://eupl.eu/

]]
--[[

VARIABLES

]]
local Time_Last = os.clock()
--[[

DATAREFS

]]
local FWLXCL_DR_Paused = dataref_table("sim/time/paused")
--[[

FUNCTIONS

]]
--[[ Converts an integer to a bit field. Credit: https://stackoverflow.com/a/9080080 (little endian / most significant first version) ]]
local function FWLXCL_Int_to_Bitfield(in_int)
   local t = {} -- will contain the bits
   for b = 6,1,-1 do
      t[b] = math.fmod(in_int, 2)
      in_int = math.floor((in_int - t[b]) / 2)
   end
   return t
end
--[[ Dataref accessor, using a handle and index as an input. Had to use LuaJIT's FFI because the FWL functions are partially broken. ]]
local function FWLXCL_Dataref_Accessor(handle,index)
   if handle ~= nil then
      local bit_field = FWLXCL_Int_to_Bitfield(XPLMGetDataRefTypes(handle)) -- Converts the dataref type integer into a bit field
      if bit_field ~= nil then -- Only proceed if the dataref returned a bit field.
         --print(table.concat(bit_field,";"))
         for i=1,#bit_field do -- Iterate through the bit field
            if bit_field[i] == 1 then -- Stop at first significant bit
               -- Skipped: Data type datarefs (32 = 1st significant bit); not used in xchecklists
               if i == 2 then -- Integer array (16 = 2nd significant bit)
                  local value = FWLXCL_ffi.new("int[1]") -- Define an integer array with a dimension of 1
                  FWLXCL_XPLM.XPLMGetDatavi(handle,FWLXCL_ffi.cast("int *",value),index,1) -- Get 1 value at the index from the dataref handle
                  return value[0] -- Return first value from array
               end
               if i == 3 then -- Float array (8 = 3rd significant bit)
                  local value = FWLXCL_ffi.new("float[1]") -- Define a float array with a dimension of 1
                  FWLXCL_XPLM.XPLMGetDatavf(handle,FWLXCL_ffi.cast("int *",value),index,1) -- Get 1 value at the index from the dataref handle
                  return value[0] -- Return first value from array
               end
               if i == 4 then -- Double (4 = 4th significant bit)
                  return FWLXCL_XPLM.XPLMGetDatad(handle)
               end
               if i == 5 then -- Float (2 = 5th significant bit)
                  return FWLXCL_XPLM.XPLMGetDataf(handle)
               end
               if i == 6 then -- Integer (1 = 6th significant bit)
                  return FWLXCL_XPLM.XPLMGetDatai(handle)
               end
            end
            if i == 6 and bit_field[i] == 0 then -- Handle unknown dataref types
               print("FWLXCL: Unknown dataref type detected, returning zero.")
               return 0
            end
         end
      end
   else
      print("FWLXCL: No dataref handle provided!")
   end
end

--[[ Extracts a dataref string from curly brackets ]]
local function FWLXCL_Dataref_String(string)
   local dref_str = string:gsub("^%{(.+)%}$","%1") -- Remove curly brackets
   local dref_name,dref_idx = dref_str:match("^(.+)%[(%d+)%]$") -- Check if dataref has array brackets and extract index
   local output
   if dref_idx ~= nil then -- Different methods of getting a dataref handle depending if the dataref is an array or not
      output = FWLXCL_Dataref_Accessor(XPLMFindDataRef(dref_name),tonumber(dref_idx))
   else
      output = FWLXCL_Dataref_Accessor(XPLMFindDataRef(dref_str),0)
   end
   return output
end

--[[ Trims a right side evaluation of "closer_than(" (12 chars) or "step(" (5 chars), as well as any potential trailing ")"; takes the input string and first character of the output string to return ]]
local function FWLXCL_Trim_To_Inner(in_string,numchars)
   local out_string = in_string:sub(numchars) -- Removes "closer_than("
   --if string.find(out_string,")") then -- Trim any eventual trailing ")"
   --   local num = string.find(out_string,")")
   --   out_string = string.sub(out_string,1,num-1)
   --end
   out_string = out_string:sub(1, -2)
   return out_string
end

--[[ Parses a right side value, discriminates between numericals ("50"), datarefs ("{...}") and rounded datarefs or numericals "round(...)" ]]
local function FWLXCL_Parse_Value(value_str)
   value_str = value_str:match("^%s*(.-)%s*$") -- Trim whitespace from input string
   local value_str_o = value_str -- Copy the input string for debugging (see the bottom of the function)
   -- Evaluate input string for nested "round()" and dataref, i.e. "round({...})"
   if value_str:find("^round") then
      value_str = value_str:sub(7) -- Trim "round("
      if value_str:find(")") then value_str = value_str:sub(1, -2) end -- Trim trailing ")", if one was found
      if value_str:find("^{") then -- Leftover is a dataref
         value_str = value_str:sub(2,-2) -- Trim "{}"
         local dref_value = FWLXCL_Dataref_String(value_str)
         if dref_value then
            --print("Rounded dref: "..math.floor(dref_value + 0.5))
            return math.floor(dref_value + 0.5) -- Return rounded dataref value
         end
      else
         local num = tonumber(value_str)
         if num then
            --print("Rounded num: "..math.floor(num + 0.5))
            return math.floor(num + 0.5) -- Return rounded dataref value
         end
      end
   -- Evaluate input string for dataref, i.e. "{...}"
   elseif value_str:find("^{") then
      value_str = value_str:sub(2,-2) -- Trim "{}"
      local dref_value = FWLXCL_Dataref_String(value_str)
      if dref_value then
         --print("Dref: "..dref_value)
         return dref_value -- Return dataref value
      end
   -- Assume input string is a numerical value
   else
      local num = tonumber(value_str)
      if num then
         --print("Number: "..num)
         return num
      end
   end
   -- Fallback for malformed input strings
   print("FWLXCL: Could not parse value: "..value_str_o)
end

--[[ Evaluates a dataref's condition and returns true or false ]]
local function FWLXCL_Evaluate_Dref_Condition(container,item_index,value_now,value_old,op_string)
   local result = false -- Default result
   --[[ CASE: closer_than closer_than(v1, v2, epsilon) ]]
   if op_string:find("closer_than") then
      local args_str = op_string:sub(13) -- Trims "closer_than("
      if args_str then
         local t = {}
         for arg in args_str:gmatch("[^,]+") do -- Split args by comma
            table.insert(t, arg:match("^%s*(.-)%s*$"))
         end
         if #t >= 3 then
            local v1 = FWLXCL_Parse_Value(t[1])
            local v2 = FWLXCL_Parse_Value(t[2])
            local eps = FWLXCL_Parse_Value(t[3])
            result = (math.abs(v1 - v2) < eps)
            return result
         end
      end
      return false
   end
   --[[ CASE: step(value) ]]
   if op_string:find("step") then
      local args_str = op_string:sub(6) -- Trims "step("
      if args_str then
         local val = FWLXCL_Parse_Value(args_str)
         result = (val >= 0) -- step returns 1 if >= 0, else 0
         return result
      end
      return false
   end
   --[[ CASE: INPUT IS A VALID DATAREF VALUE AND NOT NIL ]]
   if not op_string:find("closer_than") and not op_string:find("step") and value_now ~= "" and value_old ~= "" then
       --[[ Attempt to extract any operations as prefixes from the right hand side string ]]
      local value_string = op_string
      local prefix = ""
      -- Check for 2-char prefixes first
      if op_string:find("^>=") then prefix = ">=" value_string = op_string:sub(3)
      elseif op_string:find("^<=") then prefix = "<=" value_string = op_string:sub(3)
      elseif op_string:find("^!=") then prefix = "!=" value_string = op_string:sub(3)
      elseif op_string:find("^+>") then prefix = "+>" value_string = op_string:sub(3)
      elseif op_string:find("^-%<") then prefix = "-<" value_string = op_string:sub(3)
      elseif op_string:find("^><") then prefix = "><" value_string = op_string:sub(3)
      -- Check for 1-char prefixes
      elseif op_string:find("^>") then prefix = ">" value_string = op_string:sub(2)
      elseif op_string:find("^<") then prefix = "<" value_string = op_string:sub(2)
      elseif op_string:find("^!") then prefix = "!" value_string = op_string:sub(2)
      elseif op_string:find("^==") then prefix = "==" value_string = op_string:sub(2)
      elseif op_string:find("^:") then prefix = ":" value_string = op_string:sub(2)
      end

      --[[ CASE: Transition Operator (e.g., "10:20"); dataref must be lower than value 1 and then exceed value 2 in order to evaluate "true" ]]
      if prefix == "" and op_string:find(":") then
         --local min_val, max_val = op_string:match("^(-?%d+%.?%d*):(-?%d+%.?%d*)$")
         local colon_pos = op_string:find(":")
         local min_val = op_string:sub(1,colon_pos-1) -- Extract minimum value from input string (until ":")
         local max_val = op_string:sub(colon_pos+1) -- Extract maximum value from input string (after ":")
         if min_val and max_val then
            min_val = FWLXCL_Parse_Value(min_val)
            max_val = FWLXCL_Parse_Value(max_val) -- Convert to numbers
            if container[item_index][7] == nil and value_now < min_val then container[item_index][7] = 1 result = false end -- Prime
            if container[item_index][7] ~= nil and value_now > max_val then table.remove(container[item_index],7) result = true end -- Only evaluate to true if dref was primed
            return result
         end
      end

      --[[ CASE: Interval Operator (e.g., "10|20"); dataref must be within interval specified in order to evaluate "true" ]]
      if prefix == "" and op_string:find("|") then
         local min_val, max_val = op_string:match("^(-?%d+%.?%d*)|(-?%d+%.?%d*)$") -- Split the interval string at "|"
         if min_val and max_val then
            min_val = FWLXCL_Parse_Value(min_val) max_val = FWLXCL_Parse_Value(max_val) -- Convert to numbers
            if min_val > max_val then min_val, max_val = max_val, min_val end -- Ensure min <= max (swap if necessary)
            result = (value_now >= min_val and value_now <= max_val) -- Check if value is within interval (inclusive)
            return result
         else
            result = (value_now == tonumber(op_string))
            return result
         end
      end

      --[[ CASE: Increased by more than the target value ]]
      if prefix == "+>" then
         if value_old ~= nil then
            result = ((value_now - value_old) > FWLXCL_Parse_Value(value_string))
         else
            result = false -- First run: no old value, cannot detect change yet
         end

      --[[ CASE: Decreased by more than the target value ]]
      elseif prefix == "-<" then
         if value_old ~= nil then
            result = ((value_old - value_now) > FWLXCL_Parse_Value(value_string))
         else
            result = false -- First run: no old value, cannot detect change yet
         end

      --[[ CASE: Changed by more than the target value (absolute difference) ]]
      elseif prefix == "><" then
         if value_old ~= nil then
            result = (math.abs(value_now - value_old) > FWLXCL_Parse_Value(value_string))
         else
            result = false  -- First run: no old value, cannot detect change yet
         end

      --[[ CASE: Greater than ]]
      elseif prefix == ">" then
         result = (value_now > FWLXCL_Parse_Value(value_string))

      --[[ CASE: Lower than ]]
      elseif prefix == "<" then
         result = (value_now < FWLXCL_Parse_Value(value_string))

      --[[ CASE: Greater than or equal ]]
      elseif prefix == ">=" then
         result = (value_now >= FWLXCL_Parse_Value(value_string))

      --[[ CASE: Lower than or equal ]]
      elseif prefix == "<=" then
         result = (value_now <= FWLXCL_Parse_Value(value_string))

      --[[ CASE: Not equal or not ]]
      elseif prefix == "!=" or prefix == "!" then
         result = (value_now ~= FWLXCL_Parse_Value(value_string))

      --[[ CASE: Equal ]]
      elseif prefix == "==" or prefix == ":" or prefix == "" then
         result = (value_now == FWLXCL_Parse_Value(value_string))
      end
      return result
   end
end
--[[ Initializes a dataref container for a cheecklist item ]]
function FWLXCL_Initialize_Dataref_Container(clist_index,clist_item,dref_container)
   for i=1,#FWLXCL_Checklist_Pages[clist_index][clist_item][4] do -- Loop through each item in the input table
      if FWLXCL_Checklist_Pages[clist_index][clist_item][4][i] == "&&" or FWLXCL_Checklist_Pages[clist_index][clist_item][4][i] == "||" then -- Case: Item is a boolean operator
            dref_container[#dref_container+1] = FWLXCL_Checklist_Pages[clist_index][clist_item][4][i] -- Append the dataref table with the boolean operator
      else -- Case: Item is a dataref or something else
         dref_container[#dref_container+1] = {} -- Structure: String, handle, index, old value, evaluation string
         local dref_string,dref_eval = FWLXCL_Checklist_Pages[clist_index][clist_item][4][i]:match("^(.-):(.*)$") -- Split the dataref string at the first ":"
         local dataref,dataref_index = string.match(dref_string,"(.-)%[(%d+)%]$") -- Check if dataref has an index, returns nil for index if none
         dref_container[#dref_container][1] = dref_string
         dref_container[#dref_container][2] = ""
         dref_container[#dref_container][3] = ""
         if dataref~= nil and dataref_index ~= nil then -- Different methods of getting a dataref handle depending if the dataref is an array or not
            dref_container[#dref_container][2] = XPLMFindDataRef(dataref) -- Append the dataref sub-table with its handle
            dref_container[#dref_container][3] = tonumber(dataref_index) -- Append the dataref sub-table with the index of the dataref value in an array
            --print(dataref..": "..tostring(dref_container[#dref_container][2]))
         elseif XPLMFindDataRef(dref_string) ~= nil then
            dref_container[#dref_container][2] = XPLMFindDataRef(dref_string) -- Append the dataref sub-table with its handle
            dref_container[#dref_container][3] = 0 -- Append the dataref sub-table with the index of the dataref value in an array
            --print(dref_string..": "..tostring(dref_container[#dref_container][2]))
         end
         -- Only do the following if a dataref handle was found
         if dref_container[#dref_container][2] ~= "" and dref_container[#dref_container][3] ~= "" then
            dref_container[#dref_container][4] = FWLXCL_Dataref_Accessor(dref_container[#dref_container][2],dref_container[#dref_container][3])
         else
            dref_container[#dref_container][4] = ""
         end
         dref_container[#dref_container][5] = dref_eval
      end
   end
end
--[[ Evaluates datarefs in a container ]]
function FWLXCL_Evaluate_Datarefs(dref_container)
   if os.clock() >= (Time_Last + 0.5) and FWLXCL_DR_Paused[0] == 0 then -- Run this in a 1 second interval to not overwhelm FWL
      Time_Last = os.clock() -- Update the old time value
      local final_result = false -- Initialize result
      -- Evaluate individual datarefs in the container
      for i=1,#dref_container do -- Loop through each item in the input table
         if type(dref_container[i]) == "table" and #dref_container[i] >= 5 then -- Only proceed when it's a dataref table
            -- Only evaluate if a dataref string was provided, else only evaluate right of the ":"
            if dref_container[i][2] ~= "" and dref_container[i][3] ~= "" and dref_container[i][4] ~= "" then
               --print(dref_container[i][1]..", handle: "..tostring(dref_container[i][2])..", index: "..dref_container[i][3])
               local dref_value = FWLXCL_Dataref_Accessor(dref_container[i][2],dref_container[i][3]) -- Get the dataref's current value
               --print(dref_container[i][1]..", now:"..dref_value..", eval: "..dref_container[i][5])
               dref_container[i][6] = FWLXCL_Evaluate_Dref_Condition(dref_container,i,dref_value,dref_container[i][4],dref_container[i][5]) -- Evaluate the dataref (container, item index, current value, old value, evaluation) and append table with result
               --print(dref_container[i][1]..", new: "..dref_value..", old: "..dref_container[i][4]..", eval result: "..tostring(dref_container[i][6]))
               dref_container[i][4] = dref_value -- Write current value to old value item
            else
               dref_container[i][6] = FWLXCL_Evaluate_Dref_Condition(dref_container,i,"","",dref_container[i][5]) -- Evaluate the dataref (container, item index, current value, old value, evaluation) and append table with result
            end
         end
      end
      -- Evaluate a dataref chain connected by boolean operators
      if #dref_container[1] >= 6 then final_result = dref_container[1][6] end -- Assign the result of the first dataref evaluation as the final result
      for i=1,#dref_container do -- Loop through dataref container
         if type(dref_container[i]) == "string" and #dref_container[i-1] >= 6 and #dref_container[i+1] >= 6 then -- Check if the current item is a boolean operator and if the datarefs
            if dref_container[i] == "&&" then final_result = final_result and dref_container[i+1][6] -- AND ("&&"): Both must be true
            elseif dref_container[i] == "||" then final_result = final_result or dref_container[i+1][6] end -- OR ("||"): At least one must be true
            --print(string.format("Intermediate: %s %s %s = %s",tostring(dref_container[i-1][6]),dref_container[i],tostring(dref_container[i+1][6]),tostring(final_result))) -- Debug
         end
      end
      --print("Final result: "..tostring(final_result))
      return final_result
   end
end
