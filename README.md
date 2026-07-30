# FlyWithLua Xchecklist (FWLXCL) for X-Plane 12

This is an implementation of the [Xchecklist](https://forums.x-plane.org/files/file/20785-xchecklist-linwinmac/) checklist format in [FlyWithLua](https://forums.x-plane.org/files/file/82888-flywithlua-ng-next-generation-plus-edition-for-x-plane-12-win-lin-mac/).    
By using FlyWithLua's integrated imgui library, it is possible to draw a VR friendly window for displaying Xchecklists.    
FWLXCL tries to support as much of the original Xchecklist syntax as possible.

&nbsp;

## Xchecklist compatibility

Most of the Xchecklist checklist syntax is supported. Refer to the original [Xchecklist user manual](https://github.com/sparker256/xchecklist/blob/master/docs/XchecklistUserManual.pdf) and the large assortment of [user created cxhecklists](https://forums.x-plane.org/files/category/183-xchecklist-checklists/) for help creating checklists.

&nbsp;

### Supported

- Checklist definition: `sw_checklist`.    
**Note:** Each checklist **must* possess a section/chapter/checklist title in order to show up in FWLXCL's checklist selection, i.e. `sw_checklist:Flight Preparation:Flight Preparation`
- Color table definitions with `sw_define_colour:[name of color]:R,G,B`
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
 The depth of the nesting can (in theory) be unlimmited, but note that less is always more.
- Automatic progression to the next checklist with `sw_continue`, with or without dataref evalutions.


&nbsp;

### Not supported

- Mathematical operations on values in dataref evaluations, i.e. no addition, subtractrion, multiplication, etc.
- `sw_iteminfo`, which can not be checked manually and always requires a dataref. Its usage would block any checklist progress whatsoever if the dataref evaluation fails due to some bug, so I left this out. Replace this with `sw_item` or `sw_item_c`.
- `sw_remark`, which is only for the speech synthesizer. Since I do not support speech synthesis, supporting this does not make any sense either.
- `sw_show`, which displays a checklist under a certain condition. Too much diffdiculty implementing this, too little use. And already controversial in the original Xchecklist specification (see Xchecklist manual section 10.6).

&nbsp;

## Troubleshooting

These are solutions for the msot common problems I've encountered during testing:

- Problem: My checklist does not show up.   
Solution: Make sure it is named correctly and that it has proper checklist titles (see formatting requirements above)
- Problem: A checklist item will not evaluate correctly.   
Solution: Make sure that the item complies to the supported operations.
- Problem: FlyWitLua crashes due to an Xchecklist checklist.    
Solution: Check the checklist text file for syntax errors. Especially dataref evaluation is vulnerable to causing errors.
