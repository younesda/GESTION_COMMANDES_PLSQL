# Projet CO Retail — Système Intelligent de Gestion des Commandes (SIGC)

**Module** : Oracle PL/SQL
**Schéma** : CO – Customer Orders
**Base de données** : Oracle 19c et supérieur

---

## Schéma de la base de données

```
customers ──────┐
                ├──> orders ──────> order_items ──> products
stores ─────────┘         │               │
                          │               └──> shipments
inventory ──> products    └──────────────> shipments
```

### Tables

| Table | Description |
|-------|-------------|
| `customers` | Clients (id, email, nom complet) |
| `stores` | Magasins physiques et en ligne |
| `products` | Produits (prix, image, détails JSON) |
| `orders` | Commandes (client, magasin, statut) |
| `order_items` | Lignes de commande (produit, quantité, prix) |
| `shipments` | Expéditions (adresse de livraison, statut) |
| `inventory` | Stock par produit et par magasin |

### Statuts de commande
`OPEN` → `PAID` → `SHIPPED` → `COMPLETE`
`OPEN` → `CANCELLED`
`COMPLETE` → `REFUNDED`

### Statuts d'expédition
`CREATED` → `SHIPPED` → `IN-TRANSIT` → `DELIVERED`

---

## Fichiers du projet

| Fichier | Rôle |
|---------|------|
| `co_create.sql` | Création du schéma (tables, vues, index, contraintes) |
| `co_populate.sql` | Insertion des données de test (fourni Oracle) |
| `lot1.sql` | SQL avancé — analyses métier |
| `lot2.sql` | PL/SQL — procédures métier (package) |
| `lot3.sql` | PL/SQL — fonctions métier réutilisables |
| `lot4.sql` | PL/SQL — triggers intelligents + table d'audit |
| `lot5.sql` | PL/SQL — curseurs et rapport mensuel |
| `lot_bonus.sql` | Bonus expert — vue matérialisée, PRAGMA, EXPLAIN PLAN |

---

## LOT 1 — SQL Avancé

**Fichier** : `lot1.sql`

Requêtes d'analyse métier :

1. **Top 10 clients par CA** — `SUM`, `ORDER BY`, `FETCH FIRST`
2. **CA mensuel par magasin** — `TO_CHAR`, `GROUP BY`
3. **Produits les plus vendus** — `JOIN`, `SUM`, `ORDER BY`
4. **Produits jamais commandés** — `NOT EXISTS` (sous-requête corrélée)
5. **Commandes livrées en retard** — `JOIN` multi-tables, filtre sur date et statut
6. **Commandes jamais expédiées** — `NOT EXISTS` sur `shipment_id`
7. **Taux de rotation du stock** — `WITH` (CTE), `LEFT JOIN`, calcul ratio

**Concepts** : `JOIN`, `GROUP BY`, `HAVING`, CTE (`WITH`), fonctions analytiques, sous-requêtes corrélées.

---

## LOT 2 — Procédures Métier

**Fichier** : `lot2.sql`
**Package** : `PKG_ORDER_MGMT`

### `proc_create_order(p_customer_id, p_store_id, p_items, p_order_id OUT)`
- Vérifie l'existence du client et du magasin
- Vérifie la disponibilité du stock pour chaque article
- Crée la commande (`orders`) et les lignes (`order_items`)
- Met à jour les stocks (`inventory`)
- `COMMIT` en cas de succès, `ROLLBACK` en cas d'erreur

### `proc_ship_order(p_order_id, p_delivery_address, p_shipment_id OUT)`
- Vérifie que la commande est expédiable (statut `OPEN` ou `PAID`)
- Crée l'enregistrement dans `shipments`
- Associe les articles à l'expédition
- Passe le statut de la commande à `SHIPPED`

---

## LOT 3 — Fonctions Métier

**Fichier** : `lot3.sql`

| Fonction | Paramètres | Retour |
|----------|-----------|--------|
| `fn_customer_ltv` | `customer_id` | CA total du client (hors annulé/remboursé) |
| `fn_order_total` | `order_id` | Montant total d'une commande |
| `fn_stock_status` | `product_id`, `store_id` | `EN STOCK` / `STOCK BAS` / `RUPTURE` / `NON RÉFÉRENCÉ` |

Ces fonctions sont appelables directement dans des requêtes SQL et dans les procédures/triggers PL/SQL.

---

## LOT 4 — Triggers Intelligents

**Fichier** : `lot4.sql`

### Table d'audit créée
```sql
orders_audit (audit_id, order_id, old_status, new_status, changed_by, changed_at)
```

### Triggers

| Trigger | Événement | Rôle |
|---------|-----------|------|
| `trg_check_stock` | `BEFORE INSERT ON order_items` | Bloque si stock insuffisant |
| `trg_update_inventory` | `AFTER INSERT ON order_items` | Décrémente le stock automatiquement |
| `trg_audit_order_status` | `AFTER UPDATE OF order_status ON orders` | Enregistre chaque changement de statut |
| `trg_protect_customer` | `BEFORE DELETE ON customers` | Interdit la suppression d'un client avec des commandes |

> **Note** : `trg_check_stock` (BEFORE) et `trg_update_inventory` (AFTER) sont complémentaires — le premier bloque, le second agit.

---

## LOT 5 — Curseurs

**Fichier** : `lot5.sql`

### `proc_monthly_report(p_annee, p_mois)`

Rapport mensuel généré via curseur explicite :

- **CA total** du mois
- **Nombre de commandes** traitées
- **Top client** (basé sur `fn_customer_ltv`)
- **Top produit** (quantité vendue)

**Concepts obligatoires utilisés** :
- Curseur explicite (`CURSOR ... IS`)
- `%ROWTYPE` pour typer la variable de ligne
- `%NOTFOUND` pour contrôler la boucle de fetch
- `%ROWCOUNT` pour détecter l'absence de données
- `%ISOPEN` pour fermeture sécurisée en cas d'exception

---

## BONUS EXPERT

**Fichier** : `lot_bonus.sql` (éléments nouveaux)
**Fichiers existants** (éléments déjà intégrés dans les lots)

| Bonus | Statut | Où |
|-------|--------|----|
| **Package `PKG_ORDER_MGMT`** | ✅ Fait | `lot2.sql` |
| **Simulation de rollback métier** | ✅ Fait | `lot2.sql` — bloc `EXCEPTION` + `ROLLBACK` dans les deux procédures |
| **Vue matérialisée du CA journalier** | ✅ Fait | `lot_bonus.sql` — `mv_ca_journalier` avec index et rafraîchissement |
| **Gestion des erreurs avec `PRAGMA EXCEPTION_INIT`** | ✅ Fait | `lot_bonus.sql` — package `PKG_EXCEPTIONS` + procédure `proc_passer_commande_securisee` |
| **Optimisation (index + EXPLAIN PLAN)** | ✅ Fait | `lot_bonus.sql` — 4 index complémentaires + `EXPLAIN PLAN` sur 3 requêtes clés |

### Détail des bonus dans `lot_bonus.sql`

**1. Vue matérialisée `mv_ca_journalier`**
- CA par jour et par magasin, hors commandes annulées/remboursées
- `BUILD IMMEDIATE` : calculée dès la création
- `REFRESH COMPLETE ON DEMAND` : mise à jour via `DBMS_MVIEW.REFRESH`
- Index `mv_ca_jour_i` pour accélérer les filtres par date

**2. `PRAGMA EXCEPTION_INIT` — package `PKG_EXCEPTIONS`**
- Associe un nom lisible à chaque code d'erreur applicatif (`-20001` à `-20020`)
- Procédure `proc_passer_commande_securisee` : exemple d'interception par nom d'exception

**3. Optimisation — index complémentaires**

| Index | Table | Colonne(s) | Utilité |
|-------|-------|-----------|---------|
| `orders_status_i` | `orders` | `order_status` | Filtres sur statut (LOT 1, LOT 4) |
| `orders_tms_i` | `orders` | `order_tms` | Filtres par date (LOT 1, LOT 5) |
| `shipments_status_i` | `shipments` | `shipment_status` | Filtres livraisons en retard |
| `order_items_qty_price_i` | `order_items` | `product_id, quantity, unit_price` | Calculs de CA |

**4. `EXPLAIN PLAN`** sur 3 requêtes : top clients, CA mensuel, vue matérialisée

---

## Ordre d'exécution recommandé

```sql
-- 1. Créer le schéma
@co_create.sql

-- 2. Insérer les données
@co_populate.sql

-- 3. Créer les fonctions (utilisées par lot2, lot4, lot5)
@lot3.sql

-- 4. Créer les triggers (utilisent les fonctions du lot3)
@lot4.sql

-- 5. Créer le package de procédures
@lot2.sql

-- 6. Créer la procédure de rapport
@lot5.sql

-- 7. Appliquer les bonus (vue matérialisée, PRAGMA, index)
@lot_bonus.sql

-- 8. Exécuter les requêtes d'analyse
@lot1.sql
```

---

## Choix techniques

- **Package PL/SQL** (LOT 2) : regroupe les procédures métier dans un seul objet pour faciliter la maintenance et le contrôle des droits d'accès.
- **Fonctions autonomes** (LOT 3) : séparées du package pour être appelables directement dans des requêtes SQL (`SELECT fn_order_total(...) FROM ...`).
- **Triggers BEFORE/AFTER** (LOT 4) : le trigger `BEFORE` empêche l'insertion invalide avant qu'elle ne se produise ; le trigger `AFTER` agit sur les données une fois l'insertion validée.
- **Curseur explicite** (LOT 5) : choisi plutôt qu'un curseur implicite pour un contrôle complet du cycle de vie (`OPEN`, `FETCH`, `CLOSE`) et l'utilisation des attributs `%FOUND`/`%NOTFOUND`.
- **ROLLBACK sur exception** : toutes les procédures annulent la transaction en cas d'erreur pour garantir la cohérence des données.
- **Vue matérialisée** (BONUS) : pré-calcule le CA journalier pour éviter de recalculer des agrégats coûteux à chaque requête de reporting.
- **PRAGMA EXCEPTION_INIT** (BONUS) : rend le code appelant plus lisible en interceptant les erreurs métier par leur nom plutôt que par leur numéro.
