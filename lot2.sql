-- ============================================================
-- LOT 2 — PROCÉDURES MÉTIER (PL/SQL)
-- Projet CO Retail - SIGC
-- ============================================================

-- ============================================================
-- Package Header : PKG_ORDER_MGMT
-- ============================================================

CREATE OR REPLACE PACKAGE PKG_ORDER_MGMT AS

    -- Type représentant une ligne d'article (produit + quantité)
    TYPE t_item IS RECORD (
        product_id  INTEGER,
        quantite    INTEGER
    );
    TYPE t_items IS TABLE OF t_item INDEX BY PLS_INTEGER;

    -- Procédure 1 : Création d'une commande
    PROCEDURE proc_create_order(
        p_customer_id   IN  customers.customer_id%TYPE,
        p_store_id      IN  stores.store_id%TYPE,
        p_items         IN  t_items,
        p_order_id      OUT orders.order_id%TYPE
    );

    -- Procédure 2 : Expédition d'une commande
    PROCEDURE proc_ship_order(
        p_order_id          IN  orders.order_id%TYPE,
        p_delivery_address  IN  shipments.delivery_address%TYPE,
        p_shipment_id       OUT shipments.shipment_id%TYPE
    );

END PKG_ORDER_MGMT;
/

-- ============================================================
-- Package Body : PKG_ORDER_MGMT
-- ============================================================

CREATE OR REPLACE PACKAGE BODY PKG_ORDER_MGMT AS

    -- ----------------------------------------------------------
    -- Procédure 1 : Création d'une commande
    --   - Vérifie l'existence du client et du magasin
    --   - Vérifie la disponibilité du stock pour chaque article
    --   - Crée la commande et ses lignes
    --   - Met à jour les stocks
    -- ----------------------------------------------------------
    PROCEDURE proc_create_order(
        p_customer_id   IN  customers.customer_id%TYPE,
        p_store_id      IN  stores.store_id%TYPE,
        p_items         IN  t_items,
        p_order_id      OUT orders.order_id%TYPE
    ) AS
        v_count         INTEGER;
        v_stock         INTEGER;
        v_unit_price    products.unit_price%TYPE;
        v_line_item_id  INTEGER := 1;
    BEGIN
        -- Vérifier l'existence du client
        SELECT COUNT(*) INTO v_count
        FROM customers
        WHERE customer_id = p_customer_id;

        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(-20001,
                'Client introuvable : ' || p_customer_id);
        END IF;

        -- Vérifier l'existence du magasin
        SELECT COUNT(*) INTO v_count
        FROM stores
        WHERE store_id = p_store_id;

        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(-20002,
                'Magasin introuvable : ' || p_store_id);
        END IF;

        -- Vérifier la disponibilité du stock pour chaque article
        FOR i IN 1 .. p_items.COUNT LOOP
            SELECT NVL(SUM(product_inventory), 0) INTO v_stock
            FROM inventory
            WHERE product_id = p_items(i).product_id
              AND store_id   = p_store_id;

            IF v_stock < p_items(i).quantite THEN
                RAISE_APPLICATION_ERROR(-20003,
                    'Stock insuffisant pour le produit ' || p_items(i).product_id ||
                    ' (demandé : ' || p_items(i).quantite ||
                    ', disponible : ' || v_stock || ')');
            END IF;
        END LOOP;

        -- Créer la commande
        INSERT INTO orders (order_tms, customer_id, order_status, store_id)
        VALUES (SYSTIMESTAMP, p_customer_id, 'OPEN', p_store_id)
        RETURNING order_id INTO p_order_id;

        -- Créer les lignes de commande et mettre à jour les stocks
        FOR i IN 1 .. p_items.COUNT LOOP

            -- Récupérer le prix unitaire du produit
            SELECT unit_price INTO v_unit_price
            FROM products
            WHERE product_id = p_items(i).product_id;

            -- Insérer la ligne de commande
            INSERT INTO order_items (order_id, line_item_id, product_id, unit_price, quantity)
            VALUES (p_order_id, v_line_item_id, p_items(i).product_id,
                    v_unit_price, p_items(i).quantite);

            -- Décrémenter le stock
            UPDATE inventory
            SET    product_inventory = product_inventory - p_items(i).quantite
            WHERE  product_id = p_items(i).product_id
              AND  store_id   = p_store_id;

            v_line_item_id := v_line_item_id + 1;
        END LOOP;

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Commande créée avec succès. ID : ' || p_order_id);

    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END proc_create_order;


    -- ----------------------------------------------------------
    -- Procédure 2 : Expédition d'une commande
    --   - Vérifie que la commande existe et est expédiable
    --   - Crée l'enregistrement dans SHIPMENTS
    --   - Associe les articles à l'expédition
    --   - Met à jour le statut de la commande à SHIPPED
    -- ----------------------------------------------------------
    PROCEDURE proc_ship_order(
        p_order_id          IN  orders.order_id%TYPE,
        p_delivery_address  IN  shipments.delivery_address%TYPE,
        p_shipment_id       OUT shipments.shipment_id%TYPE
    ) AS
        v_count         INTEGER;
        v_customer_id   orders.customer_id%TYPE;
        v_store_id      orders.store_id%TYPE;
        v_order_status  orders.order_status%TYPE;
    BEGIN
        -- Vérifier l'existence et le statut de la commande
        SELECT COUNT(*), MAX(customer_id), MAX(store_id), MAX(order_status)
        INTO   v_count, v_customer_id, v_store_id, v_order_status
        FROM   orders
        WHERE  order_id = p_order_id;

        IF v_count = 0 THEN
            RAISE_APPLICATION_ERROR(-20004,
                'Commande introuvable : ' || p_order_id);
        END IF;

        IF v_order_status NOT IN ('OPEN', 'PAID') THEN
            RAISE_APPLICATION_ERROR(-20005,
                'Commande non expédiable (statut actuel : ' || v_order_status || ')');
        END IF;

        -- Créer l'enregistrement d'expédition
        INSERT INTO shipments (store_id, customer_id, delivery_address, shipment_status)
        VALUES (v_store_id, v_customer_id, p_delivery_address, 'CREATED')
        RETURNING shipment_id INTO p_shipment_id;

        -- Associer toutes les lignes de commande à cette expédition
        UPDATE order_items
        SET    shipment_id = p_shipment_id
        WHERE  order_id = p_order_id;

        -- Mettre à jour le statut de la commande
        UPDATE orders
        SET    order_status = 'SHIPPED'
        WHERE  order_id = p_order_id;

        -- Mettre à jour le statut de l'expédition
        UPDATE shipments
        SET    shipment_status = 'SHIPPED'
        WHERE  shipment_id = p_shipment_id;

        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Expédition créée avec succès. ID : ' || p_shipment_id);

    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END proc_ship_order;

END PKG_ORDER_MGMT;
/

-- ============================================================
-- Exemple d'appel (à adapter)
-- ============================================================
/*
DECLARE
    v_items     PKG_ORDER_MGMT.t_items;
    v_order_id  INTEGER;
    v_ship_id   INTEGER;
BEGIN
    -- Définir les articles
    v_items(1).product_id := 1;
    v_items(1).quantite   := 2;
    v_items(2).product_id := 3;
    v_items(2).quantite   := 1;

    -- Créer la commande
    PKG_ORDER_MGMT.proc_create_order(
        p_customer_id => 10,
        p_store_id    => 2,
        p_items       => v_items,
        p_order_id    => v_order_id
    );

    -- Expédier la commande
    PKG_ORDER_MGMT.proc_ship_order(
        p_order_id         => v_order_id,
        p_delivery_address => '15 rue de la Paix, 75001 Paris',
        p_shipment_id      => v_ship_id
    );
END;
/
*/
