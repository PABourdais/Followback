# Reprendre le projet

Guide pour travailler sur FollowBack depuis un nouveau Mac. Pour l'utilisation de l'app, voir le [README](README.md).

## Installation

Prérequis : macOS 14 ou plus, et Xcode 16 ou plus (ouvert une fois pour terminer son installation). Aucune autre dépendance.

Le dépôt est public : le cloner ne demande aucun compte. Pour envoyer des modifications, connecte ce Mac à GitHub, par exemple avec `brew install gh`, `gh auth login` puis `gh auth setup-git`.

```bash
git clone https://github.com/PABourdais/Followback.git
cd Followback

# Identité des commits, pour ce projet seulement
git config user.name "Ton nom"
git config user.email "ton-email-perso"

swift test
./scripts/build-app.sh
open build/FollowBack.app
```

Pour travailler dans Xcode : `open Package.swift`, puis choisir le schéma `FollowBack`.

## Organisation du code

| Chemin | Rôle |
|---|---|
| `Sources/FollowCore/Models.swift` | Comptes, calcul de « ne suit pas en retour », marques « Gardé » et « Fait » |
| `Sources/FollowCore/ImportHistory.swift` | Comparaison entre deux imports, alertes et vérification des « Fait » |
| `Sources/FollowCore/ExportSchedule.swift` | Dates des rappels mensuels |
| `Sources/FollowCore/ExportParser.swift` | Lecture de l'export Instagram (ZIP ou dossier) |
| `Sources/FollowCore/StateStore.swift` | Sauvegarde locale en JSON |
| `Sources/FollowBack/` | Interface SwiftUI, dont le tri rapide au clavier (`ReviewView.swift`) |
| `Tests/FollowCoreTests/` | Tests, avec des données fictives |
| `scripts/build-app.sh` | Construit `build/FollowBack.app`, signée pour un usage local |
| `scripts/make-icon.sh` | Régénère `AppIcon.icns` après une modification de `AppIcon.svg` |

## Choix à garder en tête

- **Pas de connexion à Instagram.** L'API officielle ne donne ni les listes de followers, ni l'unfollow. Passer par les API privées est contraire aux CGU et peut faire suspendre le compte. L'app lit donc l'export officiel, et l'unfollow se fait à la main.
- **Une erreur plutôt qu'une liste fausse.** Si une entrée de l'export n'est pas reconnue, l'import échoue au lieu de l'ignorer.
- **Le pseudo change de place selon l'âge de l'export** : `value`, `title` ou seulement `href`. Le parseur gère les trois.

## Données

Rien n'est synchronisé entre les ordinateurs. Pour retrouver ta liste et tes marques, copie ce fichier depuis l'ancien Mac, app fermée :

```
~/Library/Application Support/FollowBack/state.json
```

Ne commite jamais d'export Instagram : il contient les pseudos d'autres personnes. Les `.zip` et les dossiers `instagram-*` sont déjà ignorés par git.

## Reste à faire

- [ ] Vérifier l'interface avec une liste remplie : glisser-déposer, tri, recherche, sélection multiple.
- [ ] Rendre les points de l'icône plus lisibles en 16 px.
- [ ] Avant toute diffusion : changer les couleurs de l'icône, trop proches de celles d'Instagram, et prévoir la signature et la notarisation Apple.
