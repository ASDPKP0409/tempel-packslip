WITH item_details AS (
  SELECT DISTINCT 
    WD.LOT_NUMBER Lot_Number,
    wd.SOURCE_HEADER_NUMBER,
    CASE 
      WHEN (
        SELECT COUNT(1)
        FROM egp_item_cat_assignments itemcats,
             egp_category_sets_b catsets,
             egp_categories_vl ect,
             egp_item_categories eic
        WHERE catsets.category_set_id = itemcats.category_set_id
          AND esib.inventory_item_id = itemcats.inventory_item_id
          AND itemcats.category_id = ect.category_id
          AND eic.inventory_item_id = esib.inventory_item_id 
          AND eic.organization_id = wd.organization_id 
          AND eic.category_id = ect.category_id 
          AND itemcats.organization_id = esib.master_org_id
          AND UPPER(catsets.catalog_code) = UPPER('Product Family')
          AND ect.CATEGORY_NAME LIKE 'Steel%'
          AND ROWNUM = 1
      ) >= 1 THEN lt.C_ATTRIBUTE1
      ELSE NULL 
    END AS MILLCOIL,
    lt.C_ATTRIBUTE11 lift_no,
    wd.SRC_REQUESTED_QUANTITY_UOM SRC_UOM,
    wd.REQUESTED_QUANTITY_UOM,
    esib.PRIMARY_UOM_CODE,
    wd.CONVERTED_QUANTITY pcs1,
	(SELECT esib.item_number
     FROM egp_system_items_b esib
     WHERE esib.inventory_item_id = wd.inventory_item_id
       AND esib.organization_id = wd.organization_id) AS Temple_item,
    CASE 
      WHEN esib.PRIMARY_UOM_CODE = 'row' THEN wd.shipped_quantity
      ELSE NULL
    END lbs_row,
    NVL(NVL((SELECT DEE.ATTRIBUTE_CHAR1
             FROM Doo_Fulfill_Lines_Eff_b DEE,
                  doo_fulfill_lines_all dfla
             WHERE dee.fulfill_line_id = dfla.fulfill_line_id
               AND dfla.fulfill_line_id = wd.Source_shipment_id
               AND ROWNUM = 1),
           (SELECT IB.ATTRIBUTE3
            FROM EGP_ITEM_RELATIONSHIPS_B IB
            WHERE IB.INVENTORY_ITEM_ID = wd.INVENTORY_ITEM_ID
              AND ROWNUM = 1)),
        (SELECT ec.CUSTOMER_ITEM_NUMBER
         FROM EGP_CUSTOMER_ITEMS ec,
              doo_fulfill_lines_all dfla
         WHERE ec.CUSTOMER_ITEM_ID = dfla.customer_item_id
           AND dfla.fulfill_line_id = wd.Source_shipment_id
           AND ROWNUM = 1)) customer_part_id,
    lt.C_ATTRIBUTE12 Gross_Wt,
    lt.C_ATTRIBUTE13 Tare_wt,
    wnd.delivery_name,
	Wda.Delivery_id,
    TO_CHAR(
      CASE
        WHEN wd.REQUESTED_QUANTITY_UOM = 'lbs' THEN
          ROUND(
            NVL(wd.shipped_quantity, 0) /
            NULLIF(SUM(NVL(wd.shipped_quantity,1)) OVER (PARTITION BY lt.c_attribute11, wd.REQUESTED_QUANTITY_UOM), 0) *
            (NVL(CASE WHEN REGEXP_LIKE(lt.C_ATTRIBUTE12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.C_ATTRIBUTE12) ELSE 0 END, 0) -
             NVL(CASE WHEN REGEXP_LIKE(lt.C_ATTRIBUTE13, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.C_ATTRIBUTE13) ELSE 0 END, 0))
          )
        ELSE
          ROUND(
            NVL(CASE WHEN REGEXP_LIKE(lt.C_ATTRIBUTE12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.C_ATTRIBUTE12) ELSE 0 END, 0) -
            NVL(CASE WHEN REGEXP_LIKE(lt.C_ATTRIBUTE13, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.C_ATTRIBUTE13) ELSE 0 END, 0), 3
          )
      END, 'FM999G999G999D999', 'NLS_NUMERIC_CHARACTERS = ''.,''') AS NET_WEIGHT_bkp,
	  	    CASE
      WHEN wd.requested_quantity_uom = 'lbs' THEN
        (
          NVL(wd.shipped_quantity, 0) / NULLIF(
            SUM(NVL(wd.shipped_quantity,1))
            OVER (PARTITION BY lt.c_attribute11, wd.requested_quantity_uom), 0
          )
          * (
            NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute12, '^[0-9]+\.?[0-9]*$') 
                    THEN TO_NUMBER(lt.c_attribute12) ELSE 0 END, 0)
            -
            NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute13, '^[0-9]+\.?[0-9]*$') 
                    THEN TO_NUMBER(lt.c_attribute13) ELSE 0 END, 0)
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
              AND e.delivery_id = wnd.delivery_id
              AND d.c_attribute11 = lt.c_attribute11
          ) >= 1 THEN
            (
              NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute12, '^[0-9]+\.?[0-9]*$') 
                      THEN TO_NUMBER(lt.c_attribute12) ELSE 0 END, 0)
              -
              NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute13, '^[0-9]+\.?[0-9]*$') 
                      THEN TO_NUMBER(lt.c_attribute13) ELSE 0 END, 0)
            )
          ELSE
            (
              (
                (
                  1 / (
                    SELECT a.conversion_rate
                    FROM rcs_item_uom_conversions a
                    WHERE a.inventory_item_id = wd.inventory_item_id
                      AND a.transaction_uom_code = 'lbs'
                      AND ROWNUM = 1
                  ) * wd.shipped_quantity
                )
                /
                (
                  SELECT SUM((1 / a.conversion_rate) * c.shipped_quantity)
                  FROM rcs_item_uom_conversions a
                  JOIN wsh_delivery_details c ON a.inventory_item_id = c.inventory_item_id
                  JOIN wsh_delivery_assignments e ON c.delivery_detail_id = e.delivery_detail_id
                  JOIN inv_lot_numbers d ON c.inventory_item_id = d.inventory_item_id AND c.lot_number = d.lot_number
                  WHERE a.transaction_uom_code = 'lbs'
                    AND e.delivery_id = wnd.delivery_id
                    AND d.c_attribute11 = lt.c_attribute11
                )
              )
              *
              (
                NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute12, '^[0-9]+\.?[0-9]*$') 
                        THEN TO_NUMBER(lt.c_attribute12) ELSE 0 END, 0)
                -
                NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute13, '^[0-9]+\.?[0-9]*$') 
                        THEN TO_NUMBER(lt.c_attribute13) ELSE 0 END, 0)
              )
            )
        END
    END AS Net_weight_unrounded,
	  CASE
  WHEN wd.requested_quantity_uom = 'lbs' THEN
    NVL(wd.shipped_quantity, 0)
    / NULLIF(
        SUM(NVL(wd.shipped_quantity,1))
        OVER (PARTITION BY lt.c_attribute11, wd.requested_quantity_uom), 0
    )
    * NVL(
        CASE
          WHEN REGEXP_LIKE(lt.c_attribute12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute12)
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
          AND e.delivery_id = wnd.delivery_id
          AND d.c_attribute11 = lt.c_attribute11
      ) >= 1 THEN
        NVL(
          CASE 
            WHEN REGEXP_LIKE(lt.c_attribute12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute12) 
            ELSE 0 
          END, 0
        )
      ELSE
        (
          (
            1 / (
              SELECT a.conversion_rate
              FROM rcs_item_uom_conversions a
              WHERE a.inventory_item_id = wd.inventory_item_id
                AND a.transaction_uom_code = 'lbs'
                AND ROWNUM = 1
            )
            * wd.shipped_quantity
          )
          /
          (
            SELECT SUM((1 / a.conversion_rate) * c.shipped_quantity)
            FROM rcs_item_uom_conversions a
            JOIN wsh_delivery_details c ON a.inventory_item_id = c.inventory_item_id
            JOIN wsh_delivery_assignments e ON c.delivery_detail_id = e.delivery_detail_id
            JOIN inv_lot_numbers d ON c.inventory_item_id = d.inventory_item_id AND c.lot_number = d.lot_number
            WHERE a.transaction_uom_code = 'lbs'
              AND e.delivery_id = wnd.delivery_id
              AND d.c_attribute11 = lt.c_attribute11
          )
        )
        * NVL(
            CASE
              WHEN REGEXP_LIKE(lt.c_attribute12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute12)
              ELSE 0
            END, 0
        )
    END
END AS gross_cnvt_unrounded,

    TO_CHAR(
      CASE
        WHEN wd.REQUESTED_QUANTITY_UOM = 'lbs' THEN
          ROUND(
            NVL(wd.shipped_quantity, 0) /
            NULLIF(SUM(NVL(wd.shipped_quantity,1)) OVER (PARTITION BY lt.c_attribute11, wd.REQUESTED_QUANTITY_UOM), 0) *
            (NVL(CASE WHEN REGEXP_LIKE(lt.C_ATTRIBUTE12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.C_ATTRIBUTE12) ELSE 0 END, 0) -
             NVL(CASE WHEN REGEXP_LIKE(lt.C_ATTRIBUTE13, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.C_ATTRIBUTE13) ELSE 0 END, 0))
          , 3)
        ELSE
          ROUND(
            NVL(CASE WHEN REGEXP_LIKE(lt.C_ATTRIBUTE12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.C_ATTRIBUTE12) ELSE 0 END, 0) -
            NVL(CASE WHEN REGEXP_LIKE(lt.C_ATTRIBUTE13, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.C_ATTRIBUTE13) ELSE 0 END, 0), 3
          )
      END, 'FM999G999G999D000', 'NLS_NUMERIC_CHARACTERS = ''.,''') AS NET_WEIGHT1,

    TO_CHAR(
      CASE
        WHEN wd.REQUESTED_QUANTITY_UOM = 'lbs' THEN
          ROUND(
            NVL(wd.shipped_quantity, 0) /
            NULLIF(SUM(NVL(wd.shipped_quantity,1)) OVER (PARTITION BY lt.c_attribute11, wd.REQUESTED_QUANTITY_UOM), 0) *
            NVL(CASE WHEN REGEXP_LIKE(lt.C_ATTRIBUTE12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.C_ATTRIBUTE12) ELSE 0 END, 0)
          )
        ELSE
          ROUND(
            NVL(CASE WHEN REGEXP_LIKE(lt.C_ATTRIBUTE12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.C_ATTRIBUTE12) ELSE 0 END, 0), 3
          )
      END, 'FM999G999G999', 'NLS_NUMERIC_CHARACTERS = ''.,''') AS gross_cnvt

  FROM Wsh_delivery_details Wd
  JOIN INV_LOT_NUMBERS lt ON wd.lot_number = lt.lot_number AND wd.INVENTORY_ITEM_ID = lt.INVENTORY_ITEM_ID
  JOIN Wsh_delivery_assignments Wda ON Wd.Delivery_detail_id = Wda.Delivery_detail_id
  JOIN Wsh_new_deliveries Wnd ON Wda.Delivery_id = Wnd.Delivery_id AND lt.ORGANIZATION_ID = Wnd.organization_id
  JOIN egp_system_items_b esib ON esib.INVENTORY_ITEM_ID = wd.INVENTORY_ITEM_ID AND esib.organization_id = Wd.ORGANIZATION_ID
),
base_data AS (
SELECT 
  RTRIM(TO_CHAR(ROUND(SUM(TO_NUMBER(NET_WEIGHT_bkp,'fm999G999G999D999','NLS_NUMERIC_CHARACTERS = ''.,'''))),'fm999G999G999D999','NLS_NUMERIC_CHARACTERS = ''.,'''),'.') AS NET_WEIGHT_bkp,
  lift_no,
  RTRIM(TO_CHAR(ROUND(SUM(TO_NUMBER(NET_WEIGHT1,'fm999G999G999D999','NLS_NUMERIC_CHARACTERS = ''.,''')), 3),'fm999G999G999D990','NLS_NUMERIC_CHARACTERS = ''.,'''),'.') AS NET_WEIGHT1,
  customer_part_id,
  Lot_Number,
  Delivery_id,
  SRC_UOM,
  CASE 
    WHEN SRC_UOM = 'lbs' THEN 
    RTRIM(
            TO_CHAR(
                SUM(ROUND(Net_weight_unrounded))
                + CASE
                    WHEN ROW_NUMBER() OVER (PARTITION BY lift_no
                                        ORDER BY customer_part_id DESC) = 1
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
      RTRIM(TO_CHAR(ROUND(pcs1, 0), 'fm999G999G999','NLS_NUMERIC_CHARACTERS = ''.,'''),'.')
  END AS PCS1,
  RTRIM(
            TO_CHAR(
                SUM(ROUND(Net_weight_unrounded))
                + CASE
                    WHEN ROW_NUMBER() OVER (PARTITION BY lift_no
                                        ORDER BY customer_part_id DESC) = 1
                    THEN SUM(SUM(Net_weight_unrounded - ROUND(Net_weight_unrounded)))
                        OVER (PARTITION BY lift_no)
                    ELSE 0
                END,
                'fm999G999G999D999',
                'NLS_NUMERIC_CHARACTERS = ''.,'''
            ),
            '.'
    ) AS Net_weight,
	RTRIM(
            TO_CHAR(
	SUM(ROUND(gross_cnvt_unrounded)) + 
  CASE 
    WHEN ROW_NUMBER() OVER (PARTITION BY lift_no ORDER BY customer_part_id DESC) = 1 THEN
      SUM(SUM(gross_cnvt_unrounded - ROUND(gross_cnvt_unrounded))) OVER (PARTITION BY lift_no)
    ELSE 0
  END ,'fm999G999G999D999',
                'NLS_NUMERIC_CHARACTERS = ''.,'''
            ),
            '.'
    )AS Gross_cnvt,
  lbs_row,
  Temple_item,
  REQUESTED_QUANTITY_UOM,
  PRIMARY_UOM_CODE,
  RTRIM(TO_CHAR(ROUND(SUM(TO_NUMBER(gross_cnvt,'fm999G999G999D999','NLS_NUMERIC_CHARACTERS = ''.,'''))),'fm999G999G999D999','NLS_NUMERIC_CHARACTERS = ''.,'''),'.') AS GROSS_CNVT_bkp,
  delivery_name
FROM item_details
GROUP BY  
  customer_part_id,
  pcs1,
  lbs_row,
  Temple_item,
  SRC_UOM,
  Lot_Number,
  Delivery_id,
  REQUESTED_QUANTITY_UOM,
  PRIMARY_UOM_CODE,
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
SELECT DISTINCT
  fd.delivery_id,
  fd.no_of_copies,
  fd.record_rank,
  fd.match_rank,
  fd.NET_WEIGHT,
  FD.SRC_UOM,
  fd.NET_WEIGHT_bkp,
  lift_no,
 -- Temple_item,
  --Delivery_id,
  customer_part_id,
  Temple_item,
  CASE
    WHEN :p_template IN ('Lift SOL UoM Not equal lbs', 'Lift SOL UoM equal lbs') THEN NULL
    ELSE LOT_NUMBER
  END AS Lot_Number,
  PCS1,
  round(lbs_row) as lbs_row,
  REQUESTED_QUANTITY_UOM,
  PRIMARY_UOM_CODE,
  fd.GROSS_CNVT,
  delivery_name,
  fd.copy_no,
  '1' AS G1_KEY
FROM final_data fd
WHERE 1=1
  AND (:pEvent IS NULL OR record_rank IS NOT NULL)
ORDER BY delivery_name, record_rank, Temple_item
