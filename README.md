<p align="center">
  <img src="docs/banner.png" width="420" alt="Claudio DJ: Pixel-Claudio mit Kopfhörern am DJ-Pult, daneben das Album-Cover">
</p>

# Claudio DJ 🎧

Ein kleiner Pixel-DJ für **Spotify** auf dem Mac. Solange Spotify spielt, steht **DJ Claudio** unten am Bildschirmrand an seinem Pult und legt auf. Es ist ein reiner Mini-Player **ohne KI-Funktion**.

<p align="center">
  <img src="docs/states.png" width="800" alt="Claudio DJ: legt auf, nimmt die Platte aus dem Cover, Hand hoch, Drop-Nicken, Pause mit Kopfhörern am Hals">
</p>

- **legt auf**: wippt im Takt, die Plattenteller drehen sich, Noten steigen auf
- **neuer Song**: Claudio holt die Platte selbst aus der Hülle und legt sie auf
- **Einlagen**: Ab und zu reisst er die Hand hoch, nickt zum Drop, scratcht doppelt, lauscht an der Muschel …
- **Pause**: Er nimmt die Kopfhörer ab und verschwindet nach 8 s (oder bleibt, einstellbar)
- links das **Album-Cover**, verpixelt als Plattenhülle; das Label auf der Platte nimmt die Farbe des Covers an
- unter dem Pult das Schild **DJ CLAUDIO**, darunter Künstler und Song sowie eine Zeitleiste

Spotify wird über seine System-Meldungen erkannt, ohne Login und ohne API. Alles läuft lokal auf deinem Mac.

> **Passt zu [Claudio Worker](https://github.com/noqtuh/claudio_worker):** Läuft der Pixel-Arbeiter für Claude Code, stehen die Schilder des DJs auf einer Linie mit denen der Claudios. Seine Knöpfe reihen sich im Dock-Streifen unter der Worker-Leiste ein, und Claudios in der Pause nicken im Takt mit.

---

## Voraussetzungen

| Was | Wozu | Installieren |
|---|---|---|
| **macOS** | Claudio DJ ist eine native Mac-App | – |
| **Spotify-App** | die Musik, zu der Claudio auflegt (der Web-Player im Browser wird nicht erkannt) | [spotify.com](https://www.spotify.com/download) |
| **Xcode Command Line Tools** | darin steckt **`swiftc`**, der Swift-Compiler, der aus `src/main.swift` die App `bin/ClaudioDJ` baut. Die komplette Xcode-App brauchst du **nicht**. | `xcode-select --install` |

```bash
swiftc --version     # Xcode Command Line Tools
```

---

## Installation

```bash
git clone https://github.com/noqtuh/claudio_dj.git ~/claudio_dj
~/claudio_dj/bin/claudio-dj auto on
```

`auto on` baut die App beim ersten Mal und richtet einen Autostart ein (LaunchAgent `ch.claudio.dj`). Claudio DJ wartet dann unsichtbar im Hintergrund, auch nach einem Neustart, und erscheint von selbst, sobald Spotify spielt.

> Beim ersten Song fragt macOS einmal, ob Claudio DJ **Spotify steuern** darf. Das braucht es für Cover, Spulen und die Knöpfe ⏮ ⏯ ⏭.

---

## Bedienung (kurz)

<p align="center">
  <img src="docs/styles.png" width="560" alt="Zwei Stile: wie Worker (Schild und Titel) und klassisch (grosses Pult mit Laufschrift)">
</p>

Die Leiste von links nach rechts: **Zurück** · **Play/Pause** · **Weiter** · **Auge** (DJ ausblenden, die Leiste bleibt) · **?** (Einstellungen) · **Einklappen** (»)

| | |
|---|---|
| **Klick auf Claudio** | Play/Pause |
| **Klick auf die Zeitleiste** | an diese Stelle spulen (Maus drüber zeigt die Zielzeit) |
| **Klick auf das Cover** | Spotify nach vorne holen, auch aus dem Dock |
| **Auge** | DJ aus-/einblenden; bleibt auch nach einem Neustart gemerkt |
| **?** in der Leiste | **Monitor**, **Position** (links / Mitte / rechts), **Knöpfe** (automatisch / unter dem DJ / im Dock-Streifen / rechts am Rand), **Ohne Musik** (nach 8 s ausblenden / sichtbar bleiben), **Stil** (wie Worker / klassisch) |
| **»** | Leiste einklappen |
| Rechtsklick auf Claudio | Song-Info, Spotify öffnen, Beenden |

Befehle im Terminal:

```bash
~/claudio_dj/bin/claudio-dj status      # läuft er?
~/claudio_dj/bin/claudio-dj restart     # neu starten (z.B. nach einem Update)
~/claudio_dj/bin/claudio-dj stop        # beenden
~/claudio_dj/bin/claudio-dj demo        # ohne Spotify ausprobieren
~/claudio_dj/bin/claudio-dj auto off    # Autostart aus
```

---

## Update

```bash
cd ~/claudio_dj
git pull
bin/claudio-dj stop && bin/claudio-dj build && bin/claudio-dj auto on
```

---

## Deinstallation

```bash
~/claudio_dj/bin/claudio-dj auto off    # Autostart entfernen und beenden
rm -rf ~/claudio_dj ~/.claudio_dj       # Programm und Einstellungen löschen
```

---

## Was wird wo gespeichert?

| Ort | Inhalt |
|---|---|
| `~/claudio_dj/` | Programm (dieses Repo) |
| `~/.claudio_dj/` | Einstellungen (Monitor, Position, Knöpfe, Stil, Auge) und kleine Signal-Dateien für Claudio Worker |
| `~/Library/LaunchAgents/ch.claudio.dj.plist` | Autostart (von `auto on` angelegt) |

**Datenschutz:** Claudio DJ liest nur, was Spotify selbst meldet (Song, Künstler, Position). Die einzige Verbindung nach aussen: Das Cover-Bild wird von Spotifys Bild-Server geladen, also von derselben Adresse, die Spotify selbst nutzt.

---

## Grenzen

- Der Takt ist fest auf 120 BPM. Den echten Beat eines Songs gibt Spotify nicht heraus.
- Nur die Spotify-**App**, nicht der Web-Player im Browser.

---

## Probleme?

- **Claudio DJ erscheint nicht:** Mit `bin/claudio-dj status` prüfen, ob er läuft, sonst `bin/claudio-dj auto on`. Ist vielleicht das **Auge** aktiv (DJ ausgeblendet)? Dann einfach aufs Auge in der Leiste klicken.
- **Kein Cover, Knöpfe ohne Wirkung:** In den *Systemeinstellungen → Datenschutz & Sicherheit → Automation* Claudio DJ erlauben, Spotify zu steuern.
- **Nach einem Update sieht alles alt aus:** `bin/claudio-dj restart`.

---

## Aufbau

```
src/main.swift          die App (Swift/AppKit, eine Datei): Fenster, Pixel-Grafik, Spotify-Anbindung, Popup
src/Info.plist          App-Infos (u.a. der Text der Spotify-Erlaubnisfrage)
bin/claudio-dj          Kommandozeile: starten, stoppen, bauen, Autostart
tools/readme-images.sh  erzeugt die Bilder in docs/ aus dem echten Sprite-Code (nach Änderungen neu ausführen)
```
