WITH item_details AS (
  SELECT 
    wd.SOURCE_HEADER_NUMBER,
    wd.REQUESTED_QUANTITY_UOM AS UOM1,
    (SELECT esib.item_number
     FROM egp_system_items_b esib
     WHERE esib.inventory_item_id = wd.inventory_item_id
       AND esib.organization_id = wd.organization_id) AS Temple_item,
    (SELECT esib.description
     FROM egp_system_items_tl esib
     WHERE esib.inventory_item_id = wd.inventory_item_id
       AND esib.organization_id = wd.organization_id 
       AND ROWNUM = 1) AS description,
    NVL(
      (SELECT dfleb.attribute_char1 
       FROM doo_fulfill_lines_eff_b dfleb,
            doo_fulfill_lines_all dfla 
       WHERE dfla.fulfill_line_id = dfleb.fulfill_line_id 
         AND dfla.fulfill_line_id = wd.source_shipment_id),
      NVL(
        (SELECT DISTINCT a.ATTRIBUTE3
         FROM egp_customer_item_xrefs A
         JOIN EGP_ITEM_RELATIONSHIPS_B C ON A.item_relationship_id = C.item_relationship_id
         JOIN EGP_SYSTEM_ITEMS_B D ON WD.inventory_item_id = D.inventory_item_id
         WHERE A.customer_item_id = WD.customer_item_id
           AND D.ORGANIZATION_ID = WD.organization_id),
        (SELECT A.customer_item_desc
         FROM EGP_CUSTOMER_ITEMS A
         JOIN egp_customer_item_xrefs B ON A.customer_item_id = B.customer_item_id
         JOIN EGP_SYSTEM_ITEMS_B C ON B.inventory_item_id = C.inventory_item_id 
                                   AND C.organization_id = WND.organization_id
         WHERE C.inventory_item_id = WD.inventory_item_id
           AND A.CUSTOMER_ID = wnd.SOLD_TO_PARTY_ID)
      )
    ) AS customer_part_id,
    (SELECT dl.DISPLAY_LINE_NUMBER 
     FROM doo_fulfill_lines_all df,
          DOO_LINES_ALL dl 
     WHERE df.fulfill_line_id = wd.source_shipment_id 
       AND dl.LINE_ID = df.line_id
       AND df.STATUS_CODE <> 'BACKORDERED') AS SOLN,
    NVL((SELECT dl.ORDERED_UOM 
         FROM doo_fulfill_lines_all df,
              DOO_LINES_ALL dl 
         WHERE df.fulfill_line_id = wd.source_shipment_id 
           AND dl.LINE_ID = df.line_id
           AND df.STATUS_CODE <> 'BACKORDERED'),
        wd.SRC_REQUESTED_QUANTITY_UOM) AS UOM,
    (SELECT df.CUSTOMER_PO_LINE_NUMBER 
     FROM doo_fulfill_lines_all df,
          DOO_LINES_ALL dl 
     WHERE df.fulfill_line_id = wd.source_shipment_id 
       AND dl.LINE_ID = df.line_id
       AND df.STATUS_CODE <> 'BACKORDERED') AS CUSTOMER_PO_LINE_NUMBER,
    wd.SHIPPED_QUANTITY,
    wd.CONVERTED_QUANTITY,
    wnd.delivery_name,
    wd.requested_quantity_uom,
    wd.inventory_item_id,
    wd.organization_id,
    wd.lot_number,
    wnd.delivery_id,
    lt.c_attribute11,
    lt.c_attribute12,
    lt.c_attribute13
  FROM Wsh_delivery_details wd
  JOIN Wsh_delivery_assignments wda ON wd.delivery_detail_id = wda.delivery_detail_id
  JOIN Wsh_new_deliveries wnd ON wda.delivery_id = wnd.delivery_id
  LEFT JOIN inv_lot_numbers lt ON wd.lot_number = lt.lot_number
                               AND wd.inventory_item_id = lt.inventory_item_id
                               AND wd.organization_id = lt.organization_id
),
weight_calc AS (
  SELECT d.*,
    CASE
      WHEN d.requested_quantity_uom = 'lbs' THEN
        ROUND(NVL(d.shipped_quantity, 0)
          / NULLIF(SUM(NVL(d.shipped_quantity,1)) OVER (PARTITION BY d.c_attribute11, d.requested_quantity_uom), 0)
          * NVL(CASE WHEN REGEXP_LIKE(d.c_attribute12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(d.c_attribute12) ELSE 0 END, 0))
      ELSE NULL
    END AS gross_cnvt1,
    CASE
      WHEN d.requested_quantity_uom = 'lbs' THEN
        ROUND(NVL(d.shipped_quantity, 0)
          / NULLIF(SUM(NVL(d.shipped_quantity,1)) OVER (PARTITION BY d.c_attribute11, d.requested_quantity_uom), 0)
          * NVL(CASE WHEN REGEXP_LIKE(d.c_attribute13, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(d.c_attribute13) ELSE 0 END, 0))
      ELSE NULL
    END AS tare_cnvt1,
    CASE
      WHEN d.requested_quantity_uom = 'lbs' THEN
        ROUND(NVL(d.shipped_quantity, 0)
          / NULLIF(SUM(NVL(d.shipped_quantity,1)) OVER (PARTITION BY d.c_attribute11, d.requested_quantity_uom), 0)
          * (NVL(CASE WHEN REGEXP_LIKE(d.c_attribute12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(d.c_attribute12) ELSE 0 END, 0)
           - NVL(CASE WHEN REGEXP_LIKE(d.c_attribute13, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(d.c_attribute13) ELSE 0 END, 0)))
      ELSE NULL
    END AS Net_weight,
    CASE
      WHEN d.requested_quantity_uom = 'lbs' THEN
        ROUND(NVL(d.shipped_quantity, 0)
          / NULLIF(SUM(NVL(d.shipped_quantity,1)) OVER (PARTITION BY d.c_attribute11, d.requested_quantity_uom), 0)
          * (NVL(CASE WHEN REGEXP_LIKE(d.c_attribute12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(d.c_attribute12) ELSE 0 END, 0)
           - NVL(CASE WHEN REGEXP_LIKE(d.c_attribute13, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(d.c_attribute13) ELSE 0 END, 0)), 0)
      ELSE NULL
    END AS Net_weight1,
    CASE
      WHEN d.requested_quantity_uom = 'lbs' THEN
        ROUND(NVL(d.shipped_quantity, 0)
          / NULLIF(SUM(NVL(d.shipped_quantity,1)) OVER (PARTITION BY d.c_attribute11, d.requested_quantity_uom), 0)
          * (NVL(CASE WHEN REGEXP_LIKE(d.c_attribute12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(d.c_attribute12) ELSE 0 END, 0)
           - NVL(CASE WHEN REGEXP_LIKE(d.c_attribute13, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(d.c_attribute13) ELSE 0 END, 0)), 3)
      ELSE NULL
    END AS Net_weight2,
	CASE
  WHEN d.requested_quantity_uom = 'lbs' THEN
    NVL(d.shipped_quantity, 0)
    / NULLIF(
        SUM(NVL(d.shipped_quantity,1))
        OVER (PARTITION BY d.c_attribute11, d.requested_quantity_uom), 0
    )
    * NVL(
        CASE
          WHEN REGEXP_LIKE(d.c_attribute12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(d.c_attribute12)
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
          AND e.delivery_id = d.delivery_id
          AND d.c_attribute11 = d.c_attribute11
      ) >= 1 THEN
        NVL(
          CASE 
            WHEN REGEXP_LIKE(d.c_attribute12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(d.c_attribute12) 
            ELSE 0 
          END, 0
        )
      ELSE
        (
          (
            1 / (
              SELECT a.conversion_rate
              FROM rcs_item_uom_conversions a
              WHERE a.inventory_item_id = d.inventory_item_id
                AND a.transaction_uom_code = 'lbs'
                AND ROWNUM = 1
            )
            * d.shipped_quantity
          )
          /
          (
            SELECT SUM((1 / a.conversion_rate) * c.shipped_quantity)
            FROM rcs_item_uom_conversions a
            JOIN wsh_delivery_details c ON a.inventory_item_id = c.inventory_item_id
            JOIN wsh_delivery_assignments e ON c.delivery_detail_id = e.delivery_detail_id
            JOIN inv_lot_numbers d ON c.inventory_item_id = d.inventory_item_id AND c.lot_number = d.lot_number
            WHERE a.transaction_uom_code = 'lbs'
              AND e.delivery_id = d.delivery_id
              AND d.c_attribute11 = d.c_attribute11
          )
        )
        * NVL(
            CASE
              WHEN REGEXP_LIKE(d.c_attribute12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(d.c_attribute12)
              ELSE 0
            END, 0
        )
    END
END AS gross_cnvt_unrounded,
CASE
      WHEN d.requested_quantity_uom = 'lbs' THEN
        (
          NVL(d.shipped_quantity, 0) / NULLIF(
            SUM(NVL(d.shipped_quantity,1))
            OVER (PARTITION BY d.c_attribute11, d.requested_quantity_uom), 0
          )
          * (
            NVL(CASE WHEN REGEXP_LIKE(d.c_attribute12, '^[0-9]+\.?[0-9]*$') 
                    THEN TO_NUMBER(d.c_attribute12) ELSE 0 END, 0)
            -
            NVL(CASE WHEN REGEXP_LIKE(d.c_attribute13, '^[0-9]+\.?[0-9]*$') 
                    THEN TO_NUMBER(d.c_attribute13) ELSE 0 END, 0)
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
              AND e.delivery_id = d.delivery_id
              AND d.c_attribute11 = d.c_attribute11
          ) >= 1 THEN
            (
              NVL(CASE WHEN REGEXP_LIKE(d.c_attribute12, '^[0-9]+\.?[0-9]*$') 
                      THEN TO_NUMBER(d.c_attribute12) ELSE 0 END, 0)
              -
              NVL(CASE WHEN REGEXP_LIKE(d.c_attribute13, '^[0-9]+\.?[0-9]*$') 
                      THEN TO_NUMBER(d.c_attribute13) ELSE 0 END, 0)
            )
          ELSE
            (
              (
                (
                  1 / (
                    SELECT a.conversion_rate
                    FROM rcs_item_uom_conversions a
                    WHERE a.inventory_item_id = d.inventory_item_id
                      AND a.transaction_uom_code = 'lbs'
                      AND ROWNUM = 1
                  ) * d.shipped_quantity
                )
                /
                (
                  SELECT SUM((1 / a.conversion_rate) * c.shipped_quantity)
                  FROM rcs_item_uom_conversions a
                  JOIN wsh_delivery_details c ON a.inventory_item_id = c.inventory_item_id
                  JOIN wsh_delivery_assignments e ON c.delivery_detail_id = e.delivery_detail_id
                  JOIN inv_lot_numbers d ON c.inventory_item_id = d.inventory_item_id AND c.lot_number = d.lot_number
                  WHERE a.transaction_uom_code = 'lbs'
                    AND e.delivery_id = d.delivery_id
                    AND d.c_attribute11 = d.c_attribute11
                )
              )
              *
              (
                NVL(CASE WHEN REGEXP_LIKE(d.c_attribute12, '^[0-9]+\.?[0-9]*$') 
                        THEN TO_NUMBER(d.c_attribute12) ELSE 0 END, 0)
                -
                NVL(CASE WHEN REGEXP_LIKE(d.c_attribute13, '^[0-9]+\.?[0-9]*$') 
                        THEN TO_NUMBER(d.c_attribute13) ELSE 0 END, 0)
              )
            )
        END
    END AS Net_weight_unrounded
  FROM item_details d
),
base_data AS (
  SELECT 
    SOURCE_HEADER_NUMBER, UOM1, customer_part_id, description, Temple_item, SOLN, UOM,
    CUSTOMER_PO_LINE_NUMBER, delivery_name, requested_quantity_uom, delivery_id,
    c_attribute11,
    SUM(SHIPPED_QUANTITY) AS SHIPPED_QUANTITY,
    SUM(CONVERTED_QUANTITY) AS CONVERTED_QUANTITY,
    SUM(gross_cnvt1) AS gross_cnvt1,
    SUM(tare_cnvt1) AS tare_cnvt1,
    SUM(Net_weight) AS Net_weight,
    SUM(Net_weight1) AS Net_weight1,
    SUM(Net_weight2) AS Net_weight2,
    SUM(gross_cnvt_unrounded) AS gross_cnvt_unrounded,
    SUM(Net_weight_unrounded) AS Net_weight_unrounded,
    SUM(ROUND(Net_weight_unrounded)) + 
    CASE 
      WHEN ROW_NUMBER() OVER (PARTITION BY c_attribute11 ORDER BY customer_part_id DESC) = 1 THEN
        SUM(SUM(Net_weight_unrounded - ROUND(Net_weight_unrounded))) OVER (PARTITION BY c_attribute11)
      ELSE 0
    END AS Net_weight_calculated,
    SUM(ROUND(gross_cnvt_unrounded)) + 
    CASE 
      WHEN ROW_NUMBER() OVER (PARTITION BY c_attribute11 ORDER BY customer_part_id DESC) = 1 THEN
        SUM(SUM(gross_cnvt_unrounded - ROUND(gross_cnvt_unrounded))) OVER (PARTITION BY c_attribute11)
      ELSE 0
    END AS Gross_cnvt_calculated
  FROM weight_calc
  GROUP BY 
    c_attribute11, SOURCE_HEADER_NUMBER, UOM1, customer_part_id, description, 
    Temple_item, SOLN, UOM, CUSTOMER_PO_LINE_NUMBER, delivery_name, 
    requested_quantity_uom, delivery_id
),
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
        hre.extn_attribute_char023 AS no_of_copies,      -- No of Copies
        hre.extn_attribute_char006 AS record_rank,       -- Rank
        hre.extn_attribute_char021 AS config_item_number, -- Item
        hre.EXTN_ATTRIBUTE_CHAR008 as line_ids,          -- Item Catalog (repurposed)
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
        AND hre.extn_attribute_char011 = 'Y' -- Active
        AND hre.extn_attribute_char009 IN ('Pack List', 'Tempel Pack List Report') -- Document
        AND hre.extn_attribute_char020 = :pEvent -- Event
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
SELECT DISTINCT
  fd.delivery_id,
  fd.no_of_copies,
  fd.record_rank,
  fd.match_rank,
  TO_CHAR(ROUND(SUM(Net_weight), 0), 'FM999G999G999', 'NLS_NUMERIC_CHARACTERS = ''.,''') AS Quantity2,
  TO_CHAR(ROUND(SUM(Net_weight2), 3), 'FM999G999G9990D000', 'NLS_NUMERIC_CHARACTERS = ''.,''') AS Quantity1,
  TO_CHAR(ROUND(SUM(CONVERTED_QUANTITY), 0), 'FM999G999G999', 'NLS_NUMERIC_CHARACTERS = ''.,''') AS CONVERTED_QUANTITY,
  CASE
    WHEN UOM = 'lbs' THEN 
	 RTRIM(
      TO_CHAR(
        SUM(Net_weight_calculated),
        'FM999G999G999',
        'NLS_NUMERIC_CHARACTERS = ''.,'''
      ),
      '.'
    )
    -- WHEN UOM IN ('mpc', 'inc', 'in') THEN TO_CHAR(ROUND(SUM(Net_weight2), 3), 'FM999G999G9990D000', 'NLS_NUMERIC_CHARACTERS = ''.,''')
    ELSE TO_CHAR(ROUND(SUM(CONVERTED_QUANTITY), 0), 'FM999G999G999', 'NLS_NUMERIC_CHARACTERS = ''.,''')
  END AS Quantity,
  RTRIM(TO_CHAR(ROUND(SUM(gross_cnvt1), 3), 'fm999G999G999D999', 'NLS_NUMERIC_CHARACTERS = ''.,'''), '.') AS gross_wet1_bkp,
  RTRIM(TO_CHAR(ROUND(SUM(tare_cnvt1), 3), 'fm999G999G999D999', 'NLS_NUMERIC_CHARACTERS = ''.,'''), '.') AS tare_wet1,
  RTRIM(TO_CHAR(ROUND(SUM(Net_weight1), 3), 'fm999G999G999D999', 'NLS_NUMERIC_CHARACTERS = ''.,'''), '.') AS Net_wet1_bkp,
  SOURCE_HEADER_NUMBER,
RTRIM(
    TO_CHAR(
      SUM(Gross_cnvt_calculated),
      'FM999G999G999',
      'NLS_NUMERIC_CHARACTERS = ''.,'''
    ),
    '.'
  ) AS gross_wet1,
  RTRIM(
      TO_CHAR(
        SUM(Net_weight_calculated),
        'FM999G999G999',
        'NLS_NUMERIC_CHARACTERS = ''.,'''
      ),
      '.'
    ) AS Net_wet1,
  UOM1,
  UOM,
  customer_part_id,
  description,
  Temple_item,
  SOLN,
  CUSTOMER_PO_LINE_NUMBER AS POLNO,
  delivery_name,
  fd.copy_no,
  '1' AS G1_KEY
FROM final_data fd
WHERE 1=1
  AND (:pEvent IS NULL OR record_rank IS NOT NULL)
 -- AND DELIVERY_ID = 96005
GROUP BY
  fd.delivery_id, fd.no_of_copies, fd.record_rank, fd.match_rank,
  SOURCE_HEADER_NUMBER, UOM1, UOM, customer_part_id, description,
  Temple_item, SOLN, CUSTOMER_PO_LINE_NUMBER, delivery_name, fd.copy_no
ORDER BY delivery_name, record_rank, SOLN
