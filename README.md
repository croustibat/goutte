<p align="center"><img src="docs/icone.png" width="128" alt=""></p>

# Goutte

**Une barre de recherche en verre pour macOS, qui lâche ses boutons comme des gouttes d'eau.**
Elle lance vos apps, garde votre presse-papier, calcule et crée des mots de passe, sans toucher la souris.

[Installation](#installation) · [Clavier](#clavier) · [Vie privée](#vie-privée) · [English](#english)

![La barre s'ouvre, deux ronds s'en détachent, puis un calcul tapé affiche son résultat](docs/barre.gif)

## Pourquoi

Dans macOS 26, les boutons de Spotlight se détachaient de la barre comme des bulles d'eau.
macOS 27 a changé la barre. Goutte reprend cette animation, et ne fait que quatre choses.

## Ce qu'elle fait

- **Apps** : tapez quelques lettres ou des initiales, Entrée lance l'app. Les plus utilisées remontent.
- **Presse-papier** : textes, images et fichiers copiés, avec un aperçu complet. Taper cherche
  dans l'historique, Entrée colle dans l'app d'avant.
- **Calculs** : `12x8`, `(3,5+2)/4`, `2^10`, `100+20%`. Le résultat s'affiche en direct, Entrée le colle.
- **Mots de passe** : `mdp` en crée un, Entrée le colle. La longueur (de 8 à 64) et les caractères
  spéciaux se règlent juste en dessous, et Goutte retient vos choix. `mdp 32` marche aussi.

![L'historique du presse-papier : la liste des copies à gauche, la copie choisie en entier à droite](docs/presse-papier.png)

## Installation

Il faut un Mac Apple Silicon sous **macOS 27**, Xcode 27 et [XcodeGen](https://github.com/yonaskolb/XcodeGen).
Il n'y a pas encore d'app à télécharger : elle se compile en une commande.

```bash
brew install xcodegen
git clone https://github.com/croustibat/goutte && cd goutte
./script/build_and_run.sh
```

Le script compile, lance les tests, installe Goutte dans `/Applications` et l'ouvre. Une goutte apparaît
dans la barre des menus, et Goutte s'ajoute aux apps lancées au démarrage (Réglages Système > Général >
Ouverture et extensions pour l'en retirer).

À régler une fois :

1. **Raccourcis** : au premier lancement, Goutte montre les siens et prévient si macOS les utilise déjà.
   Choisissez une ligne et tapez une autre combinaison, ou libérez celle-ci dans Réglages Système >
   Clavier > Raccourcis clavier (« Méthodes de saisie » ou « Spotlight »).
2. **Presse-papier** : si macOS bloque la lecture, Goutte le dit et Entrée ouvre le bon réglage.
3. **Accessibilité** : macOS la demande au premier collage. Sans elle, la copie attend dans le
   presse-papier et vous la collez avec ⌘V.

Sans certificat « Apple Development » dans votre trousseau, macOS redemande ces autorisations après
chaque compilation.

## Clavier

| Touche | Effet |
|---|---|
| ⌃ Espace | ouvre ou ferme la barre (réglable) |
| ⌃⇧ Espace | ouvre directement le presse-papier (réglable) |
| ⌘, | change ces deux raccourcis, barre ouverte |
| Tab ou → | passe d'un rond à l'autre (⇧ Tab ou ← en arrière) |
| ⌘1, ⌘4 | toutes les apps, presse-papier |
| ↑ ↓ | parcourt la liste |
| ← →, Tab | sur un mot de passe : change la longueur, enlève ou remet les caractères spéciaux |
| Entrée | lance l'app, colle la copie, le résultat ou le mot de passe |
| fn ↑, fn ↓ | fait défiler un texte long dans l'aperçu |
| ⌘⌫ | supprime la copie choisie |
| Échap | revient à la barre, puis la ferme |

## Vie privée

Goutte ne se connecte jamais à Internet. L'historique reste sur votre Mac, dans
`~/Library/Application Support/Goutte`, hors de Time Machine.

- Il garde au plus 1 000 copies, 30 jours et 500 Mo.
- Les copies marquées confidentielles par les gestionnaires de mots de passe sont ignorées.
- Les mots de passe créés par Goutte n'y entrent jamais et ne partent pas vers vos autres appareils.
  Ils restent dans le presse-papier jusqu'à la copie suivante : enregistrez-les dans votre gestionnaire.
- Il n'est **pas chiffré** : un mot de passe copié depuis une app qui ne le signale pas y est en clair.
  ⌘⌫ le supprime.
- Un fichier copié est gardé comme un lien : s'il est déplacé ou supprimé, il n'est plus collable.

## Désinstaller

Quittez Goutte depuis la barre des menus, puis supprimez `/Applications/Goutte.app` et
`~/Library/Application Support/Goutte`.

## English

Goutte (“drop” in French) is a Liquid Glass search bar for macOS 27 whose buttons split off like
water drops, as Spotlight's did in macOS 26. It launches apps, keeps a searchable clipboard history
(text, images, files), does quick maths and generates passwords (type `mdp`), all from the keyboard. Nothing leaves your Mac.

It needs Apple Silicon, Xcode 27 and XcodeGen; there is no download yet. Run `./script/build_and_run.sh`
to build, test and install it in `/Applications`. ⌃ Space opens the bar, ⌃⇧ Space the clipboard;
⌘, in the bar changes both. The interface is in French only for now.

## Licence

[MIT](LICENSE)
