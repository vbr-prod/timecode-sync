# Module caméra Windows

`tc-camera.exe` est un programme Windows x64. Il reprend les opérations du module macOS en utilisant le SDK officiel Sony Camera Remote 2.02.00. Le réglage envoyé correspond à l’heure locale de Windows.

| Argument | Effet | Sortie de succès |
|---|---|---|
| `--check-access` | Détecte une seule FX30 USB, ouvre une session et lit son préréglage | `TC_ACCESS_OK` |
| `--sync` | Refuse une caméra qui enregistre, confirme Preset, Free Run et Durée, écrit puis relit le préréglage | `TC_OK HH:MM:SS:00` |
| `--self-test` | Vérifie l’encodage du timecode et les constantes utilisées, sans ouvrir de session | `TC_SELF_TEST_OK` |
| `--diagnose` | Charge le SDK et vérifie les symboles utilisés, sans ouvrir de session | `TC_SDK_OK` |

Le code de sortie est 0 en cas de succès, 1 pour une erreur avec `TC_ERROR` sur la sortie d’erreur et 2 pour des arguments invalides. Le texte est encodé en UTF-8. L’interface doit rechercher les marqueurs ci-dessus, car le SDK Sony peut également écrire ses journaux.

Le succès de synchronisation confirme la relecture du préréglage. La latence USB et l’horloge de la caméra imposent une vérification visuelle pour contrôler l’alignement à l’image près. La comparaison de l’application utilise 25 images par seconde.

## Construire sur Mac ou Linux

Installer une chaîne LLVM-MinGW x64, puis extraire le SDK Sony Windows obtenu auprès de Sony après acceptation de son contrat. Avec la distribution utilisée pour cette version, la commande est la suivante.

```sh
windows/camera/build.sh /chemin/SDK/simple /chemin/sortie/camera /chemin/llvm-mingw/bin/x86_64-w64-mingw32-clang++
```

Le helper incorpore son runtime C++. Il utilise les bibliothèques système UCRT de Windows 10/11 et charge dynamiquement Sony. Les objets du SDK sont alloués et libérés par le SDK. Les méthodes exportées C++ sont appelées avec les signatures x64 MSVC vérifiées dans `Cr_Core.dll`. Les interfaces de rappel utilisées n’ont ni héritage multiple ni destructeur virtuel.

Copier près du helper `Cr_Core.dll`, `monitor_protocol.dll`, `monitor_protocol_pf.dll` et le dossier `CrAdapter` de la distribution Sony. Installer le pilote USB Sony fourni et le runtime Microsoft Visual C++ x64 requis par les DLL Sony. Inclure les notices Sony, LLVM et MinGW avec l’application distribuée. Les binaires propriétaires et la chaîne de compilation restent hors du dépôt.

## Vérification

La construction a produit un fichier PE32+ x86-64. Les exports utilisés ont été contrôlés dans la distribution Sony Windows officielle. Le Mac de construction ne permet pas de lancer l’exécutable Windows. Sur Windows, lancer `--self-test`, puis `--diagnose`, puis `--check-access` avec une seule FX30 en Pdv à distance. Le test d’écriture `--sync` exige l’autorisation d’utiliser la caméra réelle. Confirmer le préréglage sur le boîtier et contrôler un rush avant d’utiliser cette version en prestation.
