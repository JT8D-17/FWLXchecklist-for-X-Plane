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
--[[ Dataref accessor, using a handle and index as an input. Had to use LuaJIT's FFI because the FWl functions are partially broken. ]]
local function FWLXCL_Dataref_Accessor(handle,index)
   local output
   if handle ~= nil then
      local dreftype = XPLMGetDataRefTypes(handle)
      if dreftype == 1 then output = FWLXCL_XPLM.XPLMGetDatai(handle) end -- Case: Integer
      if dreftype == 2 then output = FWLXCL_XPLM.XPLMGetDataf(handle) end -- Case: Float
      if dreftype == 4 then output = FWLXCL_XPLM.XPLMGetDatad(handle) end -- Case: Double
      if dreftype == 7 then output = FWLXCL_XPLM.XPLMGetDataf(handle) end -- Case: Unspecified numerical
      if dreftype == 8 then
         local value = FWLXCL_ffi.new("float[1]") -- Define a float array with a dimension of 1
         FWLXCL_XPLM.XPLMGetDatavf(handle,FWLXCL_ffi.cast("int *",value),index,1) -- Get 1 value at the index from the dataref handle
         output = value[index]
      end
      if dreftype == 16 then
         local value = FWLXCL_ffi.new("int[1]") -- Define an integer array with a dimension of 1
         FWLXCL_XPLM.XPLMGetDatavi(handle,FWLXCL_ffi.cast("int *",value),index,1) -- Get 1 value at the index from the dataref handle
         output = value[0]
      end -- Case: Integer array
   else
      print("No dataref handle provided!")
   end
   --print(tonumber(output))
   return output
end
--[[ Evaluates a dataref's condition and returns true or false ]]
local function FWLXCL_Evaluate_Dref_Condition(value_now,value_old,op_string)
   -- Extract operator and target value from dref_eval
   -- Examples: "1", "><0.001", ">=5", "<10"
   local target_value
   local result = false
   -- 1) Interval operator
   if op_string:find("|") then
      local min_val, max_val = op_string:match("^(-?%d+%.?%d*)|(-?%d+%.?%d*)$") -- Split the interval string at "|"
      if min_val and max_val then
         min_val = tonumber(min_val) max_val = tonumber(max_val)
         if min_val > max_val then min_val, max_val = max_val, min_val end -- Ensure min <= max (swap if necessary)
         result = (value_now >= min_val and value_now <= max_val) -- Check if value is within interval (inclusive)
      else
         result = (value_now == tonumber(op_string))
      end -- Safety net for bad formatting
   -- 2) Change operators first (they have 2 chars)
   elseif op_string:find("^><") then -- Changed by more than target_value (absolute difference)
      target_value = tonumber(op_string:sub(3))
      if value_now ~= nil and value_old ~= nil then
         local diff = math.abs(value_now - value_old)
         result = (diff > target_value)
      else result = false end -- First run: no old value, cannot detect change yet
   elseif op_string:find("^+>") then -- Increased by more than target_value
      target_value = tonumber(op_string:sub(3))
      if value_old ~= nil then
         local diff = value_now - value_old
         result = (diff > target_value)
      else result = false end -- First run: no old value, cannot detect change yet
   elseif op_string:find("^-%<") then -- Decreased by more than target_value
      target_value = tonumber(op_string:sub(3))
      if value_old ~= nil then
         local diff = value_old - value_now
         result = (diff > target_value)
      else result = false end -- First run: no old value, cannot detect change yet
   -- 3) Standard comparison operators
   elseif op_string:find("^>=") then -- Greater than or equal
      target_value = tonumber(op_string:sub(3))
      result = (value_now >= target_value)
   elseif op_string:find("^<=") then -- Lower than or equal
      target_value = tonumber(op_string:sub(3))
      result = (value_now <= target_value)
   elseif op_string:find("^!=") or op_string:find("^!") then
      target_value = tonumber(op_string:sub(2))
      result = (value_now ~= target_value)
   elseif op_string:find("^==") then -- Equal
      target_value = tonumber(op_string:sub(2))
      result = (value_now == target_value)
   elseif op_string:find("^>") then -- Greater than
      target_value = tonumber(op_string:sub(2))
      result = (value_now > target_value)
   elseif op_string:find("^<") then -- Lower than
      target_value = tonumber(op_string:sub(2))
      result = (value_now < target_value)
   -- 4) Default: treat as equality check
   else
      --print("No or an unsupported operation set; discarding!")
      target_value = tonumber(op_string)
      result = (value_now == target_value)
   end
   return result
end
--[[ Initializes a dataref container for a cheecklist item ]]
function FWLXCL_Initialize_Dataref_Container(clist_index,clist_item,dref_container)
   for i=1,#FWLXCL_Checklist_Pages[clist_index][clist_item][4] do -- Loop through each item in the input table
      if FWLXCL_Checklist_Pages[clist_index][clist_item][4][i]:find("^sim/") then -- Case: Item is a dataref
         dref_container[#dref_container+1] = {} -- Structure: String, handle, index, old value, evaluation string
         local dref_string,dref_eval = FWLXCL_Checklist_Pages[clist_index][clist_item][4][i]:match("^(.-):(.*)$") -- Split the dataref string at the first ":"
         local dataref,dataref_index = string.match(dref_string,"(.-)%[(%d+)%]$") -- Check if dataref has an index, returns nil for index if none
         dref_container[#dref_container][1] = dref_string
         if dataref_index ~= nil then -- Different methods of getting a dataref handle depending if the dataref is an array or not
            dref_container[#dref_container][2] = XPLMFindDataRef(dataref) -- Append the dataref sub-table with its handle
            dref_container[#dref_container][3] = tonumber(dataref_index) -- Append the dataref sub-table with the index of the dataref value in an array
            --print(dataref..": "..tostring(dref_container[#dref_container][2]))
         else
            dref_container[#dref_container][2] = XPLMFindDataRef(dref_string) -- Append the dataref sub-table with its handle
            dref_container[#dref_container][3] = 0 -- Append the dataref sub-table with the index of the dataref value in an array
            --print(dref_string..": "..tostring(dref_container[#dref_container][2]))
         end
         dref_container[#dref_container][4] = FWLXCL_Dataref_Accessor(dref_container[#dref_container][2],dref_container[#dref_container][3])
         dref_container[#dref_container][5] = dref_eval
      else
         if FWLXCL_Checklist_Pages[clist_index][clist_item][4][i] == "&&" or FWLXCL_Checklist_Pages[clist_index][clist_item][4][i] == "||" then -- Case: Item is a boolean operator
            dref_container[#dref_container+1] = FWLXCL_Checklist_Pages[clist_index][clist_item][4][i] -- Append the dataref table with the boolean operator
         end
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
            local dref_value = FWLXCL_Dataref_Accessor(dref_container[i][2],dref_container[i][3]) -- Get the dataref's current value
            --print(dref_container[i][1]..","..dref_value..","..dref_container[i][5])
            dref_container[i][6] = FWLXCL_Evaluate_Dref_Condition(dref_value,dref_container[i][4],dref_container[i][5]) -- Evaluate the dataref (current value, old value, evaluation) and append table with result
            --print(dref_container[i][1]..", new: "..dref_value..", old: "..dref_container[i][4]..", eval: "..tostring(dref_container[i][6]))
            dref_container[i][4] = dref_value -- Write current value to old value item
         end
      end
      -- Evaluate a dataref chain connected by boolean operators
      if #dref_container[1] == 6 then final_result = dref_container[1][6] end -- Assign the result of the first dataref evaluation as the final result
      for i=1,#dref_container do -- Loop through dataref container
         if type(dref_container[i]) == "string" and #dref_container[i-1] == 6 and #dref_container[i+1] == 6 then -- Check if the current item is a boolean operator and if the datarefs
            if dref_container[i] == "&&" then final_result = final_result and dref_container[i+1][6] -- AND ("&&"): Both must be true
            elseif dref_container[i] == "||" then final_result = final_result or dref_container[i+1][6] end -- OR ("||"): At least one must be true
            --print(string.format("Intermediate: %s %s %s = %s",tostring(dref_container[i-1][6]),dref_container[i],tostring(dref_container[i+1][6]),tostring(final_result))) -- Debug
         end
      end
      --print("Final result: "..tostring(final_result))
      return final_result
   end
end
