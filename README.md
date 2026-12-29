# FlyWithLua Xchecklist (FWLXCL) for X-Plane 12

This is an implementation of the [Xchecklist](https://forums.x-plane.org/files/file/20785-xchecklist-linwinmac/) checklist format in [FlyWithLua](https://forums.x-plane.org/files/file/82888-flywithlua-ng-next-generation-plus-edition-for-x-plane-12-win-lin-mac/).    
By using FlyWithLua's integrated imgui library, it is possible to draw a VR friendly window for displaying Xchecklists.    
FWLXCL tries to support as much of the original Xchecklist syntax as possible.

**Disclaimer:** This project was assisted by AI, but no AI generated code was adopted without a thorough quality review and adaption to my coding style. All bugs are the product of genuine human incompetence. :-)

&nbsp;

## Table of contents <a name="toc"></a>

1. [Xchecklist compatibility](#xcl_compat)
2. [Installation & uninstallation](#install)
3. [User interface](#ui)
4. [Troubleshooting](#trouble)
5. [License & credits](#license)

&nbsp;

## 1. Xchecklist compatibility <a name="xcl_compat"></a>

Most of the Xchecklist checklist syntax is supported. Refer to the original [Xchecklist user manual](https://github.com/sparker256/xchecklist/blob/master/docs/XchecklistUserManual.pdf) and the large assortment of [user created cxhecklists](https://forums.x-plane.org/files/category/183-xchecklist-checklists/) for help with creating checklists.

&nbsp;

### 1.1 Supported

- Checklist definition: `sw_checklist`.    
**Caution:** FWLXCL generates its checklist index (see chapter "User interface" below) exclusively from the chapter/section titles. Checklists that only consist of a checklist title will be ignored or its items joined with the preceding checklist that has a section/chapter title. Therefore, make sure that any checklist that is supposed to show up in the overview looks like this:     
`sw_checklist:Flight Preparation:Flight Preparation` 
- Color table definitions with `sw_define_colour:[name of color]:B,G,R`, e.g.    
 `sw_define_colour:color1:0.80,0.80,0.20`
- Item directives, checkable: `sw_item`, `sw_item_c`, with or without a dataref evaluation.  
If no dataref evaluation is added, the item will have to be checked manually in order to proceed.
- Item directives, non-checkable:  `sw_itemvoid`, `sw_itemvoid_c`.      
Accidentially included dataref evaluations will be ignored.
- Dataref evaluation, using:

	|Operator|Meaning|Usage example|
	|-|-|-|
	|`>`|greater than|`some/xplane/dataref:>0`|
	|`>=`|greater than or equal|`some/xplane/dataref:>=1`|
	|`+>`|increased by more than|`some/xplane/dataref:+>0.05`|
	|`==`|equal|`some/xplane/dataref:==0` or `some/xplane/dataref:0`|
	|`!`|not(equal)|`some/xplane/dataref:!4`|
	|`-<`|decreased by more than|`some/xplane/dataref:-<0.02`|
	|`<=`|lower than or equal|`some/xplane/dataref:<=10`|
	|`<`|lower than|`some/xplane/dataref:<-2`|
	|`><`|changed by more than, using the absolute difference|`some/xplane/dataref:><0.001`|
	|`\|`|within range (inclusive)|`some/xplane/dataref:1\|5`|
	|`:`|sequence (first lower than value 1, then greater than value 2)|`some/xplane/dataref:20:100`|
	      
- Support for datarefs as operands in evaluations. Datarefs should be wrapped in curly brackets when doing this (`{some/dataref}`), e.g:   
`some/xplane/dataref:>{some/other/xplane/dataref}`
- Rounding of values in dataref evaluations to the nearest integer with `round(value)`, e.g:      
 `round({some/xplane/dataref})` or `round(0.01)`
- Monitoring a value for an increase with `step(value)`, e.g. `step({some/xplane/dataref})`.      
This returns 1 when the value has increased by `>= 0` and otherwise returns 0.
- Checking if two values are less than a given value apart with `closer_than(value 1, value 2, epsilon)`, e.g:      
 `closer_than({some/xplane/dataref1},20,-0.005)`
 - Linking dataref evaluations with the logical operators AND ('&&') or OR (`||`), e.g:      
 `(some/xplane/dataref_1:!0)&&(some/xplane/dataref_2:<=3)||(some/xplane/dataref_3:+>round({some/xplane/dataref_4}))`      
 When doing this, all dataref evaluations **must** be wrapped in round brackets!
 - Nesting of dataref evaluations for priority using round brackets (`(...)`), e.g:  
 `((some/xplane/dataref_1:!0)&&(some/xplane/dataref_2:<=3))||((some/xplane/dataref_3:==4)&&(some/xplane/dataref_4:1|5))`  
 The depth of the nesting can (in theory) be unlimited, but note that less is always better.
- Automatic progression to the next checklist with `sw_continue`, with or without dataref evalutions. Make sure you set the target to a section/chapter title (see above).


&nbsp;

### 1.2 Not supported

- Mathematical operations on values in dataref evaluations, i.e. no addition, subtraction, multiplication, etc. I've rarely seen these used in practice and implementing them was too much eeffort for too little benefit.
- `sw_iteminfo`, which can not be checked manually and always requires a dataref. Its usage would block any checklist progress whatsoever if the dataref evaluation fails due to some bug, so I left this out. Replace this with `sw_item` or `sw_item_c`.
- `sw_remark`, which is only for the speech synthesizer. Since speech synthesis support in X-Plane is dodgy across operating systems, especially Linux (which I use), supporting this does not make any sense for me.
- `sw_show`, which displays a checklist under a certain condition. Since it's difficult to implement this and already controversial in the original Xchecklist specification (see section 10.6 in the Xchecklist manual), I left it out.

&nbsp;

## 2. Installation & uninstallation <a name="install"></a>

Requires [FlyWithLua NG+](https://forums.x-plane.org/files/file/82888-flywithlua-ng-next-generation-plus-edition-for-x-plane-11-12-win-lin-mac/) version 2.9.1 or higher/newer.

Get the latest release from the [Releases](https://github.com/JT8D-17/FWLXchecklist-for-X-Plane/releases) page and follow the instructions in the release notes.

&nbsp;

## 3. User interface <a name="ui"></a>

### 3.1 Plugins menu & configuration

![Plugins_Menu](./images/FWLXCL_Menu.jpeg "Plugins Menu")

|Menu item|Function|
|-|-|
|Open/Close Window|Opens or closes the FWLXCL window. If you assign a key to the `FWLXchecklist/Window/Toggle` command, it will show up here.|
|Reset Window Size & Pos.|Resets the FWLXCL Window size and position to the default values. Useful if you've misplaced the window outside of X-Plane's.|
|Auto-Hide Window in Ext. Views|When enabled, the FWLXCL window will be hidden when you are not in a cockpit view.|
|Verbose Log Output|More detailed logging in Log.txt when enabled.|
|No Tooltips in VR|Suppresses the tooltips when in VR view as they might be distracting.|
|Auto-Check items|Automatically checks items with dataref conditions as soon as these conditions are fulfilled.|
|Check Current Item|Checks the currently active checklist item (if it is checkable). This can also be done with the `FWLXchecklist/Item/Check` command that can be assigned to a key, which will be stated here.|
|Reload This Checklist|Reloads the checklist and resets the view to the checklist index.|

&nbsp;

All configuration items and the window position and size (except in VR) are stored in `FlyWithLua/Scripts/FWLXChecklist/z_Config.cfg`.

&nbsp;

### 3.2 Checklist index

![CL_Index](./images/FWLXCL_Index.jpeg "Checklist Index")

This is the checklist index that lists each checklist section/chapter. Click its button to enter the checklist view.    
Press the "F" button to cycle the font size between small, medium and large.    
The "RELOAD ..." button will read the current checklist file from disk.   
If no checklist has been viewed yet, the center button on the bottom will read "First CL" and go to the first checklist in the list. If a checklist has been viewed before, the button read "Back" and will go back to it. The other two buttons have no function on this screen.


&nbsp;

### 3.3 Checklist view

![CL_View](./images/FWLXCL_View.jpeg "Checklist View")

As on the overview page, the "F" button cycles the font size (small, medium, large).    
The slider on top controls the width of the right side column.   

The first column indicates a checklistitem's status:
- It is empty if the item is of type `sw_itemvoid` or `sw_itemvoid_c`.
- If the item is of the type `sw_item` or `sw_item_c`:
	- Checklist items marked with an "A" button have automatic dataref evaluations assigned. The tooltip will state all datarefs and evaluations, as well as logical operators that are part of this item.    
	If you have "auto-check items" enabled in the plugin menu (see above), the item will be checked automatically on successful evaluation. If not, you will have to this manually by clicking it or using "Check Current Item" from the plugins menu or with the `FWLXchecklist/Item/Check` command.   
	- If an item has an "M" button, it has no dataref evaluations and must be checked manually with the same methods stated above.   
	- If the buttons have an exclamation mark "!", the top most button with this sign has an error in its dataref evaluation and an error message will be displayed below (see FWLXCL_Error.jpeg in "images"). Check the tooltip for details to track down the source. The item can still be checked manually. 
	- An item that was successfully checked will state "OK" (for lack of an adequate way to display a checkmark).

The three buttons on the bottom of thee window do the following:
- "Back" goes to the previous checklist. On the very first checklist, it will read "[End]".
- "Index" goes 	back to the cheecklist index.
- "Next" goes to the next checklist in sequence. On the very last checklist, it will read "[End]".

Automatic page flipping based on `sw_continue` is supported.

&nbsp;

## 4. Troubleshooting <a name="trouble"></a>

These are solutions for the msot common problems I've encountered during testing:

- Problem: My checklist does not show up.   
Solution: Make sure it is named correctly and that it has proper checklist titles (see formatting requirements above).
- Problem: A checklist item will not evaluate correctly.   
Solution: Make sure that the item complies to the supported operations.
- Problem: FlyWitLua crashes due to an Xchecklist checklist.    
Solution: Check the checklist text file for syntax errors or accidential typos. Especially dataref evaluation is extremely vulnerable to causing errors.

&nbsp;

## 5. License & credits <a name="license"></a>

[EUPLv1.2](https://eupl.eu/1.2/en/)

Credits:

William B. Good and Michal for the [original Xchecklist plugin](https://github.com/sparker256/xchecklist) for X-Plane whose checklist file specification served as the basis for this utility.

William B. Good and Steven L. Goldberg for maintaining the FlyWithLua plugin for X-Plane.

Lumo (by Proton; various models), Ecosia AI (Mistral) and Qwen coder 3.5 for assistance.