# Développer, diagnostiquer et publier

## Démarrer depuis un clone

Utiliser un Mac avec Xcode et le Camera Remote SDK Sony pour macOS. Le script appelle directement `swiftc` et `clang++` et produit une app universelle arm64/x86_64 pour macOS 13 ou ultérieur. Il n’y a pas de projet Xcode à ouvrir. Le premier build télécharge Sparkle et vérifie l’empreinte prévue dans [sparkle.sh](../scripts/sparkle.sh).

Depuis la racine du dépôt, exporter les chemins réels du SDK pour que la compilation **et** le test les reçoivent. Les chemins ci-dessous sont des exemples.

```sh
export SONY_HEADERS="/chemin/CRSDK"
export SONY_RUNTIME="/chemin/crsdk"
export SONY_NOTICES="/chemin/notices.txt"
./scripts/build.sh
./Tests/package-smoke.sh
open "dist/TC Sync.app"
```

`SONY_HEADERS` contient `CameraRemote_SDK.h`. `SONY_RUNTIME` contient `libCr_Core.dylib` et le sous-dossier `CrAdapter` avec `libCr_PTP_USB.dylib` et `libusb-1.0.0.dylib`. Les valeurs par défaut pour le poste déjà configuré se trouvent au début de [build.sh](../scripts/build.sh). Le SDK et les fichiers générés restent hors du dépôt. Si un autre numéro de version est nécessaire pour un test, exporter aussi `VERSION` avant les deux commandes.

## Ajouter une fonctionnalité

Pour un changement d’écran, partir de la vue indiquée dans [AGENTS.md](../AGENTS.md). Ouvrir l’app compilée, parcourir l’action depuis l’accueil et vérifier le retour à l’étape attendue. Si un nouveau fichier Swift est ajouté, l’inclure dans la commande de compilation de `scripts/build.sh`, qui énumère les sources explicitement.

Pour une nouvelle action caméra, suivre le trajet **bouton SwiftUI → CameraJob → tc-camera → SDK Sony**. Si le protocole change, adapter ensemble les arguments et le décodage dans Swift et la sortie du module C++. Le processus Sony utilise la boucle principale macOS pour recevoir ses rappels. Après un échec partiel, `ensureSetting` relit chaque propriété avant de décider s’il faut la réécrire.

## Isoler un problème

| Symptôme | Vérification ciblée |
|---|---|
| Compilation interrompue sur un en-tête ou une bibliothèque | Vérifier les trois chemins exportés. Contrôler les architectures d’une bibliothèque avec `lipo -archs "$SONY_RUNTIME/libCr_Core.dylib"`. |
| L’app se lance mais le pilote USB manque | Exécuter `./Tests/package-smoke.sh`. Le test décompresse le ZIP, contrôle la signature, les architectures attendues et les ressources, puis charge le pilote Sony depuis le paquet. Il fonctionne sans boîtier. |
| Le bouton de vérification ne trouve pas la caméra | Brancher une seule FX30, choisir **Pdv à distance**, quitter les menus et fermer toute autre app qui pilote le boîtier. Tester le module en lecture seule avec la commande ci-dessous. |
| La vérification USB fonctionne, mais l’écriture échoue | Relever le message exact et l’état d’enregistrement. Examiner `syncCamera` et la relecture de la propriété concernée. Reproduire sur une caméra de test lorsque l’écriture est prévue. |
| Aucune mise à jour proposée | Vérifier la version installée, `SUFeedURL` dans le paquet, le statut de dernière release stable sur GitHub et la présence de `appcast.xml` parmi ses pièces jointes. |

Exécuter le module avec le paquet comme dossier de travail, comme le fait l’app :

```sh
(cd "dist/TC Sync.app" && Contents/MacOS/tc-camera --check-access)
```

Succès en lecture seule : `TC_ACCESS_OK` et code de sortie 0. Une synchronisation réussie renvoie `TC_OK HH:MM:SS:00`. Un échec renvoie `TC_ERROR` et un message sur la sortie d’erreur. Si aucune FX30 en mode « Pdv à distance » n’est détectée sur le bus USB, le module ajoute `TC_USB_NOT_FOUND` sur une ligne séparée. Le code 75 signale une connexion occupée ou impossible, le code 1 un autre échec et le code 2 des arguments invalides. Swift considère aussi comme un échec une réponse de succès mal formée.

## Vérifier au bon niveau

- **Sans caméra** — lancer le test de paquet, vérifier l’accueil, le compteur du Mac, les tutoriels et les flèches. Le chargement du pilote ne valide pas une synchronisation physique.
- **Avec une FX30 de test** — tester d’abord l’accès USB, puis le bouton de synchronisation si le scénario prévoit une écriture. Vérifier la confirmation affichée.
- **Dans un rush** — si la modification concerne la précision temporelle, enregistrer une référence visible (horloge ou clap) et comparer le timecode du fichier avec cette référence. Indiquer cadence et méthode dans le compte rendu.

## Publier une version et tester la mise à jour

1. Choisir un numéro supérieur à la dernière version publique. Aligner les valeurs par défaut de `VERSION` dans la compilation et le test de paquet. Valider les changements et identifier le commit à publier.
2. Pousser le commit sur `main`. Depuis tout Mac disposant du droit de push, créer puis pousser le tag de version, par exemple `git tag v0.5.4 <commit>` puis `git push origin v0.5.4`. Remplacer le numéro et le commit par ceux de la livraison. Un push sur `main` seul publie les sources.
3. Suivre [Publier la mise à jour macOS](https://github.com/vbr-prod/timecode-sync/actions/workflows/publish-macos.yml). GitHub Actions récupère les dépendances Sony par empreinte, compile les deux architectures, teste le ZIP, signe le flux avec le secret Actions `SPARKLE_PRIVATE_KEY` et vérifie la signature avec la clé publique embarquée avant de créer la release stable. Le MacBook Air peut être éteint. Pour une préparation locale, le trousseau du Mac de signature et `./scripts/prepare-release.sh X.Y.Z` restent utilisables. Les builds automatisés utilisent la signature ad hoc.
4. Ouvrir le [flux public lu par les Mac](https://github.com/vbr-prod/timecode-sync/releases/latest/download/appcast.xml). Vérifier que `sparkle:version` correspond à la nouvelle version et que le lien `enclosure` télécharge le ZIP de son tag. Si le flux annonce encore la version précédente, les Mac sur cette version afficheront « à jour » même si `main` contient des changements plus récents.
5. Tester avec une ancienne version reliée au **même dépôt**. Dans l’app, choisir **Rechercher une mise à jour…**, puis **Installer et relancer**. Vérifier le numéro après redémarrage et lancer une seconde recherche. Une version locale sans `SUFeedURL` affiche « Version locale » et ne peut pas servir de point de départ.

La mise à jour **0.5.0 → 0.5.1** a été vérifiée sur Mac depuis la [première release publique](https://github.com/vbr-prod/timecode-sync/releases/tag/v0.5.1). Une modification de documentation seule peut être publiée dans le dépôt sans nouvelle version de l’application.
