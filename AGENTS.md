# Reprendre Timecode Sync

Timecode Sync est disponible pour Windows 11 x64 (Intel ou AMD) et macOS 13+ (Intel ou Apple Silicon).

## Installer à partir du lien du dépôt

Identifier le système et l’architecture du poste, puis consulter les fichiers de la [dernière release stable compatible](https://github.com/vbr-prod/timecode-sync/releases). Sur Windows x64, télécharger le fichier `Timecode-Sync-X.Y.Z-Windows-x64-Setup.exe` et vérifier son empreinte avec le fichier `.sha256` associé. Sur macOS, utiliser `TC-Sync-X.Y.Z-macOS.zip`. Les liens directs pour chaque système figurent en tête du [README](README.md). En cas de blocage par Windows, relever le message exact pour l’administrateur du poste.

Pour développer ou publier, suivre le [guide Windows](windows/README.md) ou le [guide macOS](docs/developpement.md).

## Quand Valentin dit « mets à jour »

Après un changement de l’application, **« mets à jour » ou « mets à jour sur GitHub » signifie livrer cette modification aux Mac déjà équipés de Timecode Sync**. Cela vaut aussi si le code est déjà sur `main`. Suivre la [procédure de publication](docs/developpement.md#publier-une-version-et-tester-la-mise-à-jour) jusqu’au test depuis la version précédente.

- **Livraison de l’app** — choisir un numéro supérieur, construire et signer la mise à jour, puis publier la release stable avec son ZIP, son empreinte et son flux Sparkle.
- **Vérification** — ouvrir « Rechercher une mise à jour… » depuis la version précédente, installer et contrôler le numéro après relance. Donner le lien de la release et les deux numéros effectivement testés.
- **Périmètre limité** — une demande explicite sur la documentation, les consignes, une branche ou les sources seules s’arrête au périmètre demandé.
- **Passation en cas de blocage** — indiquer le commit livré, la dernière version publique, l’étape restante et le prérequis manquant (par exemple l’accès au Mac de signature). Si seul le code a été poussé, annoncer « sources publiées ». Si la release est en ligne et que le test reste à faire, annoncer « version publiée, installation à vérifier ».

## Où intervenir

| Besoin | Point d’entrée |
|---|---|
| Accueil, comparaison visuelle à 25 images/s | [Sources/Home.swift](Sources/Home.swift) |
| Assistant de synchronisation, messages, lancement du module caméra, menu de mise à jour Sparkle | [Sources/Assistant.swift](Sources/Assistant.swift) |
| Tutoriels pas à pas, flèches et incrustations sur le boîtier | [Sources/VisualGuide.swift](Sources/VisualGuide.swift) et [Resources/Tutorial](Resources/Tutorial) |
| Détection USB, session Sony, propriétés et écriture du timecode | [Sources/Camera.cpp](Sources/Camera.cpp) |
| Compilation, signature macOS et contenu du ZIP | [scripts/build.sh](scripts/build.sh) |
| Flux signé pour GitHub Releases | [scripts/prepare-release.sh](scripts/prepare-release.sh) |

## Comportements à préserver

- L’accueil et la comparaison visuelle fonctionnent caméra débranchée. Le compteur de comparaison vient du Mac. L’app ne mesure pas un décalage entre les deux compteurs par USB.
- Le test de connexion lit le préréglage du timecode. Seule l’action de synchronisation écrit sur la caméra. Le module refuse l’écriture pendant un enregistrement.
- L’écran de contrôle affiche la durée de la prise. La caméra utilise **Preset** et **Free Run** pour le timecode des vidéos. Le succès affiché confirme la relecture du préréglage envoyé. La précision d’un rush se vérifie séparément.
- Dans l’interface française, employer « timecode » et reprendre les libellés Sony exacts dans les étapes du menu. Les visuels du boîtier et les grandes zones cliquables des flèches font partie du parcours.

Pour une modification fonctionnelle, construire l’app et tester le chemin concerné. Dans la passation, préciser ce qui a été vérifié sur l’app, sur une caméra réelle et dans un fichier enregistré. Pour une modification documentaire, vérifier les liens et les commandes touchés.
