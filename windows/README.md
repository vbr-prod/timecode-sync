# Timecode Sync pour Windows

Ouvrir **Timecode-Sync-0.5.2-Windows-x64-Setup.exe** sur un PC Windows 11 Intel ou AMD. L’installation dans Program Files et l’ajout du pilote USB nécessitent les droits administrateur. Le programme contrôle la présence de Visual C++ x64 14.44 ou ultérieur et propose le téléchargement Microsoft si nécessaire. Terminer son installation avant la première connexion à la caméra.

Dans le menu Démarrer, ouvrir **Timecode Sync**. Choisir **Synchroniser une caméra**, brancher une FX30 et sélectionner **Pdv à distance**. **Tester la connexion** lit le préréglage. **Synchroniser** configure Free Run, Preset et Durée puis règle et relit le timecode. L’horloge de comparaison visuelle affiche l’heure du PC à 25 images/s. Depuis l’accueil, **Rechercher une mise à jour…** cherche la version stable Windows la plus récente sur GitHub, vérifie son empreinte SHA-256 et ouvre son installateur après confirmation. Chaque nouvelle release Windows doit inclure un fichier nommé Timecode-Sync-X.Y.Z-Windows-x64-Setup.exe dans le tag vX.Y.Z, avec une version d’assembly et un numéro d’installateur concordants. Le flux Sparkle concerne macOS.

## Construire sur Mac

Outils utilisés : LLVM-MinGW UCRT, Mono (mcs), NSIS, Poppler et sips. Extraire le SDK Windows 2.02.00 de Sony dans un dossier et son archive SimpleCli.zip dans le sous-dossier simple. Conserver le contrat Sony accepté dans un fichier HTML. Depuis la racine du dépôt :

```sh
export SONY_WIN_SDK=/chemin/vers/windows-sdk
export SONY_LICENSE_HTML=/chemin/vers/contrat-sony.html
export LLVM_MINGW=/chemin/vers/llvm-mingw
windows/camera/build.sh "$SONY_WIN_SDK/simple" build/windows-camera "$LLVM_MINGW/bin/x86_64-w64-mingw32-clang++"
export WINDOWS_CAMERA_EXE="$PWD/build/windows-camera/tc-camera.exe"
windows/package.sh
```

Le programme d’installation et son empreinte sont dans dist. Les [commandes du module USB](camera/README.md) permettent de diagnostiquer la connexion sur le PC. Valider chaque livraison sur Windows avec une FX30 en testant la lecture avant la synchronisation, puis comparer un rush au timecode attendu.
