# SmokedAuras

A lightweight WeakAuras alternative: an addon for **World of Warcraft: Legion 7.3.5** (WoW Legion) that shows your cooldowns, buffs, procs and alerts as icons you place on screen.

It is for people who need those things and no more: no custom code, no combat log, and no work at all until you make a group.

## What it does

- **Ability groups:** your abilities, items and trinkets with their cooldowns, charges and counts.
- **Buff groups:** an icon appears only while a buff or proc is on you.
- **Alert groups:** a big icon with your own words and a sound when a listed buff or debuff is on you, your target or the first boss.
- Setups are saved **per character and specialisation**, and a group can be **shared** with your other characters.
- **Export and import:** hand a group, or your whole setup, to someone else as a text.

## Install

1. Download `SmokedAuras-<version>.zip` from the [Releases page](https://github.com/critsa/SmokedAuras/releases) and unpack it.
2. Copy the two folders, `SmokedAuras` and `SmokedAuras_Options`, into `World of Warcraft\Interface\AddOns`.
3. Restart the game.

`SmokedAuras` runs while you play. `SmokedAuras_Options` is the editor and loads only when you open it.

## Quick start

1. Type `/sa` (or `/smokedauras`), or click the SmokedAuras button on the minimap.
2. Click **Add new...** and choose **Ability group**.
3. On the **Abilities** tab, drag an ability onto the group.
4. Drag the blue box on screen to where you want the icons.
5. Close the window with `Esc`.

While the editor is open, every group shows as a labelled blue box you can drag. When it is closed, the icons are locked and ignore the mouse.

---

# Manual

## The minimap button

Left click opens the window. Drag the button to move it round the map. `/sa button` hides or shows it.

## The window

**Left side:** what you can drag into a group.

| Tab | Contents |
|---|---|
| **Abilities** | The active spells of your current specialisation, and any you added by ID |
| **Items** | Your two trinket slots, the Healthstone and usable items in your bags |
| **Procs** | Buffs to follow: a starter list, the ones the addon has noticed on you, and IDs you added |
| **Shared Groups** | Groups shared by your characters |

**Right side:** your groups.

| Button | What it does |
|---|---|
| **Add new...** > **Ability group** | Cooldowns |
| **Add new...** > **Buff group** | Buffs and procs |
| **Add new...** > **Alert group** | Warnings with words and sound |
| **Copy from spec...** | Adds groups of another specialisation to this one: a single group, or all of that specialisation |
| **Export all** | Every group of this specialisation as one text |
| **Import string** | Adds groups from a text |
| **Import Apaki presets** | Adds ready groups from the addon's library (see below) |

Drag the corner at the bottom right of the window to make it taller.

## Settings every group has

| Control | What it does |
|---|---|
| Arrow | Folds the group into one line, or opens it |
| Name, and the cog beside it | The cog opens a small box for a new name (`Enter` saves, `Escape` cancels) |
| **Not shared** / **Share: …** (list) | Who the group is shared with |
| **Delete** / **Remove** | Deletes the group; a shared group is only removed from this specialisation. Click twice |
| **Slot size** | Icon size, 20 to 64 |
| **Scale** | 0.5 to 2 |
| **Gap** | Space between icons, 0 to 20 |
| **Re-center** | Brings the group back to the middle of the screen. Click twice |
| **Horizontal** / **Vertical** (list) | The direction of the icons |
| **Export** | This group as a text |

### Position menu (right-click a blue box on screen)

| Control | What it does |
|---|---|
| **Centre horizontally** | Puts the group in the middle of the screen, left to right |
| **Centre vertically** | Puts the group in the middle of the screen, top to bottom |
| **X** / **Y** | The group's centre, measured from the centre of the screen. Positive X is right, positive Y is up. Press `Enter` to apply; `Tab` switches box |

## Ability groups

If an ability is missing from the **Abilities** tab, type its number in **Spell ID** under the list and click **Add to list**. It is kept for this character; right-click it and choose **Remove from list** to take it off again (groups that already have it keep it). An added spell you do not have stays hidden on screen until you have it.

Drag abilities and items onto the group in the window, or straight onto its box on screen. Drag an icon within the group to reorder it, or away from it to remove it. Abilities you do not currently have (for example, a talent you did not pick) are hidden. A group may list talents that replace each other; on screen each spell is shown once, and in the window the other choices keep their own pictures. When a talent replaces an ability with another one (for example Mind Bomb in place of Psychic Scream), the same icon follows the new spell: its picture, cooldown and ID.

Each icon shows:

- the cooldown swipe, and charges or item count
- a blue tint when you lack the resource, a dark tint when it cannot be used
- the game's own glow when the ability procs
- while it is on cooldown: the time left in red (the global cooldown does not count; with charges, only when none is left)
- while the buff it gives is on you: that buff, with its remaining time in green

The red time replaces the cooldown numbers of the game or of OmniCC on these icons. A recharging ability that still has a charge shows no red time.

### Options of one icon (right-click it in the window)

| Option | Default | Meaning |
|---|---|---|
| Grey while on cooldown | On | The global cooldown does not count |
| Glow when it is ready again for N seconds | Off, 1 s | `0` keeps glowing until you use it |
| Glow while the buff is up | Off | |
| Track debuff on target | Off | Spells only. While your own debuff from this ability is on your current target, its remaining time shows in yellow (found by the spell's name). The picture and the cooldown swipe stay |
| Buff / debuff spell ID | Automatic | Type an ID if the wrong buff or debuff, or none, is shown |

Under each ability group, **Show buff duration on ability** lists the abilities that give a buff. Untick one to show only its cooldown.

## Buff groups

An icon appears only while its buff is on you, **whoever cast it**, and the others close the gap. One spell ID is one icon.

Add buffs in any of these ways:

- drag one from the **Procs** tab
- drag an ability from the **Abilities** tab (the group follows the buff it gives)
- type a number in **Add by spell ID**

Right-click a buff icon in the window to make it glow while it is on you.

### The Procs list

Short buffs you give yourself (2 minutes or less) are added to this list as the addon sees them. The buffs of your own abilities are not. Right-click an entry and choose **Remove from list** to take it off. IDs you add by hand appear on all your characters.

## Alert groups

An alert shows a big icon, your words under it, the time left and the stacks, **only while the aura is active**. It can play a sound when it appears.

**Text size** (10 to 32, default 16) sets how big the words of the group are.

A new alert group works **only in dungeons, raids and scenarios**. Untick **Only in dungeons and raids** to use it everywhere.

### Add an alert

1. Make or open an alert group.
2. Type the **spell ID** of the aura.
3. Pick **On me**, **On target** or **On boss** (the first boss) from the first list.
4. Pick **Debuff** or **Buff** from the second list.
5. Click **Add**. The new entry appears at the top.
6. Type the words (use ` / ` for a new line) and press `Enter`. They may be wider than the icon; very long ones wrap, and the icons make room for them.
7. Pick a sound from the list: no sound, or one of the game's own (raid warning, alarm clocks, alert, three chimes, boss emote and whisper). You hear it as you pick it.

Hover an entry's icon or name to see the game's tooltip of the aura. An entry matches its spell ID, and also any aura with the same name. Use **Search** and the `<` `>` buttons to move through long lists. `X` removes an entry.

To change whom an entry watches, or buff / debuff, click **Edit** on it (or right-click its icon or name): two lists take the place of the words. Click **Done** to get the words back.

While the editor is open, the box on screen shows the entries of the page you are looking at (8 per page), so you see their icons and words; it follows the pages and the search. A folded group shows up to three samples.

## Sharing groups between characters

Open the share list on a group's name line and pick who it is offered to:

| Choice | Offered to |
|---|---|
| Not shared | Only this specialisation |
| Characters of this spec | Your characters with the same specialisation |
| Characters of this class | Your characters of the same class |
| The whole account | Everyone on the account |

On another character, open the **Shared Groups** tab:

- **Add universal:** the same group. A change made by anyone changes it for all who added it this way.
- **Add copy:** your own independent copy.
- **X** (corner of a group in the list): deletes the shared group **for everyone**. Every character that added it as universal loses it; copies stay. It asks twice and cannot be undone.

Choosing **Not shared** again asks for confirmation first. You then get your own copy, disconnected from the shared group; characters who already added the group keep it.

## Ready presets

**Import Apaki presets** (top of the window) offers the dungeon alerts and, for each of the 12 classes, a **Big** and a **Small** ability group per specialisation. Tick what you want and click **Import**.

- Nothing is overwritten. A preset whose name you already have comes as a new group, with `-1`, `-2` and so on.
- The presets appear in the **Shared Groups** tab: each class preset on characters of its specialisation, dungeon alerts on every character. Add them with **Add universal** or **Add copy**.
- An update of the addon only changes the library. Groups you already imported stay as you left them; import again to get the newer version beside your own.

They are a starting point: change them as you like.

## Export and import

**To give someone a group:** click **Export** on the group (or **Export all** at the top). The text is already selected: press `Ctrl+C` and paste it into a chat, a message or a text file. Send long texts as a file; chat programs may cut them.

**To add someone's groups:** click **Import string**, click in the box and press `Ctrl+V`. The addon shows what the text holds; **Add these groups** adds them to your current specialisation. Nothing you have is replaced, and importing the same text twice gives you two copies.

A text carries the groups with their icons and options, size, scale, gap, direction and position, alert words and sounds, the spell IDs added by hand, and which buff each ability gives. Imported groups are your own; share them with your characters with the share list as usual. Abilities you do not have stay hidden.

A pasted text is read as data only and is never run as code. A text that is incomplete or damaged is refused.

## What it does not do

- No combat log, so no warnings about enemy casts
- No custom code, and it cannot read WeakAuras strings (its export texts are its own)
- Debuffs on you only in alert groups (an ability can also show the time of your own debuff on your target)
- No alert warnings are on by default: add your own, or import the ready **Dungeon alerts** (see Ready presets)

## Performance

The addon reacts to the game's events, does at most one update per frame, and listens only for what your groups need. With no groups it does nothing.

## Your settings

Saved in your `WTF` folder as `SmokedAuras.lua`: shared groups in the account's `SavedVariables`, everything else in each character's. Copy those files to back up your setup.

## Support

SmokedAuras is free. If you enjoy it and would like to leave a tip, you can do so on Ko-fi:
<https://ko-fi.com/apaki>

## Licence

SmokedAuras is free software under the [GNU General Public License, version 3](LICENSE).
