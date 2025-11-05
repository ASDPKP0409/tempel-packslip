/*
================================================================================
CONSOLIDATED LINE DETAILS QUERY
================================================================================
This query consolidates the following individual queries:
- ShipmentLines.sql
- LotNotLbs.sql
- QtyStk.sql
- UniqueLift.sql
- TransferOrder.sql

Purpose: Provides comprehensive line-level details including weights, quantities,
         and lot information for all delivery lines.

Reduction: 5 queries → 1 query
================================================================================
*/

WITH item_details AS (
  SELECT DISTINCT
    wd.SOURCE_HEADER_NUMBER,
    wd.LOT_NUMBER AS Lot_Number,

    -- Item Information
    (SELECT esib.item_number
     FROM egp_system_items_b esib
     WHERE esib.inventory_item_id = wd.inventory_item_id
       AND esib.organization_id = wd.organization_id) AS Temple_item,

    (SELECT esib.description
     FROM egp_system_items_tl esib
     WHERE esib.inventory_item_id = wd.inventory_item_id
       AND esib.organization_id = wd.organization_id
       AND ROWNUM = 1) AS description,

    -- Mill Coil Check (for Steel products)
    CASE
      WHEN (
        SELECT COUNT(1)
        FROM egp_item_cat_assignments itemcats,
             egp_category_sets_b catsets,
             egp_categories_vl ect,
             egp_item_categories eic,
             egp_system_items_b esib
        WHERE catsets.category_set_id = itemcats.category_set_id
          AND esib.inventory_item_id = itemcats.inventory_item_id
          AND itemcats.category_id = ect.category_id
          AND eic.inventory_item_id = esib.inventory_item_id
          AND eic.organization_id = wd.organization_id
          AND eic.category_id = ect.category_id
          AND itemcats.organization_id = esib.master_org_id
          AND esib.inventory_item_id = wd.inventory_item_id
          AND esib.organization_id = wd.organization_id
          AND UPPER(catsets.catalog_code) = 'PRODUCT FAMILY'
          AND ect.CATEGORY_NAME LIKE 'Steel%'
          AND ROWNUM = 1
      ) >= 1 THEN lt.C_ATTRIBUTE1
      ELSE NULL
    END AS MILLCOIL,

    lt.C_ATTRIBUTE11 AS lift_no,
    lt.C_ATTRIBUTE11 AS skid,
    lt.C_ATTRIBUTE13 AS Tare_wt,
    lt.C_ATTRIBUTE12 AS Gross_Wt,

    -- Customer Part ID (multi-source lookup)
    NVL(
      NVL(
        (SELECT DEE.ATTRIBUTE_CHAR1
         FROM Doo_Fulfill_Lines_Eff_b DEE, doo_fulfill_lines_all dfla
         WHERE dee.fulfill_line_id = dfla.fulfill_line_id
           AND dfla.fulfill_line_id = wd.Source_shipment_id
           AND ROWNUM = 1),
        (SELECT IB.ATTRIBUTE3
         FROM EGP_ITEM_RELATIONSHIPS_B IB
         WHERE IB.INVENTORY_ITEM_ID = WD.INVENTORY_ITEM_ID
           AND ROWNUM = 1)
      ),
      (SELECT ec.CUSTOMER_ITEM_NUMBER
       FROM EGP_CUSTOMER_ITEMS EC, doo_fulfill_lines_all dfla
       WHERE ec.CUSTOMER_ITEM_ID = dfla.customer_item_id
         AND dfla.fulfill_line_id = wd.Source_shipment_id
         AND ROWNUM = 1)
    ) AS customer_part_id,

    -- Order Line Info
    wd.Source_shipment_id,
    wd.SALES_ORDER_LINE_NUMBER AS LNO,
    (SELECT dl.DISPLAY_LINE_NUMBER
     FROM doo_fulfill_lines_all df, DOO_LINES_ALL dl
     WHERE df.fulfill_line_id = wd.Source_shipment_id
       AND dl.LINE_ID = df.line_id
       AND df.STATUS_CODE <> 'BACKORDERED') AS SOLN,

    -- UOM Information
    wd.SRC_REQUESTED_QUANTITY AS Pieces,
    wd.SRC_REQUESTED_QUANTITY_UOM AS SRC_UOM,
    wd.REQUESTED_QUANTITY_UOM,
    NVL((SELECT dl.ORDERED_UOM
         FROM doo_fulfill_lines_all df, DOO_LINES_ALL dl
         WHERE df.fulfill_line_id = wd.source_shipment_id
           AND dl.LINE_ID = df.line_id
           AND df.STATUS_CODE <> 'BACKORDERED'),
        wd.SRC_REQUESTED_QUANTITY_UOM) AS UOM,
    wd.REQUESTED_QUANTITY_UOM AS UOM1,

    -- Primary UOM from Item Master
    (SELECT esib.PRIMARY_UOM_CODE
     FROM egp_system_items_b esib
     WHERE esib.inventory_item_id = wd.inventory_item_id
       AND esib.organization_id = wd.organization_id) AS PRIMARY_UOM_CODE,

    -- Quantities
    wd.SHIPPED_QUANTITY,
    WD.CONVERTED_QUANTITY,
    (SELECT df.CUSTOMER_PO_LINE_NUMBER
     FROM doo_fulfill_lines_all df, DOO_LINES_ALL dl
     WHERE df.fulfill_line_id = wd.source_shipment_id
       AND dl.LINE_ID = df.line_id
       AND df.STATUS_CODE <> 'BACKORDERED') AS CUSTOMER_PO_LINE_NUMBER,

    -- Unit Conversions for non-lbs UOMs
    CASE
      WHEN SRC_REQUESTED_QUANTITY_UOM <> 'lbs' AND
           (SELECT esib.PRIMARY_UOM_CODE FROM egp_system_items_b esib
            WHERE esib.inventory_item_id = wd.inventory_item_id AND esib.organization_id = wd.organization_id) = 'row'
      THEN inv_convert.inv_um_convert(wd.inventory_item_id, NULL, LT.C_ATTRIBUTE13,
                                      (SELECT PRIMARY_UOM_CODE FROM egp_system_items_b WHERE inventory_item_id = wd.inventory_item_id AND organization_id = wd.organization_id),
                                      'row', NULL, NULL)
    END AS row_wt,

    CASE
      WHEN SRC_REQUESTED_QUANTITY_UOM <> 'lbs' AND
           (SELECT esib.PRIMARY_UOM_CODE FROM egp_system_items_b esib
            WHERE esib.inventory_item_id = wd.inventory_item_id AND esib.organization_id = wd.organization_id) = 'row'
      THEN GREATEST(inv_convert.inv_um_convert(Wd.inventory_item_id, 0, Wd.shipped_quantity,
                                                Wd.SRC_REQUESTED_QUANTITY_UOM, 'pcs', NULL, NULL), 0)
    END AS pcs,

    CASE
      WHEN SRC_REQUESTED_QUANTITY_UOM <> 'lbs' AND
           (SELECT esib.PRIMARY_UOM_CODE FROM egp_system_items_b esib
            WHERE esib.inventory_item_id = wd.inventory_item_id AND esib.organization_id = wd.organization_id) = 'row'
      THEN GREATEST(inv_convert.inv_um_convert(Wd.inventory_item_id, 0, Wd.shipped_quantity,
                                                Wd.SRC_REQUESTED_QUANTITY_UOM, 'row', NULL, NULL), 0)
    END AS rws,

    CASE
      WHEN (SELECT esib.PRIMARY_UOM_CODE FROM egp_system_items_b esib
            WHERE esib.inventory_item_id = wd.inventory_item_id AND esib.organization_id = wd.organization_id) = 'row'
      THEN Wd.shipped_quantity
    END AS lbs_row,

    Wd.CONVERTED_QUANTITY AS pcs1,

    -- Delivery Information
    wnd.delivery_name,
    Wnd.Delivery_id,
    wd.inventory_item_id,
    wd.organization_id

  FROM
    Wsh_delivery_details Wd
    JOIN Wsh_delivery_assignments Wda ON Wd.Delivery_detail_id = Wda.Delivery_detail_id
    JOIN Wsh_new_deliveries Wnd ON Wda.Delivery_id = Wnd.Delivery_id
    LEFT JOIN inv_lot_numbers lt ON wd.lot_number = lt.lot_number
                                 AND wd.INVENTORY_ITEM_ID = lt.INVENTORY_ITEM_ID
                                 AND wd.organization_id = lt.organization_id
),

-- Weight Calculations (handles both lbs and non-lbs UOMs)
weight_calculations AS (
  SELECT
    id.*,

    -- Gross Weight Converted
    TO_CHAR(
      CASE
        WHEN id.requested_quantity_uom = 'lbs' THEN
          ROUND(
            NVL(id.shipped_quantity, 0) / NULLIF(SUM(NVL(id.shipped_quantity,1))
            OVER (PARTITION BY id.lift_no, id.requested_quantity_uom), 0)
            * NVL(CASE WHEN REGEXP_LIKE(id.Gross_Wt, '^\\d+\\.?\\d*$') THEN TO_NUMBER(id.Gross_Wt) ELSE 0 END, 0)
          )
        ELSE
          ROUND(
            (
              ROUND(1 / (
                SELECT a.conversion_rate
                FROM rcs_item_uom_conversions a
                WHERE a.inventory_item_id = id.inventory_item_id
                  AND a.transaction_uom_code = 'lbs'
                  AND ROWNUM = 1
              ) * id.shipped_quantity, 3)
              /
              (
                SELECT SUM(ROUND((1 / a.conversion_rate) * c.shipped_quantity, 3))
                FROM rcs_item_uom_conversions a
                JOIN wsh_delivery_details c ON a.inventory_item_id = c.inventory_item_id
                JOIN wsh_delivery_assignments e ON c.delivery_detail_id = e.delivery_detail_id
                JOIN inv_lot_numbers d ON c.inventory_item_id = d.inventory_item_id AND c.lot_number = d.lot_number
                WHERE a.transaction_uom_code = 'lbs'
                  AND e.delivery_id = id.delivery_id
                  AND d.c_attribute11 = id.lift_no
              )
            )
            * NVL(CASE WHEN REGEXP_LIKE(id.Gross_Wt, '^\\d+\\.?\\d*$') THEN TO_NUMBER(id.Gross_Wt) ELSE 0 END, 0)
          , 0)
      END,
      'fm999G999G999D999',
      'NLS_NUMERIC_CHARACTERS = ''.,'''
    ) AS GROSS_CNVT,

    -- Gross Weight Unrounded
    CASE
      WHEN id.requested_quantity_uom = 'lbs' THEN
        NVL(id.shipped_quantity, 0)
        / NULLIF(
            SUM(NVL(id.shipped_quantity,1))
            OVER (PARTITION BY id.lift_no, id.requested_quantity_uom), 0
        )
        * NVL(
            CASE
              WHEN REGEXP_LIKE(id.Gross_Wt, '^[0-9]+\\.?[0-9]*$') THEN TO_NUMBER(id.Gross_Wt)
              ELSE 0
            END, 0
        )
      ELSE
        CASE
          WHEN (
            SELECT COUNT(DISTINCT c.delivery_detail_id)
            FROM rcs_item_uom_conversions a
            JOIN wsh_delivery_details c ON a.inventory_item_id = c.inventory_item_id
            JOIN wsh_delivery_assignments e ON c.delivery_detail_id = e.delivery_detail_id
            JOIN inv_lot_numbers d ON c.inventory_item_id = d.inventory_item_id AND c.lot_number = d.lot_number
            WHERE a.transaction_uom_code = 'lbs'
              AND e.delivery_id = id.delivery_id
              AND d.c_attribute11 = id.lift_no
          ) >= 1 THEN
            NVL(
              CASE
                WHEN REGEXP_LIKE(id.Gross_Wt, '^[0-9]+\\.?[0-9]*$') THEN TO_NUMBER(id.Gross_Wt)
                ELSE 0
              END, 0
            )
          ELSE
            (
              (
                1 / (
                  SELECT a.conversion_rate
                  FROM rcs_item_uom_conversions a
                  WHERE a.inventory_item_id = id.inventory_item_id
                    AND a.transaction_uom_code = 'lbs'
                    AND ROWNUM = 1
                )
                * id.shipped_quantity
              )
              /
              (
                SELECT SUM((1 / a.conversion_rate) * c.shipped_quantity)
                FROM rcs_item_uom_conversions a
                JOIN wsh_delivery_details c ON a.inventory_item_id = c.inventory_item_id
                JOIN wsh_delivery_assignments e ON c.delivery_detail_id = e.delivery_detail_id
                JOIN inv_lot_numbers d ON c.inventory_item_id = d.inventory_item_id AND c.lot_number = d.lot_number
                WHERE a.transaction_uom_code = 'lbs'
                  AND e.delivery_id = id.delivery_id
                  AND d.c_attribute11 = id.lift_no
              )
            )
            * NVL(
                CASE
                  WHEN REGEXP_LIKE(id.Gross_Wt, '^[0-9]+\\.?[0-9]*$') THEN TO_NUMBER(id.Gross_Wt)
                  ELSE 0
                END, 0
            )
        END
    END AS gross_cnvt_unrounded,

    -- Net Weight Calculation
    CASE
      WHEN id.requested_quantity_uom = 'lbs' THEN
        (
          NVL(id.shipped_quantity, 0) / NULLIF(
            SUM(NVL(id.shipped_quantity,1))
            OVER (PARTITION BY id.lift_no, id.requested_quantity_uom), 0
          )
          * (
            NVL(CASE WHEN REGEXP_LIKE(id.Gross_Wt, '^[0-9]+\\.?[0-9]*$')
                    THEN TO_NUMBER(id.Gross_Wt) ELSE 0 END, 0)
            -
            NVL(CASE WHEN REGEXP_LIKE(id.Tare_wt, '^[0-9]+\\.?[0-9]*$')
                    THEN TO_NUMBER(id.Tare_wt) ELSE 0 END, 0)
          )
        )
      ELSE
        CASE
          WHEN (
            SELECT COUNT(DISTINCT c.delivery_detail_id)
            FROM rcs_item_uom_conversions a
            JOIN wsh_delivery_details c ON a.inventory_item_id = c.inventory_item_id
            JOIN wsh_delivery_assignments e ON c.delivery_detail_id = e.delivery_detail_id
            JOIN inv_lot_numbers d ON c.inventory_item_id = d.inventory_item_id AND c.lot_number = d.lot_number
            WHERE a.transaction_uom_code = 'lbs'
              AND e.delivery_id = id.delivery_id
              AND d.c_attribute11 = id.lift_no
          ) >= 1 THEN
            (
              NVL(CASE WHEN REGEXP_LIKE(id.Gross_Wt, '^[0-9]+\\.?[0-9]*$')
                      THEN TO_NUMBER(id.Gross_Wt) ELSE 0 END, 0)
              -
              NVL(CASE WHEN REGEXP_LIKE(id.Tare_wt, '^[0-9]+\\.?[0-9]*$')
                      THEN TO_NUMBER(id.Tare_wt) ELSE 0 END, 0)
            )
          ELSE
            (
              (
                (
                  1 / (
                    SELECT a.conversion_rate
                    FROM rcs_item_uom_conversions a
                    WHERE a.inventory_item_id = id.inventory_item_id
                      AND a.transaction_uom_code = 'lbs'
                      AND ROWNUM = 1
                  ) * id.shipped_quantity
                )
                /
                (
                  SELECT SUM((1 / a.conversion_rate) * c.shipped_quantity)
                  FROM rcs_item_uom_conversions a
                  JOIN wsh_delivery_details c ON a.inventory_item_id = c.inventory_item_id
                  JOIN wsh_delivery_assignments e ON c.delivery_detail_id = e.delivery_detail_id
                  JOIN inv_lot_numbers d ON c.inventory_item_id = d.inventory_item_id AND c.lot_number = d.lot_number
                  WHERE a.transaction_uom_code = 'lbs'
                    AND e.delivery_id = id.delivery_id
                    AND d.c_attribute11 = id.lift_no
                )
              )
              *
              (
                NVL(CASE WHEN REGEXP_LIKE(id.Gross_Wt, '^[0-9]+\\.?[0-9]*$')
                        THEN TO_NUMBER(id.Gross_Wt) ELSE 0 END, 0)
                -
                NVL(CASE WHEN REGEXP_LIKE(id.Tare_wt, '^[0-9]+\\.?[0-9]*$')
                        THEN TO_NUMBER(id.Tare_wt) ELSE 0 END, 0)
              )
            )
        END
    END AS Net_weight_unrounded

  FROM item_details id
),

-- Aggregated Data by Lift
base_data AS (
  SELECT
    RTRIM(TO_CHAR(ROUND(SUM(TO_NUMBER(GROSS_CNVT,'fm999G999G999D999','NLS_NUMERIC_CHARACTERS = ''.,'''))),'fm999G999G999D999','NLS_NUMERIC_CHARACTERS = ''.,'''),'.') AS GROSS_CNVT_bkp,

    RTRIM(
      TO_CHAR(
        SUM(ROUND(gross_cnvt_unrounded)) +
        CASE
          WHEN ROW_NUMBER() OVER (PARTITION BY lift_no ORDER BY customer_part_id DESC) = 1 THEN
            SUM(SUM(gross_cnvt_unrounded - ROUND(gross_cnvt_unrounded))) OVER (PARTITION BY lift_no)
          ELSE 0
        END,
        'fm999G999G999D999',
        'NLS_NUMERIC_CHARACTERS = ''.,'''
      ),
      '.'
    ) AS GROSS_CNVT,

    SUM(ROUND(Net_weight_unrounded)) +
    CASE
      WHEN ROW_NUMBER() OVER (PARTITION BY lift_no ORDER BY customer_part_id DESC) = 1 THEN
        SUM(SUM(Net_weight_unrounded - ROUND(Net_weight_unrounded))) OVER (PARTITION BY lift_no)
      ELSE 0
    END AS Net_weight,

    CASE
      WHEN SRC_UOM = 'lbs' THEN
        RTRIM(
          TO_CHAR(
            SUM(ROUND(Net_weight_unrounded))
            + CASE
                WHEN ROW_NUMBER() OVER (PARTITION BY lift_no ORDER BY customer_part_id DESC) = 1
                THEN SUM(SUM(Net_weight_unrounded - ROUND(Net_weight_unrounded)))
                    OVER (PARTITION BY lift_no)
                ELSE 0
            END,
            'fm999G999G999D999',
            'NLS_NUMERIC_CHARACTERS = ''.,'''
          ),
          '.'
        )
      ELSE
        RTRIM(TO_CHAR(ROUND(SUM(pcs1), 0),'fm999G999G999','NLS_NUMERIC_CHARACTERS = ''.,'''),'.')
    END AS PCS1,

    SRC_UOM,
    Temple_item,
    Delivery_id,
    requested_quantity_uom,
    SUM(lbs_row) AS lbs_row,
    PRIMARY_UOM_CODE,
    lift_no,
    customer_part_id,
    Lot_Number,
    MILLCOIL,
    skid,
    delivery_name,
    SOLN

  FROM weight_calculations
  GROUP BY
    lift_no,
    SRC_UOM,
    Temple_item,
    Delivery_id,
    requested_quantity_uom,
    PRIMARY_UOM_CODE,
    delivery_name,
    customer_part_id,
    Lot_Number,
    MILLCOIL,
    skid,
    SOLN
  ORDER BY customer_part_id
),

-- Configuration Matching (for determining number of copies and ranking)
final_data AS (
  SELECT
    bd.*,
    '1' AS no_of_copies,
    '1' AS record_rank,
    '1' AS match_rank,
    1 AS copy_no,
    null AS line_ids
  FROM base_data bd
  WHERE :pEvent IS NULL

  UNION ALL

  SELECT
    bd.*,
    NVL(sc.no_of_copies, '1') AS no_of_copies,
    NVL(sc.record_rank, '1') AS record_rank,
    NVL(sc.record_rank, '1') AS match_rank,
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
        hre.EXTN_ATTRIBUTE_CHAR008 as line_ids,
        ROW_NUMBER() OVER (
          PARTITION BY sc.delivery_id, sc.item_number
          ORDER BY TO_NUMBER(hre.extn_attribute_char006),
                   (CASE WHEN hre.extn_attribute_char013 IS NOT NULL THEN 1 ELSE 0 END +
                    CASE WHEN hre.extn_attribute_char014 IS NOT NULL THEN 1 ELSE 0 END +
                    CASE WHEN hre.extn_attribute_char012 IS NOT NULL THEN 1 ELSE 0 END +
                    CASE WHEN hre.extn_attribute_char010 IS NOT NULL THEN 1 ELSE 0 END +
                    CASE WHEN hre.extn_attribute_char021 IS NOT NULL THEN 1 ELSE 0 END) DESC
        ) as rn
      FROM (
        SELECT DISTINCT
          wnd.delivery_id,
          wnd.delivery_name AS shipment_number,
          wdd.sales_order_number,
          wdd.organization_id,
          wnd.actual_ship_date,
          fabuv.bu_name AS app_bu_name,
          ship_party.party_name AS app_customer,
          hps.party_site_number AS app_party_site_num,
          iop.organization_code AS inventory_organization,
          esi.item_number
        FROM wsh_new_deliveries wnd
        JOIN wsh_delivery_assignments wda ON wnd.delivery_id = wda.delivery_id
        JOIN wsh_delivery_details wdd ON wda.delivery_detail_id = wdd.delivery_detail_id
        LEFT JOIN inv_org_parameters iop ON wnd.organization_id = iop.organization_id
        LEFT JOIN fun_all_business_units_v fabuv ON iop.business_unit_id = fabuv.bu_id
        LEFT JOIN hz_parties ship_party ON wdd.ship_to_party_id = ship_party.party_id
        LEFT JOIN egp_system_items_b esi ON wdd.inventory_item_id = esi.inventory_item_id
          AND wdd.organization_id = esi.organization_id
        LEFT JOIN hz_party_sites hps ON wdd.ship_to_party_site_id = hps.party_site_id
                                     AND wdd.ship_to_party_id = hps.party_id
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
  ON bd.delivery_id = sc.delivery_id AND bd.Temple_item = sc.item_number
  WHERE :pEvent IS NOT NULL
)

-- Final Output
SELECT DISTINCT
  fd.delivery_id,
  fd.no_of_copies,
  fd.record_rank,
  fd.match_rank,
  fd.NET_WEIGHT,
  FD.SRC_UOM,
  lift_no,
  customer_part_id,
  Temple_item,
  Lot_Number,
  MILLCOIL,
  skid,
  PCS1,
  round(lbs_row) as lbs_row,
  requested_quantity_uom,
  PRIMARY_UOM_CODE,
  fd.GROSS_CNVT,
  delivery_name,
  fd.copy_no,
  SOLN,
  '1' AS G1_KEY
FROM final_data fd
WHERE 1=1
  AND (:pEvent IS NULL OR record_rank IS NOT NULL)
ORDER BY delivery_name, record_rank, Temple_item, SOLN
