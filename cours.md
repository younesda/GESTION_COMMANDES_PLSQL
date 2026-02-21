# Cours Oracle PL/SQL — Projet CO Retail

Ce cours explique tous les concepts utilisés dans le projet,
dans l'ordre logique d'apprentissage.

---

# PARTIE 1 — SQL AVANCÉ

---

## 1.1 Les JOIN

Un `JOIN` permet de **combiner des lignes de plusieurs tables** en les reliant par une colonne commune.

### INNER JOIN (le plus courant)
Ne retourne que les lignes qui ont une correspondance dans les deux tables.

```sql
-- Qui a passé des commandes ?
SELECT c.full_name, o.order_id
FROM customers c
JOIN orders o ON o.customer_id = c.customer_id;
```
> Si un client n'a jamais commandé, il n'apparaît pas.

### LEFT JOIN
Retourne toutes les lignes de la table de gauche, même sans correspondance à droite.

```sql
-- Tous les clients, même ceux sans commande
SELECT c.full_name, o.order_id
FROM customers c
LEFT JOIN orders o ON o.customer_id = c.customer_id;
```
> Les clients sans commande auront `NULL` dans `order_id`.

### CROSS JOIN
Combine chaque ligne de la première table avec chaque ligne de la seconde.

```sql
-- Toutes les combinaisons produit × magasin
SELECT p.product_name, s.store_name
FROM products p
CROSS JOIN stores s;
```

### JOIN sur plusieurs tables (chaîné)
```sql
-- Client → Commande → Lignes → Produit
SELECT c.full_name, p.product_name, oi.quantity
FROM customers c
JOIN orders o      ON o.customer_id = c.customer_id
JOIN order_items oi ON oi.order_id  = o.order_id
JOIN products p    ON p.product_id  = oi.product_id;
```

---

## 1.2 GROUP BY et fonctions d'agrégat

`GROUP BY` regroupe les lignes qui ont la même valeur dans une colonne,
pour pouvoir calculer des totaux, moyennes, etc.

### Fonctions d'agrégat

| Fonction | Rôle |
|----------|------|
| `SUM(col)` | Somme |
| `COUNT(col)` | Nombre de lignes |
| `AVG(col)` | Moyenne |
| `MAX(col)` | Valeur maximale |
| `MIN(col)` | Valeur minimale |

```sql
-- CA total par client
SELECT c.full_name, SUM(oi.quantity * oi.unit_price) AS CA
FROM customers c
JOIN orders o       ON o.customer_id = c.customer_id
JOIN order_items oi ON oi.order_id   = o.order_id
GROUP BY c.full_name;   -- une ligne par client
```

### HAVING — filtrer après GROUP BY
`WHERE` filtre les lignes AVANT le regroupement.
`HAVING` filtre les groupes APRÈS le regroupement.

```sql
-- Uniquement les clients ayant un CA > 1000
SELECT c.full_name, SUM(oi.quantity * oi.unit_price) AS CA
FROM customers c
JOIN orders o       ON o.customer_id = c.customer_id
JOIN order_items oi ON oi.order_id   = o.order_id
GROUP BY c.full_name
HAVING SUM(oi.quantity * oi.unit_price) > 1000;
```

---

## 1.3 Sous-requêtes et NOT EXISTS

Une **sous-requête** est une requête imbriquée dans une autre.

### NOT EXISTS — trouver les absences
Retourne les lignes pour lesquelles la sous-requête ne trouve aucun résultat.

```sql
-- Produits jamais commandés
SELECT p.product_name
FROM products p
WHERE NOT EXISTS (
    SELECT 1
    FROM order_items oi
    WHERE oi.product_id = p.product_id  -- lien avec la requête externe
);
```
> Pour chaque produit, Oracle vérifie si une ligne existe dans `order_items`.
> Si aucune ligne n'existe → le produit est inclus dans le résultat.

---

## 1.4 CTE — Common Table Expressions (WITH)

Un `WITH` définit une **requête temporaire nommée** qu'on peut réutiliser.
C'est plus lisible qu'une sous-requête imbriquée.

```sql
-- Structure
WITH nom_cte AS (
    SELECT ...  -- requête intermédiaire
)
SELECT ...      -- requête principale qui utilise nom_cte
FROM nom_cte;
```

**Exemple — taux de rotation du stock :**
```sql
WITH ventes AS (
    SELECT product_id, SUM(quantity) AS quantite_vendue
    FROM order_items
    GROUP BY product_id
),
stock AS (
    SELECT product_id, SUM(product_inventory) AS stock_total
    FROM inventory
    GROUP BY product_id
)
SELECT
    p.product_name,
    v.quantite_vendue,
    s.stock_total,
    ROUND(v.quantite_vendue / s.stock_total, 2) AS taux_rotation
FROM products p
LEFT JOIN ventes v ON v.product_id = p.product_id
LEFT JOIN stock  s ON s.product_id = p.product_id;
```
> `ventes` et `stock` sont calculées une fois, puis utilisées dans le SELECT final.

---

## 1.5 Fonctions de date

```sql
TO_CHAR(date, 'YYYY-MM')     -- Convertit une date en texte : "2024-01"
TRUNC(date)                   -- Supprime l'heure : garde uniquement le jour
EXTRACT(YEAR FROM date)       -- Extrait l'année : 2024
EXTRACT(MONTH FROM date)      -- Extrait le mois : 1
SYSDATE                       -- Date et heure actuelles du serveur
SYSTIMESTAMP                  -- Date + heure + fuseau horaire
CAST(timestamp AS DATE)       -- Convertit un TIMESTAMP en DATE
```

**Exemple :**
```sql
-- Commandes passées il y a plus de 7 jours
WHERE CAST(o.order_tms AS DATE) < SYSDATE - 7
```

---

## 1.6 FETCH FIRST — limiter les résultats

```sql
-- Top 10 clients
SELECT c.full_name, SUM(oi.quantity * oi.unit_price) AS CA
FROM customers c
JOIN orders o       ON o.customer_id = c.customer_id
JOIN order_items oi ON oi.order_id   = o.order_id
GROUP BY c.full_name
ORDER BY CA DESC
FETCH FIRST 10 ROWS ONLY;  -- équivalent de LIMIT en MySQL
```

---

# PARTIE 2 — PL/SQL FONDAMENTAUX

PL/SQL = **Procedural Language / SQL**. C'est le langage de programmation
intégré à Oracle qui permet d'ajouter des conditions, boucles, variables, etc.

---

## 2.1 Structure de base d'un bloc PL/SQL

```sql
DECLARE
    -- Déclaration des variables
    v_nom    VARCHAR2(100);
    v_total  NUMBER := 0;   -- := est l'affectation en PL/SQL
BEGIN
    -- Code à exécuter
    SELECT full_name INTO v_nom
    FROM customers
    WHERE customer_id = 1;

    DBMS_OUTPUT.PUT_LINE('Client : ' || v_nom);  -- afficher un message

EXCEPTION
    -- Gestion des erreurs
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Aucun client trouvé.');
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('Erreur : ' || SQLERRM);
END;
/   -- le / exécute le bloc
```

### Types de variables courants

| Type | Utilisation |
|------|-------------|
| `VARCHAR2(n)` | Texte de longueur max n |
| `NUMBER` | Nombre décimal |
| `INTEGER` | Nombre entier |
| `DATE` | Date |
| `BOOLEAN` | Vrai/Faux |
| `table.colonne%TYPE` | Même type que la colonne (recommandé) |

### %TYPE — typage automatique
```sql
v_nom  customers.full_name%TYPE;   -- hérite du type de la colonne full_name
v_prix products.unit_price%TYPE;   -- hérite du type de unit_price
```
> Avantage : si le type de la colonne change en base, la variable s'adapte automatiquement.

---

## 2.2 Structures de contrôle

### IF / ELSIF / ELSE
```sql
IF v_stock = 0 THEN
    DBMS_OUTPUT.PUT_LINE('Rupture de stock');
ELSIF v_stock <= 10 THEN
    DBMS_OUTPUT.PUT_LINE('Stock bas');
ELSE
    DBMS_OUTPUT.PUT_LINE('En stock');
END IF;
```

### Boucle LOOP simple
```sql
LOOP
    -- code répété
    EXIT WHEN condition;  -- sortie de boucle
END LOOP;
```

### Boucle FOR
```sql
FOR i IN 1 .. 10 LOOP
    DBMS_OUTPUT.PUT_LINE('Itération : ' || i);
END LOOP;
```

---

## 2.3 SELECT INTO — lire une valeur dans une variable

```sql
DECLARE
    v_nom customers.full_name%TYPE;
BEGIN
    SELECT full_name INTO v_nom   -- stocke le résultat dans v_nom
    FROM customers
    WHERE customer_id = 5;

    DBMS_OUTPUT.PUT_LINE(v_nom);
END;
/
```
> ⚠️ `SELECT INTO` doit retourner **exactement une ligne**.
> - 0 ligne → exception `NO_DATA_FOUND`
> - 2+ lignes → exception `TOO_MANY_ROWS`

---

## 2.4 COMMIT et ROLLBACK

Oracle ne sauvegarde pas automatiquement les modifications.

| Commande | Effet |
|----------|-------|
| `COMMIT` | Valide et sauvegarde toutes les modifications depuis le dernier COMMIT |
| `ROLLBACK` | Annule toutes les modifications depuis le dernier COMMIT |

```sql
BEGIN
    INSERT INTO orders (...) VALUES (...);
    UPDATE inventory SET ...;

    COMMIT;  -- tout est sauvegardé

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;  -- tout est annulé en cas d'erreur
        RAISE;     -- propage l'erreur au code appelant
END;
```

---

# PARTIE 3 — PROCÉDURES ET FONCTIONS

---

## 3.1 Procédure stockée

Une procédure est un **bloc PL/SQL nommé et réutilisable** qui effectue des actions.
Elle ne retourne pas de valeur directement (elle peut avoir des paramètres `OUT`).

```sql
CREATE OR REPLACE PROCEDURE nom_procedure(
    p_param1  IN  TYPE,    -- paramètre en entrée
    p_param2  OUT TYPE     -- paramètre en sortie
) AS
    v_variable TYPE;
BEGIN
    -- code
    p_param2 := valeur;    -- affecter la valeur de sortie
END nom_procedure;
/
```

### Types de paramètres

| Mode | Rôle |
|------|------|
| `IN` | Valeur passée à la procédure (lecture seule) |
| `OUT` | Valeur renvoyée par la procédure |
| `IN OUT` | Passée ET modifiée |

### Appel d'une procédure
```sql
DECLARE
    v_order_id INTEGER;
BEGIN
    proc_create_order(
        p_customer_id => 10,
        p_store_id    => 2,
        p_order_id    => v_order_id   -- reçoit la valeur de retour
    );
END;
/
```

---

## 3.2 Fonction

Une fonction est comme une procédure, mais elle **retourne une valeur**
et peut être appelée directement dans une requête SQL.

```sql
CREATE OR REPLACE FUNCTION fn_order_total(
    p_order_id IN orders.order_id%TYPE
) RETURN NUMBER AS    -- type de la valeur retournée
    v_total NUMBER;
BEGIN
    SELECT NVL(SUM(quantity * unit_price), 0)
    INTO   v_total
    FROM   order_items
    WHERE  order_id = p_order_id;

    RETURN v_total;   -- valeur retournée
END fn_order_total;
/
```

### Utilisation dans une requête SQL
```sql
SELECT order_id, fn_order_total(order_id) AS Total
FROM orders;
```

### NVL — valeur par défaut si NULL
```sql
NVL(expression, valeur_si_null)

NVL(SUM(quantity), 0)  -- retourne 0 si SUM est NULL
```

---

## 3.3 Package

Un package est un **conteneur** qui regroupe plusieurs procédures et fonctions.
Il se compose de deux parties :

### Header (spécification — ce qui est visible de l'extérieur)
```sql
CREATE OR REPLACE PACKAGE PKG_ORDER_MGMT AS

    -- Déclaration des types
    TYPE t_item IS RECORD (
        product_id INTEGER,
        quantite   INTEGER
    );
    TYPE t_items IS TABLE OF t_item INDEX BY PLS_INTEGER;

    -- Déclaration des procédures (signature seulement)
    PROCEDURE proc_create_order(
        p_customer_id IN  customers.customer_id%TYPE,
        p_order_id    OUT orders.order_id%TYPE
    );

END PKG_ORDER_MGMT;
/
```

### Body (corps — le code réel)
```sql
CREATE OR REPLACE PACKAGE BODY PKG_ORDER_MGMT AS

    PROCEDURE proc_create_order(
        p_customer_id IN  customers.customer_id%TYPE,
        p_order_id    OUT orders.order_id%TYPE
    ) AS
    BEGIN
        -- code réel ici
    END proc_create_order;

END PKG_ORDER_MGMT;
/
```

### Appel depuis l'extérieur
```sql
PKG_ORDER_MGMT.proc_create_order(...);
```

---

## 3.4 RAISE_APPLICATION_ERROR

Permet de **déclencher une erreur personnalisée** avec un message clair.

```sql
RAISE_APPLICATION_ERROR(numéro, 'message');
-- numéro doit être entre -20000 et -20999
```

**Exemple :**
```sql
IF v_stock < p_quantite THEN
    RAISE_APPLICATION_ERROR(-20003, 'Stock insuffisant pour le produit ' || p_product_id);
END IF;
```

---

# PARTIE 4 — TRIGGERS

Un trigger est un **bloc PL/SQL qui s'exécute automatiquement**
en réponse à un événement sur une table (`INSERT`, `UPDATE`, `DELETE`).

---

## 4.1 Structure d'un trigger

```sql
CREATE OR REPLACE TRIGGER nom_trigger
    BEFORE|AFTER    -- quand s'exécute-t-il ?
    INSERT|UPDATE|DELETE  -- quel événement ?
    ON nom_table
    FOR EACH ROW    -- s'exécute pour chaque ligne concernée
DECLARE
    -- variables
BEGIN
    -- code
END nom_trigger;
/
```

---

## 4.2 :NEW et :OLD

Dans un trigger `FOR EACH ROW`, on accède aux valeurs de la ligne :

| Pseudo-variable | Signification |
|----------------|---------------|
| `:NEW.colonne` | Nouvelle valeur (après INSERT ou UPDATE) |
| `:OLD.colonne` | Ancienne valeur (avant UPDATE ou DELETE) |

```sql
-- Exemple : auditer un changement de statut
CREATE OR REPLACE TRIGGER trg_audit_order_status
AFTER UPDATE OF order_status ON orders
FOR EACH ROW
WHEN (OLD.order_status != NEW.order_status)  -- seulement si le statut change
BEGIN
    INSERT INTO orders_audit (order_id, old_status, new_status)
    VALUES (:NEW.order_id, :OLD.order_status, :NEW.order_status);
END;
/
```

---

## 4.3 BEFORE vs AFTER

| Timing | Quand | Utilisation typique |
|--------|-------|---------------------|
| `BEFORE` | Avant l'opération | Valider, bloquer, modifier les valeurs avant insertion |
| `AFTER` | Après l'opération | Mettre à jour d'autres tables, auditer |

```sql
-- BEFORE : bloquer si stock insuffisant
CREATE OR REPLACE TRIGGER trg_check_stock
BEFORE INSERT ON order_items
FOR EACH ROW
BEGIN
    -- si problème → RAISE_APPLICATION_ERROR annule l'INSERT
END;

-- AFTER : mettre à jour le stock après l'INSERT réussi
CREATE OR REPLACE TRIGGER trg_update_inventory
AFTER INSERT ON order_items
FOR EACH ROW
BEGIN
    UPDATE inventory SET product_inventory = product_inventory - :NEW.quantity
    WHERE product_id = :NEW.product_id;
END;
```

---

# PARTIE 5 — CURSEURS

Un curseur est un **pointeur sur le résultat d'une requête**.
Il permet de traiter les lignes une par une dans PL/SQL.

---

## 5.1 Curseur implicite vs explicite

| Type | Quand |
|------|-------|
| **Implicite** | Créé automatiquement par Oracle pour chaque `SELECT INTO` ou DML |
| **Explicite** | Déclaré manuellement pour parcourir plusieurs lignes |

---

## 5.2 Curseur explicite — cycle de vie

```sql
DECLARE
    -- 1. DÉCLARATION
    CURSOR cur_commandes IS
        SELECT order_id, order_status
        FROM orders
        WHERE order_status = 'OPEN';

    v_ligne cur_commandes%ROWTYPE;  -- variable du même type que le curseur

BEGIN
    -- 2. OUVERTURE — exécute la requête
    OPEN cur_commandes;

    -- 3. BOUCLE — lit les lignes une par une
    LOOP
        FETCH cur_commandes INTO v_ligne;  -- récupère la ligne suivante
        EXIT WHEN cur_commandes%NOTFOUND;  -- sort si plus de lignes

        DBMS_OUTPUT.PUT_LINE('Commande : ' || v_ligne.order_id);
    END LOOP;

    -- 4. FERMETURE — libère la mémoire
    CLOSE cur_commandes;
END;
/
```

---

## 5.3 Attributs du curseur

| Attribut | Valeur | Signification |
|----------|--------|---------------|
| `%FOUND` | TRUE/FALSE | La dernière FETCH a-t-elle retourné une ligne ? |
| `%NOTFOUND` | TRUE/FALSE | La dernière FETCH n'a PAS retourné de ligne ? |
| `%ROWCOUNT` | INTEGER | Nombre de lignes récupérées jusqu'ici |
| `%ISOPEN` | TRUE/FALSE | Le curseur est-il ouvert ? |

```sql
FETCH cur INTO v_ligne;

IF cur%FOUND THEN
    -- une ligne a été lue
END IF;

EXIT WHEN cur%NOTFOUND;  -- sortie de boucle quand plus de lignes

IF cur%ISOPEN THEN
    CLOSE cur;  -- fermeture sécurisée
END IF;
```

---

## 5.4 %ROWTYPE

Crée automatiquement une variable dont la structure correspond
à une table ou à un curseur.

```sql
-- Basé sur une table
v_client customers%ROWTYPE;
-- v_client.customer_id, v_client.full_name, v_client.email_address

-- Basé sur un curseur
CURSOR cur IS SELECT order_id, order_status FROM orders;
v_ligne cur%ROWTYPE;
-- v_ligne.order_id, v_ligne.order_status
```

---

# PARTIE 6 — GESTION DES ERREURS

---

## 6.1 Exceptions prédéfinies

Oracle définit des exceptions standard pour les cas courants :

| Exception | Déclenchée quand |
|-----------|-----------------|
| `NO_DATA_FOUND` | `SELECT INTO` ne trouve aucune ligne |
| `TOO_MANY_ROWS` | `SELECT INTO` trouve plusieurs lignes |
| `ZERO_DIVIDE` | Division par zéro |
| `OTHERS` | Toute autre erreur (attrape-tout) |

```sql
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Aucune donnée trouvée.');
    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('Erreur : ' || SQLERRM);  -- SQLERRM = message d'erreur
        RAISE;  -- propage l'erreur
END;
```

---

## 6.2 PRAGMA EXCEPTION_INIT

Permet de **donner un nom** à un code d'erreur numérique,
pour l'intercepter par son nom dans un bloc `EXCEPTION`.

```sql
DECLARE
    -- 1. Déclarer l'exception nommée
    e_stock_insuffisant EXCEPTION;

    -- 2. Associer le nom au code numérique
    PRAGMA EXCEPTION_INIT(e_stock_insuffisant, -20003);
BEGIN
    -- appel d'une procédure qui peut lever l'erreur -20003
    proc_create_order(...);

EXCEPTION
    -- 3. Intercepter par nom (plus lisible que WHEN OTHERS)
    WHEN e_stock_insuffisant THEN
        DBMS_OUTPUT.PUT_LINE('Stock insuffisant !');
END;
```

> Sans `PRAGMA`, il faudrait écrire `WHEN OTHERS THEN IF SQLCODE = -20003 THEN ...`
> ce qui est moins lisible.

---

# PARTIE 7 — BONUS EXPERT

---

## 7.1 Vue matérialisée

Une **vue normale** recalcule son résultat à chaque fois qu'on l'interroge.
Une **vue matérialisée** stocke physiquement le résultat, comme une table,
et n'est recalculée qu'au rafraîchissement.

```
Vue normale      : SELECT → calcul à chaque fois → résultat
Vue matérialisée : SELECT → lit les données stockées → résultat rapide
                   REFRESH → recalcule et stocke
```

```sql
CREATE MATERIALIZED VIEW mv_ca_journalier
    BUILD IMMEDIATE          -- calculée immédiatement à la création
    REFRESH COMPLETE ON DEMAND  -- recalcul complet, à la demande manuelle
AS
SELECT
    TRUNC(o.order_tms)              AS jour,
    s.store_name,
    SUM(oi.quantity * oi.unit_price) AS ca_journalier
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
JOIN stores s       ON s.store_id  = o.store_id
GROUP BY TRUNC(o.order_tms), s.store_name;

-- Rafraîchir manuellement
EXEC DBMS_MVIEW.REFRESH('mv_ca_journalier', 'C');  -- 'C' = Complete
```

**Quand l'utiliser ?** Quand une requête est lente et utilisée souvent
(tableaux de bord, rapports quotidiens).

---

## 7.2 EXPLAIN PLAN — comprendre les performances

`EXPLAIN PLAN` affiche le **plan d'exécution** d'une requête :
comment Oracle va chercher et combiner les données.

```sql
-- 1. Générer le plan
EXPLAIN PLAN FOR
SELECT c.full_name, SUM(oi.quantity * oi.unit_price) AS CA
FROM customers c
JOIN orders o       ON o.customer_id = c.customer_id
JOIN order_items oi ON oi.order_id   = o.order_id
GROUP BY c.full_name;

-- 2. Afficher le plan
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(FORMAT => 'ALL'));
```

### Ce qu'on cherche dans le plan

| Ce qu'on voit | Signification | Bon ou mauvais ? |
|---------------|---------------|-----------------|
| `INDEX RANGE SCAN` | Utilise un index | ✅ Rapide |
| `TABLE ACCESS FULL` | Parcourt toute la table | ⚠️ Lent sur grandes tables |
| `HASH JOIN` | Jointure efficace en mémoire | ✅ Souvent bon |
| `NESTED LOOPS` | Jointure boucle dans boucle | ⚠️ Lent si beaucoup de lignes |

---

## 7.3 Index

Un index est une **structure de données auxiliaire** qui accélère les recherches,
comme l'index d'un livre.

```sql
-- Créer un index sur une colonne fréquemment filtrée
CREATE INDEX orders_status_i ON orders (order_status);

-- Oracle l'utilisera automatiquement dans
WHERE order_status = 'OPEN'
```

**Règle générale :**
- Créer des index sur les colonnes utilisées dans `WHERE`, `JOIN ON`, `ORDER BY`
- Ne pas créer trop d'index : ils ralentissent les `INSERT`/`UPDATE`/`DELETE`

---

# RÉSUMÉ VISUEL

```
SQL AVANCÉ (LOT 1)
├── JOIN          → combiner des tables
├── GROUP BY      → regrouper et calculer
├── NOT EXISTS    → trouver les absences
├── WITH (CTE)    → requêtes temporaires nommées
└── FETCH FIRST   → limiter les résultats

PL/SQL (LOTS 2-5)
├── PROCEDURE     → action réutilisable, pas de valeur retournée
├── FUNCTION      → calcul réutilisable, retourne une valeur
├── PACKAGE       → conteneur de procédures/fonctions
├── TRIGGER       → s'exécute automatiquement sur événement
│   ├── BEFORE    → valider/bloquer avant l'opération
│   └── AFTER     → réagir après l'opération
└── CURSEUR       → parcourir plusieurs lignes une par une
    ├── %ROWTYPE  → variable structurée comme une table/curseur
    ├── %FOUND    → une ligne a été lue
    ├── %NOTFOUND → plus de lignes
    └── %ISOPEN   → le curseur est ouvert

BONUS EXPERT
├── VUE MATÉRIALISÉE → résultat pré-calculé et stocké
├── PRAGMA EXCEPTION_INIT → nommer les codes d'erreur
└── EXPLAIN PLAN → analyser les performances d'une requête
```
