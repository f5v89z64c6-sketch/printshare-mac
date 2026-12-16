# PrintShare

**Adds “Print” to the macOS Share menu.** · [Français ↓](#français)

macOS lets you share a PDF by AirDrop, Mail or Messages, but not print it from
the Share menu. When a PDF is shown in a preview window (an attachment, a
document opened from business software…), printing usually means opening it
in another app first. PrintShare adds a **Print** item to the Share menu: one
click opens the usual macOS print dialog.

<p align="center">
  <img src="docs/screenshot-share-menu.png" alt="Share menu with Print / Menu Partager avec Imprimer" width="49%">
  <img src="docs/screenshot-print-dialog.png" alt="Print dialog opened by PrintShare / Fenêtre d'impression ouverte par PrintShare" width="49%">
</p>

## Install

1. Download `PrintShare.zip` from the [Releases](../../releases) page and unzip it.
2. Move **PrintShare** to your **Applications** folder.
3. Open it once. Because the app is not notarized by Apple, macOS blocks it the
   first time: close the warning, then go to **System Settings → Privacy &
   Security** and click **Open Anyway**. A short window explains how to use it.
4. In the Share menu of any PDF, choose **Edit Extensions…** and turn on **Print**.

Requires macOS 13 or later, on Apple silicon or Intel.

## Use

Share a PDF → **Print**: the macOS print dialog opens, in your system language.
While it is open, PrintShare shows a Dock icon so you can get back to it.


## Build from source

Needs Xcode (or the Xcode Command Line Tools). No Xcode project is required.

```sh
scripts/build.sh     # builds build/PrintShare.app and build/PrintShare.zip
scripts/install.sh   # copies it to /Applications and turns on the extension
```

Or double-click `install.command` in the Finder to do both.

Options for `build.sh`: `BUNDLE_ID_PREFIX` (default `io.github.printshare`),
`VERSION`, `BUILD`, `SIGN_IDENTITY` (default: your first Apple Development or
Developer ID identity, otherwise ad hoc signing).

## How it works

- `Sources/Extension` — the share extension (sandboxed, as macOS requires). It
  shows no interface: it writes the PDF to a temporary file readable only by
  you (mode 0600), opens `printshare://print?file=…` and closes immediately,
  so the app you shared from is never blocked.
- `Sources/App` — the PrintShare app. It checks the file name and that the file
  belongs to you, reads it, **deletes it at once**, then shows the print dialog.
  On launch it also deletes any leftover file older than 10 minutes.
- `scripts/make_icon.swift` — draws the icon at build time.

No network access, no data collection.

## Licence

MIT — see [LICENSE](LICENSE).

---

## Français

**Ajoute « Imprimer » au menu Partager de macOS.**

macOS permet de partager un PDF par AirDrop, Mail ou Messages, mais pas de
l'imprimer depuis le menu Partager. Quand un PDF s'affiche dans une fenêtre
d'aperçu (pièce jointe, document ouvert depuis un logiciel métier…), il faut
d'habitude l'ouvrir dans une autre app pour l'imprimer. PrintShare ajoute
**Imprimer** au menu Partager : un clic ouvre la fenêtre d'impression habituelle.

### Installation

1. Téléchargez `PrintShare.zip` dans la page [Releases](../../releases) et décompressez-le.
2. Placez **PrintShare** dans le dossier **Applications**.
3. Ouvrez-la une fois. L'app n'étant pas validée par Apple, macOS la bloque la
   première fois : fermez l'avertissement, allez dans **Réglages Système →
   Confidentialité et sécurité** et cliquez sur **Ouvrir quand même**. Une petite fenêtre
   explique comment l'utiliser.
4. Dans le menu Partager d'un PDF, choisissez **Modifier les extensions…** et cochez **Imprimer**.

macOS 13 ou plus récent, puce Apple ou Intel.

### Utilisation

Partager un PDF → **Imprimer** : la fenêtre d'impression de macOS s'ouvre, dans la langue du système.
Tant qu'elle est ouverte, PrintShare affiche une icône dans le Dock pour la retrouver.


### Compiler soi-même

Il faut Xcode (ou les outils en ligne de commande d'Xcode). Double-cliquez sur
`install.command` dans le Finder, ou lancez `scripts/build.sh` puis `scripts/install.sh`.

### Confidentialité

Le PDF passe de l'extension à l'app par un fichier temporaire lisible par vous
seul, effacé dès qu'il est lu. Aucune connexion réseau, aucune collecte de données.
