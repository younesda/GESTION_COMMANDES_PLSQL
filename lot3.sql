-- ============================================================
-- LOT 3 — FONCTIONS MÉTIER
-- Projet CO Retail - SIGC
-- ============================================================

-- ============================================================
-- fn_customer_ltv : Valeur vie client (Lifetime Value)
--   Retourne le CA total généré par un client,
--   hors commandes annulées ou remboursées.
-- ============================================================

CREATE OR REPLACE FUNCTION fn_customer_ltv(
    p_customer_id IN customers.customer_id%TYPE
) RETURN NUMBER AS
    v_ltv NUMBER;
BEGIN
    SELECT NVL(SUM(oi.quantity * oi.unit_price), 0)
    INTO   v_ltv
    FROM   orders o
    JOIN   order_items oi ON oi.order_id = o.order_id
    WHERE  o.customer_id = p_customer_id
      AND  o.order_status NOT IN ('CANCELLED', 'REFUNDED');

    RETURN v_ltv;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 0;
END fn_customer_ltv;
/


-- ============================================================
-- fn_order_total : Total d'une commande
--   Retourne le montant total d'une commande (quantité × prix).
-- ============================================================

CREATE OR REPLACE FUNCTION fn_order_total(
    p_order_id IN orders.order_id%TYPE
) RETURN NUMBER AS
    v_total NUMBER;
BEGIN
    SELECT NVL(SUM(quantity * unit_price), 0)
    INTO   v_total
    FROM   order_items
    WHERE  order_id = p_order_id;

    RETURN v_total;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 0;
END fn_order_total;
/


-- ============================================================
-- fn_stock_status : Statut du stock d'un produit dans un store
--   Retourne :
--     'EN STOCK'      si stock > 10
--     'STOCK BAS'     si stock entre 1 et 10
--     'RUPTURE'       si stock = 0
--     'NON RÉFÉRENCÉ' si le produit n'existe pas dans ce store
-- ============================================================

CREATE OR REPLACE FUNCTION fn_stock_status(
    p_product_id IN products.product_id%TYPE,
    p_store_id   IN stores.store_id%TYPE
) RETURN VARCHAR2 AS
    v_stock INTEGER;
BEGIN
    SELECT NVL(product_inventory, 0)
    INTO   v_stock
    FROM   inventory
    WHERE  product_id = p_product_id
      AND  store_id   = p_store_id;

    IF v_stock = 0 THEN
        RETURN 'RUPTURE';
    ELSIF v_stock <= 10 THEN
        RETURN 'STOCK BAS';
    ELSE
        RETURN 'EN STOCK';
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'NON RÉFÉRENCÉ';
END fn_stock_status;
/


-- ============================================================
-- Exemples d'utilisation dans des requêtes SQL
-- ============================================================

-- LTV (valeur vie) de chaque client, du plus rentable au moins rentable
SELECT
    c.customer_id,
    c.full_name                         AS Client,
    fn_customer_ltv(c.customer_id)      AS Valeur_Client
FROM customers c
ORDER BY Valeur_Client DESC;


-- Total de chaque commande
SELECT
    o.order_id,
    o.order_status                      AS Statut,
    fn_order_total(o.order_id)          AS Total_Commande
FROM orders o
ORDER BY Total_Commande DESC;


-- Statut du stock par produit et par magasin
SELECT
    p.product_name                                  AS Produit,
    s.store_name                                    AS Magasin,
    fn_stock_status(p.product_id, s.store_id)       AS Statut_Stock
FROM   products p
CROSS JOIN stores s
ORDER BY p.product_name, s.store_name;


-- ============================================================
-- Utilisation des fonctions dans les procédures du LOT 2
-- (référence croisée — les fonctions sont appelables via SQL
--  ou depuis du code PL/SQL)
-- ============================================================
/*
    Exemple dans une procédure :

    v_total := fn_order_total(p_order_id);
    v_ltv   := fn_customer_ltv(p_customer_id);
    v_statut := fn_stock_status(p_product_id, p_store_id);
*/
