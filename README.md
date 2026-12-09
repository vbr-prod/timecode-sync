# Timecode Sync

Timecode Sync fonctionne sur **Windows 11 x64 et macOS 13 ou ultérieur**. L’application synchronise une Sony FX30 à la fois sur l’heure locale de l’ordinateur par USB.

## Installer Timecode Sync

| Votre ordinateur | Téléchargement officiel | Installation |
|---|---|---|
| Windows 11 x64 (Intel ou AMD) | [Installateur Windows (.exe)](https://github.com/vbr-prod/timecode-sync/releases/download/v0.5.2/Timecode-Sync-0.5.2-Windows-x64-Setup.exe) · [SHA-256](https://github.com/vbr-prod/timecode-sync/releases/download/v0.5.2/Timecode-Sync-0.5.2-Windows-x64-Setup.exe.sha256) | Vérifier l’empreinte, lancer le programme et suivre l’assistant. |
| macOS 13+ (Intel ou Apple Silicon) | [Dernière version macOS](https://github.com/vbr-prod/timecode-sync/releases/latest) | Télécharger l’archive macOS (.zip), la décompresser puis glisser l’application dans Applications. |

**Windows** — L’installateur 0.5.2 est distribué sans signature Authenticode. Si le PC bloque son exécution, transmettre le message exact et la [publication officielle](https://github.com/vbr-prod/timecode-sync/releases/tag/v0.5.2) à l’administrateur qui gère sa stratégie. La synchronisation USB sur un PC physique reste à valider. [Guide Windows](windows/README.md)

**macOS** — L’application est signée localement et distribuée sans notarisation Apple. Les mises à jour sont signées avec la clé Sparkle du projet.

## Accueil

**Synchroniser le timecode** ouvre l’assistant de synchronisation. **Comparer les timecodes** affiche en direct l’heure locale du Mac au format HH:MM:SS:FF à 25 images/s pour la comparaison visuelle, même sans caméra branchée. **Afficher le timecode sur la FX30** indique le chemin du menu de la FX30. **Afficher la durée de la prise** guide le choix de **Durée** dans les options d’affichage.

Le bouton **Guide illustré** à droite du chemin de menu ouvre les étapes illustrées. Les flèches permettent de parcourir les captures des menus français de la FX30. Les images sont intégrées à l’application pour une consultation hors ligne.

Photo du boîtier fournie en référence via [Best Buy](https://multimedia.bbycastatic.ca/multimedia/products/1500x1500/193/19323/19323764_1.jpg). Captures de menus réalisées sur la FX30 du projet.

## Feuille de route

Sur Mac, **Feuille de route** ouvre les fonctionnalités en développement, prévues et les idées à étudier. Les fiches proviennent des issues GitHub ouvertes avec le label `enhancement`. Le compteur affiche les réactions 👍. Clique sur une fiche pour la commenter ou voter sur GitHub. [Voir les idées ouvertes](https://github.com/vbr-prod/timecode-sync/issues?q=is%3Aissue+is%3Aopen+label%3Aenhancement)

Le bouton **Suggérer une fonctionnalité** ouvre un formulaire GitHub et applique automatiquement le label `enhancement` aux nouvelles idées. [Proposer une idée](https://github.com/vbr-prod/timecode-sync/issues/new?template=feature-request.yml)

Créer les labels `roadmap:planned` et `roadmap:in-progress` une fois dans les [labels du dépôt](https://github.com/vbr-prod/timecode-sync/labels). Ajouter `roadmap:planned` quand une idée est retenue, puis le remplacer par `roadmap:in-progress` quand le développement démarre. Fermer l’issue lorsqu’elle est livrée.

## Synchronisation

1. Brancher la FX30 sur le Mac avec un câble USB de données. Le boîtier doit accepter les connexions **Pdv à distance**. Si macOS affiche une demande d’accès à l’accessoire, cliquer sur **Autoriser**.
2. Cliquer sur **Synchroniser le timecode**. Le logiciel applique les trois réglages nécessaires (affichage **Durée**, **Preset**, **Free Run**), vérifie leurs valeurs puis cale le compteur sur l’heure locale du Mac.
3. Attendre la confirmation de la relecture. Le bouton **Vérifier l’accès USB** reste disponible pour un diagnostic en lecture seule. Si la FX30 est introuvable, **Ouvrir les réglages USB** mène à **Confidentialité et sécurité** dans macOS.


Chaque caméra continue ensuite sur sa propre horloge. La relecture porte sur le preset. Pour mesurer le décalage entre les images des caméras, enregistrer un clap visible par les deux et comparer les timecodes des images de contact. Pour une prise longue, répéter le contrôle à la fin.

Les menus sont documentés dans le [guide Sony TC/UB](https://helpguide.sony.net/ilc/2220/v1/fr/contents/TP1000877570.html) et le [guide de connexion USB](https://helpguide.sony.net/ilc/2220/v1/fr/contents/TP1000844284.html).

## Construire sur Mac

macOS 13 ou ultérieur. Utiliser Xcode avec le SDK macOS et le Camera Remote SDK Sony pour macOS. Le module et l’interface sont compilés pour Apple Silicon et Intel. Les bibliothèques Sony doivent contenir les deux architectures.

Si les dépendances Sony sont déjà disponibles à côté du projet, lancer `./scripts/build.sh`. Dans un clone indépendant, préciser les trois chemins suivants. Le dossier des bibliothèques doit contenir libCr_Core.dylib et le sous-dossier CrAdapter avec le pilote USB Sony et libusb.

```sh
SONY_HEADERS="/chemin/CRSDK" \
SONY_RUNTIME="/chemin/crsdk" \
SONY_NOTICES="/chemin/notices.txt" \
./scripts/build.sh
```

Le dossier dist contient l’application, son ZIP et son empreinte SHA-256. L’application embarque ses dépendances et fonctionne hors ligne. Une compilation locale utilise une signature ad hoc.

## Distribution macOS par GitHub Releases

Les versions publiques mémorisent le dépôt GitHub à la compilation. À partir de la 0.5.3, Sparkle recherche une mise à jour à chaque lancement et la propose si elle est disponible. Si l’application reste ouverte, les vérifications continuent environ une fois par jour. Le menu **Timecode Sync → Rechercher une mise à jour…** permet aussi un contrôle immédiat. Sparkle vérifie la signature de l’archive et propose son installation avec redémarrage. La synchronisation caméra fonctionne hors ligne.

### Première distribution

Relier le projet au dépôt GitHub public via le remote Git **origin**. Le script détecte les remotes GitHub HTTPS et SSH. Une version locale construite avant ce raccordement indique « Version locale » dans le menu. Installer une fois la première version publique pour activer le suivi du dépôt.

### Préparer une nouvelle version

Depuis un Mac ayant accès en écriture au dépôt, pousser sur GitHub un tag de version `vX.Y.Z` qui désigne un commit de `main`. GitHub Actions construit et teste l’application universelle, signe la mise à jour avec le secret Sparkle du dépôt et publie le ZIP, son empreinte et le flux de mise à jour. Consulter la [procédure de publication et de test](docs/developpement.md#publier-une-version-et-tester-la-mise-à-jour).

Les apps déjà installées lisent `releases/latest/download/appcast.xml` et vérifient la signature du ZIP avec leur clé publique embarquée. La préparation locale reste disponible avec `./scripts/prepare-release.sh X.Y.Z` sur le Mac qui possède la clé dans son trousseau (compte Sparkle `fr.tcsync.mac`). Pour une préparation locale avec Developer ID et notarisation, définir aussi `SIGN_IDENTITY` et `NOTARY_PROFILE`.

Les sources du projet et le script de compilation peuvent être versionnés séparément du SDK. Les bibliothèques restent soumises aux conditions de distribution de Sony et des composants tiers. Les notices fournies à la compilation sont embarquées dans l’application.

## Développement et maintenance

Pour reprendre le projet, consulter les [instructions pour les agents](AGENTS.md) et le [guide technique](docs/developpement.md). Ils indiquent où modifier chaque fonction, comment isoler un problème USB et comment vérifier une mise à jour depuis l’app.
