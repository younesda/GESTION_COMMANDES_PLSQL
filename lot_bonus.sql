-- ============================================================
-- BONUS EXPERT
-- Projet CO Retail - SIGC
-- ============================================================
-- Contenu :
--   1. Vue matérialisée du CA journalier
--   2. Gestion des erreurs avec PRAGMA EXCEPTION_INIT
--   3. Optimisation : index complémentaires + EXPLAIN PLAN
-- ============================================================


-- ============================================================
-- 1. VUE MATÉRIALISÉE — CA journalier par magasin
--
--   Stocke physiquement le résultat du calcul du CA par jour
--   et par magasin pour des performances optimales sur les
--   tableaux de bord et rapports récurrents.
--
--   REFRESH COMPLETE ON DEMAND : recalcul complet à la demande
--   (appeler DBMS_MVIEW.REFRESH pour mettre à jour)
-- ============================================================

CREATE MATERIALIZED VIEW mv_ca_journalier
    BUILD IMMEDIATE
    REFRESH COMPLETE ON DEMAND
AS
SELECT
    TRUNC(o.order_tms)                      AS jour,
    s.store_id,
    s.store_name,
    COUNT(DISTINCT o.order_id)              AS nb_commandes,
    SUM(oi.quantity * oi.unit_price)        AS ca_journalier
FROM   orders o
JOIN   order_items oi ON oi.order_id = o.order_id
JOIN   stores s       ON s.store_id  = o.store_id
WHERE  o.order_status NOT IN ('CANCELLED', 'REFUNDED')
GROUP  BY TRUNC(o.order_tms), s.store_id, s.store_name;

-- Index sur la vue matérialisée pour accélerer les filtres par date
CREATE INDEX mv_ca_jour_i ON mv_ca_journalier (jour);

-- Rafraîchir manuellement la vue matérialisée
-- EXEC DBMS_MVIEW.REFRESH('mv_ca_journalier', 'C');

-- Exemple de requête sur la vue matérialisée
SELECT
    jour,
    store_name,
    nb_commandes,
    ca_journalier
FROM mv_ca_journalier
WHERE jour >= TRUNC(SYSDATE) - 30
ORDER BY jour DESC, ca_journalier DESC;


-- ============================================================
-- 2. GESTION DES ERREURS AVEC PRAGMA EXCEPTION_INIT
--
--   Associe un nom lisible aux codes d'erreur applicatifs
--   définis dans PKG_ORDER_MGMT (lot2.sql).
--   Permet d'intercepter les erreurs métier par leur nom
--   plutôt que par leur numéro.
-- ============================================================

-- Package de définition des exceptions nommées
CREATE OR REPLACE PACKAGE PKG_EXCEPTIONS AS

    -- Erreurs métier (codes définis dans PKG_ORDER_MGMT)
    e_client_introuvable      EXCEPTION;
    e_store_introuvable       EXCEPTION;
    e_stock_insuffisant       EXCEPTION;
    e_commande_introuvable    EXCEPTION;
    e_commande_non_expediable EXCEPTION;
    e_client_protege          EXCEPTION;

    PRAGMA EXCEPTION_INIT(e_client_introuvable,      -20001);
    PRAGMA EXCEPTION_INIT(e_store_introuvable,       -20002);
    PRAGMA EXCEPTION_INIT(e_stock_insuffisant,       -20003);
    PRAGMA EXCEPTION_INIT(e_commande_introuvable,    -20004);
    PRAGMA EXCEPTION_INIT(e_commande_non_expediable, -20005);
    PRAGMA EXCEPTION_INIT(e_client_protege,          -20020);

END PKG_EXCEPTIONS;
/

-- ----------------------------------------------------------
-- Exemple d'utilisation : appel sécurisé de proc_create_order
-- avec interception des exceptions nommées
-- ----------------------------------------------------------
CREATE OR REPLACE PROCEDURE proc_passer_commande_securisee(
    p_customer_id IN customers.customer_id%TYPE,
    p_store_id    IN stores.store_id%TYPE,
    p_items       IN PKG_ORDER_MGMT.t_items
) AS
    v_order_id orders.order_id%TYPE;
BEGIN
    PKG_ORDER_MGMT.proc_create_order(
        p_customer_id => p_customer_id,
        p_store_id    => p_store_id,
        p_items       => p_items,
        p_order_id    => v_order_id
    );
    DBMS_OUTPUT.PUT_LINE('Commande ' || v_order_id || ' créée avec succès.');

EXCEPTION
    WHEN PKG_EXCEPTIONS.e_client_introuvable THEN
        DBMS_OUTPUT.PUT_LINE('[ERREUR] Client introuvable. Vérifiez l''ID client.');

    WHEN PKG_EXCEPTIONS.e_store_introuvable THEN
        DBMS_OUTPUT.PUT_LINE('[ERREUR] Magasin introuvable. Vérifiez l''ID magasin.');

    WHEN PKG_EXCEPTIONS.e_stock_insuffisant THEN
        DBMS_OUTPUT.PUT_LINE('[ERREUR] Stock insuffisant pour un ou plusieurs articles.');

    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('[ERREUR INATTENDUE] ' || SQLERRM);
        RAISE;
END proc_passer_commande_securisee;
/


-- ============================================================
-- 3. OPTIMISATION — Index complémentaires + EXPLAIN PLAN
-- ============================================================

-- ----------------------------------------------------------
-- 3a. Index complémentaires
--     (en plus de ceux déjà créés dans co_create.sql)
-- ----------------------------------------------------------

-- Accélère le filtre sur le statut de commande (LOT 1 & LOT 4)
CREATE INDEX orders_status_i
    ON orders (order_status);

-- Accélère le filtre sur la date de commande (LOT 1, LOT 5)
CREATE INDEX orders_tms_i
    ON orders (order_tms);

-- Accélère le filtre sur le statut d'expédition (LOT 1)
CREATE INDEX shipments_status_i
    ON shipments (shipment_status);

-- Accélère les calculs de CA (quantité × prix)
CREATE INDEX order_items_qty_price_i
    ON order_items (product_id, quantity, unit_price);


-- ----------------------------------------------------------
-- 3b. EXPLAIN PLAN — Top 10 clients par CA (LOT 1 requête 1)
-- ----------------------------------------------------------

EXPLAIN PLAN FOR
SELECT
    c.full_name AS Client,
    SUM(oi.quantity * oi.unit_price) AS CA
FROM   customers c
JOIN   orders o     ON o.customer_id = c.customer_id
JOIN   order_items oi ON oi.order_id = o.order_id
GROUP  BY c.full_name
ORDER  BY CA DESC
FETCH FIRST 10 ROWS ONLY;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(FORMAT => 'ALL'));


-- ----------------------------------------------------------
-- 3c. EXPLAIN PLAN — CA mensuel par store (LOT 1 requête 2)
-- ----------------------------------------------------------

EXPLAIN PLAN FOR
SELECT
    s.store_name                            AS Store,
    TO_CHAR(o.order_tms, 'YYYY-MM')        AS Mois,
    SUM(oi.quantity * oi.unit_price)        AS CA
FROM   stores s
JOIN   orders o       ON s.store_id  = o.store_id
JOIN   order_items oi ON oi.order_id = o.order_id
GROUP  BY s.store_name, TO_CHAR(o.order_tms, 'YYYY-MM')
ORDER  BY Mois;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(FORMAT => 'ALL'));


-- ----------------------------------------------------------
-- 3d. EXPLAIN PLAN — Requête sur la vue matérialisée
-- ----------------------------------------------------------

EXPLAIN PLAN FOR
SELECT jour, store_name, nb_commandes, ca_journalier
FROM   mv_ca_journalier
WHERE  jour >= TRUNC(SYSDATE) - 30
ORDER  BY jour DESC;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(FORMAT => 'ALL'));
