WITH
item_details AS (
  SELECT DISTINCT 
    wd.lot_number                         AS lot_number,
    wd.source_header_number,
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
    END AS millcoil,
    lot.c_attribute11                     AS lift_no,
    wd.src_requested_quantity_uom         AS src_uom,
    wd.requested_quantity_uom,
    esib.primary_uom_code,
    wd.converted_quantity                 AS pcs1,
    (SELECT esib.item_number
       FROM egp_system_items_b esib
      WHERE esib.inventory_item_id = wd.inventory_item_id
        AND esib.organization_id   = wd.organization_id) AS temple_item,
    CASE WHEN esib.primary_uom_code = 'row' THEN wd.shipped_quantity END AS lbs_row,
    NVL(
      NVL(
        (SELECT dee.attribute_char1
           FROM doo_fulfill_lines_eff_b dee
           JOIN doo_fulfill_lines_all dfla
             ON dee.fulfill_line_id = dfla.fulfill_line_id
          WHERE dfla.fulfill_line_id = wd.source_shipment_id
            AND ROWNUM = 1),
        (SELECT ib.attribute3
           FROM egp_item_relationships_b ib
          WHERE ib.inventory_item_id = wd.inventory_item_id
            AND ROWNUM = 1)
      ),
      (SELECT ec.customer_item_number
         FROM egp_customer_items ec
         JOIN doo_fulfill_lines_all dfla
           ON ec.customer_item_id = dfla.customer_item_id
        WHERE dfla.fulfill_line_id = wd.source_shipment_id
          AND ROWNUM = 1)
    ) AS customer_part_id,
    lot.c_attribute12                     AS gross_wt,
    lot.c_attribute13                     AS tare_wt,
    wnd.delivery_name,
    wda.delivery_id,

    /* ===== numeric allocations (UNROUNDED) ===== */
    CASE
      WHEN wd.requested_quantity_uom = 'lbs' THEN
        NVL(wd.shipped_quantity, 0)
        / NULLIF(SUM(NVL(wd.shipped_quantity,1))
                 OVER (PARTITION BY lot.c_attribute11, wd.requested_quantity_uom), 0)
        * (
            NVL(CASE WHEN REGEXP_LIKE(lot.c_attribute12, '^[0-9]+\.?[0-9]*$')
                     THEN TO_NUMBER(lot.c_attribute12) ELSE 0 END, 0)
          - NVL(CASE WHEN REGEXP_LIKE(lot.c_attribute13, '^[0-9]+\.?[0-9]*$')
                     THEN TO_NUMBER(lot.c_attribute13) ELSE 0 END, 0)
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
              AND e.delivery_id          = wnd.delivery_id
              AND d.c_attribute11        = lot.c_attribute11
          ) >= 1 THEN
            NVL(CASE WHEN REGEXP_LIKE(lot.c_attribute12, '^[0-9]+\.?[0-9]*$')
                     THEN TO_NUMBER(lot.c_attribute12) ELSE 0 END, 0)
          -
            NVL(CASE WHEN REGEXP_LIKE(lot.c_attribute13, '^[0-9]+\.?[0-9]*$')
                     THEN TO_NUMBER(lot.c_attribute13) ELSE 0 END, 0)
          ELSE
            (
              (
                1 / (
                  SELECT a.conversion_rate
                  FROM rcs_item_uom_conversions a
                  WHERE a.inventory_item_id    = wd.inventory_item_id
                    AND a.transaction_uom_code = 'lbs'
                    AND ROWNUM = 1
                ) * wd.shipped_quantity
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
                  AND e.delivery_id          = wnd.delivery_id
                  AND d.c_attribute11        = lot.c_attribute11
              )
            )
            *
            (
              NVL(CASE WHEN REGEXP_LIKE(lot.c_attribute12, '^[0-9]+\.?[0-9]*$')
                       THEN TO_NUMBER(lot.c_attribute12) ELSE 0 END, 0)
            -
              NVL(CASE WHEN REGEXP_LIKE(lot.c_attribute13, '^[0-9]+\.?[0-9]*$')
                       THEN TO_NUMBER(lot.c_attribute13) ELSE 0 END, 0)
            )
        END
    END AS net_weight_unrounded,

    CASE
      WHEN wd.requested_quantity_uom = 'lbs' THEN
        NVL(wd.shipped_quantity, 0)
        / NULLIF(SUM(NVL(wd.shipped_quantity,1))
                 OVER (PARTITION BY lot.c_attribute11, wd.requested_quantity_uom), 0)
        * NVL(CASE WHEN REGEXP_LIKE(lot.c_attribute12, '^[0-9]+\.?[0-9]*$')
                   THEN TO_NUMBER(lot.c_attribute12) ELSE 0 END, 0)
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
              AND e.delivery_id          = wnd.delivery_id
              AND d.c_attribute11        = lot.c_attribute11
          ) >= 1 THEN
            NVL(CASE WHEN REGEXP_LIKE(lot.c_attribute12, '^[0-9]+\.?[0-9]*$')
                     THEN TO_NUMBER(lot.c_attribute12) ELSE 0 END, 0)
          ELSE
            (
              (
                1 / (
                  SELECT a.conversion_rate
                  FROM rcs_item_uom_conversions a
                  WHERE a.inventory_item_id    = wd.inventory_item_id
                    AND a.transaction_uom_code = 'lbs'
                    AND ROWNUM = 1
                ) * wd.shipped_quantity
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
                  AND e.delivery_id          = wnd.delivery_id
                  AND d.c_attribute11        = lot.c_attribute11
              )
            )
            * NVL(CASE WHEN REGEXP_LIKE(lot.c_attribute12, '^[0-9]+\.?[0-9]*$')
                       THEN TO_NUMBER(lot.c_attribute12) ELSE 0 END, 0)
        END
    END AS gross_cnvt_unrounded,

    /* ===== formatted columns you already had ===== */
    TO_CHAR(
      CASE
        WHEN wd.requested_quantity_uom = 'lbs' THEN
          ROUND(
            NVL(wd.shipped_quantity, 0) /
            NULLIF(SUM(NVL(wd.shipped_quantity,1))
                   OVER (PARTITION BY lot.c_attribute11, wd.requested_quantity_uom), 0)
            *
            (NVL(CASE WHEN REGEXP_LIKE(lot.c_attribute12, '^[0-9]+\.?[0-9]*$')
                      THEN TO_NUMBER(lot.c_attribute12) ELSE 0 END, 0)
             -
             NVL(CASE WHEN REGEXP_LIKE(lot.c_attribute13, '^[0-9]+\.?[0-9]*$')
                      THEN TO_NUMBER(lot.c_attribute13) ELSE 0 END, 0))
          )
        ELSE
          ROUND(
            NVL(CASE WHEN REGEXP_LIKE(lot.c_attribute12, '^[0-9]+\.?[0-9]*$')
                     THEN TO_NUMBER(lot.c_attribute12) ELSE 0 END, 0)
            -
            NVL(CASE WHEN REGEXP_LIKE(lot.c_attribute13, '^[0-9]+\.?[0-9]*$')
                     THEN TO_NUMBER(lot.c_attribute13) ELSE 0 END, 0), 3
          )
      END, 'FM999G999G999D999', 'NLS_NUMERIC_CHARACTERS = ''.,''') AS net_weight_bkp,

    TO_CHAR(
      CASE
        WHEN wd.requested_quantity_uom = 'lbs' THEN
          ROUND(
            NVL(wd.shipped_quantity, 0) /
            NULLIF(SUM(NVL(wd.shipped_quantity,1))
                   OVER (PARTITION BY lot.c_attribute11, wd.requested_quantity_uom), 0)
            * NVL(CASE WHEN REGEXP_LIKE(lot.c_attribute12, '^[0-9]+\.?[0-9]*$')
                       THEN TO_NUMBER(lot.c_attribute12) ELSE 0 END, 0)
          )
        ELSE
          ROUND(
            NVL(CASE WHEN REGEXP_LIKE(lot.c_attribute12, '^[0-9]+\.?[0-9]*$')
                     THEN TO_NUMBER(lot.c_attribute12) ELSE 0 END, 0), 3
          )
      END, 'FM999G999G999', 'NLS_NUMERIC_CHARACTERS = ''.,''') AS gross_cnvt,

    TO_CHAR(
      CASE
        WHEN wd.requested_quantity_uom = 'lbs' THEN
          ROUND(
            NVL(wd.shipped_quantity, 0) /
            NULLIF(SUM(NVL(wd.shipped_quantity,1))
                   OVER (PARTITION BY lot.c_attribute11, wd.requested_quantity_uom), 0)
            *
            (NVL(CASE WHEN REGEXP_LIKE(lot.c_attribute12, '^[0-9]+\.?[0-9]*$')
                      THEN TO_NUMBER(lot.c_attribute12) ELSE 0 END, 0)
             -
             NVL(CASE WHEN REGEXP_LIKE(lot.c_attribute13, '^[0-9]+\.?[0-9]*$')
                      THEN TO_NUMBER(lot.c_attribute13) ELSE 0 END, 0))
          , 3)
        ELSE
          ROUND(
            NVL(CASE WHEN REGEXP_LIKE(lot.c_attribute12, '^[0-9]+\.?[0-9]*$')
                     THEN TO_NUMBER(lot.c_attribute12) ELSE 0 END, 0)
            -
            NVL(CASE WHEN REGEXP_LIKE(lot.c_attribute13, '^[0-9]+\.?[0-9]*$')
                     THEN TO_NUMBER(lot.c_attribute13) ELSE 0 END, 0), 3
          )
      END, 'FM999G999G999D000', 'NLS_NUMERIC_CHARACTERS = ''.,''') AS net_weight1

  FROM wsh_delivery_details      wd
  JOIN inv_lot_numbers           lot ON wd.lot_number       = lot.lot_number
                                    AND wd.inventory_item_id = lot.inventory_item_id
  JOIN wsh_delivery_assignments  wda ON wd.delivery_detail_id = wda.delivery_detail_id
  JOIN wsh_new_deliveries        wnd ON wda.delivery_id       = wnd.delivery_id
                                    AND lot.organization_id   = wnd.organization_id
  JOIN egp_system_items_b        esib ON esib.inventory_item_id = wd.inventory_item_id
                                    AND esib.organization_id    = wd.organization_id
),
base_data AS (
  SELECT 
    RTRIM(TO_CHAR(ROUND(SUM(TO_NUMBER(net_weight_bkp,'fm999G999G999D999',
           'NLS_NUMERIC_CHARACTERS = ''.,'''))),
           'fm999G999G999D999','NLS_NUMERIC_CHARACTERS = ''.,'''),'.') AS net_weight_bkp,
    lift_no,
    RTRIM(TO_CHAR(ROUND(SUM(TO_NUMBER(net_weight1,'fm999G999G999D999',
           'NLS_NUMERIC_CHARACTERS = ''.,''')), 3),
           'fm999G999G999D990','NLS_NUMERIC_CHARACTERS = ''.,'''),'.') AS net_weight1,
    customer_part_id,
    lot_number,
    src_uom,
    delivery_id,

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
    END AS pcs1,

    /* numeric measures for lift rollup */
    (
      SUM(ROUND(net_weight_unrounded))
      + CASE
          WHEN ROW_NUMBER() OVER (PARTITION BY lift_no ORDER BY customer_part_id DESC) = 1
          THEN SUM(SUM(net_weight_unrounded - ROUND(net_weight_unrounded)))
               OVER (PARTITION BY lift_no)
          ELSE 0
        END
    ) AS net_weight_num,

    (
      SUM(ROUND(gross_cnvt_unrounded)) 
      + CASE 
          WHEN ROW_NUMBER() OVER (PARTITION BY lift_no ORDER BY customer_part_id DESC) = 1 THEN
            SUM(SUM(gross_cnvt_unrounded - ROUND(gross_cnvt_unrounded)))
              OVER (PARTITION BY lift_no)
          ELSE 0
        END
    ) AS gross_cnvt_num,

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
    ) AS net_weight,

    RTRIM(
      TO_CHAR(
        SUM(ROUND(gross_cnvt_unrounded)) 
        + CASE 
            WHEN ROW_NUMBER() OVER (PARTITION BY lift_no ORDER BY customer_part_id DESC) = 1 THEN
              SUM(SUM(gross_cnvt_unrounded - ROUND(gross_cnvt_unrounded)))
                OVER (PARTITION BY lift_no)
            ELSE 0
          END,
        'fm999G999G999D999',
        'NLS_NUMERIC_CHARACTERS = ''.,'''
      ),
      '.'
    ) AS gross_cnvt,

    lbs_row,
    temple_item,
    requested_quantity_uom,
    primary_uom_code,
    RTRIM(TO_CHAR(ROUND(SUM(TO_NUMBER(gross_cnvt,'fm999G999G999D999',
           'NLS_NUMERIC_CHARACTERS = ''.,'''))),
           'fm999G999G999D999','NLS_NUMERIC_CHARACTERS = ''.,'''),'.') AS gross_cnvt_bkp,
    delivery_name
  FROM item_details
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
  ORDER BY lift_no
),

final_data AS (
  SELECT
    bd.*,
    '1' AS no_of_copies,
    '1' AS record_rank,
    '1' AS match_rank,
    1   AS copy_no,
    NULL AS line_ids
  FROM base_data bd
  WHERE :pEvent IS NULL

  UNION ALL

  SELECT
    bd.*,
    NVL(sc.no_of_copies, '1') AS no_of_copies,
    NVL(sc.record_rank, '1')  AS record_rank,
    NVL(sc.record_rank, '1')  AS match_rank,
    1 AS copy_no,
    sc.line_ids
  FROM base_data bd
  INNER JOIN (
    SELECT 
      delivery_id,
      item_number,
      line_ids,
      no_of_copies,
      record_rank
    FROM (
      SELECT
        sc.*,
        hre.extn_attribute_char023 AS no_of_copies,
        hre.extn_attribute_char006 AS record_rank,
        hre.extn_attribute_char021 AS config_item_number,
        hre.extn_attribute_char008 AS line_ids,
        ROW_NUMBER() OVER (
          PARTITION BY sc.delivery_id, sc.item_number
          ORDER BY TO_NUMBER(hre.extn_attribute_char006),
                   (CASE WHEN hre.extn_attribute_char013 IS NOT NULL THEN 1 ELSE 0 END +
                    CASE WHEN hre.extn_attribute_char014 IS NOT NULL THEN 1 ELSE 0 END +
                    CASE WHEN hre.extn_attribute_char012 IS NOT NULL THEN 1 ELSE 0 END +
                    CASE WHEN hre.extn_attribute_char010 IS NOT NULL THEN 1 ELSE 0 END +
                    CASE WHEN hre.extn_attribute_char021 IS NOT NULL THEN 1 ELSE 0 END) DESC
        ) AS rn
      FROM (
        SELECT DISTINCT
          wnd.delivery_id,
          wnd.delivery_name AS shipment_number,
          wdd.sales_order_number,
          wnd.actual_ship_date,
          wdd.organization_id,    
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
      ) sc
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
    ) ranked_configs
    WHERE rn = 1
  ) sc
  ON bd.delivery_id = sc.delivery_id AND bd.temple_item = sc.item_number
  WHERE :pEvent IS NOT NULL
),

/* ===== totals per lift ===== */
lift_totals AS (
  SELECT
    final_data.delivery_id,
    final_data.lift_no,
    MIN(final_data.delivery_name)          AS delivery_name,
    MIN(final_data.src_uom)                AS src_uom,
    MIN(final_data.requested_quantity_uom) AS requested_quantity_uom,
    MIN(final_data.primary_uom_code)       AS primary_uom_code,
    ROUND(SUM(final_data.net_weight_num))  AS net_weight_num,
    ROUND(SUM(final_data.gross_cnvt_num))  AS gross_cnvt_num,
    ROUND(SUM(NVL(final_data.lbs_row,0)))  AS lbs_row_num
  FROM final_data
  GROUP BY final_data.delivery_id, final_data.lift_no
)

/* ========================= FINAL OUTPUT ========================= */
SELECT
  lift_totals.delivery_id,
  '1' AS no_of_copies,
  '1' AS record_rank,
  '1' AS match_rank,
  RTRIM(TO_CHAR(lift_totals.net_weight_num, 'fm999G999G999D999',
        'NLS_NUMERIC_CHARACTERS = ''.,'''), '.') AS net_weight,
  lift_totals.src_uom AS src_uom,
  RTRIM(TO_CHAR(lift_totals.net_weight_num, 'fm999G999G999D999',
        'NLS_NUMERIC_CHARACTERS = ''.,'''), '.') AS net_weight_bkp,
  lift_totals.lift_no,
  CAST(NULL AS VARCHAR2(30)) AS customer_part_id,
  CAST(NULL AS VARCHAR2(30)) AS temple_item,
  CAST(NULL AS VARCHAR2(30)) AS lot_number,
  RTRIM(TO_CHAR(lift_totals.net_weight_num, 'fm999G999G999',
        'NLS_NUMERIC_CHARACTERS = ''.,'''), '.') AS pcs1,
  lift_totals.lbs_row_num          AS lbs_row,
  lift_totals.requested_quantity_uom AS requested_quantity_uom,
  lift_totals.primary_uom_code       AS primary_uom_code,
  RTRIM(TO_CHAR(lift_totals.gross_cnvt_num, 'fm999G999G999D999',
        'NLS_NUMERIC_CHARACTERS = ''.,'''), '.') AS gross_cnvt,
  lift_totals.delivery_name,
  1   AS copy_no,
  '1' AS g1_key
FROM lift_totals
WHERE :p_template IN ('Lift SOL UoM equal lbs','Lift SOL UoM Not equal lbs')

UNION ALL

SELECT DISTINCT
  final_data.delivery_id,
  final_data.no_of_copies,
  final_data.record_rank,
  final_data.match_rank,
  final_data.net_weight,
  final_data.src_uom,
  final_data.net_weight_bkp,
  final_data.lift_no,
  final_data.customer_part_id,
  final_data.temple_item,
  CASE 
    WHEN :p_template IN ('Lift SOL UoM equal lbs','Lift SOL UoM Not equal lbs') THEN NULL
    ELSE final_data.lot_number
  END AS lot_number,
  final_data.pcs1,
  ROUND(final_data.lbs_row) AS lbs_row,
  final_data.requested_quantity_uom,
  final_data.primary_uom_code,
  final_data.gross_cnvt,
  final_data.delivery_name,
  final_data.copy_no,
  '1' AS g1_key
FROM final_data
WHERE :p_template NOT IN ('Lift SOL UoM equal lbs','Lift SOL UoM Not equal lbs')
ORDER BY delivery_name, record_rank, temple_item
