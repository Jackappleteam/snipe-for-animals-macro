#Requires AutoHotkey v2.0
#SingleInstance Force

; ============================================================
;  Snipe For Animals Macro
;  Pick a macro in the menu, then:
;  F6 = hide or show the boxes and the log on Roblox, while a macro runs
;  F7 = start / stop
;  F8 = emergency stop: stops at once and opens the menu again. With nothing running it closes
;  Macros only look and click while Roblox is the active window.
; ============================================================

Version := "1.8.1"     ; must be the same as the release on GitHub, or the update banner never goes away

; Opened from inside the zip, Windows only takes this one file out of it, and nothing works without the others
if !FileExist(A_ScriptDir "\animals.txt") {
    MsgBox("You need to unzip the macro before you can use it.`n`n"
        . "1. Go to the zip file you downloaded`n"
        . "2. Right-click it and choose Extract All`n"
        . "3. Open the new folder and run main.ahk from there`n`n"
        . "Already unzipped it? Then keep main.ahk in the same folder as animals.txt.", "Unzip the macro first", "Icon! 0x40000")
    ExitApp
}

; ---------- SETTINGS ----------
ScanEvery  := 40       ; ms between looks at the screen
AfterClick := 250      ; ms to wait after a click so the bubble can disappear
ClickHold  := 40       ; ms the left button is held
MaxMinutes := 0        ; stop by itself after this many minutes. 0 = never

; Hunting
RespawnGap := 30       ; ms between the keys that reset the character. Gets longer by itself on a slow computer
WalkKey    := "s"      ; key that walks to the line from where you land after a catch
WalkMax    := 45000    ; ms to walk before giving up
LineLost   := 2000     ; ms without seeing the line, while walking to it, before giving up
AfterCatch := 500      ; ms to wait at home before the next hunt
MaxSweeps  := 13       ; give up after this many scans of all the rows without a good animal
SweepWidth := 560      ; how far left and right to look, in pixels
SweepStep  := 70       ; pixels between looks
SweepRows  := [60, 150, 240, 330] ; how far down to look, in pixels: far first, then nearer
SettleTime := 60       ; ms to wait after moving the scope
AimBelow   := 60       ; pixels below the label to aim at
MineReach  := 0.47     ; how far the flame of the Goblin Mine goes. 1 = as far as the camera is from your character
MineMelt   := 1650     ; how long gold needs to melt, in ms
MineTilt   := 46       ; how far the camera looks down in the mine, in degrees
MineTurn   := 0.42     ; how many degrees the camera turns for every step of the mouse. It measures this itself when it starts
LookLower  := 90       ; how much lower to look while the scope zooms in for the mystery hunt, in pixels
PlaceId    := "134649509355224"    ; Snipe for Animals, to join it again
RejoinWait := [5, 15, 30, 60, 120, 300, 600, 600, 900, 900]    ; seconds to wait before each try to join again
AwayTime   := 20000    ; ms without your mouse and keyboard before it brings Roblox back by itself
SellAlong  := 0.448    ; the sell box is this far past the end of the line, as part of its length
SellAside  := 0.217    ; and this far to your side of it
RangeCircle := 0.061   ; how big the circle of your shooting range is: from its middle to its edge, as part of the length of the line
RangeAlong := 0.117    ; only if it cannot see that circle: it is about this far back from where you appear, away from the sell stand
RangeAside := 0.036    ; and this far toward the line, both as part of the length of the line
KnobLow    := 840      ; top of the red zoom knob when zoomed out, in a 1369 high window
KnobEnd    := -0.0645  ; the zoom goes on below KnobLow, to here. Only there it stands in the first zone
KnobHigh   := 429      ; and at max range

RecordEvery := 500     ; ms between pictures while recording a hunt
RecordRange := 5000    ; ms between pictures while recording the shooting range
RecordKeep  := 700     ; pictures to keep per run, the oldest go first (about 340 MB)
RecordRuns  := 3       ; recorded runs to keep, older ones are deleted

; Places it must never click, as fractions of the window: left, top, right, bottom
NoClickZones := [
    [0.82, 0.00, 1.00, 0.21],   ; Lucky Snipe (Robux)
    [0.86, 0.40, 1.00, 0.60],   ; Pets and the pass
    [0.84, 0.72, 1.00, 1.00],   ; x2 Range (Robux)
    [0.00, 0.24, 0.07, 0.63],   ; Deal, Shop, Index
    [0.40, 0.84, 0.60, 1.00]    ; Leave
]
; ------------------------------

Roblox := "ahk_exe RobloxPlayerBeta.exe"

; Use real pixels, also when the monitors have different scaling
DllCall("SetThreadDpiAwarenessContext", "ptr", -3, "ptr")
SendMode "Event"
DllCall("winmm\timeBeginPeriod", "uint", 1)    ; makes short waits really short

state := "idle"        ; idle or running
clicks := 0
startedAt := 0
recDir := ""           ; folder of the run being recorded
recFiles := []         ; pictures in it, oldest first
recAt := 0
recCount := 0
logLines := []         ; what the overlay shows: time, text, extra
logGui := 0
logText := 0
logSpot := ""
espGui := 0            ; the see-through window that Advanced mode draws on
espSpot := ""
rangeSeen := 0         ; when it was last in the shooting range, for Advanced mode
zoomSeen := { at: 0, zoom: -1, raw: -1 }    ; the zoom as last read, for Advanced mode
espList := Map()       ; what it draws, by kind
nowSees := ""          ; which screen the macro thinks it is on
phase := ""            ; what the hunt is doing now
lastShot := 0          ; the last picture the hunt looked at
viewOff := false       ; F6 hid the boxes and the log. Not saved: your settings stay as they are
spawn := 0             ; a rare animal that was announced and not looked for yet
spawnTold := []        ; the announcements of the last minutes
chased := 0            ; the announced one that was just shot at, to try once more after a miss
chaseZone := 0         ; the zone it is looking for one in, 0 = not doing that now
rareShot := 0          ; the announced animal that was just hit, to take a picture of it
luckyUsed := false     ; it turned Lucky Snipe on and has not seen it off again yet
aimedAt := 0           ; when it last aimed at an animal
popupAt := 0           ; when a window that got in the way was last closed
runId := 0
hunts := 0
laps := { from: 0, took: 0, sum: 0, count: 0 }   ; the stopwatch: from one catch to the next, or from one full tank to the next
pressed := 0           ; full tanks it pressed into coins in the Goblin Mine
mineYaw := 0           ; where the camera looks in the mine, in degrees from where it started
mineX := 0, mineY := 0 ; where you are in the mine, seen from where it started
mineSpeed := 0.5       ; how fast you walk there, measured while walking
mineWalk := 0          ; when it last added up how far it walked
mineMap := []          ; the gold it knows, with its place
mineBad := []          ; places where gold did not melt: too high, or behind something
mineWalls := []        ; where it walked against something
mineAway := false       ; it just used the press
mineIn := []           ; where it was in the mine in the last seconds
mineBack := false      ; it is walking back into the mine
mineOut := ""          ; the direction of the entrance, right after it walked out there
mineBurn := 0           ; the rock that burns right now
mineGold := []          ; all the gold of the map, and what it knows about it
mineHot := 0            ; the gold of the map that burned last
mineLost := 0           ; so many looks the lights on the floor were not where they have to be
mineHop := -99999       ; when it jumped last
mineFits := 0           ; how many lights fitted in the last look
mineDue := 0            ; and how many should have been there
mineDoubt := 0          ; for how long less fitted than it should, in milliseconds
mineWentX := 0, mineWentY := 0   ; how far it thinks it walked since it last saw where it is
mineInWall := false       ; whether the camera is inside a wall right now
mineChecks := []        ; the lights it found in the last seconds, and how many should have been there
mineEmpty := 0.5          ; with less than this in the tank it was pressed
mineSure := 0           ; when it last saw from two rocks where it is
minePlan := []          ; the gold it goes to, in this order
mineTurnKnown := false  ; it measured how far the camera turns
mineCam := { off: false, flat: 0, looks: 0, few: 0, at: 0 }   ; is the camera of the mine still the way it set it?
mineZone := 0           ; where the press is, with the steps around it
mineGainAt := 0         ; when the number above the tank changed last
mineLit := 0           ; when the flame was on last
mineAimX := 960, mineAimY := 400   ; where it goes to in the picture
minePicture := 0          ; the number of the last picture that was put on the map
mineSeen := 0          ; when it last saw the tank
sinceEquip := 0        ; shots since the best animals were last equipped
equipFails := 0
sinceSell := 0         ; shots since the backpack was last sold
sellFails := 0
indexZone := 0         ; Index hunt: the zone it is filling now. Mystery hunt: the area you picked
zoneFloor := 0         ; the hue of the floor in the zone it is hunting in, 0 = not known
FloorHues := [12, 9, 6.5]    ; the floors of Farm, Forest and Savanna, measured in the game
FarFloors := Map(17, 18, 18, 29.5, 19, 21)    ; the same for Myth, Alien Planet and Subzero. Only to zoom there
KnownLike := 0.85            ; an animal with colors from the game is this much like itself or more
indexNeed := []        ; the animals still missing in it
indexCheck := true     ; look in the index before the next shot
indexDone := Map()     ; finished zones whose reward was looked at in this run
indexShots := 0        ; shots since it last looked in the index
unlocked := 0          ; Mystery hunt: how many animals the index said you have
rangeNow := 0          ; your range as last read in the scope, 0 = not read
shotColors := 0        ; colors and rarity of the animal that was just shot
caught := ""           ; name of the animal that was just caught
respawned := false     ; the character was reset during the catch, so it comes back close to the line
respawnBad := 0        ; times in a row that this did not get to the line
needReset := false     ; reset the character before the next walk, as it got stuck
huntWin := 0           ; the Roblox window being used
openFirst := false     ; the game has to be opened before the macro can start
starting := false      ; Start or F7 was pressed and the macro is not running yet
rightHeld := false     ; the macro is holding the right mouse button
standAway := [0, -1]    ; which way on the screen leads away from the sell stand
pxPerCount := 0        ; measured in the scope on the first hunt
viewX := 0
viewY := 0
walkSide := ""         ; key that leads sideways to the line from your plot, learned on the way
seen := []             ; animals found in the current scan
; From most common to rarest
RankNames := ["Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret", "Ancient", "Divine", "Ethereal", "Cosmic", "Eternal", "Ascended", "Infinite"]
KnownWidths := Map(3, 75, 5, 171, 6, 111)    ; more are learned while hunting
SettingsFile := A_ScriptDir "\settings.ini"

; Updates
ReleasePage := "https://github.com/jackappleteam/snipe-for-animals-macro/releases/latest"
UpdateUrl := "https://api.github.com/repos/jackappleteam/snipe-for-animals-macro/releases/latest"
DownloadStart := "https://github.com/jackappleteam/snipe-for-animals-macro/releases/download/"
ZipName := "snipe-for-animals-macro.zip"
HussPage := "https://huss.cat/"
HussDiscord := "https://discord.gg/nqYnB3GFWy"
IconUrl := "https://raw.githubusercontent.com/jackappleteam/snipe-for-animals-macro/main/icon.png"    ; the profile picture in Discord, which has to be online
updateNew := 0         ; the newer release: version, url, hash
updateReady := false   ; there is one
updateBusy := false    ; it is being installed
updateWeb := 0         ; question to GitHub that is not answered yet
updateWhat := ""
updateSince := 0

Zones := []            ; every zone: name, range needed, best rarity
Animals := []          ; every animal: name, zone number, rarity, income, colors
NoLooks := Map()       ; animals it has no colors of yet, only their name and rarity
RealLooks := Map()     ; animals whose colors come from the game itself and not from a picture
LoadAnimals(A_ScriptDir "\animals.txt")
LoadAnimals(A_ScriptDir "\learned.txt")    ; real colors of animals you caught, added by itself
zone := 0              ; the deepest zone you can reach, read from your range in the scope

; ---------- MENU ----------
AppName := "Snipe For Animals Macro"
IconFile := A_ScriptDir "\icon.ico"
try TraySetIcon IconFile
; its own place in the taskbar. Otherwise Windows shows the icon of AutoHotkey there
try DllCall("shell32\SetCurrentProcessExplicitAppUserModelID", "wstr", "JackAppleTeam.SnipeForAnimalsMacro")
A_IconTip := AppName

; side = left bar, card = boxes, field = buttons and inputs
Themes := Map(
    "Dark",     { bg: 0x17181C, side: 0x101114, card: 0x212329, line: 0x343741, field: 0x2D3039, text: 0xF2F3F5, dim: 0x9BA0AB, accent: 0xE5383B, dark: true, alert: 0x58461D, alertText: 0xFFFFFF, alertDim: 0xCCCCCC, alertLine: 0x9A7524 },
    "Light",    { bg: 0xEEF0F3, side: 0xFFFFFF, card: 0xFFFFFF, line: 0xD5D9E0, field: 0xEBEDF1, text: 0x1B1D22, dim: 0x5F6672, accent: 0xD62F32, dark: false, alert: 0xFECD63, alertText: 0x000000, alertDim: 0x262626, alertLine: 0xB98A1E })
ThemeNames := ["Dark", "Light"]
themeName := IniRead(SettingsFile, "Menu", "Theme", "Dark")
if !Themes.Has(themeName)
    themeName := "Dark"
skin := Themes[themeName]
; the fade of the cards in the game's index, from top to bottom. Secret is the gray of its letters, as its card is nearly black
RankColors := [[0x9FB2D3, 0x546185], [0x47E557, 0x19882D], [0x23A7EC, 0x2961E0], [0xA63EEB, 0x6418CD], [0xFAC11D, 0xDA6609], [0xEB352D, 0xAB2E2B], [0x9494A8, 0x5C5C6E],
    [0xD7AE73, 0x815630], [0xEFB6DB, 0xDE54A6], [0xDBCCED, 0x946ACD], [0x7D6EE5, 0x3A2C85], [0xBBE6E9, 0x54A4C2], [0xE4D6BF, 0x9669D3], [0xF5D45F, 0x6E4E0C]]

MenuW := 780, MenuH := 476
BannerH := 34, bannerTop := 0    ; one banner, for Huss and for updates. bannerTop = how far they push the menu down now
page := "macro"
hovered := 0
parts := []            ; everything drawn in the menu

ui := Gui("+AlwaysOnTop -MaximizeBox", AppName)
ui.MarginX := 0, ui.MarginY := 0
ui.SetFont("s10", "Segoe UI")

; --- left bar
navMacro := MenuPart("nav", "all", 14, 158, 162, 38, "Macro", { under: "side", click: (*) => ShowPage("macro") })
navRare := MenuPart("nav", "all", 14, 200, 162, 38, "Rare spawns", { under: "side", click: (*) => ShowPage("rare") })
navDiscord := MenuPart("nav", "all", 14, 242, 162, 38, "Discord", { under: "side", click: (*) => ShowPage("discord") })
navSettings := MenuPart("nav", "all", 14, 284, 162, 38, "Settings", { under: "side", click: (*) => ShowPage("settings") })
startBtn := MenuPart("button", "all", 14, 334, 162, 46, "Start (F7)", { under: "side", main: true, click: (*) => StartMacro() })
stopBtn := MenuPart("button", "all", 14, 388, 162, 40, "Stop (F7)", { under: "side", click: (*) => StopAll() })
stopBtn.Enabled := false
status := MenuPart("text", "all", 220, 396, 530, 56, "Ready", { size: 13 })

; --- macro page
pickHunt := MenuPart("mode", "macro", 206, 16, 184, 31, "Hunt animals", { under: "bg", click: (*) => PickMacro(pickHunt) })
pickIndex := MenuPart("mode", "macro", 393, 16, 184, 31, "Index hunt", { under: "bg", click: (*) => PickMacro(pickIndex) })
pickMystery := MenuPart("mode", "macro", 580, 16, 184, 31, "Mystery hunt", { under: "bg", click: (*) => PickMacro(pickMystery) })
pickLeader := MenuPart("mode", "macro", 206, 49, 184, 31, "Leaderboard", { under: "bg", click: (*) => PickMacro(pickLeader) })
pickRange := MenuPart("mode", "macro", 393, 49, 184, 31, "Shooting range", { under: "bg", click: (*) => PickMacro(pickRange) })
pickEvent := MenuPart("mode", "macro", 580, 49, 184, 31, "Event: Goblin Mine", { under: "bg", click: (*) => PickMacro(pickEvent) })
; the mode you picked last time, so it is still picked after F8 or an update
picks := Map("Hunt", pickHunt, "Index", pickIndex, "Mystery", pickMystery, "Leader", pickLeader, "Range", pickRange, "Event", pickEvent)
picks.Get(IniRead(SettingsFile, "Menu", "Mode", "Hunt"), pickHunt).Value := 1
allBtn := MenuPart("button", "rarity", 622, 100, 60, 28, "All", { size: 12, click: (*) => SetAllRanks(1) })
noneBtn := MenuPart("button", "rarity", 690, 100, 60, 28, "None", { size: 12, click: (*) => SetAllRanks(0) })
rankBoxes := []
for rank, name in RankNames {
    box := MenuPart("check", "rarity", 218 + Mod(rank - 1, 5) * 108, 138 + (rank - 1) // 5 * 42, 102, 34, name, { color: RankColors[rank], size: 13, click: Flip })
    box.Value := IniRead(SettingsFile, "Rarities", name, 1)
    rankBoxes.Push(box)
}
sightNames := ["Anything ticked"]
for rank, name in RankNames
    if rank > 1
        sightNames.Push(name (rank < RankNames.Length ? " or better" : ""))
sightNames.Push("Nothing, scan them all")
sightNames.Push("The best 2 in my zone")
sightList := MenuPart("list", "rarity", 218, 322, 196, 36, "", { names: sightNames, click: (*) => PickSight() })
; saved under a new name since there are 14 rarities. With 12 the last two choices were 13 and 14
sight := IniRead(SettingsFile, "Hunt", "ShootAt", "")
if !IsInteger(sight) {
    sight := Integer(IniRead(SettingsFile, "Hunt", "ShootNow", 14))
    if sight > 12
        sight += 2
}
sightList.Value := Max(1, Min(sightNames.Length, Integer(sight)))    ; the last one follows your zone
; not a rarity you can tick, but the word above a mystery animal
RankNames.Push("Mystery"), RankColors.Push([0xE9E9F2, 0x6B6B78])
; the two styles of the mystery hunt
styleFarm := MenuPart("area", "mystery", 326, 98, 210, 29, "Farm one area", { click: PickStyle })
styleFill := MenuPart("area", "mystery", 542, 98, 210, 29, "Fill the mystery index", { click: PickStyle })
styleFill.val := IniRead(SettingsFile, "Mystery", "Style", "farm") = "index", styleFarm.val := !styleFill.val
mysteryInfo := MenuPart("text", "fill", 220, 316, 196, 52, "Press Start to read it", { size: 13 })
; the areas of the mystery hunt
areaBtns := []
for i, z in Zones {
    if i > 20
        break
    areaBtns.Push(MenuPart("area", "farm", 218 + Mod(i - 1, 5) * 108, 134 + (i - 1) // 5 * 33, 102, 29, z.name, { click: PickArea }))
}
areaInfo := MenuPart("text", "farm", 220, 316, 196, 52, "", { size: 13 })
PickArea(areaBtns[Max(1, Min(areaBtns.Length, ZoneNumber(IniRead(SettingsFile, "Mystery", "Area", ""))))], false)
equipBox := MenuPart("check", "hunt", 446, 290, 142, 26, "Equip best every", { plain: true, click: Flip })
equipBox.Value := IniRead(SettingsFile, "Equip", "On", 1)
equipLess := MenuPart("button", "hunt", 446, 322, 28, 36, "-", { size: 17, click: (*) => StepCount(equipEdit, -1) })
equipMore := MenuPart("button", "hunt", 522, 322, 28, 36, "+", { size: 17, click: (*) => StepCount(equipEdit, 1) })
equipEdit := ui.AddEdit("x480 y331 w36 h20 Center Number Limit3 -E0x200", Max(1, Min(999, Integer(IniRead(SettingsFile, "Equip", "Every", 10)))))
equipEdit.OnEvent("Change", (*) => SaveChoices())
; selling cannot be undone, so it is off until you tick it
sellBox := MenuPart("check", "hunt", 616, 290, 142, 26, "Sell all every", { plain: true, click: Flip })
sellBox.Value := IniRead(SettingsFile, "Sell", "On", 0)
sellLess := MenuPart("button", "hunt", 616, 322, 28, 36, "-", { size: 17, click: (*) => StepCount(sellEdit, -1) })
sellMore := MenuPart("button", "hunt", 692, 322, 28, 36, "+", { size: 17, click: (*) => StepCount(sellEdit, 1) })
sellEdit := ui.AddEdit("x650 y331 w36 h20 Center Number Limit3 -E0x200", Max(1, Min(999, Integer(IniRead(SettingsFile, "Sell", "Every", 10)))))
sellEdit.OnEvent("Change", (*) => SaveChoices())
indexInfo := MenuPart("text", "index", 220, 316, 196, 52, "Press Start to read it", { size: 13 })

; --- settings page
themeBtns := []
for i, name in ThemeNames
    themeBtns.Push(MenuPart("theme", "settings", 410 + (i - 1) * 174, 20, 166, 36, name, { click: PickTheme }))
recoverBox := MenuPart("switch", "settings", 220, 71, 530, 42, "Reconnect on disconnect", { note: "Rejoins, and starts over when stuck", click: Flip })
recoverBox.Value := IniRead(SettingsFile, "Hunt", "KeepGoing", 1)
logBox := MenuPart("switch", "settings", 220, 113, 530, 42, "Show the log on Roblox", { note: "A gray box in the bottom right corner, only while a macro is running", click: (part, *) => (Flip(part), PlaceLog()) })
logBox.Value := IniRead(SettingsFile, "Log", "Show", 1)
recBox := MenuPart("switch", "settings", 220, 155, 530, 42, "Record while it runs", { note: "Saves pictures of the last " RecordRuns " runs, to find out what went wrong", click: Flip })
recBox.Value := IniRead(SettingsFile, "Record", "Video", 0)
advBox := MenuPart("switch", "settings", 220, 197, 530, 42, "Advanced mode", { note: "Shows on Roblox what the macro sees, finds and aims at. F6 hides it", click: Flip })
advBox.Value := IniRead(SettingsFile, "Advanced", "On", 0)
respawnBox := MenuPart("switch", "settings", 220, 239, 530, 42, "Respawn after a shot", { note: "Resets your character during the catch, so it is back at the line sooner", click: Flip })
respawnBox.Value := IniRead(SettingsFile, "Hunt", "Respawn", 1)

; --- rare spawns page
rareMacros := Map()
for i, name in ["Hunt", "Index", "Mystery", "Range"] {
    box := MenuPart("check", "rare", 220 + (i - 1) * 134, 82, 128, 34, picks[name].label, { color: [0xF04848, 0xA82020], size: 13, click: Flip })
    box.Value := IniRead(SettingsFile, "RareSpawns", name, 1)
    rareMacros[name] := box
}
; the game only announces these. Each can use a Lucky Snipe and can mention someone else
rareRanks := Map(), luckyRanks := Map(), rareUsers := Map(), rareRoles := Map()
loop 4 {
    rank := A_Index + 10, name := RankNames[rank], y := 194 + (A_Index - 1) * 33
    box := MenuPart("check", "rare", 220, y, 104, 29, name, { color: RankColors[rank], size: 13, click: FlipRare })
    box.Value := IniRead(SettingsFile, "RareSpawns", name, 1)
    rareRanks[rank] := box
    ; off until you tick it, as it uses them up
    box := MenuPart("check", "rare", 336, y, 72, 29, "Use", { color: [0x9B4DF5, 0x5F17DC], size: 13, click: Flip })
    box.Value := IniRead(SettingsFile, "LuckySnipe", name, 0)
    luckyRanks[rank] := box
    rareUsers[rank] := HookField(420, y, 160, "MentionUser" name, "User ID", false, 7, 5)
    rareRoles[rank] := HookField(590, y, 160, "MentionRole" name, "Role ID", false, 7, 5)
}
rareInfo := MenuPart("text", "rare", 400, 150, 350, 20, "", { size: 12, dim: true })
photoBox := MenuPart("switch", "rare", 220, 331, 530, 42, "Send a picture of the catch", { note: "To Discord, when it catches an animal the game announced", click: Flip })
photoBox.Value := IniRead(SettingsFile, "Discord", "Picture", 1)
luckyUsed := IniRead(SettingsFile, "LuckySnipe", "LeftOn", 0) = 1

; --- discord page
; before it had its own page there was only the log to turn on, and problems were sent as soon as there was a link
hadHook := IniRead(SettingsFile, "Discord", "Webhook", "") != ""
hookBox := MenuPart("switch", "discord", 220, 20, 530, 42, "Send messages to Discord", { note: "Problems, rare spawns and catches, through a webhook of your channel", click: ToggleHook })
hookLogBox := MenuPart("switch", "discord", 220, 62, 530, 42, "Send the whole log too", { note: "Everything the log on Roblox says", click: Flip })
hookLogBox.Value := IniRead(SettingsFile, "Discord", "Log", IniRead(SettingsFile, "Discord", "On", 0))
hookBox.Value := IniRead(SettingsFile, "Discord", "Log", "") = "" ? hadHook : IniRead(SettingsFile, "Discord", "On", 0)
hookEdit := HookField(220, 110, 400, "Webhook", "Paste the webhook link of your logs channel here", true)
hookBtn := MenuPart("button", "discord", 632, 110, 118, 34, "Send a test", { size: 12, click: (*) => logHook.Test() })
hookInfo := MenuPart("text", "discord", 220, 150, 530, 22, "", { size: 12, dim: true })
splitBox := MenuPart("switch", "discord", 220, 194, 530, 42, "Own channel for rare spawns", { note: "Off: rare spawns and catches go to the logs channel", click: ToggleSplit })
splitBox.Value := IniRead(SettingsFile, "Discord", "Split", 0)
spawnEdit := HookField(220, 242, 400, "SpawnWebhook", "Paste the webhook link of your spawns channel here", true)
spawnBtn := MenuPart("button", "discord", 632, 242, 118, 34, "Send a test", { size: 12, click: (*) => TestSpawn() })
userEdit := HookField(326, 288, 206, "MentionUser", "User ID", false)
roleEdit := HookField(544, 288, 206, "MentionRole", "Role ID", false)
spawnInfo := MenuPart("text", "discord", 220, 330, 530, 22, "", { size: 12, dim: true })
logHook := Hook(hookEdit, hookInfo), spawnHook := Hook(spawnEdit, spawnInfo)
edits := [equipEdit, sellEdit, hookEdit, spawnEdit, userEdit, roleEdit, rareUsers[11], rareUsers[12], rareUsers[13], rareUsers[14], rareRoles[11], rareRoles[12], rareRoles[13], rareRoles[14]]

; --- update banner, only there when there is a new version
bannerText := MenuPart("alertText", "update", 16, 0, 300, BannerH, "", { under: "alert" })
updateBtn := MenuPart("alertButton", "update", 328, 5, 150, 24, "Download and install", { under: "alert", click: (*) => DownloadUpdate() })
newsBtn := MenuPart("alertButton", "update", 486, 5, 90, 24, "What's new", { under: "alert", click: (*) => Run(ReleasePage) })

; --- Huss banner, always at the top. The one for updates goes below it
MenuPart("alertText", "huss banner", 16, 0, 300, BannerH, "Merging into Huss!", { under: "alert" })
MenuPart("alertButton", "huss banner", 328, 5, 150, 24, "Download", { under: "alert", click: (*) => Run(HussPage) })
MenuPart("alertButton", "huss banner", 486, 5, 120, 24, "Join Discord", { under: "alert", click: (*) => Run(HussDiscord) })
MenuPart("alertButton", "huss banner", 614, 5, 90, 24, "More info", { under: "alert", click: (*) => ShowPage("huss") })
AddBanner("huss banner")

; the boxes and headings behind everything. Made last and put at the very back
backdrop := ui.AddPicture("x0 y0 w" MenuW " h" MenuH " 0xE 0x4000000")
DllCall("SetWindowPos", "ptr", backdrop.Hwnd, "ptr", 1, "int", 0, "int", 0, "int", 0, "int", 0, "uint", 0x13)

OnMessage 0x200, MenuHover
OnMessage 0x20, MenuCursor
ui.OnEvent("Close", (*) => ExitApp())
OnExit (*) => ReleaseKeys()
UseTheme(themeName)
HookHints()
ui.Show("w" MenuW " h" MenuH + bannerTop)
SetTimer PlaceLog, 300
SetTimer DrawEsp, 33
SetTimer DiscordTick, 500
if IniRead(SettingsFile, "Update", "Installed", "") = Version
    status.Text := "Updated to v" Version
else if luckyUsed
    status.Text := "Lucky Snipe can still be on. The next start turns it off, or press Q in the scope"
try IniDelete SettingsFile, "Update", "Installed"
SetTimer CheckUpdate, -1500
SetTimer (*) => CheckUpdate(), 3600000    ; its own function, as one function has only one timer

#HotIf state = "running"
F6:: ToggleView()
#HotIf state != "idle" or WinActive(Roblox) or WinActive(ui)
F7:: (state = "idle") ? StartMacro() : StopAll()
#HotIf
F8:: EmergencyStop()

; The number typed in the menu, at least 1
ShotCount(edit) => IsInteger(edit.Value) ? Max(1, Integer(edit.Value)) : 10

SetAllRanks(value) {
    for box in rankBoxes
        box.Value := value
    SaveChoices()
}

SaveChoices() {
    for rank, box in rankBoxes
        IniWrite box.Value, SettingsFile, "Rarities", RankNames[rank]
    IniWrite sightList.Value, SettingsFile, "Hunt", "ShootAt"
    IniWrite recoverBox.Value, SettingsFile, "Hunt", "KeepGoing"
    IniWrite recBox.Value, SettingsFile, "Record", "Video"
    IniWrite logBox.Value, SettingsFile, "Log", "Show"
    IniWrite advBox.Value, SettingsFile, "Advanced", "On"
    IniWrite respawnBox.Value, SettingsFile, "Hunt", "Respawn"
    IniWrite equipBox.Value, SettingsFile, "Equip", "On"
    IniWrite ShotCount(equipEdit), SettingsFile, "Equip", "Every"
    IniWrite sellBox.Value, SettingsFile, "Sell", "On"
    IniWrite ShotCount(sellEdit), SettingsFile, "Sell", "Every"
    IniWrite themeName, SettingsFile, "Menu", "Theme"
    IniWrite ModeName(), SettingsFile, "Menu", "Mode"
    for name, box in rareMacros
        IniWrite box.Value, SettingsFile, "RareSpawns", name
    for rank, box in rareRanks
        IniWrite box.Value, SettingsFile, "RareSpawns", RankNames[rank]
    for rank, box in luckyRanks {
        IniWrite box.Value, SettingsFile, "LuckySnipe", RankNames[rank]
        IniWrite Trim(rareUsers[rank].Value), SettingsFile, "Discord", "MentionUser" RankNames[rank]
        IniWrite Trim(rareRoles[rank].Value), SettingsFile, "Discord", "MentionRole" RankNames[rank]
    }
    IniWrite hookBox.Value, SettingsFile, "Discord", "On"
    IniWrite hookLogBox.Value, SettingsFile, "Discord", "Log"
    IniWrite splitBox.Value, SettingsFile, "Discord", "Split"
    IniWrite photoBox.Value, SettingsFile, "Discord", "Picture"
    IniWrite Trim(hookEdit.Value), SettingsFile, "Discord", "Webhook"
    IniWrite Trim(spawnEdit.Value), SettingsFile, "Discord", "SpawnWebhook"
    IniWrite Trim(userEdit.Value), SettingsFile, "Discord", "MentionUser"
    IniWrite Trim(roleEdit.Value), SettingsFile, "Discord", "MentionRole"
}

AnyAllowed() {
    for box in rankBoxes
        if box.Value
            return true
    return false
}

SetState(newState, message) {
    global state := newState
    idle := newState = "idle"
    startBtn.Enabled := idle
    pickRange.Enabled := idle
    pickEvent.Enabled := idle
    pickHunt.Enabled := idle
    pickIndex.Enabled := idle
    pickMystery.Enabled := idle
    pickLeader.Enabled := idle
    for btn in [styleFarm, styleFill, areaBtns*]
        btn.Enabled := idle
    for box in rankBoxes
        box.Enabled := idle
    for item in [allBtn, noneBtn, sightList, equipBox, equipLess, equipEdit, equipMore, sellBox, sellLess, sellEdit, sellMore]
        item.Enabled := idle
    stopBtn.Enabled := !idle
    status.Text := message
    AddLog(message)
}

; Minimizes the menu while the macro runs if it lies over Roblox: it would cover things the macro looks at
; and catch its clicks. Afterwards it always comes back, without taking the focus
ClearView(running) {
    if !running {
        if WinGetMinMax(ui) = -1
            DllCall("ShowWindow", "ptr", ui.Hwnd, "int", 4)
        return false
    }
    if WinGetMinMax(ui) = -1
        return false
    WinGetPos &x, &y, &w, &h, ui
    try WinGetClientPos &rx, &ry, &rw, &rh, Roblox
    catch
        return false
    if x < rx + rw and x + w > rx and y < ry + rh and y + h > ry {
        WinMinimize ui
        try WinActivate Roblox
        return true
    }
    return false
}

; Starting waits a moment for Roblox, so a second Start or F7 in that time does nothing
StartMacro() {
    global starting
    if starting or state != "idle" or updateBusy
        return
    starting := true
    try {
        if !pickLeader.Value or LeaderReady()
            BeginMacro()
    } finally {
        starting := false
        ; it did not start, so the menu comes back if it was minimized for it
        if state = "idle"
            ClearView(false)
    }
}

; The Leaderboard macro needs one gun, and catches the most from a middle base. It says that before every start. OK starts it
LeaderReady() {
    ; a message that belongs to a minimized menu would be hidden with it
    owner := DllCall("IsWindowVisible", "ptr", ui.Hwnd) and WinGetMinMax(ui) != -1 ? " Owner" ui.Hwnd : ""
    answer := MsgBox("For the most catches with the Leaderboard macro:`n`n"
        . "1. Use the Bandit Six gun`n"
        . "2. Be in one of the two middle bases`n`n"
        . "All set? Click OK to start.", "Before you start", "OKCancel Icon! 0x40000" owner)
    ; F8 or an update can have come in while the message was open
    if answer = "OK"
        return starting and state = "idle" and !updateBusy
    status.Text := "Equip the Bandit Six and be in a middle base, then press Start"
    return false
}

BeginMacro() {
    global spawn, spawnTold, chased, rareShot, rangeNow, viewOff, clicks, startedAt, runId, hunts, recDir, recFiles, recCount, recAt, lastShot, walkSide, sinceEquip, equipFails, sinceSell, sellFails, huntWin, indexZone, indexNeed, indexCheck, indexDone, indexShots, unlocked, openFirst, needReset, pressed
    if pickHunt.Value and !AnyAllowed() {
        status.Text := "Tick at least one rarity first"
        return
    }
    open := !WinExist(Roblox), covered := false
    if !open {
        text := LastLog()
        WinActivate Roblox
        WinWaitActive Roblox, , 1
        ; only now: a minimized Roblox has no place on the screen yet, so it would seem not to be covered
        covered := ClearView(true)
        Sleep 200
        ; F8 was pressed during the wait
        if !starting
            return
        shot := Capture(WinExist(Roblox))
        where := WhereIsRoblox(text, shot and PawButton(shot))
        if where = "other" {
            status.Text := "Roblox is in another game. Leave it first"
            return
        }
        open := where = "home"
    }
    if open and pickEvent.Value {
        status.Text := "Go into the Goblin Mine first, then press Start"
        return
    }
    openFirst := open
    needReset := false
    viewOff := false
    spawn := 0, spawnTold := [], chased := 0, rareShot := 0, rangeNow := 0
    clicks := 0, pressed := 0
    hunts := 0, sinceEquip := 0, equipFails := 0, sinceSell := 0, sellFails := 0
    runId += 1
    startedAt := A_TickCount
    laps.from := startedAt, laps.took := laps.sum := laps.count := 0
    recDir := "", recFiles := [], recCount := 0, recAt := 0, lastShot := 0, walkSide := ""
    huntWin := WinExist(Roblox)
    ; when it starts inside the scope it has not seen the mystery index yet, so then the area of last time
    indexZone := FillsMystery() ? ZoneNumber(IniRead(SettingsFile, "Mystery", "Filling", "")) : pickMystery.Value ? PickedArea() : 0, indexNeed := [], indexCheck := true, indexDone := Map(), indexShots := 0, unlocked := 0
    WatchLog(true)
    StayAwake(true)
    ; F8 can have come in by now, with a Reload that could not open the macro again
    if !starting {
        StayAwake(false)
        return
    }
    SetState("running", open ? "Opening Snipe for Animals..." : pickRange.Value ? "Starting the shooting range..." : pickEvent.Value ? "Starting in the Goblin Mine..." : pickIndex.Value ? "Starting the index hunt..." : pickMystery.Value ? "Starting the mystery hunt..." : pickLeader.Value ? "Going for the leaderboard..." : "Starting the hunt...")
    if covered
        AddLog("Menu minimized. F7 stops the macro")
    SetTimer Hunt, -400
}

StopAll(message := "") {
    was := state
    SetTimer Hunt, 0
    if was = "running" {
        ReleaseKeys()
        StayAwake(false)
        if message = ""
            message := "Stopped. " Tally()
        if luckyUsed and !LuckyStop()
            message .= "`nLucky Snipe can still be on: press Q in the scope"
        LogRun(message)
        if recDir != ""
            message .= "`nRecorded in " recDir
        SetState("idle", message)
    }
    ClearView(false)
}

; What the macro has done so far
Tally() => pickRange.Value ? "x2 clicked: " clicks : pickEvent.Value ? "Tanks pressed: " pressed : "Shots: " hunts

; F8: while a macro runs or starts, it lets go of everything and opens the macro again, so the menu
; is ready. With nothing running it closes the macro
EmergencyStop() {
    global starting
    if state = "idle" and !starting
        ExitApp
    starting := false
    SetTimer Hunt, 0
    ReleaseKeys()
    StayAwake(false)
    SetState("idle", "Stopped")
    Reload
    Sleep 2000    ; the new one closes this one during this wait
    ClearView(false)    ; only here when it could not open again
}

; ---------- HOW THE MENU IS DRAWN ----------
; One button, tick box, switch and so on. Works like a normal control: Value, Text,
; Enabled and Visible can be read and changed, and it redraws itself.
class MenuPart {
    __New(kind, page, x, y, w, h, text, more := {}) {
        this.kind := kind, this.page := page, this.w := w, this.h := h, this.label := text, this.more := more
        this.val := 0, this.on := true, this.shown := true, this.hover := false
        this.ctrl := ui.AddPicture("x" x " y" y " w" w " h" h " 0xE")
        if more.HasOwnProp("click") {
            run := (*) => this.on ? (more.click)(this) : 0
            this.ctrl.OnEvent("Click", run), this.ctrl.OnEvent("DoubleClick", run)
        }
        parts.Push(this)
    }
    Value {
        get => this.val
        set {
            value := Integer(value)
            if value != this.val
                this.val := value, this.Draw()
        }
    }
    Text {
        get => this.kind = "list" ? this.more.names[this.val] : this.label
        set {
            if value != this.label
                this.label := value, this.Draw()
        }
    }
    Enabled {
        get => this.on
        set {
            if value != this.on
                this.on := value, this.Draw()
        }
    }
    Visible {
        get => this.shown
        set {
            if value = this.shown
                return
            this.shown := value, this.ctrl.Visible := value
            this.Draw()
        }
    }
    Has(name) => this.more.HasOwnProp(name)

    Draw() {
        if !this.shown or !IsSet(backdrop)
            return
        w := this.w, h := this.h, c := skin
        under := this.Has("under") ? c.%this.more.under% : c.card
        ; faded when it cannot be used now
        fade(color) => this.on ? color : MixColor(color, under, 0.6)
        fades(color) => IsObject(color) ? [fade(color[1]), fade(color[2])] : fade(color)
        field := this.hover and this.on ? MixColor(c.field, c.text, 0.1) : c.field
        size := this.Has("size") ? this.more.size : 14
        art := Canvas(this.ctrl, w, h, under)
        switch this.kind {
            case "button":
                main := this.Has("main")
                fill := main ? (this.hover and this.on ? MixColor(c.accent, 0xFFFFFF, 0.14) : c.accent) : field
                art.Box(0, 0, w, h, 8, fade(fill))
                art.Write(this.label, 0, 0, w, h, main ? 16 : size, fade(main ? 0xFFFFFF : c.text), true, 1)
            case "nav":
                if this.val or this.hover
                    art.Box(0, 0, w, h, 8, this.val ? c.field : MixColor(c.side, c.text, 0.06))
                if this.val
                    art.Box(0, 9, 4, h - 18, 2, c.accent)
                art.Write(this.label, 16, 0, w - 20, h, 14, this.val ? c.text : c.dim, this.val)
            case "mode":
                art.Box(0, 0, w, h, 10, fade(this.hover and this.on ? MixColor(c.card, c.text, 0.06) : c.card), fade(this.val ? c.accent : c.line), this.val ? 2 : 1)
                art.Dot(18, h / 2, 6.5, fade(this.val ? c.accent : c.dim))
                art.Dot(18, h / 2, this.val ? 2.8 : 5, fade(this.val ? 0xFFFFFF : c.card))
                art.Write(this.label, 32, 0, w - 34, h, 13, fade(c.text), true)
            case "area":
                art.Box(0, 0, w, h, 8, fade(field), this.val ? fade(c.accent) : "", 2)
                art.Write(this.label, 0, 0, w, h, 13, fade(this.val ? c.text : c.dim), this.val, 1)
            case "check":
                color := this.Has("color") ? this.more.color : c.accent, x := 0
                if !this.Has("plain") {
                    art.Box(0, 0, w, h, 8, fade(field), this.val ? fades(color) : "", 1.3)
                    x := 9
                }
                art.Tick(x, h / 2 - 8, 16, this.val, fades(color), fade(c.dim), fade(this.Has("plain") ? c.card : field))
                art.Write(this.label, x + 22, 0, w - x - 22, h, size - 1, fade(this.val ? c.text : c.dim))
            case "list":
                art.Box(0, 0, w, h, 8, fade(field))
                art.Write(this.Text, 12, 0, w - 40, h, 13, fade(c.text))
                art.Arrow(w - 20, h / 2, fade(c.dim))
            case "switch":
                art.Write(this.label, 0, h / 2 - 20, w - 60, 21, 14, fade(c.text), true)
                art.Write(this.more.note, 0, h / 2 + 1, w - 60, 19, 12, fade(c.dim))
                art.Box(w - 44, h / 2 - 12, 44, 24, 12, this.val ? c.accent : MixColor(c.field, c.dim, this.hover ? 0.55 : 0.4))
                art.Dot(this.val ? w - 12 : w - 32, h / 2, 9, 0xFFFFFF)
            case "theme":
                art.Box(0, 0, w, h, 8, field, this.val ? c.accent : "", 2)
                art.Write(this.label, 0, 0, w, h, 13, c.text, this.val, 1)
            case "alertText":
                art.Write(this.label, 0, 0, w, h, 13, c.alertText, true, 2)
            case "alertButton":
                art.Box(0, 0, w, h, 5, this.hover and this.on ? MixColor(c.alert, c.alertLine, 0.4) : c.alert, fade(c.alertLine), 1)
                art.Write(this.label, 0, 0, w, h, 12, fade(c.alertDim), true, 1)
            case "text":
                art.Write(this.label, 0, 0, w, h, size, this.Has("dim") ? c.dim : c.text, false, 0, true)
        }
        art.Finish()
    }
}

; A picture being drawn with GDI+. Sizes are in menu units, so it is sharp at any Windows zoom
class Canvas {
    static fonts := Map()
    __New(ctrl, w, h, color) {
        static started := StartDrawing()
        this.ctrl := ctrl, this.k := k := A_ScreenDPI / 96, this.top := 0    ; top = moves everything down
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", Round(w * k), "int", Round(h * k), "int", 0, "int", 0x26200A, "ptr", 0, "ptr*", &bmp := 0)
        DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", bmp, "ptr*", &g := 0)
        this.bmp := bmp, this.g := g
        DllCall("gdiplus\GdipSetSmoothingMode", "ptr", g, "int", 4)
        DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", g, "int", 4)
        DllCall("gdiplus\GdipSetInterpolationMode", "ptr", g, "int", 7)
        DllCall("gdiplus\GdipSetTextRenderingHint", "ptr", g, "int", 5)
        DllCall("gdiplus\GdipGraphicsClear", "ptr", g, "uint", 0xFF000000 | color)
    }
    Box(x, y, w, h, r, fill, line := "", thick := 1) {
        k := this.k, edge := line = "" ? 0 : thick / 2
        x := (x + edge) * k, y := (y + this.top + edge) * k, w := (w - edge * 2) * k, h := (h - edge * 2) * k, d := Min(r * 2 * k, w, h)
        DllCall("gdiplus\GdipCreatePath", "int", 0, "ptr*", &path := 0)
        for a in [[x, y, 180], [x + w - d, y, 270], [x + w - d, y + h - d, 0], [x, y + h - d, 90]]
            DllCall("gdiplus\GdipAddPathArc", "ptr", path, "float", a[1], "float", a[2], "float", d, "float", d, "float", a[3], "float", 90)
        DllCall("gdiplus\GdipClosePathFigure", "ptr", path)
        area := [x, y, w, h]
        this.Fill(path, fill, area)
        if line != "" {
            brush := this.Brush(line, area)
            DllCall("gdiplus\GdipCreatePen2", "ptr", brush, "float", thick * k, "int", 2, "ptr*", &pen := 0)
            DllCall("gdiplus\GdipDrawPath", "ptr", this.g, "ptr", pen, "ptr", path), DllCall("gdiplus\GdipDeletePen", "ptr", pen)
            DllCall("gdiplus\GdipDeleteBrush", "ptr", brush)
        }
        DllCall("gdiplus\GdipDeletePath", "ptr", path)
    }
    ; One color, or two for a fade from the left top to the right bottom
    Brush(color, area) {
        made := 0
        if IsObject(color) {
            rect := Buffer(16)
            NumPut("float", area[1] - 1, "float", area[2] - 1, "float", area[3] + 2, "float", area[4] + 2, rect)
            DllCall("gdiplus\GdipCreateLineBrushFromRect", "ptr", rect, "uint", 0xFF000000 | color[1], "uint", 0xFF000000 | color[2], "int", 2, "int", 3, "ptr*", &made)
        } else
            DllCall("gdiplus\GdipCreateSolidFill", "uint", 0xFF000000 | color, "ptr*", &made)
        return made
    }
    Fill(path, color, area) {
        brush := this.Brush(color, area)
        DllCall("gdiplus\GdipFillPath", "ptr", this.g, "ptr", brush, "ptr", path), DllCall("gdiplus\GdipDeleteBrush", "ptr", brush)
    }
    Dot(x, y, r, color) => this.Box(x - r, y - r, r * 2, r * 2, r, color)
    Lines(color, thick, spots*) {
        k := this.k, list := Buffer(spots.Length * 8)
        for p in spots
            NumPut("float", p[1] * k, "float", (p[2] + this.top) * k, list, (A_Index - 1) * 8)
        DllCall("gdiplus\GdipCreatePen1", "uint", 0xFF000000 | color, "float", thick * k, "int", 2, "ptr*", &pen := 0)
        DllCall("gdiplus\GdipSetPenLineCap197819", "ptr", pen, "int", 2, "int", 2, "int", 0)
        DllCall("gdiplus\GdipDrawLines", "ptr", this.g, "ptr", pen, "ptr", list, "int", spots.Length), DllCall("gdiplus\GdipDeletePen", "ptr", pen)
    }
    Tick(x, y, w, ticked, color, empty, under) {
        if !ticked
            return this.Box(x, y, w, w, 4, under, empty, 1.5)
        this.Box(x, y, w, w, 4, color)
        ; black or white, whichever is easier to see on this color
        if IsObject(color)
            color := MixColor(color[1], color[2], 0.5)
        bright := ((color >> 16) & 255) * 0.3 + ((color >> 8) & 255) * 0.59 + (color & 255) * 0.11
        this.Lines(bright > 150 ? 0x15161A : 0xFFFFFF, 2, [x + 4, y + 8.3], [x + 7, y + 11.3], [x + 12, y + 5])
    }
    Arrow(x, y, color) => this.Lines(color, 1.8, [x - 5, y - 2.5], [x, y + 2.5], [x + 5, y - 2.5])
    Write(text, x, y, w, h, size, color, bold := false, align := 0, wrap := false) {
        k := this.k, key := size (bold ? "b" : "")
        if !Canvas.fonts.Has(key) {
            if DllCall("gdiplus\GdipCreateFontFamilyFromName", "wstr", bold ? "Segoe UI Semibold" : "Segoe UI", "ptr", 0, "ptr*", &family := 0)
                DllCall("gdiplus\GdipCreateFontFamilyFromName", "wstr", "Segoe UI", "ptr", 0, "ptr*", &family := 0)
            DllCall("gdiplus\GdipCreateFont", "ptr", family, "float", size * k, "int", 0, "int", 2, "ptr*", &font := 0)
            Canvas.fonts[key] := font
        }
        DllCall("gdiplus\GdipCreateStringFormat", "int", wrap ? 0 : 0x1000, "int", 0, "ptr*", &form := 0)
        DllCall("gdiplus\GdipSetStringFormatAlign", "ptr", form, "int", align)
        DllCall("gdiplus\GdipSetStringFormatLineAlign", "ptr", form, "int", wrap ? 0 : 1)
        DllCall("gdiplus\GdipSetStringFormatTrimming", "ptr", form, "int", 3)
        DllCall("gdiplus\GdipCreateSolidFill", "uint", 0xFF000000 | color, "ptr*", &brush := 0)
        area := Buffer(16), NumPut("float", x * k, "float", (y + this.top) * k, "float", w * k, "float", h * k, area)
        DllCall("gdiplus\GdipDrawString", "ptr", this.g, "wstr", text, "int", -1, "ptr", Canvas.fonts[key], "ptr", area, "ptr", form, "ptr", brush)
        DllCall("gdiplus\GdipDeleteBrush", "ptr", brush), DllCall("gdiplus\GdipDeleteStringFormat", "ptr", form)
    }
    Image(file, x, y, size) {
        k := this.k
        if DllCall("gdiplus\GdipCreateBitmapFromFile", "wstr", file, "ptr*", &pic := 0)
            return
        DllCall("gdiplus\GdipDrawImageRect", "ptr", this.g, "ptr", pic, "float", x * k, "float", (y + this.top) * k, "float", size * k, "float", size * k)
        DllCall("gdiplus\GdipDisposeImage", "ptr", pic)
    }
    ; Puts the picture in the menu and cleans up the one before it
    Finish() {
        DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "ptr", this.bmp, "ptr*", &pic := 0, "uint", 0xFF000000)
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", this.g), DllCall("gdiplus\GdipDisposeImage", "ptr", this.bmp)
        if old := SendMessage(0x172, 0, pic, this.ctrl)
            DllCall("DeleteObject", "ptr", old)
        ; Windows may keep its own copy. Then this one is not needed any more
        if SendMessage(0x173, 0, 0, this.ctrl) != pic
            DllCall("DeleteObject", "ptr", pic)
    }
}

StartDrawing() {
    DllCall("LoadLibrary", "str", "gdiplus")
    input := Buffer(24, 0), NumPut("uint", 1, input)
    DllCall("gdiplus\GdiplusStartup", "uptr*", &token := 0, "ptr", input, "ptr", 0)
    return token
}

; share = 0 gives a, share = 1 gives b
MixColor(a, b, share) {
    mixed := 0
    for shift in [16, 8, 0]
        mixed |= Round(((a >> shift) & 255) * (1 - share) + ((b >> shift) & 255) * share) << shift
    return mixed
}

; The boxes, headings and the left bar
DrawBackdrop() {
    c := skin, art := Canvas(backdrop, MenuW, MenuH + bannerTop, c.bg)
    art.top := bannerTop
    art.Box(-20, -20, 210, MenuH + 40, 0.1, c.side)
    art.Image(A_ScriptDir "\icon.png", 57, 20, 76)
    art.Write("Snipe For Animals", 0, 102, 190, 24, 16, c.text, true, 1)
    art.Write("Macro v" Version, 0, 123, 190, 20, 13, c.dim, false, 1)
    art.Write("F8 stops now or closes", 0, 438, 190, 20, 12, c.dim, false, 1)
    if page = "settings" {
        art.Box(206, 16, 558, 44, 10, c.card), art.Write("Theme", 220, 26, 150, 24, 14, c.text, true)
        art.Box(206, 68, 558, 216, 10, c.card)
    } else if page = "rare" {
        art.Box(206, 16, 558, 114, 10, c.card), art.Write("Macros that go for them", 220, 26, 500, 24, 14, c.text, true)
        art.Write("When the game announces a rare animal, they hunt it first and then go on", 220, 50, 530, 20, 12, c.dim)
        art.Box(206, 142, 558, 236, 10, c.card), art.Write("Rarities they go for", 220, 148, 180, 24, 14, c.text, true)
        art.Write("Lucky Snipe", 336, 172, 80, 18, 12, c.dim), art.Write("Own mention", 420, 172, 300, 18, 12, c.dim)
        for rank in rareRanks
            art.Box(420, 194 + (rank - 11) * 33, 160, 29, 8, c.field), art.Box(590, 194 + (rank - 11) * 33, 160, 29, 8, c.field)
    } else if page = "discord" {
        art.Box(206, 16, 558, 164, 10, c.card), art.Box(220, 110, 400, 34, 8, c.field)
        art.Box(206, 190, 558, 170, 10, c.card), art.Box(220, 242, 400, 34, 8, c.field)
        art.Write("Mention", 220, 288, 100, 34, 14, c.text, true)
        art.Box(326, 288, 206, 34, 8, c.field), art.Box(544, 288, 206, 34, 8, c.field)
    } else if page = "huss" {
        art.Box(206, 16, 558, 358, 10, c.card)
        art.Write("Merging into Huss!", 220, 26, 530, 26, 18, c.text, true)
        art.Write("Huss is a free, open source macro for this game, and I'm one of its developers.", 220, 56, 530, 20, 13, c.text, false, 0, true)
        for i, line in [["Way faster", "Its YOLO AI model finds every animal in one look. This macro searches for them by color."],
            ["More to farm", "Chest farm, Animal farm, x2 training, and mystery, rarity and index hunts."],
            ["Made for AFK", "It can rejoin every few hours before Roblox gets slow, and it updates itself."],
            ["Fits your screen", "It works with Roblox windows of nearly any size, not just 1920 x 1080."]] {
            y := 98 + (i - 1) * 56
            art.Box(220, y, 4, 38, 2, c.accent)
            art.Write(line[1], 236, y - 1, 510, 20, 14, c.text, true), art.Write(line[2], 236, y + 19, 514, 34, 12, c.dim, false, 0, true)
        }
        art.Write("This macro will no longer receive updates.", 220, 318, 530, 20, 13, c.text, true)
        art.Write("Goblin Mine, Sell all and your own Discord webhook are only in here for now.", 220, 339, 530, 20, 12, c.dim)
    } else if HuntsAnimals() {
        art.Box(206, 92, 558, 178, 10, c.card), art.Box(206, 282, 220, 92, 10, c.card)
        if pickMystery.Value {
            art.Write("Style", 220, 100, 100, 24, 14, c.text, true)
            art.Write(styleFill.val ? "Your mystery index" : "Your area", 220, 291, 200, 24, 14, c.text, true)
            if styleFill.val
                Steps(["Finds the first animal in your mystery index that you miss.", "Shoots any animal in its area, until the mystery one is caught.", "Goes on with the next one, in the order of the index."])
        } else if pickHunt.Value {
            art.Write("Rarities it may shoot", 220, 102, 300, 24, 14, c.text, true)
            art.Write("Shoot right away if it is", 220, 291, 200, 24, 14, c.text, true)
        } else if pickLeader.Value {
            art.Write("What it does", 220, 102, 300, 24, 14, c.text, true), art.Write("Before you start", 220, 291, 200, 24, 14, c.text, true)
            Steps(["Walks to the line and lets go of the keys once you are in.", "Clicks nonstop until it hits something. No zooming, no aiming.", "Skips the catch and goes again. It shoots any animal."])
            art.Write("Use the Bandit Six gun.", 220, 313, 200, 20, 12, c.text), art.Write("Be in one of the 2 middle bases.", 220, 331, 200, 20, 12, c.text), art.Write("Make room too, it catches a lot.", 220, 349, 200, 20, 12, c.dim)
        } else {
            art.Write("What it does", 220, 102, 300, 24, 14, c.text, true), art.Write("Your index", 220, 291, 200, 24, 14, c.text, true)
            Steps(["Finds the first zone in your index that is not finished.", "Zooms to that zone and only shoots what you still miss.", "Claims the reward, then goes on with the next zone."])
        }
        for x in [436, 606] {
            art.Box(x, 282, 158, 92, 10, c.card), art.Box(x + 42, 322, 40, 36, 8, c.field)
            art.Write("shots", x + 120, 322, 36, 36, 12, c.text)
        }
    } else {
        art.Box(206, 92, 558, 282, 10, c.card), top := 104
        art.Write("How to use it", 220, top, 300, 24, 14, c.text, true)
        for i, line in pickEvent.Value ? ["Shoot the rift, melt the gate and walk into the Goblin Mine.", "Stand in the mine with your flamethrower out. Press Start or F7.", "It melts gold until the tank is full and uses the press for coins.", "It goes on until the mine closes, and then it stops by itself.", "It never buys anything."] : ["Press Start or F7.", "It resets your character and walks into your shooting range.", "It clicks every purple x2 bubble. The game shoots for you."] {
            art.Dot(232, top + 50 + (i - 1) * 40, 12, c.field), art.Write(i, 220, top + 38 + (i - 1) * 40, 24, 24, 12, c.text, true, 1)
            art.Write(line, 256, top + 38 + (i - 1) * 40, 490, 24, 14, c.text)
        }
    }
    art.Box(206, 386, 558, 74, 10, c.card)
    art.top := 0, art.Box(-2, -2, MenuW + 4, bannerTop + 2, 0.1, c.alert)
    art.Finish()

    Steps(lines) {
        for i, line in lines {
            art.Dot(232, 154 + (i - 1) * 38, 12, c.field), art.Write(i, 220, 142 + (i - 1) * 38, 24, 24, 12, c.text, true, 1)
            art.Write(line, 256, 142 + (i - 1) * 38, 490, 24, 14, c.text)
        }
    }
}

UseTheme(name) {
    global skin, themeName
    themeName := name, skin := Themes[name]
    ui.BackColor := Format("{:06X}", skin.bg)
    ; title bar: dark or light, in the color of the left bar
    DllCall("dwmapi\DwmSetWindowAttribute", "ptr", ui.Hwnd, "uint", 20, "int*", skin.dark, "uint", 4)
    DllCall("dwmapi\DwmSetWindowAttribute", "ptr", ui.Hwnd, "uint", 35, "uint*", (skin.side & 255) << 16 | skin.side & 0xFF00 | skin.side >> 16, "uint", 4)
    ; dark or light pop-up lists
    try {
        ux := DllCall("GetModuleHandle", "str", "uxtheme", "ptr")
        DllCall(DllCall("GetProcAddress", "ptr", ux, "ptr", 135, "ptr"), "int", skin.dark ? 2 : 3)
        DllCall(DllCall("GetProcAddress", "ptr", ux, "ptr", 136, "ptr"))
    }
    for edit in edits
        edit.Opt("Background" Format("{:06X}", skin.field)), edit.SetFont("c" Format("{:06X}", skin.text))
    for btn in themeBtns
        btn.val := btn.label = name
    ShowPage(page)
}

ShowPage(name) {
    global page := name
    navMacro.val := name = "macro", navRare.val := name = "rare", navDiscord.val := name = "discord", navSettings.val := name = "settings"
    ShowHuntParts()
}

; Shows what belongs to this page. The hunting settings are only there when hunting is picked
ShowHuntParts() {
    hunting := page = "macro" and HuntsAnimals()
    shows(part) => part.page = "all" or part.page = "huss banner" or (part.page = "update" and bannerTop > BannerH) or part.page = page or (hunting and (part.page = "hunt" or part.page = (pickIndex.Value ? "index" : pickMystery.Value ? "mystery" : pickLeader.Value ? "leader" : "rarity") or (pickMystery.Value and part.page = (styleFill.val ? "fill" : "farm"))))
    DrawBackdrop()
    for part in parts
        if !shows(part)
            part.Visible := false
    equipEdit.Visible := sellEdit.Visible := hunting ? true : false
    for edit in [hookEdit, spawnEdit, userEdit, roleEdit]
        edit.Visible := page = "discord"
    for rank in rareRanks
        rareUsers[rank].Visible := rareRoles[rank].Visible := page = "rare" ? true : false
    for part in parts
        if shows(part) {
            if part.shown
                part.Draw()
            else
                part.Visible := true
        }
    for edit in edits
        DllCall("InvalidateRect", "ptr", edit.Hwnd, "ptr", 0, "int", 1)
}

PickMacro(choice) {
    pickRange.Value := choice = pickRange, pickHunt.Value := choice = pickHunt, pickIndex.Value := choice = pickIndex, pickMystery.Value := choice = pickMystery, pickLeader.Value := choice = pickLeader, pickEvent.Value := choice = pickEvent
    ShowHuntParts()
    SaveChoices()
}

; The name of the picked macro in the settings
HuntsAnimals() => !pickRange.Value and !pickEvent.Value
ModeName() => pickRange.Value ? "Range" : pickEvent.Value ? "Event" : pickIndex.Value ? "Index" : pickMystery.Value ? "Mystery" : pickLeader.Value ? "Leader" : "Hunt"

; Mystery hunt: farm one area, or go through the mystery index
PickStyle(part, *) {
    styleFarm.val := part = styleFarm, styleFill.val := part = styleFill
    IniWrite styleFill.val ? "index" : "farm", SettingsFile, "Mystery", "Style"
    ShowHuntParts()
}

; Is it the mystery hunt that fills the index?
FillsMystery() => pickMystery.Value and styleFill.val

PickArea(part, save := true) {
    for i, btn in areaBtns
        if btn.val := btn = part
            areaInfo.Text := Zones[i].name "`n" (Zones[i].range ? "Needs " ShortNumber(Zones[i].range) " range" : "Always open")
    if !save
        return
    for btn in areaBtns
        btn.Draw()
    IniWrite part.label, SettingsFile, "Mystery", "Area"
}

; Which area is picked in the menu
PickedArea() {
    for i, btn in areaBtns
        if btn.val
            return i
    return 1
}

ZoneNumber(name) {
    for i, z in Zones
        if z.name = name
            return i
    return 1
}

; 2500000 is 2.5M
ShortNumber(n) {
    for unit in [["T", 1e12], ["B", 1e9], ["M", 1e6], ["K", 1e3]]
        if n >= unit[2]
            return RegExReplace(Format("{:.1f}", n / unit[2]), "\.0$") unit[1]
    return n
}

PickTheme(part) {
    UseTheme(part.label)
    SaveChoices()
}

Flip(part) {
    part.Value := !part.Value
    SaveChoices()
}

StepCount(edit, step) {
    edit.Value := Max(1, Min(999, ShotCount(edit) + step))
    SaveChoices()
}

PickSight() {
    list := Menu()
    for i, name in sightNames
        list.Add(name, ChooseSight, "Radio")
    list.Check(sightList.Text)
    WinGetPos &x, &y, , &h, sightList.ctrl
    CoordMode "Menu", "Screen"
    list.Show(x, y + h + 2)
}

ChooseSight(name, place, *) {
    sightList.Value := place
    SaveChoices()
}

PartUnder(hwnd) {
    for part in parts
        if part.ctrl.Hwnd = hwnd
            return part
    return 0
}

; Lights up what the mouse is on
MenuHover(wp, lp, msg, hwnd) {
    global hovered
    part := PartUnder(hwnd)
    if part = hovered
        return
    if hovered
        hovered.hover := false, hovered.Draw()
    hovered := part
    if part and part.Has("click") {
        part.hover := true, part.Draw()
        SetTimer EndHover, 100
    }
}

EndHover() {
    global hovered
    MouseGetPos , , , &over, 2
    if hovered and over = hovered.ctrl.Hwnd
        return
    if hovered
        hovered.hover := false, hovered.Draw()
    hovered := 0
    SetTimer EndHover, 0
}

MenuCursor(wp, lp, msg, hwnd) {
    static hand := DllCall("LoadCursor", "ptr", 0, "ptr", 32649, "ptr")
    if (part := PartUnder(wp)) and part.on and part.Has("click") {
        DllCall("SetCursor", "ptr", hand)
        return true
    }
}

; ---------- UPDATES ----------
; Asks GitHub for the latest release when it starts and every hour. A newer one gets a yellow banner,
; and one click there downloads it, checks it, puts it in place and opens the macro again.
; Your settings, recordings and what it learned about animals stay.

; Never while a macro runs
CheckUpdate() {
    if state != "idle" {
        SetTimer CheckUpdate, -60000
        return
    }
    if updateWeb or updateBusy or updateReady
        return
    AskWeb(UpdateUrl, "check")
}

AskWeb(url, what) {
    global updateWeb, updateWhat := what, updateSince := A_TickCount
    try {
        web := ComObject("WinHttp.WinHttpRequest.5.1")
        web.SetTimeouts(10000, 10000, 15000, 30000)
        web.Open("GET", url, true)
        web.SetRequestHeader("User-Agent", "SnipeForAnimalsMacro")
        web.Send()
        updateWeb := web
        SetTimer WatchUpdate, 200
    } catch
        UpdateAnswer(what, 0, 0)
}

; Never waits, so the menu keeps working
WatchUpdate() {
    global updateWeb
    web := updateWeb, code := 0
    if !web
        return SetTimer(WatchUpdate, 0)
    try {
        if !web.WaitForResponse(0) {
            if A_TickCount - updateSince < (updateWhat = "check" ? 30000 : 180000)
                return
            web.Abort()
        } else
            code := web.Status
    }
    SetTimer WatchUpdate, 0
    updateWeb := 0
    UpdateAnswer(updateWhat, code, web)
}

UpdateAnswer(what, code, web) {
    global updateNew
    if what = "check" {
        ; no internet or no release is nothing to bother anyone with. It asks again later
        if code = 200 {
            try found := ReadRelease(web.ResponseText)
            catch
                found := 0
            if found and VerCompare(found.version, Version) > 0
                updateNew := found, ShowBanner()
        }
        return
    }
    if code != 200
        return UpdateFailed("Could not download it")
    InstallUpdate(web)
}

; What GitHub says about the release: version, link and SHA-256 of the zip. Or 0
ReadRelease(text) {
    if !RegExMatch(text, '"tag_name"\s*:\s*"v?(\d+(?:\.\d+){1,3})"', &tag)
        return 0
    ; only the zip of this macro, from its own page on GitHub
    if !RegExMatch(text, 's)"name"\s*:\s*"\Q' ZipName '\E".*?"digest"\s*:\s*"sha256:([0-9a-fA-F]{64})".*?"browser_download_url"\s*:\s*"([^"]+)"', &zip)
        return 0
    if SubStr(zip[2], 1, StrLen(DownloadStart)) != DownloadStart
        return 0
    return { version: tag[1], hash: zip[1], url: zip[2] }
}

; Puts the banner at the top and moves the rest of the menu down
ShowBanner() {
    global updateReady := true
    ; not while a macro runs or while the menu is minimized, as that would bring it back
    if state != "idle" or WinGetMinMax(ui) = -1 {
        SetTimer ShowBanner, -2000
        return
    }
    bannerText.label := "v" Version "  to  v" updateNew.version
    if bannerTop > BannerH
        return bannerText.Draw()
    AddBanner("huss banner", "update")
    ui.Show("NA w" MenuW " h" MenuH + bannerTop)
    ShowHuntParts()
}

; Makes room for one more banner: everything but these banners goes down
AddBanner(banners*) {
    global bannerTop += BannerH
    for part in parts {
        stays := false
        for name in banners
            stays := stays or part.page = name
        if !stays
            part.ctrl.GetPos( , &y), part.ctrl.Move( , y + BannerH)
    }
    for edit in edits
        edit.GetPos( , &y), edit.Move( , y + BannerH)
}

DownloadUpdate() {
    global updateBusy
    if updateBusy or updateWeb
        return
    if state != "idle" {
        bannerText.Text := "Stop the macro first (F7)"
        return
    }
    updateBusy := true, updateBtn.Enabled := false
    updateBtn.Text := "Installing...", bannerText.Text := "Downloading v" updateNew.version "..."
    AskWeb(updateNew.url, "download")
}

UpdateFailed(why) {
    global updateBusy := false
    bannerText.Text := why
    updateBtn.Text := "Try again", updateBtn.Enabled := true
}

InstallUpdate(web) {
    dir := A_Temp "\snipe-update-" A_Now "-" ProcessExist(), zip := dir "\update.zip", why := "Could not download it"
    try {
        DirCreate dir
        file := ComObject("ADODB.Stream")
        file.Type := 1, file.Open(), file.Write(web.ResponseBody), file.SaveToFile(zip, 2), file.Close()
        bannerText.Text := "Checking it..."
        why := "The download is damaged"
        if FileHash(zip) != updateNew.hash
            throw Error(why)
        if RunWait('"' A_WinDir '\System32\tar.exe" -xf "' zip '" -C "' dir '"', , "Hide")
            throw Error(why)
        from := dir "\" RegExReplace(ZipName, "\.zip$")
        why := "Something is wrong with this version"
        ; the wrong number in it would bring the banner back forever
        if !RegExMatch(FileRead(from "\main.ahk", "UTF-8"), 'm)^Version := "([\d.]+)"', &inside) or VerCompare(inside[1], updateNew.version)
            throw Error(why)
        if RunWait('"' A_AhkPath '" /ErrorStdOut /validate "' from '\main.ahk"', , "Hide")
            throw Error(why)
        bannerText.Text := "Installing..."
        why := "Could not replace the files"
        ReplaceFiles(from)
    } catch {
        try DirDelete dir, true
        return UpdateFailed(why)
    }
    try DirDelete dir, true
    SaveChoices()
    IniWrite updateNew.version, SettingsFile, "Update", "Installed"
    Reload
}

; The files of now go to the folder "old version" first. If anything goes wrong they are put back
ReplaceFiles(from) {
    old := A_ScriptDir "\old version", done := []
    DirCreate old
    ; main.ahk last. It may have another name here
    list := [["animals.txt", "animals.txt"], ["icon.ico", "icon.ico"], ["icon.png", "icon.png"], ["README.md", "README.md"], ["LICENSE", "LICENSE"], ["main.ahk", A_ScriptName]]
    learned := A_ScriptDir "\learned.txt", more := NewLearned(from "\learned.txt", learned)
    try {
        for f in list {
            if !FileExist(from "\" f[1])
                continue
            had := FileExist(A_ScriptDir "\" f[2]) != ""
            if had
                FileCopy A_ScriptDir "\" f[2], old "\" f[2], true
            done.Push([f[2], had])
            FileCopy from "\" f[1], A_ScriptDir "\" f[2], true
        }
        if more != ""
            FileAppend more, learned, "UTF-8-RAW"
    } catch as e {
        for f in done
            try {
                if f[2]
                    FileCopy old "\" f[1], A_ScriptDir "\" f[1], true
                else
                    FileDelete A_ScriptDir "\" f[1]
            }
        throw e
    }
}

; Lines about animals this one has not learned anything about yet. What it learned itself always stays
NewLearned(from, to) {
    known := Map(), more := "", mine := FileExist(to) ? FileRead(to, "UTF-8") : ""
    loop parse mine, "`n", "`r"
        known[RegExReplace(A_LoopField, "`t.*")] := true
    if FileExist(from)
        loop parse FileRead(from, "UTF-8"), "`n", "`r"
            if A_LoopField != "" and !known.Has(RegExReplace(A_LoopField, "`t.*"))
                more .= A_LoopField "`n"
    return more = "" ? "" : (mine = "" or SubStr(mine, -1) = "`n" ? "" : "`n") more
}

; SHA-256 of a file
FileHash(path) {
    data := FileRead(path, "RAW"), hash := Buffer(32), text := ""
    if DllCall("bcrypt\BCryptHash", "ptr", 0x41, "ptr", 0, "uint", 0, "ptr", data, "uint", data.Size, "ptr", hash, "uint", 32)
        throw Error("No SHA-256")
    loop 32
        text .= Format("{:02x}", NumGet(hash, A_Index - 1, "uchar"))
    return text
}

; ---------- DISCORD ----------

; A field of the Discord page, on the box that DrawBackdrop draws for it
HookField(x, y, w, key, hint, secret, left := 12, top := 8) {
    edit := ui.AddEdit("x" x + left " y" y + top " w" w - left * 2 " h20 -E0x200" (secret ? " Password" : ""), IniRead(SettingsFile, "Discord", key, ""))
    SendMessage 0x1501, 1, StrPtr(hint), edit    ; gray hint in the empty box
    edit.OnEvent("Change", (*) => HookChanged())
    return edit
}

HookChanged() {
    logHook.Reset(), spawnHook.Reset()
    HookHints()
    SaveChoices()
}

; What the two lines of gray text say
HookHints() {
    wrong := ""
    for rank, box in rareRanks {
        ; nothing to set for one it does not go for
        luckyRanks[rank].Enabled := rareUsers[rank].Enabled := rareRoles[rank].Enabled := box.Value ? true : false
        if box.Value and wrong = ""
            wrong := BadId(rareUsers[rank]) ? RankNames[rank] ": that is not a user ID" : BadId(rareRoles[rank]) ? RankNames[rank] ": that is not a role ID" : ""
    }
    rareInfo.Text := wrong != "" ? wrong : "Without an own mention it uses the one of the Discord page"
    hookInfo.Text := !hookBox.Value and logHook.Url() != "" ? "Off, so nothing is sent." : logHook.Hint()
    if wrong := BadId(userEdit) ? "user" : BadId(roleEdit) ? "role" : ""
        spawnInfo.Text := "That is not a " wrong " ID. It is a long number."
    else if splitBox.Value and spawnHook.Url() = ""
        spawnInfo.Text := spawnHook.typed = "" ? "Without a link they still go to the logs channel." : spawnHook.Hint()
    else
        spawnInfo.Text := "To copy an ID: turn on Developer Mode in Discord, then right-click the user or role."
}

FlipRare(part) {
    Flip(part)
    HookHints()
}

ToggleHook(part) {
    Flip(part)
    HookHints()
}

ToggleSplit(part) {
    Flip(part)
    HookHints()
}

; The number of a user or role, also from a pasted mention like <@&123>. "" when there is none
MentionId(edit) => RegExMatch(Trim(edit.Value), "^(?:<@[!&]?)?(\d{15,21})>?$", &id) ? id[1] : ""
BadId(edit) => Trim(edit.Value) != "" and MentionId(edit) = ""

; Who to mention for this rarity: its own user and role, or else the ones of the Discord page
PingFor(rank) {
    if rareUsers.Has(rank) and (MentionId(rareUsers[rank]) != "" or MentionId(rareRoles[rank]) != "")
        return { user: MentionId(rareUsers[rank]), role: MentionId(rareRoles[rank]) }
    return { user: MentionId(userEdit), role: MentionId(roleEdit) }
}

; Where messages about rare spawns go
SpawnTarget() => splitBox.Value and spawnHook.Url() != "" ? spawnHook : logHook

TestSpawn() {
    if SpawnTarget().Url() = "" {
        spawnInfo.Text := "Paste a webhook link first."
        return
    }
    SpawnTarget().Test("**Connected.** Rare spawns will show up here.", PingFor(0))
}

; Sends something about a rare spawn, with a picture if there is one. The log says the same, so there it is
; left out when both go to one channel
SendSpawn(text, ping := 0, file := "") {
    if !hookBox.Value or (to := SpawnTarget()).Url() = ""
        return
    to.Add({ text: "``" FormatTime(, "HH:mm:ss") "`` " text, ping: ping, file: file })
    if to = logHook and logLines.Length
        logLines[logLines.Length].skip := true
}

; One webhook and what still has to be sent through it
class Hook {
    __New(edit, info) {
        this.edit := edit, this.info := info, this.queue := [], this.request := 0, this.sentAt := 0, this.count := 0
        this.Reset(), this.testing := false
    }
    Reset() => (this.dead := false, this.fails := 0, this.next := 0)
    typed => Trim(this.edit.Value)

    ; Only real Discord webhook links, so nothing can go anywhere else
    Url() => RegExMatch(this.typed, "^https://(?:(?:canary|ptb)\.)?discord(?:app)?\.com/api/(?:v\d+/)?webhooks/\d+/[\w-]+$") ? this.typed : ""

    Hint() => this.typed = "" ? "In Discord: channel settings, Integrations, Webhooks, New Webhook, Copy Webhook URL."
        : this.Url() = "" ? "That is not a Discord webhook link." : "Keep this link private. Anyone who has it can post in your channel."

    Test(text := "", ping := 0) {
        this.Reset()
        if this.Url() = "" {
            this.info.Text := "Paste a Discord webhook link first."
            return
        }
        this.testing := true, this.info.Text := "Sending..."
        this.Add({ text: text = "" ? "**Connected.** Messages of " AppName " will show up here." : text, ping: ping, file: "" })
    }

    Add(message) {
        if this.dead
            return
        this.queue.Push(message)
        if this.queue.Length > 200
            this.queue.RemoveAt(this.request ? this.count + 1 : 1)
    }

    ; Runs twice a second. Never waits for Discord, so the macro is not slowed down
    Tick() {
        now := A_TickCount
        if this.request
            return this.Answer(now)
        if !this.queue.Length or this.dead or now < this.next or (url := this.Url()) = ""
            return
        ; lines of the log go together, one with a mention or a picture goes alone
        text := "", this.count := 0, first := this.queue[1], alone := first.ping or first.file != ""
        for line in this.queue {
            if this.count and (alone or line.ping or line.file != "" or StrLen(text) + StrLen(line.text) > 1800)
                break
            text .= (text = "" ? "" : "`n") SubStr(line.text, 1, 1800), this.count += 1
        }
        users := "", roles := ""
        if first.ping {
            if id := first.ping.user
                users := '"' id '"', text .= " <@" id ">"
            if id := first.ping.role
                roles := '"' id '"', text .= " <@&" id ">"
        }
        json := '{"username":"' AppName '","avatar_url":"' IconUrl '","allowed_mentions":{"parse":[],"users":[' users '],"roles":[' roles ']},"content":"' JsonText(text) '"}'
        try {
            web := ComObject("WinHttp.WinHttpRequest.5.1")
            web.Open("POST", url, true)
            if first.file != "" and FileExist(first.file) {
                edge := "----snipe" A_TickCount
                web.SetRequestHeader("Content-Type", "multipart/form-data; boundary=" edge)
                web.Send(WithPicture(json, first.file, edge))
            } else {
                web.SetRequestHeader("Content-Type", "application/json")
                web.Send(json)
            }
            this.request := web, this.sentAt := now
        } catch
            this.fails += 1, this.next := now + 10000
    }

    Answer(now) {
        code := 0, wait := 0, first := this.queue.Length ? this.queue[1] : 0
        try {
            if !this.request.WaitForResponse(0) {
                ; a picture takes longer
                if now - this.sentAt < (first and first.file != "" ? 60000 : 15000)
                    return
                this.request.Abort()
            } else {
                code := this.request.Status
                if code = 429
                    try wait := Number(this.request.GetResponseHeader("Retry-After"))
            }
        }
        this.request := 0
        if code >= 200 and code < 300 {
            this.Drop(), this.next := now + 2500
            if this.fails
                this.fails := 0, this.info.Text := "Discord works again."
            if this.testing
                this.info.Text := "It works. Look in your Discord channel.", this.testing := false
        } else if code = 429
            this.next := now + Max(2000, Min(600, wait) * 1000 + 500)
        else if code = 401 or code = 403 or code = 404 {
            this.dead := true, this.testing := false, this.queue.Length := 0
            this.info.Text := "Discord does not know this webhook any more. Paste a new link."
        } else {
            this.fails += 1, this.next := now + Min(60000, 3000 * 2 ** Min(5, this.fails))
            this.info.Text := "Could not reach Discord" (code ? " (error " code ")" : "") ". Trying again..."
            ; a picture that does not get through is left out, and a message Discord refuses would block the rest
            if first and first.file != "" and (code = 400 or code = 413 or this.fails >= 3)
                first.file := ""
            else if code = 400
                this.Drop()
        }
    }

    Drop() => this.queue.RemoveAt(1, Min(this.count, this.queue.Length))
}

; The message and a picture in one, the way Discord wants it, as an array of bytes
WithPicture(json, path, edge) {
    picture := FileRead(path, "RAW"), line := "`r`n"
    head := "--" edge line 'Content-Disposition: form-data; name="payload_json"' line "Content-Type: application/json" line line json line
        . "--" edge line 'Content-Disposition: form-data; name="files[0]"; filename="catch.jpg"' line "Content-Type: image/jpeg" line line
    tail := line "--" edge "--" line
    a := StrPut(head, "UTF-8") - 1, b := StrPut(tail, "UTF-8") - 1
    bytes := ComObjArray(0x11, a + picture.Size + b), all := Buffer(a + picture.Size + b + 1)
    StrPut(head, all, a, "UTF-8"), DllCall("RtlMoveMemory", "ptr", all.Ptr + a, "ptr", picture, "uptr", picture.Size), StrPut(tail, all.Ptr + a + picture.Size, b, "UTF-8")
    DllCall("oleaut32\SafeArrayAccessData", "ptr", ComObjValue(bytes), "ptr*", &to := 0)
    DllCall("RtlMoveMemory", "ptr", to, "ptr", all, "uptr", a + picture.Size + b)
    DllCall("oleaut32\SafeArrayUnaccessData", "ptr", ComObjValue(bytes))
    return bytes
}

DiscordTick() {
    CollectLog(A_TickCount)
    logHook.Tick(), spawnHook.Tick()
}

; Moves finished lines of the log to the queue. A line that is still changing waits a
; moment, and one that keeps changing (x2 clicked) is only sent again every 30 seconds
CollectLog(now) {
    on := hookBox.Value and !logHook.dead and logHook.Url() != ""
    for i, line in logLines {
        text := line.head (line.extra = "" ? "" : "`n-# " line.extra)
        if line.alert
            text := "**" text "**"
        if text = line.sent
            continue
        if on and !line.skip and (hookLogBox.Value or line.alert) {
            if (i = logLines.Length and now - line.changed < 2000) or (line.sent != "" and now - line.sentAt < 30000)
                continue
            logHook.Add({ text: "``" line.time "`` " text, ping: 0, file: "" })
        }
        line.sent := text, line.sentAt := now
    }
}

; Text the way JSON wants it
JsonText(text) {
    out := ""
    loop parse text {
        code := Ord(A_LoopField)
        if A_LoopField = '"' or A_LoopField = "\"
            out .= "\" A_LoopField
        else
            out .= code < 32 or code > 126 ? Format("\u{:04x}", code) : A_LoopField
    }
    return out
}

; ---------- RARE SPAWNS ----------
; Now and then the game writes at the top "An Eternal Antenna Elk is spawning in Alien Planet!", sometimes
; two of them below each other

; Looks for that about once a second, never while aiming
WatchSpawn(shot) {
    static next := 0
    now := A_TickCount
    if now < next or now - aimedAt < 1000
        return
    next := now + 1000
    ; reading the announcement is extra, so it never stops the macro
    try {
        for found in ReadSpawns(shot) {
            SpawnSeen(found)
            ; the same line stays for a few seconds
            if found.animal != ""
                next := now + 2500
        }
        ; the name could not be read, so go by what is known
        for told in spawnTold
            if !told.told and now - told.at > 3000
                TellSpawn(told)
    } catch as e
        LogRun("Could not look for a rare spawn: " e.Message)
}

; Every announcement in this picture: { rank, animal, zone }
ReadSpawns(shot) {
    ; how big the letters are goes by the height of the window
    h := shot.h, s := h / 1060, x := Max(0, shot.w // 2 - Round(h * 0.45)), w := Min(shot.w - x, Round(h * 0.9)), list := []
    ; at home the big bar of an event can be at the top, and then the announcement is under it
    for part in nowSees = "scope" ? [[0.03, 0.105, 0.8]] : [[0.03, 0.105, 0.8], [0.148, 0.092, 1.0]] {
        y := Round(h * part[1])
        for line in LongLines(LetterShapes(shot, x, y, w, Round(h * part[2]), s * part[3]), s) {
            texts := [ReadLine(line, -99, 2)]
            found := ParseSpawn(texts)
            ; blurry letters run into each other, and then the picture itself can read better
            for ink in [SpawnInk, ColorInk]
                if !found or found.animal = "" {
                    top := y + line.y0 - Round(8 * s)
                    texts.Push(ReadPixels(shot, x + Max(0, line.x0 - Round(60 * s)), top, Min(w, line.x1 - line.x0 + Round(120 * s)), line.y1 - line.y0 + Round(16 * s), h < 900 ? 2 : 1, ink))
                    found := ParseSpawn(texts)
                }
            if !found or found.animal = "" or found.rank = rankBoxes.Length
                found := GoldSpawn(shot, x + line.x0, y + line.y0, line.x1 - line.x0, line.y1 - line.y0, s, found)
            if found
                list.Push(found)
        }
        if list.Length
            break
    }
    return list
}

SpawnInk(c) => 255 - Max(0, Min(255, Round((Min((c >> 16) & 255, (c >> 8) & 255, c & 255) - 40) * 1.5)))    ; also keeps the pale colored words
ColorInk(c) => Brightest(c) >= 140 and !IsSky(c) ? 0 : 255

GoldInk(c) => IsGold(c) ? 0 : 255

; The gold of the word Infinite, also where the dark band goes through it
IsGold(c) {
    r := (c >> 16) & 255, g := (c >> 8) & 255, b := c & 255
    return r >= 60 and r > g and g > b and r - b >= r * 0.5 and g >= r * 0.5 and g <= r * 0.9
}

; An Infinite one is written in gold, and a dark band and a white shine go through its letters. That is too much for
; the other ways to read it, but nothing else that gets announced has this color
GoldSpawn(shot, x, y, w, h, s, found) {
    top := Round(y - 6 * s), high := Round(h + 12 * s), left := Max(0, Round(x - 6 * s)), wide := Round(w * 0.62)
    if top < 0 or left + wide >= shot.w or top + high >= shot.h
        return found
    ; how many columns have gold in them, over the place of the rarity and the name
    n := 0
    loop wide {
        px := left + A_Index - 1, m := 0
        loop high
            m += IsGold(Pixel(shot.bits, shot.w, shot.h, px, top + A_Index - 1))
        n += m >= 3 * s
    }
    if n < w * 0.15
        return found
    text := ReadPixels(shot, left, top, wide, high, 2, GoldInk)
    ; the color says which rarity it is, so only the name has to fit
    if (gold := ParseSpawn(["AN" RankNames[rankBoxes.Length] text "ISSPAWNING"])) and gold.animal != ""
        return gold
    ; not readable, but it is an announcement, and only an Infinite one has this much gold
    if found and found.animal = "" and !found.rank {
        gold := ParseSpawn(["AN" RankNames[rankBoxes.Length] "ISSPAWNINGIN" RegExReplace(Zones[found.zone].name, "[^A-Za-z]")])
        return gold ? gold : found
    }
    return found
}

; Letters that stand next to each other on one line, for every line long enough to be an announcement
LongLines(letters, s) {
    lines := []
    loop 3 {
        ; the height where most of them stand
        best := 0, base := 0
        for q in letters {
            n := 0
            for p in letters
                n += Abs(p.y1 - q.y1) <= 2 * s
            if n > best
                best := n, base := q.y1
        }
        if best < 9
            break
        line := 0, rest := []
        for q in letters {
            ; g and p go below the line
            if q.y1 >= base - 3 * s and q.y1 <= base + 8 * s and q.y0 < base - 6 * s and q.y0 > base - 27 * s {
                if !line
                    line := { x0: q.x0, x1: q.x1, y0: q.y0, y1: q.y1, n: 1, runs: q.runs.Clone() }
                else
                    line.x0 := Min(line.x0, q.x0), line.x1 := Max(line.x1, q.x1), line.y0 := Min(line.y0, q.y0), line.y1 := Max(line.y1, q.y1), line.n += 1, line.runs.Push(q.runs*)
            } else
                rest.Push(q)
        }
        if line and line.x1 - line.x0 > 250 * s
            lines.Push(line)
        if rest.Length = letters.Length
            break
        letters := rest
    }
    return lines
}

; The words come in with no spaces and some letters wrong, and as more than one try at the same line. The zone
; and the rarity are easy to read, and few animals are rare enough to be announced, so those mostly
; settle which one it is
ParseSpawn(texts) {
    place := 0, rank := 0, heads := [], sure := false
    for text in texts {
        text := RegExReplace(StrReplace(StrReplace(StrReplace(StrUpper(text), "0", "O"), "1", "I"), "|", "I"), "[^A-Z]")
        at := 0, off := 4
        loop StrLen(text) - 7
            if (d := WordDistance(SubStr(text, A_Index, 8), "SPAWNING")) < off
                off := d, at := A_Index
        if !at
            continue
        sure := true
        head := RegExReplace(SubStr(text, 1, at - 1), "[IL]S$")    ; "... is"
        tail := RegExReplace(SubStr(text, at + 8), "^G?[IL]N")     ; "in ..."
        heads.Push(head)
        place := place ? place : NameAt(tail, Zones)
        ; the rarity comes after "A" or "An", and the A can be lost
        if !rank {
            rank := NameAt(RegExReplace(head, "^.*?AN?(?=[A-Z]{4})"), RankNames) or NameAt(head, RankNames) or NameAt(RegExReplace(head, "^N"), RankNames)
            rank := rank > rankBoxes.Length ? 0 : rank
        }
    }
    if !sure
        return 0
    ; how well each animal that can be meant fits, 0 = letter by letter the same
    best := 0, least := 1, next := 1, only := 0, count := 0, done := Map()
    for a in Animals {
        if a.rank > rankBoxes.Length or (place and a.zone != place) or (rank ? a.rank != rank : a.rank < 11) or done.Has(a.name)
            continue
        ; the list has more than one line about some animals
        done[a.name] := true, fit := 1
        for head in heads
            fit := Min(fit, NameFit(head, a.name))
        count += 1
        if fit < least
            next := least, least := fit, best := a
        else
            next := Min(next, fit)
        only := a
    }
    if count = 1 and place and rank
        best := only
    else if !best or least > (place ? 0.6 : 0.25) or next - least < 0.15
        best := 0
    if best
        return { rank: best.rank, animal: best.name, zone: best.zone }
    return place ? { rank: rank, animal: "", zone: place } : 0
}

; The part of the name that is wrong at the place in the text where it fits best
NameFit(text, name) {
    name := RegExReplace(StrUpper(name), "[^A-Z]"), n := StrLen(name), least := n
    loop Max(1, StrLen(text) - n + 1) {
        at := A_Index
        for len in [n, n - 1]
            least := Min(least, WordDistance(SubStr(text, at, len), name))
    }
    return least / n
}

; Which of these names the text starts with, a few wrong letters counted in. 0 = none
NameAt(text, names) {
    best := 0, off := 1, size := 0
    for i, item in names {
        name := RegExReplace(StrUpper(IsObject(item) ? item.name : item), "[^A-Z]"), n := StrLen(name)
        ; a letter or two of something else can be in the way
        for skip in [0, 1, 2]
            for len in [n - 1, n, n + 1] {
                d := WordDistance(SubStr(text, 1 + skip, len), name)
                if d <= n // 4 and (d / n < off or (d / n = off and n > size))
                    off := d / n, size := n, best := i
            }
    }
    return best
}

; Remembers an announcement. A later look at the same one can fill in what was missing
SpawnSeen(found) {
    now := A_TickCount, old := 0
    while spawnTold.Length and now - spawnTold[1].at >= 180000
        spawnTold.RemoveAt(1)
    for told in spawnTold
        if now - told.at < 60000 and told.zone = found.zone and (told.rank = found.rank or !told.rank or !found.rank) and (told.animal = found.animal or told.animal = "" or found.animal = "")
            old := told
    if old {
        old.rank := old.rank ? old.rank : found.rank
        old.animal := old.animal != "" ? old.animal : found.animal
    } else
        spawnTold.Push(old := { rank: found.rank, animal: found.animal, zone: found.zone, at: now, told: false, end: 0, again: false })
    if !old.told and old.animal != ""
        TellSpawn(old)
}

; Is this rarity ticked on the Rare spawns page? One that could not be read counts too, so you do not miss it
GoesFor(rank) => !rareRanks.Has(rank) or rareRanks[rank].Value

; Says it once, and remembers it to go there if this macro may do that
TellSpawn(rare) {
    global spawn, rangeNow
    rare.told := true
    where := Zones[rare.zone].name
    Say("Rare spawn: " SpawnName(rare) " in " where)
    SendSpawn("**" SpawnName(rare) "** is spawning in **" where "**!", GoesFor(rare.rank) ? PingFor(rare.rank) : 0)
    if !rareMacros.Has(ModeName()) or !rareMacros[ModeName()].Value or !rare.rank or !GoesFor(rare.rank)
        return
    if pickRange.Value
        rangeNow := Max(0, ReadRange(lastShot))
    if rangeNow and rangeNow < Zones[rare.zone].range
        Say("The " SpawnName(rare) " is out of range: " where " needs " ShortNumber(Zones[rare.zone].range))
    else if !spawn or rare.rank >= spawn.rank
        spawn := rare
}

SpawnName(rare) => (rare.rank ? RankNames[rare.rank] : "Rare") " " (rare.animal = "" ? "animal" : rare.animal)

; Goes after an announced animal if there is one. Returns what LookAndShoot returns
TrySpawn(id) {
    global spawn, chased, chaseZone, zone, zoneFloor
    if !spawn
        return 0
    ; when the scope is closed, zooming would only walk around. The spawn is kept, so it goes for it in the next round
    if !InScope(id)
        return -1
    rare := spawn, spawn := 0, name := SpawnName(rare)
    ; the minute starts once, also when it comes back after a miss
    if rare.end ? A_TickCount >= rare.end : A_TickCount - rare.at > 90000 {
        Say("Too late for the " name)
        return 0
    }
    if !rangeNow
        FindZone(Look(id), false)
    if !rangeNow {
        Say("Not going for the " name ": could not read your range")
        return 0
    }
    if rangeNow < Zones[rare.zone].range {
        Say("The " name " is out of range: " Zones[rare.zone].name " needs " ShortNumber(Zones[rare.zone].range))
        return 0
    }
    deep := zone, floor := zoneFloor, x := viewX, y := viewY, got := 0
    rare.end := rare.end ? rare.end : A_TickCount + 60000
    try {
        ; the floor and the zoom are read looking straight ahead
        ViewTo(0, 0, id)
        if ZoomToZone(id, rare.zone) {
            ; so the words are read against the animals that live there
            zone := chaseZone := rare.zone
            got := SearchSpawn(id, rare, name)
        }
    } finally
        zone := deep, zoneFloor := floor, chaseZone := 0
    if got {
        if got > 0
            chased := rare
        return got
    }
    if !InScope(id) {
        spawn := spawn || rare
        return -1
    }
    Say("Did not find the " name ". Going on")
    if !LuckyOff(id)
        return -1
    if pickRange.Value
        return 0
    if indexZone and !pickHunt.Value {
        ViewTo(0, 0, id)
        ZoomToZone(id, indexZone)
    } else
        ZoomToMax(id)
    MoveMouseBy(x - viewX, y - viewY, id)
    return 0
}

; After a miss the announced one can still be there: once more, within the same minute
RetrySpawn() {
    global spawn, chased
    if chased and !spawn and !chased.again and A_TickCount < chased.end
        chased.again := true, spawn := chased
    chased := 0
}

; Looks at what moves and sweeps over the zone, until the time is up. Only shoots a word of this rarity
SearchSpawn(id, rare, name) {
    global phase := "Looking for the " name
    Say(phase "...")
    rows := rare.zone = 1 ? [330, 430] : SweepRows
    steps := SweepWidth * 2 // SweepStep
    loop {
        for py in rows {
            ViewTo(0, py, id)
            Pause2(SettleTime + 30, id)
            shot := Look(id)
            if ScreenKind(shot) = "scope" and list := MovingThings(id, &shot) {
                fx := viewX * pxPerCount - 1280, fy := viewY * pxPerCount - 684
                for q in list {
                    if A_Index > 12
                        break
                    ViewTo(q.x + fx, q.y + fy, id)
                    if got := LookForSpawn(id, rare)
                        return got
                }
            }
            side := viewX > 0 ? -1 : 1
            loop steps + 1 {
                if A_TickCount >= rare.end
                    return 0
                ViewTo(side * (-SweepWidth + (A_Index - 1) * SweepStep), py, id)
                if got := LookForSpawn(id, rare)
                    return got
            }
        }
    }
}

LookForSpawn(id, rare) {
    Pause2(SettleTime, id)
    seenAt := A_TickCount, shot := Look(id)
    if ScreenKind(shot) != "scope"
        return InScope(id) ? 0 : -1
    label := FindLabel(shot)
    if !label or label.rank != rare.rank or OtherSpecies(shot, label, rare.animal, rare.end - A_TickCount > 25000)
        return 0
    s := shot.w / 2560, x := viewX * pxPerCount + label.x / s - 1280, y := viewY * pxPerCount + label.y * 1369 / shot.h - 684 + 50
    if luckyRanks.Has(rare.rank) and luckyRanks[rare.rank].Value {
        LuckyOn(id)
        ; it walked on in the meantime
        seen1 := A_TickCount, shot := Look(id), now := FindLabel(shot)
        if now and now.rank = rare.rank
            label := now, seenAt := seen1, x := viewX * pxPerCount + label.x / s - 1280, y := viewY * pxPerCount + label.y * 1369 / shot.h - 684 + 50
    }
    ; the careful way of aiming, as there is only one of it
    return AimThing(id, rare.rank, label, seenAt, x, y) ? rare.rank : 0
}

; Does the animal under this word stand on the floor of the zone it zoomed to? 1 = yes, -1 = no, it is in the
; zone behind it, 0 = cannot tell. Behind it there is a strip of the other floor between its feet and the
; edge of this zone. An animal on this floor covers that edge
OnThisFloor(shot, label) {
    if !zoneFloor or !(end := FloorEnd(shot))
        return 0
    IsFloor(x, y) => (h := HueOf(At(shot, x, y), 0.3)) and HueGap(h, zoneFloor) <= 2
    ; the exact edge
    loop 25 {
        n := 0
        loop 56
            n += IsFloor(1000 + A_Index * 10, end)
        if n >= 17
            break
        end += 3
    }
    ; the crosshair is on the animal and below the edge, so it is not behind it
    if end < 690
        return 1
    ; the two shades that most of the floor behind the edge has
    mid := label.x * 2560 / shot.w, colors := [], shades := []
    for side in [-1, 1]
        loop 12
            for up in [12, 20, 28]
                colors.Push(At(shot, mid + side * (60 + A_Index * 15), end - up))
    Alike(a, b) => Abs(((a >> 16) & 255) - ((b >> 16) & 255)) < 22 and Abs(((a >> 8) & 255) - ((b >> 8) & 255)) < 22 and Abs((a & 255) - (b & 255)) < 22
    loop 2 {
        best := 0, most := 0
        for c in colors {
            n := 0
            for d in colors
                n += Alike(c, d)
            if n > most and !(shades.Length and Alike(c, shades[1]))
                most := n, best := c
        }
        if most >= colors.Length * 0.15 and HueGap(HueOf(best, 0.3), zoneFloor) > 2
            shades.Push(best)
    }
    if !shades.Length
        return 0
    ; rows with nearly nothing but the floor behind it, right under the animal
    run := 0, y := Max(692, label.y * 1369 / shot.h + 40)
    while y < end - 3 {
        n := 0, all := 0, dx := -30
        while dx <= 30 {
            if Abs(mid + dx - 1280) > 6 {
                c := At(shot, mid + dx, y), all += 1
                for q in shades
                    if Alike(c, q) {
                        n += 1
                        break
                    }
            }
            dx += 4
        }
        run := n >= all * 0.75 ? run + 1 : 0
        if run >= 4
            return -1
        y += 3
    }
    ; something else can be in front of the edge there, so then its colors have to tell
    return 0
}

; true when the animal under this word is not the announced one. The zones before and behind it are in view
; too, with animals of the same rarity. early = there is still time, so an animal on another floor is left alone
OtherSpecies(shot, label, wanted, early := false) {
    floor := OnThisFloor(shot, label), here := Map(), around := Map()
    ; the floor of the zone in front can be in view too
    if early and (floor = -1 or FloorUnder(shot, label) = -1)
        return true
    for a in Animals
        if a.rank = label.rank and Abs(a.zone - zone) <= 1 {
            around[a.name] := true
            if a.zone = zone
                here[a.name] := true
        }
    ; the only one of its rarity on this floor
    if floor = 1 and here.Count < 2
        return false
    if wanted = "" or NoLooks.Has(wanted) or around.Count < 2
        return false
    animal := { rank: label.rank, looks: 0, votes: Map() }
    Recognize(shot, label, animal)
    if floor = 1
        for name in around
            if !here.Has(name) and animal.votes.Has(name)
                animal.votes.Delete(name)
    ; which of the others it is does not matter, so two that are close to each other are no doubt
    best := 0
    for name, p in animal.votes
        if name != wanted
            best := Max(best, p)
    ; colors from a menu picture say less
    return best >= 0.4 and best - animal.votes.Get(wanted, 0) >= (RealLooks.Has(wanted) ? 0.1 : 0.2)
}

; ---------- LUCKY SNIPE ----------
; The card with the clover at the right of the scope. It is purple when on and gray when off. Q turns it on
; and off. With none left the game could offer to buy one, so it only turns it on when it can read that
; some are ready

; 1 = on, -1 = off, 0 = not to be seen
LuckyState(shot) {
    static spots := [[260, -34], [100, -34], [258, 35], [102, 35], [252, -105], [108, -105]]
    on := 0, off := 0
    for p in spots {
        c := Pixel(shot.bits, shot.w, shot.h, shot.w - p[1], shot.h // 2 + p[2]), red := (c >> 16) & 255, green := (c >> 8) & 255, blue := c & 255
        if blue > 190 and blue - green > 100 and blue - red > 40
            on += 1
        else if Max(red, green, blue) - Min(red, green, blue) < 45 and Max(red, green, blue) > 65 and Max(red, green, blue) < 170
            off += 1
    }
    return on >= 5 ? 1 : off >= 5 ? -1 : 0
}

; Is at least one ready? The green text on the card, like "4 READY". The number itself is often misread, so
; it goes by its shape: something in front of READY that is not a 0
LuckyReady(shot) {
    static w := 200, h := 52
    Green(c) => ((c >> 8) & 255) > 150 and ((c >> 8) & 255) - (c & 255) > 60 and ((c >> 8) & 255) - ((c >> 16) & 255) > 50
    x0 := shot.w - 285, y0 := shot.h // 2 - 174, word := false
    for size in [2, 1, 3] {
        ; other words in front of it, like NOT READY, do not count
        if RegExMatch(StrUpper(ReadPixels(shot, x0, y0, w, h, size, (c) => Green(c) ? 0 : 255)), "^(.*)REA[DO0]Y", &text) and !(text[1] ~= "[A-Z]{2}") {
            word := true
            break
        }
    }
    if !word
        return false
    ; the number is what comes before the first wide gap
    first := -1, last := -1, top := h, low := -1
    loop w {
        x := A_Index - 1, any := false
        loop h
            if Green(Pixel(shot.bits, shot.w, shot.h, x0 + x, y0 + A_Index - 1)) {
                any := true
                if first < 0 or x - last < 6
                    top := Min(top, A_Index - 1), low := Max(low, A_Index - 1)
            }
        if any {
            if first >= 0 and x - last >= 6
                break
            first := first < 0 ? x : first, last := x
        }
    }
    wide := last - first + 1, tall := low - top + 1
    ; without a number this is the whole word
    if first < 0 or last > 110 or tall < 14 or wide > tall * 3.2
        return false
    if wide > tall * 1.1
        return true
    ; a 0 is a ring: empty from almost the top to almost the bottom, with something all around. A 6, 8 or 9
    ; has a bar, so its holes are smaller or not in the middle
    empty := 0, most := 0, mid := 0, middle := x0 + (first + last) // 2
    loop tall {
        y := y0 + top + A_Index - 1, left := false, right := false
        if Green(Pixel(shot.bits, shot.w, shot.h, middle, y)) {
            empty := 0
            continue
        }
        loop wide
            if Green(Pixel(shot.bits, shot.w, shot.h, x0 + first + A_Index - 1, y))
                left := left or x0 + first + A_Index - 1 < middle, right := right or x0 + first + A_Index - 1 > middle
        empty := left and right ? empty + 1 : 0
        if empty > most
            most := empty, mid := top + A_Index - empty / 2
    }
    over := Green(Pixel(shot.bits, shot.w, shot.h, middle, y0 + top + 1)) and Green(Pixel(shot.bits, shot.w, shot.h, middle, y0 + low - 1))
    return !(over and most >= tall * 0.45 and Abs(mid - (top + low + 1) / 2) <= tall * 0.09)
}

; Remembered in the settings too, so it is also turned off after a stop or a restart
SetLucky(on) {
    global luckyUsed := on
    IniWrite on ? 1 : 0, SettingsFile, "LuckySnipe", "LeftOn"
}

PressLucky() {
    Send "{q down}"
    Sleep 60
    Send "{q up}"
}

; Turns it on for a rare animal. When that does not work the animal is shot without it
LuckyOn(id) {
    loop 2 {
        shot := Look(id)
        if LuckyState(shot) = 1 {
            ; also when you had it on yourself: it goes off after the shot
            if !luckyUsed
                SetLucky(true)
            return true
        }
        if LuckyState(shot) != -1 or ScreenKind(shot) != "scope"
            return false
        if !LuckyReady(shot) {
            Say("No Lucky Snipe ready, so it goes without")
            return false
        }
        Check(id)
        SetLucky(true)
        PressLucky()
        start := A_TickCount
        while A_TickCount - start < 900 {
            Pause2(40, id)
            if LuckyState(Look(id)) = 1 {
                Say("Lucky Snipe on")
                return true
            }
        }
    }
    return false
}

; Turns it off again, and only goes on when it has seen that it is off. Returns false when the scope closed
LuckyOff(id) {
    if !luckyUsed
        return true
    start := A_TickCount, pressed := -9999, seen := 0
    while A_TickCount - start < 9000 {
        shot := Look(id)
        if ScreenKind(shot) != "scope" {
            if !InScope(id)
                return false
            continue
        }
        now := LuckyState(shot), seen := now = -1 ? seen + 1 : 0
        ; right after the key the game can still show the old state
        if seen >= 3 and A_TickCount - pressed > 500 {
            SetLucky(false)
            Say("Lucky Snipe off")
            return true
        }
        if now = 1 and A_TickCount - pressed > 1300 {
            Check(id)
            PressLucky()
            pressed := A_TickCount
        }
        Pause2(80, id)
    }
    throw HuntStop("Could not see Lucky Snipe go off")
}

; Goes back into the scope if needed to turn it off. Until that is done nothing else is shot
LuckyBack(id, landed := false) {
    global viewX, viewY
    while luckyUsed {
        if !InScope(id) {
            if ScreenKind(Look(id)) = "movie"
                FinishCatch(id)
            Say("Going back in to turn Lucky Snipe off")
            LeaveRange(id)
            CloseAnimals(id)
            ReachLine(id, landed)
            landed := false
            WaitForScope(id)
            viewX := 0, viewY := 0
        }
        LuckyOff(id)
    }
}

; When the macro stops: one quick try, without going anywhere. true when it is off
LuckyStop() {
    try {
        loop 2 {
            if !(hwnd := WinActive(Roblox)) or !(shot := Capture(hwnd)) or ScreenKind(shot) != "scope"
                return false
            if LuckyState(shot) = -1 {
                SetLucky(false)
                return true
            }
            if A_Index = 2 or LuckyState(shot) != 1
                return false
            PressLucky()
            Sleep 400
        }
    }
    return false
}

; Which announced animal this shot can have hit, or 0. Also one it came across without going after it
AnnouncedShot(rank) {
    global chased
    rare := chased, chased := 0
    if rare
        return { rank: rare.rank, animal: rare.animal, wanted: true, picture: "", sure: false }
    for told in spawnTold
        if told.rank = rank and told.animal != "" and A_TickCount - told.at < 180000
            return { rank: told.rank, animal: told.animal, wanted: false, picture: "", sure: false }
    return 0
}

; Keeps the last 20 pictures of these catches
CatchPicture(shot) {
    static n := 0
    if !photoBox.Value or rareShot.sure
        return
    if rareShot.picture = "" {
        n := Mod(n, 20) + 1
        DirCreate A_ScriptDir "\shots"
        rareShot.picture := A_ScriptDir "\shots\rare" Format("{:02}", n) ".jpg"
    }
    if !SaveJpeg(shot, rareShot.picture)
        rareShot.picture := ""
}

; Tells which announced animal it caught, with the picture
TellCatch() {
    global rareShot
    rare := rareShot, rareShot := 0
    if !rare or (!rare.wanted and caught != rare.animal)
        return
    name := rare.animal = "" or caught = "" or caught = rare.animal ? SpawnName({ rank: rare.rank, animal: caught != "" ? caught : rare.animal }) : caught
    Say("Caught the " name)
    SendSpawn("Caught the **" name "**!", 0, rare.picture)
}

; In the shooting range: leaves it, goes to the line and hunts the announced animal. After that RangeRounds
; walks back in
SpawnFromRange(id) {
    global viewX, viewY, hunts, caught, rareShot
    Say("Leaving the range for the " SpawnName(spawn))
    LeaveRange(id)
    CloseAnimals(id)
    ReachLine(id)
    WaitForScope(id)
    viewX := 0, viewY := 0
    ReadyScope(id)
    while spawn {
        rank := TrySpawn(id)
        if rank < 1
            break
        if ShotHit(id) {
            hunts += 1, caught := "", rareShot := AnnouncedShot(rank)
            Say("Shot the " RankNames[rank])
            FinishCatch(id)
            RoundDone()
            TellCatch()
            break
        }
        Say("Missed. Trying again...")
        RetrySpawn()
    }
}

; ---------- SHOOTING RANGE ----------
; Clicks every purple x2 bubble, and walks into your shooting range whenever you are not in it
RangeRounds(id) {
    global clicks, rangeSeen
    ; at the start it goes after half a second, so one bad look is not enough
    outSince := A_TickCount - 2500
    inSince := 0, before := 0, short := 0    ; when it got in, the clicks then, and short stays in a row
    loop {
        if spawn or luckyUsed {
            if spawn
                SpawnFromRange(id)
            if luckyUsed
                LuckyBack(id)
            inSince := 0, outSince := A_TickCount
            continue
        }
        shot := Look(id)
        if !AtRange(shot) {
            outSince := outSince ? outSince : A_TickCount
            if A_TickCount - outSince > 3000 {
                if inSince {
                    ; falling out right after getting in, again and again: resetting more will not help
                    short := outSince - inSince < 15000 and clicks = before ? short + 1 : 0
                    if short >= 3
                        throw HuntStop("The shooting range closed right after going in, 3 times in a row")
                }
                GoToRange(id)
                outSince := 0, inSince := A_TickCount, before := clicks
            } else
                Pause2(100, id)
            continue
        }
        outSince := 0, rangeSeen := A_TickCount
        if !inSince
            inSince := A_TickCount, before := clicks
        bubble := FindBubble(shot.bits, shot.w, shot.h, shot.w / 2560)
        if bubble
            Esp("bubble", 700, [["ring", bubble.x * 2560 / shot.w, bubble.y * 1369 / shot.h, 70, 0, "x2", 0xC04DFF]])
        if !bubble or InNoClickZone(bubble.x / shot.w, bubble.y / shot.h) {
            Pause2(ScanEvery, id)
            continue
        }
        Check(id)

        DllCall("SetCursorPos", "int", shot.x + bubble.x, "int", shot.y + bubble.y)
        EspClick(bubble.x * 2560 / shot.w, bubble.y * 1369 / shot.h)
        ; Roblox can miss an instant move, so nudge the mouse by one pixel
        DllCall("mouse_event", "uint", 1, "int", 1, "int", 0, "uint", 0, "uptr", 0)
        DllCall("mouse_event", "uint", 1, "int", -1, "int", 0, "uint", 0, "uptr", 0)
        Sleep 20
        Check(id)
        Click "Down"
        Sleep ClickHold
        Click "Up"
        clicks += 1
        ; not over the message of a stop that came during the click
        if state = "running"
            Say("x2 clicked: " clicks)
        Pause2(AfterClick, id)
    }
}

; Walks from your plot onto the dashed circle. It resets first, so it knows where it stands
GoToRange(id) {
    ; where to look when stepping on the circle did nothing, in cells next to it. Also steps out and in again
    static around := [[0, 0], [2, 0], [-2, 0], [0, -2], [0, 2], [0, -6], [0, 0], [4, -1], [-4, -1], [0, 4]]
    Say("Going to the shooting range...")
    start := A_TickCount, pressed := 0
    while (kind := ScreenKind(shot := Look(id))) != "home" {
        ; a catch can take 20 seconds
        if A_TickCount - start > 30000
            throw HuntStop("Cannot go to the shooting range (I see: " kind ")")
        ; a catch is still going, and it ends with a click
        if kind = "movie" {
            Say("Waiting for the catch...")
            FinishCatch(id)
            start := A_TickCount
            continue
        }
        ; E leaves the scope. Only when it is really open, as the key does other things at home
        if kind = "scope" and A_TickCount - pressed > 3000 and ZoomBar(shot) and InScope(id) {
            Say("Leaving the scope...")
            Send "{e down}"
            Sleep 60
            Send "{e up}"
            pressed := A_TickCount
        }
        Pause2(200, id)
    }
    if AtRange(shot)
        return
    CloseAnimals(id)
    CloseIndex(id)
    if !ResetCharacter(id)
        throw HuntStop("Could not reset your character")
    mark := {}
    if !WalkToSpot(id, RangeSpot.Bind(mark), around, AtRange, (ms) => WaitForRange(id, ms))
        throw HuntStop("Could not get into the shooting range")
}

WaitForRange(id, ms) {
    start := A_TickCount
    while !AtRange(Look(id)) {
        if A_TickCount - start >= ms
            return false
        Pause2(80, id)
    }
    return true
}

; The dashed circle of your shooting range, in cells. It works out where the
; circle is as part of the line, and keeps that: then it stays put while you walk. It is only kept when two
; looks in a row agree. Returns 0 until then. If it does not see the circle, it zooms out a few times, and at
; last it guesses from where you appeared after the reset
RangeSpot(mark, shot, line, &length) {
    fixed := mark.HasOwnProp("along")
    if !fixed
        length := 0    ; each look on its own until then
    f := LineSides(shot, line, &length)
    if fixed
        along := mark.along, aside := mark.aside
    else {
        now := A_TickCount
        if !mark.HasOwnProp("start")
            mark.start := now, mark.wheel := now, mark.guess := false
        if ring := FindCircle(shot, f, length)
            mark.guess := false, dx := ring.x - f.near.x, dy := ring.y - f.near.y, moveX := 0, moveY := 0
        else if now - mark.start < 3500 {
            if now - mark.wheel > 800 {
                mark.wheel := now
                loop 4 {
                    Click "WheelDown"
                    Sleep 30
                }
            }
            return 0
        } else {
            if !mark.guess
                mark.guess := true, LogRun("Cannot see the circle of the shooting range, so guessing where it is")
            dx := 64 - f.near.x, dy := 33.5 - f.near.y, moveX := RangeAlong, moveY := RangeAside
        }
        along := (dx * f.sx + dy * f.sy) / length - moveX
        aside := (dx * f.nx + dy * f.ny) / length - moveY
    }
    x := f.near.x + (f.sx * along + f.nx * aside) * length
    y := f.near.y + (f.sy * along + f.ny * aside) * length
    if !fixed {
        if !mark.HasOwnProp("since")
            mark.since := A_TickCount
        agrees := mark.HasOwnProp("x") and Sqrt((x - mark.x) ** 2 + (y - mark.y) ** 2) < 1
        mark.x := x, mark.y := y
        if !agrees and A_TickCount - mark.since < 2000
            return 0
        mark.along := along, mark.aside := aside, mark.size := RangeCircle * length, mark.looked := 0
    }
    ; part of the line leaves the picture on the way to a plot at the side, and then this is a bit off. So it
    ; keeps looking for the circle around there and goes by that
    if A_TickCount - mark.looked > 250 {
        mark.looked := A_TickCount
        ; the line looks shorter then, so the circle can be bigger than it says
        for part in mark.HasOwnProp("sure") ? [1] : [1.1, 1, 1.2]
            if ring := FindCircle(shot, f, length, { x: x, y: y, size: mark.size * part })
                break
        if ring {
            mark.size := ring.size, mark.sure := true
            x := ring.x, y := ring.y, dx := x - f.near.x, dy := y - f.near.y
            mark.along := (dx * f.sx + dy * f.sy) / length, mark.aside := (dx * f.nx + dy * f.ny) / length
        }
    }
    Esp("goal", 500, [["ring", x * 20, y * 20, 40, 0, "Shooting range", 0x47E557]])
    return { x: x, y: y }
}

; Looks for that circle of white dashes from above, on your side of the line (f = LineSides). Its size goes
; with the length of the line. Every white pixel votes for the places that could be the middle of its
; circle, and the best ones are checked for dashes all around. around = only look near this place, for a
; circle of this size. Returns x, y and size in cells, or 0
FindCircle(shot, f, length, around := 0) {
    static angles := []
    if !angles.Length
        loop 36
            angles.Push([Cos(A_Index * 0.17453293), Sin(A_Index * 0.17453293)])
    cell := shot.w / 128, size := (around ? around.size : RangeCircle * length) * cell
    if size < 8
        return 0
    White(c) => ((c >> 16) & 255) > 185 and ((c >> 8) & 255) > 225 and (c & 255) > 180
    ; the corners of the part of the field where a circle can be
    x0 := 1e9, x1 := -1e9, y0 := 1e9, y1 := -1e9
    for along in [-2, 1]
        for aside in [0.36, 0.68] {
            x := (f.near.x + (f.sx * along + f.nx * aside) * length) * cell, y := (f.near.y + (f.sy * along + f.ny * aside) * length) * cell
            x0 := Min(x0, x), x1 := Max(x1, x), y0 := Min(y0, y), y1 := Max(y1, y)
        }
    if around
        x0 := (around.x - 7) * cell, x1 := (around.x + 7) * cell, y0 := (around.y - 7) * cell, y1 := (around.y + 7) * cell
    x0 := Max(Ceil(size), Floor(x0)), x1 := Min(shot.w - Ceil(size), Ceil(x1)), y0 := Max(0, Floor(y0)), y1 := Min(shot.h - 1, Ceil(y1))
    step := Max(1, Floor(size / 18)), bin := size / 5, votes := Map(), y := y0, thin := Max(3, Round(size * 0.25)) * 4
    while y <= y1 {
        p := shot.bits + y * shot.w * 4, x := x0
        while x <= x1 {
            ; a dash is thin, at least one way. That leaves out most of what is white
            if White(NumGet(p + x * 4, "uint")) and !(White(NumGet(p + x * 4 - thin, "uint")) and White(NumGet(p + x * 4 + thin, "uint")))
                for a in angles {
                    key := Round((y - a[2] * size) / bin) * 10000 + Round((x - a[1] * size) / bin)
                    votes[key] := votes.Get(key, 0) + 1
                }
            x += step
        }
        y += step
    }
    order := "", least := 10
    for key, n in votes
        if n >= least
            order .= n "|" key "`n"
    ; the best place of every circle there is
    rings := []
    loop parse Sort(RTrim(order, "`n"), "N R"), "`n" {
        if A_Index > 60 or A_LoopField = ""
            break
        key := Integer(StrSplit(A_LoopField, "|")[2]), cy := Round(key / 10000), cx := key - cy * 10000
        most := 0
        for part in [0.9, 1, 1.1]
            most := Max(most, Dashes(cx * bin, cy * bin, size * part))
        if most < 7
            continue
        known := 0
        for q in rings
            if Abs(q.x - cx * bin) < size and Abs(q.y - cy * bin) < size
                known := q
        if !known
            rings.Push({ x: cx * bin, y: cy * bin, most: most, size: size })
        else if most > known.most
            known.x := cx * bin, known.y := cy * bin, known.most := most
    }
    best := 0
    for q in rings {
        if A_Index > 6
            break
        ; the vote is only good to a few pixels, so try around it
        cx := q.x, cy := q.y
        for dy in [-0.8, -0.4, 0, 0.4, 0.8]
            for dx in [-0.8, -0.4, 0, 0.4, 0.8]
                for part in [0.9, 1, 1.1]
                    if (n := Dashes(cx + dx * bin, cy + dy * bin, size * part)) > q.most
                        q.most := n, q.x := cx + dx * bin, q.y := cy + dy * bin, q.size := size * part
        ; the target in the middle hides a part of it
        if q.most < 15
            continue
        q.dark := Outline(q.x, q.y)
        if !best or q.dark > best.dark
            best := q
    }
    ; the circle of someone else shows too while they shoot there, but only your own target has a black outline
    return best and best.dark >= 0.024 ? { x: best.x / cell, y: best.y / cell, size: best.size / cell } : 0

    ; which part of the circle is black
    Outline(cx, cy) {
        n := 0, all := 0, d := Max(1, size / 25), y := -1.05 * size
        while y <= 1.05 * size {
            x := -0.95 * size
            while x <= 0.95 * size {
                c := Pixel(shot.bits, shot.w, shot.h, cx + x, cy + y), all += 1, x += d
                if ((c >> 16) & 255) < 40 and ((c >> 8) & 255) < 60 and (c & 255) < 40
                    n += 1
            }
            y += d
        }
        return n / all
    }

    ; in how many of the 36 directions there is a white dash with something else inside and outside of it
    Dashes(cx, cy, r) {
        n := 0
        for a in angles {
            hit := false
            for off in [0, -0.05, 0.05]
                if White(Pixel(shot.bits, shot.w, shot.h, cx + a[1] * r * (1 + off), cy + a[2] * r * (1 + off))) {
                    hit := true
                    break
                }
            if hit and !White(Pixel(shot.bits, shot.w, shot.h, cx + a[1] * r * 0.78, cy + a[2] * r * 0.78)) and !White(Pixel(shot.bits, shot.w, shot.h, cx + a[1] * r * 1.24, cy + a[2] * r * 1.24))
                n += 1
        }
        return n
    }
}

; ---------- HUNTING ----------
; Walk back to the line, zoom to max range, sweep the scope around, shoot the
; best labelled animal, click through the catch, repeat.
class HuntStop extends Error {
}
; Stops for good, also when it should keep going by itself
class HuntEnd extends HuntStop {
}
; Roblox is gone. why = "focus", "closed", "left" or "disconnected"
class HuntLost extends HuntStop {
    __New(message, why, code := 0) {
        super.__New(message)
        this.why := why, this.code := code
    }
}

Hunt() {
    id := runId, message := "", again := { fails: 0, rejoins: 0, kicks: 0 }, before := hunts + clicks + pressed
    loop {
        problem := 0
        try {
            if openFirst and !LoadGame(id)
                throw HuntStop("Could not get in the game")
            if pickRange.Value
                RangeRounds(id)
            else if pickEvent.Value
                MineRounds(id)
            else
                HuntRounds(id)
        } catch HuntStop as e
            problem := e
        catch as e {
            if !recoverBox.Value {
                ReleaseKeys()
                StopAll("Something went wrong: " e.Message)
                throw e
            }
            problem := HuntStop("Something went wrong: " e.Message)
            LogRun("Error in line " e.Line ": " e.Message " " e.Extra)
        } finally
            ReleaseKeys()
        message := problem.Message
        if problem is HuntEnd or !recoverBox.Value or state != "running" or runId != id
            break
        ; every shot or click shows that it works again
        if hunts + clicks + pressed > before
            before := hunts + clicks + pressed, again.fails := 0, again.rejoins := 0
        try
            Recover(id, problem, again)
        catch HuntStop as e {
            message := e.Message
            break
        } catch as e {
            LogRun("Error in line " e.Line ": " e.Message " " e.Extra)
            message := "Something went wrong: " e.Message
            break
        }
    }
    if state = "running" and runId = id {
        StopAll(message)
        ; not when you stopped it yourself or the time was up
        if recoverBox.Value and message != "" and !(message ~= "^(Stopped: Roblox was not|Stopped: you closed|Time limit)")
            MarkAlert()
    }
}

HuntRounds(id) {
    global hunts, viewX, viewY, rareShot, respawned, sinceEquip, equipFails, sinceSell, sellFails, indexCheck, indexShots, caught
    landed := false    ; straight from a catch, so it is known which way the line is
    atHome := false    ; and it was home when it last looked
    inside := false    ; the leaderboard is in again already
    respawned := false
    loop {
        ; before anything else is shot or done
        if luckyUsed
            LuckyBack(id, landed), landed := false, atHome := false
        if atHome or !inside and !InScope(id) {
            if !atHome and ScreenKind(Look(id)) = "movie" {
                ; a catch is still going
                caught := ""
                FinishCatch(id)
                if pickIndex.Value and indexZone
                    IndexCaught()
                else if FillsMystery()
                    indexCheck := true
            }
            atHome := false, sellNow := sellBox.Value and sinceSell >= ShotCount(sellEdit)
            equipped := false
            ; nothing else to do first: start walking right away, and look around on the way
            if sellNow or (equipBox.Value and sinceEquip >= ShotCount(equipEdit)) or (pickIndex.Value and (indexCheck or !indexNeed.Length)) or (FillsMystery() and indexCheck)
                Pause2(!landed ? 0 : sellNow or (equipBox.Value and sinceEquip >= ShotCount(equipEdit)) ? AfterCatch : 150, id)
            else if landed and !needReset
                Send "{" WalkKey " down}"
            if !respawned {
                LeaveRange(id)
                CloseAnimals(id)
            }
            if sellNow or (equipBox.Value and sinceEquip >= ShotCount(equipEdit)) {
                ; if it fails, try again after the next shot, but not forever
                landed := false
                equipped := EquipBest(id, sellNow)
                if equipped or (equipFails += 1) >= 3
                    sinceEquip := 0, equipFails := 0
            }
            if sellNow {
                ; never sell unless the best animals were equipped just now
                if !equipped
                    Say("Not selling, because equip best did not work")
                if (equipped and SellAnimals(id)) or (sellFails += 1) >= 3
                    sinceSell := 0, sellFails := 0
            }
            if pickIndex.Value and (indexCheck or !indexNeed.Length)
                ReadIndex(id)
            else if FillsMystery() and indexCheck
                ReadMystery(id)
            if !respawned
                CloseAnimals(id)
            Say("Walking to the line...")
            if !respawned or !StraightToLine(id)
                ReachLine(id, landed and !respawned)
            respawned := false
            ; in the scope this key zooms out
            if landed
                Send "{" WalkKey " up}"
            landed := false
            if !pickLeader.Value
                WaitForScope(id, true)
            viewX := 0, viewY := 0
        }
        if pickLeader.Value {
            inside := false
            if !(hit := SpamShoot(id)) {
                respawned := false
                continue
            }
            hunts += 1, caught := "", rareShot := 0, sinceEquip += 1, sinceSell += 1, respawned := false
            if hit = "home"
                atHome := true
            ; the long scene with the luck bonus can not be skipped, only a reset ends it
            else if respawned := RespawnNow(id)
                Send "{" WalkKey " down}"
            Say("Hit. Total shots: " hunts)
            if hit != "home" {
                if respawned {
                    ; it comes back right at the line, so with the key down it can be in again before home was seen
                    inside := BackFromReset(id, &respawned)
                    atHome := !inside
                    if inside
                        Send "{" WalkKey " up}"
                } else
                    atHome := FinishCatch(id)
            }
            RoundDone()
            landed := true
            continue
        }
        respawned := false
        ; if you start it inside the scope the index is not known yet, so the first shot is a normal one
        indexing := pickMystery.Value or (pickIndex.Value and indexZone and indexNeed.Length)
        if indexing and GoToIndexZone(id)
            rank := FindForIndex(id)
        else {
            ReadyScope(id)
            if indexing {
                CheckIndexRange()
                ZoomToZone(id, indexZone)
                rank := FindForIndex(id)
            } else
                rank := FindAndShoot(id)
        }
        if rank and !ShotHit(id) {
            Say("Missed. Trying again...")
            RetrySpawn()
            continue
        }
        if rank {
            hunts += 1, caught := "", rareShot := AnnouncedShot(rank)
            sinceEquip += 1, sinceSell += 1
            respawned := RespawnNow(id)
            ; not when a picture of it is wanted
            if !rareShot
                SkipCatch(id)
            ; it stands with its back to the line when it comes back, so already hold the key to walk there
            if held := respawned
                Send "{" WalkKey " down}"
            LogScan(rank)
            Say("Shot " (RankNames[rank] ~= "^[AEIU]" ? "an " : "a ") RankNames[rank] ". Total shots: " hunts (seen.Length ? "`nSaw: " ListText(seen) : ""))
            indexShots += 1
            atHome := FinishCatch(id)
            RoundDone()
            ; when the scope opens again it points straight ahead
            viewX := 0, viewY := 0
            ; it can come back right at the line, and then the hunt opens before home was seen. In the scope this
            ; key zooms out, so it must not stay down
            if held and !atHome
                Send "{" WalkKey " up}"
            landed := true
            TellCatch()
            if indexing and !pickMystery.Value
                IndexCaught()
            else if FillsMystery()
                indexCheck := true    ; it looks like any other animal until it is caught, so look after every shot
        }
    }
}

; Zooms to max range, reads your range and points the scope straight at the field
ReadyScope(id) {
    global pxPerCount
    Say("Zooming to max range...")
    ; the game zooms in by itself when the scope opens, and that is quicker than starting over
    if !(!viewX and !viewY and OpenedStraight(id) and CatchZoom(id, 0))
        ZoomToMax(id)
    FindZone(Look(id))
    if !pxPerCount {
        ; the measuring needs walls and trees, so first get the scope out of the sky
        if ScopeSky(Look(id)) > 0.3 {
            pxPerCount := Number(IniRead(SettingsFile, "Scope", "PixelsPerStep", 3.25))
            AlignScope(id)
            pxPerCount := 0
        }
        Calibrate(id)
    }
    AlignScope(id)
    FindZone(Look(id))
}

; Is the scope open? Flashes in the game color its black edge for a moment, so look again before saying no
InScope(id) {
    loop 7 {
        shot := Look(id), kind := ScreenKind(shot)
        ; pointed at a dark cave everything looks black, but the zoom bar is still there
        if kind = "scope" or (kind = "dark" and ZoomBar(shot))
            return true
        if kind = "movie" or (kind = "home" and PawButton(shot))
            return false
        Pause2(130, id)
    }
    return false
}

Say(text) {
    LogRun(text)
    AddLog(text)
    status.Text := text
}

; Stops the hunt when you pressed stop or left Roblox
Check(id) {
    static looked := 0
    Still(id)
    if recoverBox.Value and A_TickCount - looked > 2000 {
        looked := A_TickCount
        if gone := WatchLog()
            throw HuntLost(gone.left ? "Roblox left the game" : "Roblox was disconnected", gone.left ? "left" : "disconnected", gone.code)
    }
    if !WinActive(Roblox)
        throw HuntLost("Stopped: Roblox was not in front", WinExist(Roblox) ? "focus" : "closed")
}

; Only whether the hunt is still on, also while Roblox is closed
Still(id) {
    if state != "running" or runId != id
        throw HuntEnd("")
    if MaxMinutes > 0 and A_TickCount - startedAt >= MaxMinutes * 60000
        throw HuntEnd("Time limit reached. " Tally())
}

WaitStill(ms, id) {
    end := A_TickCount + ms
    while A_TickCount < end {
        Still(id)
        Sleep Min(100, Max(1, end - A_TickCount))
    }
}

; ---------- KEEP GOING ----------
; Called after a problem. Comes back when the hunt can go on, or throws HuntEnd to stop.
Recover(id, problem, again) {
    why := problem is HuntLost ? problem.why : "", code := why = "" ? 0 : problem.code
    text := problem.Message
    if why = "focus" {
        ; when Roblox crashes, its window takes a moment to go away
        WaitStill(1500, id)
        if !WinExist(Roblox)
            why := "closed"
        else if gone := WatchLog()
            why := gone.left ? "left" : "disconnected", code := gone.code
    }
    if why = "closed" {
        ; when you close Roblox it writes that in its log. When it crashes it writes nothing
        WaitStill(2500, id)
        gone := WatchLog(false, true), byYou := gone and gone.left
    } else
        byYou := why = "focus" or why = "left"
    ; you did this yourself, so don't get in your way
    if byYou and A_TimeIdlePhysical < AwayTime
        throw HuntEnd(why = "focus" ? "Stopped: Roblox was not in front" : "Stopped: you closed Roblox")
    if why = "focus" {
        Alert("Another window came in front of Roblox. Going back...")
        BringBack(id)
        return
    }
    if why = "" or why = "disconnected" {
        shot := WinActive(Roblox) ? Capture(WinActive(Roblox)) : 0
        if shot and box := DisconnectBox(shot)
            why := "disconnected", code := box.code ? box.code : code
    }
    if why = "" {
        again.fails += 1
        if again.fails < 3 {
            ; starting over once did not help, so also begin from a fresh place
            if again.fails = 2
                global needReset := true
            Alert("Problem: " text ". Starting over...")
            WaitStill(2000, id)
            return
        }
        again.fails := 0
        text := "Still stuck: " text
    } else
        text := why = "closed" ? "Roblox closed" : why = "left" ? "Roblox left the game" : "Roblox disconnected" (code ? " (error " code ")" : "")
    ; joining again would bring you home, and not back into the mine
    if pickEvent.Value
        throw HuntEnd("Stopped: " text ". Go back into the mine and press Start")
    ; rejoining would only throw out your other device
    if code = 273 or code = 264
        throw HuntEnd("Stopped: your account joined from another device")
    if code = 267 and (again.kicks += 1) > 1
        throw HuntEnd("Stopped: the game kicked you twice")
    loop {
        if (again.rejoins += 1) > RejoinWait.Length
            throw HuntEnd("Stopped: could not get back in the game after " RejoinWait.Length " tries")
        wait := RejoinWait[again.rejoins]
        Alert(text ". Joining again in " (wait < 60 ? wait " seconds" : wait // 60 (wait < 120 ? " minute" : " minutes")) "...")
        WaitStill(wait * 1000, id)
        if Rejoin(id) {
            Alert("Back in the game. Going on")
            return
        }
        text := "Could not get in the game"
    }
}

; Puts Roblox in front again. A locked screen can keep that from working for a while
BringBack(id) {
    loop 120 {
        try WinActivate Roblox
        WaitStill(1000, id)
        if WinActive(Roblox)
            return
        if !WinExist(Roblox)
            return
        if A_Index > 5
            WaitStill(29000, id)
        if A_TimeIdlePhysical < 3000
            throw HuntEnd("Stopped: Roblox was not in front")
    }
    throw HuntEnd("Stopped: could not bring Roblox to the front")
}

; Closes the Roblox window that was used and opens the game again. True when you are at home in it
Rejoin(id) {
    CloseRoblox(id)
    return LoadGame(id)
}

; Opens Snipe for Animals and waits for it to load. True when you are at home in it
LoadGame(id) {
    global huntWin, pxPerCount, walkSide, openFirst
    ; another server, where that animal is not
    global spawn := 0, chased := 0, rareShot := 0, rangeNow := 0
    Say("Opening Snipe for Animals...")
    try OpenGame()
    catch
        return false
    Say("Waiting for the game to load...")
    start := A_TickCount, good := 0, cleared := false
    while A_TickCount - start < 150000 {
        WaitStill(1000, id)
        if !WinActive(Roblox) {
            good := 0
            if WinExist(Roblox)
                try WinActivate Roblox
            continue
        }
        ; only once, so you can still bring the menu back to press Stop
        if !cleared
            cleared := ClearView(true)
        if shot := Capture(WinActive(Roblox))
            shot := ClosePopup(shot, id)
        ; the paw button only shows when the game has loaded
        good := shot and ScreenKind(shot) = "home" and PawButton(shot) ? good + 1 : 0
        if good >= 4 {
            huntWin := WinActive(Roblox), pxPerCount := 0, walkSide := "", openFirst := false
            WatchLog(true)
            return true
        }
    }
    if shot := Capture(WinActive(Roblox)) {
        DirCreate A_ScriptDir "\shots"
        SaveJpeg(shot, A_ScriptDir "\shots\rejoin.jpg")
    }
    return false
}

OpenGame() => Run("roblox://experiences/start?placeId=" PlaceId)

CloseRoblox(id) {
    global huntWin
    if !huntWin or !WinExist(huntWin) or WinGetProcessName(huntWin) != "RobloxPlayerBeta.exe"
        huntWin := WinExist(Roblox)
    if !huntWin
        return
    pid := WinGetPID(huntWin)
    try WinClose huntWin
    loop 80 {
        if !ProcessExist(pid)
            break
        WaitStill(100, id)
    }
    if ProcessExist(pid)
        try ProcessClose pid
    huntWin := 0
    WaitStill(2000, id)
}

; Reads what Roblox added to its own log. Returns 0, or how it lost the game: left = back to
; the Roblox menu, code = the error number if there is one. fresh starts at the end of the log,
; atOnce does not wait to see whether it joins another server
WatchLog(fresh := false, atOnce := false) {
    static path := "", place := 0, rest := "", lostAt := 0, left := false, code := 0
    if fresh {
        path := NewestLog(), rest := "", lostAt := 0, left := false, code := 0
        try place := FileGetSize(path)
        return 0
    }
    if path = ""
        return 0
    try {
        f := FileOpen(path, "r", "UTF-8-RAW")
        if f.Length > place {
            f.Pos := place, part := Buffer(Min(f.Length - place, 4000000))
            got := f.RawRead(part), place += got, rest .= StrGet(part, got, "UTF-8")
        }
        f.Close()
    } catch
        return 0
    if lastEnd := InStr(rest, "`n", , -1) {
        loop parse SubStr(rest, 1, lastEnd), "`n", "`r"
            switch what := LogEvent(A_LoopField, &number) {
                case "join": lostAt := 0, left := false, code := 0
                case "left": left := true, lostAt := lostAt ? lostAt : A_TickCount
                case "lost": lostAt := lostAt ? lostAt : A_TickCount, code := number ? number : code
            }
        rest := SubStr(rest, lastEnd + 1)
    }
    ; going to another server also disconnects for a moment
    return lostAt and (atOnce or A_TickCount - lostAt > 4000) ? { left: left, code: code } : 0
}

LogEvent(line, &number) {
    number := 0
    if InStr(line, "! Joining game")
        return "join"
    if InStr(line, "SignalR")
        return ""
    if InStr(line, "returnToLuaApp: (stage:UGCGame)") or InStr(line, "leaveUGCGameInternal") or InStr(line, "SingleSurfaceApp] shutDown:")
        return "left"
    if line ~= "Client:Disconnect" or line ~= "i)Network\w*\].*(connection lost|lost connection|disconnect\w*\b.*\breason)" {
        if RegExMatch(line, "i)reason\D{0,12}(\d{3})\b", &m)
            number := Integer(m[1])
        return "lost"
    }
    return ""
}

; The log of the Roblox that joined a game last
NewestLog() {
    for file in PlayerLogs() {
        try {
            if InStr(FileRead(file, "UTF-8"), "! Joining game")
                return file
        }
        if A_Index >= 6
            break
    }
    return ""
}

; The logs of Roblox, the newest first
PlayerLogs() {
    names := "", files := []
    loop files EnvGet("LOCALAPPDATA") "\Roblox\logs\*_Player_*.log"
        if !InStr(A_LoopFileName, "CrashHandler")
            names .= RegExReplace(A_LoopFileName, "^.*?_(\d+T\d+Z)_.*$", "$1") "|" A_LoopFileFullPath "`n"
    loop parse Sort(RTrim(names, "`n"), "R"), "`n"
        if A_LoopField != ""
            files.Push(SubStr(A_LoopField, InStr(A_LoopField, "|") + 1))
    return files
}

; What the Roblox that started last wrote. The small logs of one that only opens another or waits
; next to the clock don't count
LastLog() {
    for file in PlayerLogs() {
        try {
            text := FileRead(file, "UTF-8")
            if InStr(text, "SingleSurfaceApp]") or InStr(text, "! Joining game")
                return text
        }
        if A_Index >= 8
            break
    }
    return ""
}

; Where the log says Roblox is: "game" = in Snipe for Animals, "other" = in another game,
; "home" = back in the Roblox menu, "" = it does not say
PlaceInLog(text) {
    where := ""
    loop parse text, "`n", "`r"
        switch LogEvent(A_LoopField, &number) {
            case "join": where := RegExMatch(A_LoopField, "\bplace (\d+)", &m) ? (m[1] = PlaceId ? "game" : "other") : ""
            case "left": where := "home"
        }
    return where
}

; The same, with help from the screen. paw = the paw button of the game shows. That button wins over
; a log that says another game, as it can only be seen in this one
WhereIsRoblox(text, paw) {
    where := PlaceInLog(text)
    if paw and (where = "other" or where = "")
        return "game"
    if where != ""
        return where
    ; a Roblox that started and never joined a game is in its menu
    return InStr(text, "SingleSurfaceApp]") and !InStr(text, "! Joining game") ? "home" : ""
}

; The gray box of Roblox itself, with "Disconnected" and an error code. Or 0
DisconnectBox(shot) {
    for size in [1, 2] {
        text := StrUpper(ReadPixels(shot, shot.w // 2 - 400, shot.h // 2 - 264, 800, 520, size, PaleInk))
        if !(text ~= "DISCONNECT|RECONNECT|ERRORCODE|JOINERROR")
            continue
        ; the small gray letters under the title need a softer look
        for size2 in [2, 3] {
            text := StrUpper(ReadPixels(shot, shot.w // 2 - 220, shot.h // 2 - 124, 440, 260, size2, BoxInk))
            if RegExMatch(text, "CODE\W{0,3}(\d{3})", &m)
                return { code: Integer(m[1]) }
            if text ~= "SAMEACCOUNT|DIFFERENTDEVICE|ANOTHERDEVICE"
                return { code: 273 }
        }
        return { code: 0 }
    }
    return 0
}

BoxInk(c) => 255 - Max(0, Min(255, Round((Min((c >> 16) & 255, (c >> 8) & 255, c & 255) - 62) * 1.9)))
; Two windows can cover the game: Roblox asking to add it to your favorites, and the Welcome Back window
; of the game. A few pixels are enough to see that there is none, so this costs nothing while hunting
PopupKind(shot) {
    static white := [[20, 130], [160, 130], [20, 148], [160, 148]]
    static gray := [[-185, -160], [185, -160], [-185, 165], [185, 165], [0, 139]]
    cx := shot.w // 2, cy := shot.h // 2, h := shot.h, favorite := true
    Px(x, y) => Pixel(shot.bits, shot.w, shot.h, x, y)
    ; "Favorite Item": Roblox draws it in the middle, with the same size in any window
    for p in white {
        c := Px(cx + p[1], cy + p[2])
        if Min((c >> 16) & 255, (c >> 8) & 255, c & 255) < 230 {
            favorite := false
            break
        }
    }
    if favorite {
        for p in gray {
            c := Px(cx + p[1], cy + p[2])
            if Abs(((c >> 16) & 255) - 39) > 12 or Abs(((c >> 8) & 255) - 42) > 12 or Abs((c & 255) - 49) > 12
                favorite := false
        }
        if favorite
            return "favorite"
    }
    ; "Welcome Back!": it grows with the height of the window. A pink header over a dark body
    for side in [-0.3, 0.3] {
        x := cx + side * h
        for above in [0.29, 0.27] {
            c := Px(x, cy - above * h)
            if ((c >> 16) & 255) - ((c >> 8) & 255) < 60 or (c & 255) - ((c >> 8) & 255) < 80
                return ""
        }
        if Brightest(Px(x, cy + 0.03 * h)) > 95
            return ""
    }
    return "welcome"
}

; Reads the words of the window and returns where its button is, or 0 when the words are not there
PopupButton(shot, kind) {
    cx := shot.w // 2, cy := shot.h // 2, h := shot.h
    Words(x, y, w, high, size, ink := PaleInk) => StrUpper(ReadPixels(shot, Round(x), Round(y), Round(w), Round(high), size, ink))
    if kind = "favorite" {
        ; always No
        if !InStr(Words(cx - 150, cy - 175, 300, 40, 2), "FAVORITE") or !InStr(Words(cx - 130, cy + 122, 80, 36, 3, BoxInk), "NO")
            return 0
        return { x: cx - 91, y: cy + 139 }
    }
    if !InStr(Words(cx - 0.24 * h, cy - 0.34 * h, 0.48 * h, 0.11 * h, 1), "WELCOME")
        return 0
    ; find the green button by its color. This column is left of its letters
    x := cx - Round(0.13 * h), top := 0, end := 0, y := cy + Round(0.1 * h)
    while y < cy + 0.34 * h {
        c := Pixel(shot.bits, shot.w, shot.h, x, y)
        if ((c >> 8) & 255) >= 150 and ((c >> 8) & 255) >= ((c >> 16) & 255) and ((c >> 8) & 255) - (c & 255) >= 60
            top := top ? top : y, end := y
        else if top and y - end > 6 {
            if end - top >= 0.06 * h
                break
            top := 0, end := 0
        }
        y += 3
    }
    if end - top < 0.06 * h or end - top > 0.13 * h
        return 0
    y := (top + end) // 2
    ; a small window needs its letters made bigger
    for size in [1, 2]
        if InStr(Words(cx - 0.12 * h, y - 0.045 * h, 0.24 * h, 0.09 * h, size, BoxInk), "CLAIM")
            return { x: cx, y: y }
    return 0
}

; Closes one of those windows when there is one and returns a new picture of the screen. It never clicks
; without having read the words of the window and seen it still there. While the window stays, it waits
; and tries again a few times, as whoever looked would go on clicking over it
ClosePopup(shot, id) {
    global popupAt
    static tried := 0, gaveUp := false
    if !(kind := PopupKind(shot)) {
        gaveUp := false
        return shot
    }
    ; given up on this one before: only one try now and then, so that not every look waits for it
    if gaveUp and A_TickCount - tried < 700
        return shot
    held := [], end := A_TickCount + 3000
    loop gaveUp ? 1 : 4 {
        if (wait := 700 - (A_TickCount - tried)) > 0 {
            WaitStill(wait, id)
            shot := Again(shot)
            if !(kind := PopupKind(shot))
                break
        }
        tried := A_TickCount
        button := PopupButton(shot, kind)
        ; let go of the walking keys and press them again after it, so whoever held them is still right
        if button or !gaveUp
            for key in ["w", "a", "s", "d"]
                if GetKeyState(key) and !GetKeyState(key, "P") {
                    held.Push(key)
                    Send "{" key " up}"
                }
        if button and WinActive(Roblox) {
            ; a last look: without the window the click would land on the game
            ; It has to be a new picture of the same size, or the place of the button is not right any more
            last := shot, shot := Again(shot)
            if shot != last and shot.w = last.w and shot.h = last.h and PopupKind(shot) = kind
                and ClickAt(shot, button.x * 2560 / shot.w, button.y * 1369 / shot.h) {
                Say(kind = "favorite" ? "Said No to adding the game to favorites" : "Claimed the money of the Welcome Back window")
                WaitStill(600, id)
                ; the next try is counted from here
                tried := popupAt := A_TickCount
            }
        }
        shot := Again(shot)
        if !(kind := PopupKind(shot)) or !WinActive(Roblox) or A_TickCount >= end
            break
    }
    ; what was measured before is old, and the time the window was there does not count as being stuck
    if !gaveUp
        popupAt := A_TickCount
    if !PopupKind(shot)
        gaveUp := false
    else if !gaveUp and WinActive(Roblox) {
        gaveUp := true
        Say("A window is in the way and could not be closed")
    }
    ; only in this same run and into Roblox, and F7 cannot come in between the check and the keys. If not,
    ; the next look takes care of it
    was := Critical()
    if state = "running" and runId = id and WinActive(Roblox)
        for key in held
            Send "{" key " down}"
    Critical was
    return shot

    ; a new picture, or the last one when there is none
    Again(old) => (hwnd := WinActive(Roblox)) and (new := Capture(hwnd)) ? new : old
}

PaleInk(c) => ((c >> 16) & 255) > 150 and ((c >> 8) & 255) > 150 and (c & 255) > 150 ? 0 : 255

; Keeps the computer awake, and lets A_TimeIdlePhysical tell your own mouse and keys from the macro's
StayAwake(on) {
    on := on and recoverBox.Value
    DllCall("SetThreadExecutionState", "uint", on ? 0x80000003 : 0x80000000)
    InstallMouseHook on
    InstallKeybdHook on
}

; A message that also goes to Discord when the whole log does not
Alert(text) {
    Say(text)
    MarkAlert()
}
MarkAlert() => logLines.Length ? logLines[logLines.Length].alert := true : 0

Pause2(ms, id) {
    end := A_TickCount + ms
    ; Saves what the last look saw. Done here so it never delays a decision
    if lastShot
        RecordShot(lastShot, pickRange.Value ? RecordRange : RecordEvery), WatchSpawn(lastShot)
    while A_TickCount < end {
        Check(id)
        Sleep Min(20, Max(1, end - A_TickCount))
    }
}

Look(id) {
    Check(id)
    shot := Capture(WinActive(Roblox))
    if !shot
        throw HuntStop("Could not read the Roblox window")
    global lastShot := ClosePopup(shot, id)
    return lastShot
}

; x and y are positions in a 2560 x 1369 window
At(shot, x, y) => Pixel(shot.bits, shot.w, shot.h, x * shot.w / 2560, y * shot.h / 1369)

; The scope and the big windows grow and shrink with the Roblox window. The buttons at the sides, the
; range number and the rarity words do not: they always have the same number of pixels. These give the
; place of such a button, measured in a 2560 x 1369 window, for this window.
; SideX = as far from the closest side, SideY = as far from the middle, LowY = as far from the bottom
SideX(shot, x) => (x < 1280 ? x : shot.w - 2560 + x) * 2560 / shot.w
SideY(shot, y) => (shot.h / 2 + y - 684.5) * 1369 / shot.h
LowY(shot, y) => (shot.h - 1369 + y) * 1369 / shot.h
Brightest(c) => Max((c >> 16) & 255, (c >> 8) & 255, c & 255)

; "scope", "movie" (black bars), "dark" (fading) or "home"
; Uses many spots and lets most of them decide, so the chat can cover a few.
ScreenKind(shot) {
    static barSpots := [[300, 60], [800, 60], [1280, 60], [1750, 60], [2200, 60], [300, 1340], [750, 1340], [1280, 1340], [1800, 1340], [2300, 1340]]
    static sideSpots := [[400, 684], [350, 1050], [500, 1200], [2200, 684], [2420, 684], [2150, 300], [2400, 350], [2400, 980], [2150, 1100], [2300, 850]]
    static midSpots := [[1030, 500], [1530, 500], [1030, 850], [1530, 850], [1280, 1000]]
    bars := DarkShare(shot, barSpots, 16) >= 0.7
    sides := DarkShare(shot, sideSpots, 16) >= 0.7
    if bars and sides
        return Sees(DarkShare(shot, midSpots, 60) <= 0.4 ? "scope" : "dark")
    if bars
        return Sees("movie")
    if DarkShare(shot, sideSpots, 75) >= 0.8 and DarkShare(shot, midSpots, 75) >= 0.6
        return Sees("dark")
    return Sees("home")
}

; Which part of these spots is darker than the limit. Spots under our own menu don't count.
DarkShare(shot, spots, limit) {
    dark := 0, seen := 0
    try {
        ui.GetPos(&mx, &my, &mw, &mh)
        mx -= shot.x, my -= shot.y
    } catch
        mx := -9999, my := 0, mw := 0, mh := 0
    for p in spots {
        x := p[1] * shot.w / 2560, y := p[2] * shot.h / 1369
        if x >= mx - 4 and x <= mx + mw + 4 and y >= my - 4 and y <= my + mh + 4
            continue
        seen += 1
        if Brightest(Pixel(shot.bits, shot.w, shot.h, x, y)) < limit
            dark += 1
    }
    return seen ? dark / seen : 0
}

; The zoom bar on the left is red all the way up at max range
AtMaxRange(shot) {
    for y in [530, 545, 560, 575, 600] {
        c := BarPixel(shot, 126, y)
        if ((c >> 16) & 255) < 200 or ((c >> 8) & 255) > 140 or (c & 255) > 120
            return false
    }
    return true
}

; Pale letters of "CLICK TO CONTINUE" at the bottom
HasContinue(shot) {
    n := 0
    loop 155 {
        c := At(shot, 1124 + A_Index * 2, 1310)
        r := (c >> 16) & 255, b := c & 255
        if r > 90 and Abs(r - b) < 16
            n += 1
    }
    return n >= 15 and n <= 130
}

; ---- lining up the camera ----
; Turns the right mouse button on, moves the mouse, and lets go: that turns the camera
TurnCamera(dx, dy, id) {
    global rightHeld := true
    Click "Right Down"
    try {
        Pause2(40, id)
        while dx != 0 or dy != 0 {
            sx := Max(-20, Min(20, dx)), sy := Max(-20, Min(20, dy))
            DllCall("mouse_event", "uint", 1, "int", sx, "int", sy, "uint", 0, "uptr", 0)
            dx -= sx, dy -= sy
            DllCall("Sleep", "uint", 4)
        }
        Pause2(40, id)
    } finally {
        Click "Right Up"
        rightHeld := false
    }
}

ClickAt(shot, x, y) {
    mine := runId
    EspClick(x, y)
    DllCall("SetCursorPos", "int", Round(shot.x + x * shot.w / 2560), "int", Round(shot.y + y * shot.h / 1369))
    DllCall("mouse_event", "uint", 1, "int", 1, "int", 0, "uint", 0, "uptr", 0)
    DllCall("mouse_event", "uint", 1, "int", -1, "int", 0, "uint", 0, "uptr", 0)
    Sleep 30
    ; F7 can come during the wait, and this then goes on afterwards: no click once stopped, also when a
    ; new start came in between
    if state != "running" or runId != mine
        throw HuntEnd("")
    ; never into another window. The next look takes it as lost focus
    if !WinActive(Roblox)
        return false
    Click "Down"
    Sleep ClickHold
    Click "Up"
    return true
}

; The red LEAVE button of the shooting range. It sits in the middle at the bottom, and its size does not
; follow the window evenly: it is wider in a 2560 window than in a 1920 one. So it looks two ways, and
; either one will do: in pixels from the middle and the bottom, or at its place in a 2560 x 1369 window
AtRange(shot) {
    n := 0
    for dx in [-150, -115, 115, 150]
        for low in [62, 130] {
            c := Pixel(shot.bits, shot.w, shot.h, shot.w // 2 + dx, shot.h - low)
            if ((c >> 16) & 255) > 185 and ((c >> 8) & 255) < 150 and (c & 255) < 130 and ((c >> 16) & 255) - ((c >> 8) & 255) > 90
                n += 1
        }
    if n >= 7
        return true
    n := 0
    for p in [[1090, 1225], [1090, 1310], [1470, 1225], [1470, 1310], [1160, 1210], [1400, 1210]] {
        c := At(shot, p[1], p[2])
        if ((c >> 16) & 255) > 185 and ((c >> 8) & 255) < 130 and (c & 255) < 130 and ((c >> 16) & 255) - ((c >> 8) & 255) > 90
            n += 1
    }
    return n >= 5
}

; Gets out of the shooting range if you ended up in it
LeaveRange(id) {
    loop 5 {
        shot := Look(id)
        if !AtRange(shot)
            return
        Say("Leaving the shooting range...")
        ClickAt(shot, 1280, (shot.h - 96) * 1369 / shot.h)
        Pause2(900, id)
    }
}

; You hold the animal you caught, and a big one hides the line. Slot 1 is the gun: the first press takes
; that instead of the animal, the second one puts it away
EmptyHands(id) {
    loop 2 {
        Send "{1 down}"
        Sleep 40
        Send "{1 up}"
        Pause2(70, id)
    }
}

; How much of the middle of the picture is grass
GrassShare(shot) {
    n := 0, y := 250
    while y <= 1200 {
        x := 300
        while x <= 2260 {
            c := At(shot, x, y), g := (c >> 8) & 255
            n += g > 110 and g > ((c >> 16) & 255) + 25 and g > (c & 255) + 60, x += 40
        }
        y += 40
    }
    return n / 1200
}

; Looks straight down, so the orange line can be seen whichever way the camera was
; turned. Returns the line, 0 if it cannot find it, or "gone" if you are not at home any more
LookDown(id) {
    shot := Look(id)
    if ScreenKind(shot) = "home"
        EmptyHands(id)
    ; the mouse must be over the game, not over a button
    DllCall("SetCursorPos", "int", Round(shot.x + shot.w * 0.3), "int", Round(shot.y + shot.h * 0.7))
    TurnCamera(0, 900, id)
    Pause2(120, id)
    closer := false
    loop {
        shot := Look(id)
        if ScreenKind(shot) != "home"
            return "gone"
        line := FindLine(shot), sky := SkyShare(shot)
        ; water around the grass: the camera is so far away that the line is too small to see, so go closer
        far := sky > 0.06 and GrassShare(shot) > 0.4
        if line and !(closer and far and line.to - line.from < 40)
            return line
        if A_Index > (closer or far ? 12 : 4)
            break
        if closer or far {
            if !closer
                LogRun("The camera is too far away, going closer")
            closer := true
            loop far ? 2 : 1 {
                Click "WheelUp"
                Pause2(40, id)
            }
            Pause2(120, id)
            continue
        }
        if A_Index = 2 and sky > 0.15
            TurnCamera(0, -1800, id)
        loop 4 {
            Click "WheelDown"
            Pause2(40, id)
        }
        Pause2(150, id)
    }
    LogRun("Cannot see the line from above")
    return 0
}

; Gets to the line. When it cannot see the line or gets stuck, it resets your character first
ReachLine(id, landed := false) {
    global needReset
    static useless := 0    ; resets in a row that did not help
    fresh := needReset, needReset := false
    if fresh and useless < 2
        ResetCharacter(id)
    else
        fresh := false
    if WalkFromAbove(id, landed and !fresh) {
        useless := 0
        return
    }
    if !fresh and useless < 2 {
        fresh := true
        if ResetCharacter(id) and WalkFromAbove(id) {
            useless := 0
            return
        }
    }
    if fresh
        useless += 1
    WalkToLine(id)
}

; Resets the character right after a hit. The game goes on with the catch, and the new character comes back
; much closer to the line than where a catch puts you. Returns true when it did
RespawnNow(id) {
    ; not when something else has to be done at home first, or when it did not help the last times
    if !respawnBox.Value or rareShot or luckyUsed or needReset or respawnBad >= 3 or !(WalkKey ~= "^[wasd]$")
        return false
    if (sellBox.Value and sinceSell >= ShotCount(sellEdit)) or (equipBox.Value and sinceEquip >= ShotCount(equipEdit))
        return false
    if pickIndex.Value or FillsMystery()
        return false
    for step in [["Escape", RespawnGap], ["r", RespawnGap], ["Enter", 0]] {
        Check(id)
        Send "{" step[1] " down}"
        Sleep 30
        Send "{" step[1] " up}"
        Sleep step[2]
    }
    return true
}

; After such a reset: the walking key is already down, so wait until the hunt opens. Returns false when it does not
StraightToLine(id) {
    global respawnBad, RespawnGap
    start := A_TickCount, pressed := start, menu := false, buttons := false
    try {
        loop {
            shot := Look(id)
            if ScreenKind(shot) != "home" {
                respawnBad := 0
                return true
            }
            now := A_TickCount - start
            ; the buttons do not show while the Roblox menu is still open
            buttons := buttons or PawButton(shot)
            if now > 2500 and !menu and !buttons {
                menu := true
                LogRun("The menu was still open after the reset")
                RespawnGap := Min(200, RespawnGap + 70)
                Send "{Escape}"
            }
            if now > 4500
                break
            ; sometimes the new character does not notice a key that was already down when it came back
            if A_TickCount - pressed >= 250 {
                Send "{" WalkKey " up}{" WalkKey " down}"
                pressed := A_TickCount
            }
            Pause2(15, id)
        }
    } finally
        Send "{" WalkKey " up}"
    respawnBad += 1
    LogRun("Did not get to the line straight after the reset")
    return false
}

; Resets your character with the Roblox menu: Esc, R, Enter. Only at home, never in the scope.
; Returns true when you are back
ResetCharacter(id) {
    global walkSide
    if ScreenKind(Look(id)) != "home"
        return false
    Say("Resetting your character...")
    for step in [["Escape", 700], ["r", 600], ["Enter", 5500]] {
        Check(id)
        Send "{" step[1] " down}"
        Sleep 50
        Send "{" step[1] " up}"
        Pause2(step[2], id)
    }
    walkSide := "", start := A_TickCount, good := 0, closed := false
    while A_TickCount - start < 14000 {
        shot := Look(id)
        ; the paw button does not show while the menu is open or the game is still loading you in
        good := ScreenKind(shot) = "home" and PawButton(shot) ? good + 1 : 0
        if good >= 4
            return true
        if !closed and !good and A_TickCount - start > 7000 {
            closed := true
            Send "{Escape}"
        }
        Pause2(200, id)
    }
    LogRun("Not back after resetting the character")
    return false
}

; Looks down and walks to the line. Returns false if it cannot find the line.
WalkFromAbove(id, landed := false) {
    static keysFor := [["d"], ["d", "s"], ["s"], ["s", "a"], ["a"], ["a", "w"], ["w"], ["w", "d"]]
    shot := Look(id)
    if ScreenKind(shot) != "home"
        return true
    ; after a catch the line is always the same way, so walk while the camera still turns
    landed := landed and WalkKey ~= "^[wasd]$", line := 0
    try {
        if landed
            Send "{" WalkKey " down}"
        line := LookDown(id)
    } finally
        if landed and !IsObject(line)
            Send "{" WalkKey " up}"
    if !line {
        landed := false
        ; something blocks the camera. If it is the animal in front of you, turning around is enough. If not,
        ; try once more from a few steps up the screen
        for ms in [200, 900] {
            HoldKeys(["w"])
            try
                Pause2(ms, id)
            finally
                HoldKeys("")
            if line := LookDown(id)
                break
        }
        if !line
            return false
    }
    if line = "gone"
        return true
    start := A_TickCount, held := landed ? WalkKey : "", lostAt := 0, best := 1e9, bestAt := start, detour := 0, close := 0, wasBeside := -1, away := 0
    try {
        loop {
            shot := Look(id)
            if ScreenKind(shot) != "home"
                return true
            now := A_TickCount
            if now - start > 25000
                return false
            if AtRange(shot) {
                Steer("")
                LeaveRange(id)
                continue
            }
            ; right at the line: just keep going until the hunt opens
            if close {
                if now - close > 3000
                    close := 0, best := 1e9, bestAt := now
                Pause2(10, id)
                continue
            }
            if !(line := FindLine(shot)) {
                lostAt := lostAt ? lostAt : now
                ; on the way straight to it: long enough to get there without seeing it
                if now - Max(lostAt, popupAt) > (wasBeside = 0 ? Max(LineLost, away * 260 + 800) : LineLost)
                    return false
                Pause2(10, id)
                continue
            }
            lostAt := 0
            goal := LineGoal(line)
            dx := goal.x - 64, dy := goal.y - 33.5, away := Sqrt(dx * dx + dy * dy)
            ; the goal moved, so start measuring progress again
            if goal.beside != wasBeside
                wasBeside := goal.beside, best := 1e9
            if away < best - 0.7
                best := away, bestAt := now
            if now - Max(bestAt, popupAt) > 900 {
                ; something is in the way: jump, then try around it on either side
                detour += 1
                Say(detour = 1 ? "Stuck, jumping" : "Stuck, going around")
                Send "{Space down}"
                if detour > 1
                    Steer(keysFor[Mod(Sector(dx, dy) - 1 + (Mod(detour, 2) ? 2 : 6), 8) + 1])
                Pause2(detour = 1 ? 150 : 500 + 200 * Min(4, detour), id)
                Send "{Space up}"
                best := 1e9, bestAt := A_TickCount
                continue
            }
            Steer(keysFor[Sector(dx, dy)])
            if away < 5 and !goal.beside
                close := now
            Pause2(10, id)
        }
    } finally
        Send "{w up}{a up}{s up}{d up}{Space up}"

    ; 1 = right, 2 = right and down, 3 = down, and so on around
    Sector(x, y) => Mod(Round(DllCall("msvcrt\atan2", "double", y, "double", x, "cdecl double") / 0.7853981634) + 8, 8) + 1

    Steer(keys) {
        names := ""
        if keys
            for k in keys
                names .= k
        if names = held
            return
        loop parse "wasd"
            if InStr(held, A_LoopField) and !InStr(names, A_LoopField)
                Send "{" A_LoopField " up}"
        loop parse names
            if !InStr(held, A_LoopField)
                Send "{" A_LoopField " down}"
        held := names
    }
}

; Where to walk: the nearest place on the line, but not too near its ends, as there are walls
LineGoal(line) {
    along := (64 - line.x) * line.ux + (33.5 - line.y) * line.uy
    from := line.from + (line.openFrom ? 0 : (line.to - line.from) * 0.25)
    to := line.to - (line.openTo ? 0 : (line.to - line.from) * 0.25)
    beside := (along < line.from + 1 and !line.openFrom) or (along > line.to - 1 and !line.openTo)
    along := Max(from, Min(to, along))
    x := line.x + along * line.ux, y := line.y + along * line.uy
    ; while still beside the line, stay in front of the wall and only go sideways
    if beside {
        side := (64 - line.x) * -line.uy + (33.5 - line.y) * line.ux
        gap := Min(Abs(side), 9) * (side > 0 ? 1 : -1)
        x += -line.uy * gap, y += line.ux * gap
    }
    Esp("goal", 500, [["line", 1280, 680, x * 20 + 10, y * 20 + 10, "", 0x4DD2FF], ["ring", x * 20 + 10, y * 20 + 10, 26, 0, "Walking here", 0x4DD2FF]])
    return { x: x, y: y, beside: beside }
}

; Finds the long orange line in a grid of 128 cells wide. Returns its middle, direction and ends, or 0
; Its glow often makes a part of it too pale, so a found piece is followed to both real ends.
; If that is still short, or there is nothing, it looks again for paler orange and takes the longest
FindLine(shot) {
    parts := []
    line := FindOrange(shot, false, parts)
    if line
        line := WholeLine(shot, line)
    if line and line.to - line.from >= 40
        return EspLine(CoveredLine(shot, line, parts))
    if pale := FindOrange(shot, true, parts)
        pale := WholeLine(shot, pale)
    return EspLine(CoveredLine(shot, !line or (pale and pale.to - pale.from > line.to - line.from) ? pale : line, parts))
}

; The animal you caught is held in front of you, and a big one hides a part of the line, or its middle. The
; line always has the same shape, so its thickness and the picture tell how long it has to be. When it is too
; short, this looks for the rest on the other side of the animal. When there is no rest, the end that you are
; next to is the hidden one, and the line goes on from the other end. parts = all orange pieces that were seen
CoveredLine(shot, line, parts) {
    static sure := 0, sureAt := 0
    full := 28.8 * 1.903 * shot.h / shot.w    ; with the camera as far away as it goes, so it is never shorter
    if line {
        if line.openFrom or line.openTo
            return line
        if (thick := LineThick(shot, line)) >= 3
            full := Max(full, thick * 11.6)
        a := PointOn(line, line.from), b := PointOn(line, line.to), long := line.to - line.from
        if long >= full * 0.88
            return Known(line)
        ; the rest of it, further on in the same direction
        far := 0
        for way in [-1, 1] {
            d := way < 0 ? line.from : line.to, row := 0, limit := full * 1.08 - long
            loop Floor(limit * 2) {
                p := PointOn(line, d + way * A_Index * 0.5), n := 0
                loop 13
                    n += OrangeAt(p.x - line.uy * (A_Index - 7) * 0.5, p.y + line.ux * (A_Index - 7) * 0.5)
                row := n >= 3 and n <= 10 ? row + 1 : 0
                if row >= 4 and (!far or far.way = way or A_Index * 0.5 > far.gap)
                    far := { way: way, gap: A_Index * 0.5, d: d + way * A_Index * 0.5 }
            }
        }
        if far and long + far.gap >= full * 0.88 {
            if far.way < 0
                line.from := far.d
            else
                line.to := far.d
            return Known(line)
        }
        if Button(a) or Button(b)
            return line
        ; only one end shows. While you walk, the line can only be where it just was
        me := (64 - line.x) * line.ux + (33.5 - line.y) * line.uy
        fromHidden := Abs(line.from - me) < Abs(line.to - me)
        if me > line.from and me < line.to and sure and A_TickCount - sureAt < 700
            fromHidden := Jump(line.to - full / 2) < Jump(line.from + full / 2)
        ; too far away for the animal to reach it
        if Abs((fromHidden ? line.from : line.to) - me) > 26
            return line
        if fromHidden
            line.from := line.to - full
        else
            line.to := line.from + full
        return me > line.from and me < line.to ? line : Known(line)
    }
    ; only small pieces: two that together are just as long as the line and lie on it
    best := 0
    for i, p in parts
        loop i - 1 {
            q := parts[A_Index], dx := q.x - p.x, dy := q.y - p.y, d := Sqrt(dx * dx + dy * dy)
            if d < full * 0.45 or d > full * 1.05
                continue
            ux := dx / d, uy := dy / d, from := 1e9, to := -1e9, wide := 0
            for part in [p, q]
                for c in part.group {
                    along := (c[1] - p.x) * ux + (c[2] - p.y) * uy, aside := Abs((c[1] - p.x) * uy - (c[2] - p.y) * ux)
                    from := Min(from, along), to := Max(to, along), wide := Max(wide, aside)
                }
            long := to - from + 1
            if wide > 2.1 or long < full * 0.9 or long > full * 1.08
                continue
            if !best or Abs(long - full) < best.miss
                best := { miss: Abs(long - full), x: p.x, y: p.y, ux: ux, uy: uy, from: from - 0.5, to: to + 0.5, openFrom: false, openTo: false }
        }
    return best ? Known(best) : 0

    PointOn(l, d) => { x: l.x + 0.5 + d * l.ux, y: l.y + 0.5 + d * l.uy }
    OrangeAt(x, y) => IsLine(Pixel(shot.bits, shot.w, shot.h, x * shot.w / 128, y * shot.w / 128))
    ; the buttons of the game cover a part of the picture too
    Button(p) => (p.x < 11 and p.y > 19 and p.y < 45) or (p.x > 107 and p.y < 41)
    ; how far the middle of the line would have jumped
    Jump(d) => Abs(line.x + d * line.ux - sure.x) + Abs(line.y + d * line.uy - sure.y)
    Known(l) {
        m := (l.from + l.to) / 2, sure := { x: l.x + m * l.ux, y: l.y + m * l.uy }, sureAt := A_TickCount
        return l
    }
}

; How thick the line is in cells: the middle one of all places along it
LineThick(shot, line) {
    cell := shot.w / 128, list := "", d := line.from + 1
    while d < line.to - 1 {
        n := 0, x := line.x + 0.5 + d * line.ux, y := line.y + 0.5 + d * line.uy
        loop 33 {
            off := (A_Index - 17) * 0.25
            if IsLine(Pixel(shot.bits, shot.w, shot.h, (x - line.uy * off) * cell, (y + line.ux * off) * cell))
                n += 1
        }
        list .= n "`n", d += 0.5
    }
    if list = ""
        return 0
    all := StrSplit(Sort(RTrim(list, "`n"), "N"), "`n")
    return all[(all.Length + 1) // 2] * 0.25
}

; Makes a piece of the line as long as the line really is
WholeLine(shot, line) {
    ends := TraceLine(shot, line), a := ends[1], b := ends[2]
    long := Sqrt((b.x - a.x) ** 2 + (b.y - a.y) ** 2)
    if long <= line.to - line.from
        return line
    rows := shot.h * 128 / shot.w, line.ux := (b.x - a.x) / long, line.uy := (b.y - a.y) / long
    line.from := (a.x - 0.5 - line.x) * line.ux + (a.y - 0.5 - line.y) * line.uy
    line.to := (b.x - 0.5 - line.x) * line.ux + (b.y - 0.5 - line.y) * line.uy
    line.openFrom := AtEdge(a), line.openTo := AtEdge(b)
    return line

    ; the line goes on outside the picture there
    AtEdge(p) => p.x < 3 or p.x > 124 or p.y > rows - 4 or p.y < 5
}

FindOrange(shot, pale, parts := 0) {
    static cells := [], size := ""
    cell := shot.w / 128, rows := Min(68, Floor(shot.h / cell)), grid := Map(), order := []
    ; It looks at five spots in every cell. Those are the same in every picture of this size, so they are
    ; worked out once: the five places in memory, then the cell
    if size != shot.w "x" shot.h {
        size := shot.w "x" shot.h, cells := []
        loop rows - 5 {
            gy := A_Index + 3
            loop 128 {
                gx := A_Index - 1
                ; the buttons on the left and right
                if (gx < 8 and gy > 21 and gy < 42) or (gx > 110 and gy < 38)
                    continue
                spots := []
                for p in [[0.5, 0.5], [0.2, 0.2], [0.8, 0.2], [0.2, 0.8], [0.8, 0.8]]
                    spots.Push((Floor((gy + p[2]) * cell) * shot.w + Floor((gx + p[1]) * cell)) * 4)
                spots.Push(gx, gy)
                cells.Push(spots)
            }
        }
    }
    bits := shot.bits
    for q in cells {
        ; three of the five must be orange, and orange has a lot of red. So one of the first three must
        if (NumGet(bits, q[1], "uint") & 0xFF0000) <= 0xD20000 and (NumGet(bits, q[2], "uint") & 0xFF0000) <= 0xD20000 and (NumGet(bits, q[3], "uint") & 0xFF0000) <= 0xD20000
            continue
        n := 0, left := 5
        loop 5 {
            c := NumGet(bits, q[A_Index], "uint"), r := (c >> 16) & 255, g := (c >> 8) & 255, left -= 1
            if r > 210 and (pale ? IsLine(c) and r - (c & 255) > 100 : r > 215 and g > 105 and g < 200 and (c & 255) < 95 and r - g > 50 and g - (c & 255) > 55)
                n += 1
            else if n + left < 3
                break
        }
        if n >= 3
            grid[q[7] * 128 + q[6]] := 0, order.Push([q[6], q[7]])
    }
    best := 0
    for start in order {
        if grid[start[2] * 128 + start[1]]
            continue
        grid[start[2] * 128 + start[1]] := 1
        group := [start], k := 1
        while k <= group.Length {
            c := group[k], k += 1
            ; the line has a checker pattern and people stand on it, so jump small gaps
            loop 7 {
                y := c[2] + A_Index - 4
                loop 7 {
                    x := c[1] + A_Index - 4
                    if x >= 0 and x < 128 and grid.Get(y * 128 + x, 1) = 0
                        grid[y * 128 + x] := 1, group.Push([x, y])
                }
            }
        }
        big := group.Length >= 18 and !(best and group.Length <= best.n)
        if !big and !(parts and group.Length >= 5 and group.Length < 60)
            continue
        ; middle and main direction
        mx := 0, my := 0, xx := 0, yy := 0, xy := 0, n := group.Length
        for c in group
            mx += c[1], my += c[2]
        mx /= n, my /= n
        if parts and n < 60 and parts.Length < 40
            parts.Push({ x: mx, y: my, group: group })
        if !big
            continue
        for c in group
            xx += (c[1] - mx) ** 2, yy += (c[2] - my) ** 2, xy += (c[1] - mx) * (c[2] - my)
        root := Sqrt((xx - yy) ** 2 + 4 * xy * xy), long := (xx + yy + root) / 2 / n, thin := (xx + yy - root) / 2 / n
        if long < 7.6 * Max(0.3, thin)
            continue
        angle := 0.5 * DllCall("msvcrt\atan2", "double", 2 * xy, "double", xx - yy, "cdecl double")
        ux := Cos(angle), uy := Sin(angle), from := 1e9, to := -1e9
        for c in group {
            d := (c[1] - mx) * ux + (c[2] - my) * uy
            from := Min(from, d), to := Max(to, d)
        }
        ; more things are pale orange, so then it must also be really long and filled
        if pale and (to - from < 18 or group.Length < (to - from) * 1.9)
            continue
        best := { n: n, x: mx, y: my, ux: ux, uy: uy, from: from, to: to, openFrom: AtEdge(mx + from * ux, my + from * uy), openTo: AtEdge(mx + to * ux, my + to * uy) }
    }
    return best

    ; the line goes on outside the picture there
    AtEdge(x, y) => x < 3 or x > 124 or y > rows - 4 or y < 5
}

; How much of the picture is blue sky
SkyShare(shot) {
    n := 0
    for c in SpotColors(shot)
        if IsSky(c)
            n += 1
    return n / 475
}

IsSky(c) => (c & 255) > 190 and (c & 255) - ((c >> 16) & 255) > 90 and ((c >> 8) & 255) - ((c >> 16) & 255) > 10

; Points the scope straight at the field. The MAX RANGE sign stands in the middle of it,
; so that shows how far off the scope is. Without the sign it goes by the sky.
AlignScope(id) {
    global viewX, viewY, zone
    ; back to where the scope was before the last sweep
    if viewX or viewY {
        MoveMouseBy(-viewX, -viewY, id)
        Pause2(120, id)
    }
    if zone and Zones[zone].name = "Subzero" {
        AlignToIce(id)
        viewX := 0, viewY := 0
        return
    }
    turned := 0, moved := false
    loop 14 {
        shot := Look(id)
        if ScreenKind(shot) != "scope"
            break
        sign := FindSign(shot, A_Index > 1)
        if sign {
            dx := sign.x - 1355, dy := sign.y - 705
            if Abs(dx) < 90 and Abs(dy) < 80
                break
            LogRun("Lining up the scope: " Round(dx) ", " Round(dy) " pixels off")
            MoveMouseBy(Round(dx / pxPerCount), Round(dy / pxPerCount), id)
            Pause2(120, id)
            continue
        }
        ; no sign: an animal may be in front of it. About a fifth of the scope is sky when it is straight
        sky := ScopeSky(shot)
        ; Subzero, but its name and range could not be read. Going by the sky would point at the floor there
        if sky > 0.3 and IceWallEdge(shot) >= 500 {
            for i, z in Zones
                if z.name = "Subzero"
                    zone := i
            LogRun("This is Subzero, going by its ice wall")
            AlignToIce(id)
            break
        }
        if sky > 0.3 {
            LogRun("Lining up the scope: too high, " Round(sky * 100) "% sky")
            MoveMouseBy(0, Round(Min(700, (sky - 0.21) * 968) / pxPerCount), id)
            moved := true
        } else {
            ; if nothing was off so far, trust it. Otherwise look around for the sign
            if sky >= 0.17 and (!moved or turned >= 6)
                break
            moved := true, turned += 1
            if turned > 6
                break
            step := [[350, 0], [-700, 0], [1050, 0], [-1400, 0], [700, 0], [0, -150]][turned]
            MoveMouseBy(Round(step[1] / pxPerCount), Round(step[2] / pxPerCount), id)
        }
        Pause2(120, id)
    }
    viewX := 0, viewY := 0
}

; Subzero has no max range sign, and its light ice has the color of the sky. The dark blue wall
; at the back ends at about 800 when the scope is straight
AlignToIce(id) {
    loop 6 {
        shot := Look(id)
        if ScreenKind(shot) != "scope"
            return
        edge := IceWallEdge(shot)
        if edge and Abs(edge - 800) <= 100
            return
        ; nothing of the wall in view: the scope points at the floor
        off := edge ? edge - 800 : -260
        LogRun("Lining up the scope: ice wall " (edge ? Round(off) " pixels off" : "not in view"))
        MoveMouseBy(0, Round(off / pxPerCount), id)
        Pause2(120, id)
    }
}

; Lower edge of the dark blue wall, or 0
IceWallEdge(shot) {
    rows := 0, edge := 0
    loop 22 {
        y := 250 + (A_Index - 1) * 40, n := 0
        loop 40 {
            c := At(shot, 900 + A_Index * 19, y), b := c & 255
            if b > 100 and b < 190 and ((c >> 16) & 255) < 45 and ((c >> 8) & 255) < 100
                n += 1
        }
        if n >= 12
            rows += 1, edge := y
        else if rows >= 3
            break
        else
            rows := 0, edge := 0
    }
    return rows >= 3 ? edge : 0
}

; Part of the scope that shows sky
ScopeSky(shot) {
    n := 0, all := 0
    loop 11 {
        y := 250 + (A_Index - 1) * 88
        loop 9 {
            x := 900 + (A_Index - 1) * 95
            all += 1
            if IsSky(At(shot, x, y))
                n += 1
        }
    }
    return n / all
}

; Middle of the word RANGE of the MAX RANGE sign, in a 2560 x 1369 picture. Or 0
FindSign(shot, everywhere) {
    s := shot.w / 2560
    x0 := everywhere ? 730 : 1000, y0 := everywhere ? 240 : 540, w := everywhere ? 1100 : 600, h := everywhere ? 900 : 300
    ; in a smaller window the letters may be smaller too
    lines := LetterLines(shot, Round(x0 * s), Round(y0 * s), Round(w * s), Round(h * s), 1.75)
    if Abs(s - 1) > 0.1
        lines.Push(LetterLines(shot, Round(x0 * s), Round(y0 * s), Round(w * s), Round(h * s), s * 1.75)*)
    for line in lines {
        if line.n < 4 or line.n > 9
            continue
        text := StrUpper(ReadLine(line, shot.w // 2 - Round(x0 * s), 1))
        if InStr(text, "RANG") or InStr(text, "ANGE") or WordDistance(text, "RANGE") <= 1 {
            Esp("sign", 600, [["box", x0 + line.x0 / s - 8, y0 + line.y0 / s - 8, (line.x1 - line.x0) / s + 16, (line.y1 - line.y0) / s + 16, "Max range sign", 0x4DD2FF]], true)
            return { x: x0 + line.x1 / s - 72, y: y0 + (line.y0 + line.y1) / 2 / s }
        }
    }
    return 0
}

; Leaderboard: no zooming and no aiming, only clicking until something is hit. Right after the line the game shows the gun
; for a moment, and it clicks then too. Gives "home" after a hit, when it is back at the base, "luck" when the long scene with the
; luck bonus starts, and false when it never got in
SpamShoot(id) {
    static lastHit := 0
    start := A_TickCount, intro := 0, ready := 0, view := 0, sure := false, skipping := false, scene := 0, clicked := 0, way := 1, turned := 0
    ; held = the key that is down for the zoom, ends = how often the zoom bar was seen full, moved = when a key last changed
    held := "", ends := 0, moved := 0
    shot := Look(id)
    ; up in the sky, away from every button
    DllCall("SetCursorPos", "int", Round(shot.x + 860 * shot.w / 2560), "int", Round(shot.y + 150 * shot.h / 1369))
    DllCall("mouse_event", "uint", 1, "int", 1, "int", 0, "uint", 0, "uptr", 0)
    DllCall("mouse_event", "uint", 1, "int", -1, "int", 0, "uint", 0, "uptr", 0)
    try {
        loop {
            kind := ScreenKind(shot), now := A_TickCount
            if kind = "home" and PawButton(shot) {
                ; the buttons are only there at the base. Never a click then
                if skipping or intro and now - intro > 3500 {
                    LogRun("Hit" (lastHit ? ", " Round((now - lastHit) / 1000, 1) " s after the last one" : "") ", " clicked " clicks"), lastHit := now
                    return "home"
                }
                if now - start > 3000
                    return false
                intro := ready := scene := 0, sure := false
                Pause2(20, id), shot := Look(id)
                continue
            }
            ; first the game shows you with the gun. After that you can shoot
            if kind = "movie" and !intro
                intro := now
            if kind != "home"
                view := 0
            if kind = "scope" or (kind = "home" and intro and now - intro > 1200) {
                ready := ready ? ready : now, view := view ? view : now, scene := 0
                ; a quick catch also fills the whole screen for a moment, so after the black picture only the real view counts
                ; the gun animation can look like it for one moment too
                if (skipping or !sure) and (kind = "scope" or now - view > 900 or GunView(shot))
                    skipping := false, sure := true
            } else if ready and kind = "dark"
                skipping := true, scene := 0
            else if kind = "movie" and (ready and !skipping and (LuckFlash(shot) or sure and (scene += 1) >= 3) or intro and now - intro > 2500 and LuckShows(shot)) {
                LogRun("Hit" (lastHit ? ", " Round((now - lastHit) / 1000, 1) " s after the last one" : "") ", " clicked " clicks. It comes with the long scene"), lastHit := now
                return "luck"
            }
            if !ready and now - start > 15000
                throw HuntStop("The scope did not open (I see: " kind ")")
            ; the game zooms in by itself. Nothing hit all the way to the far end: S back to the front, and out again from there
            if ready and !skipping and (kind = "scope" or kind = "home") {
                ends := AtMaxRange(shot) ? ends + 1 : 0
                if held != "s" and (ends >= 2 or now - Max(ready, moved) > 6000) {
                    Hold("s"), moved := now
                    LogRun("Nothing hit up to the far end. Holding S to go back")
                } else if held = "s" and (AtMinRange(shot) or now - moved > 6000)
                    Hold(""), moved := now
                else if !held and moved and now - moved > 2500 {
                    Hold("w"), moved := now
                    LogRun("Nothing hit at the front. Holding W to go out again")
                }
            } else if held
                Hold(""), moved := 0, ends := 0
            if ready and now - ready > 60000
                throw HuntStop(skipping ? "The catch did not finish" : "Nothing hit in 60 seconds")
            Check(id)
            Click "Down"
            Sleep 20
            Click "Up"
            clicked += 1
            ; nothing walks through the middle: slowly from side to side
            if kind = "scope" and now - ready > 900 or moved and kind = "home" and !skipping {
                MoveMouseBy(way * 10, 0, id)
                if Abs(turned += way * 10) >= 80
                    way := -way
            }
            Pause2(20, id), shot := Look(id)
        }
    } finally
        Hold("")

    Hold(key) {
        if held
            Send "{" held " up}"
        if held := key
            Send "{" key " down}"
    }
}

; The zoom bar has no red above its marker at the very front
AtMinRange(shot) {
    y := 560
    while y <= 840 {
        if RedBar(BarPixel(shot, 126, y))
            return false
        y += 20
    }
    return true
}

; The view with the gun has SHOOT AN ANIMAL! at the top, white with a black edge
GunView(shot) {
    white := 0, black := 0, x := 870
    while x <= 1690 {
        y := 150
        while y <= 206 {
            c := At(shot, x, y), r := (c >> 16) & 255, g := (c >> 8) & 255, b := c & 255
            white += Min(r, g, b) > 225, black += Max(r, g, b) < 45, y += 7
        }
        x += 10
    }
    return white >= 100 and black >= 100
}

; The long scene starts with a big purple flash. The sooner the reset comes, the sooner it ends: a tenth of a second can save two
LuckFlash(shot) {
    n := 0
    loop 32 {
        x := (258 + A_Index * 42) * 4 / 3
        loop 14 {
            c := At(shot, x, (122 + A_Index * 48) * 1.357), r := (c >> 16) & 255, g := (c >> 8) & 255, b := c & 255
            n += r > 90 and b > 90 and r > g + 28 and b > g + 28
        }
    }
    return n >= 45
}

; After a reset out of the long scene. True when it walked in again right away, false when it stands at the base
BackFromReset(id, &respawned) {
    start := A_TickCount, black := 0, again := 0
    loop {
        shot := Look(id), kind := ScreenKind(shot), now := A_TickCount
        if kind = "home" and PawButton(shot)
            return false
        if kind = "dark"
            black := black ? black : now, again := 0
        else if black and now - black > 350 and (kind = "movie" or kind = "scope") {
            if (again += 1) >= 2
                return true
        } else if kind = "movie" {
            black := 0
            ; then the game puts you where a catch always does
            if respawned and LuckShows(shot)
                respawned := false
        }
        if now - start > 20000
            return false
        Pause2(20, id)
    }
}

; After a hit the scope closes at once. If it is still open, the shot missed
; The flash of the shot can color its black edge for a moment, so it looks twice
ShotHit(id) {
    start := A_TickCount, closed := 0
    while A_TickCount - start < 800 {
        Pause2(10, id)
        closed := ScreenKind(Look(id)) != "scope" ? closed + 1 : 0
        if closed >= 2
            return true
    }
    return false
}

; Walks to the line. If your plot is not lined up with it you end up against a wall, so
; when the picture stops changing it slides along the wall: first left, then right.
; The side that worked is used from the start on the next walks.
WalkToLine(id) {
    global walkSide
    start := A_TickCount, side := walkSide, spots := 0, spotsAt := 0, still := 0, stuck := 0
    Hold(side)
    try {
        loop {
            shot := Look(id)
            if ScreenKind(shot) != "home"
                break
            if A_TickCount - start > WalkMax
                throw HuntStop("Did not reach the line. Stand where you land after a catch")
            if A_TickCount - spotsAt >= 400 {
                now := SpotColors(shot)
                still := spots and Changed(spots, now) < 0.2 ? still + 1 : 0
                spots := now, spotsAt := A_TickCount
            }
            if still >= 2 {
                still := 0, spots := 0, stuck += 1
                if side != "" and stuck = 1 {
                    Say("Stuck, jumping")
                    Send "{Space down}"
                    Pause2(120, id)
                    Send "{Space up}"
                } else if side != "" and stuck = 2 {
                    Say("Stuck, stepping away from the wall")
                    Send "{" WalkKey " up}{w down}"
                    Pause2(700, id)
                    Send "{w up}{" WalkKey " down}"
                } else {
                    side := side = "a" ? "d" : "a", stuck := 0
                    Say("Something is in the way. Going " (side = "a" ? "left" : "right") " to the line...")
                    Hold(side)
                }
            }
            Pause2(40, id)
        }
        walkSide := side
    } finally
        Send "{" WalkKey " up}{a up}{d up}{w up}{Space up}"

    Hold(key) {
        Send "{a up}{d up}{" WalkKey " down}" (key = "" ? "" : "{" key " down}")
    }
}

; Colors of 475 spots spread over the picture, to see whether you are moving
SpotColors(shot) {
    list := []
    loop 19 {
        y := 90 + A_Index * 60
        loop 25
            list.Push(At(shot, 170 + A_Index * 80, y))
    }
    return list
}

; Which part of the spots has a clearly different color. Walking gives over 0.4, standing still under 0.15
Changed(a, b) {
    n := 0
    for i, c in a {
        d := b[i]
        if Abs(((c >> 16) & 255) - ((d >> 16) & 255)) + Abs(((c >> 8) & 255) - ((d >> 8) & 255)) + Abs((c & 255) - (d & 255)) > 60
            n += 1
    }
    return n / a.Length
}

WaitForScope(id, quick := false) {
    start := A_TickCount
    while ScreenKind(Look(id)) != "scope" {
        if A_TickCount - start > 15000
            throw HuntStop("The scope did not open (I see: " ScreenKind(Look(id)) ")")
        Pause2(30, id)
    }
    if !quick
        Pause2(500, id)
}

ZoomToMax(id) {
    loop 6 {
        shot := Look(id)
        if ScreenKind(shot) = "scope" and AtMaxRange(shot)
            return
        Send "{w down}"
        try {
            loop 20 {
                Click "WheelUp"
                Pause2(60, id)
            }
        } finally
            Send "{w up}"
        Pause2(250, id)
    }
    ; The bar may be covered by something. By now the zoom is at its end anyway
}

; ---- moving the scope ----
; Small equal steps, so mouse acceleration treats every move the same
MoveMouseBy(cx, cy, id) {
    global viewX, viewY
    viewX += cx, viewY += cy
    while cx != 0 or cy != 0 {
        sx := Max(-8, Min(8, cx)), sy := Max(-8, Min(8, cy))
        DllCall("mouse_event", "uint", 1, "int", sx, "int", sy, "uint", 0, "uptr", 0)
        cx -= sx, cy -= sy
        DllCall("Sleep", "uint", 3)
    }
    Check(id)
}

ViewTo(px, py, id) => MoveMouseBy(Round(px / pxPerCount) - viewX, Round(py / pxPerCount) - viewY, id)

; Learns how far the picture moves for each step of the mouse
Calibrate(id) {
    global pxPerCount
    Say("Measuring mouse speed...")
    loop 3 {
        counts := 24
        loop 7 {
            moved := MeasureMove(counts, id)
            LogRun("Mouse test: " counts " steps moved " Round(moved) " pixels")
            if moved >= 40 and moved <= 180 {
                ; Half the distance must give about half the movement
                half := MeasureMove(counts // 2, id) / (counts // 2)
                if Abs(half - moved / counts) <= 0.3 * moved / counts {
                    pxPerCount := moved / counts
                    IniWrite Round(pxPerCount, 3), SettingsFile, "Scope", "PixelsPerStep"
                    return
                }
            }
            counts := Max(4, Min(200, moved < 40 ? counts * 2 : counts // 2))
        }
        Pause2(700, id)
    }
    ; Use what worked last time
    pxPerCount := Number(IniRead(SettingsFile, "Scope", "PixelsPerStep", 0))
    if !pxPerCount
        throw HuntStop("Could not measure the mouse speed in the scope")
    LogRun("Using the mouse speed from last time: " pxPerCount)
}

MeasureMove(counts, id) {
    before := Profile(Look(id))
    MoveMouseBy(counts, 0, id)
    Pause2(150, id)
    after := Profile(Look(id))
    MoveMouseBy(-counts, 0, id)
    Pause2(150, id)
    return Abs(ProfileShift(before, after)) / after.s
}

; Brightness of the walls and trees in the upper half of the scope, in 6 bands of
; columns. Animals walk lower down, so they don't disturb this. Red and green are kept apart.
Profile(shot) {
    s := shot.w / 2560, cx := shot.w // 2, cy := shot.h // 2
    bands := []
    loop 6 {
        top := -350 + (A_Index - 1) * 26, red := [], green := []
        loop 281 {
            x := Round(cx + (A_Index - 141) * 3 * s), r := 0, g := 0
            loop 5 {
                c := NumGet(shot.bits, (Round(cy + (top + A_Index * 5) * s) * shot.w + x) * 4, "uint")
                r += (c >> 16) & 255, g += (c >> 8) & 255
            }
            red.Push(r / 5), green.Push(g / 5)
        }
        bands.Push(red, green)
    }
    return { bands: bands, s: s }
}

; How many pixels the picture moved sideways between two profiles. A difference counts
; for at most 40, so one thing that moved by itself cannot decide it.
ProfileShift(a, b) {
    best := 1e9, at := 0
    loop 141 {
        d := A_Index - 71, sum := 0, n := 0
        for k, p in a.bands {
            q := b.bands[k], i := Max(1, 1 - d), last := Min(281, 281 - d)
            while i <= last {
                ; the crosshair in the middle never moves, so leave it out
                if Abs(i - 141) > 2 and Abs(i + d - 141) > 2
                    sum += Min(40, Abs(p[i] - q[i + d])), n += 1
                i += 3
            }
        }
        if sum / n < best
            best := sum / n, at := d
    }
    return at * 3 * a.s
}

; ---- finding and shooting ----
; Sweeps the field and lists every ticked animal. The rarest are shot on sight. After each
; sweep it goes for the best one seen in the last seconds, as older ones have walked off.
; The longer it takes, the less picky it gets, so it never keeps passing up good ones.
; The first scan: goes from one walking animal to the next, instead of over the whole scope. Returns the
; rarity it shot, -1 when the scope closed, "seen" after looking at all of them, or 0 when it did not see enough
ScanMoving(id, py, least) {
    ; straight after the zoom the whole floor is in view already
    if viewX or viewY {
        ViewTo(0, py, id)
        Pause2(SettleTime + 30, id)
    }
    shot := Look(id)
    ; sometimes the crosshair is on a good one already
    if (label := FindLabel(shot)) and label.rank >= least and rank := LookAndShoot(id, least)
        return rank
    if ScreenKind(shot) != "scope" or !(list := MovingThings(id, &shot)) or list.Length < 4 or list.Length > 16
        return 0
    fx := viewX * pxPerCount - 1280, fy := viewY * pxPerCount - 684, order := ""
    for i, q in list
        order .= Round(q.x) "." i "`n"
    loop parse Sort(RTrim(order, "`n"), "N"), "`n" {
        q := list[Integer(StrSplit(A_LoopField, ".")[2])]
        ViewTo(q.x + fx, q.y + fy, id)
        if rank := LookAndShoot(id, least)
            return rank
    }
    return seen.Length >= 3 ? "seen" : 0
}

FindAndShoot(id) {
    global seen := [], phase
    steps := SweepWidth * 2 // SweepStep
    loop MaxSweeps * SweepRows.Length {
        sweep := A_Index
        row := Mod(sweep - 1, SweepRows.Length) + 1
        phase := ScanText(row)
        Say(phase)
        py := SweepRows[row]
        ; start at the side where the view already is
        side := viewX > 0 ? -1 : 1
        ; the braces matter: without them the else belongs to the loop, and a shot that hit is forgotten
        if sweep > 1 or !(rank := ScanMoving(id, py, Least(sweep))) {
            loop steps + 1 {
                ViewTo(side * (-SweepWidth + (A_Index - 1) * SweepStep), py, id)
                if rank := LookAndShoot(id, Least(sweep))
                    return Max(0, rank)
            }
        } else if rank != "seen"
            return Max(0, rank)
        loop 3 {
            animal := NextBest(6000)
            ; after the first sweep only a really good one is worth skipping the second for
            if !animal or (sweep = 1 and animal.rank < TopRank() - 2)
                break
            animal.tried := true
            phase := "Going for the " RankNames[animal.rank] (Guess(animal) ? " " Guess(animal).name : "")
            Say(phase "`nSaw: " ListText(seen))
            ax := animal.x, ay := animal.y
            Esp("goal", 1500, [["ring", 1280 + (ax - viewX) * pxPerCount, 684 + (ay - viewY) * pxPerCount, 60, 0, "Last seen here", Bright(RankColors[animal.rank][1])]], true)
            for off in [0, 90, -90, 180, -180, 270, -270] {
                MoveMouseBy(ax + Round(off / pxPerCount) - viewX, ay - viewY, id)
                if rank := LookAndShoot(id, Min(animal.rank, Least(sweep)))
                    return Max(0, rank)
            }
        }
        if Mod(sweep, SweepRows.Length) = 0
            seen := []
    }
    throw HuntStop("Found nothing you ticked after " MaxSweeps " scans")
}

; The rarest you can get here: the best of your zone that is ticked
TopRank() {
    rank := zone ? Zones[zone].best : rankBoxes.Length
    while rank > 1 and !rankBoxes[rank].Value
        rank -= 1
    return rank
}

; The same without Ascended and Infinite, as those only come as an announced spawn. Counting them, the best 2
; of Subzero were never there, and it passed up every Cosmic in the first row
TopWalking() {
    top := TopRank()
    loop Min(top, 12)
        if rankBoxes[rank := Min(top, 12) - A_Index + 1].Value
            return rank
    return top
}

; The lowest rarity to shoot on sight during this sweep
Least(sweep) {
    if sweep > 4
        return 1
    first := sightList.Value
    if first = sightNames.Length
        first := zone ? TopWalking() - 1 : RankNames.Length + 1
    if sweep <= 2
        return first
    return Max(1, Min(first, TopRank()) - 2)
}

; Returns the rarity it shot, 0 to keep looking, or -1 when the scope closed
LookAndShoot(id, least) {
    if rank := TrySpawn(id)
        return rank
    Pause2(SettleTime, id)
    seenAt := A_TickCount, shot := Look(id)
    if ScreenKind(shot) != "scope" {
        if !InScope(id)
            return -1
        seenAt := A_TickCount, shot := Look(id)
    }
    label := FindLabel(shot)
    if !label or !rankBoxes[label.rank].Value
        return 0
    ; The label only shows while the crosshair is on the animal, so this height works
    s := shot.w / 2560
    animal := Remember(label.rank, viewX + Round((label.x - shot.w / 2) / s / pxPerCount), viewY)
    if animal.looks < 4
        Recognize(shot, label, animal)
    Say(phase "`nSaw: " ListText(seen))
    if label.rank >= least and SureShot(shot, label) {
        FireAt(id, shot, label, "Fired at once, " Round((label.x - shot.w / 2) / s) " pixels off")
        return label.rank
    }
    if label.rank >= least
        return Aim(id, label.rank, viewX * pxPerCount + (label.x - shot.w / 2) / s, seenAt) ? label.rank : 0
    return 0
}

; Adds an animal to the list. The same rarity at nearly the same place is the same animal.
Remember(rank, x, y) {
    for a in seen
        if a.rank = rank and Abs(a.x - x) * pxPerCount <= 90 and Abs(a.y - y) * pxPerCount <= 70 {
            a.x := x, a.y := y, a.at := A_TickCount
            return a
        }
    seen.Push({ rank: rank, x: x, y: y, at: A_TickCount, tried: false, looks: 0, votes: Map() })
    return seen[seen.Length]
}

ScanText(row := 1) => (row = 1 ? "Scanning all animals..." : "Scanning lower, row " row " of " SweepRows.Length "...") (zone ? " (" Zones[zone].name ")" : "")

; The rarest animal not tried yet. Of the same rarity, the one that earns most,
; and otherwise the one seen last, as it had the least time to walk
NextBest(maxAge) {
    best := 0
    for a in seen {
        if a.tried or A_TickCount - a.at > maxAge
            continue
        a.worth := Worth(a)
        if !best or a.rank > best.rank or (a.rank = best.rank and (a.worth > best.worth or (a.worth = best.worth and a.at >= best.at)))
            best := a
    }
    return best
}

; Like "1 Secret (T-Rex), 2 Mythic", rarest first
ListText(list) {
    text := ""
    loop RankNames.Length {
        rank := RankNames.Length + 1 - A_Index, n := 0, names := ""
        for a in list
            if a.rank = rank {
                n += 1
                if known := Guess(a)
                    names .= (names = "" ? "" : ", ") known.name
            }
        if n
            text .= (text = "" ? "" : ", ") n " " RankNames[rank] (names = "" ? "" : " (" names ")")
    }
    return text
}

; ---- zones and animals ----
LoadAnimals(path) {
    if !FileExist(path)
        return
    loop parse FileRead(path, "UTF-8"), "`n", "`r" {
        p := StrSplit(A_LoopField, "`t")
        if p.Length < 7
            continue
        if !Zones.Length or (Zones[Zones.Length].range < Integer(p[3]))
            Zones.Push({ name: p[2], range: Integer(p[3]), best: 0 })
        for i, z in Zones
            if z.name = p[2]
                place := i
        if p[6] = "scope"
            RealLooks[p[1]] := true
        if p[6] = "none"
            NoLooks[p[1]] := true
        else if NoLooks.Has(p[1])
            NoLooks.Delete(p[1])
        Zones[place].best := Max(Zones[place].best, Integer(p[4]))
        colors := []
        for v in StrSplit(p[7], ",")
            colors.Push(v / 999)
        Animals.Push({ name: p[1], zone: place, rank: Integer(p[4]), income: Number(p[5]), colors: colors })
    }
}

; Your range tells which zone you are in. Keeps the last answer if it cannot be read
FindZone(shot, useName := true) {
    global zone, rangeNow
    range := ReadRange(shot), rangeNow := Max(0, range)
    if range < 0 {
        SaveRangePart(shot)
        if useName and name := ReadZoneName(shot)
            zone := name, IniWrite(zone, SettingsFile, "Hunt", "LastZone")
        else if !zone
            zone := Min(Zones.Length, Integer(IniRead(SettingsFile, "Hunt", "LastZone", 0)))
        LogRun("Could not read the range number. Zone: " (zone ? Zones[zone].name : "unknown"))
        return
    }
    before := zone
    for i, z in Zones
        if range >= z.range
            zone := i
    if zone != before
        IniWrite zone, SettingsFile, "Hunt", "LastZone"
}

; Reads the red number at the bottom left, like 26.5M. Returns -1 if that fails.
; Tries hard black and white first, then soft grays, at a few sizes.
ReadRange(shot) {
    static units := Map("", 1, "K", 1e3, "M", 1e6, "B", 1e9, "T", 1e12, "QA", 1e15)
    tried := "", spare := -1
    ; the last ones have more room around the letters, which helps with numbers like 475B
    for way in [[RedHard, 1300, 52, [3, 2, 4, 5]], [RedHard, 1296, 62, [1]], [RedSoft, 1300, 52, [3, 2, 4, 5]], [RedSoft, 1296, 62, [2, 3, 4]], [RedHard, 1296, 62, [2, 3]]]
        for size in way[4] {
            text := ReadPixels(shot, 76, shot.h - 1369 + way[2], 200, way[3], size, way[1])
            tried .= text " "
            ; behind the number may be a boost, like 15.2B (x1.12)
            text := RegExReplace(RegExReplace(StrReplace(StrReplace(StrUpper(text), "O", "0"), ",", "."), "[IL|]", "1"), "[(\[{<]?X.*$|[(\[{].*$")
            if RegExMatch(text, "^([-_~' ]*)(\d{1,3}(?:\.\d{1,2})?)(K|M|B|T|QA)$", &m) and m[2] > 0 and !(m[2] ~= "^0\d") {
                if m[1] = ""
                    return m[2] * units[m[3]]
                ; with a letter or a dot in front it is not used at all, as that can be a lost digit, like Q17M
                ; for 117M. With a stray line in front it is only used if nothing better comes
                if spare < 0
                    spare := m[2] * units[m[3]]
            }
            ; only digits: fine for a short number, but if it is too wide the letter got lost
            if RegExMatch(text, "^\d{1,3}$") and RangeWidth(shot) <= StrLen(text) * 23 + 4
                return Integer(text)
        }
    LogRun("Range number looked like: " tried)
    return spare
}

; How wide the red number is, in pixels. A digit is about 20, an M 27
RangeWidth(shot) {
    first := 0, last := 0
    loop 200 {
        x := 75 + A_Index
        loop 12
            if !RedHard(Pixel(shot.bits, shot.w, shot.h, x, shot.h - 67 + A_Index * 4)) {
                first := first ? first : x, last := x
                break
            }
    }
    return first ? last - first + 1 : 0
}

; The boost behind the number is yellow, so that must not count as red
RedHard(c) => ((c >> 16) & 255) >= 150 and ((c >> 16) & 255) - (c & 255) >= 60 and !IsYellow(c) ? 0 : 255
RedSoft(c) => IsYellow(c) ? 255 : 255 - Max(0, Min(255, Round((((c >> 16) & 255) - (c & 255)) * 1.7)))
IsYellow(c) => ((c >> 8) & 255) > ((c >> 16) & 255) * 0.62
WhiteHard(c) => ((c >> 16) & 255) > 205 and ((c >> 8) & 255) > 205 and (c & 255) > 205 ? 0 : 255
WhiteSoft(c) => 255 - Min((c >> 16) & 255, (c >> 8) & 255, c & 255)

; Reads the text in a part of the picture. ink turns a color into a gray from 0 (letter) to 255
ReadPart(shot, x, y, w, h, size, ink) {
    s := shot.w / 2560
    return ReadPixels(shot, Round(x * s), Round(y * shot.h / 1369), Round(w * s), Round(h * s), size, ink)
}

; The same for a place in pixels of this window
ReadPixels(shot, x, y, w, h, size, ink) {
    static pad := 20
    ; Windows refuses bigger pictures: then the letters are made less big, and at last the sides are cut
    room := OcrLimit() - pad * 2
    size := Max(1, Min(size, room // Max(w, h)))
    w := Min(w, room // size), h := Min(h, room // size)
    iw := w * size + pad * 2, ih := h * size + pad * 2, img := Buffer(iw * ih, 255)
    loop h {
        row := A_Index - 1
        loop w {
            v := ink(Pixel(shot.bits, shot.w, shot.h, x + A_Index - 1, y + row))
            if v > 250
                continue
            at := (A_Index - 1) * size + pad
            loop size
                DllCall("RtlFillMemory", "ptr", img.Ptr + (row * size + A_Index - 1 + pad) * iw + at, "uptr", size, "uchar", v)
        }
    }
    text := ""
    for word in ReadWords(img, iw, ih)
        text .= word.text
    return text
}

; The name of the zone shows at the top of the scope for a moment after zooming in
ReadZoneName(shot) {
    for ink in [WhiteSoft, WhiteHard]
        for size in [3, 2] {
            text := RegExReplace(StrUpper(ReadPart(shot, 1150, 262, 260, 40, size, ink)), "[^A-Z]")
            if StrLen(text) < 3
                continue
            for i, z in Zones {
                name := StrUpper(StrReplace(z.name, " "))
                if InStr(text, name) or WordDistance(text, name) <= (StrLen(name) > 5 ? 2 : 1)
                    return i
            }
        }
    return 0
}

; Animals with this rarity in your zone and the one before it: the ones in view at max range
; An index hunt stands at the start of another zone, so it sees that one and the one behind it
Candidates(rank) {
    list := [], last := chaseZone ? zone + 1 : zone, first := zone - 1
    if !chaseZone and indexZone and (pickMystery.Value or (pickIndex.Value and indexNeed.Length))
        ; in the index also the zone before, as its animals stand right in front of you
        first := pickMystery.Value ? indexZone : Max(1, indexZone - 1), last := Min(indexZone + 1, zone ? zone : 99)
    if zone or last != zone
        for a in Animals
            if a.rank = rank and a.zone <= last and a.zone >= first
                list.Push(a)
    return list
}

; Compares the colors below the label with each animal it could be
Recognize(shot, label, animal) {
    list := Candidates(animal.rank)
    if !list.Length
        return
    animal.looks += 1
    views := [SceneColors(shot, label, 45, 80), SceneColors(shot, label, 70, 130)]
    points := Map()
    for a in list {
        sum := 0
        for v in views
            for i, c in v
                sum += c * a.colors[i]
        points[a.name] := Max(points.Get(a.name, 0), sum / 2)
    }
    for name, p in points
        animal.votes[name] := animal.votes.Get(name, 0) + p
    EspAnimal(shot, label, animal)
}

; The animal it most likely is, or 0 when two are too close to call
Guess(animal) {
    first := 0, second := 0, name := ""
    for n, p in animal.votes {
        if p > first
            second := first, first := p, name := n
        else if p > second
            second := p
    }
    if !animal.looks or first / animal.looks < 0.4 or (first - second) / animal.looks < 0.03
        return 0
    for a in Animals
        if a.name = name
            return a
    return 0
}

; Income of the animal, or the middle of what it could be
Worth(animal) {
    if known := Guess(animal)
        return known.income
    sum := 0, n := 0
    for a in Candidates(animal.rank)
        sum += Ln(a.income), n += 1
    return n ? Exp(sum / n) : 0
}

; How much of each color there is under the label, leaving out colors that are
; just as common to the left and right of it, as those are the ground
SceneColors(shot, label, half, high) {
    s := shot.w / 2560, side := Map(), mid := Map(), points := [], ns := 0, nm := 0
    ; the word itself is always 16 pixels from its middle to its edge
    y := Max(16, 16 / s)
    while y < 16 + high {
        py := Round(label.y + y * s), x := -half - 150
        while x <= half + 150 and py < shot.h {
            c := Pixel(shot.bits, shot.w, shot.h, label.x + x * s, py), k := c & 0xF0F0F0
            if Abs(x) <= half
                points.Push([c, 1 - 0.6 * Abs(x) / half]), mid[k] := mid.Get(k, 0) + 1, nm += 1
            else if Abs(x) >= half + 40
                side[k] := side.Get(k, 0) + 1, ns += 1
            x += 3
        }
        y += 3
    }
    bins := []
    loop 39
        bins.Push(0)
    for p in points {
        i := ColorBin(p[1])
        if i {
            k := p[1] & 0xF0F0F0
            bins[i] += p[2] * Max(0, 1 - (side.Get(k, 0) / Max(1, ns)) / (mid[k] / nm))
        }
    }
    return Soften(bins)
}

; 1-18 dark hues, 19-36 bright hues, 37-39 dark gray to white, 0 = black
ColorBin(c) {
    r := (c >> 16) & 255, g := (c >> 8) & 255, b := c & 255
    top := Max(r, g, b), d := top - Min(r, g, b)
    if top < 56
        return 0
    if d < 0.24 * top
        return top < 120 ? 37 : top < 195 ? 38 : 39
    hue := top = r ? (g - b) / d : top = g ? (b - r) / d + 2 : (r - g) / d + 4
    if hue < 0
        hue += 6
    return Mod(Floor(hue * 3), 18) + (top >= 150 ? 19 : 1)
}

; Spreads each color a little to its neighbours, so small light differences don't matter
Soften(bins) {
    out := []
    loop 39
        out.Push(0)
    for i, v in bins {
        if !v
            continue
        if i >= 37 {
            for p in [[i, 0.7], [i - 1, 0.15], [i + 1, 0.15]]
                if p[1] >= 37 and p[1] <= 39
                    out[p[1]] += v * p[2]
        } else {
            row := i > 18 ? 18 : 0, hue := i - 1 - row
            out[row + hue + 1] += v * 0.5
            out[row + Mod(hue + 1, 18) + 1] += v * 0.2
            out[row + Mod(hue + 17, 18) + 1] += v * 0.2
            out[18 - row + hue + 1] += v * 0.1
        }
    }
    sum := 0
    for v in out
        sum += v
    for i, v in out
        out[i] := sum ? Sqrt(v / sum) : 0
    return out
}

; Notes what each scan found and what was shot, to check the choices later
LogScan(rank) {
    DirCreate A_ScriptDir "\shots"
    FileAppend FormatTime(, "yyyy-MM-dd HH:mm:ss") "`tshot " RankNames[rank] "`tzone " (zone ? Zones[zone].name : "?") "`tsaw " ListText(seen) "`n", A_ScriptDir "\shots\scans.txt"
}

; true when the crosshair is so far inside the animal that it cannot walk out from under it before the shot
SureShot(shot, label) {
    global aimedAt := A_TickCount
    x := label.x * 2560 / shot.w, y := label.y * 1369 / shot.h, off := Abs(x - 1280)
    ; the word only shows with the crosshair on the animal, and it is right above its middle
    return off < 90 and (thing := NearThing(shot, x, y + 70, 130, 0, label)) and Abs(thing.x - x) < 25 and thing.w < 420 and off + 30 <= thing.w * 0.4
}

FireAt(id, shot, label, text) {
    global shotColors
    Check(id)    ; F7 or another window can have come in between
    Click "Down"
    Sleep ClickHold
    Click "Up"
    EspShot()
    shotColors := { rank: label.rank, colors: MeanColors(shot, label) }
    LogRun(text)
    SaveShot(shot, label.rank)
}

; Points at the animal and shoots. Animals keep walking, so it measures how fast this one
; goes and aims at where it will be when the shot goes off. seenX = where it was in the field at seenAt
Aim(id, rank, seenX, seenAt) {
    global shotColors, aimedAt
    static ClickDelay := 45, StepTime := 130
    start := A_TickCount, speed := 0, lastAt := seenAt, lastX := seenX, lastY := viewY, tries := 1, missed := 0, windows := 0, closed := 0
    ; the word only shows with the crosshair on the animal, so it is at least this wide to each side of its middle
    onIt := Abs(seenX - viewX * pxPerCount)
    while A_TickCount - start < 2500 {
        at := aimedAt := A_TickCount
        shot := Look(id)
        ; a window was closed during this look. What was measured before it is old, and its time does not count
        if popupAt >= at {
            if popupAt != closed and (windows += 1) > 3
                break
            closed := popupAt
            lastAt := 0, speed := 0, tries := 0, missed := 0, onIt := 0, start := A_TickCount
            continue
        }
        if ScreenKind(shot) != "scope"
            return false
        s := shot.w / 2560
        label := FindLabel(shot)
        if !label or label.rank != rank {
            missed += 1
            if missed > 5 or !lastAt
                break
            ; look where it should have walked to by now
            if missed > 1 {
                ahead := lastX + speed * (A_TickCount - lastAt + 60) + [0, 0, 40, -40, 0][missed]
                MoveMouseBy(Round(ahead / pxPerCount) - viewX, lastY - viewY, id)
            }
            Pause2(40, id)
            continue
        }
        missed := 0, tries += 1
        dx := (label.x - shot.w / 2) / s
        below := (shot.h / 2 - label.y) / s
        ; position in the field, whatever way the scope points
        x := viewX * pxPerCount + dx
        if lastAt {
            now := Max(-0.6, Min(0.6, (x - lastX) / Max(30, at - lastAt)))
            speed := tries = 2 ? now : speed * 0.4 + now * 0.6
        }
        lastAt := at, lastX := x, lastY := viewY
        ; where it is once the click arrives
        off := dx + speed * (A_TickCount - at + ClickDelay)
        onIt := Max(onIt, Abs(dx)), fine := tries < 5 ? 24 : 40
        EspAim(1280 + off, 684 - below + AimBelow, rank)
        if tries >= 2 and ((Abs(off) <= fine and below >= 22 and below <= 110) or Abs(off) <= Min(90, onIt * 0.85)) {
            Check(id)    ; F7 or another window can have come in between
            Click "Down"
            Sleep ClickHold
            Click "Up"
            EspShot()
            shotColors := { rank: rank, colors: MeanColors(shot, label) }
            LogRun("Fired at " Round(off) " pixels off, animal speed " Round(speed * 1000) ", after " (A_TickCount - start) " ms")
            SaveShot(shot, rank)
            return true
        }
        down := below >= 22 and below <= 110 ? 0 : AimBelow - below
        MoveMouseBy(Round((dx + speed * (A_TickCount - at + StepTime)) / pxPerCount), Round(down / pxPerCount), id)
        Pause2(40, id)
    }
    SaveLost(rank)
    return false
}

; Keeps the last 10 pictures of animals that got away while aiming
SaveLost(rank) {
    static n := 0
    n := Mod(n, 10) + 1
    if !(hwnd := WinActive(Roblox)) or !(shot := Capture(hwnd))
        return
    DirCreate A_ScriptDir "\shots"
    SaveJpeg(shot, A_ScriptDir "\shots\lost" Format("{:02}", n) ".jpg")
    FileAppend FormatTime(, "yyyy-MM-dd HH:mm:ss") "`tlost the " RankNames[rank] " while aiming`tlost" Format("{:02}", n) ".jpg`n", A_ScriptDir "\shots\scans.txt"
}

; Keeps the last 30 aiming pictures, so misses can be looked at later
SaveShot(shot, rank) {
    dir := A_ScriptDir "\shots"
    DirCreate dir
    name := Format("shot{:02}.jpg", Mod(hunts, 30) + 1)
    SaveJpeg(shot, dir "\" name)
    FileAppend FormatTime(, "yyyy-MM-dd HH:mm:ss") "`t" name "`t" RankNames[rank] "`n", dir "\log.txt"
}

; Clicks the catch away as soon as it starts. The game only takes the click from a certain moment on, so it
; clicks a few times until the screen goes dark. Only right after a shot, as later on it could land at home
SkipCatch(id) {
    start := A_TickCount, shot := Look(id)
    if ScreenKind(shot) = "scope"
        return
    ; up in the sky, away from every button
    DllCall("SetCursorPos", "int", Round(shot.x + 860 * shot.w / 2560), "int", Round(shot.y + 150 * shot.h / 1369))
    DllCall("mouse_event", "uint", 1, "int", 1, "int", 0, "uint", 0, "uptr", 0)
    DllCall("mouse_event", "uint", 1, "int", -1, "int", 0, "uint", 0, "uptr", 0)
    while A_Index <= 9 and A_TickCount - start < 700 {
        Check(id)
        Click "Down"
        Sleep 20
        Click "Up"
        Sleep 15
        shot := Look(id), kind := ScreenKind(shot)
        if kind = "dark" or kind = "scope" or (kind = "home" and PawButton(shot))
            break
    }
}

; Does it say "Luck x10" at the top, over a dark picture? That is how the catch of an animal starts
LuckShows(shot) {
    lit := 0, y := 250
    while y <= 1200 {
        x := 2050
        while x <= 2520 {
            if Brightest(At(shot, x, y)) > 175 and (lit += 1) > 12
                return false
            x += 47
        }
        y += 38
    }
    n := 0, y := 205
    while y <= 265 {
        x := 1000
        while x <= 1560 {
            c := At(shot, x, y), r := (c >> 16) & 255, g := (c >> 8) & 255, b := c & 255
            n += g > 190 and r > 90 and r < 190 and b > 40 and b < 150 and g - r > 60 and g - b > 90
            x += 4
        }
        y += 4
    }
    return n >= 100
}

; Waits until the catch is over. Returns true when you are back home and can walk
FinishCatch(id) {
    global caught, respawned
    start := A_TickCount, movie := false, homeSince := 0, clicked := -9999, asked := 0, lastRead := "", scopes := 0
    loop {
        shot := Look(id)
        kind := ScreenKind(shot)
        ; next to a dark cave the movie looks like the scope, so the zoom bar must be there too
        ; after a movie it has to be there for longer
        scopes := kind = "scope" and ZoomBar(shot) ? scopes + 1 : 0
        if scopes >= (movie ? 20 : 3) and A_TickCount - start > 3000
            return
        if kind = "movie" {
            movie := true
            ; this catch cannot be skipped. The reset still ends it, but then the game puts you where a catch always
            ; does, and not close to the line
            if respawned and A_TickCount - start > 700 and LuckShows(shot) {
                LogRun("This catch cannot be skipped")
                respawned := false
            }
            if HasContinue(shot) {
                ; the name appears letter by letter, so it counts when it reads the same twice. This early
                ; the text still says CLICK TO SKIP, which the game offers for most animals
                early := A_TickCount - start < 1500
                asked := asked ? asked : A_TickCount
                ; not skipped right away when a picture of it is wanted
                if rareShot and early {
                    Pause2(100, id)
                    continue
                }
                if (pickIndex.Value or rareShot) and !early and caught = "" and A_TickCount - asked < 3500 {
                    now := ReadCatchName(shot)
                    if now != "" and now = lastRead {
                        caught := now
                        if rareShot
                            CatchPicture(shot), rareShot.sure := true
                    }
                    lastRead := now
                    Pause2(200, id)
                    continue
                }
                ; the text stays for a moment after the click. A second click would land at
                ; home and could open the shooting range, so wait before trying again.
                ; This spot is up in the sky there
                if A_TickCount - clicked > 3000 {
                    if rareShot
                        CatchPicture(shot)
                    ClickAt(shot, 860, 150)
                    clicked := A_TickCount
                }
            } else if A_TickCount - start < 15000
                asked := 0, clicked := -9999, lastRead := ""
        }
        if kind = "home" and (movie or respawned or A_TickCount - start > 8000) {
            ; the buttons are back, so you can walk again
            if (movie or respawned) and PawButton(shot)
                return true
            if !homeSince
                homeSince := A_TickCount
            if movie and A_TickCount - homeSince > AfterCatch or A_TickCount - start > 8000 + AfterCatch
                return
        } else
            homeSince := 0
        if A_TickCount - start > 60000
            throw HuntStop("The catch did not finish")
        Pause2(30, id)
    }
}

; ---- reading the rarity labels ----
; Finds the outlined letters above the crosshair and reads them with Windows'
; own text recognition. Returns the best rarity label: rank, x, y, text. Or 0.
FindLabel(shot) {
    s := shot.w / 2560
    x0 := shot.w // 2 - 230, y0 := shot.h // 2 - 190
    best := 0
    for line in LetterLines(shot, x0, y0, 460, 230, 1) {
        rank := 0
        for size in [2, 3] {
            text := ReadLine(line, shot.w // 2 - x0, size)
            rank := RarityOf(text)
            if rank
                break
        }
        ; only the mystery hunt goes after mystery animals
        if rank > rankBoxes.Length and !pickMystery.Value
            rank := 0
        ; A misread word must also have the right width, or RANGE from the max range sign passes for RARE
        if rank and !InStr(RankNames[rank], text) and KnownWidths.Has(rank) and Abs(line.x1 - line.x0 - KnownWidths[rank]) > 8
            rank := 0
        if !rank {
            ; a guess by width must at least be something that lives here
            rank := RankByWidth(line)
            if rank and zone and !Candidates(rank).Length
                rank := 0
        } else if StrUpper(text) = StrUpper(RankNames[rank])
            KnownWidths[rank] := line.x1 - line.x0
        if rank and (!best or rank > best.rank)
            best := { rank: rank, x: x0 + (line.x0 + line.x1) / 2, y: y0 + (line.y0 + line.y1) / 2, text: text, w: line.x1 - line.x0, h: line.y1 - line.y0 }
    }
    if best
        Esp("label", 350, [["box", (best.x - best.w / 2) / s - 7, (best.y - best.h / 2) * 1369 / shot.h - 7, best.w / s + 14, best.h * 1369 / shot.h + 14, "", RankColors[best.rank][1]]], true)
    return best
}

; The rows where letters can be, as a list of [first row, last row, left, right]. Three letters next to each other always share a
; few rows, and there they are three short pieces between something dark. So it only needs to look at every
; fifth row to know, which is a lot faster than following every shape in the picture
LetterBands(shot, x0, y0, w, h, s) {
    bands := [], reach := Round(33 * s), step := Max(2, Floor(5 * s)), y := step // 2, short := 34 * s, span := 140 * s, side := Round(38 * s)
    while y < h {
        p := shot.bits + ((y0 + y) * shot.w + x0) * 4, start := -1, one := -9999, two := -9999, left := w, right := -1
        loop w {
            ; not dark: red 100 or more, green 85 or more or blue 120 or more. The first test settles most pixels
            if (c := NumGet(p, A_Index * 4 - 4, "uint")) & 0x808000 or (c & 0xFF0000) >= 0x640000 or (c & 0xFF00) >= 0x5500 or (c & 255) >= 120 {
                if start < 0
                    start := A_Index - 1
            } else if start >= 0 {
                x := A_Index - 1
                if x - start > short
                    one := two := -9999
                else {
                    if x - one <= span
                        left := Min(left, one), right := x
                    one := two, two := start
                }
                start := -1
            }
        }
        if start >= 0 and w - start <= short and w - one <= span
            left := Min(left, one), right := w - 1
        if right >= 0 {
            from := Max(0, y - reach), to := Min(h - 1, y + reach), left := Max(0, left - side), right := Min(w - 1, right + side)
            if bands.Length and from <= (b := bands[bands.Length])[2] + 1
                b[2] := to, b[3] := Min(b[3], left), b[4] := Max(b[4], right)
            else
                bands.Push([from, to, left, right])
        }
        y += step
    }
    return bands
}

; Every letter is closed in by its black outline, so it is a separate shape.
; Keeps shapes with the height of label letters, sorted from left to right.
LetterShapes(shot, x0, y0, w, h, s) {
    runs := [], parent := [], prev := [], bands := LetterBands(shot, x0, y0, w, h, s), at := 1
    if !bands.Length
        return []
    y := bands[1][1]
    while y < h {
        ; past this part: go on with the next one, which has nothing to do with the rows above it
        if y > bands[at][2] {
            if (at += 1) > bands.Length
                break
            y := bands[at][1], prev := []
        }
        x := bands[at][3], end := bands[at][4], p := shot.bits + ((y0 + y) * shot.w + x0 + x) * 4
        row := [], start := -1
        loop end - x + 1 {
            ; the same test for dark as in LetterBands
            if (c := NumGet(p, A_Index * 4 - 4, "uint")) & 0x808000 or (c & 0xFF0000) >= 0x640000 or (c & 0xFF00) >= 0x5500 or (c & 255) >= 120 {
                if start < 0
                    start := x + A_Index - 1
            } else if start >= 0
                row.Push([start, x + A_Index - 2, y, 0]), start := -1
        }
        if start >= 0
            row.Push([start, end, y, 0])
        ; connect with the runs of the row above
        k := 1
        for r in row {
            runs.Push(r), parent.Push(runs.Length), r[4] := runs.Length
            while k <= prev.Length and prev[k][2] < r[1]
                k += 1
            j := k
            while j <= prev.Length and prev[j][1] <= r[2] {
                a := Root(parent, prev[j][4]), b := Root(parent, r[4])
                if a != b
                    parent[b] := a
                j += 1
            }
        }
        prev := row
        y += 1
    }
    shapes := Map()
    for i, r in runs {
        top := Root(parent, i)
        if !shapes.Has(top)
            shapes[top] := { x0: r[1], x1: r[2], y0: r[3], y1: r[3], runs: [] }
        q := shapes[top]
        q.x0 := Min(q.x0, r[1]), q.x1 := Max(q.x1, r[2]), q.y1 := r[3]
        q.runs.Push(r)
    }
    ; sorted from left to right
    order := "", letters := Map()
    for i, q in shapes {
        high := q.y1 - q.y0 + 1, wide := q.x1 - q.x0 + 1, cut := false
        ; it goes on outside the part that was looked at, so it is much higher than a letter
        for b in bands
            if q.y0 >= b[1] and q.y1 <= b[2]
                cut := (q.y0 = b[1] and b[1] > 0) or (q.y1 = b[2] and b[2] < h - 1) or (q.x0 = b[3] and b[3] > 0) or (q.x1 = b[4] and b[4] < w - 1)
        if !cut and high >= 14 * s and high <= 29 * s and wide >= 2 * s and wide <= 34 * s
            letters[i] := q, order .= q.x0 "." i "`n"
    }
    list := []
    loop parse Sort(RTrim(order, "`n"), "N"), "`n"
        if A_LoopField != ""
            list.Push(letters[Integer(StrSplit(A_LoopField, ".")[2])])
    return list
}

; Joins neighbours into lines
LetterLines(shot, x0, y0, w, h, s) {
    lines := []
    for q in LetterShapes(shot, x0, y0, w, h, s) {
        home := 0
        for line in lines
            if Abs(line.y0 - q.y0) <= 4 * s and Abs(line.y1 - q.y1) <= 4 * s and q.x0 - line.x1 <= 13 * s and q.x0 > line.x0 {
                home := line
                break
            }
        if !home
            lines.Push({ x0: q.x0, x1: q.x1, y0: q.y0, y1: q.y1, n: 1, runs: q.runs.Clone() })
        else {
            home.x1 := Max(home.x1, q.x1), home.n += 1
            home.y0 := Min(home.y0, q.y0), home.y1 := Max(home.y1, q.y1)
            home.runs.Push(q.runs*)
        }
    }
    good := []
    for line in lines
        if line.n >= 3 and line.n <= 14 and line.x1 - line.x0 >= 45 * s and line.x1 - line.x0 <= 240 * s
            good.Push(line)
    return good
}

Root(parent, i) {
    while parent[i] != i
        parent[i] := parent[parent[i]], i := parent[i]
    return i
}

; Draws one line of letters larger, black on white, and reads it.
; crossX is where the vertical line of the crosshair cuts through.
ReadLine(line, crossX, size) {
    pad := 30
    w := (line.x1 - line.x0 + 1) * size + pad * 2, h := (line.y1 - line.y0 + 1) * size + pad * 2
    img := Buffer(w * h, 255)
    for r in line.runs {
        from := r[1], to := r[2]
        if Abs(from - crossX) <= 4 and from > line.x0
            from -= 3
        loop size {
            at := ((r[3] - line.y0) * size + A_Index - 1 + pad) * w + (from - line.x0) * size + pad
            DllCall("RtlFillMemory", "ptr", img.Ptr + at, "uptr", (to - from + 1) * size, "uchar", 0)
        }
    }
    text := ""
    for word in ReadWords(img, w, h)
        text .= word.text
    return text
}

; The crosshair can make a label unreadable, but each word always has the same width
RankByWidth(line) {
    wide := line.x1 - line.x0
    found := 0
    for rank, known in KnownWidths {
        if line.n < StrLen(RankNames[rank]) - 1 or line.n > StrLen(RankNames[rank]) + 2
            continue
        ; Mythic and Secret are nearly as wide, so a width that fits two words says nothing
        if Abs(wide - known) <= 5 {
            if found
                return 0
            found := rank
        }
    }
    return found and Abs(wide - KnownWidths[found]) <= 1.5 ? found : 0
}

; Which rarity a word is, allowing a few misread letters. 0 = none
RarityOf(text) {
    word := RegExReplace(StrUpper(StrReplace(StrReplace(text, "0", "O"), "1", "I")), "[^A-Z]")
    if StrLen(word) < 3
        return 0
    ; part of a word, like CRET when the first letters are lost against something dark
    if StrLen(word) >= 4 {
        part := 0
        for rank, name in RankNames
            if InStr(StrUpper(name), word) and (!part or StrLen(name) < StrLen(RankNames[part]))
                part := rank
        if part
            return part
    }
    best := 0, bestOff := 99
    for rank, name in RankNames {
        off := WordDistance(word, StrUpper(name))
        if off < bestOff
            bestOff := off, best := rank
    }
    return bestOff <= (StrLen(RankNames[best]) >= 6 ? 2 : 1) ? best : 0
}

WordDistance(a, b) {
    row := []
    loop StrLen(b) + 1
        row.Push(A_Index - 1)
    loop parse a {
        i := A_Index, ch := A_LoopField, diag := row[1], row[1] := i
        loop parse b {
            keep := row[A_Index + 1]
            row[A_Index + 1] := Min(keep + 1, row[A_Index] + 1, diag + (ch = A_LoopField ? 0 : 1))
            diag := keep
        }
    }
    return row[StrLen(b) + 1]
}

; The longest side of a picture that Windows text recognition takes
OcrLimit() {
    static limit := 0
    if !limit {
        factory := WinRt("Windows.Media.Ocr.OcrEngine", "{5BFFA85A-3384-3540-9940-699120D428A8}")
        ComCall(6, factory, "uint*", &limit)
        ObjRelease(factory)
    }
    return limit
}

; Runs Windows text recognition on an 8-bit gray picture. Returns words with their boxes.
ReadWords(gray, w, h) {
    static engine := 0, bitmaps := 0, buffers := 0
    if !engine {
        factory := WinRt("Windows.Media.Ocr.OcrEngine", "{5BFFA85A-3384-3540-9940-699120D428A8}")
        ComCall(10, factory, "ptr*", &engine := 0)
        ObjRelease(factory)
        if !engine
            throw Error("Windows text recognition is not available. Add an English language pack in Windows Settings.")
        bitmaps := WinRt("Windows.Graphics.Imaging.SoftwareBitmap", "{DF0385DB-672F-4A9D-806E-C2442F343E86}")
        buffers := WinRt("Windows.Security.Cryptography.CryptographicBuffer", "{320B7E22-3CB0-4CDF-8663-1D28910065EB}")
    }
    words := []
    ComCall(9, buffers, "uint", w * h, "ptr", gray, "ptr*", &data := 0)
    ComCall(9, bitmaps, "ptr", data, "int", 62, "int", w, "int", h, "ptr*", &bitmap := 0)
    ComCall(6, engine, "ptr", bitmap, "ptr*", &task := 0)
    info := ComObjQuery(task, "{00000036-0000-0000-C000-000000000046}")
    end := A_TickCount + 2000
    loop {
        ComCall(7, info, "int*", &done := 0)
        if done or A_TickCount > end
            break
        DllCall("Sleep", "uint", 2)
    }
    if done = 1 {
        ComCall(8, task, "ptr*", &result := 0)
        ComCall(6, result, "ptr*", &lines := 0)
        ComCall(7, lines, "uint*", &lineCount := 0)
        loop lineCount {
            ComCall(6, lines, "uint", A_Index - 1, "ptr*", &line := 0)
            ComCall(6, line, "ptr*", &list := 0)
            ComCall(7, list, "uint*", &wordCount := 0)
            loop wordCount {
                ComCall(6, list, "uint", A_Index - 1, "ptr*", &item := 0)
                box := Buffer(16, 0)
                ComCall(6, item, "ptr", box)
                ComCall(7, item, "ptr*", &str := 0)
                text := StrGet(DllCall("combase\WindowsGetStringRawBuffer", "ptr", str, "ptr", 0, "ptr"), "UTF-16")
                DllCall("combase\WindowsDeleteString", "ptr", str)
                words.Push({ text: text, x: NumGet(box, 0, "float"), y: NumGet(box, 4, "float"), w: NumGet(box, 8, "float"), h: NumGet(box, 12, "float") })
                ObjRelease(item)
            }
            ObjRelease(list), ObjRelease(line)
        }
        ObjRelease(lines), ObjRelease(result)
    }
    info := 0
    ObjRelease(task), ObjRelease(bitmap), ObjRelease(data)
    return words
}

WinRt(name, iid) {
    static ready := DllCall("combase\RoInitialize", "uint", 0, "uint")
    id := Buffer(16)
    DllCall("ole32\CLSIDFromString", "wstr", iid, "ptr", id)
    DllCall("combase\WindowsCreateString", "wstr", name, "uint", StrLen(name), "ptr*", &str := 0)
    hr := DllCall("combase\RoGetActivationFactory", "ptr", str, "ptr", id, "ptr*", &factory := 0, "uint")
    DllCall("combase\WindowsDeleteString", "ptr", str)
    if hr
        throw Error(Format("Could not open {} (0x{:08X})", name, hr))
    return factory
}

ReleaseKeys() {
    global rightHeld
    for key in ["w", "a", "s", "d", "Space", "Escape", "r", "Enter"]
        if GetKeyState(key) and !GetKeyState(key, "P")
            Send "{" key " up}"
    ; only when the macro pressed it. Without a mouse hook Windows cannot tell that apart from your finger
    if rightHeld {
        Click "Right Up"
        rightHeld := false
    }
    ReleaseButton()
}

; ---------- LOG OVERLAY ----------
; A gray box in the bottom right corner of Roblox with the latest messages. Clicks go
; through it, and Windows leaves it out of screen captures, so the macro never sees it.
AddLog(text) {
    static clicksLine := "^x2 clicked"
    ; going down a row changes the line of the scan instead of adding one
    static scanLine := "^(Scanning|Looking) (all|lower|for)"
    parts := StrSplit(text, "`n", , 2), head := parts[1], extra := parts.Length > 1 ? parts[2] : ""
    if head = ""
        return
    ; What it saw is only shown while scanning
    if InStr(head, "Scanning") != 1
        extra := ""
    last := logLines.Length ? logLines[logLines.Length] : 0
    if last and (last.head = head or (last.head ~= clicksLine and head ~= clicksLine) or (last.head ~= scanLine and head ~= scanLine)) {
        if last.head = head and last.extra = extra
            return
        last.head := head, last.extra := extra, last.changed := A_TickCount
    } else
        logLines.Push({ time: FormatTime(, "HH:mm:ss"), head: head, extra: extra, changed: A_TickCount, sent: "", sentAt: 0, alert: false, skip: false })
    if logLines.Length > 50
        logLines.RemoveAt(1)
    DrawLog()
}

; F6 hides the boxes and the log, and brings back whatever was on. Hidden means that there is no window
; at all, as some recorders stop while one is there that they may not capture
ToggleView() {
    if state != "running"
        return
    global viewOff := !viewOff
    DrawEsp()
    PlaceLog()
    status.Text := viewOff ? "Boxes and log hidden. F6 shows them" : "Boxes and log shown. F6 hides them"
}

; Keeps the box in the corner of Roblox. Takes it away when nothing is running, Roblox is not in front
; or F6 hid it
PlaceLog() {
    global logSpot, logGui, logText
    Critical    ; F6 can come in while the timer is here
    hwnd := logBox.Value and !viewOff and state = "running" ? WinActive(Roblox) : 0
    if !hwnd {
        if logGui
            logText := 0, logGui.Destroy(), logGui := 0
        logSpot := ""
        return
    }
    try WinGetClientPos &x, &y, &w, &h, hwnd
    catch
        return
    if w < 200 or h < 200 or logSpot = x "," y "," w "," h
        return
    logSpot := x "," y "," w "," h
    if logGui
        logGui.Destroy()
    ; WS_EX_TRANSPARENT and WS_EX_NOACTIVATE: clicks go through and it never takes the focus
    logGui := Gui("+AlwaysOnTop +ToolWindow -Caption -DPIScale +E0x20 +E0x08000000", "Snipe log")
    logGui.BackColor := "303030", logGui.MarginX := 0, logGui.MarginY := 0
    bw := Round(w * 0.26), bh := Round(h * 0.185), size := Max(11, Round(h * 0.0125))
    logGui.SetFont("cWhite bold q5 s" Round(size * 72 / A_ScreenDPI, 1), "Consolas")
    logText := logGui.AddText("x10 y8 w" bw - 20 " h" bh - 16 " -Wrap")
    logText.chars := Floor((bw - 20) / (size * 0.56)), logText.rows := Floor((bh - 16) / (size * 1.2))
    WinSetTransparent 190, logGui
    ; WDA_EXCLUDEFROMCAPTURE. Without it the box would cover things the macro looks at
    if !DllCall("SetWindowDisplayAffinity", "ptr", logGui.Hwnd, "uint", 0x11) {
        logGui.Destroy(), logGui := 0, logText := 0, logBox.Value := 0
        status.Text := "This Windows version cannot show the log on Roblox"
        return
    }
    DrawLog()
    logGui.Show("NA x" x + w - bw - 12 " y" y + h - bh - 12 " w" bw " h" bh)
}

DrawLog() {
    ; F6 or the timer can take the box away while this runs, so it holds on to it and lets a failure pass
    if !(out := logText)
        return
    try {
        rows := []
        for line in logLines {
            for row in WrapText("[" line.time "] " line.head, out.chars)
                rows.Push(row)
            if line.extra != ""
                for row in WrapText(line.extra, out.chars - 11)
                    rows.Push("           " row)
        }
        text := "", first := Max(1, rows.Length - out.rows + 1)
        loop rows.Length - first + 1
            text .= (A_Index = 1 ? "" : "`n") rows[first + A_Index - 1]
        ; a single & would become an underline
        text := StrReplace(text, "&", "&&")
        if out.Text != text
            out.Text := text
    }
}

WrapText(text, width) {
    rows := [], row := ""
    loop parse text, " " {
        if row != "" and StrLen(row) + 1 + StrLen(A_LoopField) > width
            rows.Push(row), row := A_LoopField
        else
            row .= (A_Index = 1 ? "" : " ") A_LoopField
    }
    rows.Push(row)
    return rows
}

; ---------- ADVANCED MODE ----------
; Draws what the macro finds, aims at and clicks on top of Roblox. It only draws: the macro never
; uses any of it, clicks go through it, and Windows leaves it out of screen captures.

; Remembers what to draw for some time. A new list takes the place of the old one of that kind.
; Places are in a 2560 x 1369 picture: ["box", x, y, w, h, text, color], ["ring", x, y, radius, 0, text, color]
; or ["line", x, y, x2, y2, text, color]. inField = stays on its place in the field when the scope moves
Esp(kind, ms, list, inField := false) {
    if advBox.Value and state = "running"
        espList[kind] := { list: list, until: A_TickCount + ms, inField: inField, vx: viewX, vy: viewY }
}

EspClick(x, y) => Esp("click", 900, [["ring", x, y, 34, 0, "Click", 0xFF4D4D], ["ring", x, y, 6, 0, "", 0xFF4D4D]])

EspShot() => Esp("shot", 900, [["ring", 1280, 684, 46, 0, "Shot", 0xFF4D4D]])

Sees(kind) {
    global nowSees, espList
    ; another screen, so what was on the last one is gone. The click stays, as it often caused this
    if kind != nowSees
        nowSees := kind, espList := espList.Has("click") ? Map("click", espList["click"]) : Map()
    return kind
}

EspLine(line) {
    if line
        Esp("line", 500, [["line", (line.x + line.from * line.ux) * 20 + 10, (line.y + line.from * line.uy) * 20 + 10
            , (line.x + line.to * line.ux) * 20 + 10, (line.y + line.to * line.uy) * 20 + 10, "Shooting line", 0xFFD23F]])
    return line
}

EspPanel(panel) {
    Esp("window", 700, [["box", panel.x, panel.y, 694, 1085, "My Animals", 0x4DD2FF]])
    return panel
}

; The animal under the label and which one it most looks like
EspAnimal(shot, label, animal) {
    top := 0, name := ""
    for n, p in animal.votes
        if p > top
            top := p, name := n
    if !advBox.Value or state != "running"
        return
    ; around the animal itself when it can be told apart from the floor
    x := label.x * 2560 / shot.w, y := label.y * 1369 / shot.h, box := [x - 75, y + 16, 150, 130]
    if (q := NearThing(shot, x, y + 70, 130, 0, label)) and q.w < 520 and q.h < 480
        box := [q.x - q.w / 2, q.y - q.h / 2, q.w, q.h]
    Esp("animal", 350, [["animal", box[1], box[2], box[3], box[4], RankNames[animal.rank] ": " (name = "" ? "?" : name " " Round(Min(1, top / animal.looks) * 100) "%"), Bright(RankColors[animal.rank][1])]], true)
}

; Dark colors are hard to read on top of the game
Bright(c) {
    r := (c >> 16) & 255, g := (c >> 8) & 255, b := c & 255
    while r * 0.3 + g * 0.59 + b * 0.11 < 165
        r += (255 - r) // 6 + 1, g += (255 - g) // 6 + 1, b += (255 - b) // 6 + 1
    return Min(255, r) << 16 | Min(255, g) << 8 | Min(255, b)
}

; A catch is completely over, with its scene, or a full tank is pressed: that was one round
RoundDone() {
    now := A_TickCount
    laps.took := now - laps.from, laps.from := now, laps.sum += laps.took, laps.count := hunts + pressed
}

; What the macro knows right now: lines of "color|text". A line that starts with # is written big
EspPanelText() {
    static places := Map("scope", "in the scope", "home", "home", "movie", "a movie", "dark", "a dark screen")
    lines := ["16777215|" StrUpper(picks[ModeName()].label)]
    add("Sees", pickRange.Value and A_TickCount - rangeSeen < 1500 ? "the shooting range" : pickEvent.Value ? "the Goblin Mine" : places.Get(nowSees, "nothing yet"))
    if HuntsAnimals() and (at := !pickHunt.Value and indexZone ? indexZone : zone)
        add(pickHunt.Value ? "Your zone" : "Hunting in", Zones[at].name)
    if HuntsAnimals() and !(nowSees = "scope" and A_TickCount - zoomSeen.at < 4000)
        add("Zoom", "-")
    else if HuntsAnimals()
        add("Zoom", zoomSeen.zoom < 0 ? "cannot read it" : Round(zoomSeen.zoom * 100) "%", zoomSeen.zoom < 0 ? 0xFF6B6B : 0xFFFFFF)
    keys := ""
    for key in ["w", "a", "s", "d", "Space"]
        if GetKeyState(key)
            keys .= (keys = "" ? "" : " + ") StrUpper(key)
    add("Keys", keys = "" ? "-" : keys)
    if pickRange.Value
        add("x2 clicked", clicks)
    if pickEvent.Value
        add("Tanks pressed", pressed)
    ; the animals of this scan, the rarest first, the same ones together
    if nowSees = "scope" and seen.Length {
        shown := 0, lines.Push("11184810|Found in this scan:")
        loop RankNames.Length {
            rank := RankNames.Length + 1 - A_Index, names := Map()
            for a in seen
                if a.rank = rank
                    name := (known := Guess(a)) ? known.name : "?", names[name] := names.Get(name, 0) + 1
            for name, n in names
                if (shown += 1) <= 6
                    lines.Push(Bright(RankColors[rank][1]) "|" (n > 1 ? n "x " : "") RankNames[rank] ": " (name = "?" ? "not sure which" : name))
        }
        if shown > 6
            lines.Push("11184810|and " shown - 6 " more")
    }
    ; the stopwatch is last, so that it stays in its place when the list above it grows. Green while this
    ; round is faster than the one before
    if !pickRange.Value {
        passed := A_TickCount - laps.from, took := laps.took, average := laps.count ? laps.sum / laps.count : 0
        lines.Push("11184810|This round")
        lines.Push("#" (!took ? 0xFFFFFF : passed <= took ? 0x5BEA6B : 0xFFA94D) "|" Clock(passed))
        add("Last round", took ? Clock(took) : "none yet")
        add("Average round", average ? Clock(Round(average)) : "none yet")
        add(pickEvent.Value ? "Tanks per hour" : "Catches per hour", average ? Round(3600000 / average, average > 360000 ? 1 : 0) : "none yet")
    }
    text := ""
    for line in lines
        text .= (A_Index = 1 ? "" : "`n") line
    return text

    ; 9.4 s, or 1:05.2 after a minute
    Clock(ms) => ms < 60000 ? Format("{:.1f} s", ms // 100 / 10) : ms // 60000 ":" Format("{:04.1f}", Mod(ms, 60000) // 100 / 10)
    add(what, value, color := 0xD5D9E0) => lines.Push(color "|" what ": " value)
}

EspAim(x, y, rank, thing := 0) {
    list := [["ring", x, y, 16, 0, "Aiming here", 0xFF4D4D], ["line", 1280, 684, x, y, "", 0xFF4D4D]]
    if thing
        list.Push(["box", thing.x - thing.w / 2, thing.top, thing.w, thing.h, "", Bright(RankColors[rank][1])])
    Esp("aim", 400, list, true)
}

; Everything to draw right now, in pixels of the window
EspItems(w, h) {
    items := [], kx := w / 2560, ky := h / 1369, now := A_TickCount, old := []
    for kind, group in espList {
        if now > group.until {
            old.Push(kind)
            continue
        }
        mx := group.inField ? (group.vx - viewX) * pxPerCount : 0, my := group.inField ? (group.vy - viewY) * pxPerCount : 0
        for m in group.list
            Add(m, mx, my, group.inField)
    }
    for kind in old
        espList.Delete(kind)
    if pickRange.Value and A_TickCount - rangeSeen < 1500
        for z in NoClickZones
            Add(["box", z[1] * 2560, z[2] * 1369, (z[3] - z[1]) * 2560, (z[4] - z[2]) * 1369, "Never clicks here", 0xFF4D4D], 0, 0)
    ; between the zoom bar and the scope, above your money
    items.Push(["panel", Round(0.14 * h), Round(0.845 * h), 0, 0, EspPanelText(), 0xFFFFFF])
    return items

    Add(m, mx, my, inField := false) {
        x := Round((m[2] + mx) * kx), y := Round((m[3] + my) * ky)
        if m[1] = "ring"
            a := Round(m[4] * kx), b := 0
        else if m[1] = "line"
            a := Round((m[4] + mx) * kx), b := Round((m[5] + my) * ky)
        else
            a := Round(m[4] * kx), b := Round(m[5] * ky)
        ; outside the round view of the scope there is nothing to see
        if inField and nowSees = "scope" {
            cx := m[1] = "line" ? a : m[1] = "ring" ? x : x + a / 2, cy := m[1] = "line" ? b : m[1] = "ring" ? y : y + b / 2
            if (cx - w / 2) ** 2 + (cy - h / 2) ** 2 > (0.45 * h) ** 2
                return
        }
        ; moved out of the window
        if m[1] != "line" and (x > w or y > h or x + a < 0 or y + Max(a, b) < 0)
            return
        items.Push([m[1], x, y, a, b, m[6], m[7]])
    }
}

DrawEsp() {
    global espGui, espSpot
    static dc := 0, bmp := 0, font := 0, big := 0, last := "", was := 0, key := 0x030201
    Critical
    hwnd := advBox.Value and !viewOff and state = "running" ? WinActive(Roblox) : 0
    if !hwnd {
        if espGui
            espGui.Destroy(), espGui := 0
        espSpot := "", last := "", espList.Clear()
        return
    }
    try WinGetClientPos &x, &y, &w, &h, hwnd
    catch
        return
    if w < 200 or h < 200
        return
    if espSpot != x "," y "," w "," h {
        if espGui
            espGui.Destroy()
        espSpot := x "," y "," w "," h, last := "", was := 0
        ; see-through except for what is drawn. Clicks go through and it never takes the focus
        espGui := Gui("+AlwaysOnTop +ToolWindow -Caption -DPIScale +E0x20 +E0x08000000", "Snipe overlay")
        espGui.BackColor := "010203"
        WinSetTransColor "010203", espGui
        ; without this the macro would see its own boxes
        if !DllCall("SetWindowDisplayAffinity", "ptr", espGui.Hwnd, "uint", 0x11) {
            espGui.Destroy(), espGui := 0, espSpot := "", advBox.Value := 0
            status.Text := "This Windows version cannot show Advanced mode"
            return
        }
        espGui.Show("NA x" x " y" y " w" w " h" h)
        screen := DllCall("GetDC", "ptr", 0, "ptr")
        if !dc
            dc := DllCall("CreateCompatibleDC", "ptr", screen, "ptr")
        new := DllCall("CreateCompatibleBitmap", "ptr", screen, "int", w, "int", h, "ptr")
        DllCall("ReleaseDC", "ptr", 0, "ptr", screen)
        DllCall("SelectObject", "ptr", dc, "ptr", new)
        if bmp
            DllCall("DeleteObject", "ptr", bmp)
        bmp := new
        ; no smooth edges, as those would mix with the see-through color
        newFont := MakeFont(Max(14, Round(h * 0.0175))), newBig := MakeFont(Max(24, Round(h * 0.034)))
        DllCall("SelectObject", "ptr", dc, "ptr", newFont)
        if font
            DllCall("DeleteObject", "ptr", font), DllCall("DeleteObject", "ptr", big)
        font := newFont, big := newBig
        Clear(0, 0, w, h)
        was := [0, 0, w, h]
    }
    items := EspItems(w, h), all := ""
    for m in items
        for v in m
            all .= v ","
    if all = last
        return
    last := all
    if was
        Clear(was*)
    area := [w, h, 0, 0], thick := Max(2, Round(h / 340)), used := []
    DllCall("SelectObject", "ptr", dc, "ptr", DllCall("GetStockObject", "int", 5, "ptr"))    ; boxes are not filled
    for m in items
        DrawItem(m)
    ; only the part that changed goes to the screen
    x0 := Max(0, was ? Min(was[1], area[1]) : area[1]), y0 := Max(0, was ? Min(was[2], area[2]) : area[2])
    x1 := Min(w, was ? Max(was[3], area[3]) : area[3]), y1 := Min(h, was ? Max(was[4], area[4]) : area[4])
    was := area
    if x1 <= x0 or y1 <= y0
        return
    to := DllCall("GetDC", "ptr", espGui.Hwnd, "ptr")
    DllCall("BitBlt", "ptr", to, "int", x0, "int", y0, "int", x1 - x0, "int", y1 - y0, "ptr", dc, "int", x0, "int", y0, "uint", 0xCC0020)
    DllCall("ReleaseDC", "ptr", espGui.Hwnd, "ptr", to)

    MakeFont(size) => DllCall("CreateFont", "int", -size, "int", 0, "int", 0, "int", 0, "int", 700, "uint", 0, "uint", 0, "uint", 0, "uint", 0, "uint", 0, "uint", 0, "uint", 3, "uint", 0, "str", "Segoe UI", "ptr")

    Bgr(c) => (c & 255) << 16 | c & 0xFF00 | c >> 16

    Clear(l, t, r, b) {
        rect := Buffer(16), NumPut("int", l, "int", t, "int", r, "int", b, rect)
        brush := DllCall("CreateSolidBrush", "uint", key, "ptr")
        DllCall("FillRect", "ptr", dc, "ptr", rect, "ptr", brush), DllCall("DeleteObject", "ptr", brush)
    }

    Grow(l, t, r, b) {
        area[1] := Min(area[1], l), area[2] := Min(area[2], t), area[3] := Max(area[3], r), area[4] := Max(area[4], b)
    }

    DrawItem(m) {
        px := m[2], py := m[3], a := m[4], b := m[5], tx := px, ty := py
        if m[1] = "panel"
            return DrawPanel(m)
        ; first a dark edge, so that it shows on every background
        loop 2 {
            pen := DllCall("CreatePen", "int", 0, "int", A_Index = 1 ? thick + 2 : thick, "uint", A_Index = 1 ? 0x101010 : Bgr(m[7]), "ptr"), before := DllCall("SelectObject", "ptr", dc, "ptr", pen, "ptr")
            if m[1] = "box" or m[1] = "animal" {
                DllCall("Rectangle", "ptr", dc, "int", px, "int", py, "int", px + a, "int", py + b)
                Grow(px - thick, py - thick, px + a + thick, py + b + thick)
            } else if m[1] = "ring" {
                DllCall("Ellipse", "ptr", dc, "int", px - a, "int", py - a, "int", px + a, "int", py + a)
                Grow(px - a - thick, py - a - thick, px + a + thick, py + a + thick), tx := px - a, ty := py - a
            } else {
                DllCall("MoveToEx", "ptr", dc, "int", px, "int", py, "ptr", 0), DllCall("LineTo", "ptr", dc, "int", a, "int", b)
                Grow(Min(px, a) - thick, Min(py, b) - thick, Max(px, a) + thick, Max(py, b) + thick)
            }
            DllCall("SelectObject", "ptr", dc, "ptr", before), DllCall("DeleteObject", "ptr", pen)
        }
        if m[6] = ""
            return
        text := " " m[6] " ", size := Buffer(8)
        DllCall("GetTextExtentPoint32", "ptr", dc, "str", text, "int", StrLen(text), "ptr", size)
        tw := NumGet(size, 0, "int"), th := NumGet(size, 4, "int")
        if m[1] = "animal"    ; under it, as the label of the game is above it
            ty += b + thick
        else
            ty -= th + thick
        tx := Max(0, Min(w - tw, tx)), ty := Max(0, Min(h - th, ty))
        ; not on top of another text
        for u in used
            if tx < u[3] and tx + tw > u[1] and ty < u[4] and ty + th > u[2]
                ty := Min(h - th, u[4] + 1)
        used.Push([tx, ty, tx + tw, ty + th])
        DllCall("SetBkColor", "ptr", dc, "uint", 0x1C1817), DllCall("SetTextColor", "ptr", dc, "uint", Bgr(m[7]))
        DllCall("TextOut", "ptr", dc, "int", tx, "int", ty, "str", text, "int", StrLen(text))
        Grow(tx, ty, tx + tw, ty + th)
    }

    ; m[2] = its left side, m[3] = its bottom
    DrawPanel(m) {
        lines := [], size := Buffer(8), wide := Round(h * 0.2), high := 0, pad := Round(h * 0.009)
        loop parse m[6], "`n" {
            at := InStr(A_LoopField, "|"), head := SubStr(A_LoopField, 1, at - 1), isBig := SubStr(head, 1, 1) = "#"
            q := { text: SubStr(A_LoopField, at + 1), font: isBig ? big : font, color: Integer(LTrim(head, "#")), y: high }
            DllCall("SelectObject", "ptr", dc, "ptr", q.font)
            DllCall("GetTextExtentPoint32", "ptr", dc, "str", q.text, "int", StrLen(q.text), "ptr", size)
            wide := Max(wide, NumGet(size, 0, "int")), high += NumGet(size, 4, "int"), lines.Push(q)
        }
        l := m[2], r := l + wide + pad * 2, top := m[3] - high - pad * 2
        rect := Buffer(16), NumPut("int", l, "int", top, "int", r, "int", m[3], rect)
        brush := DllCall("CreateSolidBrush", "uint", 0x1C1817, "ptr")
        DllCall("FillRect", "ptr", dc, "ptr", rect, "ptr", brush), DllCall("DeleteObject", "ptr", brush)
        DllCall("SetBkColor", "ptr", dc, "uint", 0x1C1817)
        for q in lines {
            DllCall("SelectObject", "ptr", dc, "ptr", q.font), DllCall("SetTextColor", "ptr", dc, "uint", Bgr(q.color))
            DllCall("TextOut", "ptr", dc, "int", l + pad, "int", top + pad + q.y, "str", q.text, "int", StrLen(q.text))
        }
        DllCall("SelectObject", "ptr", dc, "ptr", font)
        used.Push([l, top, r, m[3]]), Grow(l, top, r, m[3])
    }
}

; ---------- EQUIP BEST ----------
; Opens My Animals with the paw button, clicks EQUIP BEST and closes it with the red
; arrow. There are SELL buttons in that window, so every click is checked first.
; Before selling it clicks twice, in case the game missed the first click.
EquipBest(id, twice := false) {
    Say("Equipping the best animals...")
    panel := 0
    loop 3 {
        shot := Look(id)
        if ScreenKind(shot) != "home"
            return false
        if panel := WaitForPanel(id, 200)
            break
        if !(paw := PawButton(shot)) {
            Pause2(500, id)
            continue
        }
        ClickAt(shot, SideX(shot, 2504), SideY(shot, paw))
        if panel := WaitForPanel(id, 2500)
            break
    }
    if !panel {
        Say("Could not open My Animals")
        return false
    }
    done := false
    loop 5 {
        shot := Look(id)
        if (panel := FindPanel(shot)) and EquipButton(shot, panel) {
            clicked := ClickAt(shot, panel.x + 347, panel.y + 1022)
            Pause2(900, id)
            ; a click that never happened must not count, as selling can come right after this
            if !clicked
                continue
            if twice {
                twice := false
                continue
            }
            done := true
            break
        }
        Pause2(250, id)
    }
    if !done
        Say("Could not see the EQUIP BEST button")
    loop 4 {
        shot := Look(id)
        if !(panel := FindPanel(shot))
            break
        if ArrowButton(shot, panel)
            ClickAt(shot, panel.x - 60, panel.y + 550)
        Pause2(800, id)
    }
    if done
        Say("Best animals equipped")
    return done
}

; Never walk away while My Animals is still open
CloseAnimals(id) {
    loop 4 {
        shot := Look(id)
        if ScreenKind(shot) != "home" or !(panel := FindPanel(shot))
            return
        if ArrowButton(shot, panel)
            ClickAt(shot, panel.x - 60, panel.y + 550)
        Pause2(800, id)
    }
}

; Waits until the window has stopped sliding. Returns its place or 0
WaitForPanel(id, ms) {
    start := A_TickCount, last := 0
    loop {
        now := FindPanel(Look(id))
        if now and last and Abs(now.x - last.x) < 3 and Abs(now.y - last.y) < 3
            return now
        last := now
        if A_TickCount - start > ms and !now
            return 0
        if A_TickCount - start > ms + 1500
            return 0
        Pause2(100, id)
    }
}

; The orange button with the blue paw. Returns how high its middle is, or 0
; It is lower when the game shows the button of a pass above it
PawButton(shot) {
    for middle in [667, 721] {
        blue := 0, orange := 0
        loop 9 {
            y := middle - 31 + A_Index * 6
            loop 9 {
                c := At(shot, SideX(shot, 2474 + A_Index * 6), SideY(shot, y)), r := (c >> 16) & 255, g := (c >> 8) & 255, b := c & 255
                if b > 200 and r < 110 and g > 90
                    blue += 1
                else if r > 200 and g > 100 and g < 240 and b < 110
                    orange += 1
            }
        }
        if blue >= 18 and orange >= 8 {
            Esp("paw", 700, [["box", SideX(shot, 2464), SideY(shot, middle - 40), 80 * 2560 / shot.w, 80 * 1369 / shot.h, "My Animals", 0x47E557]])
            return middle
        }
    }
    return 0
}

; The left top corner of the yellow "My Animals" bar, in a 2560 x 1369 picture. Or 0
; The player list can cover the right side of the bar, so it tries a few places
FindPanel(shot) {
    static usual := 0
    for x in [2400, 2200, 1882]
        if panel := PanelAt(shot, x)
            return EspPanel(usual := panel)
    ; covered completely: is the green button there, where it was before?
    if usual and EquipButton(shot, usual)
        return EspPanel(usual)
    return 0
}

PanelAt(shot, x) {
    ; the bar goes from yellow at the top to orange at the bottom, over about 125 pixels
    y := 20, top := 0
    while y < 420 {
        if IsBar(At(shot, x, y)) {
            n := 0
            while IsBar(At(shot, x, y + n)) and n < 200
                n += 2
            if n >= 95 and n <= 150 {
                top := y
                break
            }
            y += n
        }
        y += 2
    }
    if !top
        return 0
    ; to the left along two rows under the title, until the black border
    left := 0
    for down in [104, 112] {
        misses := 0, px := x, edge := x
        while px > 1500 {
            if IsBar(At(shot, px, top + down))
                edge := px, misses := 0
            else if (misses += 1) >= 5 {
                if !(more := PastLetter(shot, edge, top, down))
                    break
                px := edge := more, misses := 0
            }
            px -= 1
        }
        left := Max(left, edge)
    }
    if left < 1600 or left > 2050
        return 0
    return { x: left - 5, y: top - 6 }
}

; A letter that hangs down, like the y in "My Animals", leaves a hole in the bar. Returns where the bar
; goes on after it, or 0 at the black border: there the bar is gone above the letters too
PastLetter(shot, edge, top, down) {
    run := 0
    loop 57 {
        px := edge - A_Index
        if !IsBar(At(shot, px, top + 14))
            return 0
        run := IsBar(At(shot, px, top + down)) ? run + 1 : 0
        if run >= 12
            return px
        ; the hole itself is no wider than 45
        if A_Index - run > 45
            return 0
    }
    return 0
}

IsBar(c) => ((c >> 16) & 255) > 225 and ((c >> 8) & 255) > 155 and ((c >> 8) & 255) < 245 and (c & 255) < 120

; Is the green button with EQUIP BEST really where it should be?
EquipButton(shot, panel) {
    for dx in [60, 600]
        for dy in [990, 1022, 1055] {
            c := At(shot, panel.x + dx, panel.y + dy)
            if ((c >> 8) & 255) < 220 or ((c >> 16) & 255) > 190 or (c & 255) > 130
                return false
        }
    for size in [1, 2] {
        text := RegExReplace(StrUpper(ReadPart(shot, panel.x + 110, panel.y + 980, 470, 85, size, WhiteHard)), "[^A-Z]")
        if WordDistance(text, "EQUIPBEST") <= 2 {
            Esp("button", 700, [["box", panel.x + 50, panel.y + 975, 595, 95, "Equip best button", 0x47E557]])
            return true
        }
    }
    return false
}

; Is the red arrow really there? It is square, the SELL buttons are twice as wide
ArrowButton(shot, panel) {
    x := panel.x - 60, y := panel.y + 550, red := 0
    for p in [[-34, -30], [34, -30], [-34, 30], [34, 30], [-38, 0], [-20, -34], [20, 36]]
        if IsRed(At(shot, x + p[1], y + p[2]))
            red += 1
    wide := IsRed(At(shot, x - 75, y)) or IsRed(At(shot, x + 75, y))
    return red >= 6 and !wide
}

IsRed(c) => ((c >> 16) & 255) > 225 and ((c >> 8) & 255) < 165 and Abs(((c >> 8) & 255) - (c & 255)) < 32

; ---------- SELL ----------
; Walks to the sell stand, clicks SELL ALL and SURE?, and closes the window.
; Only called right after the best animals were equipped.
SellAnimals(id) {
    Say("Walking to the sell stand...")
    if !WalkToSell(id) {
        if ScreenKind(shot := Look(id)) = "home" {
            Say("Could not open the sell window")
            DirCreate A_ScriptDir "\shots"
            SaveJpeg(shot, A_ScriptDir "\shots\sell.jpg")
        }
        return false
    }
    sold := false, clicked := false, missed := 0
    loop 14 {
        shot := Look(id)
        if !(win := FindSellWindow(shot)) {
            ; one bad look does not mean that the window is gone
            if (missed += 1) >= 5
                break
            Pause2(150, id)
            continue
        }
        missed := 0
        button := SellButton(shot, win)
        if button = "empty" {
            sold := true
            Say(clicked ? "Sold all animals in the backpack" : "The backpack is empty, nothing to sell")
            break
        }
        if button = "sure" or (button = "sell" and SaysSellAll(shot, win)) {
            clicked := clicked or button = "sure"
            ClickAt(shot, win.x + 816 * win.k, win.y + 240 * win.ky)
            start := A_TickCount
            loop {
                Pause2(80, id)
                shot := Look(id), now := FindSellWindow(shot)
            } until !now or !(SellButton(shot, now) = button) or A_TickCount - start > 2000
        }
        Pause2(150, id)
    }
    if !sold {
        Say("Could not sell the animals")
        DirCreate A_ScriptDir "\shots"
        SaveJpeg(shot, A_ScriptDir "\shots\sell.jpg")
    }
    loop 4 {
        shot := Look(id)
        if !(win := FindSellWindow(shot))
            break
        ClickAt(shot, win.x + 1028 * win.k, win.y + 64 * win.ky)
        Pause2(700, id)
    }
    LeaveStand(id)
    return sold
}

; The roof of the stand blocks the camera while you are next to it, so nothing can be seen
; from above. Walks away from the stand until the orange line is in the picture again
LeaveStand(id) {
    start := A_TickCount, clear := 0
    HoldKeys(KeysToward(standAway[1], standAway[2]))
    try {
        loop {
            Pause2(60, id)
            shot := Look(id)
            if ScreenKind(shot) != "home"
                return
            clear := FindLine(shot) ? clear + 1 : 0
        } until (clear >= 2 and A_TickCount - start > 500) or A_TickCount - start > 1800
    } finally
        HoldKeys("")
    if !clear
        LogRun("Still cannot see the line after leaving the stand")
}

; Walks to the dashed box in front of the sell stand until the window opens
WalkToSell(id) {
    ; where to look when the window stays closed, in cells next to the box. Also steps out and in again
    static around := [[0, 0], [2.5, 0], [-2.5, 0], [0, -2.5], [0, 2], [0, -8], [0, 0], [5, -1], [-5, -1], [8, -1]]
    if WaitForSellWindow(id, 0)
        return true
    return WalkToSpot(id, SellSpot, around, FindSellWindow, (ms) => WaitForSellWindow(id, ms))
}

; Walks to a place found from the line, jumping and going around what is in the way, and then tries the
; places around it. spot(shot, line, &length) gives the place, seen(shot) tells that you are there,
; arrived(ms) waits that long for it
WalkToSpot(id, spot, around, seen, arrived) {
    global standAway
    line := LookDown(id)
    if !IsObject(line)
        return false
    start := A_TickCount, lostAt := 0, best := 1e9, bestAt := start, detour := 0, try_ := 1, length := 0
    try {
        loop {
            ; checked first, as some ways around this loop never get further down
            if A_TickCount - start > 35000
                return false
            shot := Look(id)
            if seen(shot) {
                HoldKeys("")
                if arrived(1000)
                    return true
                continue
            }
            if ScreenKind(shot) != "home"
                return false
            if AtRange(shot) {
                HoldKeys("")
                LeaveRange(id)
                continue
            }
            if !(line := FindLine(shot)) {
                lostAt := lostAt ? lostAt : A_TickCount
                if A_TickCount - Max(lostAt, popupAt) > LineLost
                    return false
                Pause2(10, id)
                continue
            }
            lostAt := 0
            if !(goal := spot(shot, line, &length)) {
                ; not sure yet where it is, so stand still and look again
                bestAt := A_TickCount
                Pause2(10, id)
                continue
            }
            if goal.HasOwnProp("away")
                standAway := goal.away
            ; everything is smaller when the camera is further away. The line is 50 cells long at the usual distance
            zoomed := Min(1, length / 50)
            dx := goal.x + around[try_][1] * zoomed - 64, dy := goal.y + around[try_][2] * zoomed - 33.5, away := Sqrt(dx * dx + dy * dy)
            if away < Max(0.8, 1.4 * zoomed) {
                HoldKeys("")
                if arrived(900)
                    return true
                if (try_ += 1) > around.Length
                    return false
                best := 1e9, bestAt := A_TickCount
                continue
            }
            if away < best - 0.7
                best := away, bestAt := A_TickCount
            if A_TickCount - Max(bestAt, popupAt) > 900 {
                ; something is in the way: jump, then try around it on either side
                detour += 1
                Say(detour = 1 ? "Stuck, jumping" : "Stuck, going around")
                Send "{Space down}"
                if detour > 1
                    HoldKeys(KeysToward(dx, dy, Mod(detour, 2) ? 2 : 6))
                Pause2(detour = 1 ? 150 : 500 + 200 * Min(4, detour), id)
                Send "{Space up}"
                best := 1e9, bestAt := A_TickCount
                continue
            }
            HoldKeys(KeysToward(dx, dy))
            Pause2(10, id)
        }
    } finally {
        HoldKeys("")
        Send "{Space up}"
    }
}

; The keys that walk this way on the screen. turn = eighths of a circle to the right of it
KeysToward(x, y, turn := 0) {
    static keysFor := [["d"], ["d", "s"], ["s"], ["s", "a"], ["a"], ["a", "w"], ["w"], ["w", "d"]]
    return keysFor[Mod(Direction8(x, y) - 1 + turn, 8) + 1]
}

; 1 = right, 2 = right and down, 3 = down, and so on around
Direction8(x, y) => Mod(Round(DllCall("msvcrt\atan2", "double", y, "double", x, "cdecl double") / 0.7853981634) + 8, 8) + 1

; Holds these walking keys and lets go of the others
HoldKeys(keys) {
    static held := ""
    names := ""
    if keys
        for k in keys
            names .= k
    loop parse "wasd"
        if InStr(held, A_LoopField) and !InStr(names, A_LoopField)
            Send "{" A_LoopField " up}"
    loop parse names
        if !InStr(held, A_LoopField)
            Send "{" A_LoopField " down}"
    held := names
}

; Where the dashed box of the sell stand is, in cells. Seen from the plots the stand is always
; past the left end of the line, so that end and the length of the line give the place.
; length keeps the longest length seen, as part of the line leaves the picture on the way.
SellSpot(shot, line, &length) {
    f := LineSides(shot, line, &length)
    x := f.near.x + (f.sx * SellAlong + f.nx * SellAside) * length, y := f.near.y + (f.sy * SellAlong + f.ny * SellAside) * length
    Esp("goal", 500, [["ring", x * 20, y * 20, 40, 0, "Sell stand", 0x47E557]])
    return { x: x, y: y, end: f.near, away: [f.nx, f.ny] }
}

; The end of the line toward the sell stand (near), which way goes on to it (s) and which way goes from
; the line to your side of it (n). length keeps the longest length seen
LineSides(shot, line, &length) {
    ends := TraceLine(shot, line), a := ends[1], b := ends[2]
    ; an animal hides a part of it, and FindLine worked out where it ends
    if Sqrt((b.x - a.x) ** 2 + (b.y - a.y) ** 2) < line.to - line.from - 2.5 {
        a := { x: line.x + 0.5 + line.from * line.ux, y: line.y + 0.5 + line.from * line.uy }
        b := { x: line.x + 0.5 + line.to * line.ux, y: line.y + 0.5 + line.to * line.uy }
    }
    long := Max(1, Sqrt((b.x - a.x) ** 2 + (b.y - a.y) ** 2)), length := Max(length, long)
    ux := (b.x - a.x) / long, uy := (b.y - a.y) / long
    ; from the line to your side of it
    nx := uy, ny := -ux
    if (64 - a.x) * nx + (33.5 - a.y) * ny < 0
        nx := -nx, ny := -ny
    ; along the line to the stand
    sx := -ny, sy := nx
    near := (b.x - a.x) * sx + (b.y - a.y) * sy > 0 ? b : a
    return { near: near, sx: sx, sy: sy, nx: nx, ny: ny }
}

; Follows the orange line from its middle to both ends
TraceLine(shot, line) {
    cell := shot.w / 128, rows := shot.h / cell, ends := []
    for way in [-1, 1] {
        x := line.x + 0.5, y := line.y + 0.5, end := { x: x, y: y }, gap := 0
        loop 300 {
            x += way * line.ux * 0.5, y += way * line.uy * 0.5
            if x < 0.5 or x > 127.5 or y < 0.5 or y > rows - 0.5
                break
            n := 0, sum := 0
            loop 13 {
                off := (A_Index - 7) * 0.5
                if IsLine(Pixel(shot.bits, shot.w, shot.h, (x - line.uy * off) * cell, (y + line.ux * off) * cell))
                    n += 1, sum += off
            }
            if n >= 4 {
                move := Max(-0.2, Min(0.2, sum / n))
                x -= line.uy * move, y += line.ux * move, end := { x: x, y: y }, gap := 0
            } else if (gap += 0.5) > 5
                break
        }
        ends.Push(end)
    }
    return ends
}

IsLine(c) => ((c >> 16) & 255) > 210 and ((c >> 16) & 255) - ((c >> 8) & 255) >= 8 and ((c >> 16) & 255) - (c & 255) > 80 and ((c >> 8) & 255) > 110

; Waits until the sell window is open and stands still. Returns its place or 0
WaitForSellWindow(id, ms) {
    start := A_TickCount, last := 0
    loop {
        now := FindSellWindow(Look(id))
        if now and last and Abs(now.x - last.x) < 3 and Abs(now.y - last.y) < 3 and Abs(now.k - last.k) < 0.01
            return now
        last := now
        if A_TickCount - start > ms + (now ? 1500 : 0)
            return 0
        Pause2(80, id)
    }
}

; The red "Sell Animals" bar: its left top corner in a 2560 x 1369 picture and its size. Or 0
; The window is always in the middle of the screen, so the bar is measured from its middle outward
; to the black border. Pink animals right next to the window must not count as part of it.
FindSellWindow(shot) {
    y := 40
    while y < 900 {
        if IsSellBar(At(shot, 1290, y)) {
            top := SellBarEnd(shot, 1290, y, 0, -1), bottom := SellBarEnd(shot, 1290, y, 0, 1)
            if bottom - top >= 70 and bottom - top <= 190 and win := SellWindowAt(shot, top, bottom) {
                Esp("window", 700, [["box", win.x, win.y, 2560 - win.x * 2, 128 * win.k, "Sell window", 0x4DD2FF]])
                return win
            }
            y := Max(y, bottom)
        }
        y += 12
    }
    return 0
}

SellWindowAt(shot, top, bottom) {
    ; along a row under the title
    y := bottom - 5, left := SellBarEnd(shot, 1290, y, -1, 0)
    ; the shadow of the orange X is in the way on the right, so start next to where the end should be
    right := SellBarEnd(shot, 2550 - left, y, 1, 0)
    if Abs(right + left - 2560) > 8
        return 0
    if right - left < 700 or right - left > 1500
        return 0
    k := (right - left) / 1096, ky := HeightScale(shot, k)
    ; the orange X must be there too
    orange := 0
    for p in [[-38, 0], [38, 0], [-34, -24], [34, -24], [0, -38], [0, 38]] {
        c := At(shot, left + (1028 + p[1]) * k, top + (64 + p[2]) * ky)
        if ((c >> 16) & 255) > 200 and ((c >> 8) & 255) > 50 and (c & 255) < 75
            orange += 1
    }
    ; and the black edge right under the bar
    black := 0
    loop 8 {
        x := left + A_Index * 120 * k
        loop 8
            if Brightest(At(shot, x, top + (121 + A_Index) * ky)) < 60 {
                black += 1
                break
            }
    }
    return orange >= 4 and black >= 7 ? { x: left, y: top, k: k, ky: ky } : 0
}

IsSellBar(c) => ((c >> 16) & 255) > 195 and ((c >> 8) & 255) > 45 and ((c >> 8) & 255) < 165 and Abs(((c >> 8) & 255) - (c & 255)) < 32 and ((c >> 16) & 255) - ((c >> 8) & 255) > 85

; How far the bar goes this way. The dots on it make gaps of a few pixels, the black border is wider
SellBarEnd(shot, x, y, dx, dy) {
    edge := dx ? x : y, misses := 0
    while misses < 4 and x > 300 and x < 2300 and y > 20 and y < 1100 {
        x += dx, y += dy
        if IsSellBar(At(shot, x, y))
            edge := dx ? x : y, misses := 0
        else
            misses += 1
    }
    return edge
}

; What the big button says, going by its color: "sell" (green), "sure" (yellow), "empty" (gray) or ""
SellButton(shot, win) {
    green := 0, yellow := 0, gray := 0
    for dx in [609, 1024]
        for dy in [205, 240, 275] {
            c := At(shot, win.x + dx * win.k, win.y + dy * win.ky), r := (c >> 16) & 255, g := (c >> 8) & 255, b := c & 255
            if g > 215 and g - r > 45 and b < 150
                green += 1
            else if r > 225 and g > 120 and b < 90
                yellow += 1
            else if Abs(r - g) < 22 and Abs(g - b) < 26 and r > 90 and r < 215
                gray += 1
        }
    says := green >= 5 ? "sell" : yellow >= 5 ? "sure" : gray >= 5 ? "empty" : ""
    if says != ""
        Esp("button", 700, [["box", win.x + 596 * win.k, win.y + 192 * win.ky, 440 * win.k, 96 * win.k, "Button: " says, 0x47E557]])
    return says
}

SaysSellAll(shot, win) {
    for size in [1, 2] {
        text := RegExReplace(StrUpper(ReadPart(shot, win.x + 625 * win.k, win.y + 195 * win.ky, 385 * win.k, 90 * win.k, size, WhiteHard)), "[^A-Z]")
        if InStr(text, "SELL") or WordDistance(SubStr(text, 1, 7), "SELLALL") <= 2
            return true
    }
    return false
}

; Saves the exact picture of a number that could not be read, to find out why
SaveRangePart(shot) {
    w := 300, h := 100
    data := Buffer(54 + w * h * 4, 0)
    NumPut("ushort", 0x4D42, "uint", data.Size, "uint", 0, "uint", 54, data)
    NumPut("uint", 40, "int", w, "int", -h, "ushort", 1, "ushort", 32, data, 14)
    loop h
        DllCall("RtlMoveMemory", "ptr", data.Ptr + 54 + (A_Index - 1) * w * 4, "ptr", shot.bits + (shot.h - h + A_Index - 1) * shot.w * 4, "uptr", w * 4)
    DirCreate A_ScriptDir "\shots"
    try {
        f := FileOpen(A_ScriptDir "\shots\range.bmp", "w")
        f.RawWrite(data), f.Close()
    }
}

; ---------- INDEX HUNT ----------
; Places in the index window are measured from the left top corner of its blue bar, at size 1.
; The list shows one zone below the other, always 490 apart: a card with its name, two rows
; of four animals, and a bar that shows how many you have.

; Opens the index, claims finished rewards and picks the first zone that is not finished
ReadIndex(id) {
    global indexZone, indexNeed, indexCheck, indexShots
    Say("Reading your animal index...")
    if !(win := OpenIndex(id))
        throw HuntStop("Could not open the animal index")
    ; the same number of animals as when it was read means nothing new, so the list it made then still counts. Not
    ; when many shots gave nothing new, in case that list is wrong
    loop 6 {
        ; it cannot be read while the window still opens
        if count := UnlockedCount(lastShot, win)
            break
        Pause2(50, id), Look(id)
    }
    if count and indexShots < 8 and SameIndex(count) {
        CloseIndex(id)
        indexCheck := false
        ShowIndex()
        Say("Index: nothing new, " Zones[indexZone].name " is still missing " JoinNames(indexNeed))
        return
    }
    ; it bounces a bit while it opens, so measure it again now that it stands still
    Pause2(60, id)
    win := FindIndex(Look(id)) || win
    if OnMysteryTab(lastShot, win) {
        ; it opens where you left it
        ClickAt(lastShot, win.x + 197 * win.k, win.y + 200 * win.ky)
        Pause2(600, id)
    }
    if !indexDone.Count
        SkipClaimed(id, win)
    goal := 1, last := 0, target := 0, need := [], unknown := "", misses := 0
    loop {
        ; finished zones stay finished, so later on it goes straight past them
        while indexDone.Has(goal)
            goal += 1
        if goal > Zones.Length
            break
        tall := IndexNames(goal).Length > 8, row := 0
        if tall ? !(row := IndexTallRow(id, win, &top, goal)) : !(top := IndexGoTo(id, win, goal)) {
            LogRun("Index: could not find " Zones[goal].name)
            unknown .= (unknown = "" ? "" : ", ") Zones[goal].name, goal += 1
            if (misses += 1) >= 3
                break
            continue
        }
        misses := 0, last := goal, row := row ? row : IndexRow(Look(id), win, top, goal)
        LogRun("Index: " Zones[goal].name " " row.have "/" row.all (row.need.Length ? ", missing " JoinNames(row.need) : ""))
        if row.need.Length {
            target := goal, need := row.need
            break
        }
        indexDone[goal] := true
        ClaimReward(id, win, top, goal)
    }
    if !target and (last or indexDone.Count) and name := IndexNewZone(id, win)
        unknown .= (unknown = "" ? "" : ", ") name
    CloseIndex(id)
    if !target {
        if !last and !indexDone.Count
            throw HuntStop("Could not read the animal index")
        throw HuntEnd("Your index is finished" (unknown = "" ? "" : ", except what I don't know yet: " unknown))
    }
    indexZone := target, indexNeed := need, indexCheck := false, indexShots := 0
    IniWrite count ? count "|" Zones[target].name "|" JoinNames(need) : "", SettingsFile, "Index", "Seen"
    ShowIndex()
    Say("Index: " Zones[target].name ", still missing " JoinNames(need))
}

; Zones claimed in an earlier run don't need another look. But if the zone it sees first should be
; finished and is not, this is another account, so then it forgets them
; Takes over the zone and the missing animals from the last time it read the index, if the number is still the same
SameIndex(count) {
    global indexZone, indexNeed
    seen9 := StrSplit(IniRead(SettingsFile, "Index", "Seen", ""), "|")
    if seen9.Length != 3 or seen9[1] != count
        return false
    place := 0, need := []
    for i, z in Zones
        if z.name = seen9[2]
            place := i
    if !place
        return false
    for name in IndexNames(place)
        if InStr(", " seen9[3] ", ", ", " name ", ")
            need.Push(name)
    if !need.Length or need.Length != StrSplit(seen9[3], ", ").Length
        return false
    indexZone := place, indexNeed := need
    return true
}

SkipClaimed(id, win) {
    for name in StrSplit(IniRead(SettingsFile, "Index", "Claimed", ""), "|")
        for i, z in Zones
            if z.name = name
                indexDone[i] := true
    if !indexDone.Count
        return
    top := IndexTop(id, win), here := ZoneByName(IndexTitle(lastShot, win, top))
    if here and indexDone.Has(here) and top >= 246 and top <= 385 and IndexBarFill(lastShot, win, top) < 67 {
        LogRun("Index: " Zones[here].name " is not finished on this account, so checking every zone")
        indexDone.Clear(), IniWrite("", SettingsFile, "Index", "Claimed")
    }
}

; Scrolls straight to a zone. The names in the list tell where it is now, so it knows how far to
; go and which way. Returns where the zone starts, or 0 if it cannot get there
IndexGoTo(id, win, goal) {
    static pitch := 490, wheel := 100    ; one step of the mouse wheel, corrected while scrolling
    before := 0, steps := 0, still := 0, down := true, stood := -1
    loop 16 {
        top := IndexTop(id, win), here := ZoneByName(IndexTitle(lastShot, win, top))
        ; the name of the upper zone may be under the edge. Then use the one below it
        if !here and top < 260 and here := ZoneByName(IndexTitle(lastShot, win, top + pitch))
            top += pitch
        ; the name can't be read, but it knows where it was and how far it scrolled
        if !here and before and steps and steps <= 8 {
            guess := (before + (down ? 1 : -1) * steps * wheel + top) / pitch
            if Abs(guess - Round(guess)) < 0.2 and Zones.Has(Round(guess)) {
                here := Round(guess)
                LogRun("Index: could not read the name, by the scrolling it is " Zones[here].name)
            }
        }
        if here = goal and top >= 246 and top <= 385
            return top
        place := here ? here * pitch - top : 0
        if here and before and steps {
            moved := Abs(place - before)
            still := moved < 4 ? still + 1 : 0
            if steps >= 3 and moved / steps > 60 and moved / steps < 170
                wheel := moved / steps
            ; at the end of the list
            if still >= 2
                return here = goal and top >= 200 and top <= 440 ? top : 0
        }
        before := place
        if here {
            far := (goal - here) * pitch + top - 316
            down := far > 0, steps := Max(1, Round(Abs(far) / wheel))
        } else {
            ; a zone it does not know: one zone further, or back when the list ends here
            down := top = stood ? !down : down, steps := Round(pitch / wheel)
        }
        stood := here ? -1 : top
        IndexScroll(id, win, down, steps)
    }
    return 0
}

; The name of a zone after the last known one, or ""
IndexNewZone(id, win) {
    ; a zone with three rows was read at the very end of the list, so nothing comes after it
    if IndexNames(Zones.Length).Length > 8 or !IndexGoTo(id, win, Zones.Length)
        return ""
    IndexScroll(id, win, true, 4)
    top := IndexTop(id, win)
    for y in [top, top + 490] {
        text := IndexTitle(lastShot, win, y)
        if StrLen(text) >= 4 and !ZoneByName(text)
            return text
    }
    return ""
}

JoinNames(list) {
    text := ""
    for name in list
        text .= (text = "" ? "" : ", ") name
    return text
}

ShowIndex() {
    if indexZone
        indexInfo.Text := Zones[indexZone].name ": " (indexNeed.Length ? indexNeed.Length " missing`n" JoinNames(indexNeed) : "finished")
}

; Crosses off what was just caught. Looks in the index again when the name could not be read,
; when nothing is missing any more, and now and then to be sure
IndexCaught() {
    global indexCheck
    for i, name in indexNeed
        if name = caught {
            indexNeed.RemoveAt(i)
            Say("New in your index: " name (indexNeed.Length ? "`nStill missing: " JoinNames(indexNeed) : "`n" Zones[indexZone].name " is finished"))
            ShowIndex()
            break
        }
    LogRun("Caught: " (caught = "" ? "could not read the name" : caught))
    LearnColors()
    if caught = "" or !indexNeed.Length or indexShots >= 8
        indexCheck := true
}

; The colors under a label, as one list like in animals.txt
MeanColors(shot, label) {
    a := SceneColors(shot, label, 45, 80), b := SceneColors(shot, label, 70, 130), sum := 0
    for i, v in a
        a[i] += b[i], sum += a[i] ** 2
    for i, v in a
        a[i] := sum ? v / Sqrt(sum) : 0
    return a
}

; After a catch it knows for sure what it shot, so it remembers how that animal really looks in the
; scope. Then it doesn't take the next one for another animal
LearnColors() {
    global shotColors
    shown := shotColors, shotColors := 0
    if !shown or caught = ""
        return
    best := 0, count := 0, known := 0
    for a in Animals
        if a.name = caught {
            known := a, count += 1, sum := 0
            for i, v in shown.colors
                sum += v * a.colors[i]
            best := Max(best, sum)
        }
    ; not when it looks the same already, or when it was hidden behind a tree
    if !known or known.rank != shown.rank or best > 0.96 or (best < 0.47 and !NoLooks.Has(caught)) or count >= 8
        return
    RealLooks[known.name] := true
    if NoLooks.Has(known.name)
        NoLooks.Delete(known.name)
    Animals.Push({ name: known.name, zone: known.zone, rank: known.rank, income: known.income, colors: shown.colors })
    text := ""
    for v in shown.colors
        text .= (text = "" ? "" : ",") Round(v * 999)
    try FileAppend known.name "`t" Zones[known.zone].name "`t" Zones[known.zone].range "`t" known.rank "`t" known.income "`tscope`t" text "`n", A_ScriptDir "\learned.txt", "UTF-8-RAW"
    LogRun("Learned how a " known.name " looks")
}

; The big name at the end of a catch, or "". Special ones have a word in front, like SILVER MOOSE,
; and letters that shine from white to gray, so it also reads the black outlines
ReadCatchName(shot) {
    for ink in [WhiteHard, WhiteSoft, DarkInk]
        for size in [1, 2]
            if name := NameAtEnd(RegExReplace(StrUpper(ReadPart(shot, 780, 225, 1000, 90, size, ink)), "[^A-Z]"))
                return name
    return ""
}

; The longest animal name these letters end with, allowing a misread letter in longer names
NameAtEnd(text) {
    best := "", most := 0
    for a in Animals {
        name := RegExReplace(StrUpper(a.name), "[^A-Z]"), long := StrLen(name)
        if StrLen(text) < long - 1
            continue
        d := WordDistance(SubStr(text, -long), name)
        if d <= (long > 7 ? 2 : long > 4 ? 1 : 0) and long - 3 * d > most
            most := long - 3 * d, best := a.name
    }
    return best
}

; ---- the index window ----
OpenIndex(id) {
    loop 4 {
        if win := WaitForIndex(id, A_Index = 1 ? 0 : 200)
            return win
        shot := Look(id)
        if ScreenKind(shot) != "home"
            return 0
        if !IndexButton(shot) {
            Pause2(500, id)
            continue
        }
        ClickAt(shot, SideX(shot, 66), SideY(shot, 735))
        if win := WaitForIndex(id, 2500)
            return win
    }
    return 0
}

CloseIndex(id) {
    loop 5 {
        shot := Look(id)
        if !(win := FindIndex(shot))
            return true
        ClickAt(shot, win.x + 1454 * win.k, win.y + 64 * win.ky)
        start := A_TickCount
        loop
            Pause2(60, id)
        until !FindIndex(Look(id)) or A_TickCount - start > 900
        Pause2(150, id)
    }
    return false
}

; Waits until the window has stopped moving. Returns its place or 0
WaitForIndex(id, ms) {
    start := A_TickCount, last := 0
    loop {
        now := FindIndex(Look(id))
        if now and last and Abs(now.x - last.x) < 3 and Abs(now.y - last.y) < 3 and Abs(now.k - last.k) < 0.01
            return now
        last := now
        if A_TickCount - start > ms + (now ? 1500 : 0)
            return 0
        Pause2(80, id)
    }
}

; The blue book on the left side of the screen
IndexButton(shot) {
    blue := 0
    loop 8 {
        y := 700 + A_Index * 7
        loop 9 {
            c := At(shot, SideX(shot, 20 + A_Index * 9), SideY(shot, y))
            if (c & 255) > 170 and ((c >> 16) & 255) < 120 and (c & 255) - ((c >> 16) & 255) > 90
                blue += 1
        }
    }
    if blue >= 25
        Esp("indexButton", 700, [["box", SideX(shot, 24), SideY(shot, 694), 84 * 2560 / shot.w, 84 * 1369 / shot.h, "Index", 0x47E557]])
    return blue >= 25
}

IsIndexBar(c) => (c & 255) > 200 and ((c >> 16) & 255) > 30 and ((c >> 16) & 255) < 118 and ((c >> 8) & 255) > 115 and ((c >> 8) & 255) < 200 and (c & 255) - ((c >> 8) & 255) > 45

; How far the blue bar goes this way. The black border is wider than the gaps in the pattern
IndexBarEnd(shot, x, y, dx, dy) {
    edge := dx ? x : y, misses := 0
    while misses < 6 and x > 100 and x < 2460 and y > 10 and y < 900 {
        x += dx, y += dy
        if IsIndexBar(At(shot, x, y))
            edge := dx ? x : y, misses := 0
        else
            misses += 1
    }
    return edge
}

; The blue "Animal Index" bar: its left top corner in a 2560 x 1369 picture and its size. Or 0
FindIndex(shot) {
    ; messages of the game show in the middle, right over this bar, so it also looks beside them
    for x in [1240, 1720, 1660] {
        y := 40
        while y < 700 {
            if IsIndexBar(At(shot, x, y)) {
                top := IndexBarEnd(shot, x, y, 0, -1), bottom := IndexBarEnd(shot, x, y, 0, 1)
                if bottom - top >= 80 and bottom - top <= 180 and win := IndexAt(shot, top, bottom, x) {
                    Esp("window", 700, [["box", win.x, win.y, 1505 * win.k, 900 * win.k, "Animal Index", 0x4DD2FF]])
                    return win
                }
                y := Max(y, bottom)
            }
            y += 12
        }
    }
    return 0
}

IndexAt(shot, top, bottom, from := 1240) {
    ; the orange X is in the way on the right, except along the upper edge
    left := IndexBarEnd(shot, from = 1240 ? 1240 : 840, bottom - 8, -1, 0), right := IndexBarEnd(shot, from, top + 6, 1, 0)
    if right - left < 900 or right - left > 2100
        return 0
    k := (bottom - top + 1) / 122
    if Abs((right - left) / 1505 - k) > 0.05 * k
        return 0
    k := (right - left) / 1505, ky := HeightScale(shot, k), orange := 0
    for p in [[-42, 0], [42, 0], [-38, -28], [38, -28], [0, -40], [0, 40]] {
        c := At(shot, left + (1454 + p[1]) * k, top + (64 + p[2]) * ky)
        if ((c >> 16) & 255) > 200 and ((c >> 8) & 255) > 25 and (c & 255) < 110
            orange += 1
    }
    return orange >= 4 ? { x: left, y: top, k: k, ky: ky } : 0
}

; A color in the window, at places measured from its corner
; At and ClickAt count heights in 1369ths of the window, widths in 2560ths. For something that keeps
; its shape, like the index, this gives the scale for heights that belongs to the scale for widths
HeightScale(shot, k) => k * (shot.w / 2560) / (shot.h / 1369)

InIndex(shot, win, x, y) => At(shot, win.x + x * win.k, win.y + y * win.ky)

IndexScroll(id, win, down, steps) {
    ; the mouse must be over the list
    if shot := lastShot {
        DllCall("SetCursorPos", "int", Round(shot.x + (win.x + 660 * win.k) * shot.w / 2560), "int", Round(shot.y + (win.y + 530 * win.ky) * shot.h / 1369))
        DllCall("mouse_event", "uint", 1, "int", 1, "int", 0, "uint", 0, "uptr", 0)
        DllCall("mouse_event", "uint", 1, "int", -1, "int", 0, "uint", 0, "uptr", 0)
        Pause2(30, id)
    }
    loop steps {
        Click down ? "WheelDown" : "WheelUp"
        Check(id)
        Sleep 8
    }
    ; the list only starts to move a moment later. After one step it could look like it stands still already
    Pause2(steps <= 3 ? 130 : 60, id)
}

; Where a zone starts in the list, from 160 up to 650, once the list stands still
IndexTop(id, win) {
    start := A_TickCount, last := -999
    loop {
        now := IndexPhase(Look(id), win)
        if now >= 0 and Abs(now - last) < 3
            return now
        last := now
        if A_TickCount - start > 4000
            throw HuntStop(FindIndex(Look(id)) ? "Could not read the list in the index" : "The index closed by itself")
        Pause2(70, id)
    }
}

; Everything repeats every 490, so it looks for the place where all the dark gaps between the
; boxes fit. That works for every zone, also with black boxes and black animals. -1 if nothing fits
IndexPhase(shot, win) {
    static first := 262, last := 806
    dark := []
    y := first
    while y <= last {
        n := 0
        for x in [289, 482, 675, 868] {
            for dx in [14, 164] {
                c := InIndex(shot, win, x + dx, y)
                if Brightest(c) < 62
                    n += 1
            }
        }
        dark.Push(n / 8), y += 2
    }
    best := -1, at := -1
    loop 245 {
        phase := (A_Index - 1) * 2, gap := 0, gaps := 0, box := 0, boxes := 0
        for i, d in dark {
            p := Mod(first + (i - 1) * 2 - phase + 980, 490)
            if (p > 190 and p < 202) or (p > 394 and p < 406) or (p > 466 and p < 487)
                gap += d, gaps += 1
            else if (p > 2 and p < 186) or (p > 206 and p < 390)
                box += d, boxes += 1
        }
        if gaps < 5
            continue
        score := gap / gaps - box / boxes
        if score > best
            best := score, at := phase
    }
    if best < 0.35
        return -1
    return at < 160 ? at + 490 : at
}

; The letters of the zone name on the card
IndexTitle(shot, win, top) {
    ; sometimes one size gives nothing at all, so it has a few ways to try
    found := ""
    for way in [[1, 22, 58, WhiteHard], [2, 22, 58, WhiteHard], [1, 14, 74, WhiteHard], [2, 14, 74, DarkInk], [3, 14, 74, WhiteHard], [2, 22, 58, WhiteSoft], [4, 22, 58, WhiteHard], [2, 14, 74, WhiteHard], [3, 14, 74, DarkInk]] {
        text := RegExReplace(StrUpper(ReadPart(shot, win.x + 52 * win.k, win.y + (top + way[2]) * win.ky, 218 * win.k, way[3] * win.k, way[1], way[4])), "[^A-Z]")
        if ZoneByName(text)
            return text
        if StrLen(text) > StrLen(found)
            found := text
    }
    return found
}

ZoneByName(text) {
    if StrLen(text) < 3
        return 0
    found := 0, off := 99
    for i, z in Zones {
        name := RegExReplace(StrUpper(z.name), "[^A-Z]"), d := WordDistance(text, name)
        if d < off and d <= (StrLen(name) > 5 ? 2 : 1)
            off := d, found := i
    }
    return found
}

; ---- the mystery index ----
; Every zone has one mystery animal, and the Mystery tab shows them in the order of the zones: four
; on a row, rows 204 apart. An animal you don't have is a black shape named ???

; Finds the first mystery animal you still miss. Its area is the one to farm
ReadMystery(id) {
    global indexZone, indexCheck, indexShots, unlocked
    if !(win := OpenIndex(id))
        throw HuntStop("Could not open the animal index")
    ; the same number as last time means nothing new, so there is no need to look at the cards.
    ; Now and then it does, in case the number was misread
    loop 6 {
        ; it cannot be read while the window still opens
        if now := UnlockedCount(lastShot, win)
            break
        Pause2(50, id), Look(id)
    }
    ; it also remembers the number of the last time it ran
    if !unlocked and indexZone
        unlocked := Integer(IniRead(SettingsFile, "Mystery", "Seen", 0) || 0)
    if now and now = unlocked and indexZone and indexShots < 10 {
        LogRun("Mystery index: nothing new, still " now)
        CloseIndex(id)
        indexCheck := false
        return
    }
    unlocked := now
    Say("Reading your mystery index...")
    loop 4 {
        if OnMysteryTab(Look(id), win)
            break
        if A_Index = 4
            throw HuntStop("Could not open the Mystery tab of the index")
        ClickAt(lastShot, win.x + 552 * win.k, win.y + 200 * win.ky)
        start := A_TickCount
        loop
            Pause2(60, id)
        until OnMysteryTab(Look(id), win) or A_TickCount - start > 600
        Pause2(100, id)
    }
    ; it bounces a bit while it opens, so measure it again now that it stands still
    win := FindIndex(Look(id)) || win
    ; the reward can only be put on once you have them all
    if MysteryClaimed(lastShot, win) {
        LogRun("Mystery index: the reward is claimed already")
        CloseIndex(id)
        mysteryInfo.Text := "Finished"
        throw HuntEnd("Your mystery index is finished")
    }
    IndexScroll(id, win, false, 14)
    Pause2(120, id)
    ; top = where the first row is. It is above the window once scrolled down
    row := MysteryTop(id, win), top := row > 160 ? row : row + 204, goal := 1, still := 0, target := 0
    loop 30 {
        while goal <= Zones.Length {
            y := top + (goal - 1) // 4 * 204
            if y < 258 or y > 668
                break
            if MysteryMissing(id, win, 289 + Mod(goal - 1, 4) * 193, y, Zones[goal].name) {
                ; if the list still moved, it looked at the wrong place. Then once more from where it is now
                now := MysteryTop(id, win), moved := Mod(row - now + 408, 204)
                if moved > 196
                    moved -= 204
                if Abs(moved) > 4 {
                    top -= moved, row := now
                    continue
                }
                target := goal
                break 2
            }
            goal += 1
        }
        if goal > Zones.Length
            break
        ; one step moves less than a row, so where the rows are now tells how far it went
        IndexScroll(id, win, true, 1)
        now := MysteryTop(id, win), moved := Mod(row - now + 408, 204)
        if moved > 196
            moved -= 204
        top -= moved, row := now, still := Abs(moved) < 4 ? still + 1 : 0
        if still >= 3
            throw HuntStop("Could not read the mystery index")
    }
    if !target {
        ClaimMystery(id, win)
        CloseIndex(id)
        mysteryInfo.Text := "Finished"
        throw HuntEnd("Your mystery index is finished")
    }
    CloseIndex(id)
    indexZone := target, indexCheck := false, indexShots := 0
    IniWrite Zones[target].name, SettingsFile, "Mystery", "Filling"
    IniWrite unlocked, SettingsFile, "Mystery", "Seen"
    mysteryInfo.Text := "Missing the one of " Zones[target].name "`nNumber " target " of " Zones.Length
    Say("Mystery index: still missing the one of " Zones[target].name)
}

; How many animals you have, from the bar at the bottom that says Unlocked: 165/175. 0 if it can't be read
UnlockedCount(shot, win) {
    for ink in [WhiteHard, WhiteSoft]
        for size in [2, 1, 3]
            if RegExMatch(ReadPart(shot, win.x + 360 * win.k, win.y + 846 * win.ky, 390 * win.k, 48 * win.k, size, ink), "(\d{1,4})\s*/\s*(\d{2,4})$", &m) and Integer(m[1]) <= Integer(m[2]) + 100    ; the game counts some that are not in the total, like 183/175
                return Integer(m[1])
    return 0
}

; The picked tab is purple, the other ones are gray
OnMysteryTab(shot, win) {
    purple := 0
    for p in [[397, 222], [470, 228], [600, 228], [712, 222], [700, 175]] {
        c := InIndex(shot, win, p[1], p[2]), r := (c >> 16) & 255, g := (c >> 8) & 255, b := c & 255
        if b > 150 and b - g > 50 and r - g > 10 and b > r
            purple += 1
    }
    return purple >= 4
}

; Where a row of mystery cards starts, 0 up to 203, or that plus 204s, once the list stands still
; Is the reward of the mystery index claimed? Its button then says EQUIP or EQUIPPED. The name of the reward has to
; be there too, as right after a change of tab the button can still be the one of the other tab
MysteryClaimed(shot, win) {
    for size in [2, 1, 3] {
        text := RegExReplace(StrUpper(ReadPart(shot, win.x + 1240 * win.k, win.y + 555 * win.ky, 230 * win.k, 70 * win.k, size, WhiteHard)), "[^A-Z]")
        if InStr(text, "MYSTI") or WordDistance(text, "MYSTICTRAIL") <= 3
            return RewardButton(shot, win) = "equip"
    }
    return false
}

MysteryTop(id, win) {
    start := A_TickCount, last := -999
    loop {
        now := MysteryPhase(Look(id), win)
        if now >= 0 and (Abs(now - last) < 3 or Abs(now - last) > 201)
            return now
        last := now
        if A_TickCount - start > 4000
            throw HuntStop(FindIndex(Look(id)) ? "Could not read the mystery index" : "The index closed by itself")
        Pause2(90, id)
    }
}

; The dark gaps between the rows come back every 204. -1 if they are not there
MysteryPhase(shot, win) {
    static first := 264, last := 804
    dark := [], y := first
    while y <= last {
        n := 0
        for x in [289, 482, 675, 868]
            for dx in [20, 158]
                n += Brightest(InIndex(shot, win, x + dx, y)) < 62
        dark.Push(n / 8), y += 2
    }
    best := -1, at := -1
    loop 102 {
        phase := (A_Index - 1) * 2, gap := 0, gaps := 0, box := 0, boxes := 0
        for i, d in dark {
            p := Mod(first + (i - 1) * 2 - phase + 408, 204)
            if p > 190 and p < 202
                gap += d, gaps += 1
            else if p > 2 and p < 186
                box += d, boxes += 1
        }
        if gaps and (score := gap / gaps - box / boxes) > best
            best := score, at := phase
    }
    return best < 0.35 ? -1 : at
}

; Does this card still say ???
MysteryMissing(id, win, x, y, name) {
    loop 4 {
        shot := A_Index = 1 ? lastShot : Look(id), black := MysteryBlack(shot, win, x, y)
        named := StrLen(MysteryName(shot, win, x, y)) >= 3
        ; a picture that is not there yet has no black in it, so give it a moment
        if named or black > 0.12
            break
        Pause2(250, id)
    }
    ; without the black shape it is one you have, also when its name can't be read
    have := named or black <= 0.12
    LogRun("Mystery index: " name " " (have ? "done" : "missing") " (" Round(black * 100) "% black" (named ? "" : ", no name") ")")
    Esp("row", 1500, [["box", win.x + (x + 4) * win.k, win.y + (y + 4) * win.ky, 182 * win.k, 192 * win.k, name (have ? ": have it" : ": missing"), have ? 0x47E557 : 0xFF4D4D]])
    return !have
}

MysteryBlack(shot, win, x, y) {
    black := 0
    loop 14 {
        py := y + 48 + A_Index * 6
        loop 20
            black += Brightest(InIndex(shot, win, x + 18 + A_Index * 7, py)) < 9
    }
    return black / 280
}

; The letters of the name on a card. ??? has none
MysteryName(shot, win, x, y) {
    name := ""
    for size in [2, 1, 3] {
        text := RegExReplace(StrUpper(ReadPart(shot, win.x + (x + 4) * win.k, win.y + (y + 14) * win.ky, 170 * win.k, 38 * win.k, size, WhiteHard)), "[^A-Z]")
        if StrLen(text) > StrLen(name)
            name := text
        if StrLen(name) >= 3
            break
    }
    return name
}

; The reward for having all of them
ClaimMystery(id, win) {
    if RewardButton(Look(id), win) != "claim"
        return
    Say("Claiming the reward of the mystery index...")
    ClickAt(lastShot, win.x + 1296 * win.k, win.y + 829 * win.ky)
    Pause2(1200, id)
}

; Which animals of this zone you still miss. An animal you don't have is a black shape named ???
IndexRow(shot, win, top, place) {
    names := IndexNames(place)
    ; a full bar means nothing is missing, so there is no need to look at the animals
    if top <= 385 and IndexBarFill(shot, win, top) >= 67 {
        Esp("row", 900, [["box", win.x + 285 * win.k, win.y + top * win.ky, 775 * win.k, 430 * win.k, Zones[place].name ": finished", 0x47E557]])
        return { need: [], have: Min(8, names.Length), all: Min(8, names.Length) }
    }
    points := []
    for i, name in names {
        if i > 8
            break
        x := 289 + Mod(i - 1, 4) * 193, y := top + (i > 4 ? 204 : 0)
        points.Push(IndexMissing(shot, win, x, y, name))
    }
    ; the green bar under them says how many you have
    have := -1
    if top <= 385 {
        fill := IndexBarFill(shot, win, top)
        have := fill >= 67 ? points.Length : Round((fill * 10 + 5) / 758 * points.Length)
    }
    need := IndexNeeds(names, points, have)
    drawn := []
    for i, name in names {
        if i > 8
            break
        gone := false
        for n in need
            gone := gone or n = name
        drawn.Push(["box", win.x + (289 + Mod(i - 1, 4) * 193 + 4) * win.k, win.y + (top + (i > 4 ? 204 : 0) + 4) * win.ky, 182 * win.k, 192 * win.k, gone ? "Missing" : "Have it", gone ? 0xFF4D4D : 0x47E557])
    }
    Esp("row", 1500, drawn)
    return { need: need, have: points.Length - need.Length, all: points.Length }
}

; The animals of a zone in the order of the index
IndexNames(place) {
    names := []
    for a in Animals {
        known := false
        for n in names
            known := known or n = a.name
        if a.zone = place and !known
            names.Push(a.name)
    }
    return names
}

; The missing ones. have = how many the bar says you have, -1 = it can't be read
IndexNeeds(names, points, have) {
    need := []
    if have >= 0 {
        ; the most likely ones, as many as the bar says
        loop points.Length - have {
            pick := 0
            for i, p in points
                if p > -9 and (!pick or p > points[pick])
                    pick := i
            if pick
                need.Push(names[pick]), points[pick] := -99
        }
    } else
        for i, p in points
            if p > 0
                need.Push(names[i])
    return need
}

; Subzero has 12 animals in three rows, more than fits in the list. It is the last zone, so this looks at
; the lower rows and the bar at the end of the list, and then one step higher at the first row.
; Returns 0 if it is not there
IndexTallRow(id, win, &top, place) {
    static bottom := 125    ; where the zone starts when the list is scrolled to its end
    names := IndexNames(place), points := [], drawn := [], top := 0
    ; it is the last zone, so straight to the end of the list. More steps than needed do no harm
    now := IndexTop(id, win), here := ZoneByName(IndexTitle(lastShot, win, now))
    if !here and !IndexGoTo(id, win, here := place - 1)
        return 0
    IndexScroll(id, win, true, Max(1, place - here) * 6 + 8)
    IndexTop(id, win)
    Pause2(120, id)
    shot := Look(id)
    loop 4
        points.Push(-0.5)
    loop names.Length - 4 {
        i := A_Index + 4
        points.Push(IndexMissing(shot, win, 289 + Mod(i - 1, 4) * 193, bottom + (i - 1) // 4 * 204, names[i]))
    }
    fill := IndexBarFill(shot, win, bottom + 204)
    ; one step back, and check that this really is the zone
    IndexScroll(id, win, false, 1)
    Pause2(80, id)
    loop 3 {
        top := IndexTop(id, win)
        ; the three rows look alike, so it may have taken the second one for the first
        if top > 400
            top -= 204
        if ZoneByName(IndexTitle(lastShot, win, top)) = place
            break
        if A_Index = 3
            return 0
        Pause2(150, id)
    }
    loop 4
        points[A_Index] := IndexMissing(lastShot, win, 289 + (A_Index - 1) * 193, top, names[A_Index])
    ; no green at all: nothing yet, or it did not look at the bar
    have := fill >= 67 ? names.Length : fill ? Round((fill * 10 + 5) / 758 * names.Length) : -1
    need := IndexNeeds(names, points, have)
    for i, name in names {
        gone := false
        for n in need
            gone := gone or n = name
        if i <= 8
            drawn.Push(["box", win.x + (289 + Mod(i - 1, 4) * 193 + 4) * win.k, win.y + (top + (i - 1) // 4 * 204 + 4) * win.ky, 182 * win.k, 192 * win.k, gone ? "Missing" : "Have it", gone ? 0xFF4D4D : 0x47E557])
    }
    Esp("row", 1500, drawn)
    return { need: need, have: names.Length - need.Length, all: names.Length }
}

; How far the green bar under a zone is filled, 68 = all the way
IndexBarFill(shot, win, top) {
    fill := 0
    loop 68
        if ((c := InIndex(shot, win, 289 + A_Index * 10, top + 414)) >> 8 & 255) > 175 and (c & 255) < 150
            fill := A_Index
    return fill
}

; Above 0 = missing. Looks at how much is pure black, and whether the name is there
IndexMissing(shot, win, x, y, name) {
    black := 0
    loop 14 {
        py := y + 48 + A_Index * 6
        loop 20
            if Brightest(InIndex(shot, win, x + 18 + A_Index * 7, py)) < 9
                black += 1
    }
    text := RegExReplace(StrUpper(ReadPart(shot, win.x + (x + 4) * win.k, win.y + (y + 14) * win.ky, 170 * win.k, 38 * win.k, 2, WhiteHard)), "[^A-Z]")
    name := RegExReplace(StrUpper(name), "[^A-Z]")
    named := WordDistance(text, name) <= StrLen(name) * 0.45
    return black / 280 - 0.12 - (named ? 1 : 0)
}

; Clicks the card of a finished zone and then the claim button, if it is there
ClaimReward(id, win, top, place) {
    name := Zones[place].name, had := IniRead(SettingsFile, "Index", "Claimed", "")
    ; claimed before, so don't click it again
    if InStr("|" had "|", "|" name "|")
        return
    ClickAt(Look(id), win.x + 160 * win.k, win.y + (top + 250) * win.ky)
    Pause2(450, id)
    clicked := false, says := ""
    loop 6 {
        shot := Look(id)
        if !FindIndex(shot) {
            Pause2(400, id)
            continue
        }
        says := RewardButton(shot, win)
        if says != ""
            Esp("button", 700, [["box", win.x + 1130 * win.k, win.y + 786 * win.ky, 332 * win.k, 86 * win.k, "Button: " says, 0x47E557]])
        if says != "claim" and (clicked or says != "")
            break
        if says = "claim" {
            Say("Claiming the reward of " name "...")
            ClickAt(shot, win.x + 1296 * win.k, win.y + 829 * win.ky)
            clicked := true
            Pause2(700, id)
        }
        Pause2(200, id)
    }
    if says = "equip"
        IniWrite had (had = "" ? "" : "|") name, SettingsFile, "Index", "Claimed"
    if clicked and says != "claim"
        Say("Claimed the reward of " name)
    else if clicked or says = "" {
        Say(clicked ? "Could not claim the reward of " name : "Could not read the reward button of " name)
        DirCreate A_ScriptDir "\shots"
        SaveJpeg(Look(id), A_ScriptDir "\shots\claim.jpg")
    }
    ; something may have popped up over the index
    if clicked and !WaitForIndex(id, 2500) and !OpenIndex(id)
        throw HuntStop("The index closed after claiming")
}

; What the button at the bottom right says: "claim", "locked", "equip" or ""
RewardButton(shot, win) {
    for ink in [WhiteHard, DarkInk]
        for size in [1, 2] {
            text := RegExReplace(StrUpper(ReadPart(shot, win.x + 1130 * win.k, win.y + 786 * win.ky, 332 * win.k, 86 * win.k, size, ink)), "[^A-Z]")
            if InStr(text, "CLAIM") or WordDistance(text, "CLAIM") <= 1
                return "claim"
            if InStr(text, "LOCK") or WordDistance(text, "LOCKED") <= 2
                return "locked"
            if InStr(text, "EQUI") or InStr(text, "QUIP") or WordDistance(text, "EQUIP") <= 1
                return "equip"
        }
    return ""
}

DarkInk(c) => Brightest(c) < 90 ? 0 : 255

; ---- looking at one zone ----
; Is there a zoom bar at all? Only the scope has one
ZoomBar(shot) {
    y := 420
    while y < 900 {
        if RedBar(BarPixel(shot, 126, y))
            return true
        y += 2
    }
    return false
}
RedBar(c) => ((c >> 16) & 255) > 170 and ((c >> 8) & 255) < 140 and (c & 255) < 120

; Where the zoom bar is. It is as big as the window is high and stays at the left side, so on screens that are less wide
; than 16:9, like many laptops, it is not at the same part of the width. The S key below it shows where it is.
; x and y = the middle of that key, k = pixels for each pixel of a 1369 high window
BarPlace(shot) {
    static found := Map(), tried := 0
    size := shot.w "x" shot.h
    if found.Has(size)
        return found[size]
    if A_TickCount - tried > 1000 and ScreenKind(shot) = "scope" {
        if key := FindSKey(shot) {
            k := shot.h / 1369
            ; a size that is nearly right is the same size, measured a bit off
            if Abs(key.size / 87 / k - 1) > 0.05
                k := key.size / 87
            LogRun("Zoom bar found at " Round(key.x) ", " Round(key.y) " in a window of " size ", size " Round(k * 1369 / shot.h, 2))
            return found[size] := { x: key.x - 0.4 * k, y: key.y, k: k }
        }
        tried := A_TickCount
    }
    return { x: 122.7 * shot.w / 2560, y: 999.5 * shot.h / 1369, k: shot.h / 1369 }
}

; A pixel of the zoom bar, measured in a 2560 x 1369 window
BarPixel(shot, x, y) {
    bar := BarPlace(shot)
    return Pixel(shot.bits, shot.w, shot.h, bar.x + (x - 122.7) * bar.k, bar.y + (y - 999.5) * bar.k)
}
; The S key below the zoom bar: a white square with a letter in it, on black. Yellow while it is held.
; Returns its middle and size in pixels of the window, or 0
FindSKey(shot) {
    w := shot.w, h := shot.h, y := Round(h * 0.5)
    while y < h * 0.93 {
        x := 3, from := -1
        while x < w * 0.2 {
            on := IsKeyColor(Pixel(shot.bits, w, h, x, y))
            if on and from < 0
                from := x
            else if !on and from >= 0 {
                size := x - from
                if size > h * 0.03 and size < h * 0.09 and key := KeyAt(shot, from, x - 1, y)
                    return key
                from := -1
            }
            x += 1
        }
        y += 3
    }
    return 0
}

KeyAt(shot, l, r, y) {
    w := shot.w, h := shot.h, size := r - l + 1, col := l + Round(size * 0.1)
    if Brightest(Pixel(shot.bits, w, h, Max(0, l - 4), y)) > 70 or Brightest(Pixel(shot.bits, w, h, r + 4, y)) > 70
        return 0
    top := y, low := y
    while top > 0 and y - top < size * 1.3 and IsKeyColor(Pixel(shot.bits, w, h, col, top - 1))
        top -= 1
    while low < h - 1 and low - y < size * 1.3 and IsKeyColor(Pixel(shot.bits, w, h, col, low + 1))
        low += 1
    ; the corners are round, so this side is a bit shorter
    long := low - top + 1
    if long < size * 0.72 or long > size * 1.12
        return 0
    ; as wide as it is in its middle
    mid := (top + low) // 2, a := l, b := r
    while a > 0 and IsKeyColor(Pixel(shot.bits, w, h, a - 1, mid))
        a -= 1
    while b < w - 1 and IsKeyColor(Pixel(shot.bits, w, h, b + 1, mid))
        b += 1
    dark := 0, all := 0
    loop 9 {
        py := top + long * A_Index / 10
        loop 9
            dark += Brightest(Pixel(shot.bits, w, h, a + (b - a) * A_Index / 10, py)) < 90, all += 1
    }
    if dark < all * 0.08 or dark > all * 0.5
        return 0
    return { x: (a + b) / 2, y: (top + low) / 2, size: b - a + 1 }
}

IsKeyColor(c) => ((c >> 16) & 255) > 215 and ((c >> 8) & 255) > 195 and ((c & 255) > 215 or (c & 255) < 130)

; How far the scope is zoomed: 0 = all the way out, 1 = max range, -1 = cannot see the knob
; It looks for the whole red ring. The chat can write right over it, and then a single line of pixels
; finds the bar below the knob, which looks like a zoom that is a few zones off
ScopeZoom(shot) {
    static ring := ZoomRing()
    bar := BarPlace(shot), k := bar.k
    ; the open chat makes it darker
    for look in [[60, 150, 8], [28, 60, 10]] {
        most := 0, sum := 0, n := 0, y := KnobHigh + 22
        while y < KnobLow + 78 {
            hits := 0
            for p in ring {
                c := Pixel(shot.bits, shot.w, shot.h, bar.x + p[1] * k, bar.y + (y + p[2] - 999.5) * k), red := (c >> 16) & 255
                hits += red > look[2] and red - Max((c >> 8) & 255, c & 255) >= look[1]
            }
            if hits > most
                most := hits, sum := 0, n := 0
            if hits = most and hits
                sum += y, n += 1
            y += 1
        }
        if most >= look[3] {
            zoomSeen.at := A_TickCount
            zoomSeen.raw := (KnobLow - sum / n + 37) / (KnobLow - KnobHigh)
            zoomSeen.zoom := Max(0, Min(1, zoomSeen.raw))
            return zoomSeen.zoom
        }
    }
    zoomSeen.at := A_TickCount, zoomSeen.zoom := -1
    return -1
}

; Places on the ring, away from the bar behind it
ZoomRing() {
    list := []
    for a in [40, 55, 70, 90, 110, 125, 140]
        for side in [-1, 1]
            list.Push([side * 30 * Sin(a * 0.0174533), -30 * Cos(a * 0.0174533)])
    return list
}

; Did the scope just open, straight and zoomed out? It fades in, so the first look can be too early
OpenedStraight(id) {
    loop 5 {
        shot := Look(id), now := ScopeZoom(shot), sky := ScopeSky(shot)
        if now > 0.15 or (now >= 0 and sky >= 0.06 and sky <= 0.3)
            return true
        Pause2(20, id)
    }
    LogRun("Scope did not open straight and zoomed out (zoom " Round(now, 2) ", sky " Round(sky * 100) "%), so going by max range")
    return false
}

; Goes to the zone of the index hunt without zooming to max range first. The scope opens zoomed
; out and straight, and then the game zooms in to max range by itself. Pressing S stops that, so
; it does that when the zone comes by. Returns false if the scope did not open straight
GoToIndexZone(id) {
    global viewX, viewY, zoneFloor
    if viewX or viewY {
        ; after a miss: back to where the scope was before looking around
        MoveMouseBy(-viewX, -viewY, id)
        viewX := 0, viewY := 0
        Pause2(120, id)
    } else {
        if !OpenedStraight(id)
            return false
        ; the name at the top is not your deepest zone here, so only go by the range number
        FindZone(lastShot, false)
        CheckIndexRange()
        ; for the mystery hunt it already looks a bit lower while it zooms: at the animals instead of over them.
        ; Their words are then above the crosshair too, as they cannot be read on its line
        if pxPerCount and pickMystery.Value and EndsInZone(indexZone)
            MoveMouseBy(0, Round(LookLower / pxPerCount), id)
        ; it went on to the end, and that is where it has to be
        if CatchZoom(id, indexZone) and pxPerCount {
            shot := lastShot, name := ReadZoneName(shot)
            if !name or name = indexZone {
                zoneFloor := KnownFloor(indexZone) || FarFloors.Get(indexZone, 0) || MeasureFloor(shot, indexZone)
                return true
            }
        }
        ; the zoom is read looking straight ahead
        if viewY {
            ViewTo(0, 0, id)
            Pause2(SettleTime, id)
        }
    }
    if !pxPerCount
        Calibrate(id)
    ZoomToZone(id, indexZone)
    return true
}

; true when the game's own zooming ends in the front part of this zone. Then it can go on to the end: stopping
; it a bit before that pushes it back into the zone before, and it has to go forward again
EndsInZone(target) => target > 1 and target = zone and ZoomSpan() + 2 - target < 0.65

; Waits until the game's own zooming gets to this zone and stops it there. 0 = to the end.
; Returns true when it went on to the end
CatchZoom(id, target) {
    goal := !target ? 9 : target = 1 ? 0 : EndsInZone(target) ? 9 : Min(1, (target + 0.15 - 2) / ZoomSpan())
    start := A_TickCount, last := -1, lastAt := 0, moving := false, taps := 0, stillAt := start
    while A_TickCount - start < 4000 {
        now := ScopeZoom(Look(id)), at := A_TickCount
        ; the bar is full and stands still
        if goal = 9 and now >= 0.985 and (now >= 0.998 or Abs(now - last) < 0.004) {
            moving := true
            break
        }
        if now >= 0 and last >= 0 and now - last > 0.004 {
            moving := true, stillAt := at
            ; the key takes a moment to work, and it moves on in that time
            if now + (now - last) / Max(10, at - lastAt) * 60 >= goal {
                ZoomStep(id, false, taps ? 120 : 40, false)
                taps += 1, now := -1
            }
        } else if at - stillAt > (moving ? 130 : 1300)
            break
        last := now, lastAt := at
        DllCall("Sleep", "uint", 15)
    }
    LogRun("The game's zoom " (!moving ? "did not start" : taps ? "stopped after " taps " x S" : "went on to the end") " (" (A_TickCount - start) " ms)")
    return goal = 9 and now >= 0.985
}

; How many zones the zoom bar covers. It starts at the second zone
ZoomSpan() {
    deep := zone ? zone : Zones.Length, part := 0.5
    if rangeNow > 0 and deep < Zones.Length and Zones[deep].range > 0
        part := Max(0, Min(1, Ln(rangeNow / Zones[deep].range) / Ln(Zones[deep + 1].range / Zones[deep].range)))
    return Max(0.3, deep - 2 + part)
}

CheckIndexRange() {
    if zone and indexZone > zone
        throw HuntEnd(FillsMystery() ? "Mystery index finished up to your range. The next one is in " Zones[indexZone].name : pickMystery.Value ? "Your range is too short for " Zones[indexZone].name ". It needs " ShortNumber(Zones[indexZone].range) : "Index finished up to your range. The next zone is " Zones[indexZone].name)
}

; Zooms until the zone is right in front of you. Every zone takes the same part of the zoom bar,
; and the name that shows at the top tells whether it is the right one
ZoomToZone(id, target) {
    static fails := 0, worked := 0
    if ZoomTo(id, target) {
        fails := 0, worked := id
        return true
    }
    if ScreenKind(Look(id)) != "scope"
        return false
    ; maybe a key is still down that works against it
    ReleaseKeys()
    if worked = id and (fails += 1) >= 2 {
        fails := 0
        throw HuntStop("The scope does not zoom anymore")
    }
    return false
}

ZoomTo(id, target) {
    global zoneFloor := KnownFloor(target)
    static speed := 0.00065    ; part of the zoom bar per ms that W or S is held, corrected while zooming
    Say("Zooming to " Zones[target].name "...")
    ; a little zoom is enough to stand past the first zone, so all the way out
    if target = 1
        ZoomStep(id, false, 600, false)
    ; off = how much the names say the bar is wrong, in zones
    toEnd := EndsInZone(target), span := ZoomSpan(), off := 0, hold := 0, wheel := false, idle := 0, borders := 0, after := -1, sure := false
    loop 45 {
        ; after a step it already looked
        now := after >= 0 ? after : SteadyZoom(id, &name), after := -1
        if now < 0 {
            ; outside the scope these keys walk
            if !InScope(id)
                return false
            ; the bar is covered, but holding W long enough always gets to the end
            if toEnd {
                ZoomStep(id, true, name = target ? 400 : 1700, false)
                zoneFloor := KnownFloor(target) || FarFloors.Get(target, 0) || MeasureFloor(Look(id), target)
                return true
            }
            ; the bar is covered, so only the names help
            if name = target or (!name and A_Index > 25)
                return name = target
            ZoomStep(id, name and name < target, 40, wheel), hold := 0
            continue
        }
        if toEnd and now >= 0.985 and (name = target or !name) {
            zoneFloor := KnownFloor(target) || FarFloors.Get(target, 0) || MeasureFloor(Look(id), target)
            return true
        }
        spot := now * span + 2 + off
        ; the game shows the next name almost half a zone before you are really in it
        if name and spot < name - 0.5
            off += name - 0.45 - spot, spot := name - 0.45
        else if name and spot >= name + 0.6
            off -= spot - name - 0.55, spot := name + 0.55
        ; the start of the zone is best, further in you are past the first animals
        goal := target = 1 ? 0 : toEnd ? 1 : Max(0, Min(1, (target + 0.15 - 2 - off) / span))
        ; anywhere in the first part is fine, even just before it as long as only its own floor is in view.
        ; Getting it exact takes a few tries, as even the shortest press moves a bit too far
        sure := name = target or (sure and !name)
        if target = 1 ? now < 0.006 : !toEnd and (name = target or !name) and (Abs(now - goal) < 0.003 or (spot >= target - (sure ? 0.32 : 0) and spot <= target + (sure ? 0.42 : 0.35))) {
            shot := Look(id)
            ; what counts as 0 is already in the second zone
            if target = 1 and borders < 4 and zoomSeen.raw > KnobEnd + 0.01 {
                borders += 1, ZoomStep(id, false, 250, false), after := SteadyZoom(id, &name)
                continue
            }
            if target = 1 or borders >= 4 or !(BorderBelow(shot) or StillBefore(shot, target, spot)) {
                zoneFloor := KnownFloor(target) || FarFloors.Get(target, 0) || MeasureFloor(shot, target)
                return true
            }
            ; the floor close by is still the zone before it: a bit further
            borders += 1, off -= 0.12, hold := 0
            continue
        }
        ; the first time it goes nearly all the way at once
        if !hold
            hold := Max(15, Min(1500, Round(Abs(goal - now) / speed * 0.95) - 18))    ; a press always lasts a bit longer
        ZoomStep(id, goal > now, hold, wheel)
        after := SteadyZoom(id, &name), moved := Abs(after - now)
        if moved < 0.003 {
            idle += 1, hold := Min(500, hold * 2)
            ; as far out as it goes
            if idle >= 2 and goal < now and now < 0.1
                return true
            ; it does not get to the end, so stop somewhere in the zone like for the others
            if idle >= 3
                toEnd := false
            ; if holding the key does nothing, use the mouse wheel
            if idle >= 3
                wheel := !wheel, idle := 0, hold := 60
        } else {
            if !wheel and hold >= 150 and moved > 0.05
                speed := Max(0.0003, Min(0.002, moved / hold))
            idle := 0, hold := Max(15, Min(1500, Round(hold * Abs(goal - after) / moved)))
        }
    }
    LogRun("Could not zoom to " Zones[target].name " for sure")
    return false
}

ZoomStep(id, closer, ms, wheel) {
    if wheel {
        loop Max(1, Min(20, ms // 20)) {
            Click closer ? "WheelUp" : "WheelDown"
            Pause2(40, id)
        }
        return
    }
    key := closer ? "w" : "s", other := closer ? "s" : "w"
    ; with both keys down nothing moves
    if GetKeyState(other) and !GetKeyState(other, "P")
        Send "{" other " up}"
    Send "{" key " down}"
    try
        Pause2(ms, id)
    finally
        Send "{" key " up}"
}

; The zoom once it stands still, and the zone named at the top (0 = no name there)
; true when the floor in front is still the one of the zone before, so the border is further away
StillBefore(shot, target, spot) {
    if spot >= target + 0.3 or !(here := FloorHue(shot, 905))
        return false
    if floor := FarFloors.Get(target, 0)
        return HueGap(here, floor) > 2.5
    return spot < target and (next := FloorHue(shot, 760)) and HueGap(here, next) > 3
}

; true when the floor close by has another color than the floor in the middle, so the border
; between two zones is in view. Only when the scope looks straight ahead
BorderBelow(shot) {
    near := FloorHue(shot, 1150), far := FloorHue(shot, 905)
    return near and far and HueGap(near, far) > 3
}

; The hue most of the floor has around this height, 0 when it is not clear
FloorHue(shot, y, strong := 0.45) {
    hues := [], all := 0, best := 1
    loop 36
        hues.Push(0)
    for dy in [0, 12, 24, 36]
        loop 27 {
            x := 1085 + A_Index * 14
            if Abs(x - 1280) < 14
                continue
            all += 1
            if h := HueOf(At(shot, x, y + dy) & 0xF0F0F0, strong)
                hues[h] += 1
        }
    Near3(h) => hues[h] + hues[Mod(h, 36) + 1] + hues[Mod(h + 34, 36) + 1]
    loop 36
        if Near3(A_Index) > Near3(best)
            best := A_Index
    if Near3(best) >= all * 0.45
        return best
    return strong > 0.2 ? FloorHue(shot, y, 0.1) : 0
}

SteadyZoom(id, &name) {
    last := -9
    loop 12 {
        Pause2(70, id)
        shot := Look(id), now := ScopeZoom(shot)
        if Abs(now - last) < 0.004
            break
        last := now
    }
    name := ReadZoneName(shot)
    return now
}

; Is something of this rarity still missing?
NeedsRank(rank) {
    if rank > rankBoxes.Length
        return true
    for a in Animals
        if a.zone = indexZone and a.rank = rank and NeedsAnimal(a)
            return true
    return false
}

NeedsAnimal(a) {
    ; the mystery hunt takes everything that lives there
    if a.zone = indexZone and pickMystery.Value
        return true
    if a.zone = indexZone
        for name in indexNeed
            if name = a.name
                return true
    return false
}

; ---- seeing animals on the ground ----
; Finds things standing on the ground: everything there that does not have the color of the ground.
; Looks in the whole scope, or only around x, y. label = a rarity label in the way. Returns a list with x, y (middle), w, h, top,
; in a 2560 x 1369 picture
GroundThings(shot, cx := 0, cy := 0, rx := 0, ry := 0, label := 0) {
    static step := 7
    s := shot.w / 2560, t := shot.h / 1369, ground := GroundColors(shot)
    cx := Round(cx), cy := Round(cy)
    x0 := rx ? Max(700, cx - rx) : 720, x1 := rx ? Min(1860, cx + rx) : 1840
    y0 := rx ? Max(300, cy - ry) : Max(300, Round(720 - viewY * pxPerCount)), y1 := rx ? Min(1240, cy + ry) : 1210
    lx := label ? label.x / s : -999, ly := label ? label.y / t : -999
    lw := label and KnownWidths.Has(label.rank) ? (KnownWidths[label.rank] / 2 + 8) / s : 95 / s, lh := 21 / t
    cols := (x1 - x0) // step, rows := (y1 - y0) // step
    things := [], above := [], bits := shot.bits, stride := shot.w
    loop cols
        above.Push(0)
    loop rows {
        y := y0 + (A_Index - 1) * step, dy := y - 684, p := bits + Round(y * t) * stride * 4
        half := 555 ** 2 - dy * dy, half := half > 0 ? Sqrt(half) : 0
        row := [], left := 0
        loop cols {
            x := x0 + (A_Index - 1) * step, mark := 0
            if Abs(x - 1280) >= half or (Abs(x - lx) < lw and Abs(y - ly) < lh) {
            } else if Abs(dy) < 5 or (Abs(dy) < 12 and Abs(x - 1280) > 290) {
                ; the crosshair hides what is behind it, so what is above goes on below
                mark := above[A_Index]
            } else if Abs(x - 1280) < 5 or (Abs(x - 1280) < 12 and Abs(dy) > 290) {
                mark := left
            } else {
                c := NumGet(p + Round(x * s) * 4, "uint")
                if !ground.Has(c & 0xF0F0F0) {
                    up := above[A_Index], mark := left ? left : up ? up : 0
                    if !mark
                        mark := { x0: x, x1: x, y0: y, y1: y, n: 0, to: 0 }, things.Push(mark)
                    while mark.to
                        mark := mark.to
                    if up {
                        while up.to
                            up := up.to
                        if up != mark
                            up.to := mark, mark.x0 := Min(mark.x0, up.x0), mark.x1 := Max(mark.x1, up.x1), mark.y0 := Min(mark.y0, up.y0), mark.y1 := Max(mark.y1, up.y1), mark.n += up.n
                    }
                    mark.n += 1, mark.x0 := Min(mark.x0, x), mark.x1 := Max(mark.x1, x), mark.y1 := y
                }
            }
            row.Push(mark), left := mark
        }
        above := row
    }
    list := []
    for q in things {
        w := q.x1 - q.x0 + step, h := q.y1 - q.y0 + step
        if q.to or q.n < 8 or w < 18 or h < 28 or w > 470 or h > 400 or w > h * 2.6 or h > w * 4.5
            continue
        list.Push({ x: (q.x0 + q.x1) / 2, y: (q.y0 + q.y1) / 2, w: w, h: h, top: q.y0, n: q.n })
    }
    return list
}

; The colors of the ground: the one or two hues that cover most of it, in all their shades
GroundColors(shot, strong := 0.45) {
    count := Map(), hues := [], all := 0, y := Max(360, Round(790 - viewY * pxPerCount))
    loop 36
        hues.Push(0)
    columns := []
    loop 53
        columns.Push(Round((844 + A_Index * 16) * shot.w / 2560) * 4)
    while y < 1200 {
        row := shot.bits + Round(y * shot.h / 1369) * shot.w * 4
        for column in columns
            c := NumGet(row, column, "uint") & 0xF0F0F0, count[c] := count.Get(c, 0) + 1
        all += 53, y += 16
    }
    ; each color once, as many spots share one
    for c, n in count
        if h := HueOf(c, strong)
            hues[h] += n
    first := 0, second := 0, wide := []
    loop 36
        wide.Push(hues[A_Index] + hues[Mod(A_Index, 36) + 1] + hues[Mod(A_Index + 34, 36) + 1])
    loop 36
        if !first or wide[A_Index] > wide[first]
            first := A_Index
    loop 36
        if HueGap(A_Index, first) > 2 and (!second or wide[A_Index] > wide[second])
            second := A_Index
    ; a pale floor, like snow: look again and count the pale colors too
    if strong > 0.2 and wide[first] + wide[second] < all * 0.5
        return GroundColors(shot, 0.1)
    if wide[second] < all * 0.16
        second := first
    ; the start of the next zone, further back
    back := [], third := first, y := Max(300, Round(705 - viewY * pxPerCount))
    loop 36
        back.Push(0)
    loop 11 {
        loop 26 {
            c := At(shot, 1080 + A_Index * 15, y) & 0xF0F0F0
            if h := HueOf(c, strong)
                back[h] += 1, count[c] := count.Get(c, 0) + 3
        }
        y += 12
    }
    ; without the hues of this zone, as its floor may already start here
    top := 0
    loop 36
        if HueGap(A_Index, first) > 2 and HueGap(A_Index, second) > 2 and (n := back[A_Index] + back[Mod(A_Index, 36) + 1] + back[Mod(A_Index + 34, 36) + 1]) > top
            top := n, third := A_Index
    if top < 50
        third := first
    ; the light tiles of the same floor
    light := 0
    for c, n in count
        if !HueOf(c, strong) and (h := HueOf(c, 0.1)) and Max((c >> 16) & 255, (c >> 8) & 255, c & 255) >= 192 and HueGap(h, first) <= 2
            light += n
    ; the floor of the next zone is bright. Darker things in the same hue are animals in front of it,
    ; like a purple coat on a purple floor
    Shade(h) {
        sum := 0, all9 := 0
        for c, n in count
            if HueGap(HueOf(c, strong), h) <= 1 and HueOf(c, strong)
                sum += n * Max((c >> 16) & 255, (c >> 8) & 255, c & 255), all9 += n
        return all9 ? sum / all9 * 0.82 : 0
    }
    dark := third != first ? Shade(third) : 0, ground := Map()
    for c, n in count {
        h := HueOf(c, strong)
        if dark and h and HueGap(h, third) <= 1 and HueGap(h, first) > 1 and Max((c >> 16) & 255, (c >> 8) & 255, c & 255) < dark
            continue
        if !h and light > all * 0.1 and Max((c >> 16) & 255, (c >> 8) & 255, c & 255) >= 192 and HueGap(HueOf(c, 0.1), first) <= 2
            h := HueOf(c, 0.1) ? first : 0
        if n < all * 0.004 or !h or (HueGap(h, first) > 1 and HueGap(h, second) > 1 and HueGap(h, third) > 1)
            continue
        r := (c >> 16) & 255, g := (c >> 8) & 255, b := c & 255
        for dr in [-16, 0, 16]
            for dg in [-16, 0, 16]
                for db in [-16, 0, 16]
                    ground[Max(0, Min(240, r + dr)) << 16 | Max(0, Min(240, g + dg)) << 8 | Max(0, Min(240, b + db))] := true
    }
    return ground
}

HueGap(a, b) => Min(Abs(a - b), 36 - Abs(a - b))

; 1-36 for a strong bright color, 0 for the rest. strong = how much color it needs
HueOf(c, strong := 0.45) {
    r := (c >> 16) & 255, g := (c >> 8) & 255, b := c & 255, top := Max(r, g, b), d := top - Min(r, g, b)
    if top < 96 or d < top * strong
        return 0
    hue := top = r ? (g - b) / d : top = g ? (b - r) / d + 2 : (r - g) / d + 4
    return Mod(Floor((hue < 0 ? hue + 6 : hue) * 6), 36) + 1
}

; What moved between two pictures: animals walk around, trees and rocks don't. The scope sways a few
; pixels all the time, so first it finds out how far, and lays the pictures over each other.
; Same list as GroundThings. 0 = the whole picture changed. shot becomes the second picture
MovingThings(id, &shot) {
    static step := 8, old := Buffer(1), y0 := 400, y1 := 1205
    w := shot.w, high := shot.h, s := w / 2560, t := high / 1369, top := Round(y0 * t), size := (Round(y1 * t) - top + 1) * w * 4
    if old.Size != size
        old := Buffer(size)
    DllCall("RtlMoveMemory", "ptr", old, "ptr", shot.bits + top * w * 4, "uptr", size)
    Pause2(110, id)
    shot := Look(id)
    if shot.w != w or shot.h != high
        return 0
    ; the same place in both: how far into the old and the new picture
    from := old.Ptr, to := shot.bits + top * w * 4, spots := [], y := 440
    while y < 1170 {
        x := 850 + Mod(y, 3) * 17
        while x < 1720 {
            ; not the crosshair, and not the word above an animal
            if Abs(x - 1280) > 20 and Abs(y - 684) > 20 and !(Abs(x - 1280) < 140 and y > 480 and y < 700)
                spots.Push(((Round(y * t) - top) * w + Round(x * s)) * 4)
            x += 53
        }
        y += 41
    }
    Off(a, b) => Abs(((a >> 16) & 255) - ((b >> 16) & 255)) + Abs(((a >> 8) & 255) - ((b >> 8) & 255)) + Abs((a & 255) - (b & 255))
    Cost(move) {
        sum := 0, q := to + move
        for at in spots {
            a := NumGet(from + at, "uint"), b := NumGet(q + at, "uint")
            if a != b
                sum += Min(90, Off(a, b))
        }
        return sum / spots.Length
    }
    sx := 0, sy := 0, least := Cost(0)
    for far in [4, 2, 1] {
        cx := sx, cy := sy
        for d in [[-1, -1], [0, -1], [1, -1], [-1, 0], [1, 0], [-1, 1], [0, 1], [1, 1]]
            if (now := Cost(((cy + d[2] * far) * w + cx + d[1] * far) * 4)) < least
                least := now, sx := cx + d[1] * far, sy := cy + d[2] * far
    }
    near := []
    for d in [[-3, -3], [0, -3], [3, -3], [-3, 0], [3, 0], [-3, 3], [0, 3], [3, 3]]
        near.Push((d[2] * w + d[1]) * 4)
    to += (sy * w + sx) * 4, list := [], all := 0, moved := 0, y := y0 + 12
    while y < y1 - 12 {
        half := 530 ** 2 - (y - 684) ** 2, half := half > 0 ? Sqrt(half) : 0
        row := (Round(y * t) - top) * w, x := 1280 - Floor(half / step) * step
        ; the crosshair, which is thicker further out
        if Abs(y - 684) < 14
            half := 0
        else if Abs(y - 684) < 24
            half := Min(half, 270), x := 1280 - Floor(half / step) * step
        cross := Abs(y - 684) > 270 ? 24 : 13
        while x < 1280 + half {
            at := (row + Round(x * s)) * 4, a := NumGet(from + at, "uint"), b := NumGet(to + at, "uint"), all += 1
            if a != b and Off(a, b) > 70 and Abs(x - 1280) > cross {
                ; an edge that is only a bit off is the same thing
                same := false
                for d in near
                    if Off(a, NumGet(to + at + d, "uint")) <= 60 {
                        same := true
                        break
                    }
                if !same {
                    moved += 1, home := 0
                    for c in list
                        if !c.gone and x >= c.x0 - 18 and x <= c.x1 + 18 and y <= c.y1 + 18 {
                            if !home
                                home := c
                            else
                                home.x0 := Min(home.x0, c.x0), home.x1 := Max(home.x1, c.x1), home.y0 := Min(home.y0, c.y0), home.y1 := Max(home.y1, c.y1), home.n += c.n, c.gone := true
                        }
                    if home
                        home.x0 := Min(home.x0, x), home.x1 := Max(home.x1, x), home.y1 := Max(home.y1, y), home.n += 1
                    else
                        list.Push({ x0: x, x1: x, y0: y, y1: y, n: 1, gone: false })
                }
            }
            x += step
        }
        y += step
    }
    if moved > all * 0.2
        return 0
    things := []
    for c in list {
        wide := c.x1 - c.x0 + step, tall := c.y1 - c.y0 + step
        if !c.gone and c.n >= 7 and wide >= 24 and tall >= 32 and wide <= 420 and tall <= 420
            things.Push({ x: (c.x0 + c.x1) / 2, y: (c.y0 + c.y1) / 2, w: wide, h: tall, top: c.y0, n: c.n })
    }
    return things
}

; The scope still points where it did at the end of the zoom
JustZoomed() => !viewX and Abs(viewY) * pxPerCount <= LookLower + 5

; The big thing on the floor that is closest to the crosshair, or 0. Caves are narrow and crystals are low
BigThing(shot) {
    best := 0
    for q in GroundThings(shot) {
        if q.w < 112 or q.h < 100 or q.w > 400
            continue
        q.far := Sqrt((q.x - 1280) ** 2 + (q.y - 684) ** 2) - Min(q.h, 200)
        if !best or q.far < best.far
            best := q
    }
    return best
}

; Goes straight to what walks around in the zone, the closest first. Straight ahead before the sides.
; Same results as LookForIndex
VisitMoving(id, turn) {
    static bigTries := Map()
    py := indexZone = 1 ? 380 : 170, near := viewX > 0 ? 430 : -430
    ; straight after the zoom, still with its last picture
    fresh := turn = 1 and indexZone > 1 and JustZoomed()
    if fresh and lastShot and ScreenKind(lastShot) = "scope" {
        ; sometimes the crosshair is on an animal already
        if FindLabel(lastShot) and rank := LookForIndex(id, turn, , true)
            return rank
        ; for the mystery hunt any animal will do, and a big thing on the floor nearly always is one. When that is
        ; not so in this area, it stops trying
        if pickMystery.Value and JustZoomed() and bigTries.Get(indexZone, 0) > -3 and big := BigThing(lastShot) {
            MoveMouseBy(Round((big.x - 1280) / pxPerCount), Round((big.y - big.h * 0.05 - 684) / pxPerCount), id)
            rank := LookForIndex(id, turn, , , big.w), bigTries[indexZone] := Min(3, bigTries.Get(indexZone, 0) + (rank ? 1 : -1))
            if rank
                return rank
        }
    }
    for vx in [0, 0, near, -near] {
        ; straight after the zoom the whole floor is in view already
        if !(A_Index = 1 and fresh and JustZoomed()) {
            ViewTo(vx, py, id)
            Pause2(SettleTime + 30, id)
        }
        shot := Look(id)
        if ScreenKind(shot) != "scope" {
            if !InScope(id)
                return -1
            continue
        }
        if !(list := MovingThings(id, &shot))
            continue
        end := FloorEnd(shot), drawn := []
        for q in list {
            ; a very tall one goes on into something that moves behind it, so stay close to its feet
            q.fx := viewX * pxPerCount + q.x - 1280, q.fy := viewY * pxPerCount + (q.h > 200 ? q.y + q.h / 2 - 110 : q.y) - 684, q.done := false
            ; its feet are past the end of the floor, so it walks in the next zone
            if end and q.y + q.h / 2 < end - 20
                q.done := true
            ; any animal is fine for the mystery hunt
            else if !pickMystery.Value and (q.like := LooksNeeded(shot, q)) < 0.5
                q.done := true
            drawn.Push(["box", q.x - q.w / 2, q.y - q.h / 2, q.w, q.h, q.done ? "" : "Moves", q.done ? 0x8A8F99 : 0x47E557])
        }
        Esp("things", 1800, drawn, true)
        loop Min(6, list.Length) {
            best := 0
            for q in list
                if !q.done {
                    q.far := Sqrt((q.fx - viewX * pxPerCount) ** 2 + (q.fy - viewY * pxPerCount) ** 2) - (pickMystery.Value ? Min(q.h, 150) : q.like * 1500)
                    if !best or q.far < best.far
                        best := q
                }
            if !best
                break
            best.done := true
            ; a wide one can be two animals next to each other, so then it also looks at both sides
            for part in best.w < (pickMystery.Value ? 200 : 88) ? [0] : [0, -0.27, 0.27] {
                MoveMouseBy(Round((best.fx + best.w * part) / pxPerCount) - viewX, Round(best.fy / pxPerCount) - viewY, id)
                if rank := LookForIndex(id, turn, end and best.h <= 200 ? best.fy - best.h / 2 : "", , part ? 0 : best.w)
                    return rank
            }
            ; it walked on
            shot := Look(id)
            if !FindLabel(shot) and now := NearThing(shot, 1280, 684, 110, best.h) {
                MoveMouseBy(Round((now.x - 1280) / pxPerCount), Round((now.y - 684) / pxPerCount), id)
                if rank := LookForIndex(id, turn)
                    return rank
            }
        }
    }
    return 0
}

; Goes to the things standing on the ground, the ones that look most like a missing animal first.
; Small animals are easily missed by only sweeping. Same results as LookForIndex
VisitThings(id, turn, visited) {
    side := viewX > 0 ? -1 : 1, py := indexZone = 1 ? 380 : 170
    for vx in [-430, 0, 430] {
        ViewTo(side * vx, py, id)
        Pause2(SettleTime + 40, id)
        shot := Look(id)
        if ScreenKind(shot) != "scope" {
            if !InScope(id)
                return -1
            continue
        }
        s := shot.w / 2560, list := [], drawn := []
        for q in GroundThings(shot, , , , , FindLabel(shot)) {
            q.like := LooksNeeded(shot, q), q.fx := viewX * pxPerCount + q.x - 1280, q.fy := viewY * pxPerCount + q.y - 684
            drawn.Push(["box", q.x - q.w / 2, q.y - q.h / 2, q.w, q.h, q.like < 0.5 ? "" : q.name " " Round(Min(1, q.like) * 100) "%", q.like < 0.5 ? 0x8A8F99 : 0x47E557])
            if q.like < 0.5
                continue
            ; trees and rocks stay where they are
            for old in visited
                if A_TickCount - old.at < 15000 and Abs(old.x - q.fx) < 30 and Abs(old.y - q.fy) < 30
                    continue 2
            place := list.Length + 1
            for i, other in list
                if q.like > other.like {
                    place := i
                    break
                }
            list.InsertAt(place, q)
        }
        Esp("things", 1800, drawn, true)
        ; this many means that the floor itself was taken for animals, so only sweep here
        if list.Length > 14
            continue
        for i, q in list {
            if i > 5
                break
            MoveMouseBy(Round(q.fx / pxPerCount) - viewX, Round((q.fy - q.h * 0.05) / pxPerCount) - viewY, id)
            if rank := LookForIndex(id, turn)
                return rank
            ; it may have walked on
            shot := Look(id)
            if (now := NearThing(shot, 1280, 684, 130, q.h)) and !FindLabel(shot) {
                MoveMouseBy(Round((now.x - 1280) / pxPerCount), Round((now.y - 684) / pxPerCount), id)
                if rank := LookForIndex(id, turn)
                    return rank
            }
            visited.Push({ x: q.fx, y: q.fy, at: A_TickCount })
        }
        if vx = 0 and rank := VisitBack(id, turn, visited, shot, side)
            return rank
    }
    return 0
}

; Animals at the far end of the zone stand in front of the next zone, with all its colors, trees and
; walls behind them. So this goes along the end of the floor and looks at everything that stands there.
; shot = a look straight ahead
VisitBack(id, turn, visited, shot, side) {
    ViewTo(0, 170, id)
    Pause2(SettleTime + 40, id)
    shot := Look(id)
    if ScreenKind(shot) != "scope" or !(y := FloorEnd(shot))
        return 0
    ground := GroundColors(shot), fy := viewY * pxPerCount + y - 684, last := -9999, peeked := false
    loop 24 {
        next := 0, edgeY := fy - viewY * pxPerCount + 684, drawn := [["line", 760, edgeY, 1800, edgeY, "Far end of the zone", 0xFFD23F]]
        for x in BackThings(shot, ground, edgeY) {
            drawn.Push(["box", x - 25, edgeY - 45, 50, 90, "", 0xFFD23F])
            fx := viewX * pxPerCount + x - 1280
            if side * fx > last + 40 and Abs(fx) < 540 and (!next or side * fx < side * next.x)
                next := { x: fx, y: fy }
        }
        Esp("edge", 1200, drawn, true)
        if !next {
            ; this view ends before the end of the zone does, so look further that way
            if peeked or last > 60
                return 0
            peeked := true
            ViewTo(side * Min(400, last + 480), fy, id)
            Pause2(SettleTime + 15, id)
            shot := Look(id)
            if ScreenKind(shot) != "scope"
                return InScope(id) ? 0 : -1
            continue
        }
        peeked := false, last := side * next.x
        for old in visited
            if A_TickCount - old.at < 15000 and Abs(old.x - next.x) < 20 and Abs(old.y - next.y) < 20
                continue 2
        MoveMouseBy(Round(next.x / pxPerCount) - viewX, Round(next.y / pxPerCount) - viewY, id)
        if rank := LookForIndex(id, turn)
            return rank
        visited.Push({ x: next.x, y: next.y, at: A_TickCount })
        shot := Look(id)
        if ScreenKind(shot) != "scope"
            return InScope(id) ? 0 : -1
    }
    return 0
}

KnownFloor(z) => z >= 1 and z <= FloorHues.Length ? FloorHues[z] : 0

; For the zones without a measured floor. The floor close to you can still be the one of the zone before,
; so that one does not count. 0 = cannot tell
MeasureFloor(shot, target) {
    if !(near := KnownFloor(target - 1))
        return FloorHue(shot, 905)
    for y in [905, 760]
        if (hue := FloorHue(shot, y)) and HueGap(hue, near) > 1.5
            return hue
    return 0
}

; How high the floor of this zone ends in the picture, a bit above that, or 0
FloorEnd(shot) {
    floor := zoneFloor ? zoneFloor : FloorHue(shot, 905), near := KnownFloor(indexZone - 1)
    if !floor or (!zoneFloor and near and HueGap(floor, near) <= 1.5)
        return 0
    y := 900, gone := 0, inside := false
    while y > 420 {
        n := 0, before := 0, all := 0, x := 1000
        while x < 1560 {
            if Abs(x - 1280) > 8 {
                h := HueOf(At(shot, x, y), 0.3), all += 1
                if h and HueGap(h, floor) <= 2
                    n += 1
                else if h and near and HueGap(h, near) <= 2
                    before += 1
            }
            x += 10
        }
        ; the crosshair hides a few rows
        if Abs(y - 684) > 8 {
            ; the floor of the zone before lies in front of this one, so it is not the end. Past the start
            ; of this zone, green is bushes and the like
            inside := inside or n >= all * 0.3
            gone := n + (inside ? 0 : before) < all * 0.3 ? gone + 1 : 0
            if gone >= 3
                return y - 10
        }
        y -= 6
    }
    return 0
}

; Where something stands on this row: a list of x, every 60 pixels for wide things
BackThings(shot, ground, y) {
    list := [], from := 0, x := 760
    if Abs(y - 684) < 16
        y := 684 - 16
    while x <= 1800 {
        n := 0
        for dy in [-9, 0, 9]
            if Abs(y + dy - 684) > 4
                n += ground.Has(At(shot, x, y + dy) & 0xF0F0F0) ? -1 : 1
        ; the crosshair itself is not a thing
        if Abs(x - 1280) < 8
            n := from ? 1 : 0
        if n > 0 and x < 1794
            from := from ? from : x
        else if from {
            wide := x - from, parts := Max(1, Round(wide / 60))
            if wide >= 21
                loop parts
                    list.Push(from + wide * (A_Index - 0.5) / parts)
            from := 0
        }
        x += 7
    }
    return list
}

; How much this thing looks like one of the missing animals, 0 to 1
LooksNeeded(shot, thing) {
    s := shot.w / 2560, best := 0
    colors := MeanColors(shot, { x: thing.x * s, y: (thing.top - 14) * shot.h / 1369 })
    for a in Animals
        if NeedsAnimal(a) {
            ; not known how it looks, so everything that stands there is worth a look
            if NoLooks.Has(a.name) and best < 0.5
                best := 0.5, thing.name := "?"
            sum := 0
            for i, v in colors
                sum += v * a.colors[i]
            if sum > best
                best := sum, thing.name := a.name
        }
    ; a mystery animal in the field is a black shape, and black has no color
    if pickMystery.Value and best < 0.5 {
        black := true
        for v in colors
            black := black and !v
        if black
            best := 0.55, thing.name := "Mystery?"
    }
    return best
}

; The thing on the ground closest to this spot, about as high as before. Or 0
NearThing(shot, x, y, reach, high := 0, label := 0) {
    best := 0, off := reach
    for q in GroundThings(shot, x, y, reach + 160, reach + 110, label) {
        if high and (q.h > high * 1.7 or q.h < high * 0.55)
            continue
        d := Sqrt((q.x - x) ** 2 + (q.y - y) ** 2)
        if d < off
            off := d, best := q
    }
    return best
}

; Like FloorUnder. here = its feet were seen on the floor of this zone while it walked. That settles a
; doubt, as long as no other floor shows under it
StandsOn(shot, label, here) {
    floor := FloorUnder(shot, label, &another)
    return !floor and here and zoneFloor and !another ? 1 : floor
}

; true when the floor next to this animal's feet has another color than in the zone you hunt in
OnOtherFloor(shot, label) => FloorUnder(shot, label) = -1

; Whose floor the animal under this word stands on: 1 = this zone, -1 = another one, 0 = cannot tell
; another = set when a different floor shows next to it
FloorUnder(shot, label, &another := false) {
    another := false
    if !zoneFloor
        return 0
    x := label.x * 2560 / shot.w, y := label.y * 1369 / shot.h, other := 0, doubt := 0
    if !(q := NearThing(shot, x, y + 80, 130, 0, label))
        ; too small or too hidden to outline. For the mystery hunt, look right under the word, as a far one is small
        q := pickMystery.Value ? { x: x, y: y + 45, w: 70, h: 70 } : { x: x, y: y + 140, w: 200, h: 220 }
    for side in [-1, 1] {
        hues := [], all := 0, best := 1
        loop 36
            hues.Push(0)
        loop 8 {
            px := q.x + side * (q.w / 2 + 4 + A_Index * 7)
            loop 5 {
                py := q.y + q.h / 2 - 22 + A_Index * 7
                if Abs(px - 1280) < 14 or Abs(py - 684) < 14
                    continue
                all += 1
                if h := HueOf(At(shot, px, py))
                    hues[h] += 1
            }
        }
        loop 36
            if hues[A_Index] > hues[best]
                best := A_Index
        near := hues[best] + hues[Mod(best, 36) + 1] + hues[Mod(best + 34, 36) + 1]
        ; a tree or a wall may be on one side of it
        if near < all * 0.6
            continue
        ; lead = how much closer it is to the floor of the zone before or after than to this one
        gap := HueGap(best, zoneFloor), lead := -36, far := gap > (pickMystery.Value or indexZone = 1 ? 2 : 3)
        for z in [indexZone - 1, indexZone + 1]
            if KnownFloor(z)
                lead := Max(lead, gap - HueGap(best, KnownFloor(z)))
        if !far and lead < 0
            return 1
        if far or lead >= 1.5
            other += 1, another := true
        else
            doubt += 1
    }
    return other and !doubt ? -1 : 0
}

; Like Aim, but follows the animal itself. The label only shows while the crosshair is on the
; animal, and a small one walks out from under it before the first shot
AimThing(id, rank, label, seenAt, atX, atY) {
    global shotColors, aimedAt
    static ClickDelay := 45
    start := A_TickCount, speed := 0, tries := 0, missed := 0, blind := 0, high := 0, windows := 0, closed := 0, named := start, lostName := false
    ; in the mystery hunt any animal will do, so be quick
    quick := pickMystery.Value and !chaseZone
    ; positions in the field, whatever way the scope points. seen = when it was there
    x := atX, y := atY, lastAt := seenAt, track := []
    ; the word only shows with the crosshair on the animal, so it is at least this wide to each side of its middle
    onIt := Abs(atX - viewX * pxPerCount)
    while A_TickCount - start < 3500 {
        at := aimedAt := A_TickCount, shot := Look(id)
        if popupAt >= at {
            if popupAt != closed and (windows += 1) > 3
                break
            closed := popupAt
            track := [], speed := 0, tries := 0, missed := 0, blind := 0, seenAt := 0, onIt := 0, lastAt := A_TickCount, start := A_TickCount, named := start
            continue
        }
        if ScreenKind(shot) != "scope"
            return false
        s := shot.w / 2560, baseX := viewX * pxPerCount - 1280, baseY := viewY * pxPerCount - 684
        label := FindLabel(shot)
        ; another animal got in front. The mystery hunt takes that one just as well
        if label and label.rank != rank and (chaseZone or !pickMystery.Value)
            label := 0
        ; an animal shows its word again and again. Without it this is something else, like the sign on the wall at the
        ; end of the farm. In the mystery hunt any other animal is just as good, so look for one again
        if label
            named := at
        else if quick and at - named > 700 {
            lostName := true
            break
        }
        guessX := x + speed * Min(500, at - lastAt)
        ; lost for a moment: it may have turned around, so look wider from where it was
        thing := missed < 3 ? NearThing(shot, guessX - baseX, y - baseY, high ? 90 : 120, high, label) : NearThing(shot, x - baseX, y - baseY, 200, high, label)
        ; trees and rocks can have the colors of an animal. The word is always right above the middle of it,
        ; so a thing somewhere else is not the animal, and without the word it must be right where it should be by now
        if thing and (thing.w > 200 or (label ? Abs(thing.x - label.x / s) > 30 or Abs(thing.top - label.y * 1369 / shot.h - 14) > 45 : Abs(thing.x - guessX + baseX) > 45))
            thing := 0
        ; without its word it does not suddenly go up or down
        if quick and thing and !label and Abs(thing.top + thing.h * 0.45 - y + baseY) > 70
            thing := 0
        ; the crosshair was on this thing without a label, so it is not the animal
        if label
            blind := 0
        else if blind >= 2
            thing := 0
        if !thing and !label {
            if (missed += 1) > 8
                break
            ; what moves close to where it was is most likely the same animal
            ; not when any animal will do, as falling snow moves too
            if !quick and (missed = 1 or missed = 5) and moving := MovingThings(id, &shot) {
                best := 0, baseX := viewX * pxPerCount - 1280, baseY := viewY * pxPerCount - 684
                for q in moving
                    if (far := Abs(q.x + baseX - guessX) + Abs(q.y + baseY - y)) < 260 and (!best or far < best.far)
                        q.far := far, best := q
                if best {
                    x := best.x + baseX, y := (best.h > 200 ? best.y + best.h / 2 - 110 : best.y - best.h * 0.05) + baseY, speed := 0, track := [], lastAt := A_TickCount, high := 0
                    MoveMouseBy(Round(x / pxPerCount) - viewX, Round(y / pxPerCount) - viewY, id)
                    Pause2(SettleTime + 15, id)
                    continue
                }
            }
            ; search around where it should be by now, as the label only shows with the crosshair on it
            if missed > 1
                MoveMouseBy(Round((guessX - baseX - 1280 + [0, 0, 35, -35, 70, -70, 105, -105][missed]) / pxPerCount), Round((y - baseY - 684) / pxPerCount), id)
            Pause2(missed > 1 ? SettleTime + 15 : 40, id)
            continue
        }
        missed := 0, tries += 1
        nowX := (thing ? thing.x : label.x / s) + baseX
        ; the word only shows while the crosshair is on the animal, so this height is fine already
        nowY := (thing ? thing.top + thing.h * 0.45 : Max(684, label.y * 1369 / shot.h + 50)) + baseY
        ; the speed over the last half second, one look alone is too rough
        track.Push({ x: nowX, at: at })
        while track.Length > 2 and at - track[1].at > 550
            track.RemoveAt(1)
        speed := track.Length > 1 ? Max(-0.35, Min(0.35, (nowX - track[1].x) / Max(80, at - track[1].at))) : 0
        ; the word was seen a moment ago too, so that already tells how fast it goes
        known := tries = 1 and label and label.rank = rank and seenAt and at - seenAt >= 30 and at - seenAt < 250 and Abs(label.x / s + baseX - atX) < 60
        if known
            speed := Max(-0.35, Min(0.35, (label.x / s + baseX - atX) / (at - seenAt)))
        x := nowX, y := nowY, lastAt := at, high := thing ? thing.h : high
        off := x - baseX - 1280 + speed * (A_TickCount - at + ClickDelay), offY := y - baseY - 684
        EspAim(1280 + off, 684 + offY, rank, thing)
        ; how far the word itself will be from the crosshair
        sure := false
        if label and label.rank = rank {
            onIt := Max(onIt, Abs(label.x / s - 1280))
            sure := (tries >= 2 or known) and Abs(label.x / s - 1280 + speed * (A_TickCount - at + ClickDelay)) <= Min(90, onIt * 0.85)
            ; the game shoots the animal whose word shows
            if quick and Abs(label.x / s - 1280) <= 90
                sure := true
        }
        ; a fast one is hard to get right in the middle, so after a while a bit off is fine too
        wide := A_TickCount - start > 500 ? 0.32 : 0.2
        fineX := thing ? Max(9, Min(30, thing.w * wide)) : 22, fineY := thing ? Max(12, thing.h * 0.25) : 28
        if sure or ((tries >= 2 or known) and Abs(off) <= fineX and Abs(offY) <= fineY) {
            ; the label proves that nothing is in the way
            if label {
                Check(id)
                Click "Down"
                Sleep ClickHold
                Click "Up"
                EspShot()
                shotColors := { rank: rank, colors: MeanColors(shot, label) }
                LogRun("Fired at " Round(off) ", " Round(offY) " pixels off, animal speed " Round(speed * 1000) ", after " (A_TickCount - start) " ms")
                SaveShot(shot, rank)
                return true
            }
            if (blind += 1) > 6
                break
        }
        MoveMouseBy(Round((x - baseX - 1280 + speed * (A_TickCount - at + 90)) / pxPerCount), Round(offY / pxPerCount), id)
        ; a picture taken too soon still shows the old view
        Pause2(SettleTime + 15, id)
    }
    LogRun("Lost it while aiming (" (lostName ? "its word is gone" : blind > 6 ? "no label on it" : missed > 8 ? "walked away" : "took too long") ", " tries " looks)")
    SaveLost(rank)
    return false
}

; Looks at everything on the ground and then sweeps over the zone, for what stands in front of a
; wall. Shoots the first animal that is missing in the index
FindForIndex(id) {
    global seen := [], phase, viewX, viewY
    ; the first zone is right below you, even when zoomed out all the way
    rows := indexZone = 1 ? [330, 430] : [80, 160, 250, 340]
    steps := SweepWidth * 2 // SweepStep, what := "for " (pickMystery.Value ? "any animal" : JoinNames(indexNeed)) " (" Zones[indexZone].name ")"
    ; how many sweeps before it gives up, and after how many it gets less picky
    rounds := indexZone = 1 ? 100 : 152, perTurn := indexZone = 1 ? 2 : 3, rare := false
    for a in Animals
        rare := rare or (!pickMystery.Value and NeedsAnimal(a) and a.rank >= 12 and Zones[a.zone].name = "Subzero")
    loop {
        sweep := A_Index
        if sweep > rounds {
            if !rare
                break
            ; an Eternal or better can take very long to show up, so stay here and wait for it
            if Mod(sweep, rounds) = 1 {
                LogRun("Still looking for " JoinNames(indexNeed) ", they are rare")
                ViewTo(0, 0, id)
                AlignToIce(id)
                viewX := 0, viewY := 0, visited := []
            }
        }
        row := Mod(sweep - 1, rows.Length) + 1, py := rows[row], turn := (sweep - 1) // perTurn + 1
        phase := "Looking " (row = 1 ? "" : "lower (row " row " of " rows.Length ") ") what
        Say(phase)
        if sweep = 1
            visited := []
        if rank := TrySpawn(id)
            return Max(0, rank)
        if rank := VisitMoving(id, turn)
            return Max(0, rank)
        if rank := VisitThings(id, turn, visited)
            return Max(0, rank)
        side := viewX > 0 ? -1 : 1
        loop steps + 1 {
            ViewTo(side * (-SweepWidth + (A_Index - 1) * SweepStep), py, id)
            if rank := LookForIndex(id, turn)
                return Max(0, rank)
        }
        if Mod(sweep, rows.Length) = 0
            seen := []
    }
    throw HuntStop("Did not find " (pickMystery.Value ? "any animal" : JoinNames(indexNeed)) " in " Zones[indexZone].name)
}

; The missing animal this one looks like, or "". Labels also show through trees and walls, and
; then nothing under it looks like any animal, so it is left alone. The longer it takes, the
; more doubt is fine, as the colors are never exact
IndexPick(animal, turn, floor := 0) {
    ; floor = whose floor it stands on, as FloorUnder says
    home := Map(), missed := Map(), votes := Map(), before := 0, another := 0, need := 0, pictured := 0
    blind := false    ; a missing one of this rarity has no colors to compare with
    for a in Candidates(animal.rank)
        home[a.name] := a.zone
    for name in indexNeed
        missed[name] := true, blind := blind or (home.Has(name) and NoLooks.Has(name))
    for n, p in animal.votes {
        p /= animal.looks, at := home.Get(n, indexZone)
        if !missed.Has(n)
            another := Max(another, p)
        else
            need := Max(need, p)
        if at < indexZone {
            ; the zone before only counts when it clearly is one of its animals, so keep it apart
            if RealLooks.Has(n)
                before := Max(before, p)
            else
                pictured := Max(pictured, p)
        ; on the floor of this zone it is not one of the next zone. Only while it is picky, as later on a
        ; missing one that just scores low would be taken for it
        } else if !(floor = 1 and turn <= 2 and at > indexZone) {
            votes[n] := p
        }
    }
    ; an animal of the zone before, with colors from the game, looks like it the way only itself does
    ; Without colors of the missing one that never ends, so after a while the floor may overrule it
    if before >= KnownLike and before > need + 0.03 and !(blind and turn >= 6 and floor != -1)
        return ""
    ; one of the zone before that is only known from a picture counts too while the floor does not rule it
    ; out, when it looks much more like it
    if floor != 1 and !blind and turn < 6 and pictured > need + 0.1
        return ""
    ; on a floor of another zone it also has to look like the missing one. At every turn where the floor of
    ; this zone is known for sure, and for a while where it was only measured just now
    if floor = -1 and another > need + 0.1 and !blind and (KnownFloor(indexZone) or turn < 6)
        return ""
    if floor = 1 and pick := LastOneLeft(animal, votes, missed)
        return pick
    ; a missing one it has never seen: take what does not look like the others of that rarity
    new := "", like := 0
    for n, p in votes {
        if missed.Has(n) {
            if NoLooks.Has(n)
                new := n
        } else
            like := Max(like, p - (turn > 2 and !RealLooks.Has(n) ? 0.35 : 0))
    }
    if new != "" and like < 0.72
        return new
    top := 0, other := 0, need := 0, name := ""
    for n, p in votes {
        top := Max(top, p)
        ; an animal it only knows from a picture may look different here. If it keeps losing to one of
        ; those, it is worth a shot: then it learns how that one really looks
        if !missed.Has(n)
            other := Max(other, turn > 2 and !RealLooks.Has(n) ? p - 0.35 : p)
        else if p > need
            need := p, name := n
    }
    if top < 0.6
        return ""
    ; it looks exactly like the animal looked in the game before. Another one that is nearly as close
    ; is no reason to let it go, as a wrong shot costs less than missing it
    if need >= 0.93 and RealLooks.Has(name) and need - other >= -0.04
        return name
    return need - other >= (turn = 1 ? 0.03 : turn < 4 ? 0 : turn < 8 ? -0.04 : -0.1) ? name : ""
}

; The missing animal of this rarity that is left once the others are ruled out, or "". Only for one that
; stands on the floor of this zone, as then it is one of the animals that live here
LastOneLeft(animal, votes, missed) {
    name := "", best := 0, known := 0, others := 0, plain := ""
    for a in Candidates(animal.rank) {
        if a.zone != indexZone
            continue
        p := votes.Get(a.name, 0)
        if !missed.Has(a.name) {
            others += 1
            ; a picture from the menu says too little to rule one out, and one that looks like itself is it
            if !RealLooks.Has(a.name) or p >= KnownLike
                return ""
            known := Max(known, p)
        } else if !RealLooks.Has(a.name) and (name = "" or p > best)
            name := a.name, best := p
        if missed.Has(a.name) and NoLooks.Has(a.name)
            plain := a.name
    }
    ; everything of this rarity here is missing, so whatever it is, it is new. It still takes a second look
    ; and some likeness, as words show through trees too. Without colors there is nothing to compare
    if !others
        return animal.looks >= 2 and best >= 0.5 ? name : plain
    ; it takes a second look, and it has to look a bit like the missing one
    return animal.looks >= 2 and best >= 0.5 and best >= known - 0.15 ? name : ""
}

; Returns the rarity it shot, 0 to keep looking, or -1 when the scope closed
; top = how high the top of the walking animal is that the scope was pointed at, in the field
; still = the scope did not move, so there is nothing to wait for
; wide = how wide the big thing is that the scope was pointed at
LookForIndex(id, turn, top := "", still := false, wide := 0) {
    if spawn
        return TrySpawn(id)
    if !still
        Pause2(SettleTime, id)
    seenAt := A_TickCount, shot := Look(id)
    if ScreenKind(shot) != "scope" {
        if !InScope(id)
            return -1
        seenAt := A_TickCount, shot := Look(id)
    }
    label := FindLabel(shot)
    if !label or !NeedsRank(label.rank)
        return 0
    rank := label.rank, s := shot.w / 2560
    atX := viewX * pxPerCount + label.x / s - 1280, atY := viewY * pxPerCount + label.y * 1369 / shot.h - 684 + 50
    ; the word is right above that animal, and its feet were seen on the floor of this zone
    here := top != "" and Abs(label.y * 1369 / shot.h - 684 + viewY * pxPerCount - top + 14) < 40
    if pickMystery.Value {
        ; anything goes, as long as it stands in the area. Not forever, in case the floor was misread
        if turn < 6 and OnOtherFloor(shot, label)
            return 0
        LogRun("Going for the first one: " RankNames[rank])
        ; the game shoots the animal whose word shows, also when the crosshair is a bit beside it
        if Abs(label.x / s - 1280) <= 90 or SureShot(shot, label) or Abs(label.x / s - 1280) + 30 <= Min(200, wide) * 0.45 {
            FireAt(id, shot, label, "Fired at once, " Round(label.x / s - 1280) " pixels off")
            return rank
        }
        return AimThing(id, rank, label, seenAt, atX, atY) ? rank : 0
    }
    animal := Remember(rank, viewX + Round((label.x - shot.w / 2) / s / pxPerCount), viewY)
    floor := StandsOn(shot, label, here)
    ; take a few looks when it is not sure which one it is
    loop 3 {
        if animal.looks < 6
            Recognize(shot, label, animal)
        if (pick := IndexPick(animal, turn, floor)) or A_Index = 3
            break
        Pause2(60, id)
        seen1 := A_TickCount, shot := Look(id), label := FindLabel(shot)
        if !label or label.rank != rank
            break
        seenAt := seen1, atX := viewX * pxPerCount + label.x / s - 1280
        if here or floor != 1
            floor := StandsOn(shot, label, here)
    }
    Say(phase "`nSaw: " ListText(seen))
    if !pick
        return 0
    ; it is the one that is missing, but the floor is hard to read: look again before letting it go or not
    was := floor
    loop 2 {
        ; nothing to read it against when the floor of the zone is not known
        if floor or !zoneFloor
            break
        Pause2(60, id)
        seen1 := A_TickCount, shot := Look(id), now := FindLabel(shot)
        if !now or now.rank != rank
            break
        label := now, floor := StandsOn(shot, label, here)
        seenAt := seen1, atX := viewX * pxPerCount + label.x / s - 1280
    }
    ; with the floor known now, another one can be the better guess
    if floor != was and !(pick := IndexPick(animal, turn, floor))
        return 0
    ; animals of the zone before it can look the same. Not forever, in case the floor was misread
    if turn < 6 and floor = -1 {
        LogRun("Looks like " pick ", but it stands in another zone")
        return 0
    }
    LogRun("Index: going for " pick)
    return AimThing(id, rank, label, seenAt, atX, atY) ? rank : 0
}

; ---------- EVENT: THE GOBLIN MINE ----------
; You start it inside the mine. It melts gold until the tank is full, presses it into coins and does that again
; It never buys anything. The only things it clicks are what it melts and the X of a shop window, and it only presses E at
; the press

MineRounds(id) {
    global phase, pressed, mineSeen := A_TickCount, mineYaw := 0, mineSpeed := 0.32, mineEmpty
    failed := 0, mineEmpty := 0.5
    ; the first click has to land on Roblox: the mouse can still be on Start, or on another screen
    shot := Look(id), DllCall("SetCursorPos", "int", Round(shot.x + shot.w * 0.5), "int", Round(shot.y + shot.h * 0.35))
    if !InMine(id)
        throw HuntEnd("Stand inside the Goblin Mine first, then press Start")
    ; so that A_TimeIdleMouse only counts your own mouse, and not what the macro does with it
    InstallMouseHook true
    MineStuck(0, true), MineZoom(id), MineMeasure(id), known := false, lost := 0, early := true
    loop {
        Say(phase := "Melting gold for tank " pressed + 1)
        ; by the map when it sees where it is, and otherwise by the gold it sees. After a while it looks for its place again
        if lost < 4 and MineWhere(id, known) {
            if !(known := MineByMap(id, early)) {
                lost += 1
                continue
            }
            lost := 0, early := true, there := MineToPress(id), known := there != false
            ; it left a bit too early
            if there = "more" {
                early := false
                continue
            }
        } else {
            known := false
            if MineFill(id, lost < 4 ? 30000 : 0) = "again"
                continue
        }
        done := MinePress(id)
        if done = "more"
            continue
        if done {
            pressed += 1, RoundDone(), failed := 0
            Say((mineEmpty = 0.5 ? "Pressed a full tank into coins. Tanks: " : "Pressed the rest before the mine closes. Tanks: ") pressed)
        } else if (failed += 1) >= 3
            throw HuntStop("Could not get to the press")
    }
}

; Always the same distance of the camera: all the way out, where the walls hide a lot, and then a bit closer
MineZoom(id) {
    loop 30 {
        Click "WheelDown"
        Pause2(20, id)
    }
    Pause2(250, id)
    loop 4 {
        Click "WheelUp"
        Pause2(50, id)
    }
    Pause2(300, id)
}

; How far does the camera turn for every step of the mouse? That is different with other mouse settings. Once all the way
; around, until the first picture is there again
MineMeasure(id) {
    global MineTurn, rightHeld, mineTurnKnown
    if mineTurnKnown
        return
    MineLevel(id), MinePointer(), Pause2(150, id)
    first := MineView(MineLook(id)), list := [], most := 0
    rightHeld := true
    Click "Right Down"
    try {
        Pause2(60, id)
        ; 20 steps at a time. 240 times is once around with a very slow mouse
        while list.Length < 240 {
            DllCall("mouse_event", "uint", 1, "int", 20, "int", 0, "uint", 0, "uptr", 0)
            Pause2(34, id)
            now := MineView(MineLook(id)), d := 0
            for i, c in now
                o := first[i], d += Min(120, Abs((c >> 16 & 255) - (o >> 16 & 255)) + Abs((c >> 8 & 255) - (o >> 8 & 255)) + Abs((c & 255) - (o & 255)))
            list.Push(d / now.Length), most := Max(most, list[list.Length]), n := list.Length
            if at := MineCircle(list, most) {
                MineTurn := 360 / (at * 20), mineTurnKnown := true
                break
            }
        }
    } finally {
        Click "Right Up"
        rightHeld := false
    }
    LogRun(mineTurnKnown ? "The camera turns " Round(MineTurn, 3) " degrees for every step of the mouse" : "Could not measure how far the camera turns, so using " MineTurn)
}

; After how many steps the first picture came back. 0 = not yet. One picture alone can fool it: fire, smoke or a wall behind the
; camera change it. But after once around, everything comes by again in the same order
MineCircle(list, most) {
    n := list.Length, back := Max(8, Min(30, n // 3)), at := n - back - 2
    if at < 12
        return 0
    ; how much it differs that many steps later
    least := Off(at)
    if least > Off(at - 1) or least > Off(at + 1)
        return 0
    middle := 0, spread := 0
    for v in list
        middle += v / n
    for v in list
        spread += Abs(v - middle) / n
    ; and that picture itself has to be one of the closest
    closer := 0
    loop at - 6
        closer += A_Index > 5 and list[A_Index] < Min(list[at], list[at + 1], list[at - 1])
    if spread < 4 or least > spread * 0.4 or closer > at * 0.08
        return 0
    before := Off(at - 1), after := Off(at + 1)
    return at + (before - after) / (2 * Max(0.01, Max(before, after) - least))

    Off(p) {
        sum := 0
        loop back
            sum += Abs(list[A_Index] - list[A_Index + p]) / back
        return sum
    }
}

; Some spots of the upper part of the picture, to compare it with another one
MineView(shot) {
    list := []
    loop 50 {
        x := 160 + A_Index * 31
        loop 11
            list.Push(MinePixel(shot, x, 60 + A_Index * 26))
    }
    return list
}

; The tank at the right side of the window is only there in the mine
InMine(id) {
    loop 12 {
        if MineTank(Look(id)) >= 0
            return true
        Pause2(250, id)
    }
    return false
}

; Pieces of one color. test gets red, green and blue. Each piece has its middle, its sides and how many spots it has
MinePieces(shot, test, x0, y0, x1, y1, step := 8, cell := 24, least := 2, check := 0) {
    k := shot.h / 1009, cells := Map(), y := y0
    while y < y1 {
        row := shot.bits + Integer(y * k) * shot.w * 4, x := x0
        while x < x1 {
            px := Integer(shot.w / 2 + (x - 960) * k)
            if px >= 0 and px < shot.w {
                c := NumGet(row + px * 4, "uint")
                if test((c >> 16) & 255, (c >> 8) & 255, c & 255) {
                    key := (y // cell) * 200 + x // cell
                    if cells.Has(key)
                        v := cells[key], v[1] += 1, v[2] += x, v[3] += y
                    else
                        cells[key] := [1, x, y]
                }
            }
            x += step
        }
        y += step
    }
    if check
        for key in [cells*]
            if !check(shot, Mod(key, 200) * cell, key // 200 * cell, cell)
                cells.Delete(key)
    list := []
    for key in [cells*] {
        if !cells.Has(key)
            continue
        todo := [key], n := 0, sx := 0, sy := 0, l := 999, r := 0, t := 999, d := 0
        while todo.Length {
            q := todo.Pop()
            if !cells.Has(q)
                continue
            v := cells.Delete(q), n += v[1], sx += v[2], sy += v[3]
            cx := Mod(q, 200), cy := q // 200, l := Min(l, cx), r := Max(r, cx), t := Min(t, cy), d := Max(d, cy)
            for go in [-201, -200, -199, -1, 1, 199, 200, 201]
                todo.Push(q + go)
        }
        if n >= least
            list.Push({ x: sx / n, y: sy / n, l: l * cell, t: t * cell, w: (r - l + 1) * cell, h: (d - t + 1) * cell, n: n })
    }
    return list
}

; Is it really gold in this bit of the picture? Bright gold is, but the orange of gold in the shade can be a crate or a rail
; too. Only gold has blue crystal right next to it
MineGoldCell(shot, x0, y0, cell) {
    k := shot.h / 1009, lit := 0, blue := 0, y := y0 - 6
    while y <= y0 + cell + 6 {
        row := shot.bits + Integer(y * k) * shot.w * 4, x := x0 - 6
        while x <= x0 + cell + 6 {
            px := Integer(shot.w / 2 + (x - 960) * k)
            if px >= 0 and px < shot.w {
                c := NumGet(row + px * 4, "uint"), cr := (c >> 16) & 255, cg := (c >> 8) & 255, cb := c & 255
                if cb > 110 and cb > cr * 1.2 and cg < cb * 0.82 and cr > 35 {
                    if (blue += 1) > 1
                        return true
                } else if IsLitGold(cr, cg, cb) and (lit += 1) > 5
                    return true
            }
            x += 5
        }
        y += 5
    }
    return false
}

; Gold in the shade is much darker. Wood has less green in it, lit stone more blue
; Also the darker orange of gold in the shade
IsMineGold(r, g, b) => IsLitGold(r, g, b) or (r > 118 and b < r * 0.5 and g > r * 0.5 and g < r * 0.82)

IsLitGold(r, g, b) => (r > 172 or (r > 128 and b < r * 0.31 and g < r * 0.74)) and b < r * 0.42 and g > r * 0.56 and g < r * 0.89 and g > b * 1.7

IsArrow(r, g, b) => r > 105 and r < 195 and b < 40 and g > r * 0.77 and g < r * 1.04

IsPressRed(r, g, b) => r > 125 and g < 55 and b < 50

MinePixel(shot, x, y) {
    k := shot.h / 1009
    return Pixel(shot.bits, shot.w, shot.h, shot.w / 2 + (x - 960) * k, y * k)
}

; The same, but for what stays at the right side of the window
MineSide(shot, x, y) {
    k := shot.h / 1009
    return Pixel(shot.bits, shot.w, shot.h, shot.w - (1920 - x) * k, y * k)
}

; How full the tank is: 0 to 1, or -1 when it is not there. It is only there inside the mine
MineTank(shot) {
    ; the white of a movie looks like a full tank, but there is no Shop button then
    if !MineBasket(shot)
        return -1
    full := 0, empty := 0, y := 312
    loop 68 {
        c := MineSide(shot, 1847, y), r := (c >> 16) & 255, g := (c >> 8) & 255, b := c & 255
        if r > 190 and g > 130 and r >= g and g >= b
            full += 1
        else if r > 50 and r < 125 and g > r * 0.42 and g < r * 0.75 and b < g
            empty += 1
        y += 5
    }
    return full + empty >= 58 ? full / (full + empty) : -1
}

; The green basket of the Goblin Shop at the left. It is at the camp and in the mine, but not while the gun is out
MineBasket(shot) {
    n := 0
    loop 7 {
        y := 660 + A_Index * 6
        loop 7 {
            c := At(shot, SideX(shot, 42 + A_Index * 6), SideY(shot, y - 60)), r := (c >> 16) & 255, g := (c >> 8) & 255, b := c & 255
            n += g > 185 and r < 205 and b < g - 60
        }
    }
    return n >= 14
}

; Lets go of everything, except the keys that are given
MineKeys(keep*) {
    MineSteps(keep*)
    MineFlame(false)
}

; Only the walking, the flame stays as it is
MineSteps(keep*) {
    for key in ["w", "a", "s", "d", "Space"] {
        stay := false
        for other in keep
            stay := stay or other = key
        if stay
            MineHold(key)
        else if GetKeyState(key) and !GetKeyState(key, "P")
            Send "{" key " up}"
    }
}

MineHold(key) {
    if !GetKeyState(key)
        Send "{" key " down}"
}

; What stands in front of you: how much of the way is taken on the left, straight on and on the right (0 to 30). Wood, barrels,
; columns and ice have other colors than the floor. Thin or dark things it does not see
MineLanes(shot) {
    lanes := []
    for side in [-0.24, 0, 0.24] {
        n := 0
        loop 6 {
            ahead := 0.12 + A_Index * 0.06
            loop 5 {
                p := MineSpot(ahead, side + (A_Index - 3) * 0.035, 0.03), c := MinePixel(shot, p.x, p.y), cr := (c >> 16) & 255, cg := (c >> 8) & 255
                n += (cr > 42 and cr > cg * 1.13) or ((c & 255) > 190 and cg > 130)
            }
        }
        lanes.Push(n)
    }
    return lanes
}

; Is something in your hand? Then its box at the bottom has a white frame
MineHolds(shot) {
    loop 800 {
        x := 559 + A_Index, n := 0
        for y in [942, 950, 958, 966, 974, 982] {
            c := MinePixel(shot, x, y)
            if (c & 255) < 215 or ((c >> 8) & 255) < 215 or ((c >> 16) & 255) < 215
                break
            n += 1
        }
        if n = 6
            return true
    }
    return false
}

; Without the flamethrower in your hand nothing melts. It is the first one at the bottom
MineEquip(shot, id) {
    static at := 0, empty := 0, times := 0, rest := 0
    if A_TickCount - at < 600 or A_TickCount < rest
        return
    at := A_TickCount
    if MineHolds(shot)
        return (empty := times := 0)
    if (empty += 1) < 2
        return
    empty := 0
    if (times += 1) > 3 {
        times := 0, rest := A_TickCount + 30000
        return
    }
    LogRun("The flamethrower is not in your hand. Pressing 1")
    MineTap("1", id), Pause2(300, id)
}

MineTap(key, id, ms := 60) {
    Check(id)
    Send "{" key " down}"
    try
        Sleep ms
    finally
        Send "{" key " up}"
}

; Holds the left button, or lets go of it. The flame goes to where the pointer is, so x and y say where that has to be
MineFlame(on, shot := 0, x := 960, y := 400) {
    global mineLit, mineAimX, mineAimY
    static held := false
    if on or held
        mineLit := A_TickCount
    if !on {
        if held
            Click "Up"
        held := false
        return
    }
    ; not over the buttons at the sides
    k := shot.h / 1009, x := Max(260, Min(1660, x)), y := Max(130, Min(880, y)), mineAimX := x, mineAimY := y
    DllCall("SetCursorPos", "int", Round(shot.x + shot.w / 2 + (x - 960) * k), "int", Round(shot.y + y * k))
    DllCall("mouse_event", "uint", 1, "int", 1, "int", 0, "uint", 0, "uptr", 0)
    DllCall("mouse_event", "uint", 1, "int", -1, "int", 0, "uint", 0, "uptr", 0)
    if !held and WinActive(Roblox) and MineTank(shot) >= 0 {
        Click "Down"
        held := true
    }
}

; How far the mouse has to move to get something at this place in the middle
MineFar(x) => ATan((x - 960) / 720) * 57.2958 / MineTurn

; Remembers where it was in the mine, a few seconds back
MineInside() {
    global mineIn
    MineWalked()
    if !mineIn.Length or A_TickCount - mineIn[mineIn.Length].at > 1000
        mineIn.Push({ x: mineX, y: mineY, at: A_TickCount })
    if mineIn.Length > 4
        mineIn.RemoveAt(1)
}

; It walked out through the entrance: back to where it was before that
MineReturn(id) {
    global mineBack := true, mineOut
    LogRun("That was the way out. Going back into the mine")
    home := mineIn[1], q := MineTo(home), mineOut := mineYaw + q.turn + 180, from := A_TickCount, side := "d"
    MineTurnBy(q.turn, id), MineKeys("w"), MineStuck(0, true)
    try {
        while A_TickCount - from < 8000 {
            Pause2(60, id)
            shot := Look(id)
            if MineHome(shot)
                throw HuntEnd("Stopped: you are not in the mine any more. " Tally())
            if MineTank(shot) >= 0 {
                ; and a bit further, away from the entrance
                MineGo(id, 1500, "w")
                return
            }
            if MineStuck(shot) {
                side := side = "d" ? "a" : "d", till := A_TickCount + 700
                MineKeys("w", side), MineTap("Space", id, 90)
                while A_TickCount < till
                    Pause2(50, id)
                MineKeys("w"), MineStuck(0, true)
            }
        }
    } finally
        MineKeys(), mineBack := false
}

; Looks at the game, and ends the macro when you are not in the mine any more
; How dark it is around you, in the last seconds. 100: all black. Between the high steps and the wall it is
MineDark(shot := 0, ms := 4000) {
    static list := []
    if !shot {
        sum := 0, count := 0, first := A_TickCount
        for p in list
            if A_TickCount - p.at < ms
                sum += p.dark, count += 1, first := Min(first, p.at)
        ; it has to have looked for nearly all of that time
        return count > 2 and A_TickCount - first > ms * 0.8 ? sum / count : -1
    }
    if list.Length and A_TickCount - list[list.Length].at < 400
        return
    dark := 0, count := 0
    loop 22 {
        x := 960 + (A_Index - 11.5) * 60
        loop 12 {
            y := 504 + (A_Index - 6.5) * 60
            if Abs(x - 960) < 130 and Abs(y - 504) < 130
                continue
            c := MinePixel(shot, x, y), count += 1, dark += Max((c >> 16) & 255, (c >> 8) & 255, c & 255) < 60
        }
    }
    list.Push({ at: A_TickCount, dark: 100 * dark / count })
    if list.Length > 14
        list.RemoveAt(1)
}

MineLook(id) {
    global mineSeen
    shot := Look(id), MineDark(shot)
    if MineShop(shot) {
        ; the flame can still be on: let go of the button where there is nothing to click
        DllCall("SetCursorPos", "int", Round(shot.x + shot.w * 0.5), "int", Round(shot.y + shot.h * 0.05)), Pause2(30, id)
        MineKeys()
        LogRun("A shop window is open. Closing it")
        ClickAt(shot, 1280 + 512 * 1.357 * shot.h / 1009 * 1920 / shot.w, 148 * 1.357)
        Pause2(700, id)
        shot := Look(id)
    }
    ; when the mine closes it sends you back to the main game. It has to stop before it does anything there
    if (redAt := MineLastMinute(shot)) and A_TickCount - redAt > 57500
        throw HuntEnd("The mine closed. " Tally())
    if MineTank(shot) >= 0
        mineSeen := A_TickCount, MineCount(shot), MineInside()
    else if MineHome(shot) or (redAt and A_TickCount - redAt > 50000 and A_TickCount - mineSeen > 900)
        throw HuntEnd(redAt ? "The mine closed. " Tally() : "Stopped: you are not in the mine any more. " Tally())
    else if A_TickCount - mineSeen > 900 and mineIn.Length and !mineBack and MineBasket(shot)
        MineReturn(id)
    else if A_TickCount - mineSeen > 10000
        throw HuntEnd("Stopped: the mine closed, or you left it. Go back in and press Start")
    return shot
}

; Does the number above the tank change? Only when gold comes in, so this shows right away if the flame does anything
MineCount(shot) {
    global mineGainAt
    static old := []
    now := [], changed := 0, y := 249
    loop 14 {
        x := 1797
        loop 54 {
            c := MineSide(shot, x, y), now.Push((c & 255) > 205 and ((c >> 8) & 255) > 205 and ((c >> 16) & 255) > 205)
            if old.Length >= now.Length
                changed += now[now.Length] != old[now.Length]
            x += 2
        }
        y += 2
    }
    old := now
    if changed > 12
        mineGainAt := A_TickCount
}

; The window of the Goblin Shop: a green bar over its whole width at the top, with a red X at its right end
MineShop(shot) {
    ; below the chain that hangs over the upper part of the bar
    green := 0
    for y in [165, 178]
        loop 9 {
            c := MinePixel(shot, 760 + A_Index * 65, y), r := (c >> 16) & 255, g := (c >> 8) & 255, b := c & 255
            green += g > 140 and g > r + 25 and g > b + 60
        }
    if green < 15
        return false
    ; the X is orange at the top and red at the bottom
    red := 0
    loop 8
        for y in [160, 165, 170] {
            c := MinePixel(shot, 1446 + A_Index * 5, y)
            red += ((c >> 16) & 255) > 200 and ((c >> 8) & 255) < 130 and (c & 255) < 90
        }
    return red >= 12
}

; Jumping against a wall moves the picture up and down, so it looks like walking. But then the same picture comes back again
; and again, and while walking it never does
MineHops(shot, reset := false) {
    static seen := [], hits := 0
    if reset {
        seen := [], hits := 0
        return false
    }
    now := A_TickCount, spots := []
    loop 14 {
        x := 260 + A_Index * 95
        loop 11 {
            y := 100 + A_Index * 65
            if Abs(x - 960) < 230 and y > 200 and y < 800
                continue
            spots.Push(MinePixel(shot, x, y))
        }
    }
    while seen.Length and now - seen[1].at > 2500
        seen.RemoveAt(1)
    back := false, most := spots.Length * 0.12
    for old in seen {
        if now - old.at < 600
            break
        diff := 0
        for i, c in spots {
            o := old.spots[i]
            if Abs((c >> 16 & 255) - (o >> 16 & 255)) + Abs((c >> 8 & 255) - (o >> 8 & 255)) + Abs((c & 255) - (o & 255)) > 14 and (diff += 1) > most
                break
        }
        if diff <= most {
            back := true
            break
        }
    }
    hits := back ? hits + 1 : Max(0, hits - 1), seen.Push({ at: now, spots: spots })
    return hits >= 3
}

; Did the picture stay the same while walking? Then something is in the way
MineStill(shot, reset := false) {
    static old := [], since := 0, at := 0
    if reset or A_TickCount - at > 1500
        old := [], since := A_TickCount
    if A_TickCount - at < 200 and !reset
        return A_TickCount - since
    at := A_TickCount, now := [], diff := 0
    loop 14 {
        x := 260 + A_Index * 95
        loop 11 {
            y := 100 + A_Index * 65
            if Abs(x - 960) < 230 and y > 200 and y < 800
                continue
            c := MinePixel(shot, x, y), now.Push(c)
            if old.Length >= now.Length {
                o := old[now.Length]
                diff += Abs((c >> 16 & 255) - (o >> 16 & 255)) + Abs((c >> 8 & 255) - (o >> 8 & 255)) + Abs((c & 255) - (o & 255)) > 9
            }
        }
    }
    if !old.Length or diff >= now.Length * 0.2
        old := now, since := A_TickCount
    return A_TickCount - since
}

; Is it walking against something? The picture stays the same then
MineStuck(shot, reset := false) {
    static old := [], same := 0, at := 0
    if reset {
        old := [], same := 0, at := A_TickCount
        return false
    }
    if A_TickCount - at < 200
        return same >= 2
    at := A_TickCount, now := [], diff := 0
    loop 14 {
        x := 260 + A_Index * 95
        loop 11 {
            y := 100 + A_Index * 65
            ; not your character and the flame in the middle
            if Abs(x - 960) < 230 and y > 200 and y < 800
                continue
            c := MinePixel(shot, x, y), now.Push(c)
            if old.Length >= now.Length {
                o := old[now.Length]
                diff += Abs((c >> 16 & 255) - (o >> 16 & 255)) + Abs((c >> 8 & 255) - (o >> 8 & 255)) + Abs((c & 255) - (o & 255)) > 9
            }
        }
    }
    ; walking changes about everything, standing still nearly nothing
    same := old.Length and diff < now.Length * 0.2 ? same + 1 : 0
    old := now
    return same >= 2
}

; Around whatever is in the way: jump, and to the side. The next time to the other side
MineAround(id) {
    static side := "d", times := 0, at := 0, x := 0, y := 0
    MineWalked()
    ; still at the same place as last time: then further around it, and in the end away from it
    if A_TickCount - at > 9000 or (mineX - x) ** 2 + (mineY - y) ** 2 > 0.8
        times := 0
    times += 1, at := A_TickCount, x := mineX, y := mineY, side := side = "d" ? "a" : "d"
    LogRun("Something is in the way. Going around it" (times > 1 ? ", try " times : ""))
    switch times {
        case 1: MineGo(id, 800, "w", side)
        case 2: MineGo(id, 1000, "w", side)
        case 3: MineGo(id, 450, "s"), MineGo(id, 1000, side), MineGo(id, 500, "w", side)
        case 4: MineGo(id, 450, "s"), MineGo(id, 1700, side), MineGo(id, 500, "w")
        default: MineGo(id, 700, "s"), MineTurnBy(side = "d" ? 130 : -130, id), MineGo(id, 1700, "w"), times := 0
    }
    MineWalked(), MineKeys("w"), at := A_TickCount
    MineStuck(0, true)
    return times != 1
}

; Walks and jumps for a moment. Pushing against something is no use. True when it got through
MineGo(id, ms, keys*) {
    light := MineDark(, 1600) > 60
    MineWalked(), MineKeys(keys*), MineStuck(0, true), MineHops(0, true)
    from := A_TickCount, jumped := 0, free := true
    while A_TickCount - from < ms and free {
        if A_TickCount - jumped > 420
            jumped := A_TickCount, MineTap("Space", id, 90)
        Pause2(60, id)
        shot := MineLook(id), free := !MineStuck(shot) and !(MineHops(shot) and !light)
        ; out of the dark: that is far enough
        if light and (now := MineDark(, 1600)) >= 0 and now < 42
            break
    }
    MineWalked()
    return free
}

; Turns the camera until something at this place is in the middle. Not for small bits, while walking
MineFace(x, id, least := 70) {
    if Abs(x - 960) < least
        return false
    MinePointer(), TurnCamera(Round(Max(-150, Min(150, MineFar(x)))), 0, id)
    return true
}

; All the gold it sees, with where it is on the ground. Not the press, the tank and the buttons
; With a wall behind you the camera is close, and then your yellow shirt looks like gold. Rocks have gray crystal in between
MineSelf(shot, g, top, low, w) {
    if Abs(g.x - 960) > 110 or low < 520 or top > 600
        return false
    warm := 0, gray := 0
    loop 12 {
        y := top + (low - top) * (A_Index - 0.5) / 12
        loop 12 {
            c := MinePixel(shot, g.x + w * ((A_Index - 0.5) / 12 - 0.5), y), cr := (c >> 16) & 255, cg := (c >> 8) & 255, cb := c & 255
            warm += cr > 95 and cr > cb * 1.35 and cr > cg * 1.05, gray += cb > cr * 0.72 and cb > 70
        }
    }
    return warm > 85 and gray < 32
}

; Sees the press standing there, also before it used it: a yellow roof with something red right below. Remembers where that is
MineSeePress(shot) {
    static at := 0, yaw := 0, x := 0, y := 0, seenAt := 0
    if A_TickCount - at < (mineZone ? 2500 : 700) and Abs(mineYaw - yaw) < (mineZone ? 90 : 30)
        return
    at := A_TickCount, yaw := mineYaw
    ; nothing else in the mine has a yellow like its roof. It stands right below that
    roof := 0
    for q in MinePieces(shot, IsArrow, 130, 40, 1770, 900, 6, 18, 2)
        if q.n >= 10 and q.w <= q.h * 2 and q.h <= q.w * 2 and (!roof or q.n > roof.n)
            roof := q
    if !roof or roof.y + roof.h > 850
        return
    g := MineGround(roof.x, roof.y + roof.h), a := mineYaw / 57.2958
    nowX := mineX + g.ahead * Sin(a) + g.side * Cos(a), nowY := mineY + g.ahead * Cos(a) - g.side * Sin(a)
    if g.far < 3.5 and A_TickCount - seenAt < 6000 and (nowX - x) ** 2 + (nowY - y) ** 2 < 0.5 {
        global mineZone
        ; after pressing it stays away further for a while
        if mineZone and A_TickCount < mineZone.over and mineZone.size > 4
            mineZone.x := nowX, mineZone.y := nowY
        else {
            if !mineZone
                LogRun("There is the press, distance " Round(g.far, 2) ". Leaving out the gold on the steps around it")
            mineZone := { x: nowX, y: nowY, size: 3.6, over: A_TickCount + 90000 }
        }
    }
    x := nowX, y := nowY, seenAt := A_TickCount
}

; The steps with the gold it can not get are all around the press, and after pressing it knows where that is
MineNearPress(x, y) {
    if !mineZone or A_TickCount > mineZone.over
        return false
    if (mineZone.x - x) ** 2 + (mineZone.y - y) ** 2 < mineZone.size
        return true
    ; gold up on a step looks further away than it is. So what is behind the press from here counts too
    cx := mineZone.x - mineX, cy := mineZone.y - mineY, dx := x - mineX, dy := y - mineY, long := Sqrt(dx * dx + dy * dy)
    along := (cx * dx + cy * dy) / Max(0.01, long)
    return along > 0.8 and along < long and Abs(cx * dy - cy * dx) / Max(0.01, long) < 1.7
}

; Gold it only sees, that is not on its map: is it worth walking there?
MineReachable(q) {
    a := mineYaw / 57.2958
    return !q.fire and !q.high and !MineNearPress(mineX + q.ahead * Sin(a) + q.side * Cos(a), mineY + q.ahead * Cos(a) - q.side * Sin(a))
}

MineRocks(shot) {
    rocks := [], red := MinePieces(shot, IsPressRed, 0, 40, 1780, 800, 12, 24, 35), roofs := []
    ; the press: from the number above its yellow roof down to its foot
    for p in MinePieces(shot, IsArrow, 130, 40, 1770, 900, 8, 24, 5)
        if p.n >= 7 and p.w <= p.h * 2.1 and p.h <= p.w * 2.1
            roofs.Push(p)
    for q in MinePieces(shot, IsMineGold, 115, 50, 1770, 890, 8, 24, 4, MineGoldCell) {
        for p in red
            if q.x > p.l - 40 and q.x < p.l + p.w + 40 and q.y > p.t - 60 and q.y < p.t + p.h + 60
                continue 2
        for p in roofs
            if Abs(q.x - p.x) < Max(45, p.w * 0.8) and q.y > p.y - Max(60, p.h * 1.5) and q.y < p.y + Max(75, p.h * 1.7)
                continue 2
        ; how big it really is, with the distance of the ground under it. The orange edge of the round pads, the glow on the
        ; pillars and the stream of gold are much lower than a rock
        g := MineGround(q.x, q.t + q.h), size := 720 / Max(0.3, g.ahead * Cos(MineTilt / 57.2958) + 1.05)
        ; and sparks or lit stone are only gold here and there
        ; what is left of a rock that did not melt all the way is small, and there is still gold in it
        small := q.h < size * 0.16 and q.h > size * 0.048 and g.far < 2 and !(Abs(q.x - 960) < 45 and q.y > 440 and q.y < 610)
        if (q.h < size * 0.16 and !small) or q.w < size * (small ? 0.055 : 0.07) or q.w > q.h * 4 or q.n * 64 < q.w * q.h * 0.07 or (g.far < 0.6 and q.n < (small ? 4 : 32))
            continue
        ; your character in the light of the flame
        if g.far < 0.25 and q.h < size * 0.27 and Abs(q.x - 960) < 40
            continue
        ; fire has a nearly white middle, and the round pads a light blue one
        hot := 0, blue := 0
        loop 100 {
            c := MinePixel(shot, q.l + q.w * (Mod(A_Index - 1, 10) + 0.5) / 10, q.t + q.h * ((A_Index - 1) // 10 + 0.5) / 10)
            hot += ((c >> 16) & 255) > 247 and ((c >> 8) & 255) > 215 and (c & 255) > 90
            blue += (c & 255) > 215 and ((c >> 8) & 255) > 185 and ((c >> 16) & 255) < 235
        }
        if blue >= 12 and q.w > q.h * 1.25
            continue
        ; rocks next to each other
        parts := Max(1, Min(4, Round(q.w / size / 0.45)))
        loop parts {
            nth := A_Index - 1, x := q.l + q.w * (A_Index - 0.5) / parts, low := q.t + q.h, found := false
            ; exactly how low it goes
            while !found and low > q.t + q.h - 28 {
                low -= 4
                loop 9 {
                    c := MinePixel(shot, x + (A_Index - 5) * q.w / parts / 10, low)
                    if IsMineGold((c >> 16) & 255, (c >> 8) & 255, c & 255) {
                        found := true
                        break
                    }
                }
            }
            g := MineGround(x, low + 10)
            ; sparks right at your character have no crystal
            near := g.far < 0.3 and q.n < 60
            ; real gold has gray crystal around it. Your character and the fire are much brighter, and the stream of gold,
            ; the press, the columns and the round pads have no crystal
            gold := 0, crystal := 0, azure := 0, bright := 0, lit := 0, pure := 0, redder := 0, ice := 0
            loop 14 {
                yy := q.t + (low - q.t) * (A_Index - 0.5) / 14
                loop 14 {
                    c := MinePixel(shot, q.l + q.w * (nth + (A_Index - 0.5) / 14) / parts, yy), cr := (c >> 16) & 255, cg := (c >> 8) & 255, cb := c & 255
                    if IsMineGold(cr, cg, cb)
                        gold += 1, bright += IsLitGold(cr, cg, cb), lit += cr > 247, pure += cr > 222 and cb < 40
                    else if cb > 115 and cb > cr * 1.2 and cg < cb * 0.8 and cr > 35
                        crystal += 1, azure += 1
                    else if cr > 95 and cb > 85 and Abs(cr - cb) < 75 and cg > cr * 0.62 and cg < Max(cr, cb) * 1.05 and Max(cr, cg, cb) < 215
                        crystal += 1
                    else if cr > 130 and cg < cr * 0.56
                        redder += 1
                    else if cb > 215 and cg > 185 and cr < 235
                        ice += 1
                }
            }
            burns := hot >= 10 or lit > gold * 0.2
            ; orange in the shade can be wood or a lamp too, but only gold has blue crystal in between
            if !burns and bright < gold * 0.3 and azure < 5
                continue
            if azure < 8 and (q.n < 7 or (near and (crystal < 20 or q.n < 30)))
                continue
            if small and (burns or crystal < 8 or gold < 14 or ice > 14 or redder > 9 or (gold < 20 and azure < 8))
                continue
            if !burns and (crystal < 4 or pure > gold * 0.55 or redder > 48 or (ice > 23 and redder > 7))
                continue
            g.x := x, g.y := q.y, g.fire := burns, g.high := !burns and MineHigh(shot, x, low, q.w / parts, q.h), g.small := small, g.tiny := q.h < size * 0.1, g.low := low, g.l := q.l + q.w * nth / parts, g.t := q.t, g.w := q.w / parts, g.h := q.h
            if burns or !MineSelf(shot, g, q.t, low, q.w / parts)
                rocks.Push(g)
        }
    }
    return rocks
}

; The way along the rocks with the least walking: tries every rock as the first one, always goes on to the nearest one
; from there, and takes the shortest way. Gives the first 5 of it. going = it is walking to the one ahead already
; It sticks to the one it goes to until that is melted or can not be reached. Then it looks again what is the best from there,
; so that it does not walk past gold it only saw on the way
MineKeepWay(rocks, going) {
    global minePlan
    way := []
    for m in minePlan {
        found := 0
        for q in rocks
            if q.rock = m
                found := q
        ; the map was started anew: the one at the same place
        if !found
            for q in rocks
                if (q.rock.x - m.x) ** 2 + (q.rock.y - m.y) ** 2 < (m = minePlan[1] ? 0.16 : 0.1)
                    found := q
        for q in way
            if found = q
                found := 0
        if found
            way.Push(found)
    }
    ; something is in the way to it: then it may well be a different one
    if way.Length and !MineWall(way[1]) and way[1].far < 4 {
        minePlan := [way[1].rock]
        return [way[1]]
    }
    way := MineRoute(rocks, going), minePlan := way.Length ? [way[1].rock] : []
    return way
}

; The game draws a thin black line around gold that is close or that burns, on top of the fire and the smoke. From a point inside
; of it, 24 lines go outwards until they meet that black. Gives its middle and how big it is, or 0 when there is no such line
MineEdge(shot, x, y, reach) {
    static ways := 0
    if !ways {
        ways := []
        loop 24
            ways.Push([Cos((A_Index - 1) * 0.261799), Sin((A_Index - 1) * 0.261799)])
    }
    k := shot.h / 1009, bits := shot.bits, w := shot.w, h := shot.h, half := w / 2, hits := 0, sx := 0, sy := 0, area := 0, far := 0
    gold := 0, blue := 0, ice := 0, seen := 0, low := 0, missed := 0
    for way in ways {
        r := 2, found := 0
        while r < reach {
            px := Integer(half + (x + way[1] * r - 960) * k), py := Integer((y + way[2] * r) * k)
            if px < 0 or py < 0 or px >= w or py >= h
                break
            c := NumGet(bits, (py * w + px) * 4, "uint")
            if (c & 255) < 26 and (c >> 8 & 255) < 24 and (c >> 16 & 255) < 26 {
                found := r
                break
            }
            if !(r & 3) {
                cr := c >> 16 & 255, cg := c >> 8 & 255, cb := c & 255, seen += 1
                ; gold, gold that glows white, and the blue crystal around it
                if (cr > 100 and cb < cr * 0.62 and cg > cr * 0.45 and cg < cr * 0.92) or (cr > 200 and cg > 175 and cb > 90 and cr > cb + 6)
                    gold += 1
                else if cb > 165 and cg > cb * 0.68 and cr < cb
                    ice += 1
                else if cb > 50 and cb > cr * 1.04 and cr > 24 and cg < cb * 1.04
                    blue += 1
            }
            r += 1
        }
        if !found {
            ; it can not be closed any more
            if (missed += 1) > 4
                return 0
            continue
        }
        hits += 1, sx += way[1] * found, sy += way[2] * found, area += found * found, far := Max(far, found), low := Max(low, y + way[2] * found)
    }
    size := Sqrt(area / hits)
    ; round enough, and gold or its crystal in it. The more complete the line is, the less that matters
    if size < 5 or far > size * 2.3 or ice > seen * 0.35 or gold + blue < seen * (hits > 22 ? 0.12 : 0.3) or gold < seen * (hits > 22 ? 0.015 : 0.06)
        return 0
    return { x: x + sx / hits, y: y + sy / hits, hits: hits, size: size, low: low }
}

; Looks for it around a place. wide = how many pixels the distance to the camera is there, most = how far away from that place
MineOre(shot, x, y, wide, most := 0.15, big := 0.24) {
    static spots := 0
    if !spots {
        spots := []
        for ring in [0, 1, 2, 3, 4, 5]
            loop ring ? ring * 6 : 1
                a := (A_Index - 1) * 6.2832 / Max(1, ring * 6), spots.Push([Cos(a) * ring * 0.03, Sin(a) * ring * 0.03, ring * 0.03])
    }
    best := 0, tried := 0, k := shot.h / 1009
    for s in spots {
        if s[3] > most + 0.001 or tried > 14 or (best and s[3] > best.ring + 0.001)
            break
        px := x + s[1] * wide, py := y + s[2] * wide, sx := Integer(shot.w / 2 + (px - 960) * k), sy := Integer(py * k)
        if sx < 0 or sy < 0 or sx >= shot.w or sy >= shot.h
            continue
        c := NumGet(shot.bits, (sy * shot.w + sx) * 4, "uint"), cr := c >> 16 & 255, cg := c >> 8 & 255, cb := c & 255
        ; only from a point that can be gold or crystal
        if s[3] and !((cr > 100 and cb < cr * 0.62 and cg > cr * 0.45) or (cr > 200 and cg > 175 and cb > 90) or (cb > 50 and cb > cr * 1.04 and cr > 24 and cg < cb * 1.04 and !(cb > 165 and cg > cb * 0.68)))
            continue
        tried += 1
        if !(e := MineEdge(shot, px, py, wide * big))
            continue
        ; once more from its own middle, that is more exact
        if f := MineEdge(shot, e.x, e.y, wide * big)
            e := f
        e.ring := s[3], e.part := e.size / wide, e.wide := wide
        if !best or e.size > best.size * 1.2
            best := e
    }
    return best
}

; Looks for the black line around gold it knows, where that has to be now. When it is there, it knows exactly where the gold is
; and how big, also in the middle of the fire
MineWatch(m, shot, most := 0.09) {
    g := MineTo(m), a := MineTilt / 57.2958, deep := (g.ahead + Cos(a) + 0.05) * Cos(a) + (Sin(a) + 0.03) * Sin(a)
    if deep < 0.35
        return 0
    wide := 720 / deep, spot := MineSpot(g.ahead, g.side, 0.07), x := spot.x + m.mx * wide, y := spot.y + m.my * wide
    if x < 150 or x > 1770 or y < 60 or y > 925 or !(e := MineOre(shot, x, y, wide, most))
        return 0
    MineFound(m, e)
    return e
}

; That is where it is
MineFound(m, e) {
    p := MineGround(e.x, e.low + 4), b := mineYaw / 57.2958
    m.x := mineX + p.ahead * Sin(b) + p.side * Cos(b), m.y := mineY + p.ahead * Cos(b) - p.side * Sin(b)
    m.now := m.sized := minePicture, m.at := A_TickCount, m.missed := m.lost := 0, m.px := e.x, m.py := e.y, m.size := e.part
    spot := MineSpot(p.ahead, p.side, 0.07), m.mx := (e.x - spot.x) / e.wide, m.my := (e.y - spot.y) / e.wide
}

; In the picture, so it can walk there without turning the camera
MineInView(q) {
    if q.far > 2.6 or A_TickCount - q.rock.at > 2500
        return false
    spot := MineSpot(q.ahead, q.side, 0.06)
    return spot.x > 200 and spot.x < 1720 and spot.y > 100 and spot.y < 850
}

; The keys for the eight ways to walk, from straight ahead to the right all the way around
MineWays := [["w"], ["w", "d"], ["d"], ["s", "d"], ["s"], ["s", "a"], ["a"], ["w", "a"]]

; The keys that walk that way, in degrees from straight ahead. It keeps the ones it holds as long as they are about right
MineTowards(turn) {
    static last := 0
    if Abs(Mod(turn - last * 45 + 36180, 360) - 180) > 31
        last := Mod(Round(turn / 45) + 8, 8)
    return MineWays[last + 1]
}

MineRoute(rocks, going := false) {
    best := [], least := 1e9
    count := Min(5, rocks.Length)
    for first in rocks {
        if first.far > 5
            continue
        way := [first], used := Map(first, true)
        ; turning takes time too, and it should not change its mind all the time
        long := first.far * 1.7 + (MineInView(first) ? 0 : 1.2 + Abs(first.turn) / 600) + MineWall(first) - (going and Abs(first.turn) < 14 ? 0.5 : 0) - (first.rock.size and first.rock.size < 0.045 and first.far < 1 ? 0.6 : 0), at := first
        while way.Length < count {
            near := 0, nearest := 1e9
            for q in rocks
                if !used.Has(q) and (d := Sqrt((q.ahead - at.ahead) ** 2 + (q.side - at.side) ** 2)) < nearest
                    nearest := d, near := q
            used[near] := true, way.Push(near), at := near
            ; what is in reach from there costs no walking. What comes later counts less, as it plans again on the way
            long += Max(0, nearest - MineReach) * 0.7 ** (way.Length - 1)
        }
        if long < least
            least := long, best := way
    }
    return best
}

; Is there something on the way to it that it walked against before? That counts as this much walking
MineWall(to) {
    i := mineWalls.Length, cost := 0
    while i > 0 {
        p := mineWalls[i]
        if A_TickCount > p.over
            mineWalls.RemoveAt(i)
        else {
            w := MineTo(p), along := (w.ahead * to.ahead + w.side * to.side) / Max(0.01, to.far)
            if along > -0.05 and along < to.far and Abs(w.ahead * to.side - w.side * to.ahead) / Max(0.01, to.far) < 0.28
                cost := Min(2, cost + 1)
        }
        i -= 1
    }
    return cost
}

; Where this place in the picture is on the ground, seen from your character: how far ahead, how far to the side, how far
; away and how far to turn. 1 = as far as the camera is from your character. Only right with the tilt of MineLevel. high = when
; it is not on the ground
MineGround(x, y, high := 0) {
    a := MineTilt / 57.2958, dy := y - 504
    long := (Sin(a) + 0.1 - high) / Max(20, 720 * Sin(a) + dy * Cos(a))
    ahead := long * (720 * Cos(a) - dy * Sin(a)) - Cos(a) - 0.05, side := long * (x - 960)
    return { ahead: ahead, side: side, far: Sqrt(ahead * ahead + side * side), turn: DllCall("msvcrt\atan2", "double", side, "double", ahead, "cdecl double") * 57.2958 }
}

; The other way around: where this place on the ground is in the picture, high = how far above the ground
MineSpot(ahead, side, high := 0) {
    a := MineTilt / 57.2958, up := Sin(a) + 0.1 - high, out := ahead + Cos(a) + 0.05
    deep := out * Cos(a) + up * Sin(a), down := up * Cos(a) - out * Sin(a)
    return { x: 960 + side / Max(0.1, deep) * 720, y: 504 + down / Max(0.1, deep) * 720 }
}

; Tilts the camera the same every time, so that the distances are right: all the way down, and then up a bit
MineLevel(id) {
    ; not while you move the mouse yourself
    loop 40 {
        if A_TimeIdleMouse > 400
            break
        Pause2(100, id)
    }
    mineCam.off := false, from := A_TickCount
    TurnCamera(0, 500, id)
    Pause2(60, id)
    TurnCamera(0, -Round((80 - MineTilt) / (MineTurn * 0.745)), id)
    mineCam.flat := mineCam.looks := mineCam.few := 0, mineCam.at := A_TickCount
    if A_TimeIdleMouse < A_TickCount - from
        mineCam.off := true
    Pause2(120, id)
}

; Turns the camera this many degrees and remembers it
; Turning moves the mouse pointer a bit each time. After a few turns it can be on another screen, and then the next click brings
; another window to the front. So it goes back to the middle before that
MinePointer() {
    pt := Buffer(8, 0), at := Buffer(8, 0), rc := Buffer(16, 0)
    if !(h := WinActive(Roblox))
        return
    DllCall("GetCursorPos", "ptr", pt), DllCall("ClientToScreen", "ptr", h, "ptr", at), DllCall("GetClientRect", "ptr", h, "ptr", rc)
    w := NumGet(rc, 8, "int"), t := NumGet(rc, 12, "int"), x := NumGet(pt, 0, "int") - NumGet(at, 0, "int"), y := NumGet(pt, 4, "int") - NumGet(at, 4, "int")
    if x < w * 0.13 or x > w * 0.87 or y < t * 0.12 or y > t * 0.8
        DllCall("SetCursorPos", "int", Round(NumGet(at, 0, "int") + w * 0.5), "int", Round(NumGet(at, 4, "int") + t * 0.35))
}

MineTurnBy(turn, id) {
    ; what is drawn would hang in the wrong place while the picture turns
    if espList.Has("goal")
        espList.Delete("goal")
    MinePointer()
    MineWalked()
    global mineYaw
    steps := Round(turn / MineTurn), mineYaw += steps * MineTurn, from := A_TickCount
    TurnCamera(steps, 0, id)
    ; the mouse was moved meanwhile: that turned the camera too
    if A_TimeIdleMouse < A_TickCount - from
        mineCam.off := true
}

; Adds up how far it walked since the last time, for its own place on the map
MineWalked() {
    global mineX, mineY, mineWalk, mineWentX, mineWentY
    now := A_TickCount, went := Min(1500, now - mineWalk) / 1000 * mineSpeed, a := mineYaw / 57.2958
    front := (GetKeyState("w") ? 1 : 0) - (GetKeyState("s") ? 1 : 0), right := (GetKeyState("d") ? 1 : 0) - (GetKeyState("a") ? 1 : 0)
    if front and right
        went *= 0.707
    mineX += went * (front * Sin(a) + right * Cos(a)), mineY += went * (front * Cos(a) - right * Sin(a)), mineWalk := now
    mineWentX += went * (front * Sin(a) + right * Cos(a)), mineWentY += went * (front * Cos(a) - right * Sin(a))
}

; Puts the gold of this picture on the map, and uses what it knew already to correct its own place. Gives how much of the
; way it thought it walked was true
; Is this gold up on a stone step? The fire does not get up there. The steps are light gray and brown, the floor of the mine is
; green or blue
MineSorted(list, value) {
    i := 1
    while i <= list.Length and list[i] < value
        i += 1
    list.InsertAt(i, value)
}

MineHigh(shot, x, low, w, h) {
    ; the stone below it, twice, and on both sides. The numbers come from 384 marked ores,
    ; also from floor in the warm light of the lamps
    size := 720 / Max(0.3, MineGround(x, low + 10).ahead * Cos(MineTilt / 57.2958) + 1.05), wide := Min(w, size * 0.35)
    greens := [], blues := [], lights := []
    for at in [[x, low + size * 0.05, wide], [x, low + size * 0.09, wide], [x - w / 2 - size * 0.1, low + size * 0.02, size * 0.1], [x + w / 2 + size * 0.1, low + size * 0.02, size * 0.1]] {
        rs := gs := bs := n := 0
        loop 3 {
            yy := at[2] + (A_Index - 2) * 5
            if yy > 890 or yy < 40
                continue
            loop 9 {
                xx := at[1] + (A_Index - 5) * at[3] / 9
                if xx < 120 or xx > 1770
                    continue
                c := MinePixel(shot, xx, yy), rs += (c >> 16) & 255, gs += (c >> 8) & 255, bs += c & 255, n += 1
            }
        }
        n := Max(1, n), rs := Max(1, rs / n), gs := Max(1, gs / n), bs := Max(1, bs / n)
        MineSorted(greens, gs / rs), MineSorted(blues, bs / gs), MineSorted(lights, Max(rs, gs, bs) / 100)
    }
    return greens[2] * -3.808 + greens[3] * -2.971 + blues[2] * 4.865 + blues[3] * 2.875 + lights[3] * 3.96 + lights[2] * 3.17 + h / size * 8.078 + (-11.372) > 0
}

; Too flat for 5 seconds: no gold in the upper part of the picture in all that time, although it saw enough of it
MineFlat() => mineCam.flat and A_TickCount - mineCam.flat > 5000 and mineCam.looks > 3 and mineCam.looks >= (mineCam.looks + mineCam.few) * 0.4

MineLearn(shot, id) {
    global mineX, mineY, mineSpeed, minePicture, mineMap, mineSure, mineBurn
    static lastX := 0, lastY := 0, lost := 0, went := 0, real := 0, odd := 0
    MineWalked(), MineSeePress(shot)
    a := mineYaw / 57.2958, seen := [], now := minePicture += 1, rocks := []
    if !mineMap.Length
        lastX := mineX, lastY := mineY, went := 0, real := 0
    all := MineRocks(shot), high := 9999, gold := 0
    for q in all
        if !q.fire
            gold += 1, high := Min(high, q.low)
    ; looking down as it should, gold far away is at the top of the picture. When all of it is lower, the camera is too flat
    if gold and high < 200
        mineCam.flat := mineCam.looks := mineCam.few := 0
    else if gold >= 3
        mineCam.flat := mineCam.flat ? mineCam.flat : A_TickCount, mineCam.looks += 1
    else if mineCam.flat
        mineCam.few += 1
    for q in all
        if q.far < 3.5
            q.ex := q.ahead * Sin(a) + q.side * Cos(a), q.ey := q.ahead * Cos(a) - q.side * Sin(a), rocks.Push(q)
    ; where it really is: the place from which most of the rocks fit the ones it knows. It may have walked against something
    goX := mineX - lastX, goY := mineY - lastY, step := Sqrt(goX * goX + goY * goY), room := 0.3 + step, tries := [[0, 0]]
    close := 0
    for q in rocks
        close += q.far < 2.6 and !q.fire
    for q in rocks {
        q.fits := []
        if q.far > (close < 3 ? 3.5 : 2.6) or q.fire
            continue
        for m in mineMap {
            ox := m.x - mineX - q.ex, oy := m.y - mineY - q.ey
            if Abs(ox) < room + 0.3 and Abs(oy) < room + 0.3 {
                q.fits.Push([ox, oy])
                if ox * ox + oy * oy < room * room and tries.Length < 60
                    tries.Push([ox, oy])
            }
        }
    }
    most := 0, fixX := 0, fixY := 0
    for o in tries {
        sum := 0, count := 0, sx := 0, sy := 0, weight := 0
        for q in rocks {
            nearest := wide := 0.1 + 0.07 * q.far, hit := 0
            for f in q.fits
                if (d := Sqrt((f[1] - o[1]) ** 2 + (f[2] - o[2]) ** 2)) < nearest
                    nearest := d, hit := f
            if hit
                part := (1 - nearest / wide) / (0.5 + q.far), sum += part, count += 1, sx += hit[1] * part, sy += hit[2] * part, weight += part
        }
        sum -= 0.1 * Sqrt(o[1] ** 2 + o[2] ** 2)
        if count > 1 and sum > most and weight
            most := sum, fixX := sx / weight, fixY := sy / weight
    }
    mineX += fixX, mineY += fixY
    ; the flame hides the rock that burns, so it is aimed at from memory. A correction by other rocks must not move that aim
    ; Only when it did not get as far as it thinks, because something is in the way, that is real
    if mineBurn {
        back := step > 0.005 ? Max(-step, Min(0, (fixX * goX + fixY * goY) / step)) / step : 0
        mineBurn.x += (fixX - back * goX) * 0.85, mineBurn.y += (fixY - back * goY) * 0.85
    }
    if most
        mineSure := A_TickCount
    ; none of what it sees fits, although it knows gold here: a wall pushes the camera close to you, or something hides it.
    ; That picture does not go on the map
    here := 0
    for m in mineMap
        if m.seen > 2 and (g := MineTo(m)).far < 1.8 and g.ahead > -0.2 and (spot := MineSpot(g.ahead, g.side, 0.06)).x > 220 and spot.x < 1680 and spot.y > 90 and spot.y < 780
            here += 1
    odd := here > 1 and !most ? odd + 1 : 0
    ; how much of the way it really went
    moved := -1
    if step > 0.01 and most
        went += step, real += ((mineX - lastX) * goX + (mineY - lastY) * goY) / step
    if went > 0.12
        moved := Max(0, real / went), went := 0, real := 0
    if moved > 0.6
        mineSpeed := Max(0.24, Min(0.45, mineSpeed * (1 + (Min(1.6, moved) - 1) * 0.3)))
    lastX := mineX, lastY := mineY
    for q in rocks {
        q.x9 := mineX + q.ahead * Sin(a) + q.side * Cos(a), q.y9 := mineY + q.ahead * Cos(a) - q.side * Sin(a), q.old := 0
        nearest := 0.14 + q.far * 0.12
        for m in mineMap
            if (d := Sqrt((m.x - q.x9) ** 2 + (m.y - q.y9) ** 2) - (m.skip > A_TickCount ? 0.06 : 0)) < nearest
                nearest := d, q.old := m
        seen.Push(q)
    }
    ; nothing fits any more, so the map is wrong. Start a new one
    close := 0, known := 0
    for q in seen
        if q.far < 1.8 and !q.fire
            close += 1, known += q.old ? 1 : 0
    lost := close >= 3 and known * 4 < close ? lost + 1 : 0, checks := 0
    if lost >= 3 {
        LogRun("The map does not fit any more. Starting a new one")
        mineMap := [], lost := 0
        for q in seen
            q.old := 0
    }
    for q in seen {
        m := q.old
        ; what burns can be a rock it knows, but never a new one
        ; and the fire is still there for a moment after it stopped
        if q.fire or (!m and odd and odd < 12) or (!m and q.far < 1 and A_TickCount - mineLit < 900) {
            ; the black line around it tells that it is gold, also in the fire
            wide := 720 / Max(0.35, q.ahead * Cos(MineTilt / 57.2958) + 1.05), e := 0
            if q.far < 0.9 and !odd and m != mineBurn and (checks += 1) < 3
                e := MineOre(shot, q.x, (q.t + q.low) / 2, wide, 0.06)
            if !e {
                if m
                    m.missed := 0, m.hot := now
                continue
            }
            p := MineGround(e.x, e.low + 4), q.x9 := mineX + p.ahead * Sin(a) + p.side * Cos(a), q.y9 := mineY + p.ahead * Cos(a) - p.side * Sin(a), m := 0, nearest := 0.13
            for v in mineMap
                if (d := Sqrt((v.x - q.x9) ** 2 + (v.y - q.y9) ** 2)) < nearest
                    nearest := d, m := v
            if m and m.now = now
                continue
            q.x := e.x, q.low := e.low, q.t := e.y * 2 - e.low, q.high := false
        }
        if !m
            mineMap.Push(m := { x: q.x9, y: q.y9, seen: 0, missed: 0, tries: 0, skip: 0, now: 0, at: 0, hot: 0, lost: 0, lit: 0, px: 0, py: 0, mx: 0, my: 0, size: 0, sized: 0, done: 0, small: false, tiny: false, high: 0 })
        else {
            ; what is closer is measured better
            part := q.far < 1 ? 0.5 : 0.25
            m.x += (q.x9 - m.x) * part, m.y += (q.y9 - m.y) * part
        }
        m.seen += 1, m.missed := 0, m.lost := 0, m.now := now, m.at := A_TickCount, m.px := q.x, m.small := q.small, m.tiny := q.tiny
        ; one look can be wrong, so it counts them
        if q.far < 2.5
            m.high := Max(-3, Min(5, m.high + (q.high ? 1 : -1)))
        ; the front one of a pile, not the middle of all of it
        g := MineGround(q.x, q.low), m.py := Max((q.t + q.low) / 2, q.low - 0.12 * 720 / Max(0.3, g.ahead * Cos(MineTilt / 57.2958) + 1.05))
    }
    ; the gold that burns, and what it did not see close by although it should
    if mineBurn
        MineWatch(mineBurn, shot)
    checks := 0
    for m in mineMap
        if m.now != now and m != mineBurn and m.seen > 1 and MineTo(m).far < 0.75 and (checks += 1) < 4
            MineWatch(m, shot, 0.06)
    ; what should be in the picture and is not there any more is gone
    ; when it sees other gold it knows around here, the view is free
    free := 0
    for m in mineMap
        free += m.now = now and m.seen > 3 and MineTo(m).far < 1.8
    i := mineMap.Length
    while i > 0 {
        m := mineMap[i], g := MineTo(m)
        if A_TickCount - m.at > 12000
            mineMap.RemoveAt(i)
        else if m.now != now and m.hot != now {
            spot := MineSpot(g.ahead, g.side, 0.06)
            if g.far < 1.8 and g.ahead > -0.5 and spot.x > 220 and spot.x < 1680 and spot.y > 90 and spot.y < 780
                if m.done or (m.skip < A_TickCount and (m.missed += 1) >= (m.seen > 3 ? 5 : 3) and (!minePlan.Length or minePlan[1] != m or A_TickCount - m.at > (g.far > 1 ? 3000 : free > 1 ? 650 : 1200)))
                    mineMap.RemoveAt(i)
        }
        i -= 1
    }
    return moved
}

; Where something on the map is, seen from your character
MineTo(m) {
    dx := m.x - mineX, dy := m.y - mineY, a := mineYaw / 57.2958
    ahead := dx * Sin(a) + dy * Cos(a), side := dx * Cos(a) - dy * Sin(a)
    return { ahead: ahead, side: side, far: Sqrt(ahead * ahead + side * side), turn: DllCall("msvcrt\atan2", "double", side, "double", ahead, "cdecl double") * 57.2958, rock: m }
}

; ---------- THE MAP OF THE MINE ----------
; The mine is the same every time, so it has a map of it. 1 = as far as the camera is from your character, x goes to the right
; and y goes up. In the drawing every sign is a square of 0.08: # = wall, I = something high, the flame does not get past it,
; o = something low, g = gold, . = free floor
MineAtlas := {
    x: -2.44, y: -1.24,
    floor: [
        "##################################################################",
        "##################################################################",
        "######################################o###########################",
        "##################################oooo..ooooo#####################",
        "################################oooooo..ooooIII###################",
        "##############################...oooooo.ooooIIIo.#################",
        "#############################....oooooo...ooIIIg..################",
        "############################......ooooo...ooooII...###############",
        "############################......oooo.....oooIIoo..##############",
        "###########################..........................#############",
        "###########################....................oo.....############",
        "###########################.....................o.oo..oo##########",
        "###########################.......................oo..Ioo#########",
        "##########################............................IIgg########",
        "##########################............oo..............IIgg########",
        "#######...##############....oo........oo...............oooo#######",
        "######.....................oooo..........oo............ooooo######",
        "#####......................oooo.....gg...oo............oooooo#####",
        "####........................oo......gg...oogg.....g....oooooo#####",
        "###.....................................oo.g......gg...ooooooo####",
        "##.....................................................oooooooo###",
        "#............................II........................oooo.ooo###",
        "#............................II........................ooo..ggo###",
        "#....................................................oo.....g..###",
        "#....................II.................I............oo....o...###",
        "#....IIIII..........III...........oo...IIIg...............oo...###",
        "##...IIIIIIII.......III..........oooo...Iggg.........gg.....o..###",
        "##..IIIIIIIII......IIIII.........ooo..........gg.....gg...oog..###",
        "##..IIIIIIIII......IIIIIo.........oo..................oooooogg.###",
        "##..oIIIIIIII......IIIIIooo.....o..................oo..o..oo...###",
        "##..IIIIIIIII......IIIIIoooo.....oooo..............oo.....o....###",
        "##..IIIIIIIII......IIIII.oo........oo......oo......oo.....I....###",
        "##...IIIIIIII......IIIII...........................oo....III...###",
        "##...IIIIIIIo........I...............I...........ggoo....oIoggo###",
        "##.....oooooo.......................II..o........ggoo....oooogo###",
        "##.....oooooo....oo.oo..............II..o................oooooo###",
        "##.....oooooo...ooo.oo...............goo..................ooooo###",
        "##.....goo...........ooo...II.........oo.....II...........oooII###",
        "####.................oooo..II.........o.......Ioo.........oooII###",
        "######..........gg...ooo...II...................oo....gg..ooooI###",
        "#######..........g....................................gg.ooooo####",
        "#######oooo.......ooo................oo...................ooo#####",
        "########ooooo.....oo.................o.....o............Iogo######",
        "########oooooo............oo...............o...........IIIgg######",
        "#########oooo..............ooo..............gg....oo...II.o#######",
        "#########oogo........gg......g..............gg....oo......########",
        "##########oIIooo.....gg.....gg....................gg..ooo#########",
        "###########IIoooo.................................g....o##########",
        "############oooooo.....................................###########",
        "#############ooooo....................................############",
        "##############oggoooo............................ooog#############",
        "###############ogooooo.......o.........oo........oII##############",
        "################oooooo......oo..................ooII##############",
        "#################ooogooo........................ooI###############",
        "##################oggoooo....................ooooo################",
        "####################ooIIo....................oooo#################",
        "#######################IIgg.............gIIIooooo#################",
        "#########################go..gII........ggIIoooo##################",
        "############################ggI###.....###########################",
        "##################################################################"
    ],
    ; the round lights on the floor. By those it sees where it is
    pads: [
        [1.194, 0.43], [0.026, -0.96], [0.506, 0.679], [0.956, -0.889], [0.849, 1.434], [-0.112, 0.503],
        [2.157, 0.884], [2.024, 0.158], [-1.404, -0.132], [1.59, -0.536], [1.883, 2.351], [1.202, 2.827],
        [0.053, 1.735], [-0.702, 1.419], [-1.887, 1.058]
    ],
    ; the gold down on the floor, with how high its middle is, in the order of a round through the whole mine: from one to the next
    ; it is never far. Not the gold up on the steps
    gold: [
        [-0.087, -1.089, 0.056], [-0.399, -0.984, 0.043], [-0.807, -0.766, 0.065], [-1.142, -0.485, 0.06], [-1.522, -0.104, 0.07],
        [-1.831, 0.636, 0.07], [-1.06, 0.394, 0.043], [-0.698, -0.102, 0.04], [-0.084, -0.144, 0.04], [0.607, 0.636, 0.045],
        [0.96, 1.458, 0.055], [0.495, 2.131, 0.06], [1.044, 2.056, 0.062], [1.606, 2.021, 0.044], [1.342, 2.996, 0.07],
        [2.127, 2.417, 0.07], [2.406, 1.731, 0.07], [2.423, 1.286, 0.066], [1.891, 1.425, 0.04], [1.318, 1.357, 0.05],
        [1.562, 0.852, 0.045], [1.99, 0.362, 0.04], [2.471, 0.875, 0.059], [2.252, 0.088, 0.05], [1.604, -0.197, 0.052],
        [1.748, -0.546, 0.04], [1.16, -0.026, 0.04], [0.816, -1.033, 0.07]
    ],
    ; how big each of them looks when all of it is there, in thousandths
    size: [57, 66, 66, 60, 60, 58, 75, 78, 68, 76, 69, 70, 55, 78, 65, 62, 72, 67, 76, 67, 74, 74, 57, 53, 72, 50, 72, 65],
    ; what the flame does not get past, and how big it is
    high: [
        [1.21, 0.52, 0.06], [0.53, 0.78, 0.06], [0.95, -1, 0.06], [0.8, 1.52, 0.06], [0.04, -1.07, 0.06], [2.25, 0.95, 0.05],
        [2.07, 0.06, 0.06], [-0.2, 0.5, 0.07], [-1.47, -0.19, 0.06], [1.65, -0.63, 0.06], [1.95, 2.46, 0.06], [1.3, 2.92, 0.06],
        [-0.05, 1.8, 0.06], [-0.7, 1.53, 0.07], [-0.6, -0.95, 0.09], [2.57, 0.5, 0.08], [1.2, 3.12, 0.1], [-0.72, 1.08, 0.16],
        [-0.72, 1.3, 0.16], [-1.6, 1.05, 0.17], [-1.6, 1.3, 0.17], [-1.85, 1.05, 0.2], [-1.85, 1.35, 0.2]
    ],
    ; the number above the press
    sign: { x: -0.65, y: 1.06, z: 0.29 },
    ; where to stand for the press, and where the camera looks then
    press: { x: -0.585, y: 0.885, yaw: 48 }
}

; The floor as squares, from the bottom left: 0 = something stands there, 1 = free, 2 = free, but right next to something
MineFloor() {
    static made := 0
    if made
        return made
    rows := MineAtlas.floor, wide := StrLen(rows[1]), list := [], walls := [], tight := []
    loop rows.Length
        loop parse, rows[rows.Length + 1 - A_Index]
            list.Push(A_LoopField = "." ? 1 : 0), walls.Push(A_LoopField = "#" ? 1 : 0)
    for k, free in list
        if free and !(list[k - 1] and list[k + 1] and list[k - wide] and list[k + wide])
            tight.Push(k)
    for k in tight
        list[k] := 2
    return made := { list: list, walls: walls, wide: wide, rows: rows.Length, change: 1, shut: [] }
}

; The number of the square at this place
MineSquare(x, y) {
    f := MineFloor()
    return Max(0, Min(f.rows - 1, Integer((y - MineAtlas.y) / 0.08))) * f.wide + Max(0, Min(f.wide - 1, Integer((x - MineAtlas.x) / 0.08))) + 1
}

MineOpen(x, y) => MineFloor().list[MineSquare(x, y)]

; Something is there that is not on the map, or only for a while: it goes around that from now on
MineShut(x, y, size := 0.075, ms := 90000) {
    f := MineFloor(), here := MineSquare(mineX, mineY)
    loop 25 {
        dx := Mod(A_Index - 1, 5) - 2, dy := (A_Index - 1) // 5 - 2, k := MineSquare(x + dx * 0.08, y + dy * 0.08), at := MineMiddle(k)
        if (at.x - x) ** 2 + (at.y - y) ** 2 > size * size or !f.list[k] or k = here
            continue
        f.shut.Push({ k: k, was: f.list[k], over: A_TickCount + ms }), f.list[k] := 0, f.change += 1
    }
}

; What was in the way a while ago may be gone
MineReopen(all := false) {
    f := MineFloor(), i := f.shut.Length
    while i > 0 {
        if all or A_TickCount > f.shut[i].over
            f.list[f.shut[i].k] := f.shut[i].was, f.shut.RemoveAt(i), f.change += 1
        i -= 1
    }
}

; The place in the middle of a square
MineMiddle(k) {
    f := MineFloor()
    return { x: MineAtlas.x + (Mod(k - 1, f.wide) + 0.5) * 0.08, y: MineAtlas.y + ((k - 1) // f.wide + 0.5) * 0.08 }
}

; How far it is to walk from every square to the closest of these squares, around everything that stands in the way. 10 is one
; square further. Close to something counts more, so it keeps some distance
MineField(goals) {
    f := MineFloor(), free := f.list, n := f.wide, field := [], list := [], i := 0
    loop free.Length
        field.Push(99999)
    for k in goals
        field[k] := 0, list.Push(k)
    while i < list.Length {
        k := list[i += 1], far := field[k]
        for to in [k + 1, k - 1, k + n, k - n]
            if (kind := free[to]) and far + (cost := kind = 1 ? 10 : 15) < field[to]
                field[to] := far + cost, list.Push(to)
        ; at an angle only when it does not cut a corner
        for to in [k + n + 1, k + n - 1, k - n + 1, k - n - 1]
            if (kind := free[to]) and far + (cost := kind = 1 ? 14 : 21) < field[to] and free[A_Index < 3 ? k + n : k - n] and free[A_Index & 1 ? k + 1 : k - 1]
                field[to] := far + cost, list.Push(to)
    }
    return field
}

; How far it still is from this place, by such a field. 10 = one square
MineLeft(field, x, y) {
    f := MineFloor(), a := (x - MineAtlas.x) / 0.08 - 0.5, b := (y - MineAtlas.y) / 0.08 - 0.5, i := Floor(a), j := Floor(b), best := 99999
    for ring in [0, 1, 3] {
        dj := -ring
        while dj <= 1 + ring {
            di := -ring
            while di <= 1 + ring {
                u := i + di, v := j + dj
                if u >= 0 and v >= 0 and u < f.wide and v < f.rows and (far := field[v * f.wide + u + 1]) < 99999
                    best := Min(best, far + 10 * Sqrt((a - u) ** 2 + (b - v) ** 2) * (ring ? 2 : 1))
                di += 1
            }
            dj += 1
        }
        if best < 99999
            break
    }
    return best
}

; Does the flame get from here to there? Only the statues, the press and the thick posts stop it. It goes over barrels, fences
; and ice. A statue leans over the light next to it, so everything from its foot to the light is in the way. part = 1 is about
; the edge of it, and with more there is some room
MineClear(x, y, u, v, part := 1) {
    static tall := 0
    if !tall {
        tall := []
        for h in MineAtlas.high {
            light := 0
            for p in MineAtlas.pads
                if (p[1] - h[1]) ** 2 + (p[2] - h[2]) ** 2 < 0.029
                    light := p
            if !light
                tall.Push([h[1], h[2], h[3] * 0.8])
            else
                loop 4
                    tall.Push([h[1] + (light[1] - h[1]) * (A_Index - 1) / 3, h[2] + (light[2] - h[2]) * (A_Index - 1) / 3, 0.06])
        }
    }
    return MineFree(tall, x, y, u, v, part)
}

; Can the camera see that place from here, when it looks in this direction (in radians)? Otherwise the pointer would be on what
; stands in front of it, and the flame would go there. The heads of the statues lean over the lights on the floor
MineSight(x, y, a, u, v) {
    static tall := 0
    if !tall {
        tall := []
        for h in MineAtlas.high {
            tall.Push(h)
            for p in MineAtlas.pads
                if (p[1] - h[1]) ** 2 + (p[2] - h[2]) ** 2 < 0.03
                    tall.Push([(h[1] + p[1]) / 2, (h[2] + p[2]) / 2, 0.06], [h[1] * 0.2 + p[1] * 0.8, h[2] * 0.2 + p[2] * 0.8, 0.045])
        }
    }
    ; the first half of the way it looks over everything
    x -= 0.75 * Sin(a), y -= 0.75 * Cos(a)
    return MineFree(tall, x + (u - x) * 0.5, y + (v - y) * 0.5, u, v, 1)
}

; Is there a wall between the camera and that place? They are higher than the camera
MineHidden(u, v) {
    f := MineFloor(), a := mineYaw / 57.2958, x := mineX - 0.75 * Sin(a), y := mineY - 0.75 * Cos(a), long := Max(0.01, Sqrt((u - x) ** 2 + (v - y) ** 2)), t := 0.1
    while t < long - 0.15 {
        if f.walls[MineSquare(x + (u - x) * t / long, y + (v - y) * t / long)]
            return true
        t += 0.07
    }
    return false
}

; Is none of these things in the straight line between two places? part = how much of their size counts
MineFree(things, x, y, u, v, part) {
    dx := u - x, dy := v - y, long := Max(0.0001, dx * dx + dy * dy)
    for h in things {
        t := Max(0, Min(1, ((h[1] - x) * dx + (h[2] - y) * dy) / long))
        if (x + t * dx - h[1]) ** 2 + (y + t * dy - h[2]) ** 2 < (h[3] * part) ** 2
            return false
    }
    return true
}

; Which of the eight ways to walk gets it there soonest without turning the camera: 0 = straight ahead, 2 = to the right and so on.
; It keeps the one it has as long as that is about as good. -1 when there is none
MineHeading(field, keep := -1) {
    best := -1, least := 99999, here := MineOpen(mineX, mineY)
    loop 8 {
        n := A_Index - 1, a := (mineYaw + n * 45) / 57.2958, dx := Sin(a) * 0.045, dy := Cos(a) * 0.045, went := 0
        loop 3 {
            if here and !MineOpen(mineX + dx * A_Index, mineY + dy * A_Index)
                break
            went := A_Index
        }
        if !went
            continue
        cost := MineLeft(field, mineX + dx * went, mineY + dy * went) + (3 - went) * 5 - (n = keep ? 2.5 : 0)
        if cost < least
            least := cost, best := n
    }
    return best
}

; The round lights on the floor: a light blue middle with an orange ring. Looks in these parts of the picture (left, top, right,
; bottom), or in all of it
MinePads(shot, parts := 0) {
    static ways := 0
    if !ways {
        ways := []
        loop 24
            ways.Push([Cos((A_Index - 1) * 0.261799), Sin((A_Index - 1) * 0.261799)])
    }
    k := shot.h / 1009, bits := shot.bits, w := shot.w, h := shot.h, half := w / 2, spots := [], pads := []
    for part in parts ? parts : [[118, 66, 1806, 925]] {
        y := part[2], goX := parts ? 4 : 6, goY := parts ? 3 : 5
        while y < part[4] {
            x := part[1], row := Integer(y * k) * w
            while x < part[3] {
                c := NumGet(bits, (row + Integer(half + (x - 960) * k)) * 4, "uint")
                if (c & 255) > 244 and (c >> 8 & 255) > 238 and (cr := c >> 16 & 255) > 95 and cr < 212 {
                    ; next to one it already has?
                    hit := 0
                    for s in spots
                        if x - s.r < 14 and s.l - x < 14 and y - s.b < 12 and s.t - y < 12 {
                            hit := s
                            break
                        }
                    if hit
                        hit.l := Min(hit.l, x), hit.r := Max(hit.r, x), hit.t := Min(hit.t, y), hit.b := Max(hit.b, y), hit.n += 1, hit.sx += x, hit.sy += y
                    else
                        spots.Push({ l: x, r: x, t: y, b: y, n: 1, sx: x, sy: y })
                }
                x += goX
            }
            y += goY
        }
    }
    for s in spots {
        if s.n < 3 or s.r - s.l > 330 or s.b - s.t > 260
            continue
        cx := s.sx / s.n, cy := s.sy / s.n
        loop 2 {
            ring := 0, rays := 0, l := 9999, rr := 0, t := 9999, b := 0
            for way in ways {
                r := 2, last := 0, off := 0
                while r < 200 {
                    px := Integer(half + (cx + way[1] * r - 960) * k), py := Integer((cy + way[2] * r) * k)
                    if px < 0 or py < 0 or px >= w or py >= h
                        break
                    c := NumGet(bits, (py * w + px) * 4, "uint"), cr := c >> 16 & 255, cg := c >> 8 & 255, cb := c & 255
                    if cb > 200 and cg > 175 and cr < 225 and cb > cr
                        last := r, off := 0
                    else if (off += 1) > 3 + last * 0.12
                        break
                    r += 1
                }
                if last < 3
                    continue
                ex := way[1] * last, ey := way[2] * last, rays += 1, l := Min(l, ex), rr := Max(rr, ex), t := Min(t, ey), b := Max(b, ey)
                ; orange or pink right behind it
                loop 5 {
                    q := last + 1 + A_Index * Max(1, last * 0.06), px := Integer(half + (cx + way[1] * q - 960) * k), py := Integer((cy + way[2] * q) * k)
                    if px < 0 or py < 0 or px >= w or py >= h
                        break
                    c := NumGet(bits, (py * w + px) * 4, "uint"), cr := c >> 16 & 255, cg := c >> 8 & 255, cb := c & 255
                    if cr > 68 and cr >= cg * 0.98 and cb < 212 {
                        ring += 1
                        break
                    }
                }
            }
            if rays < 12
                break
            cx += (l + rr) / 2, cy += (t + b) / 2
        }
        wide := rr - l, tall := b - t
        if rays < 12 or ring < 9 or wide < 12 or tall < 5 or wide < tall * 0.95 or wide > tall * 4.5
            continue
        ; the same one can be in two parts
        for p in pads
            if Abs(p.x - cx) < 14 and Abs(p.y - cy) < 14
                continue 2
        g := MineGround(cx, cy), deep := MineDeep(g.ahead)
        ; they are all the same size. When it looks smaller, something is in front of it, and then its middle is wrong
        if wide * deep > 26.6
            pads.Push({ x: cx, y: cy, ahead: g.ahead, side: g.side, deep: deep, wide: wide, tall: tall })
    }
    return pads
}

; How far a place on the floor is away from the camera, straight ahead
MineDeep(ahead, high := 0) {
    a := MineTilt / 57.2958
    return (ahead + Cos(a) + 0.05) * Cos(a) + (Sin(a) + 0.1 - high) * Sin(a)
}

; Puts what it sees on the lights of the map: the shift with which the most of them fit, not further than room from where it
; thinks it is. list = [x, y, deep] of every light it sees, already turned the right way. 0 when none fits
MineMatch(list, room) {
    best := 0
    for v in list
        for p in MineAtlas.pads {
            ox := p[1] - v[1] - mineX, oy := p[2] - v[2] - mineY, off := Sqrt(ox * ox + oy * oy)
            if off > room
                continue
            sum := -0.6 * off / room, hits := []
            for u in list {
                gate := 0.05 + 0.05 * u[3], nearest := gate, hit := 0
                for q in MineAtlas.pads
                    if Abs(dx := q[1] - u[1] - mineX - ox) < nearest and Abs(dy := q[2] - u[2] - mineY - oy) < nearest and (d := Sqrt(dx * dx + dy * dy)) < nearest
                        nearest := d, hit := q
                if hit
                    hits.Push([u, hit]), sum += (1 - 0.6 * nearest / gate) / (0.6 + 0.4 * u[3])
            }
            if !best or sum > best.sum
                best := { sum: sum, hits: hits }
        }
    if !best
        return 0
    ; the middle of what they say. The close ones know it better
    sx := 0, sy := 0, all := 0, turn := 0, long := 0
    for h in best.hits
        w := 1 / (0.02 + 0.02 * h[1][3] ** 2) ** 2, sx += w * (h[2][1] - h[1][1]), sy += w * (h[2][2] - h[1][2]), all += w
    x := sx / all, y := sy / all
    for h in best.hits {
        ; and how much the direction is off
        far := Sqrt(h[1][1] ** 2 + h[1][2] ** 2), a := MineAngle(h[2][1] - x, h[2][2] - y) - MineAngle(h[1][1], h[1][2])
        turn += (Mod(a + 540, 360) - 180) * far, long += far
    }
    return { x: x, y: y, hits: best.hits.Length, of: list.Length, turn: turn / Max(0.01, long), sum: best.sum }
}

; The direction of this step on the map, in degrees from straight up to the right
MineAngle(x, y) => DllCall("msvcrt\atan2", "double", x, "double", y, "cdecl double") * 57.2958

; Where it is now: as far as it walked since the last look, and then the lights in the picture show how much that is off
MinePlace(shot) {
    global mineX, mineY, mineYaw, mineSure, minePicture, mineLost, mineDoubt, mineFits := 0, mineDue := 0, mineWentX, mineWentY, mineInWall
    static next := 0, free := 0
    MineWalked(), minePicture += 1
    ; with a wall behind it the camera is closer, and then nothing is where it should be. For that moment it only counts its steps
    if MineRoom(mineX, mineY, mineYaw / 57.2958) < 5
        free := A_TickCount
    if mineInWall := free != A_TickCount and A_TickCount - free < 2000
        return true
    ; in the air everything looks further away
    if A_TickCount - mineHop < 900
        return false
    parts := [], due := 0, a := mineYaw / 57.2958, all := (mineLost > 7 or mineDoubt > 1500) and A_TickCount > next
    if !all or mineLost < 8
        for p in MineAtlas.pads {
            g := MineTo({ x: p[1], y: p[2] }), deep := MineDeep(g.ahead)
            if deep < 0.35 or deep > 2.7
                continue
            spot := MineSpot(g.ahead, g.side), size := (0.12 + 0.05 * deep + 0.05 * Min(4, mineLost)) / deep * 720
            if spot.x < 118 - size * 0.4 or spot.x > 1806 + size * 0.4 or spot.y < 66 - size * 0.3 or spot.y > 925 + size * 0.3
                continue
            parts.Push([Max(118, spot.x - size), Max(66, spot.y - size * 0.75), Min(1806, spot.x + size), Min(925, spot.y + size * 0.75)])
            ; one with a statue in front of it does not have to be there
            due += deep < 2 and spot.x > 180 and spot.x < 1740 and spot.y > 90 and spot.y < 890 and MineFree(MineAtlas.high, (mineX - 0.75 * Sin(a) + p[1]) / 2, (mineY - 0.75 * Cos(a) + p[2]) / 2, p[1], p[2], 1)
        }
    mineDue := due
    if !all and !parts.Length
        return false
    list := []
    for p in MinePads(shot, all ? 0 : parts)
        if p.deep < 2.7
            list.Push([p.ahead * Sin(a) + p.side * Cos(a), p.ahead * Cos(a) - p.side * Sin(a), p.deep])
    fit := 0
    if all {
        ; it is lost, or only one light fits for a while already, and that can be a wrong one. So it looks at all of the picture.
        ; Then it takes three to be sure
        next := A_TickCount + (mineLost > 7 ? 400 : 1000), fit := MineMatch(list, 9)
        if fit and (fit.hits < 3 or fit.hits < fit.of - 1)
            fit := 0
        if fit {
            mineDoubt := 0, off := Sqrt((fit.x - mineX) ** 2 + (fit.y - mineY) ** 2)
            if off > 0.15
                LogRun("Found its place on the map again, off by " Round(off, 2))
        }
    }
    if !fit {
        fit := MineMatch(list, 0.16 + 0.1 * Min(5, mineLost))
        ; one light alone, further away, can be another one
        if fit and fit.hits < 2 and (fit.hits < fit.of or (fit.x - mineX) ** 2 + (fit.y - mineY) ** 2 > 0.06)
            fit := 0
    }
    if !fit {
        mineLost += due > 0 or all
        return false
    }
    mineFits := fit.hits
    ; one light alone can be off a bit, so it only goes half of the way
    part := fit.hits > 1 ? 1 : 0.5
    mineWentX := mineWentY := 0, mineX += (fit.x - mineX) * part, mineY += (fit.y - mineY) * part, mineYaw += Max(-4, Min(4, fit.turn)) * (fit.hits > 1 ? 0.35 : 0.12), mineLost := 0, mineSure := A_TickCount
    return true
}

; Which place and direction on the map fits what it saw all around. lights and gold = [x, y, deep] of every one, seen from where it
; stands. It tries every two of them on every two of the map that are as far apart, and then looks how much of the rest fits
MineFit(lights, gold) {
    ; gold up on the steps, only roughly
    static steps := [[-1.72, 1.1], [-1.55, 1.25], [-2.05, 1.55], [-1.85, 1.6], [-1.6, 1.7], [-2.1, 1.25], [0.66, 3.21]]
    pads := MineAtlas.pads, ores := MineAtlas.gold.Clone(), floors := MineFloor(), best := 0, second := 0, pairs := [], tries := []
    ores.Push(steps*)
    for u in lights {
        loop A_Index - 1
            pairs.Push([u, lights[A_Index], pads])
        for v in gold
            if v[3] < 1.8
                pairs.Push([u, v, MineAtlas.gold])
    }
    for pair in pairs {
        u := pair[1], v := pair[2], dx := v[1] - u[1], dy := v[2] - u[2], long := Sqrt(dx * dx + dy * dy)
        if long < 0.35 or long > 3.2
            continue
        least := (long * 0.97 - 0.05) ** 2, most := (long * 1.03 + 0.05) ** 2, a0 := MineAngle(dx, dy), mx := (u[1] + v[1]) / 2, my := (u[2] + v[2]) / 2
        for p in pads
            for q in pair[3] {
                far := (q[1] - p[1]) ** 2 + (q[2] - p[2]) ** 2
                if far < least or far > most
                    continue
                ; turned like this, and the middle of the two on top of the middle of those two
                a := (MineAngle(q[1] - p[1], q[2] - p[2]) - a0) / 57.2958, s := Sin(a), c := Cos(a), x := (p[1] + q[1]) / 2 - (mx * c + my * s), y := (p[2] + q[2]) / 2 - (my * c - mx * s)
                if floors.walls[MineSquare(x, y)]
                    continue
                sum := 0
                for t in lights {
                    tx := x + t[1] * c + t[2] * s, ty := y + t[2] * c - t[1] * s, gate := 0.05 + 0.05 * t[3], near := gate
                    for h in pads
                        if Abs(dx := h[1] - tx) < near and Abs(dy := h[2] - ty) < near and (d := Sqrt(dx * dx + dy * dy)) < near
                            near := d
                    if near < gate
                        sum += (1 - 0.6 * near / gate) / (0.6 + 0.4 * t[3])
                }
                ; no chance any more
                if best and sum + 0.4 * gold.Length < best.sum - 1
                    continue
                for t in gold {
                    tx := x + t[1] * c + t[2] * s, ty := y + t[2] * c - t[1] * s, gate := 0.07 + 0.05 * t[3], near := gate
                    for h in ores
                        if Abs(dx := h[1] - tx) < near and Abs(dy := h[2] - ty) < near and (d := Sqrt(dx * dx + dy * dy)) < near
                            near := d
                    sum += 0.6 * (near < gate ? 1 - 0.6 * near / gate : -0.4) / (0.6 + 0.4 * t[3])
                }
                other := best and ((best.x - x) ** 2 + (best.y - y) ** 2 > 0.09 or Abs(Mod(best.turn - a * 57.2958 + 900, 360) - 180) > 20)
                if !best or sum > best.sum {
                    if other
                        second := Max(second, best.sum)
                    best := { sum: sum, x: x, y: y, turn: a * 57.2958 }
                } else if other
                    second := Max(second, sum)
            }
    }
    if !best
        return 0
    ; all of them together: turned and moved so that they fit best
    hits := [], a := best.turn / 57.2958, s := Sin(a), c := Cos(a), count := 0
    for list in [lights, gold]
        for t in list {
            tx := best.x + t[1] * c + t[2] * s, ty := best.y + t[2] * c - t[1] * s, lamp := A_Index and list = lights, near := (lamp ? 0.05 : 0.07) + 0.05 * t[3], hit := 0
            for h in lamp ? pads : MineAtlas.gold
                if Abs(dx := h[1] - tx) < near and Abs(dy := h[2] - ty) < near and (d := Sqrt(dx * dx + dy * dy)) < near
                    near := d, hit := h
            if hit
                hits.Push([t, hit, (lamp ? 1 : 0.3) / (0.02 + 0.02 * t[3] ** 2) ** 2]), count += lamp
        }
    ax := 0, ay := 0, bx := 0, by := 0, all := 0, s := 0, c := 0
    for h in hits
        w := h[3], ax += w * h[1][1], ay += w * h[1][2], bx += w * h[2][1], by += w * h[2][2], all += w
    ax /= all, ay /= all, bx /= all, by /= all
    for h in hits
        px := h[1][1] - ax, py := h[1][2] - ay, qx := h[2][1] - bx, qy := h[2][2] - by, w := h[3], c += w * (px * qx + py * qy), s += w * (py * qx - px * qy)
    turn := MineAngle(s, c) / 57.2958, s := Sin(turn), c := Cos(turn)
    return { x: bx - (ax * c + ay * s), y: by - (ay * c - ax * s), turn: turn * 57.2958, hits: hits.Length, lights: count, of: lights.Length + gold.Length, sum: best.sum, second: second }
}

; Finds out where it is and where the camera looks, from the lights on the floor all around. known = it knew that a moment ago:
; then the direction is still right, and it only takes a look or two. False when it can not tell
MineWhere(id, known := false, strict := false) {
    global mineX, mineY, mineYaw, mineLost := 0, mineHop := -99999, mineSure, mineDoubt, mineChecks := []
    MineKeys(), known := known and !mineCam.off, went := "", tries := 0, moved := 0
    while tries < 4 {
        tries += 1
        if !known
            MineLevel(id), mineX := 0, mineY := 0
        list := [], gold := [], fit := 0
        loop 4 {
            Pause2(60, id), most := []
            loop 2 {
                shot := MineLook(id), pads := MinePads(shot)
                if pads.Length > most.Length
                    most := pads
                ; the gold helps too when it does not know the direction
                if !known and A_Index = 2
                    for q in MineRocks(shot) {
                        deep := MineDeep(q.ahead)
                        if q.fire or deep > 2.4
                            continue
                        ; it measures the front of it, and the map has the middle
                        a := mineYaw / 57.2958, part := 0.05 / Max(0.2, Sqrt((q.ahead + 0.745) ** 2 + q.side ** 2)), g := [q.ahead + (q.ahead + 0.745) * part, q.side * (1 + part)]
                        MineAdd(gold, g[1] * Sin(a) + g[2] * Cos(a), g[1] * Cos(a) - g[2] * Sin(a), deep, 0.16)
                    }
                Pause2(30, id)
            }
            a := mineYaw / 57.2958
            for p in most {
                ; with a wall behind it the camera is closer, and then the distances are wrong
                if p.deep > 2.6 or (known and MineRoom(mineX, mineY, a) > 5)
                    continue
                MineAdd(list, p.ahead * Sin(a) + p.side * Cos(a), p.ahead * Cos(a) - p.side * Sin(a), p.deep, 0.12)
            }
            fit := 0
            if known {
                ; most of the time it is still where it thinks it is: then one or two lights are enough to be sure
                fit := MineMatch(list, 0.35)
                if fit and (fit.hits < list.Length * 0.7 or fit.hits < (A_Index < 4 ? 2 : 1) + strict)
                    fit := 0
                if !fit and list.Length > 2 {
                    fit := MineMatch(list, 9)
                    if fit and fit.hits < (list.Length < 5 ? 3 : Max(4, list.Length * 0.6))
                        fit := 0
                }
                if fit
                    break
            } else if A_Index > 1 and list.Length {
                fit := MineFit(list, gold)
                ; sure already
                if fit and fit.hits > 5 and fit.lights > 1 and fit.sum - fit.second > 1.5
                    break
            }
            if A_Index < 4
                MineTurnBy(90, id), Pause2(40, id)
        }
        ; the mouse was moved while the camera turned: then these looks do not belong together
        if mineCam.off and moved < 6 {
            LogRun("The mouse was moved while it looked around. Looking again")
            known := false, moved += 1, tries -= 1
            continue
        }
        if fit and (known or (fit.hits > 3 and fit.sum - fit.second > 0.7)) {
            off := known ? Sqrt((fit.x - mineX) ** 2 + (fit.y - mineY) ** 2) : 0
            mineX := fit.x, mineY := fit.y, mineYaw += known ? fit.turn * 0.5 : fit.turn, mineSure := mineWalk := A_TickCount, mineDoubt := 0
            LogRun("Found its place on the map: " Round(mineX, 2) ", " Round(mineY, 2) ", looking " Round(Mod(mineYaw + 3600, 360)) ", by " fit.hits " of " fit.of (known ? " lights" : " lights and gold") (known ? ", it was off by " Round(off, 2) : ", " Round(fit.sum - fit.second, 1) " ahead"))
            return true
        }
        LogRun("Not sure where it is on the map, with " list.Length " lights and " gold.Length " gold" (fit ? ", " fit.hits " fit, " Round(fit.sum - fit.second, 2) " ahead" : ""))
        ; the same again from another spot. To the furthest light it saw the floor is free, but not the same way twice
        if known
            known := false
        else if tries < 4 {
            far := 0, turn := 90
            for v in list.Length ? list : gold {
                d := Sqrt(v[1] ** 2 + v[2] ** 2), way := MineAngle(v[1], v[2])
                if d > far and (went = "" or Abs(Mod(way - went + 900, 360) - 180) > 50)
                    far := d, turn := Mod(way - mineYaw + 36180, 360) - 180
            }
            went := mineYaw + turn, MineTurnBy(turn, id), MineGo(id, far ? Max(500, Min(2600, (far - 0.15) * 3100)) : 1400, "w"), MineKeys()
        }
    }
    return false
}

; Did you turn the camera yourself, or was the mouse moved while the macro turned it? When the lights on the floor still are where
; they have to be, nothing happened. True when it has to look where it is
MineMoved() {
    static since := 0, fine := 0
    if GetKeyState("RButton", "P")
        mineCam.off := true, fine := 0
    fine := mineFits > 1 ? fine + 1 : 0
    if fine > 3
        mineCam.off := false
    if !mineCam.off
        return since := 0
    if !since
        since := A_TickCount
    return A_TickCount - since > 800 and A_TimeIdleMouse > 300
}

; Is it somewhere else than it thinks? One or two lights can fit by chance. But in the right place it finds more than half of the
; lights that have to be there, together with the lines around the gold, and in a wrong one about a fifth. Only what it sees
; while it walks counts: at a rock the fire and the smoke hide them
MineAstray() {
    if mineChecks.Length < 60 or A_TickCount - mineChecks[1][1] > 25000
        return false
    due := found := 0
    for v in mineChecks
        due += v[2], found += v[3]
    return due > mineChecks.Length and found < due * 0.3
}

; One more thing it saw all around. The same one from two directions counts once, the closer look is the better one
MineAdd(list, x, y, deep, size) {
    for v in list
        if (v[1] - x) ** 2 + (v[2] - y) ** 2 < size * size {
            if deep < v[3]
                v[1] := x, v[2] := y, v[3] := deep
            return
        }
    list.Push([x, y, deep])
}

; All the gold of the map and what it knows about it. there: 1 = yes, 0 = no, -1 = it has not looked yet
MineGolds() {
    list := []
    for g in MineAtlas.gold
        list.Push({ n: A_Index, x: g[1], y: g[2], z: g[3], full: MineAtlas.size[A_Index] / 1000, there: -1, at: 0, gone: 0, empty: 0, burnt: -99999, hits: 0, miss: 0, missAt: 0, skip: 0, tries: 0, field: 0, change: 0, now: 0, sized: 0, color: 0, size: 0, px: 0, py: 0, mx: 0, my: 0, far: 9, turn: 0, bad: [], sight: true, dry: 0, whole: true })
    return list
}

; How far it is from everywhere to a place from where the flame gets to this gold
MineGoldField(m) {
    f := MineFloor()
    if m.field and m.change = f.change
        return m.field
    ; best with nothing even close to the line between them
    for part in [1.4, 1, 0.7] {
        goals := []
        loop 121 {
            k := MineSquare(m.x + (Mod(A_Index - 1, 11) - 5) * 0.08, m.y + ((A_Index - 1) // 11 - 5) * 0.08)
            if !f.list[k]
                continue
            at := MineMiddle(k), far := Sqrt((at.x - m.x) ** 2 + (at.y - m.y) ** 2)
            if far > 0.15 and far < 0.4 and !MineBadSpot(m, at.x, at.y, 0.14) and MineClear(at.x, at.y, m.x, m.y, part)
                goals.Push(k)
        }
        if goals.Length > 3
            break
    }
    m.change := f.change
    return m.field := MineField(goals)
}

; The same for a gold that does not melt from here: to a place where nothing is close to the line, and where the camera sees it
; without turning. 0 = there is none
MineBetter(m) {
    f := MineFloor(), a := mineYaw / 57.2958, goals := []
    loop 121 {
        k := MineSquare(m.x + (Mod(A_Index - 1, 11) - 5) * 0.08, m.y + ((A_Index - 1) // 11 - 5) * 0.08)
        if !f.list[k]
            continue
        at := MineMiddle(k), dx := m.x - at.x, dy := m.y - at.y, far := Sqrt(dx * dx + dy * dy)
        if far < 0.16 or far > 0.4 or MineBadSpot(m, at.x, at.y, 0.1) or !MineClear(at.x, at.y, m.x, m.y, 1.3)
            continue
        if MineShown(m, at.x, at.y, a)
            goals.Push(k)
    }
    return goals.Length ? MineField(goals) : 0
}

; Did the flame not get to this gold from there before?
MineBadSpot(m, x, y, size) {
    for p in m.bad
        if (p.x - x) ** 2 + (p.y - y) ** 2 < size * size
            return true
    return false
}

; That is where this gold is in the picture, and how big
MineGot(m, e, spot, wide) {
    m.now := m.sized := minePicture, m.at := A_TickCount, m.px := e.x, m.py := e.y, m.size := e.part, m.mx := (e.x - spot.x) / wide, m.my := (e.y - spot.y) / wide
    ; at the edge of the picture and behind the things you carry a part of it is cut off
    m.whole := e.low < MineLow(e.x, e.size) and Abs(e.x - 960) + e.size * 1.3 < 830
}

; How far down the picture goes there: in the middle are the things you carry
MineLow(x, size) => Abs(x - 960) < 345 + size * 1.3 ? 924 : 1000

; It saw this gold, or it did not see it although it should. One look can be wrong
MineThere(m, deep, sure := false, seen := true) {
    now := A_TickCount
    if seen {
        m.miss := 0, m.hits += 1
        ; the color alone can be something else. For one that is gone, and close by, it takes a longer look
        if m.there != 1 and (sure or m.hits > (m.there or m.far > 0.9 ? 2 : 8)) {
            if m.there = 0
                LogRun("Gold " m.n " is back, after " Round((now - m.gone) / 1000) " s at most")
            m.there := 1
        }
        m.at := now
        return
    }
    if mineInWall
        return
    m.hits := 0
    if !m.miss
        m.missAt := now
    m.miss += 1
    if !m.there and m.miss > 2
        m.empty := now
    ; since when it is gone it can only guess
    if m.there and m.miss > (m.far > 1.25 ? 3 : 5) and now - m.missAt > (deep < 1.45 ? 350 : 900)
        m.there := 0, m.gone := now - (m.at ? Min(25000, (now - m.at) / 2) : deep < 1.45 ? 15000 : 30000)
}

; Looks at every place where gold can be: is it there right now? Close by the thin black line around it tells that, further away
; its color. When there are not enough lights on the floor in the picture, the gold shows where it is. When things fit, lights and
; gold together, that is the proof that it is where it thinks it is. When things are missing, the doubt grows
MineSee(shot, burning, goal, placed) {
    global mineX, mineY, mineDoubt, mineLost
    static seenAt := 0
    lines := 0
    now := A_TickCount, fits := firm := mineFits, checks := 0, sx := 0, sy := 0, sum := 0, k := shot.h / 1009, half := shot.w / 2, a := mineYaw / 57.2958
    seen := [], missing := []
    ; the number above the press is golden too
    g := MineTo({ x: MineAtlas.sign.x, y: MineAtlas.sign.y }), sign := MineSpot(g.ahead, g.side, MineAtlas.sign.z), sign.wide := 80 / Max(0.3, MineDeep(g.ahead, MineAtlas.sign.z))
    ; the light of the fire makes everything around it golden, also for a moment after that
    hot := burning ? burning : now - mineLit < 1500 ? mineHot : 0
    for m in mineGold {
        g := MineTo(m), m.far := g.far, m.turn := g.turn, deep := MineDeep(g.ahead, m.z)
        if deep < 0.4 or deep > 2.9
            continue
        spot := MineSpot(g.ahead, g.side, m.z), wide := 720 / deep
        if spot.x < 170 or spot.x > 1750 or spot.y < 75 or spot.y > 890
            continue
        m.sight := MineSight(mineX, mineY, a, m.x, m.y)
        if m = burning {
            if e := MineOre(shot, spot.x + m.mx * wide, spot.y + m.my * wide, wide, 0.09)
                MineGot(m, e, spot, wide), good := Abs(m.mx) < 0.08 and Abs(m.my) < 0.08, fits += good, firm += good
            continue
        }
        ; behind the flame and in the smoke only the black line shows, when it is there
        smoke := false
        if now - mineLit < 1200 {
            dx := (mineAimX - 960) * 1.2, dy := (mineAimY - 500) * 1.2, t := Max(0, Min(1, ((spot.x - 960) * dx + (spot.y - 500) * dy) / Max(1, dx * dx + dy * dy)))
            smoke := (spot.x - 960 - t * dx) ** 2 + (spot.y - 500 - t * dy) ** 2 < 130 ** 2
        }
        ; it just melted that one, and it is never back before 48 seconds: until then only its line can tell that it is still there.
        ; And the ones far away change little: every third look is enough
        fresh := now - m.burnt
        if fresh < 1200 or (m.far > 1.25 and m != goal and Mod(minePicture + m.n, 3))
            continue
        ; how much gold is there? In the shade and behind its own crystal it is quite pale. A small one that grows back only has
        ; a few of these 225 points. solid = some of them are two by two: the molten gold that flies to the tank is a thin line.
        ; rich = the ones that really are golden, and not only bright like the tiles at the exit
        gold := 0, solid := 0, rich := 0, above := 0, low := MineLow(spot.x, 0.105 * wide) * k, cut := Abs(spot.x - sign.x) < sign.wide + 0.1 * wide and Abs(spot.y - sign.y) < sign.wide * 0.4 + 0.1 * wide ? 9 : 0, wx := 0.015 * wide * k, x := half + (spot.x - 960) * k - 8 * wx
        loop 15 {
            y := Integer(spot.y * k + (A_Index - 8) * wx), row := y * shot.w
            ; down there are the things you carry, and they can be golden too
            if y < 0 or y >= low {
                cut += 1
                continue
            }
            bits := 0
            loop 15 {
                c := NumGet(shot.bits, (row + Integer(x + A_Index * wx)) * 4, "uint"), cr := c >> 16 & 255
                if cr > 90 and (cg := c >> 8 & 255) < cr * 0.97 and cg > cr * 0.55 and (cb := c & 255) < cr * 0.72
                    gold += 1, bits |= 1 << A_Index, rich += cr > 110 and cg < cr * 0.92 and cb < cr * 0.55
            }
            bits &= bits >> 1, solid += (bits & above) != 0, above := bits
        }
        ; the black line only shows when your character is not too far away from it, and even then it does not find it every time
        e := 0, line := deep < 1.6 and m.far < 1.25 and (m = goal or m.far < 0.6 or gold > 1) and (checks += 1) < 7
        if line and (e := MineOre(shot, spot.x, spot.y, wide, 0.07)) and e.low > MineLow(e.x, e.size)
            e := 0, cut := 9
        if e {
            MineGot(m, e, spot, wide), seen.Push([m, deep, true]), m.dry := 0
            ; where it has to stand to see it there
            p := MineGround(e.x, e.y, m.z), dx := m.x - mineX - p.ahead * Sin(a) - p.side * Cos(a), dy := m.y - mineY - p.ahead * Cos(a) + p.side * Sin(a)
            if e.ring < 0.05 and m.size > 0.045
                fits += 1, firm += 1, lines += 1, sx += dx / deep, sy += dy / deep, sum += 1 / deep
            continue
        }
        ; so many looks from close by, and never a line
        m.dry := m.far > 0.7 ? 0 : m.dry + (line and !smoke)
        if smoke or cut > 5
            continue
        if gold > 3 and solid and rich > 3 and m.dry < 40 and fresh > 44000 and !(hot and (hot.x - m.x) ** 2 + (hot.y - m.y) ** 2 < 0.12)
            ; gold where it should be: that speaks for the place too, but not as much as a line or a light
            m.color := minePicture, seen.Push([m, deep, false]), fits += gold > 17 and deep < 2.2 ? 0.5 : 0
        else if (gold < 2 or m.dry > 39) and m.sight and !MineHidden(m.x, m.y)
            missing.Push([m, deep])
    }
    ; that only counts when it really is where it thinks it is. With something right behind your character the camera jumps close
    ; to it, and then everything is somewhere else in the picture
    if firm >= 1 or (!mineInWall and !mineDue and now - mineSure < 2500 and now - mineHop > 900) {
        for v in seen
            MineThere(v*)
        for v in missing
            MineThere(v[1], v[2], false, false)
    }
    if mineInWall {
        seenAt := now
        return
    }
    if !mineBurn and now - mineHop > 900 {
        mineChecks.Push([now, mineDue, Min(mineFits, mineDue) + lines])
        if mineChecks.Length > 60
            mineChecks.RemoveAt(1)
    }
    if fits >= 2
        mineDoubt := 0
    else if fits >= 1 or mineDue > 1
        mineDoubt := Max(0, mineDoubt + Min(200, now - seenAt) * (fits >= 1 ? -2 : 1))
    ; the gold can be the proof too, when the lights are behind something
    if fits >= 2
        mineLost := Min(mineLost, 7)
    seenAt := now
    if (!placed or mineFits < 3) and sum and A_TickCount - mineHop > 900
        mineX += sx / sum * 0.4, mineY += sy / sum * 0.4
}

; Would the camera be inside a wall, when it stands here and looks that way (in radians)? Then the picture jumps close to your
; character. The higher the number the worse
MineRoom(x, y, a) {
    f := MineFloor()
    for far in [0.71, 0.83, 1]
        if f.walls[MineSquare(x - far * Sin(a), y - far * Cos(a))]
            return A_Index < 3 ? 6 : 0.4
    return 0
}

; The way from here by such a field, as places on the map
MineTrack(field, most := 60) {
    n := MineFloor().wide, k := MineSquare(mineX, mineY), list := []
    loop most {
        best := field[k], to := 0
        for d in [n, -n, 1, -1, n + 1, n - 1, 1 - n, -n - 1]
            if k + d > 0 and k + d <= field.Length and field[k + d] < best
                best := field[k + d], to := k + d
        if !to
            break
        list.Push(MineMiddle(k := to))
        if !best
            break
    }
    return list
}

; Is this gold well inside the picture when it stands there and looks that way (in radians), with nothing in front of it?
MineShown(m, x, y, a) {
    dx := m.x - x, dy := m.y - y, spot := MineSpot(dx * Sin(a) + dy * Cos(a), dx * Cos(a) - dy * Sin(a), m.z)
    return spot.x > 280 and spot.x < 1640 and spot.y > 130 and spot.y < 860 and MineSight(x, y, a, m.x, m.y)
}

; Turns the camera only when it has to: when it would be inside a wall where it walks to, or with something between it and the
; gold. While something burns that can wait, and it never turns that out of the picture
MineCamera(track, m, id, burning := 0) {
    static at := 0
    if A_TickCount - at < 700 or (burning and MineRoom(mineX, mineY, mineYaw / 57.2958) < 5)
        return false
    n := Min(14, track.Length), to := n ? track[n] : { x: mineX, y: mineY }, ends := n = track.Length and m, best := 0, least := 99
    for turn in [0, 30, -30, 60, -60, 90, -90, 120, -120, 150, -150, 180] {
        a := (mineYaw + turn) / 57.2958, cost := Abs(turn) / 60 + MineRoom(to.x, to.y, a) + MineRoom(mineX, mineY, a) * 0.8
        if ends {
            if !MineSight(to.x, to.y, a, m.x, m.y)
                cost += 3
            if (m.x - to.x) * Sin(a) + (m.y - to.y) * Cos(a) < -0.42
                cost += 2.5
        }
        if !turn and cost < 2.4
            return false
        if burning and turn and !MineShown(burning, mineX, mineY, a)
            cost += 20
        if cost < least
            least := cost, best := turn
    }
    if !best
        return false
    MineSteps(), MineTurnBy(best, id), at := A_TickCount
    return true
}

; Does the flame still get to this gold after a step that way, and does the camera still see it?
MineKeeps(m, n) {
    a := (mineYaw + n * 45) / 57.2958, x := mineX + Sin(a) * 0.06, y := mineY + Cos(a) * 0.06, dx := m.x - x, dy := m.y - y, far := Sqrt(dx * dx + dy * dy)
    if (far > 0.45 and far > m.far) or (far < 0.17 and far < m.far) or !MineClear(x, y, m.x, m.y)
        return false
    a := mineYaw / 57.2958, spot := MineSpot(dx * Sin(a) + dy * Cos(a), dx * Cos(a) - dy * Sin(a), m.z)
    if m.sight and !MineSight(x, y, a, m.x, m.y)
        return false
    return spot.x > 280 and spot.x < 1640 and spot.y > 130 and spot.y < 860
}

; Walks on by such a field, in one of the eight directions, without turning the camera. When it does not get any further it jumps,
; and after that it goes around what stands there. step = what it remembers of this way, burning = the gold that still burns.
; Gives how far it still is, or -1 when there is no way
MineStep(step, field, shot, id, burning := 0) {
    global mineHop
    static bumps := 0, bumpX := 0, bumpY := 0
    now := A_TickCount, left := MineLeft(field, mineX, mineY)
    ; it did something else in between: standing still then does not mean that something is in the way
    if now - step.used > 300
        step.way := -1, step.best := 1e9
    step.used := now
    if left > 90000 {
        MineSteps()
        return -1
    }
    to := left < 3 ? -1 : MineHeading(field, step.way)
    if to >= 0 and burning and !MineKeeps(burning, to) {
        other := -1
        for side in [1, -1, 2, -2] {
            n := Mod(to + side + 8, 8), a := (mineYaw + n * 45) / 57.2958, x := mineX + Sin(a) * 0.09, y := mineY + Cos(a) * 0.09
            if MineKeeps(burning, n) and MineOpen(x, y) and MineLeft(field, x, y) < left - 3 {
                other := n
                break
            }
        }
        to := other
    }
    if to < 0 {
        MineWalked(), MineSteps(), step.way := -1, step.at := now, MineStands(0, true)
        return left * 0.008
    }
    if step.way < 0
        MineStands(0, true), step.at := now
    MineWalked(), stands := MineStands(shot), step.way := to, MineSteps(MineWays[to + 1]*)
    if left < step.best - 3 {
        step.best := left, step.at := now
        if now - mineHop > 900
            step.hops := 0
    } else if now - step.at > 700 or stands > 1 {
        a := (mineYaw + to * 45) / 57.2958
        if !step.hops {
            LogRun("Something is in the way. Jumping over it, at " Round(mineX, 2) "," Round(mineY, 2))
            step.hops := 1, mineHop := now, MineTap("Space", id, 70), step.at := now + 250
        } else {
            LogRun("Something is there that is not on the map. Going around it, at " Round(mineX + Sin(a) * 0.09, 2) "," Round(mineY + Cos(a) * 0.09, 2))
            MineShut(mineX + Sin(a) * 0.09, mineY + Cos(a) * 0.09), step.hops := 0, step.best := 1e9, step.at := now
            ; three times in the same corner: then it goes somewhere else
            bumps := (mineX - bumpX) ** 2 + (mineY - bumpY) ** 2 < 0.09 ? bumps + 1 : 1, bumpX := mineX, bumpY := mineY
            if bumps > 2 {
                bumps := 0
                return -1
            }
        }
        MineStands(0, true)
    }
    return left * 0.008
}

; How long it stands still although it walks, in looks of 0.2 seconds. What it thought it walked in that time did not happen
MineStands(shot, reset := false) {
    global mineX, mineY, mineWentX, mineWentY
    static old := [], same := 0, at := 0
    if reset {
        old := [], same := 0, at := A_TickCount, mineWentX := mineWentY := 0
        return 0
    }
    if A_TickCount - at < 200
        return same
    at := A_TickCount, now := [], diff := 0
    loop 14 {
        x := 260 + A_Index * 95
        loop 11 {
            y := 100 + A_Index * 65
            ; not your character and the flame in the middle
            if Abs(x - 960) < 230 and y > 200 and y < 800
                continue
            c := MinePixel(shot, x, y), now.Push(c)
            if old.Length >= now.Length {
                o := old[now.Length]
                diff += Abs((c >> 16 & 255) - (o >> 16 & 255)) + Abs((c >> 8 & 255) - (o >> 8 & 255)) + Abs((c & 255) - (o & 255)) > 9
            }
        }
    }
    same := old.Length and diff < now.Length * 0.2 ? same + 1 : 0
    if same
        mineX -= mineWentX, mineY -= mineWentY
    old := now, mineWentX := mineWentY := 0
    return same
}

MineNewStep(way := -1) => { way: way, best: 1e9, at: A_TickCount, used: A_TickCount, hops: 0 }

; How far it is from one gold to another
MineApart(m, q) {
    static known := Map()
    k := m.n * 100 + q.n
    if !known.Has(k)
        known[k] := MineLeft(q.field, m.x, m.y)
    return known[k]
}

; Fills the tank by the map: it always knows where it is, which gold is there and how to get around what stands in the way. The
; flame burns what is in reach, and meanwhile it already walks on to the next one. True when the tank is full, false when it does
; not know any more where it is
MineByMap(id, early := true) {
    global mineBurn := 0, mineIn := [], mineOut := "", mineAway := false, mineWalk := A_TickCount, mineSpeed := 0.32, mineGold, mineEmpty
    goal := 0, burn := 0, last := -1, gainAt := A_TickCount, melted := 0, step := MineNewStep(), hereAt := 0, goalAt := 0, darkAt := 0, waits := false, circle := 1, flying := [], astray := false
    if !mineGold.Length
        mineGold := MineGolds()
    MineReopen()
    for m in mineGold
        m.tries := 0, m.skip := 0, MineGoldField(m)
    try {
        loop {
            shot := MineLook(id), tank := MineTank(shot)
            if MineFull(shot)
                return true
            ; the mine closes in half a minute: what is in the tank now would be lost
            if MineClosing(shot) and tank > 0.1 and mineEmpty = 0.5 {
                mineEmpty := 0.02
                return true
            }
            ; what it melted is in the tank about 4 seconds later. When that fills it, it is on its way to the press already
            while flying.Length and A_TickCount - flying[1] > 4200
                flying.RemoveAt(1)
            if early and tank > 0.8 and tank + flying.Length * 0.0395 >= 1
                return true
            if tank > last + 0.01 or (tank >= 0 and tank < last)
                last := tank, gainAt := A_TickCount, melted := 0
            if mineGainAt > gainAt
                gainAt := mineGainAt, melted := 0
            ; it looks full and nothing comes in any more
            if A_TickCount - gainAt > 40000 and tank >= 0.98
                return true
            ; it melts and melts, and nothing comes in: then it is not where it thinks it is
            if melted > 4 and A_TickCount - gainAt > 12000 and tank < 0.98 {
                LogRun("No gold comes in here. Looking where it is")
                return false
            }
            if !burn
                MineEquip(shot, id)
            if !burn and ((moved := MineMoved()) or (astray := MineAstray()) or mineDoubt > 6000) {
                LogRun(moved ? "The camera was moved. Looking where it is" : "Not sure any more where it is on the map. Looking around")
                if !MineWhere(id, !moved, astray)
                    return false
                goal := 0, step := MineNewStep()
                continue
            }
            if mineOut != ""
                mineOut := "", goal := 0
            placed := MinePlace(shot), MineSee(shot, burn ? burn.rock : 0, goal, placed)
            if burn
                Burning()
            if !burn
                Near()
            if !burn
                MineFlame(false)
            Walk()
            Pause2(10, id)
        }
    } finally
        MineKeys(), mineBurn := 0

    ; Is there gold in reach of the flame, with nothing in between? What is left of one that burned already comes first
    Near() {
        first := 0, least := 5
        ; it was there a moment ago and it is in reach, but ice or a fence is in front of it. The flame gets over that
        dark := goal and goal.there = 1 and goal.far < 0.42 and goal.now != minePicture and goal.color != minePicture and !mineInWall and MineClear(mineX, mineY, goal.x, goal.y)
        darkAt := !dark ? 0 : darkAt ? darkAt : A_TickCount
        for m in mineGold {
            if (m.now != minePicture and !(m.there = 1 and m.color = minePicture) and !(m = goal and darkAt and A_TickCount - darkAt > 400)) or A_TickCount < m.skip or m.far > (m.tries ? 0.41 : 0.48)
                continue
            if m.now != minePicture
                g := MineTo(m), spot := MineSpot(g.ahead, g.side, m.z), m.px := spot.x, m.py := spot.y
            if m.px < 260 or m.px > 1660 or m.py < 130 or m.py > 880 or !MineClear(mineX, mineY, m.x, m.y, 0.75) or MineBadSpot(m, mineX, mineY, 0.1)
                continue
            cost := m.far - (m.size and m.size < 0.045 ? 1 : 0) - (m = goal ? 0.2 : 0) + (MineClear(mineX, mineY, m.x, m.y, 1.2) ? 0 : 0.25) + (m.sight ? 0 : m = goal and hereAt and A_TickCount - hereAt > 900 ? 0.5 : 9)
            if cost < least
                least := cost, first := m
        }
        if first
            Start(first)
    }

    Start(m) {
        global mineBurn := m, mineHot := m
        burn := { rock: m, from: A_TickCount, walked: 0, step: A_TickCount, seen: A_TickCount, first: 0, best: 0, bestAt: A_TickCount, sizedAt: A_TickCount, x: mineX, y: mineY, eyes: 0, gone: 0, closer: false, back: false, field: 0, way: 0, hereAt: 0, why: "" }
        if m.sized != minePicture
            m.size := 0
        LogRun((m.size and m.size < 0.045 ? "Melting the rest of a rock" : "Melting") ", distance " Round(m.far, 2) ", at " Round(m.px) "," Round(m.py) ", size " Round(m.size * 1000) ", gold " m.n)
        Aim()
    }

    ; Points the flame at the middle of the rock that burns, or at where it has to be
    Aim() {
        rock := burn.rock, g := MineTo(rock), spot := MineSpot(g.ahead, g.side, rock.z)
        if rock.now = minePicture
            spot := { x: rock.px, y: rock.py }
        MineFlame(true, shot, spot.x, spot.y)
    }

    ; It looks at the rock that burns. It gets smaller evenly, in 1.8 seconds from all of it to 40 percent, and then it breaks. So it
    ; always knows how long the flame still has to stay on it, also when the smoke hides it for a moment. When it does not get
    ; smaller, the flame does not get there: back to where it did, or to a better place
    Burning() {
        rock := burn.rock, now := A_TickCount, time := now - burn.from, full := Max(rock.full, burn.first * 0.9)
        ; when a part of it is cut off that only shows that it is still there
        if rock.now = minePicture and !rock.whole
            burn.gone := 0, burn.seen := now
        ; what looks a lot smaller than it can be by now is something else
        else if rock.now = minePicture and (!burn.first or rock.size > burn.first - full * (time / 3000 + 0.2)) {
            burn.gone := 0, burn.seen := burn.sizedAt := now, burn.eyes += 1
            if !burn.first
                burn.first := rock.size
            if !burn.best or rock.size < burn.best * 0.96
                burn.best := rock.size, burn.bestAt := now, burn.x := mineX, burn.y := mineY
        } else
            burn.gone += 1
        if burn.gone > 2 and now - burn.seen > 200 {
            burn.closer := burn.back := false
            ; so long it still takes from the size it had when it saw it last
            left := burn.eyes ? (burn.best / full - 0.42) * 3000 : 2200
            if now - burn.sizedAt > Max(200, left + 150)
                return Broken(left < 450)
            Aim()
            return
        }
        slow := now - burn.bestAt
        if burn.hereAt ? now - burn.hereAt > 900 and slow > 900 : slow > (burn.field ? 2500 : rock.far < 0.3 ? 1500 : 2300) or time > 5500 {
            if !burn.field
                Bad()
            return Missed("The flame does not get to it", 4000)
        }
        ; it does not get smaller any more: back to where it did, or to a better place
        burn.back := slow > (burn.best < burn.first * 0.95 ? 450 : 1000) and !burn.field and (mineX - burn.x) ** 2 + (mineY - burn.y) ** 2 > 0.002
        burn.closer := slow > 700 and !burn.back
        if burn.closer and !burn.way
            Bad(), burn.field := MineBetter(rock), burn.way := MineNewStep()
        Aim()
    }

    ; From here it did not melt: the next time from another side
    Bad() {
        rock := burn.rock, rock.bad.Push({ x: mineX, y: mineY }), rock.field := 0
        if rock.bad.Length > 4
            rock.bad.RemoveAt(1)
    }

    ; sure = it saw it until the end. Otherwise it looks at that place again soon
    Broken(sure) {
        global mineBurn := 0
        rock := burn.rock, melted += 1, flying.Push(A_TickCount)
        LogRun("Broken after " Round((A_TickCount - burn.from) / 1000, 1) " s, size " Round(burn.first * 1000) " to " Round(burn.best * 1000) ", walked on for " Round(burn.walked / 1000, 1) " s" (burn.why = "" ? "" : ", " burn.why) (sure ? "" : ", but it did not see the end"))
        rock.there := 0, rock.gone := A_TickCount, rock.burnt := sure ? A_TickCount : A_TickCount - 42500, rock.hits := rock.miss := rock.size := 0, rock.tries := burn.eyes ? 0 : rock.tries + 1, rock.mx := rock.my := 0
        ; it never saw it at all: not the same again and again
        if rock.tries > 1
            rock.skip := A_TickCount + 25000
        burn := 0
    }

    Missed(why, ms) {
        global mineBurn := 0
        rock := burn.rock
        LogRun(why ". Going on. After " Round((A_TickCount - burn.from) / 1000, 1) " s, size " Round(burn.first * 1000) " to " Round(burn.best * 1000) ", distance " Round(MineTo(rock).far, 2) ", gold " rock.n)
        burn := 0, rock.tries += 1, rock.skip := A_TickCount + (rock.tries < 2 ? ms : 30000 * Min(2, rock.tries - 1)), rock.mx := rock.my := 0
    }

    ; The next gold: one close by, and of those the one that gets it the most gold in the next 40 seconds when it goes on from there
    ; round the mine, in one direction or the other. In that round it is never far from one to the next. What it melted is back
    ; after 48 to 100 seconds, so it does not wait for that when there is more
    Choose() {
        now := A_TickCount, all := mineGold.Length, pick := 0, turned := 1
        for least in [0.35, 0.01] {
            best := 1e9
            for m in mineGold {
                if (burn and m = burn.rock) or now < m.skip
                    continue
                left := MineLeft(m.field ? m.field : MineGoldField(m), mineX, mineY), i := A_Index
                if left > 90000 or (chance := Back(m, left * 0.025)) < least
                    continue
                for dir in [1, -1] {
                    time := Max(burn ? 0.8 : 0, left * 0.025) + 2 * chance, count := part := chance, k := i, at := m
                    loop all - 1 {
                        if time > 40
                            break
                        k := Mod(k + dir + all - 1, all) + 1, q := mineGold[k]
                        if (burn and q = burn.rock) or now < q.skip or !q.field
                            continue
                        go := Max(2.05 * part, MineApart(at, q) * 0.025 + 0.4 * part), more := Back(q, time + go)
                        if more < 0.35
                            continue
                        time += go, at := q, count += more, part := more
                    }
                    ; the seconds for every gold, and what is far away has to be a lot better
                    cost := Max(time, 12) / count * 8 + left * 0.08 - (dir = circle ? 1 : 0) - (m = goal ? 1 : 0)
                    if cost < best
                        best := cost, pick := m, turned := dir
                }
            }
            if pick
                break
        }
        if !pick
            return
        goalAt := now, circle := turned
        if pick = goal
            return
        goal := pick, step := MineNewStep(step.way), hereAt := darkAt := 0, waits := goal.there = 0
        LogRun("Going to gold " goal.n ", " Round(MineLeft(goal.field, mineX, mineY) * 0.008, 2) " to walk" (goal.there = 1 ? "" : goal.there ? ", not seen yet" : ", melted " Round((now - goal.gone) / 1000) " s ago"))
    }

    ; How likely this gold is there in so many seconds. When it saw a moment ago that it is not there yet, that counts too
    Back(m, seconds) {
        if m.there
            return m.there = 1 ? 1 : 0.9
        was := Regrown((m.empty - m.gone) / 1000)
        return Max(0, (Regrown((A_TickCount - m.gone) / 1000 + seconds) - was) / (1 - was))
    }

    ; Most of them are back after 48 to 60 seconds, some only after 100
    Regrown(t) => t < 48 ? 0 : t < 60 ? (t - 48) * 0.055 : t < 95 ? 0.66 + (t - 60) * 0.004 : Min(0.95, 0.8 + (t - 95) * 0.015)

    Walk() {
        now := A_TickCount, since := now - (burn ? burn.step : now)
        if burn
            burn.step := now
        ; what it went to is gone, or it burns already: then the next one
        if goal and (now < goal.skip or (burn and goal = burn.rock) or (goal.there = 0 and !waits))
            goal := 0
        if goal and goal.there
            waits := false
        ; it waits for gold to come back: maybe there is something better by now
        if !goal or (waits and now - goalAt > 2000)
            Choose()
        if burn and (burn.closer or burn.back) {
            burn.why := burn.back ? "back" : burn.field ? "from a better place" : "closer"
            if burn.back
                MineWalked(), MineSteps(MineTowards(Mod(MineAngle(burn.x - mineX, burn.y - mineY) - mineYaw + 36180, 360) - 180)*)
            else if burn.field {
                rest := MineStep(burn.way, burn.field, shot, id)
                if rest < 0
                    burn.field := 0
                else if rest < 0.03 and !burn.hereAt
                    burn.hereAt := now
            } else if burn.rock.far > 0.24
                MineWalked(), MineSteps(MineTowards(burn.rock.turn)*)
            else
                MineSteps()
            step.at := now, step.best := 1e9, MineShowWay([], 0, burn.rock)
            return
        }
        if !goal {
            MineSteps(), MineShowWay([], 0, burn ? burn.rock : 0)
            return
        }
        field := MineGoldField(goal), track := MineTrack(field)
        if MineCamera(track, goal, id, burn ? burn.rock : 0)
            step.way := -1
        rest := MineStep(step, field, shot, id, burn ? burn.rock : 0)
        MineShowWay(track, goal, burn ? burn.rock : 0)
        if burn {
            if step.way >= 0
                burn.walked += since
            else
                burn.why := rest < 0.03 ? "close" : "reach"
            return
        }
        if rest < 0 {
            LogRun("No way to gold " goal.n ". Going to other gold")
            goal.skip := now + 40000, goal := 0
            return
        }
        if rest > 0.03 {
            hereAt := 0
            return
        }
        ; it is there. When nothing burns now, the gold is not there, or not where it should be
        if !hereAt
            hereAt := now
        if goal.there and now - hereAt > 1800 {
            LogRun("At gold " goal.n ", but it does not burn. Going to other gold")
            goal.tries += 1, goal.skip := now + 15000 * goal.tries, goal := 0
        }
    }
}

; Advanced mode: the way it walks, drawn on the floor, and the gold that burns or that comes next
MineShowWay(track, m, burning) {
    if !advBox.Value
        return
    list := [], x := 960, y := 516
    loop Min(9, Ceil(track.Length / 3)) {
        p := track[Min(track.Length, A_Index * 3)], g := MineTo(p)
        if g.ahead < -0.6 or g.ahead > 3
            break
        spot := MineSpot(g.ahead, g.side)
        list.Push(["line", x * 1.333, y * 1.357, spot.x * 1.333, spot.y * 1.357, "", 0xFFC24D]), x := spot.x, y := spot.y
        if x < 0 or x > 1920 or y < 0 or y > 1009
            break
    }
    if m {
        g := MineTo(m), spot := MineSpot(Max(-0.5, g.ahead), g.side, m.z)
        list.Push(["ring", spot.x * 1.333, spot.y * 1.357, 24, 0, "Next", 0xFFC24D])
    }
    if burning {
        g := MineTo(burning), spot := burning.now = minePicture ? { x: burning.px, y: burning.py } : MineSpot(g.ahead, g.side, burning.z)
        list.Push(["ring", spot.x * 1.333, spot.y * 1.357, 32, 0, "Melting", 0xFF8A3D])
    }
    Esp("goal", 400, list)
}

; Does the mine close in half a minute, with enough time left to walk to the press and use it? That takes up to 15 seconds
MineClosing(shot) => (redAt := MineLastMinute(shot)) and A_TickCount - redAt > 28000 and A_TickCount - redAt < 43000

; Since when is ENDS IN at the top red? It gets that with 59 seconds left. 0 when it is not
MineLastMinute(shot) {
    static redAt := 0, seenAt := 0, looks := 0, lookAt := 0
    if A_TickCount - lookAt > 200 {
        lookAt := A_TickCount
        if MineRed(shot) {
            looks += 1, seenAt := A_TickCount
            if looks = 4
                redAt := A_TickCount
        } else if A_TickCount - seenAt > 5000
            looks := redAt := 0
    }
    return redAt
}

; Is this the main game? There half of the picture is bright green grass, and on the way there it is all white
MineHome(shot) {
    grass := white := 0
    loop 20 {
        y := 130 + A_Index * 40
        loop 40 {
            c := MinePixel(shot, 60 + A_Index * 44, y), r := c >> 16 & 255, g := c >> 8 & 255, b := c & 255
            grass += g > 130 and r < g * 0.5 and b < g * 0.5, white += r > 245 and g > 245 and b > 245
        }
    }
    return grass > 90 or white > 700
}

; Is there a red time in the picture, with the words above it?
MineRed(shot) {
    red := words := dark := 0
    loop 22 {
        y := 54 + A_Index * 2
        loop 44 {
            c := MinePixel(shot, 1411 + A_Index * 2, y), r := c >> 16 & 255, g := c >> 8 & 255, b := c & 255
            red += r > 190 and g > 50 and g < 115 and Abs(g - b) < 25, dark += r < 22 and g < 22 and b < 22
        }
    }
    if red < 90 or red > 420 or dark < 60
        return false
    loop 14 {
        y := 14 + A_Index
        loop 35 {
            c := MinePixel(shot, 1424 + A_Index * 2, y), r := c >> 16 & 255, b := c & 255
            words += r > 150 and Abs(r - b) < 30
        }
    }
    return words > 60 and words < 330
}

; How far it is from everywhere to the front of the press
MinePressField() {
    static field := 0, change := 0
    f := MineFloor(), to := MineAtlas.press
    if field and change = f.change
        return field
    goals := []
    loop 25 {
        k := MineSquare(to.x + (Mod(A_Index - 1, 5) - 2) * 0.08, to.y + ((A_Index - 1) // 5 - 2) * 0.08), at := MineMiddle(k)
        if f.list[k] and (at.x - to.x) ** 2 + (at.y - to.y) ** 2 < 0.0049
            goals.Push(k)
    }
    change := f.change
    return field := MineField(goals)
}

; Walks to the front of the press by the map. True when it says COLLECT there, or when it stands right in front of it, and
; "more" when the tank is not full yet
MineToPress(id) {
    to := MineAtlas.press, step := MineNewStep(), from := A_TickCount, turned := astray := false, hereAt := closer := 0
    LogRun(mineEmpty = 0.5 ? "The tank is full. Walking to the press" : "The mine closes soon. Pressing what is in the tank")
    try {
        while A_TickCount - from < 50000 {
            shot := MineLook(id), tank := MineTank(shot)
            ; it is empty already
            if tank >= 0 and tank < mineEmpty
                return true
            if MineMoved() or (astray := MineAstray()) or mineDoubt > 6000 {
                if !MineWhere(id, true, astray)
                    return false
                step := MineNewStep(), turned := false
                continue
            }
            placed := MinePlace(shot), MineSee(shot, 0, 0, placed)
            field := MinePressField(), track := MineTrack(field), rest := MineLeft(field, mineX, mineY) * 0.008
            ; close to it the camera looks at it from the side where it says COLLECT
            if rest < 0.7 and !turned {
                turned := true, turn := Mod(to.yaw - mineYaw + 36180, 360) - 180
                if Abs(turn) > 12 {
                    MineSteps(), MineTurnBy(turn, id), step.way := -1
                    continue
                }
            }
            if rest < 0.35 and MinePrompt(shot, MineRoof(shot)) {
                LogRun("At the press, after " Round((A_TickCount - from) / 1000, 1) " s")
                return true
            }
            if !turned and MineCamera(track, 0, id)
                step.way := -1
            left := MineStep(step, field, shot, id), MineShowWay(track, 0, 0)
            if left < 0
                return false
            if left > 0.03
                hereAt := 0
            else if !hereAt
                hereAt := A_TickCount
            else if A_TickCount - hereAt > 700 and closer < 3 {
                ; a bit closer to it, then it says it
                closer += 1, g := MineTo(MineAtlas.sign), MineWalked(), MineSteps(MineTowards(g.turn)*), Pause2(130, id), MineWalked(), MineSteps(), Pause2(250, id)
                shot := MineLook(id)
                if MinePrompt(shot, MineRoof(shot)) {
                    LogRun("At the press, one step closer, after " Round((A_TickCount - from) / 1000, 1) " s")
                    return true
                }
            } else if A_TickCount - hereAt > 1500 {
                ; the last gold is still on its way, or it was not enough
                if tank >= 0 and tank < 0.9 and mineEmpty = 0.5 {
                    if A_TickCount - hereAt < 3500 and A_TickCount - mineGainAt < 2000
                        continue
                    LogRun("In front of the press, but the tank is not full yet. Melting some more")
                    return "more"
                }
                LogRun("In front of the press, but it does not say COLLECT")
                return true
            }
            Pause2(10, id)
        }
    } finally
        MineKeys()
    return false
}

; Looks all around, so that it knows all the gold from the start
MineScan(id) {
    MineKeys(), MineLevel(id)
    loop 4 {
        loop 2
            MineLearn(MineLook(id), id), Pause2(20, id)
        close := 0
        for m in mineMap
            close += m.now = minePicture and m.high < 1 and MineInView(MineTo(m))
        if close > 1
            break
        if A_Index < 4
            MineTurnBy(90, id), Pause2(40, id)
    }
}

; Fills the tank. All the time it does two things at once, like a player: the flame burns at a rock in reach, and it already
; turns and walks to the next one meanwhile, as far as the flame still reaches. True when the tank is full
MineFill(id, most := 0) {
    global mineBurn := 0, mineIn := [], mineOut := "", mineAway, mineSpeed, mineBad, mineWalls, mineMap := [], mineX := 0, mineY := 0, mineWalk := A_TickCount
    fillAt := A_TickCount, last := -1, gainAt := A_TickCount, none := 0, stuckAt := 0, lostTimes := 0, blocked := 0, waits := 0, sureAt := 0, meltAt := 0, dry := [], around := 0
    mineBad := [], mineWalls := [], goalRock := 0, goalBest := 0, goalAt := 0, backAt := 0, goldAt := A_TickCount, side := "d", leftAt := 0, again := 0, noYaw := 0, noUntil := 0, burn := 0, left := 0, good := { x: 0, y: 0 }, loose := false, pastSide := 1
    global minePlan := []
    global mineZone := mineAway ? { x: 0, y: 0, size: 4.4, over: A_TickCount + 150000 } : 0
    if mineAway {
        ; it just used the press: turn around and out into the open, away from the ledges next to it
        mineAway := false, noYaw := mineYaw, noUntil := A_TickCount + 12000, backAt := A_TickCount
        MineTurnBy(180, id), MineGo(id, 1800, "w")
        loop 2
            MineLearn(MineLook(id), id), Pause2(20, id)
        good := { x: mineX, y: mineY }
    } else
        MineScan(id)
    try {
        loop {
            shot := MineLook(id), tank := MineTank(shot)
            if !burn
                MineEquip(shot, id)
            if GetKeyState("RButton", "P")
                mineCam.off := true
            if !burn and mineCam.off and A_TickCount - mineCam.at > 6000 and A_TimeIdleMouse > 300 {
                LogRun("The camera was moved. Setting it again")
                MineKeys(), MineLevel(id)
                mineMap := [], minePlan := [], goalRock := 0, gainAt := Max(gainAt, A_TickCount - 3000)
                loop 2
                    MineLearn(MineLook(id), id), Pause2(20, id)
                continue
            }
            if mineOut != "" {
                noYaw := mineOut, noUntil := A_TickCount + 20000, mineOut := "", goalRock := 0, burn := mineBurn := 0
                continue
            }
            if MineFull(shot)
                return true
            if most and !burn and A_TickCount - fillAt > most
                return "again"
            if tank > last + 0.01 or (tank >= 0 and tank < last)
                last := tank, gainAt := A_TickCount
            if mineGainAt > gainAt
                gainAt := goldAt := mineGainAt, around := 0
            ; only a real rise of the tank says that a place is good. A few litres can still come in from before
            while dry.Length and (tank > dry[1].tank + 0.015 or tank >= 0 and tank < dry[1].tank - 0.05 or A_TickCount - dry[1].at > 25000 or (mineX - dry[1].x) ** 2 + (mineY - dry[1].y) ** 2 > 4)
                dry.RemoveAt(1)
            if (moved := MineLearn(shot, id)) >= 0
                blocked := moved < 0.35 ? blocked + 1 : 0, sureAt := A_TickCount
            ; it stands against something: stay here until this rock is done
            if burn and moved >= 0 and moved < 0.5
                burn.stay := true
            ; it looks full and nothing comes in any more
            if A_TickCount - gainAt > 40000 and tank >= 0.98
                return true
            ; the gold takes about 3 seconds to get to the tank, so it only gives up on a place after that
            if !burn and tank < 0.98 and ((dry.Length > 1 or (dry.Length and around)) and A_TickCount - dry[1].at > 2400 and A_TickCount - meltAt > 4500 and (around or Stands()) or around > 1 or A_TickCount - gainAt > 14000) {
                Leave()
                continue
            }
            if !burn and tank < 0.98 and A_TickCount - gainAt > 4500 and MineDark() >= 60 {
                Climb()
                continue
            }
            if burn
                Burning(shot, tank)
            ; whatever the reason is: it never just stands there
            if burn
                MineStill(shot, true)
            else if MineStill(shot) > 2000 {
                Wake()
                continue
            }
            for q in dry
                if q.rock.now = minePicture and !q.rock.small and A_TickCount - q.at > 250
                    q.stands += 1
            rocks := [], near := []
            for m in mineMap
                ; what it just melted only counts when it is really still there
                if (m.seen > 3 or (m.seen > 1 and A_TickCount - m.at < 1500) or none or (minePlan.Length and m = minePlan[1])) and A_TickCount > m.skip and !(m.done and m.now != minePicture) and !(burn and m = burn.rock) and !Bad(m)
                    rocks.Push(MineTo(m))
            ; in reach and in the picture. It aims at the gold itself, so only at what it sees right now
            for q in rocks
                if q.rock.now = minePicture and q.far <= (q.rock.tries ? 0.38 : MineReach * 1.02) and q.rock.px > 260 and q.rock.px < 1660 and q.rock.py > 130 and q.rock.py < 880
                    near.Push(q)
            if near.Length {
                none := 0
                if !burn {
                    ; what is left of one that burned already comes first, then the one it was going to, then the closest
                    first := near[1], least := 9
                    for q in near
                        if (cost := q.far - (q.rock.size and q.rock.size < 0.045 ? 1 : 0) - (minePlan.Length and q.rock = minePlan[1] ? 0.5 : 0)) < least
                            least := cost, first := q
                    Start(first, shot)
                    rest := []
                    for q in rocks
                        if q != first
                            rest.Push(q)
                    rocks := rest
                }
            }
            if !burn
                MineFlame(false)
            way := MineKeepWay(rocks, GetKeyState("w"))
            if burn and !way.Length
                way := [MineTo(burn.rock)]
            if !way.Length {
                ; nothing close by: to the gold further away
                far := 0
                if !burn
                    for q in MineRocks(shot)
                        if MineReachable(q) and (!far or q.far < far.far) and !(A_TickCount < noUntil and Abs(Mod(mineYaw + q.turn - noYaw + 36180, 360) - 180) < 75)
                            far := q
                if far and A_TickCount - backAt > 6000 {
                    LookRound()
                    continue
                }
                if far {
                    none := 0, Straight()
                    if Abs(far.turn) > 6
                        MineTurnBy(far.turn, id)
                    if !GetKeyState("w")
                        MineStuck(0, true), MineWalked(), MineHold("w")
                    else if MineStuck(shot)
                        MineAround(id), around += 1
                    Pause2(25, id)
                    continue
                }
                MineSteps()
                ; none at all: look to the other sides first, then further into the mine
                if !burn and (none += 1) < 4
                    MineTurnBy(100, id)
                else if !burn {
                    LogRun("No gold around here. Walking on")
                    WalkOn(), none := 0
                }
                Pause2(30, id)
                continue
            }
            none := 0, goal := way[1]
            ; it should be right in the picture, and it has not been there for a while: it is gone
            if goal.rock.now = minePicture or Abs(goal.turn) >= 40
                goal.rock.looks := 0
            else
                goal.rock.looks := (goal.rock.HasProp("looks") ? goal.rock.looks : 0) + 1
            if !burn and goal.rock.looks > 9 and A_TickCount - goal.rock.at > 1800 {
                for m in mineMap
                    if m = goal.rock {
                        mineMap.RemoveAt(A_Index)
                        break
                    }
                Pause2(20, id)
                continue
            }
            MineShow(burn ? MineTo(burn.rock) : goal, burn)
            if burn {
                Onwards(goal, shot)
                Pause2(20, id)
                continue
            }
            ; the next one is far away. Maybe there is one right behind it
            if goal.rock != goalRock and goal.far > 2.2 and A_TickCount - backAt > 20000 {
                LookRound(), minePlan := []
                continue
            }
            ; is it really getting closer? Sliding along a wall looks like walking
            if goal.rock != goalRock
                LogRun("Going to gold, distance " Round(goal.far, 2) ", turn " Round(goal.turn))
            if goal.rock != goalRock or goal.far < goalBest - 0.1
                goalRock := goal.rock, goalBest := goal.far, goalAt := A_TickCount
            ; it should be right here, but there is nothing to see
            if goal.far < 0.5 and goal.rock.now != minePicture and (goal.rock.lost += 1) > 6 {
                for m in mineMap
                    if m = goal.rock {
                        mineMap.RemoveAt(A_Index)
                        break
                    }
                continue
            }
            if MineInView(goal) {
                keys := MineTowards(goal.turn)
                if !loose
                    MineStuck(0, true), blocked := 0, loose := true
                if blocked >= 2 or MineStuck(shot) or A_TickCount - goalAt > 1500
                    GetBy(goal)
                else
                    MineWalked(), MineSteps(keys*), Pause2(25, id)
                continue
            }
            Straight()
            if Abs(goal.turn) > (goal.far > 0.9 ? 8 : 14)
                MineTurnBy(goal.turn, id)
            stuck := GetKeyState("w") and MineStuck(shot)
            if !GetKeyState("w")
                MineStuck(0, true), MineWalked(), MineHold("w"), blocked := 0
            else if (blocked >= 2 or stuck) and !goal.rock.HasProp("hops") and MineLanes(shot)[2] < 12 and (goal.far > MineReach * 1.35 or goal.rock.tries)
                Hop(goal)
            else if blocked >= 4 or stuck or A_TickCount - goalAt > 1300 {
                ; nearly in reach: first from here
                if goal.far < MineReach * 1.35 and !goal.rock.tries and goal.rock.now = minePicture and !goal.rock.HasProp("from")
                    goal.rock.from := true, Start(goal, shot)
                else
                    Bumped(goal), MineWalked()
                blocked := 0
            } else
                Steer(goal, shot)
            Pause2(25, id)
        }
    } finally
        MineKeys()

    ; It walked sideways or backwards. From here on it is straight ahead again
    Straight() {
        if loose
            MineWalked(), MineSteps(), MineStuck(0, true), loose := false
    }

    ; Past what stands in front of it, before it walks into it. The gold itself is no obstacle
    Steer(goal, shot) {
        static at := 0, to := ""
        if A_TickCount - at < 90
            return
        at := A_TickCount, lanes := MineLanes(shot)
        ; rails go all the way across, and it can walk over those
        if goal.far > 0.8 and lanes[2] >= (to = "" ? 12 : 5) and Min(lanes[1], lanes[3]) < 5 {
            if to = "" or !GetKeyState(to)
                to := lanes[1] < lanes[3] ? "a" : "d"
            MineWalked(), MineSteps("w", to)
        } else if to != ""
            MineWalked(), MineSteps("w"), to := ""
    }

    ; It does not get any further. A barrel, a fence or a crate is low enough to jump over
    Hop(goal) {
        goal.rock.hops := 1
        LogRun("Something is in the way. Jumping over it")
        MineGo(id, 450, "w"), MineWalked(), MineKeys("w"), MineStuck(0, true), blocked := 0, goalAt := A_TickCount, goalBest := goal.far + 0.3
    }

    Start(q, shot) {
        burn := { rock: q.rock, from: A_TickCount, walked: 0, stay: false, turned: 0, step: A_TickCount, seen: A_TickCount, first: 0, best: 0, bestAt: A_TickCount, eyes: 0, gone: 0, closer: false, why: "" }, mineBurn := q.rock, q.rock.lit := A_TickCount
        if q.rock.sized != minePicture
            MineWatch(q.rock, shot)
        LogRun((q.rock.size and q.rock.size < 0.045 ? "Melting the rest of a rock" : "Melting") ", distance " Round(q.far, 2) ", at " Round(q.rock.px) "," Round(q.rock.py) ", size " Round(q.rock.size * 1000))
        Aim(shot)
    }

    ; One look all around, then it turns to where most of the gold on the floor is. False when there is none to see
    View() {
        most := 0, to := 0, begun := mineYaw
        loop 6 {
            if A_Index > 1
                MineTurnBy(60, id)
            Pause2(40, id), pic := MineLook(id), MineLearn(pic, id), sum := 0
            for q in MineRocks(pic)
                if q.far > 0.8 and q.far < 9 and Abs(q.turn) < 45 and MineReachable(q)
                    sum += 1
            ; not back to where nothing came in
            if A_TickCount < noUntil and Abs(Mod(mineYaw - noYaw + 36180, 360) - 180) < 60
                sum -= 4
            if sum > most
                most := sum, to := mineYaw
        }
        MineTurnBy(Mod((most ? to : begun) - mineYaw + 36180, 360) - 180, id)
        return most > 0
    }

    ; Further into the mine, until it sees gold or a wall
    WalkOn() {
        if !View()
            MineTurnBy(75, id)
        MineStuck(0, true), MineWalked(), MineHold("w"), from := A_TickCount
        while A_TickCount - from < 2500 {
            Pause2(30, id), shot := MineLook(id), MineLearn(shot, id)
            if A_TickCount - from > 300
                for q in MineRocks(shot)
                    if !q.fire and !q.high
                        return
            if MineStuck(shot)
                return MineSteps()
        }
    }

    ; Nothing moves in the picture: all keys up, another goal, and away from here
    Wake() {
        global minePlan := []
        q := goalRock ? MineTo(goalRock) : 0
        LogRun("It just stands here. Going another way. Keys " (GetKeyState("w") ? "w" : "-") (GetKeyState("a") ? "a" : "-") (GetKeyState("s") ? "s" : "-") (GetKeyState("d") ? "d" : "-") (q ? ", gold at " Round(q.far, 2) " turn " Round(q.turn) (q.rock.now = minePicture ? " seen" : " not seen") : ""))
        for key in ["w", "a", "s", "d", "Space"]
            Send "{" key " up}"
        MineFlame(false)
        if goalRock
            goalRock.skip := A_TickCount + 8000
        goalRock := 0, blocked := 0, turnTo := Random(100, 260)
        MineTurnBy(turnTo, id), MineGo(id, 900, "w"), MineSteps("w")
    }

    ; Looks to the other sides too, still walking
    LookRound() {
        Straight()
        backAt := A_TickCount
        loop 2 {
            MineTurnBy(120, id)
            loop 2
                Pause2(20, id), MineLearn(MineLook(id), id)
        }
    }

    ; Points the flame at the middle of the rock that burns, or at where it has to be
    Aim(shot) {
        rock := burn.rock, g := MineTo(rock), spot := MineSpot(g.ahead, g.side, 0.07)
        if rock.now = minePicture
            spot := { x: rock.px, y: rock.py }
        MineFlame(true, shot, spot.x, spot.y)
    }

    ; It watches the rock that burns. While the flame is on it, the rock gets smaller and smaller, and it is only done when the
    ; rock is gone. When it does not get smaller, the flame does not get there: closer, and in the end on to the next one
    Burning(shot, tank) {
        rock := burn.rock, now := A_TickCount, time := now - burn.from, here := rock.now = minePicture
        if here {
            burn.gone := 0, burn.seen := now
            if rock.sized = minePicture {
                burn.eyes += 1
                ; suddenly a big one: the small one is gone, and that is the one behind it
                if burn.best and burn.best < 0.04 and rock.size > burn.best * 1.45 and rock.size > 0.042
                    return Broken("the next one is right behind it")
                if !burn.first
                    burn.first := rock.size
                if !burn.best or rock.size < burn.best * 0.96
                    burn.best := rock.size, burn.bestAt := now
            }
        } else
            burn.gone += 1
        if burn.gone > 2 and now - burn.seen > 200 {
            ; the line around it only shows from close by
            if !burn.eyes and time < 1300 {
                burn.closer := true, Aim(shot)
                return
            }
            if !burn.eyes
                return Missed("There is nothing to see there", tank, 1500)
            ; it was still big: then something is in front of it, or it is out of the picture
            return burn.best > 0.041 ? Missed("It is out of sight", tank, 1500) : Broken("")
        }
        ; no line around it: then only the tank tells something
        slow := now - burn.bestAt
        if !burn.eyes and mineGainAt > burn.from + 900
            slow := Min(slow, now - mineGainAt)
        if slow > 2300 or time > 8000
            return Missed("The flame does not get to it", tank, 8000)
        burn.closer := slow > 750
        Aim(shot)
    }

    Broken(why) {
        global minePlan, mineBurn
        rock := burn.rock, time := A_TickCount - burn.from
        LogRun("Broken after " Round(time / 1000, 1) " s, size " Round(burn.first * 1000) " to " Round(burn.best * 1000) ", walked on for " Round(burn.walked / 1000, 1) " s" (burn.why = "" ? "" : ", " burn.why) (why = "" ? "" : ". " why))
        burn := mineBurn := 0, meltAt := A_TickCount, good := { x: mineX, y: mineY }, around := 0
        for m in mineMap
            if m = rock {
                mineMap.RemoveAt(A_Index)
                break
            }
        if minePlan.Length and minePlan[1] = rock
            minePlan := []
    }

    Missed(why, tank, ms) {
        global minePlan, mineBurn
        rock := burn.rock
        LogRun(why ". Going on. After " Round((A_TickCount - burn.from) / 1000, 1) " s, size " Round(burn.first * 1000) " to " Round(burn.best * 1000) ", distance " Round(MineTo(rock).far, 2))
        burn := mineBurn := 0, rock.skip := A_TickCount + ms, rock.tries += 1
        if ms > 2000 {
            dry.Push({ x: rock.x, y: rock.y, at: A_TickCount, tank: tank, rock: rock, stands: 0 })
            if rock.tries > 1
                Ban(rock, 0.15, 60000)
        }
        if minePlan.Length and minePlan[1] = rock
            minePlan := []
    }

    ; While a rock burns it already walks towards the next one, without turning, as far as the flame still reaches this one
    Onwards(goal, shot) {
        ; its own ones: MineFill has a side too, the way it slides along a wall
        local side := 0, far := 0
        g := MineTo(burn.rock), MineWalked(), step := A_TickCount - burn.step, burn.step := A_TickCount
        if burn.closer {
            burn.why := "closer"
            if g.far > 0.22 and !burn.stay
                loose := true, MineSteps(MineTowards(g.turn)*)
            else
                MineSteps()
            return
        }
        why := burn.stay ? "in the way" : A_TickCount - burn.seen > 250 ? "not seen" : A_TickCount - mineSure > 1200 ? "unsure" : goal.far <= 0.3 ? "close" : ""
        if why = ""
            for turn in [goal.turn, goal.turn + 45, goal.turn - 45] {
                keys := A_Index = 1 ? MineTowards(turn) : MineWays[Mod(Round(turn / 45) + 8, 8) + 1]
                ahead := g.ahead, side := g.side, part := keys.Length = 2 ? 0.05 : 0.07
                for key in keys
                    ahead -= key = "w" ? part : key = "s" ? -part : 0, side -= key = "d" ? part : key = "a" ? -part : 0
                far := Sqrt(ahead * ahead + side * side), spot := MineSpot(ahead, side, 0.07)
                if (far < MineReach * 0.88 or far < g.far) and (far > 0.22 or far > g.far) and spot.y < 860 and spot.y > 130 and spot.x > 280 and spot.x < 1640 {
                    loose := true, MineSteps(keys*), burn.walked += step
                    return
                }
            }
        MineSteps(), burn.why := why = "" ? "reach" : why
    }

    ; Something is in the way. First a jump over it, then around it on one side and on the other, always without turning the
    ; camera. After that it goes to other gold
    GetBy(goal) {
        global minePlan
        rock := goal.rock, bumps := rock.bumps := (rock.HasProp("bumps") ? rock.bumps : 0) + 1, at := Mod(Round(goal.turn / 45) + 8, 8)
        if bumps = 1 {
            LogRun("Something is in the way. Jumping over it")
            MineGo(id, 550, MineWays[at + 1]*)
        } else if bumps < 4 {
            past := bumps = 3 ? -pastSide : pastSide
            LogRun("Something is in the way. Going around it, " (past > 0 ? "right" : "left"))
            free := MineGo(id, 700, MineWays[Mod(at + past * 2 + 8, 8) + 1]*)
            ; nothing on that side: the other one first next time
            if !free
                pastSide := -past
            MineGo(id, 500, MineWays[Mod(at + past + 8, 8) + 1]*)
        } else {
            LogRun("No way to that gold. Going to other gold")
            a := (mineYaw + goal.turn) / 57.2958
            loop 3
                mineWalls.Push({ x: mineX + 0.2 * Sin(a) + (A_Index - 2) * 0.25 * Cos(a), y: mineY + 0.2 * Cos(a) - (A_Index - 2) * 0.25 * Sin(a), over: A_TickCount + 25000 })
            Ban(rock, 0.2, 25000), rock.skip := A_TickCount + 25000, rock.bumps := 0, minePlan := [], goalRock := 0, around += 1
        }
        MineWalked(), MineStuck(0, true), blocked := 0, goalAt := A_TickCount, goalBest := goal.far + 0.2
    }

    ; Nothing comes in here: the gold is up on a ledge, or it is down in a hole itself. It turns its back on it and goes to
    ; other gold. Its place on the map is a bit off after bumping into things, but where it looks is always right
    Leave() {
        global minePlan := []
        LogRun("No gold comes in here. Going somewhere else")
        again := A_TickCount - leftAt < 25000 ? again + 1 : 0
        MineWalked(), MineKeys()
        noYaw := mineYaw + (dry.Length ? MineTo(dry[dry.Length]).turn : 0), noUntil := A_TickCount + 10000
        ; and it stays away from this place for a while
        mineMap := [], mineBad := [{ x: mineX, y: mineY, size: 1.9, over: A_TickCount + 45000 }], mineWalls := [], dry := [], around := 0, blocked := 0, goalRock := 0
        back := MineTo(good), free := false
        if back.far > 0.4 {
            ; it could walk there before, so that way is free. Not on past the press, between the high rocks
            MineTurnBy(back.turn, id), free := MineGo(id, Min(6000, back.far / 0.3 * 1000), "w")
            if free
                View()
        } else {
            if again or !View()
                MineTurnBy(noYaw + 180 - mineYaw, id)
            free := !again and MineGo(id, 3000, "w")
        }
        if !free {
            ; still a wall: it is in a hole. Sliding along the wall, at a corner along the next one. Pushing against it all the
            ; time, it slips out by itself where there is an opening
            LogRun("Looking for the way out of here")
            from := A_TickCount
            while A_TickCount - from < 40000 and !(MineGo(id, 6000, "w", side) and MineGo(id, 2200, "w"))
                ; always the same turn can go round in circles, so after once all the way around it is a different one
                MineTurnBy(Mod(A_Index, 7) ? (side = "d" ? 90 : -90) : Random(50, 310), id)
            ; and the gold it comes from is behind it
            noYaw := mineYaw + 180, noUntil := A_TickCount + 10000
        }
        MineKeys(), gainAt := leftAt := backAt := A_TickCount
        loop 2
            MineLearn(MineLook(id), id), Pause2(20, id)
    }

    ; It is in the dark gap between the high steps and the wall. The way out is over the low stairs in there: jumping along the
    ; wall, around every corner, until it is light again
    Climb() {
        global minePlan := []
        LogRun("In a dark gap. Climbing out")
        MineKeys(), from := A_TickCount, turns := 0
        while A_TickCount - from < 45000 {
            MineGo(id, 5000, "w", side)
            if (now := MineDark(, 1600)) >= 0 and now < 42
                break
            turns += 1
            MineTurnBy(Mod(turns, 6) ? (side = "d" ? 90 : -90) : Random(50, 310), id)
        }
        LogRun("Out of the gap after " Round((A_TickCount - from) / 1000) " s")
        MineKeys(), noYaw := mineYaw + 180, noUntil := A_TickCount + 12000
        mineMap := [], mineBad := [{ x: mineX, y: mineY, size: 1.2, over: A_TickCount + 30000 }], mineWalls := [], dry := [], around := 0, blocked := 0, goalRock := 0
        View(), MineGo(id, 1500, "w"), gainAt := backAt := A_TickCount
    }

    ; Is the rock it just fired at still there, as big as before? When not, its gold is only on the way
    Stands() {
        if A_TickCount - dry[dry.Length].at > 4500
            return true
        for q in dry
            if q.stands > 1
                return true
        return false
    }

    ; Turns around for a moment, to see the gold at its back
    Behind() {
        MineKeys(), backAt := A_TickCount, MineTurnBy(180, id)
        loop 2
            Pause2(30, id), MineLearn(MineLook(id), id)
        MineStuck(0, true)
    }

    ; Something is in the way to this one. It remembers where, so that it picks gold with a free way there from now on
    Bumped(goal) {
        global minePlan := []
        around += 1, bumps := goal.rock.HasProp("bumps") ? goal.rock.bumps + 1 : 1, goal.rock.bumps := bumps
        a := (mineYaw + goal.turn) / 57.2958
        mineWalls.Push({ x: mineX + 0.2 * Sin(a), y: mineY + 0.2 * Cos(a), over: A_TickCount + 15000 })
        if bumps > 1
            Ban(goal.rock, 0.22, 25000)
        Behind()
        other := false
        for m in mineMap
            if m != goal.rock and m.seen > 1 and A_TickCount > m.skip and !Bad(m) and (q := MineTo(m)).far < 2.5 and !MineWall(q)
                other := true
        if other
            LogRun("Something is in the way. Going to other gold")
        else
            MineAround(id)
        goalRock := 0
    }

    ; Is there still gold at the place it just melted? What is left there gives the rest of it, and it is close by
    Leftover(rocks) {
        global minePlan
        if A_TickCount - left.at > 2500
            return left := 0
        for q in rocks
            if q.rock.now = minePicture and q.far < 1 and (q.rock.x - left.x) ** 2 + (q.rock.y - left.y) ** 2 < 0.04 {
                if (left.count += 1) > 1 {
                    if !(minePlan.Length and minePlan[1] = q.rock)
                        LogRun("Not all of it melted. Going back to the rest"), minePlan.InsertAt(1, q.rock)
                    q.rock.tries := Max(1, q.rock.tries), left := 0
                }
                return
            }
    }

    Ban(p, size, ms) => mineBad.Push({ x: p.x, y: p.y, size: size, over: A_TickCount + ms })

    Bad(m) {
        if A_TickCount < noUntil and Abs(Mod(mineYaw + MineTo(m).turn - noYaw + 36180, 360) - 180) < 75
            return true
        ; near the press only what it has clearly seen down on the floor
        if m.high >= 2 or (MineNearPress(m.x, m.y) and (m.high > -3 or !mineZone or (m.x - mineZone.x) ** 2 + (m.y - mineZone.y) ** 2 < 1.2))
            return true
        i := mineBad.Length
        while i > 0 {
            p := mineBad[i]
            if A_TickCount > p.over
                mineBad.RemoveAt(i)
            else if (p.x - m.x) ** 2 + (p.y - m.y) ** 2 < p.size ** 2
                return true
            i -= 1
        }
        return false
    }
}

; Advanced mode: the gold it is going to, and the one after that. All of the way would only jump around while it walks
MineShow(q, burns) {
    spot := q.rock.now = minePicture ? { x: q.rock.px, y: q.rock.py } : MineSpot(Max(-0.3, q.ahead), q.side, 0.06), x := spot.x * 1.333, y := spot.y * 1.357
    if burns
        Esp("goal", 400, [["ring", x, y, 30, 0, "Melting", 0xFF8A3D]])
    else
        Esp("goal", 400, [["line", 1280, 700, x, y, "", 0xFFC24D], ["ring", x, y, 22, 0, "Going here", 0xFFC24D]])
}

; Follows the yellow arrows to the press and uses it. True when the tank is empty again
; Is it really full? The bar looks full a bit earlier, but the arrows to the press only come when it says FULL!
MineFull(shot) {
    if MineTank(shot) < 0.95
        return false
    ; TANK FULL! USE THE PRESS! at the top
    n := 0
    loop 60 {
        y := 175 + A_Index
        loop 130 {
            c := MinePixel(shot, 700 + A_Index * 4, y)
            n += (c & 255) > 235 and ((c >> 8) & 255) > 235 and ((c >> 16) & 255) > 235
        }
    }
    if n > 900 and n < 2600
        return true
    ; or FULL! above the tank. The numbers are wider, and they end further to the left
    n := 0, left := 9999, right := 0
    loop 30 {
        y := 247 + A_Index
        loop 120 {
            x := 1795 + A_Index, c := MineSide(shot, x, y)
            if (c & 255) > 215 and ((c >> 8) & 255) > 215 and ((c >> 16) & 255) > 215
                n += 1, left := Min(left, x), right := Max(right, x)
        }
    }
    return n > 335 and n < 415 and left > 1811 and left < 1820 and right > 1893 and right < 1900
}

MinePress(id) {
    global phase
    Say(phase := "The tank is full. Going to the press")
    start := A_TickCount, tapped := 0, turned := 0, sure := false, side := "d", sideAt := 0, prompted := false, MineStuck(0, true)
    try {
        while A_TickCount - start < 70000 {
            shot := MineLook(id), tank := MineTank(shot)
            if tank >= 0 and tank < mineEmpty {
                MineKeys()
                ; the coins come when it is empty
                loop 40 {
                    if MineTank(MineLook(id)) < 0.03
                        break
                    Pause2(250, id)
                }
                Pause2(300, id)
                global mineAway := true, mineX := MineAtlas.press.x, mineY := MineAtlas.press.y, mineWalk := A_TickCount, mineLost := 0, mineDoubt := 0
                return true
            }
            sure := sure or MineFull(shot)
            if !sure and turned > 9 {
                LogRun("No arrows to the press, so it is not full yet")
                return "more"
            }
            press := 0
            for q in MinePieces(shot, IsPressRed, 130, 40, 1780, 900, 8, 24, 20)
                if !press or q.n > press.n
                    press := q
            ; right in front of it the whole picture is red: then the press is working
            if press and press.n > 1500 {
                MineKeys()
                Pause2(200, id)
                continue
            }
            ; it says COLLECT: stand still and hold E
            roof := MineRoof(shot)
            if MinePrompt(shot, roof) {
                prompted := true, MineKeys()
                LogRun("Pressing E at the press")
                Pause2(80, id), MineTap("e", id, 700), from := A_TickCount
                ; the camera shows the press for about 4 seconds, and then the tank is empty. Until then it does nothing. When it
                ; still says COLLECT after a while, the key did not count
                while A_TickCount - from < 9000 {
                    shot := MineLook(id)
                    if (tank := MineTank(shot)) >= 0 and tank < mineEmpty
                        break
                    if A_TickCount - from > 2000 and MinePrompt(shot, MineRoof(shot))
                        break
                    Pause2(150, id)
                }
                continue
            }
            ; at the press, but not in front of it: around it, facing it, until it says COLLECT
            if roof and roof.y > 235 and (press or roof.n > 110) {
                turned := 0
                if !sideAt
                    sideAt := A_TickCount, MineStuck(0, true), LogRun("At the press. Looking for its front")
                if Abs(roof.x - 960) > 60
                    MineTurnBy(Max(-60, Min(60, MineFar(roof.x) * MineTurn)), id)
                if MineStuck(shot) or A_TickCount - sideAt > 9000 {
                    ; something is there: a bit back, and then the other way around
                    side := side = "d" ? "a" : "d", sideAt := A_TickCount
                    MineKeys("s", side), Pause2(600, id), MineStuck(0, true)
                }
                if roof.y < 300
                    MineKeys("w", side)
                else if roof.y > 440
                    MineKeys("s", side)
                else
                    MineKeys(side)
                Pause2(40, id)
                continue
            }
            if sideAt
                MineKeys(), sideAt := 0
            way := MineWay(shot, roof)
            if way {
                Esp("goal", 500, [["line", 1280, 700, way.x * 1.333, way.y * 1.357, "", 0xFFD23D]])
                if Abs(way.turn) > 9
                    MineTurnBy(Max(-60, Min(60, way.turn)), id)
                turned := 0
            } else if press {
                MineFace(press.x, id)
                turned := 0
            } else {
                MineKeys()
                MineTurnBy(100 * MineTurn, id)
                if (turned += 1) > 14
                    MineKeys("w"), Pause2(1500, id), turned := 0
                continue
            }
            MineHold("w")
            ; E only does something at the press, and at the exit far away from it
            if !prompted and A_TickCount - start > 25000 and press and press.n > 110 and A_TickCount - tapped > 450
                MineTap("e", id, 500), tapped := A_TickCount
            if MineStuck(shot)
                MineAround(id)
            Pause2(50, id)
        }
    } finally
        MineKeys()
    LogRun("Did not get to the press")
    return false
}

; Where the arrows on the ground go, seen from your character: how far to turn in degrees. 0 = no arrows
; The yellow roof of the press, or 0
MineRoof(shot) {
    roof := 0
    for q in MinePieces(shot, IsArrow, 130, 40, 1770, 900, 6, 18, 2)
        if q.w >= 90 and q.h >= 54 and q.n >= 70 and q.n * 36 > q.w * q.h * 0.1 and (!roof or q.n > roof.n)
            roof := q
    return roof
}

IsPrompt(r, g, b) => r > 78 and r < 128 and Abs(r - g) < 16 and Abs(g - b) < 16

; [E] COLLECT: a gray circle with an E in a dark box, with white letters next to it. 0 when it is not there
MinePrompt(shot, roof) {
    ; its box can cover the roof. Then it is close to the middle of the picture
    if !roof
        roof := { x: 860, y: 380 }
    for q in MinePieces(shot, IsPrompt, Integer(Max(140, roof.x - 190)), Integer(Max(60, roof.y - 20)), Integer(Min(1700, roof.x + 330)), Integer(Min(900, roof.y + 330)), 4, 12, 4) {
        if q.w < 36 or q.w > 96 or q.h < 36 or q.h > 84 or q.n < 50
            continue
        ; the piece can have a bit of what is behind it, so the middle is not exact
        for at in [[q.l + q.w / 2, q.t + q.h / 2], [q.x, q.y], [q.x, q.y - 8], [q.x, q.y + 8]]
            if MineWords(shot, at[1], at[2])
                return { x: at[1], y: at[2] }
    }
    return 0
}

; Is there a dark box with white letters to the right of this spot?
MineWords(shot, x, y) {
    night := 0, letters := 0
    ; the box above and below the letters is dark
    loop 14 {
        at := A_Index
        for dy in [-24, -20, 18, 22]
            c := MinePixel(shot, x + 36 + at * 5, y + dy), night += Max(c >> 16 & 255, c >> 8 & 255, c & 255) < 75
    }
    loop 48 {
        at := A_Index
        for dy in [-6, -3, 0, 3, 6]
            c := MinePixel(shot, x + 34 + at * 2, y + dy), letters += Min(c >> 16 & 255, c >> 8 & 255, c & 255) > 150
    }
    return night >= 50 and letters >= 10 and letters < 150
}

MineWay(shot, roof := 0) {
    sx := 0, sy := 0, sum := 0, count := 0, list := [], ahead := 0
    for q in MinePieces(shot, IsArrow, 130, 40, 1770, 900, 6, 18, 2) {
        dx := q.x - 960, dy := q.y - 540, far := Sqrt(dx * dx + dy * dy)
        ; one arrow, not something big in that color
        if q.w > 130 or q.h > 460 or far < 45 or far > 420
            continue
        ; the press itself has the same color
        if roof and q.x > roof.l - 70 and q.x < roof.l + roof.w + 70 and q.y > roof.t - 90 and q.y < roof.t + roof.h + 90
            continue
        list.Push(q)
        if dy < 0 and Abs(dx) < -dy
            ahead += q.n
    }
    for q in list {
        dx := q.x - 960, dy := q.y - 540, far := Sqrt(dx * dx + dy * dy)
        ; when they are in front of you, nothing behind you counts
        if ahead >= 14 and !(dy < 0 and Abs(dx) < -dy)
            continue
        part := q.n / far, sx += dx / far * part, sy += dy / far * part, sum += part, count += q.n
    }
    if count < 5
        return 0
    sx /= sum, sy /= sum
    ; all around you means it is something else
    if sx * sx + sy * sy < 0.35
        return 0
    ; the camera looks down on the ground, so what is far away is closer together
    turn := DllCall("msvcrt\atan2", "double", sx, "double", -sy * 1.7, "cdecl double") * 57.2958
    return { turn: turn, x: 960 + sx * 250, y: 540 + sy * 250 }
}

; ---------- RECORDER ----------
; With the toggle on, every run saves what the macro sees and what it decides in
; the runs folder. Nothing is sent anywhere.
RecordShot(shot, every) {
    global recAt, recCount
    if !recBox.Value or state != "running" or A_TickCount - recAt < every
        return
    if recDir = ""
        OpenRun()
    recAt := A_TickCount
    name := Format("p{:05}_{:07}.jpg", recCount + 1, A_TickCount - startedAt)
    path := A_ScriptDir "\" recDir "\" name
    if !SaveJpeg(shot, path)
        return
    recCount += 1
    recFiles.Push(path)
    if recFiles.Length > RecordKeep
        try FileDelete recFiles.RemoveAt(1)
}

; Makes a folder for this run and removes the oldest ones made by this recorder
OpenRun() {
    global recDir
    old := ""
    loop files A_ScriptDir "\runs\run-*", "D"
        old .= A_LoopFilePath "`n"
    old := StrSplit(Sort(RTrim(old, "`n")), "`n")
    loop old.Length - RecordRuns + 1
        if old[A_Index] != ""
            try DirDelete old[A_Index], true
    recDir := "runs\run-" FormatTime(, "yyyyMMdd-HHmmss")
    DirCreate A_ScriptDir "\" recDir
    LogRun(pickHunt.Value ? "Hunt, shoot right away: " sightList.Text : pickIndex.Value ? "Index hunt" : pickMystery.Value ? "Mystery hunt: " (FillsMystery() ? "index" : Zones[indexZone].name) : pickLeader.Value ? "Leaderboard" : pickEvent.Value ? "Event: Goblin Mine" : "Shooting range")
}

; Writes a message to the log of this run, unless it is the same as the last one
LogRun(text) {
    static last := ""
    if recDir = "" or !recBox.Value or text = last
        return
    last := text
    try FileAppend (A_TickCount - startedAt) "`tp" Format("{:05}", recCount) "`t" StrReplace(text, "`n", " | ") "`n", A_ScriptDir "\" recDir "\log.txt", "UTF-8"
}

SaveJpeg(shot, path) {
    static token := 0, clsid := 0
    if !token {
        DllCall("LoadLibrary", "str", "gdiplus")
        input := Buffer(24, 0)
        NumPut("uint", 1, input)
        DllCall("gdiplus\GdiplusStartup", "uptr*", &token, "ptr", input, "ptr", 0)
        clsid := Buffer(16)
        DllCall("ole32\CLSIDFromString", "wstr", "{557CF401-1A04-11D3-9A73-0000F81EF32E}", "ptr", clsid)
    }
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", shot.w, "int", shot.h, "int", shot.w * 4, "int", 0x22009, "ptr", shot.bits, "ptr*", &img := 0)
    if !img
        return false
    result := DllCall("gdiplus\GdipSaveImageToFile", "ptr", img, "wstr", path, "ptr", clsid, "ptr", 0)
    DllCall("gdiplus\GdipDisposeImage", "ptr", img)
    return result = 0
}

; ---------- FINDING THE BUBBLE ----------

InNoClickZone(fx, fy) {
    for z in NoClickZones
        if fx >= z[1] and fx <= z[3] and fy >= z[2] and fy <= z[4]
            return true
    return false
}

; Copies the Roblox picture into memory. Returns its pixels, size and screen position.
Capture(hwnd) {
    static dc := 0, bmp := 0, bits := 0, w := 0, h := 0
    rc := Buffer(16, 0), pt := Buffer(8, 0)
    DllCall("GetClientRect", "ptr", hwnd, "ptr", rc)
    DllCall("ClientToScreen", "ptr", hwnd, "ptr", pt)
    cw := NumGet(rc, 8, "int"), ch := NumGet(rc, 12, "int")
    if cw < 200 or ch < 200
        return 0
    if !dc
        dc := DllCall("CreateCompatibleDC", "ptr", 0, "ptr")
    if cw != w or ch != h {
        info := Buffer(40, 0)
        NumPut("uint", 40, "int", cw, "int", -ch, "ushort", 1, "ushort", 32, info)
        new := DllCall("CreateDIBSection", "ptr", dc, "ptr", info, "uint", 0, "ptr*", &newBits := 0, "ptr", 0, "uint", 0, "ptr")
        if !new
            return 0
        DllCall("SelectObject", "ptr", dc, "ptr", new)
        if bmp
            DllCall("DeleteObject", "ptr", bmp)
        bmp := new, bits := newBits, w := cw, h := ch
    }
    sx := NumGet(pt, 0, "int"), sy := NumGet(pt, 4, "int")
    screen := DllCall("GetDC", "ptr", 0, "ptr")
    ok := DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", w, "int", h, "ptr", screen, "int", sx, "int", sy, "uint", 0xCC0020)
    DllCall("ReleaseDC", "ptr", 0, "ptr", screen)
    return ok ? { bits: bits, w: w, h: h, x: sx, y: sy } : 0
}

; Looks for a purple circle with a black ring and a yellow hand in the middle.
; scale = 1 when the window is 2560 pixels wide.
FindBubble(bits, w, h, scale) {
    step := Max(8, Round(24 * scale))
    reach := Round(340 * scale), purples := []
    y := step
    while y < h {
        x := step
        while x < w {
            if IsPurple(NumGet(bits, (y * w + x) * 4, "uint")) {
                purples.Push([x, y])
                ; The middle between the black ring above and below is the center height
                top := Walk(bits, w, h, x, y, 0, -1, reach)
                bottom := Walk(bits, w, h, x, y, 0, 1, reach)
                if top >= 0 and bottom >= 0 {
                    cy := y + (bottom - top) // 2
                    left := Walk(bits, w, h, x, cy, -1, 0, reach)
                    right := Walk(bits, w, h, x, cy, 1, 0, reach)
                    if left >= 0 and right >= 0 {
                        cx := x + (right - left) // 2
                        r := (left + right) / 2
                        if r >= 45 * scale and r <= 170 * scale and IsBubble(bits, w, h, cx, cy, r)
                            return { x: cx, y: cy, r: Round(r) }
                    }
                }
            }
            x += step
        }
        y += step
    }
    return purples.Length >= 4 ? FindCovered(bits, w, h, scale, purples) : 0
}

; Finds a bubble that is partly behind a bar, a button or text. Works out the circle from
; the pieces of its black ring that still show, and returns a purple spot that is not covered.
FindCovered(bits, w, h, scale, purples) {
    ; where the purple ends at something black: the ring, or the border of what covers it
    ends := []
    for p in purples {
        if A_Index > 150
            break
        for d in [[1, 0], [-1, 0], [0, 1], [0, -1]] {
            x := p[1], y := p[2]
            while x > 0 and y > 0 and x < w - 1 and y < h - 1 and IsPurple(NumGet(bits, (y * w + x) * 4, "uint"))
                x += d[1], y += d[2]
            loop 5 {
                if IsDark(Pixel(bits, w, h, x, y)) {
                    ends.Push([x, y])
                    break
                }
                x += d[1], y += d[2]
            }
        }
    }
    if ends.Length < 6
        return 0
    low := 45 * scale, high := 170 * scale, best := 0, bestScore := 0
    ; three points make a circle. Tries many and keeps the one that fits the picture best
    loop 500 {
        a := ends[Random(1, ends.Length)], b := ends[Random(1, ends.Length)], c := ends[Random(1, ends.Length)]
        bx := b[1] - a[1], by := b[2] - a[2], ex := c[1] - a[1], ey := c[2] - a[2]
        cross := 2 * (bx * ey - by * ex)
        if Abs(cross) < 800 * scale * scale
            continue
        bb := bx * bx + by * by, ee := ex * ex + ey * ey
        ux := (ey * bb - by * ee) / cross, uy := (bx * ee - ex * bb) / cross
        r := Sqrt(ux * ux + uy * uy)
        if r < low or r > high
            continue
        score := RingScore(bits, w, h, a[1] + ux, a[2] + uy, r)
        if score > bestScore
            bestScore := score, best := { x: a[1] + ux, y: a[2] + uy, r: r }
        if score >= 30
            break
    }
    ; a third of the ring has to show
    if bestScore < 12 or !FadeFits(bits, w, h, best)
        return 0
    return OpenSpot(bits, w, h, best)
}

; How many of 36 places around the circle are purple inside and black on the ring
RingScore(bits, w, h, cx, cy, r) {
    static turns := CircleSpots(36)
    n := 0
    for s in turns {
        if IsPurple(Pixel(bits, w, h, cx + s[1] * r * 0.94, cy + s[2] * r * 0.94)) and IsDark(Pixel(bits, w, h, cx + s[1] * r * 1.03, cy + s[2] * r * 1.03))
            n += 1
        else if A_Index = 26 and n < 3
            return 0
    }
    return n
}

CircleSpots(count) {
    spots := []
    loop count
        spots.Push([Cos(A_Index * 6.2831853 / count), Sin(A_Index * 6.2831853 / count)])
    return spots
}

; The purple gets darker from top to bottom, so its color must match its height in the circle
FadeFits(bits, w, h, b) {
    static turns := CircleSpots(24)
    right := 0, wrong := 0
    for share in [0.25, 0.5, 0.7, 0.88]
        for s in turns {
            c := Pixel(bits, w, h, b.x + s[1] * b.r * share, b.y + s[2] * b.r * share)
            if !IsPurple(c)
                continue
            if Abs(((c >> 16) & 255) - (174 - 41 * s[2] * share)) <= 16
                right += 1
            else
                wrong += 1
        }
    return right >= 20 and wrong <= right * 0.15
}

; The place nearest to the middle where the purple is open all around, or 0
OpenSpot(bits, w, h, b) {
    static turns := CircleSpots(8), places := CircleSpots(24)
    loop 9 {
        share := (A_Index - 1) * 0.1
        for s in places {
            x := b.x + s[1] * b.r * share, y := b.y + s[2] * b.r * share
            if InNoClickZone(x / w, y / h)
                continue
            open := IsPurple(Pixel(bits, w, h, x, y))
            for q in turns
                open := open and IsPurple(Pixel(bits, w, h, x + q[1] * b.r * 0.1, y + q[2] * b.r * 0.1))
            if open
                return { x: Round(x), y: Round(y), r: Round(b.r) }
        }
    }
    return 0
}

; Number of pixels until the first dark one, or -1
Walk(bits, w, h, x, y, dx, dy, reach) {
    loop reach {
        px := x + dx * A_Index, py := y + dy * A_Index
        if px < 0 or py < 0 or px >= w or py >= h
            return -1
        if IsDark(NumGet(bits, (py * w + px) * 4, "uint"))
            return A_Index
    }
    return -1
}

IsBubble(bits, w, h, cx, cy, r) {
    ; Angles around the circle, leaving out the lower right where the "x2" is
    static angles := [90, 135, 180, 225, 270, 315, 350]
    purple := 0, dark := 0
    for a in angles {
        c := Cos(a * 0.0174533), s := Sin(a * 0.0174533)
        if IsPurple(Pixel(bits, w, h, cx + c * r * 0.85, cy + s * r * 0.85))
            purple += 1
        if IsDark(Pixel(bits, w, h, cx + c * r * 1.03, cy + s * r * 1.03))
            dark += 1
    }
    if purple < 6 or dark < 5
        return false
    hand := 0
    for p in [[0, 0], [0, 0.15], [0.1, 0.1], [-0.05, 0.2], [0.1, 0.25]]
        if IsHand(Pixel(bits, w, h, cx + p[1] * r, cy + p[2] * r))
            hand += 1
    return hand >= 3
}

Pixel(bits, w, h, x, y) {
    x := Round(x), y := Round(y)
    if x < 0 or y < 0 or x >= w or y >= h
        return 0x00FF00
    return NumGet(bits, (y * w + x) * 4, "uint")
}

; The bubble fades from D489FE at the top to 8228E5 at the bottom
IsPurple(c) {
    r := (c >> 16) & 255
    if r < 120 or r > 222
        return false
    g := (c >> 8) & 255, b := c & 255
    return Abs(g - (137 - (212 - r) * 1.18)) <= 14 and Abs(b - (254 - (212 - r) * 0.3)) <= 14
}

IsHand(c) => Abs(((c >> 16) & 255) - 255) <= 20 and Abs(((c >> 8) & 255) - 220) <= 20 and Abs((c & 255) - 93) <= 30

IsDark(c) => ((c >> 16) & 255) < 50 and ((c >> 8) & 255) < 50 and (c & 255) < 50

ReleaseButton(*) {
    if GetKeyState("LButton")
        Click "Up"
}
