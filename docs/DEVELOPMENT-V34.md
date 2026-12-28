# V34 — correction des portraits russes

Ce correctif visuel de la Community Patch non officielle conserve la V33 (traduction française), les rosters, les éléments de gameplay et les fichiers de mod d'origine.

## Ce qui a changé

Huit identifiants de gardes lituaniens et chasseurs de la garde russes utilisaient les mêmes images sibériennes alors que leurs références explicites de personnage désignent des portraits différents. Les huit cartes utilisent désormais les portraits natifs exacts de leurs propres membres. Les mêmes identifiants et références existent dans les modes Conquête et Escarmouche.

- 110 IDs d'infanterie russe non ambigus revus individuellement ; 8 erreurs corrigées, 102 conservés.
- Un identifiant réutilisé avec deux définitions d'acteurs différentes reste non modifié ; aucune attribution hasardeuse.
- 3 formats UI × 4 états × 8 cartes = 96 images. Les formats natifs 112×140, 144×72 et 112×48, l'alpha, les bordures, les références EBM et les teintes d'état sont conservés.
- 327 fichiers de paquet, 326 SHA-256 inchangés. Seule l'archive interface.pak change.
- 49 988 entrées ZIP, dont 96 remplacées, 49 892 conservées ; les records locaux bruts, contenus décompressés et métadonnées fixes ont été vérifiés.

Les répétitions réellement dues aux mêmes portraits natifs entre époques ou régiments n'ont pas été artificiellement supprimées. Les 56 identifiants visuels précédemment non résolus restent distincts de ce lot.

## Validation réelle

Test local dans Conquête russe au jour 1 : quatre cartes Lithuanian et quatre Jaeger distinctes visibles, avec bordure ; les améliorations de localisation française V33 (officiers, tchèques, fusiliers) restaient visibles. En Escarmouche locale sur Namur en fin de guerre, doctrine polyvalente, aperçu onglet III : cartes horizontales Jaeger et LtU distinctes ; onglet II : libellés tchèques traduits. Aucun match n'a été lancé ni campagne sauvegardée. Le jeu a été fermé et le profil initial restauré. Cette vérification concerne l'affichage, pas une validation complète de gameplay ou des dix langues en temps réel.

## Reproductibilité

Paquet V33 : archive SHA-256 9a61429dc95afe8417be00b17e8cb66ae6925bcd23155244c652ab483777cd6b.
Paquet V34 : archive SHA-256 ff09754f83caf3e826c898ab5a8132ea50533030c592f54720dfbc02da7badc6.

Le script portable en lecture seule `verify-v34-portraits.py BASE_PACKAGE CANDIDATE_PACKAGE` utilise uniquement la bibliothèque standard Python et vérifie l'archive et le paquet. Les chemins fournis doivent désigner les deux dossiers contenant resource/interface.pak. Les ressources d'art d'origine ne font pas partie de cette note ou du vérificateur.
