// Claudio DJ – kleiner Pixel-Claudio, der auflegt, solange Spotify spielt.
// Reiner Player, keine KI. Erkennt Spotify über dessen System-Meldungen (keine API, kein Login).
//
// Aufruf: ClaudioDJ                 normaler Betrieb (wartet auf Spotify)
//         ClaudioDJ --demo          ohne Spotify, mit Demo-Song (zum Ausprobieren)
//         ClaudioDJ --snapshot x.png  rendert alle Posen in ein Bild und beendet sich

import Cocoa

func hex(_ v: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((v >> 16) & 0xff) / 255, green: CGFloat((v >> 8) & 0xff) / 255,
            blue: CGFloat(v & 0xff) / 255, alpha: a)
}

// MARK: - Palette (wie Claudio Worker, plus Kopfhörer und Plattenteller)

let colors: [Character: NSColor] = [
    "O": hex(0xD97757), "o": hex(0xB4583C),   // Kopf / Hände
    "K": hex(0x1E1A1A),                        // Augen
    "W": hex(0xF4F4F0), "w": hex(0xC9CED6),    // Hemd
    "T": hex(0xF28C28), "t": hex(0xC0631A),    // Krawatte
    "P": hex(0x2E3A59),                        // Hose
    "H": hex(0x2A2B36), "g": hex(0x1DB954),    // Kopfhörer: Bügel, Muscheln
    "V": hex(0x15151C), "L": hex(0xD97757),    // Vinyl, Label
    "C": hex(0xF4F4F0),                        // Glanzlicht auf der Platte
    "M": hex(0x6B7080), "m": hex(0x484C58),    // Pult hell / dunkel
    "k": hex(0xB8BCC6),                        // Fader
    "J": hex(0x2B2E3A), "j": hex(0x0E0F14),    // Pult-Front, LED-Anzeige
    "G": hex(0x7CE38B), "Y": hex(0xFFD84A), "R": hex(0xE5534B),
    "2": hex(0xF7A8C8), "A": hex(0x8FD3FF),
    "d": hex(0x9A98A8),                        // grauer Titel (Stil wie Worker)
    "X": hex(0x141018, 0.9),                   // Umriss
]

// MARK: - Pixel-Raster

struct Canvas {
    let w: Int, h: Int
    var px: [Character]
    init(w: Int, h: Int) { self.w = w; self.h = h; px = Array(repeating: ".", count: w * h) }
    subscript(x: Int, y: Int) -> Character {
        get { (x >= 0 && y >= 0 && x < w && y < h) ? px[y * w + x] : "." }
        set { if x >= 0 && y >= 0 && x < w && y < h { px[y * w + x] = newValue } }
    }
    mutating func put(_ c: Character, _ pts: [(Int, Int)], dx: Int = 0, dy: Int = 0) {
        for (x, y) in pts { self[x + dx, y + dy] = c }
    }
    mutating func stamp(_ rows: [String], _ ox: Int, _ oy: Int, as color: Character? = nil) {
        for (j, row) in rows.enumerated() {
            for (i, ch) in row.enumerated() where ch != "." { self[ox + i, oy + j] = color ?? ch }
        }
    }
    mutating func rect(_ c: Character, _ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int) {
        for y in y0...y1 { for x in x0...x1 { self[x, y] = c } }
    }
    /// Dunkler Umriss, damit alles auf jedem Hintergrund lesbar ist
    mutating func outline(_ c: Character) {
        let src = self
        for y in 0..<h {
            for x in 0..<w where src[x, y] == "." {
                if src[x - 1, y] != "." || src[x + 1, y] != "." || src[x, y - 1] != "." || src[x, y + 1] != "." {
                    self[x, y] = c
                }
            }
        }
    }
}

// MARK: - Pixel-Schrift (3×5, aus Claudio Worker übernommen)

let glyphs: [Character: [String]] = [
    "A": [".#.", "#.#", "###", "#.#", "#.#"], "B": ["##.", "#.#", "##.", "#.#", "##."],
    "C": [".##", "#..", "#..", "#..", ".##"], "D": ["##.", "#.#", "#.#", "#.#", "##."],
    "E": ["###", "#..", "##.", "#..", "###"], "F": ["###", "#..", "##.", "#..", "#.."],
    "G": [".##", "#..", "#.#", "#.#", ".##"], "H": ["#.#", "#.#", "###", "#.#", "#.#"],
    "I": ["###", ".#.", ".#.", ".#.", "###"], "J": ["..#", "..#", "..#", "#.#", ".#."],
    "K": ["#.#", "#.#", "##.", "#.#", "#.#"], "L": ["#..", "#..", "#..", "#..", "###"],
    "M": ["#.#", "###", "###", "#.#", "#.#"], "N": ["##.", "#.#", "#.#", "#.#", "#.#"],
    "O": [".#.", "#.#", "#.#", "#.#", ".#."], "P": ["##.", "#.#", "##.", "#..", "#.."],
    "Q": [".#.", "#.#", "#.#", "##.", ".##"], "R": ["##.", "#.#", "##.", "#.#", "#.#"],
    "S": [".##", "#..", ".#.", "..#", "##."], "T": ["###", ".#.", ".#.", ".#.", ".#."],
    "U": ["#.#", "#.#", "#.#", "#.#", "###"], "V": ["#.#", "#.#", "#.#", "#.#", ".#."],
    "W": ["#.#", "#.#", "###", "###", "#.#"], "X": ["#.#", "#.#", ".#.", "#.#", "#.#"],
    "Y": ["#.#", "#.#", ".#.", ".#.", ".#."], "Z": ["###", "..#", ".#.", "#..", "###"],
    "0": ["###", "#.#", "#.#", "#.#", "###"], "1": [".#.", "##.", ".#.", ".#.", "###"],
    "2": ["##.", "..#", ".#.", "#..", "###"], "3": ["##.", "..#", ".#.", "..#", "##."],
    "4": ["#.#", "#.#", "###", "..#", "..#"], "5": ["###", "#..", "##.", "..#", "##."],
    "6": [".##", "#..", "###", "#.#", "###"], "7": ["###", "..#", ".#.", ".#.", ".#."],
    "8": ["###", "#.#", "###", "#.#", "###"], "9": ["###", "#.#", "###", "..#", "##."],
    "_": ["...", "...", "...", "...", "###"], "-": ["...", "...", "###", "...", "..."],
    ".": ["...", "...", "...", "...", ".#."], ":": ["...", ".#.", "...", ".#.", "..."],
    "?": ["##.", "..#", ".#.", "...", ".#."], "!": [".#.", ".#.", ".#.", "...", ".#."],
    "/": ["..#", "..#", ".#.", "#..", "#.."], "|": [".#.", ".#.", ".#.", ".#.", ".#."],
    "*": ["...", "#.#", ".#.", "#.#", "..."], "+": ["...", ".#.", "###", ".#.", "..."],
    "(": ["..#", ".#.", ".#.", ".#.", "..#"], ")": ["#..", ".#.", ".#.", ".#.", "#.."],
    "%": ["#.#", "..#", ".#.", "#..", "#.#"],
    ">": ["#..", ".#.", "..#", ".#.", "#.."], "<": ["..#", ".#.", "#..", ".#.", "..#"],
    "=": ["...", "###", "...", "###", "..."],
    ",": ["...", "...", "...", ".#.", "#.."], "'": [".#.", ".#.", "...", "...", "..."],
    " ": ["...", "...", "...", "...", "..."],
    "&": [".#.", "#.#", ".#.", "#.#", ".##"], "@": [".#.", "#.#", "###", "#..", ".##"],
    ";": ["...", ".#.", "...", ".#.", "#.."], "$": [".##", "##.", ".#.", ".##", "##."],
    "{": [".##", ".#.", "#..", ".#.", ".##"], "}": ["##.", ".#.", "..#", ".#.", "##."],
    "[": ["##.", "#..", "#..", "#..", "##."], "]": [".##", "..#", "..#", "..#", ".##"],
    "#": ["#.#", "###", "#.#", "###", "#.#"], "\"": ["#.#", "#.#", "...", "...", "..."],
    "~": ["...", ".##", "##.", "...", "..."], "^": [".#.", "#.#", "...", "...", "..."],
    "`": ["#..", ".#.", "...", "...", "..."], "\\": ["#..", "#..", ".#.", "..#", "..#"],
    "\u{25A0}": ["...", "###", "#.#", "###", "..."],   // Platzhalter für unbekannte Zeichen (Emoji usw.)
]

/// Zeichen, die auf vorhandene Glyphen abgebildet werden (Umlaute wie in festen Texten: AE/OE/UE)
let charMap: [Character: String] = [
    "Ä": "AE", "Ö": "OE", "Ü": "UE", "ẞ": "SS",
    "‘": "'", "’": "'", "‚": ",", "´": "'", "“": "\"", "”": "\"", "„": "\"", "«": "\"", "»": "\"",
    "–": "-", "—": "-", "−": "-", "…": "...", "•": "*", "·": ".", "→": ">", "←": "<", "⇒": ">",
    "×": "X", "÷": "/", "≥": ">=", "≤": "<=", "✓": "V", "✔": "V", "✗": "X", "✘": "X",
    "\u{00A0}": " ", "\t": " ", "\n": " ", "\r": " ",
]

func normalize(_ s: String) -> String {
    var out = ""
    for ch in s.precomposedStringWithCanonicalMapping.uppercased() {
        if let m = charMap[ch] { out += m; continue }
        if glyphs[ch] != nil { out.append(ch); continue }
        let f = String(ch).folding(options: [.diacriticInsensitive], locale: nil).uppercased()
        if f.count == 1, let c = f.first, glyphs[c] != nil { out.append(c); continue }
        if ch.isWhitespace || ch.unicodeScalars.allSatisfy({ CharacterSet.controlCharacters.contains($0) }) { out += " "; continue }
        out.append("\u{25A0}")
    }
    return out
}

// MARK: - DJ-Sprite

let W = 44, H = 36                 // Raster in Pixeln
let S: CGFloat = 3                 // 1 Pixel = 3 Punkte (wie Claudio Worker)
let textScale: CGFloat = 2         // LED-Laufschrift etwas feiner
let panelRect = NSRect(x: 3 * S, y: 25 * S, width: 38 * S, height: 9 * S)   // LED-Anzeige in Punkten
let hitRect = NSRect(x: 1 * S, y: 6 * S, width: 42 * S, height: 30 * S)     // klickbarer Bereich (Rest geht durch)
let OX = 20                        // Platz links für die Plattenhülle (Cover), DJ beginnt rechts davon
let djShift = CGFloat(OX) * S
let coverN = 16                    // Cover-Auflösung in Pixeln
let btnSize = NSSize(width: 26, height: 27)                  // wie die Worker-Leiste
let barGap: CGFloat = 6                                     // Abstand Leiste ↔ DJ (wie Worker: Leiste ↔ Claudios)
let edgeGap: CGFloat = 4                                    // Abstand Bildschirm-/Dock-Kante ↔ Leiste bzw. DJ (wie Worker)

let headRows = [
    "..OOOOOO..",
    ".OOOOOOOO.",
    ".OOOOOOOO.",
    ".OOOOOOOO.",
    ".OOOOOOOO.",
    "..oooooo..",
]
let bodyRows = [
    "..WWTTWW..",
    ".WWWTTWWw.",
    ".WWWTTWWw.",
    ".WWWTTWWw.",
    ".WWWWtWWw.",
    ".PPPPPPPP.",
    ".PPPPPPPP.",
]
let platterRows = [".VVVVVVV.", "VVVVLVVVV", ".VVVVVVV."]
let spokes = [(2, 0), (6, 0), (6, 2), (2, 2)]           // Glanzlicht läuft im Uhrzeigersinn
let noteRows = ["..##", "..#.", "..#.", "###.", "##.."]
let noteColors: [Character] = ["Y", "g", "2", "A"]
let prevIcon = ["#.....#", "#....##", "#...###", "#..####", "#...###", "#....##", "#.....#"]
let nextIcon = prevIcon.map { String($0.reversed()) }
let playIcon = [".#.....", ".##....", ".###...", ".####..", ".###...", ".##....", ".#....."]
let pauseIcon = [".......", ".##.##.", ".##.##.", ".##.##.", ".##.##.", ".##.##.", "......."]
let eyeOpenIcon = [".......", "..###..", ".#...#.", "#..#..#", ".#...#.", "..###..", "......."]
let eyeClosedIcon = [".......", ".......", "#.....#", ".#####.", "#.#.#.#", ".......", "......."]
let questionIcon = ["..###..", ".#...#.", ".....#.", "....#..", "...#...", ".......", "...#..."]
let foldIcon = [".......", "...#..#", "..#..#.", ".#..#..", "..#..#.", "...#..#", "......."]     // «  Leiste zuklappen
let unfoldIcon = foldIcon.map { String($0.reversed()) }                                            // »  aufklappen
// Platte für die Auflege-Animation (L = Label, bekommt die Cover-Farbe)
let discFull = ["..VVVVV..", ".VVVVVVV.", "VVVVVVVVV", "VVVLLLVVV", "VVVLLLVVV", "VVVLLLVVV", "VVVVVVVVV", ".VVVVVVV.", "..VVVVV.."]
let discHalf = [".VVVVVVV.", "VVVVVVVVV", "VVVLLLVVV", "VVVLLLVVV", "VVVVVVVVV", ".VVVVVVV."]
// Ablauf der Auflege-Animation (s): hinlaufen, greifen, herausziehen, zurücktragen, ablegen, Tonarm runter
let recGrab = 0.8, recPull = 1.0, recBack = 1.6, recLower = 2.4, recLand = 2.8, recArm = 2.9, recSpin = 3.0, recTotal = 3.5
let homeX = OX + 17, sleeveX = OX + 3       // Claudio-x in Fenster-Pixeln: am Pult / bei der Hülle
let discX = 8                                // Platte steckt in der Hülle bei x 8–16, Hand greift bei x 17

func smooth(_ p: Double) -> Double { let q = min(1, max(0, p)); return q * q * (3 - 2 * q) }

/// Pose während der Auflege-Animation (Fenster-Pixel). nil = Claudio steht normal am Pult (compose zeichnet ihn).
struct Walk {
    var cx: Int, cy: Int
    var dir: Int                                    // Blickrichtung -1 links, 1 rechts, 0 geradeaus
    var hand: (x: Int, y: Int)? = nil               // linke Hand greift / trägt
    var disc: (rows: [String], x: Int, y: Int)? = nil
    var discFront = false                           // Platte vor Pult (tragen) statt hinter der Hülle (herausziehen)
}

func walk(_ r: Double?, bob: Int = 0) -> Walk? {
    guard let r = r, r < recArm else { return nil }
    let step = Int(r / 0.15) % 2                    // Lauf-Wippen: 1 px, alle 0,15 s
    if r < recGrab {                                                    // hinter dem Pult zur Hülle
        let p = smooth(r / recGrab)
        let cy = r < 0.1 ? 9 + bob : 9 + (p < 1 ? step : 0)            // erster Frame = Pose am Pult (kein Sprung)
        return Walk(cx: homeX - Int((Double(homeX - sleeveX) * p).rounded()), cy: cy, dir: r < 0.1 ? 0 : -1)
    }
    if r < recPull {                                                    // Arm in die Hülle (4 Schritte)
        let p = Double(min(3, Int((r - recGrab) / (recPull - recGrab) * 4))) / 3
        let hx = sleeveX - Int((Double(sleeveX - (discX + 9)) * p).rounded()), hy = 19 + Int((4 * p).rounded())
        return Walk(cx: sleeveX, cy: 9, dir: -1, hand: (hx, hy))
    }
    if r < recBack {                                                    // Platte oben herausziehen, Hand am Rand
        let y = 19 - Int((10 * (r - recPull) / (recBack - recPull)).rounded())
        return Walk(cx: sleeveX, cy: 9, dir: -1, hand: (discX + 9, y + 4), disc: (discFull, discX, y))
    }
    if r < recLower {                                                   // zurücktragen
        let p = smooth((r - recBack) / (recLower - recBack))
        let cx = sleeveX + Int((Double(homeX - sleeveX) * p).rounded()), b = p < 1 ? step : 0
        return Walk(cx: cx, cy: 9 + b, dir: 1, hand: (cx - 6, 13 + b), disc: (discFull, cx - 15, 9 + b), discFront: true)
    }
    let landX = OX + 5                                                  // auf den linken Teller legen
    if r < recLower + 0.25 {
        let p = (r - recLower) / 0.25
        let x = homeX - 15 + Int((Double(landX - (homeX - 15)) * p).rounded()), y = 9 + Int((4 * p).rounded())
        return Walk(cx: homeX, cy: 9, dir: 0, hand: (x + 9, y + 4), disc: (discFull, x, y), discFront: true)
    }
    if r < recLand { return Walk(cx: homeX, cy: 9, dir: 0, hand: (landX + 9, 19), disc: (discHalf, landX, 17), discFront: true) }
    return Walk(cx: homeX, cy: 9, dir: 0)                               // losgelassen, Tonarm kommt gleich
}

/// Linie von der Schulter zur Hand (ohne Hand)
func armPoints(_ sx: Int, _ sy: Int, _ hx: Int, _ hy: Int) -> [(Int, Int)] {
    let n = max(abs(hx - sx), abs(hy - sy))
    return (0..<n).map { i in (sx + Int((Double((hx - sx) * i) / Double(n)).rounded()), sy + Int((Double((hy - sy) * i) / Double(n)).rounded())) }
}

/// Kopf + Körper + Kopfhörer. stage: 3 auf, 2/1 unterwegs, 0 um den Hals. look: Blickrichtung, nil = ^ ^ geniesst
func drawHead(_ c: inout Canvas, _ cx: Int, _ cy0: Int, stage: Int, look: Int?, headDy: Int = 0) {
    c.stamp(bodyRows, cx, cy0 + 6)
    let cy = cy0 + headDy                                         // Kopf (mit Kopfhörer) kann tiefer nicken als der Körper
    c.stamp(headRows, cx, cy)
    switch stage {
    case 3:
        c.rect("H", cx + 2, cy - 1, cx + 7, cy - 1)
        c.put("H", [(cx + 1, cy), (cx + 8, cy), (cx, cy + 1), (cx + 9, cy + 1)])
        c.rect("g", cx - 1, cy + 2, cx, cy + 4); c.rect("g", cx + 9, cy + 2, cx + 10, cy + 4)
    case 2:
        c.rect("H", cx + 1, cy + 1, cx + 8, cy + 1)
        c.rect("g", cx - 1, cy + 3, cx, cy + 5); c.rect("g", cx + 9, cy + 3, cx + 10, cy + 5)
    case 1:
        c.put("H", [(cx + 1, cy + 4), (cx + 8, cy + 4)])
        c.rect("g", cx - 1, cy + 4, cx, cy + 6); c.rect("g", cx + 9, cy + 4, cx + 10, cy + 6)
    default:
        c.rect("H", cx + 1, cy + 6, cx + 8, cy + 6)
        c.rect("g", cx, cy + 6, cx, cy + 7); c.rect("g", cx + 9, cy + 6, cx + 9, cy + 7)
    }
    if let d = look { c.put("K", [(2, 2), (2, 3), (7, 2), (7, 3)], dx: cx + d, dy: cy) }
    else { c.put("K", [(1, 3), (2, 2), (3, 3), (6, 3), (7, 2), (8, 3)], dx: cx, dy: cy) }
}

/// Claudio unterwegs (ganze Fensterbreite, wird hinter Hülle und Pult gezeichnet)
func walkerCanvas(_ w: Walk, _ r: Double, stage: Int = 3) -> Canvas {
    var c = Canvas(w: OX + W, h: H)
    let cx = w.cx, cy = w.cy
    drawHead(&c, cx, cy, stage: stage, look: r < 0.1 && stage >= 2 ? nil : w.dir)    // Augen schauen in Laufrichtung
    let swing = w.dir != 0 && Int(r / 0.15) % 2 == 1                               // Gegenarm pendelt beim Gehen
    c.put("W", swing ? [(cx + 9, cy + 7), (cx + 10, cy + 8), (cx + 10, cy + 9)] : [(cx + 9, cy + 7), (cx + 9, cy + 8), (cx + 9, cy + 9)])
    c[swing ? cx + 10 : cx + 9, cy + 10] = "o"
    if let h = w.hand {
        c.put("W", armPoints(cx, cy + 7, h.x, h.y)); c[h.x, h.y] = "o"
    } else {
        c.put("W", [(cx, cy + 7), (cx, cy + 8), (cx, cy + 9)]); c[cx, cy + 10] = "o"
    }
    c.outline("X")
    return c
}

/// Greif-Arm noch einmal über der Platte, Umriss nur dort, wo er nicht auf Claudio liegt
func handCanvas(_ w: Walk, _ body: Canvas) -> Canvas? {
    guard let h = w.hand else { return nil }
    var c = Canvas(w: OX + W, h: H)
    c.put("W", armPoints(w.cx, w.cy + 7, h.x, h.y)); c[h.x, h.y] = "o"
    c.outline("X")
    for i in 0..<c.px.count where c.px[i] == "X" && body.px[i] != "." && body.px[i] != "X" { c.px[i] = "." }
    return c
}

enum Pal {
    static let green = hex(0x1DB954)                         // Spotify-Grün statt Worker-Orange
    static let bg = hex(0x1B1B29)
    static let bg2 = hex(0x34344A)
    static let text = hex(0xF4F1EA)
    static let dim = hex(0x9A98A8)
}

enum Phase { case playing, paused }

/// Alles, was ein Bild braucht (wird vom Controller pro Frame gesetzt)
struct Frame {
    var phase: Phase = .paused
    var t: Double = 0               // Zeit in Sekunden (Takt, Teller, Noten)
    var recordT: Double? = nil      // Sekunden seit Start der Auflege-Animation
    var stage = -1                  // Kopfhörer 0 (Hals) … 3 (auf); -1 = aus phase ableiten
    var spin = -1                   // Teller-Stellung 0…3; -1 = aus t ableiten
    var hp: Int { stage >= 0 ? stage : (phase == .playing ? 3 : 0) }
    var live: Bool { hp == 3 }      // tanzt (Wippen, LEDs, Noten, Scratchen)
    var tint: NSColor = hex(0xD97757)  // Label-Farbe der Platte (aus dem Cover)
    var text = ""                   // LED-Laufschrift
    var textT: Double = 0           // Sekunden seit der Text gewechselt hat
    var textColor: Character = "G"
    var seekMark: Int? = nil        // heller Marker auf dem Fortschrittsbalken (Maus zum Spulen)
    var progress: Double? = nil     // 0…1, nil = kein Balken
    var sleeve = false              // Plattenhülle links zeigen
    var cover: CGImage? = nil       // verpixeltes Cover (nil = leere Hülle mit Note)
    var oldCover: CGImage? = nil    // vorheriges Cover, wird ausgeblendet
    var coverFade: Double = 1       // 0…1 Überblendung alt → neu
    var style = 0                   // 0 klassisch (LED-Pult), 1 wie Worker (Namensschild + Titel darunter)
    var move = 0                    // Einlage 1…7 (0 = keine), siehe moveDur
    var moveT: Double = -1          // Sekunden seit Beginn der Einlage
    var extraT: Double? = nil       // Sekunden seit Beginn des Doppel-Scratchs (Extra-Noten fliegen nach)
    /// Einlage, die gerade gezeichnet wird (nur beim Auflegen mit Kopfhörer auf, nicht während der Plattenanimation)
    var activeMove: Int { live && walk(recordT) == nil && moveT >= 0 && moveT < moveDur ? move : 0 }
    /// 1 = halbe Pose (An-/Abgang, je 0,25 s), 2 = ganze Pose
    var moveFull: Bool { moveT >= 0.25 && moveT < moveDur - 0.25 }
}

func compose(_ f: Frame) -> Canvas {
    var c = Canvas(w: W, h: H)
    let playing = f.live
    let beat = f.t * 2                                            // 120 BPM
    let bob = playing && beat - floor(beat) < 0.5 ? 1 : 0         // auf dem Schlag 1 px runter
    let cx = 17, cy = 9 + bob
    let spin = f.spin >= 0 ? f.spin : (playing ? Int(f.t * 5) % 4 : 0)

    // Plattenteller (vor Claudio gezeichnet, damit die Hände drüber liegen)
    let rec = f.recordT
    for (i, x0) in [5, 30].enumerated() {
        let empty = i == 0 && rec.map { $0 < recLand } == true          // Platte ist unterwegs
        let still = i == 0 && rec.map { $0 < recSpin } == true          // Tonarm noch oben / senkt sich
        c.stamp(platterRows, x0, 20, as: empty ? "m" : nil)
        if !empty {
            let (sx, sy) = spokes[still ? 0 : (spin + i * 2) % 4]
            c[x0 + sx, 20 + sy] = "C"
        }
        // Tonarm aussen (links während der Animation hochgeklappt)
        let lowering = i == 0 && rec.map { $0 >= recArm && $0 < recSpin } == true
        c.put("k", i == 0 ? (lowering ? [(x0 - 1, 20), (x0 - 1, 19), (x0, 18)]
                             : still ? [(x0 - 1, 20), (x0 - 1, 19), (x0 - 1, 18)] : [(x0, 19), (x0 - 1, 19), (x0 - 1, 20)])
                          : [(x0 + 8, 19), (x0 + 9, 19), (x0 + 9, 20)])
    }

    // Einlage (siehe moveDur): Ziel der Hand, Blick, Kopf, Fader
    let mv = f.activeMove, full = f.moveFull
    let frac = beat - floor(beat)
    let faderSteps = [24, 25, 26, 25, 24, 23, 22, 23]
    let faderX: Int? = mv == 3 && full ? faderSteps[Int(f.moveT * 8) % 8] : nil

    // Claudio (unterwegs zeichnet ihn draw() hinter Hülle und Pult, siehe walkerCanvas)
    if walk(rec) == nil {
        let st = f.hp
        let look: Int? = st < 2 ? 0 : mv == 2 ? 0 : mv == 6 ? -1 : mv == 7 ? 1 : nil
        let headDy = mv == 5 ? (full ? (frac < 0.25 ? 2 : frac < 0.5 ? 1 : 0) : (frac < 0.5 ? 1 : 0)) : 0
        drawHead(&c, cx, cy, stage: st, look: look, headDy: headDy)
        switch st {
        case 3:                                                    // Arme: links scratcht (Achtel), rechts auf dem zweiten Teller
            let s = Int(f.t * (mv == 4 ? 8 : 4)) % 2               // Doppel-Scratch: Sechzehntel
            let lBase = (13 - s, 20), rBase = (mv == 4 ? 30 + s : 30, 20)
            func toward(_ a: (Int, Int), _ b: (Int, Int)) -> (Int, Int) { full ? b : ((a.0 + b.0) / 2, (a.1 + b.1) / 2) }
            var lHand: (Int, Int)? = nil, rHand: (Int, Int)? = nil
            switch mv {
            case 1: rHand = toward(rBase, (cx + 12 + Int(f.t * 4) % 2, cy - 1))       // Hand hoch, winkt im Achtel
            case 2: lHand = toward(lBase, (cx - 2, cy + 3))                           // Hand an die Muschel
            case 3: rHand = toward(rBase, (faderX ?? 25, 20))                         // Hand auf dem Fader
            case 7: rHand = toward(rBase, (cx + 14, cy + 7))                          // Arm waagrecht: zeigt ins Publikum
            default: break
            }
            if let h = lHand { c.put("W", armPoints(cx, cy + 7, h.0, h.1)); c[h.0, h.1] = "o" }
            else { c.put("W", [(cx, cy + 7), (cx - 1, cy + 8), (cx - 2, cy + 9), (cx - 3, cy + 10)]); c[lBase.0, lBase.1] = "o" }
            if let h = rHand { c.put("W", armPoints(cx + 9, cy + 7, h.0, h.1)); c[h.0, h.1] = "o" }
            else { c.put("W", [(cx + 9, cy + 7), (cx + 10, cy + 8), (cx + 11, cy + 9), (cx + 12, cy + 10)]); c[rBase.0, rBase.1] = "o" }
        case 1, 2:                                                 // Hände an den Muscheln
            let hy = cy + (st == 2 ? 4 : 5)
            c.put("W", armPoints(cx, cy + 7, cx - 2, hy)); c[cx - 2, hy] = "o"
            c.put("W", armPoints(cx + 9, cy + 7, cx + 11, hy)); c[cx + 11, hy] = "o"
        default:                                                   // Arme hängen
            c.put("W", [(cx, cy + 8), (cx, cy + 9), (cx + 9, cy + 8), (cx + 9, cy + 9)])
            c.put("o", [(cx, cy + 10), (cx + 9, cy + 10)])
        }
    }

    // Mischpult vor Claudio: Pegel-LEDs + zwei Fader
    c.rect("m", 16, 21, 27, 22)
    for (i, x) in [18, 20, 22, 24, 26].enumerated() {
        let lvl = playing ? (Int(beat * 2) * 7 + i * 3) % 5 : -1
        c[x, 21] = lvl < 0 ? "M" : lvl >= 4 ? "R" : lvl >= 3 ? "Y" : "G"
        if mv == 5 && full && frac < 0.5 { c[x, 21] = "R" }          // Drop: alle Pegel rot
        if mv == 3 && full { c[x, 21] = abs(x - (faderX ?? 24)) <= 1 ? "Y" : "G" }   // Pegel folgen dem Fader
    }
    let fade = playing ? Int(f.t / 2) % 2 : 0
    c[19, 22] = "k"; c[faderX ?? 24 + fade, 22] = "k"

    // Pult
    c.rect("M", 1, 23, 42, 23)
    if f.style == 1 {                                             // wie Worker: DJ-Tisch auf Beinen, Schild + Titel zeichnet draw()
        c.rect("J", 1, 24, 42, 25)                                // Front
        c.rect("m", 1, 25, 42, 25)                                // Unterkante der Front
        for x0 in [2, 40] {                                       // Beine mit Füssen
            c.rect("J", x0, 26, x0 + 1, 33)
            c.rect("m", x0 - 1, 34, x0 + 2, 34)
        }
        c.rect("J", 4, 29, 39, 29)                                // Querstrebe (hinter den Schildern)
        c.outline("X")
        return c
    }
    c.rect("J", 1, 24, 42, 35)
    c.rect("j", 3, 25, 40, 33)                                    // LED-Anzeige (Text kommt in draw)
    c.rect("m", 3, 34, 40, 34)                                    // Fortschritt (Hintergrund)
    if let p = f.progress, p > 0 {
        let n = Int((38 * min(1, p)).rounded())
        if n > 0 { c.rect("G", 3, 34, 2 + n, 34) }
    }
    if let m = f.seekMark { c[m, 34] = "C"; c[m, 33] = "C" }      // Zielpunkt beim Spulen

    c.outline("X")
    return c
}

/// Aufsteigende Noten: alle 1,5 s eine, abwechselnd links/rechts, max. 2 gleichzeitig
/// Zufällige Einlagen beim Auflegen: 1 Hand hoch, 2 lauschen, 3 Fader-Wisch, 4 Doppel-Scratch, 5 Drop-Nicken,
/// 6 Blick zur Hülle, 7 Zeigen. Je 2 s (Beat-Vielfaches), mit halber Zwischenpose beim An- und Abgang.
let moveDur = 2.0

/// Noten, die gerade sichtbar sind: normale, beim Doppel-Scratch zusätzliche, bei Hand hoch / Zeigen rechts keine
func shownNotes(_ f: Frame) -> [(x: Int, y: Int, color: Character, alpha: CGFloat)] {
    var n = notes(f.t)
    if let e = f.extraT {                                         // 4 zusätzliche Noten, geboren in den 2 s des Doppel-Scratchs
        for k in 0..<4 {
            let age = e - Double(k) * 0.5
            guard age >= 0, age < 2.75 else { continue }
            let step = Int(age * 4), left = k % 2 == 1
            let rest = 11 - step
            n.append(((left ? 10 : 30) + (step / 2) % 2 * (left ? -1 : 1), 8 - step, noteColors[(k + 1) % noteColors.count], rest < 4 ? CGFloat(rest) / 4 : 1))
        }
    }
    if f.activeMove == 1 || f.activeMove == 7 { n = n.filter { $0.x < 22 } }   // rechte Hand ist oben / zeigt
    return n
}

func notes(_ t: Double) -> [(x: Int, y: Int, color: Character, alpha: CGFloat)] {
    var out: [(Int, Int, Character, CGFloat)] = []
    let life = 2.75, every = 1.5
    let k0 = Int(floor((t - life) / every)) + 1
    for k in max(0, k0)...max(0, Int(floor(t / every))) {
        let age = t - Double(k) * every
        guard age >= 0, age < life else { continue }
        let step = Int(age * 4)                                   // 1 px pro 0,25 s
        let left = k % 2 == 0
        let x = (left ? 11 : 29) + (step / 2) % 2 * (left ? -1 : 1)
        let rest = Int(life * 4) - step
        out.append((x, 8 - step, noteColors[k % noteColors.count], rest < 4 ? CGFloat(rest) / 4 : 1))
    }
    return out
}

func noteCanvas(_ color: Character) -> Canvas {
    var c = Canvas(w: 6, h: 7)
    c.stamp(noteRows, 1, 1, as: color)
    c.outline("X")
    return c
}

/// LED-Zeile (in Text-Pixeln, Breite der Anzeige): kurze Texte zentriert, lange laufen durch
let textCols = Int(panelRect.width / textScale)
/// Stil "wie Worker": Schild, Titel und Fortschrittslinie sind gleich breit und zentriert (DJ-Koordinaten, Punkte)
let plateW = textWidth("DJ CLAUDIO", 2) + 12
let plateX = (CGFloat(W) * S / 2 - plateW / 2).rounded()
let seekLine = NSRect(x: plateX, y: CGFloat(H) * S - 2, width: plateW, height: 2)   // unter dem Titel
func textCanvas(_ f: Frame, cols textCols: Int = textCols) -> Canvas {
    var c = Canvas(w: textCols, h: 5)
    let txt = Array(normalize(f.text))
    let tw = max(0, txt.count * 4 - 1)
    var starts: [Int]
    if tw <= textCols - 2 { starts = [(textCols - tw) / 2] }
    else {
        let loop = tw + 16
        let off = Int(max(0, f.textT - 1.2) * 8) % loop             // 8 Text-Pixel pro Sekunde
        starts = [1 - off, 1 - off + loop]
    }
    for x0 in starts {
        for (i, ch) in txt.enumerated() {
            let gx = x0 + i * 4
            guard gx > -4, gx < textCols else { continue }
            c.stamp((glyphs[ch] ?? glyphs[" "]!).map { $0.replacingOccurrences(of: "#", with: String(f.textColor)) }, gx, 0)
        }
    }
    return c
}

let rgba: [Character: [UInt8]] = colors.mapValues { col in
    let c = col.usingColorSpace(.sRGB) ?? col
    let a = c.alphaComponent
    return [UInt8(c.redComponent * a * 255), UInt8(c.greenComponent * a * 255), UInt8(c.blueComponent * a * 255), UInt8(a * 255)]
}
/// Raster → Bild (1 Pixel = 1 Bildpunkt), wird beim Zeichnen ohne Glättung hochskaliert
func cgImage(_ c: Canvas) -> CGImage? {
    var buf = [UInt8](repeating: 0, count: c.w * c.h * 4)
    for i in 0..<c.px.count { if let p = rgba[c.px[i]] { buf.replaceSubrange(i * 4..<i * 4 + 4, with: p) } }
    guard let prov = CGDataProvider(data: Data(buf) as CFData) else { return nil }
    return CGImage(width: c.w, height: c.h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: c.w * 4,
                   space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                   provider: prov, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
}

/// Fingerabdruck eines Bildes: nur neu zeichnen, wenn sich etwas sichtbar geändert hat
func frameKey(_ f: Frame) -> String {
    var k = String(compose(f).px) + String(textCanvas(f).px)
    if f.live && walk(f.recordT) == nil { for n in shownNotes(f) { k += "|\(n.x),\(n.y),\(n.color),\(n.alpha)" } }
    func id(_ i: CGImage?) -> Int { i.map { ObjectIdentifier($0).hashValue } ?? 0 }
    k += "|r\(f.recordT.map { Int($0 * 20) } ?? -1)|s\(f.style),\(f.progress.map { Int($0 * 114) } ?? -1)"
    k += "|c\(f.sleeve),\(id(f.cover)),\(id(f.oldCover)),\(Int(f.coverFade * 10))"
    return k
}

/// Cover verpixeln: Mittelwert über 8×8-Blöcke → 16×16, Farben leicht reduziert (5 Stufen pro Kanal)
func pixelate(_ src: CGImage) -> CGImage? {
    let n = coverN, k = 8, big = n * k
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    var buf = [UInt8](repeating: 0, count: big * big * 4)
    let ok: Bool = buf.withUnsafeMutableBytes { raw in
        guard let ctx = CGContext(data: raw.baseAddress, width: big, height: big, bitsPerComponent: 8, bytesPerRow: big * 4,
                                  space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
        ctx.setFillColor(CGColor(gray: 0, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: big, height: big))
        ctx.interpolationQuality = .high
        ctx.draw(src, in: CGRect(x: 0, y: 0, width: big, height: big))
        return true
    }
    guard ok else { return nil }
    var out = [UInt8](repeating: 255, count: n * n * 4)
    for by in 0..<n {
        for bx in 0..<n {
            var sum = [0, 0, 0]
            for y in 0..<k { for x in 0..<k {
                let i = ((by * k + y) * big + bx * k + x) * 4
                sum[0] += Int(buf[i]); sum[1] += Int(buf[i + 1]); sum[2] += Int(buf[i + 2])
            } }
            for ch in 0..<3 {
                let avg = Double(sum[ch]) / Double(k * k)
                let c = min(255, max(0, (avg - 128) * 1.12 + 128))      // etwas mehr Kontrast
                out[(by * n + bx) * 4 + ch] = UInt8((c / 255 * 4).rounded() / 4 * 255)
            }
        }
    }
    guard let prov = CGDataProvider(data: Data(out) as CFData) else { return nil }
    return CGImage(width: n, height: n, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: n * 4, space: space,
                   bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                   provider: prov, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
}

/// Testcover für Demo und Snapshot (ohne Netzwerk): Verlauf + Sonne
func testCover(_ v: Int) -> CGImage? {
    let sz = 300
    let sets: [[UInt32]] = [[0xF06BA8, 0x5B3FA8, 0xFFD84A], [0x4FD1C5, 0x1F2546, 0xF4F1EA], [0xE5534B, 0x1B1B29, 0x7CE38B]]
    let cs = sets[v % sets.count].map { c -> CGColor in let x = hex(c); return CGColor(srgbRed: x.redComponent, green: x.greenComponent, blue: x.blueComponent, alpha: 1) }
    guard let ctx = CGContext(data: nil, width: sz, height: sz, bitsPerComponent: 8, bytesPerRow: 0,
                              space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
          let g = CGGradient(colorsSpace: nil, colors: [cs[0], cs[1]] as CFArray, locations: [0, 1]) else { return nil }
    ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: sz), end: CGPoint(x: sz, y: 0), options: [])
    ctx.setFillColor(cs[2]); ctx.fillEllipse(in: CGRect(x: 90, y: 110, width: 120, height: 120))
    ctx.setFillColor(CGColor(gray: 0, alpha: 0.8)); ctx.fill(CGRect(x: 0, y: 0, width: sz, height: 70))
    return ctx.makeImage().flatMap(pixelate)
}

// MARK: - View

final class DJView: NSView {
    var frameData = Frame()
    var onClick: ((NSPoint) -> Void)?
    var onCover: (() -> Void)?
    /// Plattenhülle mit Cover (Fenster-Koordinaten): Klick holt Spotify nach vorne
    var coverRect: NSRect? { frameData.sleeve ? NSRect(x: 1 * S, y: 18 * S, width: CGFloat(coverN + 2) * S, height: CGFloat(coverN + 2) * S) : nil }
    var onRightClick: ((NSEvent) -> Void)?
    private var downAt: NSPoint?

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? {
        let p = convert(point, from: superview)
        for v in subviews where !v.isHidden && v.frame.contains(p) { return v }   // Leisten-Knöpfe
        if coverRect?.contains(p) == true { return self }
        return hitRect.contains(NSPoint(x: p.x - djShift, y: p.y)) ? self : nil     // Freiraum lässt Klicks durch
    }

    override func draw(_ r: NSRect) {
        let f = frameData
        NSGraphicsContext.current?.imageInterpolation = .none
        func blit(_ c: Canvas, _ x: CGFloat, _ y: CGFloat, _ sc: CGFloat, alpha: CGFloat = 1) {
            guard let img = cgImage(c) else { return }
            NSImage(cgImage: img, size: NSSize(width: c.w, height: c.h))
                .draw(in: NSRect(x: x, y: y, width: CGFloat(c.w) * sc, height: CGFloat(c.h) * sc), from: .zero,
                      operation: .sourceOver, fraction: alpha, respectFlipped: true, hints: [.interpolation: NSImageInterpolation.none.rawValue])
        }
        func drawImage(_ img: CGImage, alpha: CGFloat) {
            NSImage(cgImage: img, size: NSSize(width: img.width, height: img.height))
                .draw(in: NSRect(x: 2 * S, y: 19 * S, width: CGFloat(coverN) * S, height: CGFloat(coverN) * S), from: .zero,
                      operation: .sourceOver, fraction: alpha, respectFlipped: true, hints: [.interpolation: NSImageInterpolation.none.rawValue])
        }
        // Platte (Fenster-Koordinaten): Claudio zieht sie aus der Hülle und trägt sie zum linken Teller
        func disc(_ rows: [String], _ x: Int, _ y: Int) {
            var d = Canvas(w: rows[0].count + 2, h: rows.count + 2)
            d.stamp(rows, 1, 1)
            d.outline("M")                                              // heller Rand, sonst geht sie auf dem Pult unter
            blit(d, CGFloat(x - 1) * S, CGFloat(y - 1) * S, S)
            f.tint.setFill()
            for (j, row) in rows.enumerated() { for (i, ch) in row.enumerated() where ch == "L" {
                NSRect(x: CGFloat(x + i) * S, y: CGFloat(y + j) * S, width: S, height: S).fill()
            } }
        }
        let rec = f.sleeve ? f.recordT : nil
        let beat = f.t * 2
        let w = walk(rec, bob: f.live && beat - floor(beat) < 0.5 ? 1 : 0)
        let body = w.map { walkerCanvas($0, rec ?? 0, stage: f.hp) }
        func carried(front: Bool) {                                     // Platte + greifende Hand
            guard let w = w, let d = w.disc, w.discFront == front, let b = body else { return }
            disc(d.rows, d.x, d.y)
            if let h = handCanvas(w, b) { blit(h, 0, 0, S) }
        }
        if let b = body { blit(b, 0, 0, S) }                            // Claudio hinter Hülle und Pult
        carried(front: false)                                           // gleitet oben aus der Hülle
        // Plattenhülle links, unten bündig mit dem Pult
        if f.sleeve {
            var h = Canvas(w: coverN + 2, h: coverN + 2)
            h.rect("X", 0, 0, coverN + 1, coverN + 1)
            h.rect("J", 1, 1, coverN, coverN)
            if f.cover == nil { h.stamp(noteRows, coverN / 2 - 1, coverN / 2 - 2, as: "m") }
            blit(h, 1 * S, 18 * S, S)
            if let o = f.oldCover, f.coverFade < 1 { drawImage(o, alpha: CGFloat(1 - f.coverFade)) }
            if let c = f.cover { drawImage(c, alpha: CGFloat(f.coverFade)) }
        }
        NSGraphicsContext.saveGraphicsState()
        let tr = NSAffineTransform(); tr.translateX(by: djShift, yBy: 0); tr.concat()
        blit(compose(f), 0, 0, S)
        if f.recordT.map({ $0 >= recLand }) ?? true {                    // Label der aufgelegten Platte in Cover-Farbe
            f.tint.setFill(); NSRect(x: 9 * S, y: 21 * S, width: S, height: S).fill()
        }
        if f.live && w == nil {
            for n in shownNotes(f) { blit(noteCanvas(n.color), CGFloat(n.x - 1) * S, CGFloat(n.y - 1) * S, S, alpha: n.alpha) }
        }
        if f.style == 1 { drawPlates(f) { blit($0, $1, $2, $3) } } else {
            let y = panelRect.minY + ((panelRect.height - 5 * textScale) / 2).rounded()
            blit(textCanvas(f), panelRect.minX, y, textScale)
        }
        NSGraphicsContext.restoreGraphicsState()
        carried(front: true)                                            // getragen und abgelegt
    }

    /// Stil "wie Worker": Schild CLAUDIO (grüner Rahmen), darunter der Titel (läuft durch, Meldungen gelb),
    /// ganz unten eine dünne Fortschrittslinie (klickbar zum Spulen)
    func drawPlates(_ f: Frame, _ blit: (Canvas, CGFloat, CGFloat, CGFloat) -> Void) {
        let nr = NSRect(x: plateX, y: bounds.height - 34, width: plateW, height: 16)   // wie Worker: Schild 18 pt über der Unterkante
        Pal.green.setFill(); nr.fill()
        Pal.bg.setFill(); nr.insetBy(dx: 2, dy: 2).fill()
        drawPixelText("DJ CLAUDIO", at: NSPoint(x: nr.minX + 6, y: nr.minY + 3), scale: 2, color: Pal.text)
        let cols = Int((plateW - 6) / 2)                                  // so breit wie das Schild, längere Titel laufen durch
        let tr = NSRect(x: plateX, y: bounds.height - 16, width: plateW, height: 14)   // wie Worker-Label: 2 pt über der Unterkante
        Pal.bg.withAlphaComponent(0.75).setFill(); tr.fill(using: .sourceOver)
        var tf = f
        if f.textColor == "G" { tf.textColor = "d" }                     // normaler Titel grau wie der Projektname
        blit(textCanvas(tf, cols: cols), tr.minX + 3, tr.minY + 2, 2)
        if let p = f.progress {                                          // Fortschritt
            let line = seekLine
            Pal.bg.withAlphaComponent(0.75).setFill(); line.fill(using: .sourceOver)
            Pal.green.setFill(); NSRect(x: line.minX, y: line.minY, width: (line.width * CGFloat(min(1, p))).rounded(), height: 2).fill()
            if let m = f.seekMark {                                      // Zielpunkt beim Spulen, nur auf der Linie
                let x = line.minX + (line.width * CGFloat(m - 3) / 37).rounded() - 1
                Pal.text.setFill(); NSRect(x: min(x, line.maxX - 3), y: line.minY, width: 3, height: line.height).fill()
            }
        }
    }

    // Klick = Aktion (der DJ steht fest; wer beim Klicken mehr als 4 pt verrutscht, löst nichts aus)
    override func mouseDown(with e: NSEvent) { downAt = NSEvent.mouseLocation }
    override func mouseUp(with e: NSEvent) {
        defer { downAt = nil }
        let m = NSEvent.mouseLocation
        if let d = downAt, hypot(m.x - d.x, m.y - d.y) >= 4 { return }
        let p = convert(e.locationInWindow, from: nil)
        if coverRect?.contains(p) == true { onCover?(); return }
        onClick?(NSPoint(x: p.x - djShift, y: p.y))
    }
    override func rightMouseDown(with e: NSEvent) { onRightClick?(e) }
}

/// Gewählter Monitor (Datei: Display-ID + Name), sonst der Hauptbildschirm
let screenFile = NSString(string: "~/.claudio_dj/screen").expandingTildeInPath
let collapsedFile = NSString(string: "~/.claudio_dj/collapsed").expandingTildeInPath
func displayID(_ s: NSScreen) -> UInt32 { (s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0 }
func chosenScreen() -> NSScreen {
    let screens = NSScreen.screens
    let v = ((try? String(contentsOfFile: screenFile, encoding: .utf8)) ?? "").components(separatedBy: "\n")
    if let id = UInt32(v[0]), let s = screens.first(where: { displayID($0) == id }) { return s }
    if v.count > 1, let s = screens.first(where: { $0.localizedName == v[1] }) { return s }
    return screens.first ?? NSScreen.main!
}

/// Mittlere Farbe in der Cover-Mitte (für das Platten-Label)
/// Häufigste Farbe des (gepixelten, posterisierten) Covers fürs Plattenlabel. Fast schwarze Pixel zählen nicht,
/// sonst verschwindet das Label auf der schwarzen Platte; ist alles dunkel, wird die häufigste Farbe aufgehellt.
func dominantColor(_ img: CGImage) -> NSColor? {
    guard let d = img.dataProvider?.data, let b = CFDataGetBytePtr(d) else { return nil }
    var count: [UInt32: Int] = [:], all: [UInt32: Int] = [:]
    for y in 0..<img.height { for x in 0..<img.width {
        let i = y * img.bytesPerRow + x * 4
        let r = UInt32(b[i]), g = UInt32(b[i + 1]), bl = UInt32(b[i + 2])
        let k = r << 16 | g << 8 | bl
        all[k, default: 0] += 1
        if max(r, g, bl) >= 60 { count[k, default: 0] += 1 }
    } }
    let dark = count.isEmpty
    guard let k = (dark ? all : count).max(by: { $0.value != $1.value ? $0.value < $1.value : $0.key < $1.key })?.key else { return nil }
    let c = NSColor(srgbRed: CGFloat(k >> 16 & 255) / 255, green: CGFloat(k >> 8 & 255) / 255, blue: CGFloat(k & 255) / 255, alpha: 1)
    return dark ? c.blended(withFraction: 0.35, of: .white) : c
}

// MARK: - Leiste (Knöpfe + Tooltip wie bei Claudio Worker, Rand Spotify-grün)

func textWidth(_ s: String, _ sc: CGFloat) -> CGFloat {
    let n = CGFloat(normalize(s).count)
    return n == 0 ? 0 : n * 4 * sc - sc
}
func truncate(_ s: String, _ n: Int) -> String {
    let s = normalize(s)
    return s.count <= n ? s : String(s.prefix(n - 1)) + "."
}
func drawPixelText(_ s: String, at p: NSPoint, scale sc: CGFloat, color: NSColor) {
    color.setFill()
    var x = p.x
    for ch in normalize(s) {
        let g = glyphs[ch] ?? glyphs[" "]!
        for (j, row) in g.enumerated() {
            for (i, b) in row.enumerated() where b == "#" {
                NSRect(x: x + CGFloat(i) * sc, y: p.y + CGFloat(j) * sc, width: sc, height: sc).fill(using: .sourceOver)
            }
        }
        x += 4 * sc
    }
}

final class TooltipView: NSView {
    var text = "" { didSet { needsDisplay = true } }
    override var isFlipped: Bool { true }
    override func draw(_ r: NSRect) {
        let b = bounds
        Pal.text.setFill(); b.fill(using: .copy)
        Pal.bg.setFill(); b.insetBy(dx: 2, dy: 2).fill(using: .copy)
        NSColor.clear.setFill()
        for p in [NSPoint(x: 0, y: 0), NSPoint(x: b.width - 2, y: 0), NSPoint(x: 0, y: b.height - 2), NSPoint(x: b.width - 2, y: b.height - 2)] {
            NSRect(origin: p, size: NSSize(width: 2, height: 2)).fill(using: .copy)
        }
        drawPixelText(text, at: NSPoint(x: 8, y: 5), scale: 2, color: Pal.text)
    }
}

final class Tooltip {
    static let shared = Tooltip()
    let view = TooltipView(frame: .zero)
    var panel: NSPanel?
    var timer: Timer?, watch: Timer?
    var lastShown = Date.distantPast
    weak var owner: PixelButton?

    func schedule(_ b: PixelButton) {
        timer?.invalidate()
        owner = b
        let delay = Date().timeIntervalSince(lastShown) < 0.8 ? 0.1 : 0.5     // Nachbar-Buttons: schneller
        timer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self, weak b] _ in
            guard let self = self, let b = b, self.owner === b, b.window?.isVisible == true, let t = b.tip?() else { return }
            self.show(t, over: b)
        }
    }
    func show(_ t: String, over b: PixelButton) {
        guard let win = b.window else { return }
        let w = (textWidth(t, 2) + 16).rounded(), h: CGFloat = 20
        let r = win.convertToScreen(b.convert(b.bounds, to: nil))
        let vf = (win.screen ?? NSScreen.main!).visibleFrame
        let x = max(vf.minX + 4, min((r.midX - w / 2).rounded(), vf.maxX - w - 4))
        var y = (r.maxY + 6).rounded()
        if y + h > vf.maxY { y = (r.minY - 6 - h).rounded() }
        if panel == nil {
            let p = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = false
            p.ignoresMouseEvents = true
            p.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
            p.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
            p.contentView = view
            panel = p
        }
        view.text = t
        panel!.setFrame(NSRect(x: x, y: y, width: w, height: h), display: true)
        view.frame = NSRect(x: 0, y: 0, width: w, height: h)
        panel!.orderFrontRegardless()
        lastShown = Date()
        // verschwindet, wenn der Button weg ist oder die Maus ihn verlassen hat (ohne mouseExited)
        watch?.invalidate()
        watch = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            guard let o = self.owner, let ow = o.window, ow.isVisible,
                  ow.convertToScreen(o.convert(o.bounds, to: nil)).contains(NSEvent.mouseLocation) else { self.hide(); return }
            if let t = o.tip?(), t != self.view.text { self.show(t, over: o) }   // Zustand geändert (z.B. AN/AUS)
        }
    }
    func hide() {
        timer?.invalidate(); timer = nil
        watch?.invalidate(); watch = nil
        if panel?.isVisible == true { lastShown = Date() }
        panel?.orderOut(nil)
    }
}

/// Eckiger Retro-Button
final class PixelButton: NSView {
    let title: String
    var icon: [String]? { didSet { needsDisplay = true } }
    let sc: CGFloat
    var accent: NSColor { didSet { needsDisplay = true } }
    var action: () -> Void
    var pressed = false { didSet { needsDisplay = true } }
    var filled = false { didSet { needsDisplay = true } }   // z.B. rotes "SICHER?"
    var tip: (() -> String)?                                // Pixel-Tooltip beim Drüberfahren
    var tracking: NSTrackingArea?

    init(_ title: String, icon: [String]? = nil, scale: CGFloat = 2, accent: NSColor = Pal.green,
         size: NSSize? = nil, action: @escaping () -> Void) {
        self.title = title; self.icon = icon; self.sc = scale; self.accent = accent; self.action = action
        let w = icon.map { CGFloat($0[0].count) * scale + 4 } ?? textWidth(title, scale) + 16
        super.init(frame: NSRect(origin: .zero, size: size ?? NSSize(width: w, height: 5 * scale + 10)))
    }
    required init?(coder: NSCoder) { fatalError() }
    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func draw(_ r: NSRect) {
        let b = bounds
        accent.setFill(); b.fill(using: .sourceOver)
        (pressed || filled ? accent : Pal.bg2).setFill(); b.insetBy(dx: 2, dy: 2).fill(using: .sourceOver)
        if !pressed {   // 3D-Kante unten
            Pal.bg.setFill(); NSRect(x: 2, y: b.height - 4, width: b.width - 4, height: 2).fill(using: .sourceOver)
        }
        NSColor.clear.setFill()   // Pixel-Ecken
        for p in [NSPoint(x: 0, y: 0), NSPoint(x: b.width - 2, y: 0), NSPoint(x: 0, y: b.height - 2),
                  NSPoint(x: b.width - 2, y: b.height - 2)] {
            NSRect(origin: p, size: NSSize(width: 2, height: 2)).fill(using: .copy)
        }
        if let icon = icon {
            let iw = CGFloat(icon[0].count) * sc, ih = CGFloat(icon.count) * sc
            let ox = (b.width - iw) / 2, oy = (b.height - ih) / 2 - 1 + (pressed ? 1 : 0)
            (pressed ? Pal.bg : Pal.text).setFill()
            for (j, row) in icon.enumerated() {
                for (i, ch) in row.enumerated() where ch != "." {
                    if ch != "#", let col = colors[ch] { col.setFill() } else { (pressed ? Pal.bg : Pal.text).setFill() }
                    NSRect(x: ox + CGFloat(i) * sc, y: oy + CGFloat(j) * sc, width: sc, height: sc).fill(using: .sourceOver)
                }
            }
            return
        }
        let tw = textWidth(title, sc)
        drawPixelText(title, at: NSPoint(x: (b.width - tw) / 2, y: (b.height - 5 * sc) / 2 - 1 + (pressed ? 1 : 0)),
                      scale: sc, color: pressed ? Pal.bg : Pal.text)
    }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let t = tracking { removeTrackingArea(t) }
        let t = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(t); tracking = t
    }
    override func mouseEntered(with e: NSEvent) { if tip != nil { Tooltip.shared.schedule(self) } }
    override func mouseExited(with e: NSEvent) { Tooltip.shared.hide() }
    override func mouseDown(with e: NSEvent) { Tooltip.shared.hide(); pressed = true }
    override func mouseDragged(with e: NSEvent) { pressed = bounds.contains(convert(e.locationInWindow, from: nil)) }
    override func mouseUp(with e: NSEvent) {
        let inside = bounds.contains(convert(e.locationInWindow, from: nil))
        pressed = false
        if inside { action() }
    }
}


// MARK: - Spotify

let spotifyID = "com.spotify.client"
let stateDir = NSString(string: "~/.claudio_dj").expandingTildeInPath
let pidFile = stateDir + "/pid"

/// Läuft Claudio Worker im Dock-Streifen-Modus auf diesem Bildschirm? Dann: Rahmen seiner Leiste (dort kommen die DJ-Knöpfe daneben)
let workerConfig = NSString(string: "~/.claudio_worker/config").expandingTildeInPath
let workerCollapsed = NSString(string: "~/.claudio_worker/collapsed").expandingTildeInPath
/// Läuft Claudio Worker auf diesem Bildschirm? Dann sein Rand-Modus (edge) und die Breite seiner rechten Leiste
func workerOn(_ sc: NSScreen) -> (edge: String, width: CGFloat)? {
    guard NSWorkspace.shared.runningApplications.contains(where: { $0.executableURL?.lastPathComponent == "ClaudioWorker" }) else { return nil }
    var cfg: [String: String] = [:]
    for l in ((try? String(contentsOfFile: workerConfig, encoding: .utf8)) ?? "").split(separator: "\n") {
        let kv = l.split(separator: "=", maxSplits: 1).map(String.init)
        if kv.count == 2 { cfg[kv[0]] = kv[1] }
    }
    let screens = NSScreen.screens
    let ws = cfg["display"].flatMap { UInt32($0) }.flatMap { id in screens.first { displayID($0) == id } }
        ?? cfg["name"].flatMap { n in screens.first { $0.localizedName == n } } ?? screens.first
    guard let w = ws, displayID(w) == displayID(sc) else { return nil }
    let width: CGFloat = FileManager.default.fileExists(atPath: workerCollapsed) ? 26 : 112 + 4 + 7 * 26 + 6 * 2
    return (cfg["edge"] ?? "bottom", width)
}

func workerStripBar(on sc: NSScreen) -> NSRect? {
    guard NSWorkspace.shared.runningApplications.contains(where: { $0.executableURL?.lastPathComponent == "ClaudioWorker" }) else { return nil }
    var cfg: [String: String] = [:]
    for l in ((try? String(contentsOfFile: workerConfig, encoding: .utf8)) ?? "").split(separator: "\n") {
        let kv = l.split(separator: "=", maxSplits: 1).map(String.init)
        if kv.count == 2 { cfg[kv[0]] = kv[1] }
    }
    guard cfg["edge"] == "strip" else { return nil }
    // Bildschirm des Workers (wie dort: Display-ID, dann Name, sonst Hauptbildschirm)
    let screens = NSScreen.screens
    let ws = cfg["display"].flatMap { UInt32($0) }.flatMap { id in screens.first { displayID($0) == id } }
        ?? cfg["name"].flatMap { n in screens.first { $0.localizedName == n } } ?? screens.first
    guard let w = ws, displayID(w) == displayID(sc) else { return nil }
    let strip = sc.visibleFrame.minY - sc.frame.minY
    guard strip >= btnSize.height + 4 else { return nil }                 // kein Dock unten → Worker nutzt den Streifen nicht
    let width: CGFloat = FileManager.default.fileExists(atPath: workerCollapsed) ? 26 : 112 + 4 + 7 * 26 + 6 * 2
    // wie im Worker: reicht der Streifen für zwei Reihen, steht seine Leiste oben (DJ-Knöpfe darunter), sonst mittig
    let two = strip >= 2 * btnSize.height + 6 + 4
    let y = two ? sc.frame.minY + floor((strip - (2 * btnSize.height + 6)) / 2) + btnSize.height + 6
                : sc.frame.minY + floor((strip - btnSize.height) / 2)
    return NSRect(x: sc.visibleFrame.maxX - 12 - width, y: y, width: width, height: btnSize.height)
}

// MARK: - Einstellungen (Dateien in ~/.claudio_dj)

let hiddenFile = NSString(string: "~/.claudio_dj/hidden").expandingTildeInPath     // Auge: DJ ausgeblendet
let hposFile = NSString(string: "~/.claudio_dj/hpos").expandingTildeInPath         // left | center | right
let barModeFile = NSString(string: "~/.claudio_dj/barmode").expandingTildeInPath   // auto | dj | strip | edge
let styleFile = NSString(string: "~/.claudio_dj/style").expandingTildeInPath       // classic | worker
let autoHideFile = NSString(string: "~/.claudio_dj/autohide").expandingTildeInPath  // on | off: bei Pause nach 8 s ausblenden
let pauseHide = 8.0                                                                 // Sekunden bis zum Ausblenden ohne Musik
let playingFile = NSString(string: "~/.claudio_dj/playing").expandingTildeInPath   // für den Worker: Musik läuft (alle 2 s erneuert)
let stripFlagFile = NSString(string: "~/.claudio_dj/strip")                        // für den Worker: DJ-Knöpfe liegen unter seiner Leiste
    .expandingTildeInPath
func readSetting(_ f: String, _ def: String) -> String {
    (try? String(contentsOfFile: f, encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? def
}
func writeSetting(_ f: String, _ v: String) { try? v.write(toFile: f, atomically: true, encoding: .utf8) }
func djHidden() -> Bool { FileManager.default.fileExists(atPath: hiddenFile) }

/// ?-Popup im Pixel-Stil: Überschriften, Auswahlzeilen (Quadrat grün = gewählt), SCHLIESSEN
final class OptionsView: NSView {
    enum Row { case header(String), option(String, String?, Bool, () -> Void), gap }
    var rows: [Row] = [] { didSet { layoutRows() } }
    var onClose: () -> Void = {}
    private var hits: [(NSRect, () -> Void)] = []
    static let width: CGFloat = 300
    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    func layoutRows() {
        var y: CGFloat = 46
        hits = []
        for r in rows {
            switch r {
            case .header: y += 22
            case .gap: y += 8
            case .option(_, let sub, _, let a):
                let h: CGFloat = sub == nil ? 18 : 30
                hits.append((NSRect(x: 8, y: y - 3, width: OptionsView.width - 16, height: h), a))
                y += h
            }
        }
        let close = NSRect(x: (OptionsView.width - 110) / 2, y: y + 8, width: 110, height: 22)
        hits.append((close, { [weak self] in self?.onClose() }))
        frame.size = NSSize(width: OptionsView.width, height: y + 42)
        needsDisplay = true
    }

    override func draw(_ r: NSRect) {
        let b = bounds
        Pal.green.setFill(); b.fill(using: .copy)
        Pal.bg.setFill(); b.insetBy(dx: 3, dy: 3).fill(using: .copy)
        Pal.bg2.setFill(); NSRect(x: 3, y: 3, width: b.width - 6, height: 2).fill(using: .copy)
        NSColor.clear.setFill()
        for p in [NSPoint(x: 0, y: 0), NSPoint(x: b.width - 3, y: 0), NSPoint(x: 0, y: b.height - 3), NSPoint(x: b.width - 3, y: b.height - 3)] {
            NSRect(origin: p, size: NSSize(width: 3, height: 3)).fill(using: .copy)
        }
        drawPixelText("CLAUDIO DJ", at: NSPoint(x: 16, y: 14), scale: 3, color: Pal.green)
        drawPixelText("EINSTELLUNGEN", at: NSPoint(x: 16, y: 32), scale: 2, color: Pal.dim)
        var y: CGFloat = 46
        for r in rows {
            switch r {
            case .header(let t):
                drawPixelText(t, at: NSPoint(x: 16, y: y + 8), scale: 2, color: Pal.green); y += 22
            case .gap: y += 8
            case .option(let t, let sub, let on, _):
                (on ? Pal.green : Pal.bg2).setFill(); NSRect(x: 18, y: y + 1, width: 8, height: 8).fill()
                drawPixelText(truncate(t, 30), at: NSPoint(x: 34, y: y), scale: 2, color: on ? Pal.text : Pal.dim)
                if let s = sub { drawPixelText(truncate(s, 40), at: NSPoint(x: 34, y: y + 14), scale: 1.5, color: Pal.dim) }
                y += sub == nil ? 18 : 30
            }
        }
        let c = hits.last!.0
        Pal.green.setFill(); c.fill()
        Pal.bg2.setFill(); c.insetBy(dx: 2, dy: 2).fill()
        drawPixelText("SCHLIESSEN", at: NSPoint(x: c.midX - textWidth("SCHLIESSEN", 2) / 2, y: c.minY + 6), scale: 2, color: Pal.text)
    }
    override func mouseDown(with e: NSEvent) {
        let p = convert(e.locationInWindow, from: nil)
        hits.first { $0.0.contains(p) }?.1()
    }
}

/// Fläche für die Knöpfe: nur die Knöpfe selbst fangen Klicks
final class BarHost: NSView {
    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? {
        let p = convert(point, from: superview)
        return subviews.first { !$0.isHidden && $0.frame.contains(p) }
    }
}

func spotifyRunning() -> Bool {
    !NSRunningApplication.runningApplications(withBundleIdentifier: spotifyID).isEmpty
}

let scriptQueue = DispatchQueue(label: "claudio.dj.applescript")
/// AppleScript im Hintergrund ausführen; Ergebnis (Text, Fehlernummer) auf dem Main-Thread.
/// Wichtig: nur aufrufen, wenn Spotify läuft – sonst startet "tell application" Spotify.
func runScript(_ src: String, _ done: @escaping (String?, Int?) -> Void) {
    scriptQueue.async {
        var err: NSDictionary?
        let out = NSAppleScript(source: src)?.executeAndReturnError(&err)
        let code = err?[NSAppleScript.errorNumber] as? Int
        let text = out?.stringValue
        DispatchQueue.main.async { done(text, code) }
    }
}

let statusScript = """
tell application "Spotify"
    set s to player state as string
    if s is "stopped" then return s
    set t to current track
    return s & linefeed & (artist of t) & linefeed & (name of t) & linefeed & (id of t) & linefeed & ((duration of t) as string) & linefeed & ((player position) as string)
end tell
"""

// MARK: - Controller

final class DJ: NSObject, NSApplicationDelegate {
    let demo: Bool
    var panel: NSPanel!
    var view: DJView!
    var phase: Phase = .paused
    var visible = false
    var artist = "", title = "", trackID = "", isAd = false
    var duration: Double = 0, position: Double = 0, posAt = CACurrentMediaTime()
    var hideWork: DispatchWorkItem?
    var hideAt = 0.0
    var message: (text: String, until: Double)?
    var lockUntil: Double = 0
    var lastText = "", textSince = CACurrentMediaTime()
    var lastKey = ""
    var hoverSince: Double?
    var autoHide = readSetting(autoHideFile, "on") != "off"
    var style = readSetting(styleFile, "worker") == "classic" ? 0 : 1     // Standard (auch bei leerer/ungültiger Datei): wie Worker
    var move = 0, moveStart = 0.0, nextMoveAt = 0.0, recentMoves: [Int] = [], scratchStart: Double?   // Einlagen
    var seekHover: Double?
    var seekAt = 0.0                                             // letztes Spulen (kurz kein Positions-Abgleich, sonst springt der Balken zurück)
    let size = NSSize(width: CGFloat(W + OX) * S, height: CGFloat(H) * S)
    var barPanel: NSPanel!
    let barHost = BarHost(frame: .zero)
    var placeKey = ""
    var btnPrev: PixelButton!, btnPlay: PixelButton!, btnNext: PixelButton!, btnEye: PixelButton!, btnHelp: PixelButton!, btnFold: PixelButton!
    var popup: NSPanel?, popupMonitors: [Any] = []
    var recordStart: Double?
    var hp = 0.0, spinPos = 0.0, lastTick = CACurrentMediaTime()   // Kopfhörer-Fortschritt (0 Hals … 1 auf), Teller-Phase
    var tint = hex(0xD97757)
    // Cover
    var cover: CGImage?, oldCover: CGImage?, coverAt = 0.0, sleeve = false
    var coverFor = ""
    var coverCache: [String: CGImage] = [:]

    init(demo: Bool) { self.demo = demo }
    var now: Double { CACurrentMediaTime() }

    func applicationDidFinishLaunching(_ n: Notification) {
        panel = NSPanel(contentRect: NSRect(origin: .zero, size: size),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.becomesKeyOnlyIfNeeded = true
        view = DJView(frame: NSRect(origin: .zero, size: size))
        view.onClick = { [weak self] p in self?.click(p) }
        view.onCover = { [weak self] in self?.openSpotify() }
        view.onRightClick = { [weak self] e in self?.showMenu(e) }
        panel.contentView = view
        btnPrev = PixelButton("", icon: prevIcon, size: btnSize) { [weak self] in self?.control("previous track", label: "ZURUECK") }
        btnPlay = PixelButton("", icon: playIcon, size: btnSize) { [weak self] in self?.togglePlay() }
        btnNext = PixelButton("", icon: nextIcon, size: btnSize) { [weak self] in self?.control("next track", label: "WEITER") }
        btnEye = PixelButton("", icon: eyeOpenIcon, size: btnSize) { [weak self] in self?.toggleEye() }
        btnHelp = PixelButton("", icon: questionIcon, size: btnSize) { [weak self] in self?.togglePopup() }
        btnFold = PixelButton("", icon: foldIcon, size: btnSize) { [weak self] in self?.toggleFold() }
        btnPrev.tip = { "ZURUECK" }
        btnPlay.tip = { [weak self] in self?.phase == .playing ? "PAUSE" : "PLAY" }
        btnNext.tip = { "WEITER" }
        btnEye.tip = { djHidden() ? "DJ EINBLENDEN" : "DJ AUSBLENDEN" }
        btnHelp.tip = { "EINSTELLUNGEN" }
        btnFold.tip = { FileManager.default.fileExists(atPath: collapsedFile) ? "LEISTE AUFKLAPPEN" : "LEISTE ZUKLAPPEN" }
        barPanel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        barPanel.isOpaque = false; barPanel.backgroundColor = .clear; barPanel.hasShadow = false
        barPanel.level = .statusBar; barPanel.collectionBehavior = panel.collectionBehavior
        barPanel.becomesKeyOnlyIfNeeded = true
        barPanel.contentView = barHost
        [btnPrev, btnPlay, btnNext, btnEye, btnHelp, btnFold].forEach { barHost.addSubview($0!) }
        layoutBar()

        if demo {
            artist = "Claudio DJ"; title = "Demo-Track mit einem extra langen Titel"
            duration = 200; position = 40; posAt = now
            setCover(testCover(0))
            setPlaying()
        } else {
            DistributedNotificationCenter.default().addObserver(
                forName: NSNotification.Name("com.spotify.client.PlaybackStateChanged"), object: nil, queue: .main
            ) { [weak self] n in self?.handle(n.userInfo ?? [:]) }
            NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main
            ) { [weak self] n in
                let app = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                if app?.bundleIdentifier == spotifyID { self?.syncPos(); self?.phase = .paused; self?.hide(); self?.syncBar() }
            }
            NSWorkspace.shared.notificationCenter.addObserver(
                forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main
            ) { [weak self] n in
                let app = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                if app?.bundleIdentifier == spotifyID { self?.syncBar() }
            }
            queryStatus()                                    // läuft Spotify schon?
            Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
                guard let self = self, self.visible, self.phase == .playing else { return }
                self.queryStatus()                           // Position abgleichen (z.B. nach Spulen)
            }
        }
        for name in [NSApplication.didChangeScreenParametersNotification] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.layoutBar(); self?.reposition() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.reposition()
            if self?.demo == false { self?.queryStatus() }
        }
        Timer.scheduledTimer(withTimeInterval: 1.0 / 20, repeats: true) { [weak self] _ in self?.tick() }
        syncBar()                                            // DJ versteckt + Spotify offen: Leiste gleich zeigen
        // Den Claudios sagen, dass Musik läuft (sie nicken in der Pause mit); Datei veraltet nach Absturz von selbst
        Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.signalPlaying() }
    }

    func signalPlaying() {
        if phase == .playing && !isAd { writeSetting(playingFile, "1") }
        else { try? FileManager.default.removeItem(atPath: playingFile) }
    }

    func applicationWillTerminate(_ n: Notification) {
        try? FileManager.default.removeItem(atPath: stripFlagFile)          // Worker-Leiste wieder mittig
        try? FileManager.default.removeItem(atPath: playingFile)            // Claudios hören auf zu nicken
        if (try? String(contentsOfFile: pidFile, encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines) == String(getpid()) {
            try? FileManager.default.removeItem(atPath: pidFile)
        }
    }

    // MARK: Spotify-Zustand

    func handle(_ u: [AnyHashable: Any]) {
        var changed = false
        let oldID = trackID
        if let id = u["Track ID"] as? String { changed = id != trackID; trackID = id; isAd = id.hasPrefix("spotify:ad:") }
        if changed && !oldID.isEmpty && visible && !isAd { startRecord() }
        if let s = u["Name"] as? String { title = s }
        if let s = u["Artist"] as? String { artist = s }
        if let d = u["Duration"] as? NSNumber { duration = d.doubleValue / 1000 }          // kommt in Millisekunden
        if let p = u["Playback Position"] as? NSNumber, now - seekAt > 1.5 { position = p.doubleValue; posAt = now }   // in Sekunden; kurz nach dem Spulen nicht zurückspringen
        if changed || !sleeve && !isAd && coverFor != trackID { trackChanged() }
        switch u["Player State"] as? String ?? "" {
        case "Playing": setPlaying()
        case "Paused": setPaused(keep: pauseHide)
        default: syncPos(); phase = .paused; scheduleHide(after: pauseHide)                 // Stopped
        }
    }

    func queryStatus() {
        guard spotifyRunning() else { return }
        runScript(statusScript) { [weak self] out, code in
            guard let self = self else { return }
            if code == -1743 { self.say("SPOTIFY-ZUGRIFF ERLAUBEN", for: 5); return }
            guard let out = out else { return }
            let p = out.components(separatedBy: "\n")
            if p.first == "stopped" || p.count < 6 { if self.visible { self.syncPos(); self.phase = .paused; self.scheduleHide(after: pauseHide) }; return }
            let changed = p[3] != self.trackID
            if changed && !self.trackID.isEmpty && self.visible && !p[3].hasPrefix("spotify:ad:") { self.startRecord() }
            self.artist = p[1]; self.title = p[2]; self.trackID = p[3]; self.isAd = p[3].hasPrefix("spotify:ad:")
            if changed || !self.sleeve && !self.isAd && self.coverFor != self.trackID { self.trackChanged() }
            self.duration = (Double(p[4]) ?? 0) / 1000
            if self.now - self.seekAt > 1.5 { self.position = Double(p[5].replacingOccurrences(of: ",", with: ".")) ?? self.position   // Komma je nach Sprache
                self.posAt = self.now }
            if p[0] == "playing" { self.setPlaying() } else if self.visible { self.setPaused(keep: pauseHide) }
        }
    }

    // MARK: Cover

    /// Neuer Song: Cover holen (aus dem Cache oder über Spotifys Bild-URL)
    func trackChanged() {
        move = 0; nextMoveAt = now + Double.random(in: 8...12)          // neuer Song: erste Einlage nach 8–12 s
        let id = trackID
        coverFor = id
        if isAd { sleeve = false; return }                               // Werbung: keine Hülle
        if let c = coverCache[id] { setCover(c); return }
        sleeve = true                                                    // leere Hülle, damit die Platte rauskommen kann
        tint = hex(0xC9CED6)                                             // neutrales Label, bis das Cover da ist
        guard !demo, spotifyRunning() else { setCover(nil); return }
        // altes Cover höchstens 1 s stehen lassen, dann leere Hülle bis das neue da ist
        let old = cover
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            guard let self = self, self.coverFor == id, self.cover === old, old != nil else { return }
            self.setCover(nil)
        }
        loadCover(id, retry: true)
    }

    func loadCover(_ id: String, retry: Bool) {
        guard spotifyRunning() else { return }
        // ID mitliefern: sonst landet beim schnellen Skippen das Cover des nächsten Songs unter der falschen ID
        runScript("tell application \"Spotify\" to return (id of current track) & linefeed & (artwork url of current track)") { [weak self] out, code in
            guard let self = self, self.coverFor == id else { return }   // inzwischen anderer Song
            if code == -1743 { self.sleeve = false; return }               // keine Erlaubnis: Hülle weglassen
            let p = (out ?? "").components(separatedBy: "\n")
            if p.first != id {                                              // Spotify ist schon weiter: gleich nochmal
                if retry { DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.loadCover(id, retry: false) } }
                return
            }
            guard p.count >= 2, let url = URL(string: p[1]), url.scheme == "https" else { self.setCover(nil); return }   // lokale Datei o.ä.
            URLSession.shared.dataTask(with: URLRequest(url: url, timeoutInterval: 5)) { data, _, _ in
                let img = data.flatMap { NSBitmapImageRep(data: $0)?.cgImage }.flatMap(pixelate)
                DispatchQueue.main.async {
                    guard self.coverFor == id else { return }
                    if let img = img {
                        if self.coverCache.count > 40 { self.coverCache.removeAll() }
                        self.coverCache[id] = img
                        self.setCover(img)
                    } else {
                        self.setCover(nil)                                  // Ladefehler: leere Hülle, einmal neu versuchen
                        if retry { DispatchQueue.main.asyncAfter(deadline: .now() + 3) { self.loadCover(id, retry: false) } }
                    }
                }
            }.resume()
        }
    }

    /// Neuer Song: Claudio holt die Platte aus der Hülle und legt sie auf.
    /// Skip, während er unterwegs ist: weiterlaufen lassen (sonst teleportiert er), Label-Farbe passt sich an.
    func startRecord() {
        if let rs = recordStart, now - rs >= recPull, now - rs < recTotal { return }   // Platte schon in der Hand: nicht neu anfangen
        recordStart = now
    }

    func setCover(_ c: CGImage?) {
        if let c = c, let t = dominantColor(c) { tint = t }
        let wasShown = sleeve && visible
        sleeve = true
        if c === cover { return }
        oldCover = wasShown ? cover : nil
        cover = c
        coverAt = wasShown ? now : 0                                     // unsichtbar: ohne Überblendung
    }

    func syncPos() {
        if phase == .playing { position += now - posAt }
        posAt = now
    }

    func setPlaying() {
        hideWork?.cancel(); hideWork = nil
        if phase != .playing { posAt = now }
        phase = .playing
        show()
    }

    /// Pause-Pose zeigen, nach `keep` Sekunden ausblenden (Pause nur beim Song-Wechsel → kein Flackern)
    func setPaused(keep: Double) {
        syncPos()
        phase = .paused
        // nie verkürzen: nach Pause-Klick (8 s) überschreibt Spotifys Pause-Meldung (3 s) nichts
        if visible { scheduleHide(after: max(keep, hideWork != nil ? hideAt - now : 0)) }
    }

    func scheduleHide(after s: Double) {
        hideWork?.cancel()
        guard autoHide else { hideWork = nil; return }                   // Einstellung: bei Pause sichtbar bleiben
        hideAt = now + s
        let w = DispatchWorkItem { [weak self] in
            guard let self = self, self.phase == .paused else { return }
            if self.hoverSince != nil { self.scheduleHide(after: 1); return }    // Maus drauf: noch nicht weg
            self.hide()
        }
        hideWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + s, execute: w)
    }

    // MARK: Bedienung

    func click(_ p: NSPoint) {
        guard now >= lockUntil else { return }                 // Doppelklick-Schutz
        lockUntil = now + 0.4
        if let fr = seekFraction(p) { seek(fr); return }       // Klick auf den Fortschrittsbalken = spulen
        togglePlay(locked: true)
    }

    /// Stelle im Song (0…1) unter dem Punkt (DJ-Koordinaten), nil = nicht über dem Balken / kein Spulen möglich
    func seekFraction(_ p: NSPoint) -> Double? {
        guard duration > 0, !isAd else { return nil }
        if style == 1 {                                                  // dünne Linie unter dem Titel (etwas grössere Klickfläche)
            guard NSRect(x: seekLine.minX - 3, y: seekLine.minY - 2, width: seekLine.width + 6, height: 6).contains(p) else { return nil }
            return min(1, max(0, Double((p.x - seekLine.minX) / seekLine.width)))
        }
        guard NSRect(x: 2 * S, y: 33.5 * S, width: 40 * S, height: 2.5 * S).contains(p) else { return nil }
        return min(1, max(0, Double(p.x / S - 3) / 38))
    }
    /// Zielzeit in ganzen Sekunden (nie ganz ans Ende, sonst springt Spotify zum nächsten Song)
    func seekTarget(_ fr: Double) -> Int { max(0, min(Int(duration) - 1, Int((fr * duration).rounded()))) }

    func seek(_ fr: Double) {
        let target = seekTarget(fr)
        position = Double(target); posAt = now; seekAt = now   // Balken springt sofort
        if demo { return }
        guard spotifyRunning() else { say("SPOTIFY IST ZU", for: 2); return }
        runScript("tell application \"Spotify\" to set player position to \(target)") { [weak self] _, code in
            if code == -1743 { self?.say("SPOTIFY-ZUGRIFF ERLAUBEN", for: 5) }
        }
    }

    func clock(_ t: Double) -> String { let s = max(0, Int(t)); return "\(s / 60):" + String(format: "%02d", s % 60) }

    func togglePlay(locked: Bool = false) {
        if !locked { guard now >= lockUntil else { return }; lockUntil = now + 0.4 }
        // Play/Pause: sofort umschalten (optimistisch), Spotify bestätigt per Meldung
        if phase == .playing { setPaused(keep: pauseHide) } else { setPlaying() }
        control("playpause", label: nil)
    }

    func control(_ cmd: String, label: String?) {
        if let l = label { say(l, for: 1.2) }
        if demo {
            if label != nil {
                position = 0; posAt = now; title = cmd == "next track" ? "Naechster Demo-Song" : "Voriger Demo-Song"
                setCover(testCover(cmd == "next track" ? 1 : 2))
                if visible { startRecord() }
            }
            return
        }
        guard spotifyRunning() else { say("SPOTIFY IST ZU", for: 2); return }
        runScript("tell application \"Spotify\" to \(cmd)") { [weak self] _, code in
            if code == -1743 { self?.say("SPOTIFY-ZUGRIFF ERLAUBEN", for: 5) }
        }
    }

    func say(_ s: String, for d: Double) { message = (s, now + d) }

    // MARK: Leiste

    /// Von links nach rechts: ⏮ ⏯ ⏭ (Monitor) «  – zugeklappt nur noch »
    func layoutBar() {
        let folded = FileManager.default.fileExists(atPath: collapsedFile)
        var list: [PixelButton] = folded ? [btnFold] : [btnPrev, btnPlay, btnNext, btnEye, btnHelp, btnFold]
        if list.isEmpty { list = [btnFold] }
        var x: CGFloat = 0
        for b in [btnPrev, btnPlay, btnNext, btnEye, btnHelp, btnFold] { b!.isHidden = !list.contains { $0 === b } }
        btnEye.icon = djHidden() ? eyeClosedIcon : eyeOpenIcon
        btnEye.filled = djHidden()                                       // versteckt: Knopf grün gefüllt als Hinweis
        for b in list { b.frame.origin = NSPoint(x: x, y: 0); x += btnSize.width + 2 }
        btnFold.icon = folded ? foldIcon : unfoldIcon                    // offen: »  zu: «
        placeKey = ""                                                    // Breite geändert → neu platzieren
        reposition()
    }
    var barWidth: CGFloat { CGFloat(barHost.subviews.filter { !$0.isHidden }.count) * (btnSize.width + 2) - 2 }

    func toggleFold() {
        Tooltip.shared.hide()
        if FileManager.default.fileExists(atPath: collapsedFile) { try? FileManager.default.removeItem(atPath: collapsedFile) }
        else { try? "1".write(toFile: collapsedFile, atomically: true, encoding: .utf8) }
        layoutBar()
    }

    // MARK: Auge (DJ ausblenden, Leiste bleibt)

    func toggleEye() {
        closePopup(); Tooltip.shared.hide()
        if djHidden() { try? FileManager.default.removeItem(atPath: hiddenFile) } else { writeSetting(hiddenFile, "1") }
        layoutBar()
        if visible { if djHidden() { hideDJ() } else { showDJ() } }
        syncBar()
    }

    // MARK: ?-Popup (Platzierung)

    func togglePopup() { if popup != nil { closePopup() } else { showPopup() } }

    func closePopup() {
        popup?.orderOut(nil); popup = nil
        popupMonitors.forEach { NSEvent.removeMonitor($0) }; popupMonitors = []
    }

    func showPopup() {
        closePopup(); Tooltip.shared.hide()
        let v = OptionsView(frame: .zero)
        var rows: [OptionsView.Row] = []
        let screens = NSScreen.screens
        if screens.count > 1 {
            rows.append(.header("MONITOR"))
            let cur = displayID(chosenScreen())
            for sc in screens {
                rows.append(.option(sc.localizedName.uppercased(), nil, displayID(sc) == cur, { [weak self] in
                    writeSetting(screenFile, "\(displayID(sc))\n\(sc.localizedName)"); self?.settingChanged() }))
            }
            rows.append(.gap)
        }
        rows.append(.header("POSITION"))
        let hpos = readSetting(hposFile, "center")
        for (k, t) in [("left", "LINKS"), ("center", "MITTE"), ("right", "RECHTS")] {
            rows.append(.option(t, nil, hpos == k, { [weak self] in writeSetting(hposFile, k); self?.settingChanged() }))
        }
        rows.append(.gap)
        rows.append(.header("KNOEPFE"))
        let mode = readSetting(barModeFile, "auto")
        let hasStrip = chosenScreen().visibleFrame.minY - chosenScreen().frame.minY >= btnSize.height + 4
        for (k, t, sub) in [("auto", "AUTOMATISCH", "MIT WORKER: IM DOCK, SONST UNTER DJ"),
                            ("dj", "IMMER UNTER DEM DJ", nil),
                            ("strip", "IM DOCK-STREIFEN", hasStrip ? "UNTEN RECHTS NEBEN DEM DOCK" : "KEIN DOCK UNTEN: UNTER DEM DJ"),
                            ("edge", "IMMER RECHTS AM RAND", "UEBER DEM DOCK, NEBEN DER WORKER-LEISTE")] as [(String, String, String?)] {
            rows.append(.option(t, sub, mode == k, { [weak self] in writeSetting(barModeFile, k); self?.settingChanged() }))
        }
        rows.append(.gap)
        rows.append(.header("OHNE MUSIK"))
        for (on, t, sub) in [(true, "NACH 8 S AUSBLENDEN", "BEI PAUSE VERSCHWINDET DER DJ"),
                             (false, "SICHTBAR BLEIBEN", "BIS SPOTIFY BEENDET WIRD")] {
            rows.append(.option(t, sub, autoHide == on, { [weak self] in
                guard let self = self else { return }
                writeSetting(autoHideFile, on ? "on" : "off"); self.autoHide = on
                if self.phase != .playing && self.visible { self.scheduleHide(after: pauseHide) }   // gilt sofort
                self.settingChanged()
            }))
        }
        rows.append(.gap)
        rows.append(.header("STIL"))
        let st = readSetting(styleFile, "worker") == "classic" ? "classic" : "worker"
        for (k, t, sub) in [("classic", "KLASSISCH", "GROSSES PULT MIT LAUFSCHRIFT"),
                            ("worker", "WIE WORKER", "NAMENSSCHILD UND TITEL DARUNTER")] {
            rows.append(.option(t, sub, st == k, { [weak self] in writeSetting(styleFile, k); self?.style = k == "worker" ? 1 : 0; self?.lastKey = ""; self?.settingChanged() }))
        }
        v.rows = rows
        v.onClose = { [weak self] in self?.closePopup() }
        let bar = barPanel.frame, vf = chosenScreen().visibleFrame
        let top = max(bar.maxY, workerStripBar(on: chosenScreen())?.maxY ?? 0)    // über Worker- und DJ-Leiste
        let x = max(vf.minX + 8, min(bar.maxX - v.frame.width, vf.maxX - v.frame.width - 8))
        let p = NSPanel(contentRect: NSRect(x: x, y: top + 6, width: v.frame.width, height: v.frame.height),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = true
        p.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        p.collectionBehavior = panel.collectionBehavior
        p.contentView = v
        p.orderFrontRegardless()
        popup = p
        // Klick daneben schliesst: in anderen Apps (global) und in eigenen Fenstern ausser Popup und ?-Knopf (lokal)
        if let g = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown], handler: { [weak self] _ in self?.closePopup() }) {
            popupMonitors.append(g)
        }
        if let l = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown], handler: { [weak self] e in
            guard let self = self else { return e }
            let onHelp = e.window === self.barPanel && self.btnHelp.frame.contains(self.barHost.convert(e.locationInWindow, from: nil))
            if e.window !== self.popup && !onHelp { self.closePopup() }
            return e
        }) { popupMonitors.append(l) }
    }

    /// Einstellung geändert: neu platzieren, Popup an neuer Stelle neu aufbauen
    func settingChanged() {
        placeKey = ""
        reposition()
        if popup != nil { DispatchQueue.main.async { self.showPopup() } }
    }

    func showMenu(_ e: NSEvent) {
        let m = NSMenu()
        let info = NSMenuItem(title: displayInfo(), action: nil, keyEquivalent: ""); info.isEnabled = false
        m.addItem(info)
        m.addItem(.separator())
        m.addItem(withTitle: "Spotify öffnen", action: #selector(openSpotify), keyEquivalent: "").target = self
        m.addItem(.separator())
        m.addItem(withTitle: "Claudio DJ beenden", action: #selector(quit), keyEquivalent: "").target = self
        NSMenu.popUpContextMenu(m, with: e, for: view)
    }
    func displayInfo() -> String {
        isAd ? "Werbung" : title.isEmpty ? "Claudio DJ" : artist.isEmpty ? title : "\(artist) – \(title)"
    }
    /// Spotify nach vorne holen (Menü und Klick aufs Cover; nur aktivieren, kein AppleScript)
    @objc func openSpotify() {
        Tooltip.shared.hide()
        // wie ein Klick aufs Dock-Symbol: holt auch ein ins Dock minimiertes Fenster zurück (Reopen)
        NSRunningApplication.runningApplications(withBundleIdentifier: spotifyID).first?.unhide()
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: spotifyID) {
            NSWorkspace.shared.openApplication(at: url, configuration: .init())
        }
    }
    @objc func quit() { NSApp.terminate(nil) }

    // MARK: Fenster

    /// DJ fix unten in der Mitte (über dem Dock). Knöpfe: im Dock-Streifen neben der Worker-Leiste, wenn der Worker
    /// dort steht, sonst zentriert direkt unter dem DJ (der DJ rückt dafür eine Leistenhöhe hoch).
    func placement() -> (dj: NSRect, bar: NSRect) {
        let sc = chosenScreen(), vf = sc.visibleFrame
        let bw = barWidth, djW = CGFloat(W) * S
        // Fenster-x (Hülle links inklusive) je nach Position; der DJ selbst sitzt djShift weiter rechts
        let winX: CGFloat
        switch readSetting(hposFile, "center") {
        case "left": winX = vf.minX + 24
        case "right": winX = vf.maxX - 24 - size.width
        default: winX = (vf.midX - djW / 2).rounded() - djShift
        }
        let djMid = winX + djShift + djW / 2
        let mode = readSetting(barModeFile, "auto")
        let strip = vf.minY - sc.frame.minY
        var inStrip: NSRect? = nil
        if mode != "dj", let wb = workerStripBar(on: sc) {
            let under = wb.minY - btnSize.height - 6                    // Reihe unter der Worker-Leiste, rechtsbündig
            inStrip = under >= sc.frame.minY ? NSRect(x: wb.maxX - bw, y: under, width: bw, height: btnSize.height)
                                             : NSRect(x: wb.minX - 8 - bw, y: wb.minY, width: bw, height: btnSize.height)
        } else if mode == "edge" {
            // rechts am Rand, in einer Reihe links neben der Worker-Leiste
            // Worker im Streifen-Modus ohne Dock-Streifen steht wie "bottom" unten rechts
            let ww = workerOn(sc).map { ["bottom", "dock"].contains($0.edge) || ($0.edge == "strip" && strip < btnSize.height + 4)
                                        ? $0.width + 8 : 0 } ?? 0
            let b = NSRect(x: vf.maxX - 12 - ww - bw, y: vf.minY + edgeGap, width: bw, height: btnSize.height)
            try? FileManager.default.removeItem(atPath: stripFlagFile)       // Knöpfe nicht unter der Worker-Leiste: Worker wieder mittig
            var dj = NSRect(x: winX, y: vf.minY + edgeGap, width: size.width, height: size.height)
            if dj.intersects(b) { dj.origin.y = b.maxY + barGap }            // DJ steht sonst auf den Knöpfen
            return (dj, b)
        } else if mode == "strip" && strip >= btnSize.height + 4 {       // ohne Worker: allein unten rechts im Streifen
            inStrip = NSRect(x: vf.maxX - 12 - bw, y: sc.frame.minY + floor((strip - btnSize.height) / 2), width: bw, height: btnSize.height)
        }
        // Dem Worker sagen, ob unsere Knöpfe unter seiner Leiste liegen (dann rückt er nach oben)
        let underWorker = inStrip != nil && mode != "dj" && workerStripBar(on: sc) != nil
        if underWorker != FileManager.default.fileExists(atPath: stripFlagFile) {
            if underWorker { writeSetting(stripFlagFile, "1") } else { try? FileManager.default.removeItem(atPath: stripFlagFile) }
        }
        if let b = inStrip {
            return (NSRect(x: winX, y: vf.minY + edgeGap, width: size.width, height: size.height), b)
        }
        return (NSRect(x: winX, y: vf.minY + edgeGap + btnSize.height + barGap, width: size.width, height: size.height),
                NSRect(x: (djMid - bw / 2).rounded(), y: vf.minY + edgeGap, width: bw, height: btnSize.height))
    }
    func targetFrame() -> NSRect { placement().dj }

    func reposition() {
        let p = placement()
        panel.setFrame(p.dj, display: true)
        barPanel.setFrame(p.bar, display: true)
        barHost.frame = NSRect(origin: .zero, size: p.bar.size)
    }

    func show() {
        guard !visible else { return }
        visible = true
        hp = phase == .playing ? 1 : 0                                   // beim Einblenden sofort richtig, ohne Übergang
        move = 0; nextMoveAt = now + Double.random(in: 8...12)           // erste Einlage erst 8–12 s nach dem Erscheinen
        lastTick = now
        reposition()
        if !djHidden() { showDJ() }
        syncBar()
    }

    func hide() {
        guard visible else { return }
        visible = false
        hideDJ()
        syncBar()
    }

    /// DJ-Fenster steigt von unten hoch und blendet ein
    func showDJ() {
        let f = placement().dj
        panel.setFrame(f.offsetBy(dx: 0, dy: -24), display: false)
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.35
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().setFrame(f, display: true)
            panel.animator().alphaValue = 1
        }
    }

    func hideDJ() {
        guard panel.isVisible else { return }
        let f = panel.frame
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.35
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().setFrame(f.offsetBy(dx: 0, dy: -24), display: true)
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            guard let self = self, !(self.visible && !djHidden()) else { return }
            self.panel.orderOut(nil)
            self.panel.setFrame(f, display: false)
        })
    }

    /// Leiste: sichtbar, solange der DJ da ist – oder wenn er per Auge versteckt ist und Spotify läuft (zum Zurückholen)
    func syncBar() {
        let want = visible || djHidden() && (demo || spotifyRunning())
        if want && (!barPanel.isVisible || barPanel.alphaValue < 1) {
            reposition()
            if !barPanel.isVisible { barPanel.alphaValue = 0 }
            barPanel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { ctx in ctx.duration = 0.35; barPanel.animator().alphaValue = 1 }
        } else if !want && barPanel.isVisible {
            closePopup()
            NSAnimationContext.runAnimationGroup({ ctx in ctx.duration = 0.35; barPanel.animator().alphaValue = 0 },
                completionHandler: { [weak self] in
                    guard let self = self, !(self.visible || djHidden() && (self.demo || spotifyRunning())) else { return }
                    self.barPanel.orderOut(nil); Tooltip.shared.hide()
                })
        }
    }

    // MARK: Takt

    func currentFrame() -> Frame {
        var f = Frame()
        f.phase = phase
        f.t = now
        if let rs = recordStart { if now - rs < recTotal && sleeve && !isAd { f.recordT = now - rs } else { recordStart = nil } }
        f.tint = tint
        f.stage = Int((hp * 3).rounded())
        f.spin = Int(spinPos) % 4
        if let m = message, m.until > now { f.text = m.text; f.textColor = "Y" }
        else if let fr = seekHover {                            // Maus über dem Balken: Zielzeit zeigen
            f.text = clock(Double(seekTarget(fr))) + (style == 1 ? "/" : " / ") + clock(duration); f.textColor = "Y"   // schmales Schild: kompakt
            f.seekMark = 3 + min(37, Int(fr * 38))
        }
        else {
            message = nil
            f.text = phase == .paused ? "PAUSE" : isAd ? "WERBUNG" : title.isEmpty ? "SPOTIFY" : artist.isEmpty ? title : "\(artist) - \(title)"
        }
        if f.text != lastText { lastText = f.text; textSince = now }
        f.textT = now - textSince
        if duration > 0 && !isAd {
            f.progress = (position + (phase == .playing ? now - posAt : 0)) / duration
        }
        f.sleeve = sleeve && !isAd
        f.cover = cover
        f.coverFade = min(1, (now - coverAt) / 0.25)
        f.oldCover = f.coverFade < 1 ? oldCover : nil
        f.style = style
        f.move = move
        f.moveT = move != 0 ? now - moveStart : -1
        if let s = scratchStart, now - s >= 0, now - s < moveDur + 2.75 { f.extraT = now - s }
        return f
    }

    /// Einlagen planen: nur beim Auflegen (Kopfhörer auf, keine Plattenanimation, DJ sichtbar), nicht solange die Maus drauf ist
    func updateMoves() {
        let ready = phase == .playing && hp >= 1 && recordStart == nil && !djHidden()
        if !ready { move = 0; nextMoveAt = now + Double.random(in: 8...12); return }
        if move != 0 && now - moveStart >= moveDur { move = 0; nextMoveAt = now + Double.random(in: 15...35) }
        guard move == 0, now >= nextMoveAt, hoverSince == nil else { return }
        let pool = (1...7).filter { !recentMoves.contains($0) && ($0 != 6 || sleeve && !isAd) }
        guard let m = pool.randomElement() else { return }
        move = m
        moveStart = ceil(now * 2) / 2                                    // auf dem nächsten Schlag (120 BPM)
        recentMoves = Array((recentMoves + [m]).suffix(2))               // die letzten zwei nicht wiederholen
        if m == 4 { scratchStart = moveStart }
    }

    func tick() {
        // Worker an/aus oder Modus gewechselt → Knöpfe umsetzen (etwa jede Sekunde prüfen)
        if barPanel.isVisible && Int(now * 20) % 20 == 0 {
            let p = placement(), key = "\(p.dj) \(p.bar)"
            if key != placeKey { placeKey = key; reposition() }
        }
        guard visible else { hoverSince = nil; return }
        let dt = min(0.2, now - lastTick); lastTick = now
        let target = phase == .playing ? 1.0 : 0.0                       // Kopfhörer in 0,5 s auf / ab, kehrt mittendrin einfach um
        hp = target > hp ? min(target, hp + dt / 0.5) : max(target, hp - dt / 0.5)
        spinPos += 5 * hp * dt                                           // Teller laufen aus / an
        let mp = view.convert(panel.convertPoint(fromScreen: NSEvent.mouseLocation), from: nil)
        let onBar = barPanel.frame.contains(NSEvent.mouseLocation)            // Maus auf der Leiste hält ihn auch
        let inside = onBar || popup != nil || !djHidden() && panel.frame.contains(NSEvent.mouseLocation) && hitRect.contains(mp.applying(.init(translationX: -djShift, y: 0)))
        if inside { if hoverSince == nil { hoverSince = now } } else { hoverSince = nil }
        seekHover = inside && !onBar ? seekFraction(mp.applying(.init(translationX: -djShift, y: 0))) : nil
        let icon = phase == .playing ? pauseIcon : playIcon
        if btnPlay.icon ?? [] != icon { btnPlay.icon = icon }
        updateMoves()
        let f = currentFrame()
        let k = frameKey(f)
        if k != lastKey { lastKey = k; view.frameData = f; view.needsDisplay = true }
    }
}

// MARK: - Snapshot (alle Posen in ein PNG, zum Prüfen ohne Bildschirm)

func snapshot(_ path: String) {
    let w = CGFloat(W + OX) * S, dh = CGFloat(H) * S, h = dh + barGap + btnSize.height
    let bx = ((w - (6 * (btnSize.width + 2) - 2)) / 2).rounded()                 // Leiste mittig im Bild (sonst ragt sie ins Nachbarbild)
    let bar: [PixelButton] = [prevIcon, pauseIcon, nextIcon, eyeOpenIcon, questionIcon, unfoldIcon].enumerated().map { i, ic in
        let b = PixelButton("", icon: ic, size: btnSize) {}
        b.frame.origin = NSPoint(x: (bx + CGFloat(i) * (btnSize.width + 2)).rounded(), y: dh + barGap); return b
    }
    var frames: [Frame] = []
    let tc = testCover(0)
    for (i, t) in [0.0, 0.25, 0.5, 0.9].enumerated() {
        var f = Frame(); f.phase = .playing; f.t = 100 + t; f.text = "CLAUDIO DJ - DEMO"; f.progress = 0.3 + Double(i) * 0.1
        f.sleeve = true; f.cover = i == 2 ? testCover(1) : tc
        if i == 1 { f.oldCover = testCover(2); f.coverFade = 0.5 }                 // Überblendung
        frames.append(f)
    }
    var p = Frame(); p.text = "PAUSE"; p.progress = 0.4; p.sleeve = true; frames.append(p)        // leere Hülle
    var ad = Frame(); ad.phase = .playing; ad.t = 103; ad.text = "WERBUNG"; frames.append(ad)          // keine Hülle
    for st in [2, 1] {                                                              // Kopfhörer runter
        var k = Frame(); k.phase = .paused; k.stage = st; k.t = 105; k.text = "PAUSE"; k.sleeve = true; k.cover = tc; frames.append(k)
    }
    for r in [0.05, 0.5, 0.9, 1.3, 1.55, 2.0, 2.5, 2.7, 2.95, 3.2] {                // Auflege-Animation
        var a = Frame(); a.phase = .playing; a.t = 104 + r; a.text = "WEITER"; a.textColor = "Y"; a.progress = 0.02
        a.sleeve = true; a.cover = testCover(1); a.recordT = r; a.tint = dominantColor(testCover(1)!) ?? a.tint; frames.append(a)
    }
    for m in 1...7 {                                                                // Einlagen (ganze Pose)
        var e = Frame(); e.phase = .playing; e.t = 110 + 0.1; e.text = "CLAUDIO DJ - DEMO"; e.progress = 0.5
        e.sleeve = true; e.cover = tc; e.move = m; e.moveT = 1.0; if m == 4 { e.extraT = 1.0 }; frames.append(e)
    }
    var sk = Frame(); sk.phase = .playing; sk.t = 106; sk.text = "1:23 / 3:45"; sk.textColor = "Y"; sk.progress = 0.4
    sk.seekMark = 3 + 23; sk.sleeve = true; sk.cover = tc; frames.append(sk)                    // Spulen-Hover
    var l = Frame(); l.phase = .playing; l.t = 102; l.text = "EIN SEHR LANGER KUENSTLER - MIT EINEM LANGEN SONGTITEL"; l.textT = 3; l.progress = 0.9; frames.append(l)
    if CommandLine.arguments.contains("--style-worker") { frames = frames.map { var f = $0; f.style = 1; return f } }   // zweiter Stil
    let backgrounds = CommandLine.arguments.contains("--dark") ? [hex(0x1E1E24)] : [hex(0x3A6EA5), hex(0xEDEDED)]   // --dark: README-Bilder
    let img = NSImage(size: NSSize(width: w * CGFloat(frames.count), height: h * CGFloat(backgrounds.count)))
    img.lockFocusFlipped(true)
    for (row, bg) in backgrounds.enumerated() {
        bg.setFill(); NSRect(x: 0, y: h * CGFloat(row), width: w * CGFloat(frames.count), height: h).fill()
        for (i, f) in frames.enumerated() {
            let v = DJView(frame: NSRect(x: 0, y: 0, width: w, height: dh))
            v.frameData = f
            NSGraphicsContext.saveGraphicsState()
            let tr = NSAffineTransform(); tr.translateX(by: w * CGFloat(i), yBy: h * CGFloat(row)); tr.concat()
            v.draw(v.bounds)
            for b in bar {
                NSGraphicsContext.saveGraphicsState()
                let bt = NSAffineTransform(); bt.translateX(by: b.frame.minX, yBy: b.frame.minY); bt.concat()
                b.draw(b.bounds)
                NSGraphicsContext.restoreGraphicsState()
            }
            NSGraphicsContext.restoreGraphicsState()
        }
    }
    img.unlockFocus()
    guard let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:]) else { print("Snapshot fehlgeschlagen"); exit(1) }
    try? png.write(to: URL(fileURLWithPath: path))
    print("Snapshot: \(path)")
}

// MARK: - Start

let argv = CommandLine.arguments
if let i = argv.firstIndex(of: "--snapshot"), i + 1 < argv.count {
    snapshot(argv[i + 1]); exit(0)
}

// Nur ein DJ gleichzeitig
try? FileManager.default.createDirectory(atPath: stateDir, withIntermediateDirectories: true)
if let old = Int32((try? String(contentsOfFile: pidFile, encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""),
   old != getpid(), kill(old, 0) == 0,
   NSRunningApplication(processIdentifier: old)?.executableURL?.lastPathComponent == "ClaudioDJ" {
    print("Claudio DJ läuft schon (PID \(old)).")
    exit(0)
}
try? String(getpid()).write(toFile: pidFile, atomically: true, encoding: .utf8)

let app = NSApplication.shared
app.setActivationPolicy(.accessory)        // kein Dock-Symbol
let dj = DJ(demo: argv.contains("--demo"))
app.delegate = dj
signal(SIGTERM, SIG_IGN)                   // sauber beenden (PID-Datei aufräumen)
let sigterm = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
sigterm.setEventHandler { NSApp.terminate(nil) }
sigterm.resume()
app.run()
