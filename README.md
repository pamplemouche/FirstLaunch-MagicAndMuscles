# First Launch : Magic and Muscles — prototype menu

Prototype SwiftUI du menu d'accueil, de la configuration du personnage
(customisation : nom, taille, musculature, endurance, affinité magique,
couleur, connexion Game Center dès le début) et du pacte final.

Le pacte est écrit dans le stéréotype de l'écriture de médecin : illisible.
Le joueur le signe au doigt sans savoir ce qu'il a signé. Le texte réel du
pacte, dans le code, énonce les vraies règles de la malédiction.

## Lancer sur le Mac

```bash
cd ~/FirstLaunchMagicAndMuscles && xcodegen generate && open FirstLaunch.xcodeproj
```

Puis dans Xcode : Signing & Capabilities → Automatically manage signing +
ton équipe, choisir ton iPhone comme destination, Run (⌘R).

Concept complet : voir le document de concept du jeu.
