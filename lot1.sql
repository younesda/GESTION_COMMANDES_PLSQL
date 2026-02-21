-- 1. Top 10 des clients par chiffre d’affaires (fenêtres analytiques)

SELECT 
    c.full_name AS Client,
    SUM(oi.quantity * oi.unit_price) AS CA
FROM 
    customers c
JOIN orders o ON o.customer_id = c.customer_id 
JOIN order_items oi ON oi.order_id = o.order_id
GROUP BY 
    c.full_name
ORDER BY 
    CA DESC
FETCH FIRST 10 ROWS ONLY;

-- 2. CA mensuel par store

SELECT 
    s.store_name AS Store,
    SUM(oi.quantity * oi.unit_price) AS CA, 
    TO_CHAR(o.order_tms, 'YYYY-MM') AS Mois
FROM 
    stores s
JOIN orders o ON s.store_id = o.store_id
JOIN order_items oi ON oi.order_id = o.order_id
GROUP BY 
    s.store_name,
    TO_CHAR(o.order_tms, 'YYYY-MM')
ORDER BY 
    Mois;
    
-- Produits :
-- ◦ les plus vendus
-- ◦ jamais commandés

SELECT 
    p.product_name AS Produit,
    SUM(o.quantity) AS Quantité
from 
    products p
JOIN order_items o ON o.product_id = p.product_id 
GROUP BY p.product_name
ORDER BY Quantité DESC;

SELECT p.product_name AS Produit
FROM products p
WHERE NOT EXISTS (
    SELECT *
    FROM order_items oi
    WHERE oi.product_id = p.product_id
);

-- ============================================================
-- 4a. Commandes livrées en retard
--     Définition : commande expédiée depuis plus de 7 jours
--     dont le statut de livraison n'est pas encore DELIVERED
-- ============================================================

SELECT
    o.order_id                                          AS Commande,
    c.full_name                                         AS Client,
    o.order_tms                                         AS Date_Commande,
    sh.shipment_status                                  AS Statut_Expedition,
    ROUND(SYSDATE - CAST(o.order_tms AS DATE))          AS Jours_Ecoules
FROM orders o
JOIN customers c   ON c.customer_id   = o.customer_id
JOIN order_items oi ON oi.order_id    = o.order_id
JOIN shipments sh  ON sh.shipment_id  = oi.shipment_id
WHERE sh.shipment_status NOT IN ('DELIVERED')
  AND CAST(o.order_tms AS DATE) < SYSDATE - 7
ORDER BY Jours_Ecoules DESC;

-- ============================================================
-- 4b. Commandes jamais expédiées
--     Définition : aucun article de la commande n'a de
--     shipment_id assigné (aucune expédition créée)
-- ============================================================

SELECT
    o.order_id      AS Commande,
    c.full_name     AS Client,
    o.order_tms     AS Date_Commande,
    o.order_status  AS Statut
FROM orders o
JOIN customers c ON c.customer_id = o.customer_id
WHERE NOT EXISTS (
    SELECT 1
    FROM order_items oi
    WHERE oi.order_id    = o.order_id
      AND oi.shipment_id IS NOT NULL
)
ORDER BY o.order_tms;

-- ============================================================
-- 5. Taux de rotation du stock par produit
--    Taux = Quantité totale vendue / Stock disponible actuel
-- ============================================================

WITH ventes AS (
    SELECT
        oi.product_id,
        SUM(oi.quantity) AS quantite_vendue
    FROM order_items oi
    GROUP BY oi.product_id
),
stock AS (
    SELECT
        product_id,
        SUM(product_inventory) AS stock_total
    FROM inventory
    GROUP BY product_id
)
SELECT
    p.product_name                                              AS Produit,
    NVL(v.quantite_vendue, 0)                                   AS Quantite_Vendue,
    NVL(s.stock_total, 0)                                       AS Stock_Disponible,
    CASE
        WHEN NVL(s.stock_total, 0) = 0 THEN NULL
        ELSE ROUND(v.quantite_vendue / s.stock_total, 2)
    END                                                         AS Taux_Rotation
FROM products p
LEFT JOIN ventes v ON v.product_id = p.product_id
LEFT JOIN stock  s ON s.product_id = p.product_id
ORDER BY Taux_Rotation DESC NULLS LAST;
