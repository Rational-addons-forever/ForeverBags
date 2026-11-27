# Forever Bags

Forever Bags gives the Baganator backpack and bank a compact, editable layout
based on Bagshui's built-in profile.
Both windows start with 13 columns and 35-pixel icons.
Empty groups are omitted when you open a window.

## Set up your bags

1. Install Baganator, Syndicator and the `ForeverBags` folder in your Forever
   client's `Interface/AddOns` directory.
   Enable them in the game's AddOns list.
   [Baganator downloads](https://www.curseforge.com/wow/addons/baganator)
   · [Syndicator downloads](https://www.curseforge.com/wow/addons/syndicator)
2. Open `/fbags` or click **Groups** in the backpack footer.
3. Click **Create profile** outside combat. Open your bags with your usual key.
   The same group order applies at the bank.

Setup creates a new Baganator profile named **Forever Bags**.
If that name is taken, it adds a number.
Switch back to your previous profile under **General → Profiles** in `/bgr`.

## Pick up and assign items

Left-click to pick up a stack. Alt-left-click and keep Alt held to show the
**+** targets in your bags or bank. You can also hold Alt after pickup.
Drop the item on a **+** to assign it to that group. A tooltip on the item
shows the shortcut. Dropping a stack on **Empty** moves it into a free bag slot.

Loot appears in its matching category as soon as the client has its item data.
Direct assignments take precedence in both windows. Version 1.2 retires the
automatic **Bucket** and **For sale** groups. Items previously shown there
return to their assigned or matching group on reload. A group you created
with either name still works.

## Keep the layout steady

The backpack and bank keep the configured column width. Categories stay in
their configured rows, and keep their column widths while the window is open.
New items appear immediately. A row grows taller when its items need more room.

Selling or transferring items leaves space in the layout until you reopen the
window or use **Sort**. These actions compact the categories again. Sort keeps
its usual Baganator behavior of arranging physical bag contents too.
Change the column count in Baganator's settings if you want a wider or narrower
window.

A newly populated category uses spare space or resizes its own row to fit.
If a row has more categories than can fit even at one column each, it continues
on another row. Alt-click assignment targets appear temporarily and return to
the normal layout when you release Alt or finish the assignment.

Switching characters or bank tabs, editing categories, and changing keyring
visibility also calculate a fresh layout. Tall inventories use Baganator's
scrollbar.

## Show or hide the keyring

The keyring starts hidden. Click **Show keyring** in the backpack footer to
display its contents and empty slots. Click **Hide keyring** to hide them again.
Each Forever Bags profile remembers your choice. Keys stored in ordinary bags
appear in their assigned categories. The toggle also works when viewing a
character's cached backpack. Change visibility outside combat.

## Edit a group

| To | In the group editor |
| --- | --- |
| Create a group | Click **New group**, then enter a name. Leave the search blank for a group you fill by hand. |
| Assign an item | Drag it onto the group name. You can also select the group, paste an item link or ID, and click **Assign**. |
| Remove an assignment | Select its group, enter the link or ID, and click **Remove** beside the item field. |
| Match items automatically | Enter a Baganator search such as `#recipe` or `#gear & #boe`. Direct assignments take precedence. |
| Resolve overlapping searches | Click **Priority** to raise it, or right-click to lower it. The earlier group wins a tie. |
| Reorder | Drag the group onto another row, or click **Move up** or **Move down**. Use **Row break** to start a new row in both windows. |
| Merge | Select the source, click **Merge into...**, then click the destination. It keeps its name, position and priority, and receives both item lists and search rules. |
| Save or discard | **Apply** saves the staged edits. **Revert** reloads the current groups. **Undo last apply** restores the preceding group configuration. |

A category assignment follows every copy of an item ID between bags and bank.
This includes copies with different random suffixes or enchants.
The editor changes how items are displayed. Baganator handles physical moves,
item clicks, searching and offline inventory.
Use its settings for nested sections, location-specific groups and advanced searches.

## What's in the default

The backpack and bank use Bagshui's five default rows.

| Row | Groups, in order |
| --- | --- |
| 1 | Explosives, Bags, Mounts/Companions, Openable, Junk, Uncategorized, Empty |
| 2 | Food, Drink, Consumables, Health, Mana, Potions/Runes, Buffs |
| 3 | Recipes, Profession Crafts, Profession Reagents, Trade Goods |
| 4 | My Gear, Bind on Equip, Gear |
| 5 | Quest Items, Tokens, Keys, Class Reagents, Class Items, Misc |

Health includes bandages and healing potions. Buff foods go in Buffs.
Misc holds trade tools and teleport items. A gray item goes to Junk if
a more specific Bagshui rule hasn't claimed it. Uncategorized holds the rest.

Open a primary profession once so the addon can learn its recipes and reagents.
My Gear includes bound armor and weapons and gear the addon has seen you wear.
Class-specific groups use the character whose bags or bank you opened.
The Bagshui rules use the client's item types, classic item IDs and tooltips.
English tooltip text helps classify unfamiliar Forever consumables.
Baganator shows free slots for ordinary and specialty bags under Empty.

An existing Forever Bags profile upgrades in place. The upgrade recognizes
the original starter rules and adds missing groups beside them. An item you
assigned to a starter group keeps that assignment when its automatic rule
changes. Your own groups, searches, row breaks and sections keep their order.
Bagshui's category data is credited in `Bagshui-LICENSE.txt`.

## Use EllesmereUI

Install and enable `ForeverBags_Ellesmere` alongside EllesmereUI if you want
the **Forever Bags → Bag groups** settings page and the themed editor.
Its **Group borders** switch also works from the standalone editor.
For the bag windows, select Baganator's **Ellesmere UI** skin in `/bgr`.
EllesmereUI's third-party skin settings control whether it paints the editor.
Keep Baganator as the active bag addon when using the bridge.

Designed for WoW Forever interface 16001.
Lua tests exercise the Baganator 868 and Syndicator 293 addon code.
The optional bridge targets the EllesmereUI 9.8.4 plugin interface.
