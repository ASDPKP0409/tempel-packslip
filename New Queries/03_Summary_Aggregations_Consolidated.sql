-- =====================================================================
-- CONSOLIDATED QUERY 3: Summary Aggregations
-- Consolidates: G_3.sql + DistinctCount.sql + GrossNetWeight.sql
-- Purpose: Provides delivery/lift level summaries, counts, and weights
-- =====================================================================

WITH
-- ===== Shared base data: all delivery details with lot and item info =====
item_details AS (
  SELECT DISTINCT
    wd.lot_number                         AS lot_number,
    wd.source_header_number,
    wd.delivery_detail_id,
    wd.inventory_item_id,
    wd.organization_id,
    wd.src_requested_quantity_uom         AS src_uom,
    wd.requested_quantity_uom,
    wd.shipped_quantity,
    wd.source_shipment_id,
    wd.sales_order_line_number            AS lno,
    esib.primary_uom_code,
    esib.item_number                      AS temple_item,
    lot.c_attribute1                      AS millcoil,
    lot.c_attribute11                     AS lift_no,
    lot.c_attribute12                     AS gross_wt,
    lot.c_attribute13                     AS tare_wt,
    wnd.delivery_name,
    wda.delivery_id,

    -- Customer part ID lookup
    NVL(
      NVL(
        (SELECT dee.attribute_char1
           FROM doo_fulfill_lines_eff_b dee
           JOIN doo_fulfill_lines_all dfla ON dee.fulfill_line_id = dfla.fulfill_line_id
          WHERE dfla.fulfill_line_id = wd.source_shipment_id
            AND ROWNUM = 1),
        (SELECT ib.attribute3
           FROM egp_item_relationships_b ib
          WHERE ib.inventory_item_id = wd.inventory_item_id
            AND ROWNUM = 1)
      ),
      (SELECT ec.customer_item_number
         FROM egp_customer_items ec
         JOIN doo_fulfill_lines_all dfla ON ec.customer_item_id = dfla.customer_item_id
        WHERE dfla.fulfill_line_id = wd.source_shipment_id
          AND ROWNUM = 1)
    ) AS customer_part_id,

    -- Steel category check
    CASE
      WHEN (
        SELECT COUNT(1)
        FROM egp_item_cat_assignments itemcats,
             egp_category_sets_b      catsets,
             egp_categories_vl        ect,
             egp_item_categories      eic
        WHERE catsets.category_set_id = itemcats.category_set_id
          AND esib.inventory_item_id  = itemcats.inventory_item_id
          AND itemcats.category_id    = ect.category_id
          AND eic.inventory_item_id   = esib.inventory_item_id
          AND eic.organization_id     = wd.organization_id
          AND eic.category_id         = ect.category_id
          AND itemcats.organization_id = esib.master_org_id
          AND UPPER(catsets.catalog_code) = UPPER('Product Family')
          AND ect.category_name LIKE 'Steel%'
          AND ROWNUM = 1
      ) >= 1 THEN lot.c_attribute1
      ELSE NULL
    END AS millcoil_steel,

    -- Row weight for row UOM items
    CASE
      WHEN wd.src_requested_quantity_uom <> 'lbs' AND esib.primary_uom_code = 'row' THEN
        wd.shipped_quantity
    END AS lbs_row,

    -- Converted pieces
    wd.converted_quantity AS pcs1,

    -- UOM conversions for row items
    CASE
      WHEN wd.src_requested_quantity_uom <> 'lbs' AND esib.primary_uom_code = 'row' THEN
        GREATEST(inv_convert.inv_um_convert(wd.inventory_item_id, 0, wd.shipped_quantity,
                 wd.src_requested_quantity_uom, 'pcs', NULL, NULL), 0)
    END AS pcs,

    CASE
      WHEN wd.src_requested_quantity_uom <> 'lbs' AND esib.primary_uom_code = 'row' THEN
        GREATEST(inv_convert.inv_um_convert(wd.inventory_item_id, 0, wd.shipped_quantity,
                 wd.src_requested_quantity_uom, 'row', NULL, NULL), 0)
    END AS rws

  FROM wsh_delivery_details      wd
  JOIN inv_lot_numbers           lot  ON wd.lot_number       = lot.lot_number
                                      AND wd.inventory_item_id = lot.inventory_item_id
  JOIN wsh_delivery_assignments  wda  ON wd.delivery_detail_id = wda.delivery_detail_id
  JOIN wsh_new_deliveries        wnd  ON wda.delivery_id       = wnd.delivery_id
                                      AND lot.organization_id   = wnd.organization_id
  JOIN egp_system_items_b        esib ON esib.inventory_item_id = wd.inventory_item_id
                                      AND esib.organization_id    = wd.organization_id
),

-- ===== Weight calculations with rounding adjustments =====
weight_calculations AS (
  SELECT
    item_details.*,

    -- Net weight calculation (unrounded)
    CASE
      WHEN requested_quantity_uom = 'lbs' THEN
        NVL(shipped_quantity, 0)
        / NULLIF(SUM(NVL(shipped_quantity,1))
                 OVER (PARTITION BY lift_no, requested_quantity_uom), 0)
        * (
            NVL(CASE WHEN REGEXP_LIKE(gross_wt, '^[0-9]+\.?[0-9]*$')
                     THEN TO_NUMBER(gross_wt) ELSE 0 END, 0)
          - NVL(CASE WHEN REGEXP_LIKE(tare_wt, '^[0-9]+\.?[0-9]*$')
                     THEN TO_NUMBER(tare_wt) ELSE 0 END, 0)
          )
      ELSE
        CASE
          WHEN (
            SELECT COUNT(DISTINCT c.delivery_detail_id)
            FROM rcs_item_uom_conversions a
            JOIN wsh_delivery_details     c ON a.inventory_item_id = c.inventory_item_id
            JOIN wsh_delivery_assignments e ON c.delivery_detail_id = e.delivery_detail_id
            JOIN inv_lot_numbers          d ON c.inventory_item_id = d.inventory_item_id
                                           AND c.lot_number        = d.lot_number
            WHERE a.transaction_uom_code = 'lbs'
              AND e.delivery_id          = delivery_id
              AND d.c_attribute11        = lift_no
          ) >= 1 THEN
            NVL(CASE WHEN REGEXP_LIKE(gross_wt, '^[0-9]+\.?[0-9]*$')
                     THEN TO_NUMBER(gross_wt) ELSE 0 END, 0)
          -
            NVL(CASE WHEN REGEXP_LIKE(tare_wt, '^[0-9]+\.?[0-9]*$')
                     THEN TO_NUMBER(tare_wt) ELSE 0 END, 0)
          ELSE
            (
              (
                1 / (
                  SELECT a.conversion_rate
                  FROM rcs_item_uom_conversions a
                  WHERE a.inventory_item_id    = inventory_item_id
                    AND a.transaction_uom_code = 'lbs'
                    AND ROWNUM = 1
                ) * shipped_quantity
              )
              /
              (
                SELECT SUM((1 / a.conversion_rate) * c.shipped_quantity)
                FROM rcs_item_uom_conversions a
                JOIN wsh_delivery_details     c ON a.inventory_item_id = c.inventory_item_id
                JOIN wsh_delivery_assignments e ON c.delivery_detail_id = e.delivery_detail_id
                JOIN inv_lot_numbers          d ON c.inventory_item_id = d.inventory_item_id
                                               AND c.lot_number        = d.lot_number
                WHERE a.transaction_uom_code = 'lbs'
                  AND e.delivery_id          = delivery_id
                  AND d.c_attribute11        = lift_no
              )
            )
            *
            (
              NVL(CASE WHEN REGEXP_LIKE(gross_wt, '^[0-9]+\.?[0-9]*$')
                       THEN TO_NUMBER(gross_wt) ELSE 0 END, 0)
            -
              NVL(CASE WHEN REGEXP_LIKE(tare_wt, '^[0-9]+\.?[0-9]*$')
                       THEN TO_NUMBER(tare_wt) ELSE 0 END, 0)
            )
        END
    END AS net_weight_unrounded,

    -- Gross weight calculation (unrounded)
    CASE
      WHEN requested_quantity_uom = 'lbs' THEN
        NVL(shipped_quantity, 0)
        / NULLIF(SUM(NVL(shipped_quantity,1))
                 OVER (PARTITION BY lift_no, requested_quantity_uom), 0)
        * NVL(CASE WHEN REGEXP_LIKE(gross_wt, '^[0-9]+\.?[0-9]*$')
                   THEN TO_NUMBER(gross_wt) ELSE 0 END, 0)
      ELSE
        CASE
          WHEN (
            SELECT COUNT(DISTINCT c.delivery_detail_id)
            FROM rcs_item_uom_conversions a
            JOIN wsh_delivery_details     c ON a.inventory_item_id = c.inventory_item_id
            JOIN wsh_delivery_assignments e ON c.delivery_detail_id = e.delivery_detail_id
            JOIN inv_lot_numbers          d ON c.inventory_item_id = d.inventory_item_id
                                           AND c.lot_number        = d.lot_number
            WHERE a.transaction_uom_code = 'lbs'
              AND e.delivery_id          = delivery_id
              AND d.c_attribute11        = lift_no
          ) >= 1 THEN
            NVL(CASE WHEN REGEXP_LIKE(gross_wt, '^[0-9]+\.?[0-9]*$')
                     THEN TO_NUMBER(gross_wt) ELSE 0 END, 0)
          ELSE
            (
              (
                1 / (
                  SELECT a.conversion_rate
                  FROM rcs_item_uom_conversions a
                  WHERE a.inventory_item_id    = inventory_item_id
                    AND a.transaction_uom_code = 'lbs'
                    AND ROWNUM = 1
                ) * shipped_quantity
              )
              /
              (
                SELECT SUM((1 / a.conversion_rate) * c.shipped_quantity)
                FROM rcs_item_uom_conversions a
                JOIN wsh_delivery_details     c ON a.inventory_item_id = c.inventory_item_id
                JOIN wsh_delivery_assignments e ON c.delivery_detail_id = e.delivery_detail_id
                JOIN inv_lot_numbers          d ON c.inventory_item_id = d.inventory_item_id
                                               AND c.lot_number        = d.lot_number
                WHERE a.transaction_uom_code = 'lbs'
                  AND e.delivery_id          = delivery_id
                  AND d.c_attribute11        = lift_no
              )
            )
            * NVL(CASE WHEN REGEXP_LIKE(gross_wt, '^[0-9]+\.?[0-9]*$')
                       THEN TO_NUMBER(gross_wt) ELSE 0 END, 0)
        END
    END AS gross_cnvt_unrounded

  FROM item_details
),

-- ===== Lift-level weight totals (direct from lot attributes) =====
lift_weights AS (
  SELECT DISTINCT
    delivery_id,
    delivery_name,
    lift_no,
    CASE WHEN REGEXP_LIKE(gross_wt, '^[0-9]+\.?[0-9]*$')
         THEN TO_NUMBER(gross_wt) ELSE 0 END AS lift_gross_wt,
    CASE WHEN REGEXP_LIKE(tare_wt, '^[0-9]+\.?[0-9]*$')
         THEN TO_NUMBER(tare_wt) ELSE 0 END AS lift_tare_wt,
    (CASE WHEN REGEXP_LIKE(gross_wt, '^[0-9]+\.?[0-9]*$')
          THEN TO_NUMBER(gross_wt) ELSE 0 END) -
    (CASE WHEN REGEXP_LIKE(tare_wt, '^[0-9]+\.?[0-9]*$')
          THEN TO_NUMBER(tare_wt) ELSE 0 END) AS lift_net_wt
  FROM item_details
  WHERE lift_no IS NOT NULL
),

-- ===== Line-level aggregated data with rounding adjustments =====
line_aggregates AS (
  SELECT
    customer_part_id,
    pcs1,
    lbs_row,
    temple_item,
    src_uom,
    lot_number,
    delivery_id,
    requested_quantity_uom,
    primary_uom_code,
    lift_no,
    delivery_name,

    -- Net weight with rounding adjustment
    (
      SUM(ROUND(net_weight_unrounded))
      + CASE
          WHEN ROW_NUMBER() OVER (PARTITION BY lift_no ORDER BY customer_part_id DESC) = 1
          THEN SUM(SUM(net_weight_unrounded - ROUND(net_weight_unrounded)))
               OVER (PARTITION BY lift_no)
          ELSE 0
        END
    ) AS net_weight_num,

    -- Gross weight with rounding adjustment
    (
      SUM(ROUND(gross_cnvt_unrounded))
      + CASE
          WHEN ROW_NUMBER() OVER (PARTITION BY lift_no ORDER BY customer_part_id DESC) = 1 THEN
            SUM(SUM(gross_cnvt_unrounded - ROUND(gross_cnvt_unrounded)))
              OVER (PARTITION BY lift_no)
          ELSE 0
        END
    ) AS gross_cnvt_num,

    -- Formatted pieces/quantity
    CASE
      WHEN src_uom = 'lbs' THEN
        RTRIM(
          TO_CHAR(
            SUM(ROUND(net_weight_unrounded))
            + CASE
                WHEN ROW_NUMBER() OVER (PARTITION BY lift_no ORDER BY customer_part_id DESC) = 1
                THEN SUM(SUM(net_weight_unrounded - ROUND(net_weight_unrounded)))
                     OVER (PARTITION BY lift_no)
                ELSE 0
              END,
            'fm999G999G999D999',
            'NLS_NUMERIC_CHARACTERS = ''.,'''
          ),
          '.'
        )
      ELSE
        RTRIM(TO_CHAR(ROUND(pcs1, 0), 'fm999G999G999','NLS_NUMERIC_CHARACTERS = ''.,'''),'.')
    END AS pcs1_formatted

  FROM weight_calculations
  GROUP BY
    customer_part_id,
    pcs1,
    lbs_row,
    temple_item,
    src_uom,
    lot_number,
    delivery_id,
    requested_quantity_uom,
    primary_uom_code,
    lift_no,
    delivery_name
),

-- ===== Configuration matching for dynamic output control =====
shipment_configs AS (
  SELECT DISTINCT
    wnd.delivery_id,
    wnd.delivery_name AS shipment_number,
    wdd.sales_order_number,
    wdd.organization_id,
    wnd.actual_ship_date,
    fabuv.bu_name          AS app_bu_name,
    ship_party.party_name  AS app_customer,
    hps.party_site_number  AS app_party_site_num,
    iop.organization_code  AS inventory_organization,
    esi.item_number
  FROM wsh_new_deliveries       wnd
  JOIN wsh_delivery_assignments wda ON wnd.delivery_id = wda.delivery_id
  JOIN wsh_delivery_details     wdd ON wda.delivery_detail_id = wdd.delivery_detail_id
  LEFT JOIN inv_org_parameters  iop ON wnd.organization_id = iop.organization_id
  LEFT JOIN fun_all_business_units_v fabuv ON iop.business_unit_id = fabuv.bu_id
  LEFT JOIN hz_parties          ship_party ON wdd.ship_to_party_id = ship_party.party_id
  LEFT JOIN egp_system_items_b  esi ON wdd.inventory_item_id = esi.inventory_item_id
                                   AND wdd.organization_id   = esi.organization_id
  LEFT JOIN hz_party_sites      hps ON wdd.ship_to_party_site_id = hps.party_site_id
                                   AND wdd.ship_to_party_id      = hps.party_id
),

all_matching_configs AS (
  SELECT
    sc.*,
    hre.extn_attribute_char023 AS no_of_copies,
    hre.extn_attribute_char006 AS record_rank,
    hre.extn_attribute_char021 AS config_item_number,
    hre.extn_attribute_char008 AS line_ids,
    (CASE WHEN hre.extn_attribute_char013 IS NOT NULL THEN 1 ELSE 0 END +
     CASE WHEN hre.extn_attribute_char014 IS NOT NULL THEN 1 ELSE 0 END +
     CASE WHEN hre.extn_attribute_char012 IS NOT NULL THEN 1 ELSE 0 END +
     CASE WHEN hre.extn_attribute_char010 IS NOT NULL THEN 1 ELSE 0 END +
     CASE WHEN hre.extn_attribute_char021 IS NOT NULL THEN 1 ELSE 0 END) AS match_specificity
  FROM shipment_configs sc
  JOIN hz_ref_entities hre ON hre.attribute_category = 'ShippingTable_c'
    AND hre.extn_attribute_char011 = 'Y'
    AND hre.extn_attribute_char009 IN ('Pack List', 'Tempel Pack List Report')
    AND hre.extn_attribute_char020 = :pEvent
    AND (hre.extn_attribute_char013 IS NULL OR UPPER(TRIM(hre.extn_attribute_char013)) = UPPER(TRIM(sc.app_bu_name)))
    AND (hre.extn_attribute_char014 IS NULL OR UPPER(TRIM(hre.extn_attribute_char014)) = UPPER(TRIM(sc.app_customer)))
    AND (hre.extn_attribute_char012 IS NULL OR UPPER(TRIM(hre.extn_attribute_char012)) = UPPER(TRIM(sc.inventory_organization)))
    AND (hre.extn_attribute_char010 IS NULL OR UPPER(TRIM(hre.extn_attribute_char010)) = UPPER(TRIM(sc.app_party_site_num)))
    AND (hre.extn_attribute_char021 IS NULL OR UPPER(TRIM(hre.extn_attribute_char021)) = UPPER(TRIM(sc.item_number)))
    AND (hre.extn_attribute_timestamp002 IS NULL OR sc.actual_ship_date >= hre.extn_attribute_timestamp002)
    AND (hre.extn_attribute_timestamp001 IS NULL OR sc.actual_ship_date <= hre.extn_attribute_timestamp001)
  WHERE :pEvent IS NOT NULL
),

best_config_per_item AS (
  SELECT
    delivery_id,
    item_number,
    no_of_copies,
    record_rank,
    line_ids,
    ROW_NUMBER() OVER (
      PARTITION BY delivery_id, item_number
      ORDER BY TO_NUMBER(record_rank), match_specificity DESC
    ) as rn
  FROM all_matching_configs
),

delivery_configs AS (
  SELECT
    delivery_id,
    no_of_copies,
    record_rank,
    COUNT(*) as config_count
  FROM best_config_per_item
  WHERE rn = 1
  GROUP BY delivery_id, no_of_copies, record_rank
),

-- ===== DATASET 1: G_3 - Lift-level totals (for templates requesting lift summaries) =====
lift_totals AS (
  SELECT
    la.delivery_id,
    la.lift_no,
    MIN(la.delivery_name)          AS delivery_name,
    MIN(la.src_uom)                AS src_uom,
    MIN(la.requested_quantity_uom) AS requested_quantity_uom,
    MIN(la.primary_uom_code)       AS primary_uom_code,
    ROUND(SUM(la.net_weight_num))  AS net_weight_num,
    ROUND(SUM(la.gross_cnvt_num))  AS gross_cnvt_num,
    ROUND(SUM(NVL(la.lbs_row,0)))  AS lbs_row_num
  FROM line_aggregates la
  GROUP BY la.delivery_id, la.lift_no
),

g3_output AS (
  SELECT
    lt.delivery_id,
    '1' AS no_of_copies,
    '1' AS record_rank,
    '1' AS match_rank,
    RTRIM(TO_CHAR(lt.net_weight_num, 'fm999G999G999D999',
          'NLS_NUMERIC_CHARACTERS = ''.,'''), '.') AS net_weight,
    lt.src_uom AS src_uom,
    RTRIM(TO_CHAR(lt.net_weight_num, 'fm999G999G999D999',
          'NLS_NUMERIC_CHARACTERS = ''.,'''), '.') AS net_weight_bkp,
    lt.lift_no,
    CAST(NULL AS VARCHAR2(30)) AS customer_part_id,
    CAST(NULL AS VARCHAR2(30)) AS temple_item,
    CAST(NULL AS VARCHAR2(30)) AS lot_number,
    RTRIM(TO_CHAR(lt.net_weight_num, 'fm999G999G999',
          'NLS_NUMERIC_CHARACTERS = ''.,'''), '.') AS pcs1,
    lt.lbs_row_num          AS lbs_row,
    lt.requested_quantity_uom AS requested_quantity_uom,
    lt.primary_uom_code       AS primary_uom_code,
    RTRIM(TO_CHAR(lt.gross_cnvt_num, 'fm999G999G999D999',
          'NLS_NUMERIC_CHARACTERS = ''.,'''), '.') AS gross_cnvt,
    lt.delivery_name,
    1   AS copy_no,
    '1' AS g1_key,
    'G3_LIFT_TOTALS' AS data_source
  FROM lift_totals lt
  WHERE :p_template IN ('Lift SOL UoM equal lbs','Lift SOL UoM Not equal lbs')

  UNION ALL

  SELECT DISTINCT
    la.delivery_id,
    '1' AS no_of_copies,
    '1' AS record_rank,
    '1' AS match_rank,
    RTRIM(
      TO_CHAR(la.net_weight_num, 'fm999G999G999D999', 'NLS_NUMERIC_CHARACTERS = ''.,'''), '.'
    ) AS net_weight,
    la.src_uom,
    RTRIM(
      TO_CHAR(la.net_weight_num, 'fm999G999G999D999', 'NLS_NUMERIC_CHARACTERS = ''.,'''), '.'
    ) AS net_weight_bkp,
    la.lift_no,
    la.customer_part_id,
    la.temple_item,
    CASE
      WHEN :p_template IN ('Lift SOL UoM equal lbs','Lift SOL UoM Not equal lbs') THEN NULL
      ELSE la.lot_number
    END AS lot_number,
    la.pcs1_formatted AS pcs1,
    ROUND(la.lbs_row) AS lbs_row,
    la.requested_quantity_uom,
    la.primary_uom_code,
    RTRIM(
      TO_CHAR(la.gross_cnvt_num, 'fm999G999G999D999', 'NLS_NUMERIC_CHARACTERS = ''.,'''), '.'
    ) AS gross_cnvt,
    la.delivery_name,
    1 AS copy_no,
    '1' AS g1_key,
    'G3_LINE_DETAILS' AS data_source
  FROM line_aggregates la
  WHERE :p_template NOT IN ('Lift SOL UoM equal lbs','Lift SOL UoM Not equal lbs')
),

-- ===== DATASET 2: DistinctCount - Delivery-level aggregates with lot/lift counts =====
distinctcount_output AS (
  -- When no Event parameter (default to single copy/rank)
  SELECT
    RTRIM(TO_CHAR(ROUND(SUM(lw.lift_net_wt)), 'fm999G999G999D999', 'NLS_NUMERIC_CHARACTERS = ''.,'''), '.') AS net_wt1_bkp,
    (SELECT COUNT(DISTINCT lot_number) FROM item_details WHERE delivery_id = lw.delivery_id) AS lot_dsc_cnt,
    COUNT(DISTINCT lw.lift_no) AS lift_dsc_cnt,
    RTRIM(TO_CHAR(ROUND(SUM(lw.lift_gross_wt)), 'fm999G999G999D999', 'NLS_NUMERIC_CHARACTERS = ''.,'''), '.') AS gross_cnvt_wt1_bkp,
    lw.delivery_name,
    LISTAGG(DISTINCT lw.lift_no, ',') WITHIN GROUP (ORDER BY lw.lift_no) AS lift_no,
    RTRIM(
      TO_CHAR(SUM(lw.lift_net_wt), 'fm999G999G999D999', 'NLS_NUMERIC_CHARACTERS = ''.,'''), '.'
    ) AS net_wt1,
    RTRIM(
      TO_CHAR(SUM(lw.lift_gross_wt), 'fm999G999G999D999', 'NLS_NUMERIC_CHARACTERS = ''.,'''), '.'
    ) AS gross_cnvt_wt1,
    lw.delivery_id,
    (SELECT MIN(temple_item) FROM item_details WHERE delivery_id = lw.delivery_id) as temple_item,
    '1' AS no_of_copies,
    '1' AS record_rank,
    '1' AS match_rank,
    1 AS copy_no,
    'DISTINCTCOUNT_NO_EVENT' AS data_source
  FROM lift_weights lw
  WHERE :pEvent IS NULL
  GROUP BY lw.delivery_name, lw.delivery_id

  UNION ALL

  -- When Event parameter specified (use config matching)
  SELECT
    RTRIM(TO_CHAR(ROUND(SUM(lw.lift_net_wt)), 'fm999G999G999D999', 'NLS_NUMERIC_CHARACTERS = ''.,'''), '.') AS net_wt1_bkp,
    (SELECT COUNT(DISTINCT id.lot_number)
     FROM item_details id
     JOIN best_config_per_item bcpi ON id.delivery_id = bcpi.delivery_id AND id.temple_item = bcpi.item_number
     WHERE id.delivery_id = lw.delivery_id AND bcpi.record_rank = dc.record_rank AND bcpi.rn = 1) AS lot_dsc_cnt,
    COUNT(DISTINCT lw.lift_no) AS lift_dsc_cnt,
    RTRIM(TO_CHAR(ROUND(SUM(lw.lift_gross_wt)), 'fm999G999G999D999', 'NLS_NUMERIC_CHARACTERS = ''.,'''), '.') AS gross_cnvt_wt1_bkp,
    lw.delivery_name,
    LISTAGG(DISTINCT lw.lift_no, ',') WITHIN GROUP (ORDER BY lw.lift_no) AS lift_no,
    RTRIM(
      TO_CHAR(SUM(lw.lift_net_wt), 'fm999G999G999D999', 'NLS_NUMERIC_CHARACTERS = ''.,'''), '.'
    ) AS net_wt1,
    RTRIM(
      TO_CHAR(SUM(lw.lift_gross_wt), 'fm999G999G999D999', 'NLS_NUMERIC_CHARACTERS = ''.,'''), '.'
    ) AS gross_cnvt_wt1,
    lw.delivery_id,
    (SELECT MIN(id.temple_item)
     FROM item_details id
     JOIN best_config_per_item bcpi ON id.delivery_id = bcpi.delivery_id AND id.temple_item = bcpi.item_number
     WHERE id.delivery_id = lw.delivery_id AND bcpi.record_rank = dc.record_rank AND bcpi.rn = 1) as temple_item,
    dc.no_of_copies,
    dc.record_rank,
    dc.record_rank AS match_rank,
    1 AS copy_no,
    'DISTINCTCOUNT_WITH_EVENT' AS data_source
  FROM lift_weights lw
  INNER JOIN delivery_configs dc ON lw.delivery_id = dc.delivery_id
  WHERE :pEvent IS NOT NULL
    AND EXISTS (
      SELECT 1
      FROM item_details id
      JOIN best_config_per_item bcpi ON id.delivery_id = bcpi.delivery_id AND id.temple_item = bcpi.item_number
      WHERE id.delivery_id = lw.delivery_id
        AND id.lift_no = lw.lift_no
        AND bcpi.record_rank = dc.record_rank
        AND bcpi.rn = 1
    )
  GROUP BY lw.delivery_name, lw.delivery_id, dc.no_of_copies, dc.record_rank
),

-- ===== DATASET 3: GrossNetWeight - Detailed weight breakdown for non-lbs UOM items =====
grossnetweight_base AS (
  SELECT
    esib.item_number,
    wc.inventory_item_id,
    wc.organization_id,
    (SELECT iop.organization_code
     FROM inv_org_parameters iop
     WHERE iop.organization_id = wc.organization_id
     FETCH FIRST 1 ROW ONLY) as org_code,
    wc.primary_uom_code,
    wc.shipped_quantity,
    wc.delivery_detail_id,
    wc.lift_no AS lift_number,
    wc.gross_wt AS lift_weight,
    wc.tare_wt AS tare_weight,
    wc.delivery_id,
    CASE
      WHEN :p_template IN ('Lift SOL UoM Not equal lbs', 'Lift SOL UoM equal lbs') THEN NULL
      ELSE wc.lot_number
    END AS lot_number,
    wc.millcoil,
    wc.lift_no,
    wc.pcs,
    wc.rws,
    CASE WHEN wc.src_uom = 'lbs' AND wc.primary_uom_code = 'row'
         THEN wc.shipped_quantity END AS lbs_row,
    CASE WHEN wc.src_uom = 'pcs' AND wc.primary_uom_code = 'pcs'
         THEN wc.shipped_quantity
         ELSE wc.shipped_quantity END AS pcs1,
    wc.customer_part_id,
    -- Conversion rate lookup
    (SELECT a.conversion_rate
     FROM rcs_item_uom_conversions a
     WHERE a.inventory_item_id = wc.inventory_item_id
       AND a.transaction_uom_code = 'lbs'
       AND ROWNUM = 1) AS conversion_rate,
    ROW_NUMBER() OVER (PARTITION BY wc.delivery_detail_id, wc.lift_no
                       ORDER BY esib.item_number) AS rn
  FROM weight_calculations wc
  JOIN egp_system_items_b esib ON wc.inventory_item_id = esib.inventory_item_id
                               AND wc.organization_id = esib.organization_id
  WHERE EXISTS (
    SELECT 1
    FROM rcs_item_uom_conversions a
    WHERE a.inventory_item_id = wc.inventory_item_id
      AND a.transaction_uom_code = 'lbs'
  )
),

lift_counts AS (
  SELECT
    lift_number,
    COUNT(DISTINCT delivery_detail_id) AS actual_lift_count
  FROM grossnetweight_base
  WHERE rn = 1
  GROUP BY lift_number
),

grossnetweight_output AS (
  SELECT DISTINCT
    bd.item_number,
    bd.primary_uom_code,
    bd.conversion_rate,
    bd.delivery_id,
    bd.lot_number,
    bd.millcoil,
    bd.lift_no,
    bd.customer_part_id,
    bd.rws,
    bd.pcs,
    bd.pcs1,
    ROUND(bd.lbs_row) AS lbs_row,
    ROUND((1 / bd.conversion_rate) * bd.shipped_quantity, 3) AS inverse_conversion_rate2,
    bd.inventory_item_id,
    bd.organization_id,
    bd.org_code,
    bd.lift_number,
    bd.lift_weight,
    bd.tare_weight,
    lc.actual_lift_count AS lift_count,
    CASE
      WHEN lc.actual_lift_count = 1 THEN 'UNIQUE_LIFTS'
      ELSE 'SIMILAR_LIFTS'
    END AS lift_group_type,
    -- Gross weight calculation
    CASE
      WHEN lc.actual_lift_count = 1 THEN
        ROUND((100.00 / 100) * bd.lift_weight, 0)
      ELSE
        ROUND(
          (ROUND((1 / bd.conversion_rate) * bd.shipped_quantity, 3) /
           SUM(CASE
               WHEN lc.actual_lift_count > 1
               THEN ROUND((1 / bd.conversion_rate) * bd.shipped_quantity, 3)
               ELSE 0
             END) OVER ()) * bd.lift_weight, 0
        )
    END AS gross_cnvt,
    -- Tare weight calculation
    CASE
      WHEN lc.actual_lift_count = 1 THEN
        ROUND((100.00 / 100) * bd.tare_weight, 0)
      ELSE
        ROUND(
          (ROUND((1 / bd.conversion_rate) * bd.shipped_quantity, 3) /
           SUM(CASE
               WHEN lc.actual_lift_count > 1
               THEN ROUND((1 / bd.conversion_rate) * bd.shipped_quantity, 3)
               ELSE 0
             END) OVER ()) * bd.tare_weight, 0
        )
    END AS individual_tare_weight,
    -- Net weight (gross - tare)
    (CASE
      WHEN lc.actual_lift_count = 1 THEN
        ROUND((100.00 / 100) * bd.lift_weight, 0)
      ELSE
        ROUND(
          (ROUND((1 / bd.conversion_rate) * bd.shipped_quantity, 3) /
           SUM(CASE
               WHEN lc.actual_lift_count > 1
               THEN ROUND((1 / bd.conversion_rate) * bd.shipped_quantity, 3)
               ELSE 0
             END) OVER ()) * bd.lift_weight, 0
        )
    END) - (CASE
      WHEN lc.actual_lift_count = 1 THEN
        ROUND((100.00 / 100) * bd.tare_weight, 0)
      ELSE
        ROUND(
          (ROUND((1 / bd.conversion_rate) * bd.shipped_quantity, 3) /
           SUM(CASE
               WHEN lc.actual_lift_count > 1
               THEN ROUND((1 / bd.conversion_rate) * bd.shipped_quantity, 3)
               ELSE 0
             END) OVER ()) * bd.tare_weight, 0
        )
    END) AS net_weight,
    'GROSSNETWEIGHT' AS data_source
  FROM grossnetweight_base bd
  JOIN lift_counts lc ON bd.lift_number = lc.lift_number
  WHERE bd.rn = 1
)

-- ===== FINAL OUTPUT: All three datasets combined =====
SELECT
  delivery_id,
  no_of_copies,
  record_rank,
  match_rank,
  net_weight,
  src_uom,
  net_weight_bkp,
  lift_no,
  customer_part_id,
  temple_item,
  lot_number,
  pcs1,
  lbs_row,
  requested_quantity_uom,
  primary_uom_code,
  gross_cnvt,
  delivery_name,
  copy_no,
  g1_key,
  data_source
FROM g3_output

UNION ALL

SELECT
  delivery_id,
  no_of_copies,
  record_rank,
  match_rank,
  net_wt1 AS net_weight,
  CAST(NULL AS VARCHAR2(10)) AS src_uom,
  net_wt1_bkp AS net_weight_bkp,
  lift_no,
  CAST(NULL AS VARCHAR2(30)) AS customer_part_id,
  temple_item,
  CAST(NULL AS VARCHAR2(30)) AS lot_number,
  CAST(NULL AS VARCHAR2(30)) AS pcs1,
  CAST(NULL AS NUMBER) AS lbs_row,
  CAST(NULL AS VARCHAR2(10)) AS requested_quantity_uom,
  CAST(NULL AS VARCHAR2(10)) AS primary_uom_code,
  gross_cnvt_wt1 AS gross_cnvt,
  delivery_name,
  copy_no,
  CAST(NULL AS VARCHAR2(10)) AS g1_key,
  data_source
FROM distinctcount_output

UNION ALL

SELECT
  delivery_id,
  CAST(NULL AS VARCHAR2(10)) AS no_of_copies,
  CAST(NULL AS VARCHAR2(10)) AS record_rank,
  CAST(NULL AS VARCHAR2(10)) AS match_rank,
  TO_CHAR(net_weight, 'fm999G999G999') AS net_weight,
  CAST(NULL AS VARCHAR2(10)) AS src_uom,
  CAST(NULL AS VARCHAR2(30)) AS net_weight_bkp,
  lift_no,
  customer_part_id,
  item_number AS temple_item,
  lot_number,
  TO_CHAR(pcs1, 'fm999G999G999') AS pcs1,
  lbs_row,
  CAST(NULL AS VARCHAR2(10)) AS requested_quantity_uom,
  primary_uom_code,
  TO_CHAR(gross_cnvt, 'fm999G999G999') AS gross_cnvt,
  CAST(NULL AS VARCHAR2(100)) AS delivery_name,
  CAST(NULL AS NUMBER) AS copy_no,
  CAST(NULL AS VARCHAR2(10)) AS g1_key,
  data_source
FROM grossnetweight_output

ORDER BY 12, 3, 5, 4
