# aDF - Raid Debuff Tracker

<img src="https://raw.githubusercontent.com/svengabr/ForeverADF/main/media/logo.png" alt="aDF logo" width="128">

A port of [aDF](https://turtle-wow.fandom.com/wiki/ADF) for WoW Forever. aDF is the debuff frame raids on Turtle WoW use to see whether Sunder Armor, Faerie Fire and the curses are on the boss.

It is a small grid of icons. An icon is lit while the debuff is on your target and dark while it is missing, and it shows the stacks and the time left. It keeps working in combat.

![aDF in the game](https://raw.githubusercontent.com/svengabr/ForeverADF/main/media/gallery/01-ingame.jpg)

## What it does

- If your target is friendly, the frame shows what that player is attacking. A healer who has the tank targeted sees the boss's debuffs.
- You pick which debuffs are tracked, how big the icons are and how many sit in a row. Anything that isn't in the list you add by spell ID.
- The icons stand in the order you want: drag the debuffs in the options, for example to have the tank's debuffs next to each other.
- Debuffs that do the same job can share one icon, which lights up when any of them is on the target: Sunder Armor
  and Expose Armor, Faerie Fire and Curse of Recklessness, Scorpid Sting and Insect Swarm, and Demoralizing Shout,
  Demoralizing Roar and Curse of Weakness. Each pair or trio has its own option.
- Lit icons show stacks and the time left, as a number, a cooldown spiral or both.
- New rows go down or up and the icons to the right or to the left, so the frame also fits above your target frame. The first icon always keeps its place.
- The time left can be smaller or bigger and stand at the top, center or bottom of the icon, or above or below it.
- The font of the stacks and the time is yours to choose: the game's own fonts and, if another addon brings LibSharedMedia, every font registered there.
- Alt + click on an icon tells your raid or party that the debuff is missing. It only writes when you click.
- The frame can hide itself out of combat, outside of a group or without a target.

Type `/adf` for the options. To move the frame, hold Shift and drag it. `/adf show`, `/adf hide`, `/adf lock` and `/adf reset` do what they say.

![The options](https://raw.githubusercontent.com/svengabr/ForeverADF/main/media/gallery/02-options.jpg)

## Debuffs in the list

| Default | Debuffs |
| --- | --- |
| On | Sunder Armor, Expose Armor, Faerie Fire (caster and feral), Curse of Recklessness, Curse of the Elements, Armor Shatter (Annihilator), Spell Vulnerability (Nightfall) |
| Off until you tick them | The three paladin judgements, Demoralizing Shout, Demoralizing Roar, Thunder Clap, Scorpid Sting, Insect Swarm, Hunter's Mark, Curse of Weakness, Curse of Tongues |

The list only has debuffs that help the whole raid. On Forever, Improved Scorch, Winter's Chill, Improved Shadow Bolt and Shadow Weaving only help the player who applied them, so they are not in it. You can still add them by spell ID.

## What aDF had and this does not

I tried these and took them out again, because the Forever client doesn't allow them:

- The armor number and the resistances. Ask Forever for an enemy's armor and it answers 0, for every mob.
- Announcing debuffs in chat. In combat, addons can't read a unit's debuffs. The game draws the icons itself, so the addon never finds out which ones are lit.
- Curse of Shadow. Its vanilla spell IDs don't exist in Forever. If you find it under other IDs, add it as your own debuff.

## Credits

The idea and the look come from aDF. Atreyyo wrote the original for the 1.12 client, [Zebouski](https://github.com/Zebouski/aDF) maintained it for Turtle WoW with contributions by Goffauxs, and [Autignem](https://github.com/Autignem/aDF) rewrote it as version 4, the one Turtle WoW players use today. The code here is new, and how to show debuffs in combat I learned from reading [Platynator](https://www.curseforge.com/wow/addons/platynator).

If you play on Turtle WoW, you want the original, not this.

## About me

I'm Sven. I've been a software developer for over 20 years, and I write and maintain my World of Warcraft addons in my free time. They are free and open source, and they will stay that way.

Found a bug or have an idea? Open an [issue](https://github.com/svengabr/ForeverADF/issues) or send me a DM on [CurseForge](https://www.curseforge.com/members/conoar).

## License

GPL-3.0-or-later
