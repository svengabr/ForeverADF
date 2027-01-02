# Changelog

## 2.10.0

- The growth direction can be changed: new rows go down or up, the icons of a row to the right or to the left. With
  "Up" the frame fits above the target frame. The first icon now keeps its place when you tick more debuffs; until
  now the whole frame moved. Your frame stays where it is.
- The time left has a size of its own (50 to 200%) and a position: at the top, center or bottom of the icon, or above
  or below it. Thanks to os18991 for both ideas!

## 2.9.0

- The icons stand in the order you want: drag a debuff to its new place in the list of the options, for example to
  have Sunder Armor, Demoralizing Shout and Thunder Clap next to each other. "Default order" puts them back. In
  combat the icons keep their places and move after the fight. Thanks to Jayolol for the idea!

## 2.8.0

- Alt + click on an icon tells your raid or party that the debuff is missing on the target. The addon cannot see in
  combat which debuffs are up, so it never writes on its own: you look at the frame and click.
- The font of the stacks and the time can be chosen in the options: the game's own fonts and, if another addon brings
  LibSharedMedia, every font registered there.

## 2.7.0

- Scorpid Sting and Insect Swarm are in the list. Both lower the target's chance to hit by 2%. They are off until
  you tick them; if you had added one of them by spell ID, it stays on.
- New option "One icon for Scorpid Sting/Insect Swarm": both share one icon, which lights up when either is on the
  target and shows the one that is up.

## 2.6.1

- Fixed: the shared icons of the "One icon for ..." options stayed dark in instances and in combat when two of
  their debuffs were on the target at once, for example Faerie Fire and Curse of Recklessness in a raid.

## 2.6.0

- New option "Show cooldown spiral": a clock sweep on each lit icon shows how much of the debuff is left. It is
  off by default. The game draws it, so it works in combat like the time text.

## 2.5.0

- The list only has debuffs that help the whole raid. On Forever, Improved Scorch, Winter's Chill, Improved Shadow
  Bolt, Shadow Weaving and Ignite only help the player who applied them, so they were removed. You can still add
  them by spell ID.
- `/adf shots` also lights the shared icons of the merge options.

## 2.4.2

- The options window, the chat messages and the creator tooltip use the new name "aDF" instead of "Forever ADF".

## 2.4.1

- New languages: Italian, Korean, Simplified Chinese and Traditional Chinese.
- The addon list shows the name as "aDF - Raid Debuff Tracker".

## 2.4.0

- New option "One icon for Faerie Fire/Recklessness": Faerie Fire and Curse of Recklessness share one icon, which
  lights up when either is on the target and shows the one that is up.
- The addon is now called "aDF - Raid Debuff Tracker" in the addon list.

## 2.3.0

- New option "One icon for Sunder/Expose Armor": Sunder Armor and Expose Armor share one icon, which lights up
  when either is on the target and shows the one that is up.

## 2.2.0

- New option "One icon for attack power debuffs": Demoralizing Shout, Demoralizing Roar and Curse of Weakness
  share one icon, which lights up when any of them is on the target and shows the one that is up.
- Curse of the Elements is back in the list, with its spell ids on Forever (ranks 1–4).
- Fixed: after switching targets (Tab and back) the frame showed no debuffs until one changed.

## 2.1.0

- The addon's creator has a "Forever ADF Creator" line in the tooltip.

## 2.0.1

- `/adf shots` takes the screenshots for the gallery, with made-up debuffs lit on the frame. `/adf shots demo`
  shows those made-up debuffs for pictures taken by hand.
- The addon list shows the addon's own icon.
- New languages: French, Spanish, Brazilian Portuguese and Russian.
- The options window is wider, so long debuff names are no longer cut off.

## 2.0.0

Forever ADF is now a pure debuff frame. Everything the Forever client does not support was removed:

- Removed the armor line and the resistance line: the client answers 0 for both on every enemy.
- Removed chat announcements and the armor total: in combat the client does not let addons know which debuffs
  are up, so both only ever worked outside of fights.
- Own debuffs are added by spell ID only; entries by name could not be shown in combat and were dropped.
- The icons are drawn by the game's aura container alone, in and out of combat. `/adf debug` is gone.

## 1.2.2

- The resistance line is hidden while the client answers 0 for every school, which it does for all enemies.
- Options window: wider debuff columns, no more overlapping label, button and tooltip.
- Built-in debuffs whose spell does not exist in the client (on Forever: Curse of the Elements, Curse of Shadow,
  Ignite) are left out of the list. Add them by their Forever spell ID if they exist under another one.

## 1.2.1

- Out of combat the addon may read whether a slot is lit, in combat the client refuses (tested in the client).
  So in combat the icons work, and the armor line shows `?`; the total and the chat announcements are back as
  soon as the fight ends.
- Where a debuff's rank is hidden, the estimate assumes the highest rank you know yourself instead of the
  highest in the game.

## 1.1.1

- The armor line no longer shows `0` in combat; it shows `?` there, as intended.

## 1.1.0

- Debuff icons now work in combat. The client hides a target's debuffs from addons while you fight, so the icons
  are drawn by the game's own aura container: one slot per tracked debuff, filled in by the client with icon,
  stacks and remaining time.
- In combat the armor line shows `?`, because the addon cannot add up debuffs it is not allowed to read.
  Announcements of single debuffs and of the armor total work out of combat only.
- Debuffs added by name only (no spell ID) cannot get a slot and show `?` in combat. Add them by spell ID.

## 1.0.1

- The client does not hand out an enemy's armor. Instead of a false `0`, the frame now shows how much armor the
  active debuffs take off (vanilla values), e.g. `-1525`; right-click announces that number.
- In combat the client hides the names of a target's debuffs. The addon now remembers debuffs it identified
  before, asks the client for each tracked debuff directly, and only shows `?` where it really cannot tell.
- With "announce when armor goes back up" on, a lost armor debuff is reported even without an armor value.
- `/adf debug` prints what the client hands out about the target, for bug reports.

## 1.0.0

First release: a port of the Turtle WoW addon aDF to WoW: Forever.

- Target armor with damage reduction tooltip, optional resistances.
- Debuff icons with stacks and remaining time, 22 debuffs built in, own debuffs by spell ID or name.
- Friendly targets show what they are attacking.
- Right-click announcements, optional message when the armor goes back up.
- Options window (`/adf`), English and German.
