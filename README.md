<h1 align="center">FollowBack</h1>

<p align="center">
  <img src="Resources/AppIcon.svg" width="128" alt="Logo FollowBack">
</p>

<p align="center">
  App macOS qui liste les comptes Instagram que tu suis et qui ne te suivent pas en retour.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14%2B-blue" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Swift-6.0-orange" alt="Swift 6.0">
</p>

Elle lit l'export officiel d'Instagram : pas de connexion au compte, pas de scraping, aucune donnée envoyée. L'unfollow se fait à la main sur le profil ouvert dans le navigateur.

## Utilisation

```bash
./scripts/build-app.sh
open build/FollowBack.app
```

1. Dans l'Espace Comptes Instagram, demande un export de tes informations : « Followers et suivi(e)s », format **JSON**, période **Depuis le début**.
2. Dépose le ZIP reçu dans l'app.
3. Pour chaque compte : « Ouvrir le profil », unfollow sur Instagram, puis « Fait ». Ou « Garder » pour l'écarter de la liste.

## Tri rapide

L'onglet **Tri rapide** montre un compte à la fois, au clavier :

| Touche | Action |
|---|---|
| `O` | Ouvrir le profil |
| `F` | Fait (après l'unfollow sur Instagram) |
| `G` | Garder |
| `P` | Passer, pour y revenir à la fin |
| `⌘Z` | Annuler la dernière marque |

Il affiche aussi ta progression et le nombre de comptes marqués « Fait » dans la journée. À partir de 100, l'app conseille une pause : Instagram peut ignorer ou bloquer des unfollows trop nombreux. Ce seuil est une simple précaution, Instagram ne publie pas sa limite.

## Fans

L'onglet **Fans** liste les comptes qui te suivent et que tu ne suis pas.

## Suivre les changements

Importe un nouvel export de temps en temps : l'onglet **Historique** le compare au précédent.

- **Followers perdus**, nouveaux followers et pseudos changés. Un compte suivi qui change de pseudo garde sa marque.
- **« Fait » vérifiés** : un compte marqué « Fait » mais encore suivi dans un export plus récent revient dans « À traiter ».
- **Courbe des followers**, à partir de deux imports.
- **Rappel mensuel**, à activer en haut de l'onglet : une notification t'invite à demander un nouvel export. Un bandeau s'affiche aussi dans l'app quand le dernier a plus d'un mois.
- **Export douteux** : l'app demande confirmation au premier import, puis si des followers manquent en masse ou si l'export est plus ancien que le précédent.

## Limites

- Un follower perdu a pu t'unfollow, te bloquer ou désactiver son compte : l'export ne fait pas la différence.

- La liste date du jour de l'export. Pour la rafraîchir, importe un nouvel export (les marques sont conservées).
- Une période plus courte que « Depuis le début » donne une liste fausse.

## Données

Tout est dans `~/Library/Application Support/FollowBack/state.json`. Avant chaque import, l'app en garde une copie dans `state.backup.json`. Supprime les deux fichiers pour repartir de zéro.

## Développement

Installation sur un nouveau Mac, organisation du code et reste à faire : [DEVELOPMENT.md](DEVELOPMENT.md).
