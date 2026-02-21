-- ============================================================
-- LOT 5 — CURSEURS (Analyse avancée)
-- Projet CO Retail - SIGC
-- ============================================================

-- ============================================================
-- proc_monthly_report : Rapport mensuel des commandes
--
-- Paramètres :
--   p_annee  : année du rapport (ex. 2024)
--   p_mois   : mois du rapport  (ex. 1 pour janvier)
--
-- Affiche :
--   - CA total du mois
--   - Nombre de commandes
--   - Top client (CA cumulé)
--   - Top produit (quantité vendue)
--
-- Concepts utilisés :
--   - Curseur explicite (CURSOR ... IS)
--   - %ROWTYPE
--   - %FOUND / %NOTFOUND
--   - Fonctions du LOT 3 (fn_order_total, fn_customer_ltv)
-- ============================================================

CREATE OR REPLACE PROCEDURE proc_monthly_report(
    p_annee IN INTEGER,
    p_mois  IN INTEGER
) AS

    -- -------------------------------------------------------
    -- Curseur explicite : toutes les commandes du mois
    -- (hors annulées et remboursées)
    -- -------------------------------------------------------
    CURSOR cur_commandes IS
        SELECT
            o.order_id,
            o.order_tms,
            o.customer_id,
            o.order_status,
            fn_order_total(o.order_id) AS total_commande
        FROM   orders o
        WHERE  EXTRACT(YEAR  FROM o.order_tms) = p_annee
          AND  EXTRACT(MONTH FROM o.order_tms) = p_mois
          AND  o.order_status NOT IN ('CANCELLED', 'REFUNDED');

    -- Variable typée avec %ROWTYPE (structure du curseur)
    v_commande      cur_commandes%ROWTYPE;

    -- Variables d'agrégat
    v_ca_total      NUMBER  := 0;
    v_nb_commandes  INTEGER := 0;

    -- Variables top client
    v_top_client_id  customers.customer_id%TYPE;
    v_top_client_nom customers.full_name%TYPE;
    v_top_client_ca  NUMBER := 0;
    v_client_ca      NUMBER;

    -- Variables top produit
    v_top_produit_nom products.product_name%TYPE;
    v_top_produit_qte INTEGER;

BEGIN
    DBMS_OUTPUT.PUT_LINE('==============================================');
    DBMS_OUTPUT.PUT_LINE('  RAPPORT MENSUEL — ' ||
        LPAD(p_mois, 2, '0') || '/' || p_annee);
    DBMS_OUTPUT.PUT_LINE('==============================================');

    -- -------------------------------------------------------
    -- Ouverture et parcours du curseur
    -- -------------------------------------------------------
    OPEN cur_commandes;

    LOOP
        FETCH cur_commandes INTO v_commande;

        -- Sortie de boucle si plus aucune ligne
        EXIT WHEN cur_commandes%NOTFOUND;

        -- Cumuler le CA et le nombre de commandes
        v_ca_total     := v_ca_total + v_commande.total_commande;
        v_nb_commandes := v_nb_commandes + 1;

        -- Identifier le client avec le CA cumulé le plus élevé
        v_client_ca := fn_customer_ltv(v_commande.customer_id);
        IF v_client_ca > v_top_client_ca THEN
            v_top_client_ca := v_client_ca;
            v_top_client_id := v_commande.customer_id;
        END IF;
    END LOOP;

    -- Vérifier si le curseur a renvoyé au moins une ligne (%FOUND)
    IF cur_commandes%ROWCOUNT = 0 THEN
        DBMS_OUTPUT.PUT_LINE('Aucune commande trouvée pour cette période.');
        CLOSE cur_commandes;
        RETURN;
    END IF;

    CLOSE cur_commandes;

    -- -------------------------------------------------------
    -- Récupérer le nom du top client
    -- -------------------------------------------------------
    IF v_top_client_id IS NOT NULL THEN
        SELECT full_name INTO v_top_client_nom
        FROM   customers
        WHERE  customer_id = v_top_client_id;
    END IF;

    -- -------------------------------------------------------
    -- Récupérer le top produit du mois (quantité vendue)
    -- -------------------------------------------------------
    SELECT p.product_name, SUM(oi.quantity)
    INTO   v_top_produit_nom, v_top_produit_qte
    FROM   order_items oi
    JOIN   orders   o ON o.order_id   = oi.order_id
    JOIN   products p ON p.product_id = oi.product_id
    WHERE  EXTRACT(YEAR  FROM o.order_tms) = p_annee
      AND  EXTRACT(MONTH FROM o.order_tms) = p_mois
      AND  o.order_status NOT IN ('CANCELLED', 'REFUNDED')
    GROUP  BY p.product_name
    ORDER  BY SUM(oi.quantity) DESC
    FETCH FIRST 1 ROWS ONLY;

    -- -------------------------------------------------------
    -- Affichage du rapport
    -- -------------------------------------------------------
    DBMS_OUTPUT.PUT_LINE('Nombre de commandes : ' || v_nb_commandes);
    DBMS_OUTPUT.PUT_LINE('CA total            : ' ||
        TO_CHAR(v_ca_total, '999,999,990.00'));
    DBMS_OUTPUT.PUT_LINE('Top client          : ' || v_top_client_nom ||
        ' (LTV : ' || TO_CHAR(v_top_client_ca, '999,999,990.00') || ')');
    DBMS_OUTPUT.PUT_LINE('Top produit         : ' || v_top_produit_nom ||
        ' (' || v_top_produit_qte || ' unités vendues)');
    DBMS_OUTPUT.PUT_LINE('==============================================');

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Données insuffisantes pour générer le rapport.');
    WHEN OTHERS THEN
        -- Fermer le curseur s'il est encore ouvert
        IF cur_commandes%ISOPEN THEN
            CLOSE cur_commandes;
        END IF;
        RAISE;
END proc_monthly_report;
/


-- ============================================================
-- Exemple d'appel
-- ============================================================

-- Activer la sortie DBMS_OUTPUT
SET SERVEROUTPUT ON;

-- Générer le rapport pour janvier 2024
EXEC proc_monthly_report(2024, 1);
