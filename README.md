<img src="icon.png" width="96" align="right" alt="">

# Snipe For Animals Macro

> **This macro is merging into [Huss](https://huss.cat/) and will no longer receive updates.** Huss is a free, open source macro for the same game, and I'm one of its developers. [Download Huss](https://huss.cat/) or [join the Discord](https://discord.gg/nqYnB3GFWy).

A macro that plays the Roblox game **Snipe for Animals** for you. It watches your screen and moves the mouse and keyboard like you would. It's written in AutoHotkey v2.

## What it can do

**Hunt animals** is the main one. It walks up to the line, zooms in, finds the rarest animal it can and shoots it, then does it all again. You choose which rarities it's allowed to shoot.

**Index hunt** fills in your Animal Index. It checks which zone you haven't finished, hunts the animals you're missing there and claims the reward when you're done.

**Mystery hunt** goes after Mystery animals and has two styles. You can farm one area, where it shoots the first animal it finds, over and over. Or let it fill your mystery index: it looks up which one you miss first, farms that area until it is caught and then goes on with the next one.

**Leaderboard** is for climbing the leaderboard. It walks to the line and clicks nonstop until it hits something, no matter what, and then goes again. Use the Bandit Six gun and be in one of the two middle bases.

**Shooting range** walks into your shooting range and clicks the purple x2 bubbles for you.

**Event** farms the Goblin Mine. Walk into the mine yourself and start it there. It melts the gold until your tank is full, presses it into coins and keeps doing that until the mine closes. It never buys anything.

You can also have it:

- equip your best animals every few shots
- sell everything in your backpack every few shots (it always equips your best ones first)
- open the game by itself, and rejoin if you get disconnected
- go for rare spawns: when the game announces one, any macro except Leaderboard and Event can stop, hunt it and then go on. You pick which macros and which rarities
- use a Lucky Snipe on those, and turn it off again afterwards
- send its log, rare spawns and a picture of the catch to your Discord, and mention a user or role for each rarity
- draw boxes around whatever it sees and aims at, which is fun to watch (that's Advanced mode)

While it runs, **F6** hides the boxes and the log on Roblox, and pressing it again brings back the ones you had on. Your settings don't change, and the next start shows them again.

## Getting started

1. Install [AutoHotkey v2](https://www.autohotkey.com/).
2. Download the [latest release](https://github.com/jackappleteam/snipe-for-animals-macro/releases/latest) and extract the zip. Keep the files together, the macro needs them.
3. Keep Roblox maximized.
4. Open `main.ahk`, pick what you want it to do and press **F7**. If you're not in Snipe for Animals yet, it opens the game first. If you're in another game, it leaves you there and tells you.

Press **F7** again to stop. If something goes wrong, **F8** stops everything right away and opens the menu again. With nothing running, **F8** closes the macro.

When there's a new version, a yellow bar shows up at the top of the menu. Click **Download and install** and the macro updates itself. Your settings stay.

Using the shooting range? You don't have to walk there: it resets your character and walks into your range by itself.

## Before you run it

- It's made for a 1920 x 1080 screen. 2560 x 1440 works too, but I can't promise anything on other sizes.
- Roblox has to stay in front the whole time, so you can't really use your PC while it's running.
- Selling can't be undone! It's off until you turn it on.
- Don't share your `settings.ini`. If you set up Discord, your webhook link is in there.

If it does something weird, open an issue and tell me what happened. A screenshot helps a lot.

