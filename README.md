# TC Sync

Assistant macOS en français pour caler, une par une, des Sony FX30 sur l’heure locale du même Mac. Trois étapes, une navigation par flèches et un bouton **Skip** pour accéder directement à la synchro. L’accès USB commence au clic.

## Utilisation

1. Dans **Prise de vue → TC/UB**, choisir **Time Code Make → Preset** et **Time Code Run → Free Run**. Utiliser la même cadence et le même format de TC sur les boîtiers.
2. Relier une seule FX30 au Mac avec un câble USB de données. Déverrouiller le Mac et accepter l’accessoire si macOS le demande. Sélectionner **Pdv à distance**, revenir à l’écran de prise de vue, puis cliquer sur **Vérifier l’accès USB** pour tester la connexion en lecture seule. Si l’accessoire a été refusé, le débrancher puis le rebrancher. [Autorisation des accessoires sur Mac](https://support.apple.com/fr-fr/102282)
3. Cliquer sur **Synchroniser le TC**. Même après **Skip**, l’application ouvre une session USB et lit le preset avant toute écriture. Attendre la confirmation de la valeur écrite et relue. Débrancher la caméra, brancher la suivante et utiliser **Synchroniser la caméra suivante**.

Chaque caméra continue ensuite sur sa propre horloge. La relecture porte sur le preset. Pour mesurer le décalage entre les images des caméras, enregistrer un clap visible par les deux et comparer les TC des images de contact. Pour une prise longue, répéter le contrôle à la fin.

Les menus sont documentés dans le [guide Sony TC/UB](https://helpguide.sony.net/ilc/2220/v1/fr/contents/TP1000877570.html) et le [guide de connexion USB](https://helpguide.sony.net/ilc/2220/v1/fr/contents/TP1000844284.html).

## Construire sur Mac

macOS 13 ou ultérieur. Utiliser Xcode avec le SDK macOS et le Camera Remote SDK Sony pour macOS. Le module et l’interface sont compilés pour Apple Silicon et Intel. Les bibliothèques Sony doivent contenir les deux architectures.

Dans le projet de travail de Valentin, lancer `./scripts/build.sh`. Dans un clone indépendant, préciser les trois chemins suivants. Le dossier des bibliothèques doit contenir libCr_Core.dylib et le sous-dossier CrAdapter avec le pilote USB Sony et libusb.

```sh
SONY_HEADERS="/chemin/CRSDK" \
SONY_RUNTIME="/chemin/crsdk" \
SONY_NOTICES="/chemin/notices.txt" \
./scripts/build.sh
```

Le dossier dist contient l’application, son ZIP et son empreinte SHA-256. L’application embarque ses dépendances et fonctionne hors ligne. Une compilation locale utilise une signature ad hoc.

## Distribution aux équipes par GitHub Releases

Pour une version distribuée, compiler avec le nom du dépôt cible, la version, une identité Apple Developer ID Application et un profil de notarisation déjà configurés sur le Mac de publication.

```sh
GITHUB_REPOSITORY="organisation/depot" VERSION="0.1.1" \
SIGN_IDENTITY="Developer ID Application: …" NOTARY_PROFILE="profil-notarisation" \
./scripts/build.sh
```

Après validation sur caméra, créer une release GitHub portant le tag correspondant (par exemple v0.1.1). Joindre le ZIP et le fichier .sha256 de dist. Les équipes téléchargent le ZIP, le décompressent et placent TC Sync dans Applications. Pour une mise à jour, la commande **TC Sync → Télécharger la dernière version…** ouvre la dernière release du dépôt renseigné à la compilation. Quitter l’ancienne application et la remplacer par la nouvelle.

Les sources du projet et le script de compilation peuvent être versionnés séparément du SDK. Les bibliothèques restent soumises aux conditions de distribution de Sony et des composants tiers. Les notices fournies à la compilation sont embarquées dans l’application.
