--[[ 

FWLXchecklist, version 2026yyxx
Licensed under the EUPL v1.2: https://eupl.eu/

Disclaimer:
This project received limited assistance from Lumo AI (lumo.proton.me), but only exclusively for finding correct syntaxes or generating the concepts and structure of some functions.
No AI generated code was used without checking, changes and adaptions. All code (including bugs) in this project is therefore the product of a human.

]]
--[[

REQUIREMENTS

]]
--[[ Required modules,DO NOT MODIFY LOAD ORDER! ]]
dofile(SCRIPT_DIRECTORY.."Resources/FWLXchecklist_Core_Lib.lua") -- Library file
dofile(SCRIPT_DIRECTORY.."Resources/FWLXchecklist_Core_Drefs.lua")   -- Library file
dofile(SCRIPT_DIRECTORY.."Resources/FWLXchecklist_UI_Lib.lua")   -- Library file
--[[

VARIABLES

]]
local FWLXCL_Initialized = false       -- Has the script been initialized?
--[[

INITIALIZATION & FLIGHT LOOP

]]
--[[ Has to run in a 1 second loop to work ]]
function FWLXCL_Main_1sec()
    -- Initialize FWLXchecklist
    if not FWLXCL_Initialized then
        FWLXCL_ConfigFileRead(FWLXCL_ConfigFile,FWLXCL_ConfigVars) -- Read the configuration file
        FWLXCL_Menu_Init() -- Initialize the menu; see FWLXchecklist_UI_Lib.lua
        local file_list = FWLXCL_GetFileList(AIRCRAFT_PATH,"clist") -- Check if there is a clist file in the aircraft folder
        if #file_list > 0 then -- If yes, parse the first file in the list
            FWLXCL_ChecklistFile = file_list[1]
            logMsg("FWLXCL: Found checklist "..FWLXCL_ChecklistFile..", starting parse")
            FWLXCL_ChecklistParse(FWLXCL_ChecklistFile) -- See FWLXchecklist_Core_Lib.lua
            if FWLXCL_GetTableValue(FWLXCL_ConfigVars,"Window","Open",2) == 1 then FWLXCL_Window_Open() end -- If the window open flag was true, open the window
        end
        FWLXCL_Initialized = true
        if FWLXCL_Initialized then print("---> "..FWLXCL_UtilityName.." initialized.") end
    else
        FWLXCL_Main_Loop()
        FWLXCL_Menu_Watchdog()
    end
end
do_often("FWLXCL_Main_1sec()")
--[[

EXIT

]]
do_on_exit("FWLXCL_UI_Shutdown()")
--[[

MACROS AND COMMANDS

]]
create_command(FWLXCL_UtilityName.."/Window/Toggle", "Toggle Window", "FWLXCL_Window_Toggle()", "", "")
create_command(FWLXCL_UtilityName.."/Item/Check", "Manually check the current item", "FWLXCL_Manual_Check()", "", "")
