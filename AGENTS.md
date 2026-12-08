# Reprendre Timecode Sync

Timecode Sync est une application macOS native qui règle une Sony FX30 à la fois sur l’heure locale du Mac. Commencer par le [README](README.md) pour le parcours utilisateur et par le [guide de développement](docs/developpement.md) pour construire, diagnostiquer ou publier.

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

Pour une modification fonctionnelle, construire l’app et tester le chemin concerné. Dans la passation, préciser ce qui a été vérifié sur l’app, sur une caméra réelle et dans un fichier enregistré. Pour une modification documentaire, vérifier les liens et les commandes touchés. Une publication GitHub est une opération distincte d’une modification des sources.
