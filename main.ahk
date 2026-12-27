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

Version := "1.7.7"     ; must be the same as the release on GitHub, or the update banner never goes away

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
GoldShare  := 0.3      ; a red thing with more yellow than this is a present, not a peppermint animal
SantaBeat  := 29150    ; ms between two gift bombs of Santa in Subzero. Every server has its own moment, so it learns that
SantaWait  := 4000     ; mystery hunt: wait for the gift bomb when it comes within this many ms, instead of shooting an animal without it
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
    [0.86, 0.40, 1.00, 0.60],   ; Xmas Pass and pets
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
presents := 0          ; presents it got
peppers := 0           ; peppermint animals it hit
pepperShot := false    ; the last shot was at one
santa := 0             ; between which two moments a gift bomb fell, or 0 when it does not know yet
santaSeen := []        ; when it saw Santa in the sky, far enough to be almost at Subzero
santaNear := 0         ; when it last saw him that far, on the way to Subzero
santaNone := 0         ; when it last looked at Subzero without a peppermint animal in sight
santaSaw := 0          ; and when with one
santaOdd := 0          ; times in a row that one came at another moment than it thought
santaMiss := 0         ; times in a row that it waited for nothing
presentLater := false  ; peppermint animals go first, so it leaves presents alone until it looked in Subzero
presentNot := 0        ; the one it could not find, so it does not keep trying
presentWait := 0       ; how long it waited for animals next to this present, in ms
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
BannerH := 34, bannerTop := 0    ; the update banner. bannerTop = how far it pushes the menu down now
page := "macro"
hovered := 0
parts := []            ; everything drawn in the menu

ui := Gui("+AlwaysOnTop -MaximizeBox", AppName)
ui.MarginX := 0, ui.MarginY := 0
ui.SetFont("s10", "Segoe UI")

; --- left bar
navMacro := MenuPart("nav", "all", 14, 154, 162, 32, "Macro", { under: "side", click: (*) => ShowPage("macro") })
navRare := MenuPart("nav", "all", 14, 188, 162, 32, "Rare spawns", { under: "side", click: (*) => ShowPage("rare") })
navEvent := MenuPart("nav", "all", 14, 222, 162, 32, "Event", { under: "side", click: (*) => ShowPage("event") })
navDiscord := MenuPart("nav", "all", 14, 256, 162, 32, "Discord", { under: "side", click: (*) => ShowPage("discord") })
navSettings := MenuPart("nav", "all", 14, 290, 162, 32, "Settings", { under: "side", click: (*) => ShowPage("settings") })
startBtn := MenuPart("button", "all", 14, 334, 162, 46, "Start (F7)", { under: "side", main: true, click: (*) => StartMacro() })
stopBtn := MenuPart("button", "all", 14, 388, 162, 40, "Stop (F7)", { under: "side", click: (*) => StopAll() })
stopBtn.Enabled := false
status := MenuPart("text", "all", 220, 396, 530, 56, "Ready", { size: 13 })

; --- macro page
pickHunt := MenuPart("mode", "macro", 206, 16, 112, 64, "Hunt animals", { under: "bg", note: "Shoots the rarest", click: (*) => PickMacro(pickHunt) })
pickIndex := MenuPart("mode", "macro", 322, 16, 98, 64, "Index hunt", { under: "bg", note: "Fills your index", click: (*) => PickMacro(pickIndex) })
pickMystery := MenuPart("mode", "macro", 424, 16, 110, 64, "Mystery hunt", { under: "bg", note: "Area or index", click: (*) => PickMacro(pickMystery) })
pickRange := MenuPart("mode", "macro", 538, 16, 130, 64, "Shooting range", { under: "bg", note: "Clicks purple x2", click: (*) => PickMacro(pickRange) })
pickPresents := MenuPart("mode", "macro", 672, 16, 92, 64, "Events", { under: "bg", note: "Christmas", click: (*) => PickMacro(pickPresents) })
; the mode you picked last time, so it is still picked after F8 or an update
picks := Map("Hunt", pickHunt, "Index", pickIndex, "Mystery", pickMystery, "Range", pickRange, "Presents", pickPresents)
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
; the three styles of the Events macro
stylePresents := MenuPart("area", "events", 326, 98, 138, 29, "Presents", { click: PickEventStyle })
stylePepper := MenuPart("area", "events", 470, 98, 138, 29, "Peppermint", { click: PickEventStyle })
styleBoth := MenuPart("area", "events", 614, 98, 138, 29, "Both", { click: PickEventStyle })
stylePepper.val := IniRead(SettingsFile, "Events", "Style", "Presents") = "Peppermint", styleBoth.val := IniRead(SettingsFile, "Events", "Style", "Presents") = "Both"
stylePresents.val := !stylePepper.val and !styleBoth.val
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
for name, place in Map("Hunt", [220, 107], "Index", [329, 96], "Mystery", [427, 107], "Range", [536, 128], "Presents", [666, 84]) {
    box := MenuPart("check", "rare", place[1], 82, place[2], 34, picks[name].label, { color: [0xF04848, 0xA82020], size: 13, click: Flip })
    ; the Presents macro only does presents until you tick it
    box.Value := IniRead(SettingsFile, "RareSpawns", name, name != "Presents")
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

; --- event page
tabPresents := MenuPart("area", "event", 206, 16, 275, 34, "Presents", { under: "bg", click: PickEvent })
tabPepper := MenuPart("area", "event", 489, 16, 275, 34, "Peppermint", { under: "bg", click: PickEvent })
tabPepper.val := IniRead(SettingsFile, "Menu", "EventTab", "Presents") = "Peppermint", tabPresents.val := !tabPepper.val
pepperBox := MenuPart("switch", "peppermint", 220, 64, 530, 42, "Go for peppermint animals first", { note: "When one is in sight, it goes before any other animal and before presents", click: Flip })
pepperBox.Value := IniRead(SettingsFile, "Peppermint", "On", 0)
presentBox := MenuPart("switch", "presents", 220, 64, 530, 42, "Go for presents when seen", { note: "Leaves what it is doing, gets the present and then goes on where it was", click: Flip })
presentBox.Value := IniRead(SettingsFile, "Presents", "On", 0)
presentMacros := Map()
for i, name in ["Hunt", "Index", "Mystery"] {
    box := MenuPart("check", "presents", 220 + (i - 1) * 134, 120, 128, 34, picks[name].label, { color: [0xF04848, 0xA82020], size: 13, click: Flip })
    box.Value := IniRead(SettingsFile, "Presents", name, 1)
    presentMacros[name] := box
}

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

; the boxes and headings behind everything. Made last and put at the very back
backdrop := ui.AddPicture("x0 y0 w" MenuW " h" MenuH " 0xE 0x4000000")
DllCall("SetWindowPos", "ptr", backdrop.Hwnd, "ptr", 1, "int", 0, "int", 0, "int", 0, "int", 0, "uint", 0x13)

OnMessage 0x200, MenuHover
OnMessage 0x20, MenuCursor
ui.OnEvent("Close", (*) => ExitApp())
OnExit (*) => ReleaseKeys()
UseTheme(themeName)
HookHints()
ui.Show("w" MenuW " h" MenuH)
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
    IniWrite presentBox.Value, SettingsFile, "Presents", "On"
    IniWrite pepperBox.Value, SettingsFile, "Peppermint", "On"
    for name, box in presentMacros
        IniWrite box.Value, SettingsFile, "Presents", name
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
    pickHunt.Enabled := idle
    pickIndex.Enabled := idle
    pickMystery.Enabled := idle
    pickPresents.Enabled := idle
    for btn in [styleFarm, styleFill, stylePresents, stylePepper, styleBoth, areaBtns*]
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
    try
        BeginMacro()
    finally {
        starting := false
        ; it did not start, so the menu comes back if it was minimized for it
        if state = "idle"
            ClearView(false)
    }
}

BeginMacro() {
    global spawn, spawnTold, chased, rareShot, rangeNow, presents, presentNot, viewOff, clicks, startedAt, runId, hunts, recDir, recFiles, recCount, recAt, lastShot, walkSide, sinceEquip, equipFails, sinceSell, sellFails, huntWin, indexZone, indexNeed, indexCheck, indexDone, indexShots, unlocked, openFirst, needReset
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
    openFirst := open
    needReset := false
    viewOff := false
    spawn := 0, spawnTold := [], chased := 0, rareShot := 0, rangeNow := 0
    clicks := 0
    global peppers := 0, pepperShot := false
    global presentLater := false
    ForgetSanta()
    hunts := 0, presents := 0, presentNot := 0, sinceEquip := 0, equipFails := 0, sinceSell := 0, sellFails := 0
    runId += 1
    startedAt := A_TickCount
    recDir := "", recFiles := [], recCount := 0, recAt := 0, lastShot := 0, walkSide := ""
    huntWin := WinExist(Roblox)
    ; when it starts inside the scope it has not seen the mystery index yet, so then the area of last time
    indexZone := FillsMystery() ? ZoneNumber(IniRead(SettingsFile, "Mystery", "Filling", "")) : ForPeppers() ? ZoneNumber("Subzero") : pickMystery.Value ? PickedArea() : 0, indexNeed := [], indexCheck := true, indexDone := Map(), indexShots := 0, unlocked := 0
    WatchLog(true)
    StayAwake(true)
    ; F8 can have come in by now, with a Reload that could not open the macro again
    if !starting {
        StayAwake(false)
        return
    }
    SetState("running", open ? "Opening Snipe for Animals..." : pickRange.Value ? "Starting the shooting range..." : pickIndex.Value ? "Starting the index hunt..." : pickMystery.Value ? "Starting the mystery hunt..." : ForBoth() ? "Starting to look for presents and peppermint animals..." : ForPeppers() ? "Starting to look for peppermint animals..." : pickPresents.Value ? "Starting to look for presents..." : "Starting the hunt...")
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
Tally() => pickRange.Value ? "x2 clicked: " clicks : ForBoth() ? "Presents: " presents ", peppermints: " peppers (hunts > peppers ? ", shots: " hunts : "") : ForPeppers() ? "Peppermints: " peppers (hunts > peppers ? ", shots: " hunts : "") : pickPresents.Value ? "Presents: " presents (hunts ? ", shots: " hunts : "") : "Shots: " hunts (presents ? ", presents: " presents : "") (peppers or (pepperBox.Value and pickMystery.Value) ? ", peppermints: " peppers : "")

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
                art.Dot(13, 22, 6.5, fade(this.val ? c.accent : c.dim))
                art.Dot(13, 22, this.val ? 2.8 : 5, fade(this.val ? 0xFFFFFF : c.card))
                art.Write(this.label, 23, 11, w - 24, 22, 13, fade(c.text), true)
                art.Write(this.more.note, 10, 35, w - 12, 20, 12, fade(c.dim))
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
    } else if page = "event" {
        art.Box(206, 60, 558, 106, 10, c.card), art.Box(206, 176, 558, 198, 10, c.card)
        art.Write(tabPepper.val ? "Peppermint animals" : "Christmas presents", 220, 186, 500, 24, 14, c.text, true)
        if tabPepper.val
            art.Write("Only for Mystery hunt, in the Subzero area", 220, 120, 530, 34, 14, c.text)
        for i, line in tabPepper.val ? ["Santa drops gift bombs. An animal that gets hit turns red and white.", "When Mystery hunt gets to Subzero, it looks for one first.", "Is a gift bomb about to fall? Then it waits up to a few seconds for it.", "Only want peppermints? Pick Events on the Macro page."] : ["A small present next to the zoom bar shows that there is one, and where.", "The macro zooms to it, shoots it and waits until it is open.", "You stay in the scope, so the hunt goes on right away.", "Only want presents? Pick Events on the Macro page."] {
            art.Dot(232, 230 + (i - 1) * 36, 12, c.field), art.Write(i, 220, 218 + (i - 1) * 36, 24, 24, 12, c.text, true, 1)
            art.Write(line, 256, 218 + (i - 1) * 36, 490, 24, 14, c.text)
        }
    } else if page = "discord" {
        art.Box(206, 16, 558, 164, 10, c.card), art.Box(220, 110, 400, 34, 8, c.field)
        art.Box(206, 190, 558, 170, 10, c.card), art.Box(220, 242, 400, 34, 8, c.field)
        art.Write("Mention", 220, 288, 100, 34, 14, c.text, true)
        art.Box(326, 288, 206, 34, 8, c.field), art.Box(544, 288, 206, 34, 8, c.field)
    } else if !pickRange.Value and !pickPresents.Value {
        art.Box(206, 92, 558, 178, 10, c.card), art.Box(206, 282, 220, 92, 10, c.card)
        if pickMystery.Value {
            art.Write("Style", 220, 100, 100, 24, 14, c.text, true)
            art.Write(styleFill.val ? "Your mystery index" : "Your area", 220, 291, 200, 24, 14, c.text, true)
            if styleFill.val
                Steps(["Finds the first animal in your mystery index that you miss.", "Shoots any animal in its area, until the mystery one is caught.", "Goes on with the next one, in the order of the index."])
        } else if pickHunt.Value {
            art.Write("Rarities it may shoot", 220, 102, 300, 24, 14, c.text, true)
            art.Write("Shoot right away if it is", 220, 291, 200, 24, 14, c.text, true)
        } else {
            art.Write("What it does", 220, 102, 300, 24, 14, c.text, true), art.Write("Your index", 220, 291, 200, 24, 14, c.text, true)
            Steps(["Finds the first zone in your index that is not finished.", "Zooms to that zone and only shoots what you still miss.", "Claims the reward, then goes on with the next zone."])
        }
        for x in [436, 606] {
            art.Box(x, 282, 158, 92, 10, c.card), art.Box(x + 42, 322, 40, 36, 8, c.field)
            art.Write("shots", x + 120, 322, 36, 36, 12, c.text)
        }
    } else {
        art.Box(206, 92, 558, 282, 10, c.card), top := pickPresents.Value ? 138 : 104
        if pickPresents.Value
            art.Write("Style", 220, 100, 100, 24, 14, c.text, true)
        art.Write("How to use it", 220, top, 300, 24, 14, c.text, true)
        for i, line in ForBoth() ? ["Press Start or F7.", "It waits in Subzero and shoots only red and white peppermint animals.", "When a present shows up, it gets that and comes back to Subzero.", "You need the range for Subzero."] : ForPeppers() ? ["Press Start or F7.", "It zooms to Subzero and waits for a gift bomb from Santa.", "It only shoots red and white peppermint animals. A mystery one goes first.", "It only works in Subzero, so you need the range for it."] : OnlyPresents() ? ["Press Start or F7.", "It opens the scope and goes down and up all the zones.", "It shoots every present that shows up in your range.", "Tick Events on the Rare spawns page, and it goes for rare animals too."] : ["Press Start or F7.", "It resets your character and walks into your shooting range.", "It clicks every purple x2 bubble. The game shoots for you."] {
            art.Dot(232, top + 50 + (i - 1) * 40, 12, c.field), art.Write(i, 220, top + 38 + (i - 1) * 40, 24, 24, 12, c.text, true, 1)
            art.Write(line, 256, top + 38 + (i - 1) * 40, 490, 24, 14, c.text)
        }
    }
    art.Box(206, 386, 558, 74, 10, c.card)
    if bannerTop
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
    navMacro.val := name = "macro", navRare.val := name = "rare", navEvent.val := name = "event", navDiscord.val := name = "discord", navSettings.val := name = "settings"
    ShowHuntParts()
}

; Shows what belongs to this page. The hunting settings are only there when hunting is picked
ShowHuntParts() {
    hunting := page = "macro" and !pickRange.Value and !pickPresents.Value
    shows(part) => part.page = "all" or (part.page = "update" and bannerTop) or part.page = page or (page = "macro" and pickPresents.Value and part.page = "events") or (page = "event" and part.page = (tabPepper.val ? "peppermint" : "presents")) or (hunting and (part.page = "hunt" or part.page = (pickIndex.Value ? "index" : pickMystery.Value ? "mystery" : "rarity") or (pickMystery.Value and part.page = (styleFill.val ? "fill" : "farm"))))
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
    pickRange.Value := choice = pickRange, pickHunt.Value := choice = pickHunt, pickIndex.Value := choice = pickIndex, pickMystery.Value := choice = pickMystery, pickPresents.Value := choice = pickPresents
    ShowHuntParts()
    SaveChoices()
}

; The name of the picked macro in the settings
ModeName() => pickRange.Value ? "Range" : pickIndex.Value ? "Index" : pickMystery.Value ? "Mystery" : pickPresents.Value ? "Presents" : "Hunt"

; The Events macro: get presents, only shoot peppermint animals, or both
PickEventStyle(part, *) {
    stylePresents.val := part = stylePresents, stylePepper.val := part = stylePepper, styleBoth.val := part = styleBoth
    IniWrite part.label, SettingsFile, "Events", "Style"
    ShowHuntParts()
}
ForPeppers() => pickPresents.Value and !stylePresents.val
OnlyPresents() => pickPresents.Value and stylePresents.val
ForBoth() => pickPresents.Value and styleBoth.val
; Is any animal in its area fine? Hunting for peppermint is as easy: it only looks at the color
AnyAnimal() => pickMystery.Value or ForPeppers()

; The two sections of the Event page
PickEvent(part, *) {
    tabPresents.val := part = tabPresents, tabPepper.val := part = tabPepper
    IniWrite part.label, SettingsFile, "Menu", "EventTab"
    ShowHuntParts()
}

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
    global bannerTop, updateReady := true
    ; not while a macro runs or while the menu is minimized, as that would bring it back
    if state != "idle" or WinGetMinMax(ui) = -1 {
        SetTimer ShowBanner, -2000
        return
    }
    bannerText.label := "v" Version "  to  v" updateNew.version
    if bannerTop
        return bannerText.Draw()
    bannerTop := BannerH
    for part in parts
        if part.page != "update"
            part.ctrl.GetPos( , &y), part.ctrl.Move( , y + BannerH)
    for edit in edits
        edit.GetPos( , &y), edit.Move( , y + BannerH)
    ui.Show("NA w" MenuW " h" MenuH + BannerH)
    ShowHuntParts()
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
        return SeesPresent() ? TryPresent(id) : 0
    ; the scope can be closed, when an animal took a shot at a present. Zooming would only walk around then. The
    ; spawn is kept, so it goes for it in the next round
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
    if OnlyPresents() {
        ViewTo(0, 0, id)
        return 0
    }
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
    id := runId, message := "", again := { fails: 0, rejoins: 0, kicks: 0 }, before := hunts + clicks + presents
    loop {
        problem := 0
        try {
            if openFirst and !LoadGame(id)
                throw HuntStop("Could not get in the game")
            if pickRange.Value
                RangeRounds(id)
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
        if hunts + clicks + presents > before
            before := hunts + clicks + presents, again.fails := 0, again.rejoins := 0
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
    global peppers, pepperShot, hunts, viewX, viewY, rareShot, respawned, sinceEquip, equipFails, sinceSell, sellFails, indexCheck, indexShots, caught
    landed := false    ; straight from a catch, so it is known which way the line is
    atHome := false    ; and it was home when it last looked
    respawned := false
    loop {
        ; before anything else is shot or done
        if luckyUsed
            LuckyBack(id, landed), landed := false, atHome := false
        if atHome or !InScope(id) {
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
            WaitForScope(id, true)
            viewX := 0, viewY := 0
        }
        respawned := false
        ; if you start it inside the scope the index is not known yet, so the first shot is a normal one
        indexing := AnyAnimal() or (pickIndex.Value and indexZone and indexNeed.Length)
        if OnlyPresents()
            rank := PresentRounds(id)
        else if indexing and GoToIndexZone(id)
            rank := ForPeppers() ? FindPeppermint(id) : FindForIndex(id)
        else {
            ReadyScope(id)
            if indexing {
                CheckIndexRange()
                ZoomToZone(id, indexZone)
                rank := ForPeppers() ? FindPeppermint(id) : FindForIndex(id)
            } else
                rank := FindAndShoot(id)
        }
        if rank and !ShotHit(id) {
            pepperShot := false
            Say("Missed. Trying again...")
            RetrySpawn()
            continue
        }
        if rank {
            peppers += pepperShot, pepperShot := false
            hunts += 1, caught := "", rareShot := AnnouncedShot(rank)
            ; equipping and selling are not for the Presents macro
            if !pickPresents.Value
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
            ; it can come back right at the line, and then the hunt opens before home was seen. In the scope this
            ; key zooms out, so it must not stay down
            if held and !atHome
                Send "{" WalkKey " up}"
            landed := true
            TellCatch()
            if indexing and !AnyAnimal()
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
    if !(!viewX and !viewY and OpenedStraight(id) and CatchZoom(id, 0)) {
        if !viewX and !viewY and zone and pxPerCount and !spawn and SeesPresent() {
            ; after it, the Presents macro goes on from there and the others go to max range
            if TryPresent(id) < 0 or OnlyPresents()
                return
        } else
            ZoomToMax(id)
    }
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
    ForgetSanta()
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
    loop 4 {
        shot := Look(id)
        if ScreenKind(shot) != "home"
            return "gone"
        if line := FindLine(shot)
            return line
        if A_Index = 2 and SkyShare(shot) > 0.15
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
    if !chaseZone and indexZone and (AnyAnimal() or (pickIndex.Value and indexNeed.Length))
        ; in the index also the zone before, as its animals stand right in front of you
        first := AnyAnimal() ? indexZone : Max(1, indexZone - 1), last := Min(indexZone + 1, zone ? zone : 99)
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

; Waits until the catch is over. Returns true when you are back home and can walk
FinishCatch(id) {
    global caught, respawned
    start := A_TickCount, movie := false, homeSince := 0, clicked := -9999, asked := 0, lastRead := "", scopes := 0
    loop {
        shot := Look(id)
        kind := ScreenKind(shot)
        ; next to a dark cave the movie looks like the scope, so the zoom bar must be there too
        scopes := kind = "scope" and !movie and ZoomBar(shot) ? scopes + 1 : 0
        if scopes >= 3 and A_TickCount - start > 3000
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
        if rank > rankBoxes.Length and !AnyAnimal()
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

; What the macro knows right now: lines of "color|text". A line that starts with # is written big
EspPanelText() {
    static places := Map("scope", "in the scope", "home", "home", "movie", "a movie", "dark", "a dark screen")
    static run := 0, done := 0, roundAt := 0, took := 0
    ; a round goes from one shot to the next. For the Presents macro a present counts too
    now := hunts + (pickPresents.Value ? presents : 0)
    if run != runId
        run := runId, done := now, roundAt := startedAt, took := 0
    else if now != done
        took := A_TickCount - roundAt, done := now, roundAt := A_TickCount
    lines := ["16777215|" StrUpper(picks[ModeName()].label)]
    add("Sees", pickRange.Value and A_TickCount - rangeSeen < 1500 ? "the shooting range" : places.Get(nowSees, "nothing yet"))
    if !pickRange.Value and (at := !pickHunt.Value and !OnlyPresents() and indexZone ? indexZone : zone)
        add(pickHunt.Value or OnlyPresents() ? "Your zone" : "Hunting in", Zones[at].name)
    if !pickRange.Value and !(nowSees = "scope" and A_TickCount - zoomSeen.at < 4000)
        add("Zoom", "-")
    else if !pickRange.Value
        add("Zoom", zoomSeen.zoom < 0 ? "cannot read it" : Round(zoomSeen.zoom * 100) "%", zoomSeen.zoom < 0 ? 0xFF6B6B : 0xFFFFFF)
    keys := ""
    for key in ["w", "a", "s", "d", "Space"]
        if GetKeyState(key)
            keys .= (keys = "" ? "" : " + ") StrUpper(key)
    add("Keys", keys = "" ? "-" : keys)
    if pickRange.Value
        add("x2 clicked", clicks)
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
        passed := A_TickCount - roundAt
        lines.Push("11184810|This round")
        lines.Push("#" (!took ? 0xFFFFFF : passed <= took ? 0x5BEA6B : 0xFFA94D) "|" Clock(passed))
        add("Last round", took ? Clock(took) : "none yet")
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
        if !PawButton(shot) {
            Pause2(500, id)
            continue
        }
        ClickAt(shot, SideX(shot, 2504), SideY(shot, 721))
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

; The orange button with the blue paw
PawButton(shot) {
    blue := 0, orange := 0
    loop 9 {
        y := 690 + A_Index * 6
        loop 9 {
            c := At(shot, SideX(shot, 2474 + A_Index * 6), SideY(shot, y)), r := (c >> 16) & 255, g := (c >> 8) & 255, b := c & 255
            if b > 200 and r < 110 and g > 90
                blue += 1
            else if r > 200 and g > 100 and g < 240 and b < 110
                orange += 1
        }
    }
    if blue >= 18 and orange >= 8
        Esp("paw", 700, [["box", SideX(shot, 2464), SideY(shot, 681), 80 * 2560 / shot.w, 80 * 1369 / shot.h, "My Animals", 0x47E557]])
    return blue >= 18 and orange >= 8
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
            if WantsPeppermint()
                NoteSanta(shot, zoomSeen.zoom)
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
    global viewX, viewY, zoneFloor, presentLater := WantsPeppermint()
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
        if pxPerCount and AnyAnimal() and EndsInZone(indexZone)
            MoveMouseBy(0, Round(LookLower / pxPerCount), id)
        ; it went on to the end, and that is where it has to be
        if CatchZoom(id, indexZone) and pxPerCount {
            shot := lastShot, name := ReadZoneName(shot)
            if !name or name = indexZone {
                zoneFloor := KnownFloor(indexZone) || FarFloors.Get(indexZone, 0) || MeasureFloor(shot, indexZone)
                return true
            }
        }
        ; this also goes to the zone after it
        if zone and pxPerCount and !spawn and SeesPresent() {
            TryPresent(id)
            return true
        }
        ; the zoom is read looking straight ahead
        if viewY {
            ViewTo(0, 0, id)
            Pause2(SettleTime, id)
        }
    }
    if !pxPerCount
        Calibrate(id)
    ; first the present, not back to the zone and then to the present
    if zone and pxPerCount and !spawn and SeesPresent() {
        TryPresent(id)
        return true
    }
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
    start := A_TickCount, last := -1, lastAt := 0, moving := false, taps := 0, stillAt := start, present := false
    while A_TickCount - start < 4000 {
        now := ScopeZoom(Look(id)), at := A_TickCount
        ; there is a present: stop there, or right here when it is past it already
        if !present and Mod(A_Index, 3) = 1 and zone and pxPerCount and !spawn and SeesPresent()
            present := true, mark := PresentMark(lastShot), goal := mark >= 0.985 ? 9 : now >= mark ? 0 : mark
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
    return !present and goal = 9 and now >= 0.985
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
        throw HuntEnd(FillsMystery() ? "Mystery index finished up to your range. The next one is in " Zones[indexZone].name : AnyAnimal() ? "Your range is too short for " Zones[indexZone].name ". It needs " ShortNumber(Zones[indexZone].range) : "Index finished up to your range. The next zone is " Zones[indexZone].name)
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
    if a.zone = indexZone and AnyAnimal()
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
        if rank := TryPeppermint(id, sweep = 1)
            return Max(0, rank)
        if presentLater {
            ; none there, so now the present can go. There can be one when it gets back
            global presentLater := false
            if SeesPresent() {
                if TryPresent(id) < 0
                    return 0
                Say(phase)
                if rank := TryPeppermint(id, true)
                    return Max(0, rank)
            }
        }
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
    if spawn or SeesPresent()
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
        if red := TryPeppermint(id, false)
            return red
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

; ---------- PEPPERMINT ----------
; Santa flies over the zones and drops gift bombs. An animal that gets hit turns red and white with a pink
; glow. In Subzero nothing else is red, so it goes by that color. Other zones have red things of their own

WantsPeppermint() => pepperBox.Value and pickMystery.Value and indexZone and Zones[indexZone].name = "Subzero"

; Shoots an animal with the mutation when there is one in sight. Returns its rarity, 0 when there is none, or -1 when
; the scope closed. first = just got to the zone. When it keeps losing one, the hunt goes on without it
TryPeppermint(id, first) {
    global pepperShot := false
    static lost := 0
    if first
        lost := 0
    if lost >= 2 or !WantsPeppermint() or !pxPerCount
        return 0
    ; the last picture of the zooming can already show one that is walking out of sight, and a new one shows the rest
    list := []
    if lastShot and ScreenKind(lastShot) = "scope"
        list := Peppermints(lastShot)
    if !list.Length and first and ScreenKind(Look(id)) = "scope"
        list := Peppermints(lastShot)
    if first and nowSees = "scope" {
        LearnSanta(list.Length, A_TickCount)
        LearnFromSanta(A_TickCount)
        if !list.Length and SantaComes(A_TickCount) {
            list := WaitForSanta(id)
            if spawn
                return TrySpawn(id)
            if nowSees != "scope" and !InScope(id)
                return -1
        }
    }
    if !list.Length
        return 0
    if rank := AimPeppermint(id, list) {
        ; only counted once it is sure that it hit
        pepperShot := rank > 0
        return rank
    }
    lost += 1
    return 0
}

; Santa himself is above the picture when he is over Subzero, but he always takes just as long to come back. So it
; remembers when animals turned red, and that tells when the next gift bomb falls
ForgetSanta() {
    global santa := 0, santaSeen := [], santaNear := 0, santaNone := 0, santaSaw := 0, santaOdd := 0, santaMiss := 0
}

; seen = is there a peppermint animal in Subzero now? The bomb fell after the last look without one. They are gone
; after about 10 seconds, so it is never long ago
LearnSanta(seen, now) {
    global santa, santaNone, santaSaw, santaOdd, santaMiss
    if !seen {
        santaNone := now
        return
    }
    ; still the same one
    if santaSaw and now - santaSaw < 4000
        return
    santaSaw := now, from := Max(santaNone - 700, now - 14000), to := now + 300
    if santa {
        turns := Round((from + to - santa.from - santa.to) / 2 / SantaBeat), more := turns * SantaBeat, unsure := Abs(turns) * 60
        a := Max(from, santa.from + more - unsure), b := Min(to, santa.to + more + unsure)
        if a > b + 500 {
            ; one that walked into sight later says nothing. Twice in a row means it was wrong before
            if (santaOdd += 1) < 2
                return
        } else
            from := Min(a, b), to := Max(a, b)
    }
    santaOdd := 0
    ; he is not exact to the second
    if to - from < 1200
        middle := (from + to) / 2, from := middle - 600, to := middle + 600
    if !santa or santa.to - santa.from > 3000 and to - from <= 3000
        LogRun("Gift bombs: knows when they fall, within " Round((to - from) / 1000, 1) " s")
    santa := { from: from, to: to }
}

; Santa flies over the zones, turns around past the middle and drops the gift bomb for Subzero there. So when he is
; still in the sky ahead with the scope zoomed in this far, it falls within a few seconds, or it just did
NoteSanta(shot, zoom) {
    static last := 0
    if zoom < 0.38 or zoom > 0.97 or A_TickCount - last < 30 or !SantaAhead(shot, viewX * pxPerCount, viewY * pxPerCount)
        return
    last := A_TickCount, santaSeen.Push(last)
    if santaSeen.Length > 60
        santaSeen.RemoveAt(1)
}

; Is he in the sky ahead? He is gold, orange and red, right above the middle, and with only dark blue sky around him.
; right and down = how far the scope is turned, in pixels
SantaAhead(shot, right := 0, down := 0) {
    static step := 4
    s := shot.w / 2560, t := shot.h / 1369, middle := Round(1280 - right), low := Round(684 - down - 90), cells := Map(), y := 376
    while y < low {
        x := middle - 100
        while x < middle + 100 {
            c := NumGet(shot.bits + (Round(y * t) * shot.w + Round(x * s)) * 4, "uint"), r := (c >> 16) & 255
            if r > 150 and r - (c & 255) > 60 and r - ((c >> 8) & 255) > 20 {
                key := (y // 20) * 1000 + x // 20
                if !cells.Has(key)
                    cells[key] := []
                cells[key].Push([x, y])
            }
            x += step
        }
        y += step
    }
    for key in [cells*] {
        if !cells.Has(key)
            continue
        todo := [key], n := 0, x0 := 9999, x1 := 0, y0 := 9999, y1 := 0
        while todo.Length {
            k := todo.Pop()
            if !cells.Has(k)
                continue
            for p in cells.Delete(k)
                n += 1, x0 := Min(x0, p[1]), x1 := Max(x1, p[1]), y0 := Min(y0, p[2]), y1 := Max(y1, p[2])
            for d in [-1001, -1000, -999, -1, 1, 999, 1000, 1001]
                todo.Push(k + d)
        }
        ; gifts fall down from him, and those are smaller and lower
        if n < 6 or x1 - x0 < 8 or x1 - x0 > 80 or y1 - y0 > 70 or Abs((x0 + x1) / 2 - middle) > 60 or low + 90 - (y0 + y1) / 2 < 115
            continue
        sky := 0
        for p in [[x0 - 24, y0 - 8], [x1 + 24, y0 - 8], [(x0 + x1) / 2, y0 - 24], [x0 - 24, y0 - 24], [x1 + 24, y0 - 24], [x0 - 30, y1], [x1 + 30, y1]] {
            c := At(shot, p[1], p[2]), b := c & 255
            sky += b > 90 and b - ((c >> 16) & 255) > 60 and b - ((c >> 8) & 255) > 20
        }
        if sky >= 5
            return true
    }
    return false
}

; Learns from seeing him on the way here. Seeing an animal turn red is more exact, so after that this is not needed
LearnFromSanta(now) {
    global santa, santaSeen, santaNear
    looks := 0, last := 0
    for seenAt in santaSeen
        if now - seenAt < 6000
            looks += 1, last := seenAt
    santaSeen := []
    if looks < 2
        return
    santaNear := now
    from := last - 1000, to := last + 5000
    if santa {
        turns := Round((from + to - santa.from - santa.to) / 2 / SantaBeat), more := turns * SantaBeat, unsure := Abs(turns) * 60
        a := Max(from, santa.from + more - unsure), b := Min(to, santa.to + more + unsure), fits := a <= b
        LogRun("Santa is ahead (" looks " looks). The gift bomb was expected in " Round(((santa.from + santa.to) / 2 + more - now) / 1000, 1) " s" (fits ? "" : ", that does not fit"))
        if santa.to - santa.from <= 3000
            return
        if fits
            from := a, to := b
    } else
        LogRun("Santa is ahead (" looks " looks), so a gift bomb falls soon")
    if to - from < 1200
        middle := (from + to) / 2, from := middle - 600, to := middle + 600
    santa := { from: from, to: to }
}

; Until when to wait for the next gift bomb, or 0 when it is not about to fall
SantaComes(now) {
    if !santa
        return 0
    turns := Ceil((now - (santa.from + santa.to) / 2) / SantaBeat), unsure := turns * 60
    middle := (santa.from + santa.to) / 2 + turns * SantaBeat, half := (santa.to - santa.from) / 2 + unsure
    ; with him in sight it is worth waiting a bit longer
    if half <= 1500
        return middle - now <= SantaWait + (santaNear and now - santaNear < 1000 ? 2500 : 0) ? Round(middle + half) : 0
    ; it only knows about when. Seeing one fall tells exactly, so it is worth a longer wait, but not again and again
    if santaMiss >= 2
        return middle - now <= SantaWait and half <= 5600 ? Round(middle + half) : 0
    if middle + half - SantaBeat > now
        middle -= SantaBeat
    return middle - half - now <= 2000 and middle + half - now <= 12000 ? Round(middle + half) : 0
}

; Waits for the gift bomb that is about to fall. Returns the animals that turned red, if any
WaitForSanta(id) {
    global santa, santaMiss
    start := A_TickCount, end := SantaComes(start) + 700, turn := 0, list := [], low := viewY * pxPerCount
    LogRun("A gift bomb falls within " Round((end - start) / 1000, 1) " s. Waiting for it")
    Say("Santa is almost here. Waiting for a peppermint animal...")
    loop {
        if ScreenKind(Look(id)) != "scope" {
            if !InScope(id)
                return []
            continue
        }
        if spawn
            return []
        if (list := Peppermints(lastShot)).Length {
            LearnSanta(true, A_TickCount), santaMiss := 0
            LogRun("There it is, after " (A_TickCount - start) " ms")
            return list
        }
        LearnSanta(false, A_TickCount)
        if A_TickCount > end {
            ; it can have fallen at a side that is not in sight
            if (turn += 1) > 2
                break
            ViewTo([-260, 260][turn], low, id)
            Pause2(SettleTime, id)
        }
        Pause2(40, id)
    }
    ViewTo(0, low, id)
    LogRun("No peppermint after " (A_TickCount - start) " ms")
    ; some gift bombs hit nothing, but not that many in a row
    if (santaMiss += 1) >= 4
        LogRun("Gift bombs: forgets when they fall"), ForgetSanta()
    return []
}

; Pieces of the scope with peppermint colors, in a 2560 x 1369 picture. Each has x, y, w, h and n, how many red spots
RedThings(shot, top, bottom, reach := 600) {
    static cell := 35, step := 7
    s := shot.w / 2560, t := shot.h / 1369, cells := Map(), y := top
    while y < bottom {
        half := reach ** 2 - (y - 684) ** 2, half := half > 0 ? Sqrt(half) : 0
        p := shot.bits + Round(y * t) * shot.w * 4, x := 1280 - Integer(half) // step * step
        while x < 1280 + half {
            c := NumGet(p + Round(x * s) * 4, "uint"), r := (c >> 16) & 255
            if r > 165 {
                g := (c >> 8) & 255, b := c & 255
                red := g < 100 and b < 125 and r - b > 75
                ; the pink glow, but not the floor of Alien Planet, which is more blue than red
                if red or (r > 215 and g > 85 and g < 195 and b > 130 and r - g > 45 and r >= b and b - g > 8) {
                    key := (y // cell) * 100 + Floor(x / cell)
                    if !cells.Has(key)
                        cells[key] := [0, 0]
                    cells[key][red ? 1 : 2] += 1
                }
            }
            x += step
        }
        y += step
    }
    list := []
    for key in [cells*] {
        if !cells.Has(key) or cells[key][1] + cells[key][2] < 3
            continue
        todo := [key], n := 0, pink := 0, sx := 0, sy := 0, x0 := 9999, x1 := 0, y0 := 9999, y1 := 0
        while todo.Length {
            k := todo.Pop()
            if !cells.Has(k) or cells[k][1] + cells[k][2] < 3
                continue
            v := cells.Delete(k), cx := Mod(k, 100), cy := k // 100
            ; the red parts are the body, the glow goes all around it
            n += v[1], pink += v[2], sx += v[1] * cx, sy += v[1] * cy
            x0 := Min(x0, cx), x1 := Max(x1, cx), y0 := Min(y0, cy), y1 := Max(y1, cy)
            for d in [-101, -100, -99, -1, 1, 99, 100, 101]
                todo.Push(k + d)
        }
        x := n ? sx / n : (x0 + x1) / 2, y := n ? sy / n : (y0 + y1) / 2
        list.Push({ left: x0 * cell, top: y0 * cell, x: (x + 0.5) * cell, y: (y + 0.5) * cell, w: (x1 - x0 + 1) * cell, h: (y1 - y0 + 1) * cell, n: n, pink: pink })
    }
    return list
}

; The animals on the ground with the mutation, the most red one first. A present is just as red, and pale pink when it
; blinks, but it has a yellow bow and ribbon, and the peppermint is only red and white
; top = from where to look down
Peppermints(shot, top := 560) {
    list := [], drawn := [], box := "", bits := shot.bits, s := shot.w / 2560, t := shot.h / 1369
    for q in RedThings(shot, top, 1270) {
        if q.n < 18 or q.w > 900
            continue
        if box = ""
            box := FindPresent(shot)
        ; how much yellow there is in and right above it
        q.gold := 0, y := q.top - 35
        while y < q.top + q.h {
            x := q.left
            while x < q.left + q.w {
                c := NumGet(bits + (Round(y * t) * shot.w + Round(x * s)) * 4, "uint"), red := (c >> 16) & 255, green := (c >> 8) & 255
                q.gold += red > 200 and green > 150 and red - green < 90 and green - (c & 255) > 55
                x += 7
            }
            y += 7
        }
        q.box := box and box.x + box.w / 2 > q.left - 20 and box.x - box.w / 2 < q.left + q.w + 20 and box.y + box.h / 2 > q.top - 20 and box.y - box.h / 2 < q.top + q.h + 20
        q.bad := q.gold > (q.n + q.pink) * (q.box ? GoldShare / 2 : GoldShare)
        drawn.Push(["box", q.left, q.top, q.w, q.h, q.bad ? "Present" : "Peppermint", q.bad ? 0x8A8F99 : 0xFF7AA8])
        if q.bad
            continue
        at := 1
        while at <= list.Length and list[at].n >= q.n
            at += 1
        list.InsertAt(at, q)
    }
    Esp("things", 700, drawn, true)
    return list
}

; The peppermint style: waits in Subzero and only shoots an animal with the mutation. Returns its rarity, or 0 when the
; scope closed. It keeps looking around, as the sides are not all in view
FindPeppermint(id) {
    global phase, pepperShot := false
    start := A_TickCount, movedAt := start, turn := 0, presentAt := 0
    Say(phase := "Waiting for a peppermint animal in Subzero")
    loop {
        if ScreenKind(Look(id)) != "scope" {
            if !InScope(id)
                return 0
            continue
        }
        if spawn {
            if rank := TrySpawn(id)
                return Max(0, rank)
            Say(phase := "Waiting for a peppermint animal in Subzero"), movedAt := A_TickCount
            continue
        }
        if (list := Peppermints(lastShot)).Length {
            if rank := AimPeppermint(id, list) {
                pepperShot := rank > 0
                return Max(0, rank)
            }
            Say(phase), movedAt := A_TickCount
        } else if ForBoth() and SeesPresent() {
            ; Santa can drop a present and a gift bomb at the same time, so first see if an animal turns red
            presentAt := presentAt ? presentAt : A_TickCount
            if A_TickCount - presentAt < 800 {
                Pause2(40, id)
                continue
            }
            presentAt := 0
            if TryPresent(id) < 0
                return 0
            Say(phase := "Waiting for a peppermint animal in Subzero"), movedAt := A_TickCount
            continue
        }
        if A_TickCount - movedAt > 1400 {
            movedAt := A_TickCount, turn := Mod(turn, 4) + 1
            ViewTo([-260, 0, 260, 0][turn], 100, id)
            Pause2(SettleTime, id)
        }
        Pause2(40, id)
    }
}

; Goes to them one by one until a word shows. A mystery one is shot at once, otherwise the best one is.
; Returns its rarity, 0 when it lost them, or -1 when the scope closed
AimPeppermint(id, list) {
    Say("Peppermint! Aiming...")
    best := 0, baseX := viewX * pxPerCount, baseY := viewY * pxPerCount, spots := []
    for q in list {
        if A_Index > 4
            break
        spots.Push({ x: q.x + baseX, y: q.y + baseY })
    }
    ; with only one there is nothing to choose
    for spot in spots {
        rank := FollowRed(id, spot, spots.Length > 1)
        if rank
            return rank
        if spot.HasProp("rank") and (!best or spot.rank > best.rank)
            best := spot
    }
    return best ? FollowRed(id, best, false) : 0
}

InTheWay(shot) => OtherFur(shot) >= 0.06 or RedInSight(shot) < 0.08
; How much around the crosshair is red or glows pink. Without any it looks at something else, like a blue animal
RedInSight(shot) {
    s := shot.w / 2560, t := shot.h / 1369, n := 0, all := 0, y := -25
    while y <= 25 {
        x := -25
        while x <= 25 {
            if Abs(x) > 5 and Abs(y) > 5 {
                c := NumGet(shot.bits + (Round((684 + y) * t) * shot.w + Round((1280 + x) * s)) * 4, "uint")
                r := (c >> 16) & 255, g := (c >> 8) & 255, b := c & 255, all += 1
                n += r > 165 and ((g < 100 and b < 125 and r - b > 75) or (r > 215 and g > 85 and g < 195 and b > 130 and r - g > 45 and r >= b and b - g > 8))
            }
            x += 5
        }
        y += 5
    }
    return n / all
}
; How much of the crosshair's surroundings is gold, brown or purple, like the animals of Subzero that are not
; peppermint. The blue ones look like the walls, so for those RedInSight is there
OtherFur(shot) {
    s := shot.w / 2560, t := shot.h / 1369, n := 0, all := 0, y := -50
    while y <= 50 {
        x := -50
        while x <= 50 {
            ; not the lines of the crosshair
            if Abs(x) > 5 and Abs(y) > 5 {
                c := NumGet(shot.bits + (Round((684 + y) * t) * shot.w + Round((1280 + x) * s)) * 4, "uint")
                r := (c >> 16) & 255, g := (c >> 8) & 255, b := c & 255, all += 1
                n += (r > 170 and g > 110 and r - g < 110 and g - b > 45)
                    or (r > 85 and r < 165 and g > 45 and r - g > 25 and r - g < 65 and g - b > 5 and g - b < 40)
                    or (r > 90 and g < 60 and b > 150 and b > r)
            }
            x += 5
        }
        y += 5
    }
    return n / all
}

; Keeps the scope on one red thing. x and y are where it is in the field. only = shoot it when it is a mystery one,
; otherwise just remember its rarity
FollowRed(id, spot, only) {
    start := A_TickCount, lastX := 0, lastAt := 0, speed := 0, missed := 0, looks := 0, waited := false
    while A_TickCount - start < (waited ? 3000 : 1800) {
        MoveMouseBy(Round((spot.x + speed * 90 - 1280) / pxPerCount) - viewX, Round((spot.y - 684) / pxPerCount) - viewY, id)
        Pause2(SettleTime, id)
        at := A_TickCount, shot := Look(id)
        if ScreenKind(shot) != "scope" {
            if !InScope(id)
                return -1
            continue
        }
        x := viewX * pxPerCount, y := viewY * pxPerCount, near := 0
        ; the first time a big one can have been half out of sight, and then its middle is somewhere else
        ; a close one is tall, and without its upper half this would look at its feet
        for q in Peppermints(shot, 380)
            if (q.far := Abs(q.x + x - spot.x) + Abs(q.y + y - spot.y)) < Max(330, looks ? 0 : (q.w + q.h) * 0.55) and (!near or q.far < near.far)
                near := q
        if !near {
            if (missed += 1) > 5
                break
            continue
        }
        missed := 0, looks += 1
        if lastAt
            speed := Max(-0.35, Min(0.35, (near.x + x - lastX) / Max(60, at - lastAt))) * 0.6 + speed * 0.4
        ; of a very tall one the word is behind the texts at the top, so look at its back then
        spot.x := lastX := near.x + x, spot.y := near.y + y - Min(near.h * 0.3, Max(0, near.h - 450) / 2), lastAt := at
        label := FindLabel(shot)
        ; the game shoots the animal whose word shows, so that word has to be the one above the red
        if label and Abs(label.x * 2560 / shot.w - near.x) <= Max(70, near.w * 0.4) and Abs(near.x - 1280) <= Max(60, near.w * 0.4) {
            spot.rank := label.rank
            if only and label.rank <= rankBoxes.Length
                return 0
            ; an animal that walks past in front would take the bullet
            if InTheWay(shot) {
                if !waited
                    LogRun("The peppermint is not clear in the crosshair. Waiting"), waited := true
                continue
            }
            FireAt(id, shot, label, "Fired at a peppermint " RankNames[label.rank] ", " Round(near.x - 1280) " pixels off, " near.n " red, after " (A_TickCount - start) " ms")
            return label.rank
        }
        ; no word: look a bit lower and higher on it
        if looks > 2
            spot.y += [0, 25, -25][Mod(looks, 3) + 1]
    }
    LogRun("Lost the peppermint (" looks " looks)")
    SaveLost(1)
    return 0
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
    LogRun(pickHunt.Value ? "Hunt, shoot right away: " sightList.Text : pickIndex.Value ? "Index hunt" : pickMystery.Value ? "Mystery hunt: " (FillsMystery() ? "index" : Zones[indexZone].name) : ForBoth() ? "Events: both" : ForPeppers() ? "Events: peppermint" : pickPresents.Value ? "Events: presents" : "Shooting range")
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

; ---------- CHRISTMAS PRESENTS ----------
; While a present is out there, the game shows a small one next to the zoom bar, as high as the knob is when you look
; at it. Returns where that is on the bar: 0 = zoomed out, 1 = max range, -1 = there is none
PresentMark(shot) {
    most := 0, best := 0, rows := []
    y := 400
    while y < 940 {
        pink := 0, gold := 0, x := 168
        while x < 252 {
            c := BarPixel(shot, x, y), r := (c >> 16) & 255, g := (c >> 8) & 255, b := c & 255
            if r > 170 and g < 90 and b > 90 and r - g > 110
                pink += 1
            else if r > 190 and g > 150 and b < 110
                gold += 1
            x += 4
        }
        rows.Push([pink, gold]), y += 4
    }
    ; the box is pink with gold in the middle, and a gold bow is on top of it. All of it is about 56 high
    loop rows.Length - 13 {
        i := A_Index, pink := 0, gold := 0
        loop 14
            pink += rows[i + A_Index - 1][1], gold += rows[i + A_Index - 1][2]
        if Min(pink, gold * 2) > most
            most := Min(pink, gold * 2), best := i
    }
    if most < 22
        return -1
    ; its real middle, as the best window can be a bit off
    sum := 0, n := 0
    loop 24 {
        i := best - 5 + A_Index
        if i < 1 or i > rows.Length
            continue
        k := rows[i][1] + rows[i][2], sum += k * i, n += k
    }
    bar := BarPlace(shot), kx := bar.k * 2560 / shot.w, ky := bar.k * 1369 / shot.h
    Esp("mark", 900, [["box", bar.x * 2560 / shot.w + 40 * kx, bar.y * 1369 / shot.h + (396 + 4 * sum / n - 32 - 999.5) * ky, 74 * kx, 64 * ky, "Present", 0x47E557]])
    mark := (KnobLow + 37 - (396 + 4 * sum / n)) / (KnobLow - KnobHigh)
    ; below 0 for one close to the line
    return Max(-0.08, Min(1, mark))
}

; It blinks: its red and yellow get paler every second
; The same when a part is hidden behind something, or it is seen from a corner: then there is no red on both
; sides. The big yellow bow on top is still there, with red right below it. The place it returns is in what can be seen
FindBow(red, cols, lines, step, wide) {
    best := 0, done := Buffer(cols * lines, 0)
    loop cols * lines {
        at0 := A_Index - 1
        if NumGet(red, at0, "uchar") != 1 or NumGet(done, at0, "uchar")
            continue
        todo := [at0], NumPut("uchar", 1, done, at0), all := [], l := cols, r := 0, t := lines, d := 0
        while todo.Length {
            p := todo.Pop(), px := Mod(p, cols), py := p // cols, all.Push(p)
            l := Min(l, px), r := Max(r, px), t := Min(t, py), d := Max(d, py)
            for q in [[-1, 0], [1, 0], [0, -1], [0, 1]] {
                nx := px + q[1], ny := py + q[2]
                if nx < 0 or ny < 0 or nx >= cols or ny >= lines
                    continue
                to := ny * cols + nx
                if !NumGet(done, to, "uchar") and NumGet(red, to, "uchar")
                    NumPut("uchar", 1, done, to), todo.Push(to)
            }
        }
        w := r - l + 1, h := d - t + 1
        if w < 6 or h < 9 or w > 45 or h > 55 or w > h * 1.5 or h > w * 2.4 or all.Length < w * h * 0.25
            continue
        ; the bow is the top part
        cut := t + h * 0.3, topRed := 0, topGold := 0, lowRed := 0, lowGold := 0
        for p in all {
            gold := NumGet(red, p, "uchar") = 2
            if p // cols < cut
                topGold += gold, topRed += !gold
            else
                lowGold += gold, lowRed += !gold
        }
        if topGold < w * h * 0.3 * 0.25 or topRed > topGold * 0.3 or lowRed < w * h * 0.7 * 0.12 or lowGold < w * h * 0.7 * 0.08 or lowGold > lowRed * 3
            continue
        if best and all.Length <= best.n
            continue
        ; the spot below the bow with the most of it around it
        spot := 0, most := -1
        for p in all {
            px := Mod(p, cols), py := p // cols
            if py < cut
                continue
            n := 0
            loop 5 {
                ny := py + A_Index - 3
                loop 5 {
                    nx := px + A_Index - 3
                    n += nx >= 0 and nx < cols and ny >= 0 and ny < lines and NumGet(red, ny * cols + nx, "uchar") > 0
                }
            }
            n -= (Abs(px - (l + r) / 2) + Abs(py - (t + d) / 2)) / (w + h)
            if n > most
                most := n, spot := p
        }
        best := { x: 1280 + (800 + Mod(spot, cols) * step - 1280) * wide, y: 204 + spot // cols * step, w: w * step * wide * 0.6, h: h * step * 0.6, n: all.Length, bow: true }
    }
    return best
}
IsWrap(c) {
    r := (c >> 16) & 255, g := (c >> 8) & 255, b := c & 255
    return r > 135 and r - g > 85 and r - b > 68 and g < 140 and g - b < 30
}
IsRibbon(c) => ((c >> 16) & 255) > 180 and ((c >> 8) & 255) > 145 and (c & 255) < 165 and ((c >> 8) & 255) - (c & 255) > 60

; The present in the scope: a red box with a yellow ribbon down its middle. Returns its middle and size, or 0
FindPresent(shot) {
    static step := 8, cols := 121, lines := 121    ; the square around the scope: 800 to 1760, 204 to 1164
    ; the scope is as big as the window is high, also on a screen that is less wide
    red := Buffer(cols * lines, 0), best := 0, k0 := shot.h / 1369, wide := k0 * 2560 / shot.w
    loop lines {
        j := A_Index - 1, y := 204 + j * step
        loop cols {
            x := 800 + (A_Index - 1) * step
            if (x - 1280) ** 2 + (y - 684) ** 2 > 455 ** 2
                continue
            ; just beside the lines of the crosshair, as they would cut it in two
            c := Pixel(shot.bits, shot.w, shot.h, shot.w / 2 + ((x = 1280 ? 1289 : x) - 1280) * k0, (y = 684 ? 693 : y) * k0)
            if IsWrap(c)
                NumPut("uchar", 1, red, j * cols + A_Index - 1)
            else if IsRibbon(c)
                NumPut("uchar", 2, red, j * cols + A_Index - 1)
        }
    }
    done := Buffer(cols * lines, 0)
    loop cols * lines {
        at0 := A_Index - 1
        if NumGet(red, at0, "uchar") != 1 or NumGet(done, at0, "uchar")
            continue
        ; everything red that hangs together, also across the ribbon
        todo := [at0], NumPut("uchar", 1, done, at0), l := cols, r := 0, t := lines, d := 0, n := 0
        while todo.Length {
            p := todo.Pop(), px := Mod(p, cols), py := p // cols, kind := NumGet(red, p, "uchar")
            if kind = 1
                l := Min(l, px), r := Max(r, px), t := Min(t, py), d := Max(d, py), n += 1
            for q in [[-1, 0], [1, 0], [0, -1], [0, 1]] {
                nx := px + q[1], ny := py + q[2]
                if nx < 0 or ny < 0 or nx >= cols or ny >= lines
                    continue
                to := ny * cols + nx
                if NumGet(done, to, "uchar") or !(now := NumGet(red, to, "uchar"))
                    continue
                ; from yellow only on to red, and sideways, so a yellow floor is not walked over
                if kind = 2 and now = 2 and q[2]
                    continue
                NumPut("uchar", 1, done, to), todo.Push(to)
            }
        }
        w := r - l + 1, h := d - t + 1
        if w < 4 or h < 3 or w > 50 or h > 50 or w > h * 1.9 or h > w * 1.7 or n < w * h * 0.42
            continue
        ; rows with red, yellow in the middle and red again
        good := 0
        loop h {
            row := (t + A_Index - 1) * cols, a := 0, b := 0, mid := 0
            loop w {
                k := NumGet(red, row + l + A_Index - 1, "uchar"), part := (A_Index - 0.5) / w
                if k = 1 and part < 0.45
                    a += 1
                else if k = 1 and part > 0.55
                    b += 1
                else if k = 2 and part > 0.2 and part < 0.8
                    mid += 1
            }
            good += a >= w * 0.12 and b >= w * 0.12 and mid >= 1 and mid <= w * 0.45
        }
        if good < h * 0.5 or good < 3
            continue
        if !best or n > best.n
            best := { x: 1280 + (800 + (l + r) / 2 * step - 1280) * wide, y: 204 + (t + d) / 2 * step, w: w * step * wide, h: h * step, n: n }
    }
    ; not in the first part of the farm, as the farmer there has a red scarf below yellow hair
    if !best and ScopeZoom(shot) > 0.04
        best := FindBow(red, cols, lines, step, wide)
    if best
        Esp("present", 700, [["box", best.x - best.w / 2, best.y - best.h / 2, best.w, best.h, "Present", 0x47E557]], true)
    return best
}

; Does it say CLICK TO SKIP or CLICK TO CONTINUE in the black bar below a present that opens?
PresentText(shot) {
    for x in [300, 700, 1850, 2300]
        if Brightest(At(shot, x, 1290)) > 60
            return false
    y := 1262, most := 0
    while y <= 1326 {
        n := 0
        loop 100
            n += Brightest(At(shot, 1130 + A_Index * 3, y)) > 170
        most := Max(most, n), y += 4
    }
    return most >= 8 and most <= 75
}

; May this macro go for presents now?
WantsPresents() => OnlyPresents() or ForBoth() or (presentBox.Value and presentMacros.Has(ModeName()) and presentMacros[ModeName()].Value)

; Is there one in the last picture that it can get to?
SeesPresent() {
    global presentNot
    if presentLater or !WantsPresents() or !lastShot or nowSees != "scope" or (mark := PresentMark(lastShot)) < -0.5
        return false
    ; it did not find this one a moment ago
    if presentNot and A_TickCount < presentNot.until and Abs(presentNot.mark - mark) < 0.02
        return false
    if mark > 1.03 {
        presentNot := { mark: mark, until: A_TickCount + 45000 }
        Say("There is a present, but it is past your range")
        return false
    }
    return true
}

; Gets the present that is out there, and goes back to where the hunt was. Returns -1 when it is not in the scope any
; more, otherwise 0
TryPresent(id) {
    global presentNot, phase
    if !pxPerCount
        return 0
    x := viewX, y := viewY, was := phase, tries := 0
    while SeesPresent() {
        mark := PresentMark(lastShot)
        got := GetPresent(id, mark)
        if got = -1
            return -1
        ; the zoom did not work, so it was not even looked for
        if got = "zoom"
            presentNot := { mark: mark, until: A_TickCount + 4000 }
        else if !got or (tries += 1) >= 4
            presentNot := { mark: mark, until: A_TickCount + (ForBoth() ? 45000 : 15000) }    ; looking again takes time from the peppermints
        Look(id)
    }
    if OnlyPresents()
        return 0
    if was != ""
        Say(phase := was)
    ViewTo(0, 0, id)
    if indexZone and !pickHunt.Value
        ZoomToZone(id, indexZone)
    else
        ZoomToMax(id)
    MoveMouseBy(x - viewX, y - viewY, id)
    return 0
}

; Zooms to it, looks for it, shoots it and waits until it is open. 1 = got it, 0 = did not, -1 = out of the scope
GetPresent(id, mark) {
    global presents, phase, hunts, sinceEquip, sinceSell, indexCheck, rareShot, caught, respawned, presentWait := 0
    phase := "Going for a present", zoomed := false
    Say(phase "...")
    ViewTo(0, 0, id)
    ; level with the mark it is still a bit away, so first a little closer
    for back in [-0.01, 0.012, -0.028] {
        if !ZoomToMark(id, mark - back)
            continue
        zoomed := true
        for spot in [[0, 0], [0, 150], [-430, 60], [430, 60], [430, 260], [-430, 260], [0, 330]] {
            ViewTo(spot[1], spot[2], id)
            Pause2(SettleTime + 40, id)
            shot := Look(id)
            if ScreenKind(shot) != "scope" {
                if !InScope(id)
                    return -1
                continue
            }
            if Abs(PresentMark(shot) - mark) > 0.03 and Abs(PresentMark(Look(id)) - mark) > 0.03 {
                Say("The present is gone")
                return 0
            }
            ; it blinks, and an animal can walk in front of it
            found := FindPresent(shot)
            loop A_Index = 1 ? 4 : 0 {
                if found
                    break
                Pause2(110, id)
                found := FindPresent(Look(id))
            }
            if !found
                continue
            if !AimPresent(id)
                continue
            if !ShotHit(id) {
                LogRun("Shot at the present, but nothing happened")
                continue
            }
            if !(done := FinishPresent(id)) or done = "catch" {
                ; that is a normal catch
                hunts += 1, indexCheck := indexCheck or FillsMystery()
                if !pickPresents.Value
                    sinceEquip += 1, sinceSell += 1
                Say("An animal took the shot. Total shots: " hunts)
                if done = "catch" {
                    ; no need to watch it
                    rareShot := 0, caught := "", respawned := RespawnNow(id)
                    SkipCatch(id)
                    FinishCatch(id)
                    respawned := false
                }
                return -1
            }
            presents += 1
            Say("Got a present. Total presents: " presents)
            return 1
        }
        ViewTo(0, 0, id)
    }
    Say("Did not find the present. Going on")
    if lastShot
        SaveMiss()
    return zoomed ? 0 : "zoom"
}

; Puts the crosshair on it and shoots. Not while an animal walks in front of it
; Is there a word of an animal near the crosshair? It does not matter which one
AnyLabel(shot) {
    ; a word is never higher than 22, but things in the farm that look like letters can be
    for line in LetterLines(shot, shot.w // 2 - 230, shot.h // 2 - 190, 460, 230, 1)
        if line.y1 - line.y0 <= 24
            return true
    return false
}

AimPresent(id) {
    global presentWait
    start := A_TickCount, lost := 0, quiet := 0, named := false, aimed := 0
    while A_TickCount - start < 5000 {
        now := A_TickCount, shot := Look(id)
        if ScreenKind(shot) != "scope"
            return false
        if !(p := FindPresent(shot)) {
            ; it was right here, so an animal is swimming or walking past it. Looking around takes longer than waiting
            if (lost += 1) > 4 and !(aimed and now - aimed < 1500)
                return false
            Pause2(60, id)
            continue
        }
        lost := 0, dx := p.x - 1280, dy := p.y - 684
        Esp("aim", 600, [["ring", p.x, p.y, 16, 0, "", 0xFF4D4D], ["line", 1280, 684, p.x, p.y, "", 0xFF4D4D]], true)
        if Abs(dx) > Max(12, p.w * 0.2) or Abs(dy) > Max(12, p.h * 0.2) {
            MoveMouseBy(Round(dx / pxPerCount), Round(dy / pxPerCount), id)
            Pause2(SettleTime, id)
            continue
        }
        ; while an animal's word is anywhere near the crosshair the game shoots that animal, also when it stands next to
        ; the present. Most walk on, so wait a bit. Not long, as a hit animal counts too and the present is still there
        ; Its word comes and goes, so it has to be gone for a moment
        aimed := now
        if AnyLabel(shot)
            quiet := 0, named := true
        else if !quiet
            quiet := now
        if presentWait < 1500 and (!quiet or A_TickCount - quiet < (named ? 350 : 250)) {
            Pause2(quiet ? 30 : 60, id)
            ; this counts for the whole present, and not as time it could not aim
            presentWait += A_TickCount - now, start += A_TickCount - now
            continue
        }
        Check(id)
        Click "Down"
        Sleep ClickHold
        Click "Up"
        EspShot()
        LogRun("Fired at the present, " Round(dx) ", " Round(dy) " pixels off, " Round(p.w) " wide, zoom " Round(ScopeZoom(shot), 3))
        return true
    }
    return false
}

; Does it say "Luck x10" at the top, over a dark picture? That is how the catch of an animal starts, never a present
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

; Waits until the present is open and it is back in the scope. False = it is somewhere else, so it was an animal,
; and "catch" = it was, and its catch has just started
FinishPresent(id) {
    start := A_TickCount, clicked := -9999, scopes := 0, homes := 0
    while A_TickCount - start < 30000 {
        shot := Look(id), kind := ScreenKind(shot)
        scopes := kind = "scope" and ZoomBar(shot) ? scopes + 1 : 0
        if scopes >= 3
            return true
        if kind = "movie" and LuckShows(shot)
            return "catch"
        homes := kind = "home" and PawButton(shot) ? homes + 1 : 0
        if homes >= 3
            return false
        ; an animal was in the way after all
        if kind = "movie" and HasContinue(shot) and !PresentText(shot) {
            FinishCatch(id)
            return false
        }
        ; one click at a time and only while the text is there: a click in the scope would be a shot
        if kind != "scope" and PresentText(shot) and A_TickCount - clicked > 700 {
            Check(id)
            Click "Down"
            Sleep ClickHold
            Click "Up"
            clicked := A_TickCount
        }
        Pause2(40, id)
    }
    return InScope(id)
}

; Zooms until the knob is this far on the bar
; The zoom like SteadyBar, but it goes on below 0. -1 when the bar cannot be read
BarBelow(id) => (now := SteadyBar(id)) = 0 ? Max(-0.08, Min(0, zoomSeen.raw)) : now

ZoomToMark(id, goal) {
    static speed := 0.00065
    goal := Max(KnobEnd + 0.004, Min(1, goal)), idle := 0, wheel := false
    now := BarBelow(id)
    loop 16 {
        if now < -0.5 {
            LogRun("Cannot read the zoom bar in a window of " lastShot.w " x " lastShot.h)
            return false
        }
        gap := goal - now
        if Abs(gap) < 0.009 or (goal >= 0.99 and now >= 0.985)
            return true
        hold := Max(15, Min(1600, Round(Abs(gap) / speed * 0.95) - 18)) * (idle + 1)
        ZoomStep(id, gap > 0, hold, wheel)
        after := BarBelow(id), moved := Abs(after - now)
        if after > -0.5 and !wheel and hold >= 150 and moved > 0.05
            speed := Max(0.0003, Min(0.002, moved / hold))
        idle := moved < 0.003 ? idle + 1 : 0
        if idle >= 3
            wheel := true
        if idle >= 6
            break
        now := after
    }
    return now > -0.5 and Abs(goal - now) < 0.02
}

SteadyBar(id) {
    last := -9
    loop 12 {
        Pause2(50, id)
        now := ScopeZoom(Look(id))
        if now >= 0 and Abs(now - last) < 0.004
            break
        last := now
    }
    return now
}

; The Presents macro: zooms out and in over all the zones, and gets every present that shows up. Returns the rarity when
; it shot at a rare animal that was announced, and 0 when it is not in the scope any more
PresentRounds(id) {
    global phase, viewX, viewY
    ReadyScope(id)
    closer := false
    loop {
        phase := "Going down and up the zones until there is a present"
        Say(phase "`nPresents: " presents)
        if spawn {
            if rank := TrySpawn(id)
                return Max(0, rank)
            continue
        }
        if SeesPresent() {
            if TryPresent(id) < 0
                return 0
            ViewTo(0, 0, id)
            continue
        }
        key := closer ? "w" : "s", start := A_TickCount, out := 0
        Send "{" key " down}"
        try {
            loop {
                Pause2(30, id)
                shot := Look(id)
                if ScreenKind(shot) != "scope" {
                    if (out += 1) >= 5
                        break
                    continue
                }
                out := 0, now := ScopeZoom(shot)
                if spawn or SeesPresent() or A_TickCount - start > 3000 or (closer ? now >= 0.99 : now >= 0 and now <= 0.006)
                    break
            }
        } finally
            Send "{" key " up}"
        if out and !InScope(id)
            return 0
        if !spawn and !SeesPresent()
            Pause2(600, id), closer := !closer
    }
}

; Keeps a picture of a present it could not find, to see why
SaveMiss() {
    if recBox.Value and recDir != ""
        try SaveJpeg(lastShot, A_ScriptDir "\" recDir "\present-" A_TickCount - startedAt ".jpg")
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
