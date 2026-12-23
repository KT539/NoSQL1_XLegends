# README

This README would normally document whatever steps are necessary to get the
application up and running.

Things you may want to cover:

* Ruby version

* System dependencies

* Configuration

* Database creation

* Database initialization

* How to run the test suite

* Services (job queues, cache servers, search engines, etc.)

* Deployment instructions

* ...


# XLegend

## Configuration et initialisation de MongoDB

### Architecture

[compose.yaml](compose.yaml) définit un replica set MongoDB 8.0 nommé `rs0` avec trois nœuds et un volume nommé indépendant par nœud.

| Conteneur | Port | Volume |
|---|---:|---|
| `xlegend-mongo1` | `27017` | `mongo1` |
| `xlegend-mongo2` | `27018` | `mongo2` |
| `xlegend-mongo3` | `27019` | `mongo3` |

Le Primary reçoit les écritures, que les deux secondaires répliquent automatiquement. L’élection d’un Primary et la confirmation des écritures en mode `majority` nécessitent deux nœuds sur trois. Le replica set permet les transactions multi-documents.

En développement et en test, [config/mongoid.yml](config/mongoid.yml) cible respectivement `xlegend_development` et `xlegend_test`. Mongoid lit sur le Primary et applique le niveau `majority` aux lectures et aux écritures. Ce choix CP (cohérence et tolérance au partitionnement) privilégie la cohérence en cas de partition. Sans majorité, les écritures deviennent indisponibles.

La configuration MongoDB sans authentification est réservée au développement local.

### Docker Desktop sous Windows

Le fichier Compose utilise `network_mode: host`. Avec Docker Desktop **4.34 ou supérieur**, ouvrez **Settings → Resources → Network**, cochez **Enable host networking**, puis cliquez sur **Apply & restart**. [Documentation Docker](https://docs.docker.com/engine/network/drivers/host/#docker-desktop)

Sans ce réglage, les conteneurs peuvent démarrer alors que les connexions depuis Windows échouent avec `ECONNREFUSED`.

Si un ancien conteneur nommé `mongodb` occupe le port `27017`, identifiez-le puis arrêtez-le.

```powershell
docker ps -a
docker stop mongodb
```

### Démarrage du replica set

Depuis la racine du projet, lancez les trois instances. Compose crée leurs volumes nommés si nécessaire.

```bash
docker compose up -d
docker compose ps
```


### Connexion MongoDB

Utilisez cette URI pour vous connecter au replica set, notamment avec MongoDB Compass.

```text
mongodb://localhost:27017,localhost:27018,localhost:27019/?replicaSet=rs0
```

### Initialisation de la base

Une fois le replica set prêt, exécutez ces commandes une seule fois depuis la racine du projet. Mongoid utilise le replica set et MongoDB réplique les modifications sur les autres nœuds. Mongoid ne nécessite pas de migrations de schéma traditionnelles. [Documentation Mongoid](https://www.mongodb.com/docs/mongoid/current/integrations-tools/rails-integration/#rake-tasks)

```bash
  rails db:create_indexes
  rails db:seed
```

Le seeder principal [db/seeds.rb](db/seeds.rb) importe les catalogues JSON de [db/seeds/](db/seeds/). Il identifie chaque collection par le nom du jeu et chaque carte par son numéro dans ce jeu. L’import est idempotent et met à jour les entrées existantes sans les dupliquer.

Pour ajouter des cartes, attribuez-leur de nouveaux numéros dans le JSON du jeu. Pour ajouter une collection, créez son catalogue JSON et référencez-le dans `db/seeds.rb`. Conservez les numéros des cartes existantes, puis relancez `db:seed` sans réinitialiser la base.

### Comptes et rôles

Chaque compte a un rôle : `player` (par défaut) ou `admin`. Les admins accèdent à la page `/admin/users`, qui permet de réinitialiser le mot de passe d’un joueur.

En développement et en test, le seed crée trois comptes de démonstration, tous avec le mot de passe `password` :

| Pseudonyme | Rôle |
|---|---|
| `alice` | `player` |
| `bob` | `player` |
| `admin` | `admin` |

Le rôle admin ne s’attribue jamais depuis l’application. Pour changer le rôle d’un compte, lancez depuis la racine du projet :

```bash
 rails "xlegend:set_role[alice,admin]"
 rails "xlegend:set_role[alice,player]"
```

Les guillemets sont nécessaires, car certains shells (zsh notamment) interprètent les crochets. Le pseudonyme ne tient pas compte de la casse et le changement s’applique dès la requête suivante, sans reconnexion.

Le seed donne aussi le rôle `player` aux comptes créés avant l’ajout des rôles. Après la récupération de cette fonctionnalité, relancez `rails db:seed` une fois.

### Sessions

Chaque connexion crée un document dans la collection `user_sessions`. Le cookie du navigateur ne contient que l’identifiant de ce document.

- Une session expire après 2 heures sans activité (`UserSession::IDLE_TIMEOUT`). Un index TTL sur `last_seen_at` laisse MongoDB supprimer lui-même les sessions expirées.
- Les admins voient toutes les sessions actives sur `/admin/sessions` et peuvent les révoquer. La réinitialisation d’un mot de passe révoque aussi toutes les sessions du joueur.

Mongoid ne crée pas les index automatiquement. Après la récupération de cette fonctionnalité, lancez une fois :

```bash
 rails db:create_indexes
```

Sans cette commande, l’application refuse quand même les sessions expirées, mais MongoDB ne les supprime jamais de la base. Si `IDLE_TIMEOUT` change, supprimez puis recréez les index (`rails db:remove_indexes db:create_indexes`), car MongoDB conserve l’ancienne durée.

### Réinitialisation des données de développement

**Attention** — Cette opération supprime toutes les données de développement, y compris les comptes et les inventaires.

Depuis la racine du projet, vérifiez l’environnement et la base ciblés.

```bash
 rails runner 'puts Rails.env; puts Mongoid.default_client.database.name'
```

Poursuivez uniquement si la commande affiche `development` et `xlegend_development`.

```bash
 rails db:drop
 rails db:create_indexes
 rails db:seed
```

### Commandes Docker utiles

| Commande | Description |
|---|---|
| `docker compose up -d` | Démarrer les services en arrière-plan |
| `docker compose ps` | Afficher l’état des services |
| `docker compose stop` | Arrêter les services |
| `docker compose start` | Relancer les services arrêtés |
| `docker compose restart` | Redémarrer les services |
| `docker compose down` | Supprimer les conteneurs en conservant les volumes nommés |
| `docker compose logs -f` | Suivre les journaux des services |
| `docker compose down -v` | Supprimer les conteneurs et leurs volumes |

**Attention** — `docker compose down -v` efface les données MongoDB stockées dans les trois volumes du projet, y compris les bases de développement et de test.
