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

## Limites

- La liste date du jour de l'export. Pour la rafraîchir, importe un nouvel export (les marques sont conservées).
- Une période plus courte que « Depuis le début » donne une liste fausse.

## Données

Tout est dans `~/Library/Application Support/FollowBack/state.json`. Supprime ce fichier pour repartir de zéro.

## Développement

Installation sur un nouveau Mac, organisation du code et reste à faire : [DEVELOPMENT.md](DEVELOPMENT.md).
