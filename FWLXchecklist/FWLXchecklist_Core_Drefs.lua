--[[

Library file for FWLXchecklist.lua
Licensed under the EUPL v1.2: https://eupl.eu/

]]
--[[

VARIABLES

]]
local Datarefs = {}
local Time_Last = os.time()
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
      if dreftype == 7 then output = FWLXCL_XPLM.XPLMGetDataf(handle) end -- Case: Unspecifieed numerical
      if dreftype == 8 then
         local value = FWLXCL_ffi.new("float[1]") -- Define a float array with a dimension of 1
         FWLXCL_XPLM.XPLMGetDatavf(handle,FWLXCL_ffi.cast("float *",value),index,1) -- Get 1 value at the index from the dataref handle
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
   return output
end
--[[ Evaluates a dataref's condition and returns true or false ]]
local function FWLXCL_Evaluate_Dref_Condition(value_now,value_old,op_string)
   -- Extract operator and target value from dref_eval
   -- Examples: "1", "><0.001", ">=5", "<10"
   local target_value
   local result = false
   -- 1) Change operators first (they have 2 chars)
   if op_string:find("^><") then -- Changed by more than target_value (absolute difference)
      target_value = tonumber(op_string:sub(3))
      if value_old ~= nil then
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
   -- 2) Standard comparison operators
   elseif op_string:find("^>=") then -- Greater than or equal
      target_value = tonumber(op_string:sub(3))
      return value_now >= target_value
   elseif op_string:find("^<=") then -- Lower than or equal
      target_value = tonumber(op_string:sub(3))
      return value_now <= target_value
   elseif op_string:find("^!=") or op_string:find("^!") then
      target_value = tonumber(op_string:sub(2))
      return value_now ~= target_value
   elseif op_string:find("^==") or op_string:find("^:") then -- Equal
      target_value = tonumber(op_string:sub(2))
      return value_now == target_value
   elseif op_string:find("^>") then -- Greater than
      target_value = tonumber(op_string:sub(2))
      return value_now > target_value
   elseif op_string:find("^<") then -- Lower than
      target_value = tonumber(op_string:sub(2))
      return value_now < target_value
   -- 3. Default: treat as equality check
   else
      target_value = tonumber(op_string)
      return value_now == target_value
   end
   return false

end
--[[ Evaluates the datarefs ]]
function FWLXCL_Evaluate_Datarefs(index,item,status)
   if os.time() >= (Time_Last + 1) and FWLXCL_DR_Paused[0] == 0 then -- Run this in a 1 second interval to not overwhelm FWL
      Time_Last = os.time() -- Update the old time value
      --[[ Check if the function wants to be initialized ]]
      if status == "Init" then
         Datarefs = {} -- Reset the container table for datarefs
         for i=1,#FWLXCL_Checklist_Pages[index][item][4] do -- Loop through each item in the input table
            if FWLXCL_Checklist_Pages[index][item][4][i]:find("^sim/") then -- Case: Item is a dataref
               Datarefs[#Datarefs+1] = {} -- Structure: String, handle, index, old value, evaluation string
               local dref_string,dref_eval = FWLXCL_Checklist_Pages[index][item][4][i]:match("^(.-):(.*)$") -- Split the dataref string at the first ":"
               local dataref,dataref_index = string.match(dref_string,"(.-)%[(%d+)%]$") -- Check if dataref has an index, returns nil for index if none
               Datarefs[#Datarefs][1] = dref_string
               if dataref_index ~= nil then -- Different methods of getting a dataref handle depending if the dataref is an array or not
                  Datarefs[#Datarefs][2] = XPLMFindDataRef(dataref) -- Append the dataref sub-table with its handle
                  Datarefs[#Datarefs][3] = tonumber(dataref_index) -- Append the dataref sub-table with the index of the dataref value in an array
               else
                  Datarefs[#Datarefs][2] = XPLMFindDataRef(dref_string) -- Append the dataref sub-table with its handle
                  Datarefs[#Datarefs][3] = 0 -- Append the dataref sub-table with the index of the dataref value in an array
               end
               Datarefs[#Datarefs][4] = FWLXCL_Dataref_Accessor(Datarefs[#Datarefs][2],Datarefs[#Datarefs][3])
               Datarefs[#Datarefs][5] = dref_eval
            else
               if FWLXCL_Checklist_Pages[index][item][4][i] == "&&" or FWLXCL_Checklist_Pages[index][item][4][i] == "||" then -- Case: Item is a boolean operator
                  Datarefs[#Datarefs+1] = FWLXCL_Checklist_Pages[index][item][4][i] -- Apprend the dataref table with the boolean operator
               end
            end
         end
      elseif #Datarefs == #FWLXCL_Checklist_Pages[index][item][4] then -- Safety: Only proceed if the dataref table was populated correctly
         for i=1,#FWLXCL_Checklist_Pages[index][item][4] do -- Loop through each item in the input table
            if type(Datarefs[i]) == "table" and #Datarefs[i] == 5 then -- Only proceed when it's a dataref table
               local dref_value = FWLXCL_Dataref_Accessor(Datarefs[i][2],Datarefs[i][3]) -- Get the dataref's current value'
               local result = FWLXCL_Evaluate_Dref_Condition(dref_value,Datarefs[i][4],Datarefs[i][5]) -- Evaluate the dataref
               --print(Datarefs[i][1]..", new: "..dref_value..", old: "..Datarefs[i][4]..", eval: "..tostring(result))
               Datarefs[i][4] = dref_value -- Write current value to old value item
            end
         end
      end
   end
end
