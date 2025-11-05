WITH item_details AS (
  SELECT DISTINCT 
    WD.LOT_NUMBER Lot_Number,
    wd.SOURCE_HEADER_NUMBER,
    lt.C_ATTRIBUTE1 MILLCOIL,
    lt.C_ATTRIBUTE11 lift_no,
    SRC_REQUESTED_QUANTITY Pieces,
    CASE 
      WHEN SRC_REQUESTED_QUANTITY_UOM <> 'lbs' AND esib.PRIMARY_UOM_CODE = 'row' THEN 
        inv_convert.inv_um_convert(esib.INVENTORY_ITEM_ID, NULL, LT.C_ATTRIBUTE13, esib.PRIMARY_UOM_CODE, 'row', NULL, NULL)
    END row_wt,
    NVL(
      NVL(
        (SELECT DEE.ATTRIBUTE_CHAR2
         FROM Doo_Fulfill_Lines_Eff_b DEE, doo_fulfill_lines_all dfla
         WHERE dee.fulfill_line_id = dfla.fulfill_line_id
           AND dfla.fulfill_line_id = wd.Source_shipment_id AND ROWNUM = 1),
        (SELECT IB.ATTRIBUTE3
         FROM EGP_ITEM_RELATIONSHIPS_B IB
         WHERE IB.INVENTORY_ITEM_ID = WD.INVENTORY_ITEM_ID AND ROWNUM = 1)
      ),
      (SELECT ec.CUSTOMER_ITEM_NUMBER
       FROM EGP_CUSTOMER_ITEMS EC, doo_fulfill_lines_all dfla
       WHERE ec.CUSTOMER_ITEM_ID = dfla.customer_item_id
         AND dfla.fulfill_line_id = wd.Source_shipment_id AND ROWNUM = 1)
    ) customer_part_id,
    (SELECT esib.item_number
     FROM egp_system_items_b esib2
     WHERE esib2.inventory_item_id = wd.inventory_item_id
       AND esib2.organization_id = wd.organization_id) AS Temple_item,
    Source_shipment_id,
    lt.C_ATTRIBUTE11 skid,
    wd.SALES_ORDER_LINE_NUMBER LNO,
    LT.C_ATTRIBUTE13 Tare_wt,
    LT.C_ATTRIBUTE12 Gross_Wt,
    TO_CHAR(
      CASE
        WHEN wd.requested_quantity_uom = 'lbs' THEN
          ROUND(
            NVL(wd.shipped_quantity, 0) /
            NULLIF(SUM(NVL(wd.shipped_quantity, 1)) OVER (PARTITION BY lt.c_attribute11, wd.requested_quantity_uom), 0) *
            (NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute12) ELSE 0 END, 0) -
             NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute13, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute13) ELSE 0 END, 0))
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
            ) = 1 THEN
              ROUND(
                NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute12) ELSE 0 END, 0) -
                NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute13, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute13) ELSE 0 END, 0)
              , 0)
            ELSE
              ROUND(
                (ROUND(1 / (
                    SELECT a.conversion_rate
                    FROM rcs_item_uom_conversions a
                    WHERE a.inventory_item_id = wd.inventory_item_id
                      AND a.transaction_uom_code = 'lbs'
                      AND ROWNUM = 1
                  ) * wd.shipped_quantity, 3)
                / (SELECT SUM(ROUND((1 / a.conversion_rate) * c.shipped_quantity, 3))
                   FROM rcs_item_uom_conversions a
                   JOIN wsh_delivery_details c ON a.inventory_item_id = c.inventory_item_id
                   JOIN wsh_delivery_assignments e ON c.delivery_detail_id = e.delivery_detail_id
                   JOIN inv_lot_numbers d ON c.inventory_item_id = d.inventory_item_id AND c.lot_number = d.lot_number
                   WHERE a.transaction_uom_code = 'lbs'
                     AND e.delivery_id = wnd.delivery_id
                     AND d.c_attribute11 = lt.c_attribute11)
              ) * (NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute12) ELSE 0 END, 0) -
                   NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute13, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute13) ELSE 0 END, 0)), 0)
          END
      END, 'fM999G999G999', 'NLS_NUMERIC_CHARACTERS = ''.,'' '
    ) AS Net_weight,
    TO_CHAR(
      CASE
        WHEN wd.requested_quantity_uom = 'lbs' THEN
          ROUND(
            NVL(wd.shipped_quantity, 0) /
            NULLIF(SUM(NVL(wd.shipped_quantity, 1)) OVER (PARTITION BY lt.c_attribute11, wd.requested_quantity_uom), 0) *
            NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute12) ELSE 0 END, 0)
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
            ) = 1 THEN
              ROUND(
                NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute12) ELSE 0 END, 0)
              )
            ELSE
              ROUND(
                (ROUND(1 / (
                    SELECT a.conversion_rate
                    FROM rcs_item_uom_conversions a
                    WHERE a.inventory_item_id = wd.inventory_item_id
                      AND a.transaction_uom_code = 'lbs'
                      AND ROWNUM = 1
                  ) * wd.shipped_quantity, 3)
                / (SELECT SUM(ROUND((1 / a.conversion_rate) * c.shipped_quantity, 3))
                   FROM rcs_item_uom_conversions a
                   JOIN wsh_delivery_details c ON a.inventory_item_id = c.inventory_item_id
                   JOIN wsh_delivery_assignments e ON c.delivery_detail_id = e.delivery_detail_id
                   JOIN inv_lot_numbers d ON c.inventory_item_id = d.inventory_item_id AND c.lot_number = d.lot_number
                   WHERE a.transaction_uom_code = 'lbs'
                     AND e.delivery_id = wnd.delivery_id
                     AND d.c_attribute11 = lt.c_attribute11)
              ) * NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute12) ELSE 0 END, 0), 0)
          END
      END, 'fM999G999G999', 'NLS_NUMERIC_CHARACTERS = ''.,'' '
    ) AS gross_cnvt,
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
    (SELECT COUNT(1)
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
       AND UPPER(catsets.catalog_code) = 'PRODUCT FAMILY'
       AND ect.CATEGORY_NAME = 'Steel Sales'
       AND ROWNUM = 1) STEEL_CNT,
    wnd.delivery_name,
	wnd.delivery_id,
    CASE 
      WHEN SRC_REQUESTED_QUANTITY_UOM <> 'lbs' AND esib.PRIMARY_UOM_CODE = 'row' THEN 
        GREATEST(inv_convert.inv_um_convert(Wd.inventory_item_id, 0, Wd.shipped_quantity, Wd.SRC_REQUESTED_QUANTITY_UOM, 'pcs', NULL, NULL), 0)
    END pcs,
    CASE 
      WHEN SRC_REQUESTED_QUANTITY_UOM <> 'lbs' AND esib.PRIMARY_UOM_CODE = 'row' THEN 
        GREATEST(inv_convert.inv_um_convert(Wd.inventory_item_id, 0, Wd.shipped_quantity, Wd.SRC_REQUESTED_QUANTITY_UOM, 'row', NULL, NULL), 0)
    END rws,
    CASE 
      WHEN SRC_REQUESTED_QUANTITY_UOM = 'lbs' AND esib.PRIMARY_UOM_CODE = 'row' THEN Wd.shipped_quantity
    END lbs_row,
    CASE 
      WHEN SRC_REQUESTED_QUANTITY_UOM = 'pcs' AND esib.PRIMARY_UOM_CODE = 'pcs' THEN Wd.shipped_quantity 
      ELSE Wd.shipped_quantity 
    END pcs1,
    (SELECT dl.DISPLAY_LINE_NUMBER
     FROM doo_fulfill_lines_all df, DOO_LINES_ALL dl
     WHERE df.fulfill_line_id = wd.Source_shipment_id
       AND dl.LINE_ID = df.line_id
       AND df.STATUS_CODE <> 'BACKORDERED') SOLN
  FROM Wsh_delivery_details Wd
  JOIN INV_LOT_NUMBERS lt ON wd.lot_number = lt.lot_number AND wd.INVENTORY_ITEM_ID = lt.INVENTORY_ITEM_ID
  JOIN egp_system_items_b esib ON esib.INVENTORY_ITEM_ID = wd.INVENTORY_ITEM_ID AND esib.organization_id = wd.ORGANIZATION_ID
  JOIN Wsh_delivery_assignments Wda ON Wd.Delivery_detail_id = Wda.Delivery_detail_id
  JOIN Wsh_new_deliveries Wnd ON Wda.Delivery_id = Wnd.Delivery_id AND lt.ORGANIZATION_ID = Wnd.organization_id
),
lift_weights AS (
  SELECT DISTINCT
    wnd.delivery_id,
    wnd.delivery_name,
    lt.C_ATTRIBUTE11 as lift_no,
    CASE WHEN REGEXP_LIKE(lt.C_ATTRIBUTE12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.C_ATTRIBUTE12) ELSE 0 END AS lift_gross_wt,
    CASE WHEN REGEXP_LIKE(lt.C_ATTRIBUTE13, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.C_ATTRIBUTE13) ELSE 0 END AS lift_tare_wt,
    (CASE WHEN REGEXP_LIKE(lt.C_ATTRIBUTE12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.C_ATTRIBUTE12) ELSE 0 END) -
    (CASE WHEN REGEXP_LIKE(lt.C_ATTRIBUTE13, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.C_ATTRIBUTE13) ELSE 0 END) AS lift_net_wt
  FROM Wsh_delivery_details Wd
  JOIN INV_LOT_NUMBERS lt ON wd.lot_number = lt.lot_number AND wd.INVENTORY_ITEM_ID = lt.INVENTORY_ITEM_ID
  JOIN Wsh_delivery_assignments Wda ON Wd.Delivery_detail_id = Wda.Delivery_detail_id
  JOIN Wsh_new_deliveries Wnd ON Wda.Delivery_id = Wnd.Delivery_id AND lt.ORGANIZATION_ID = Wnd.organization_id
  WHERE lt.C_ATTRIBUTE11 IS NOT NULL
),
base_data AS (
  SELECT
    RTRIM(TO_CHAR(ROUND(SUM(lift_net_wt)), 'fm999G999G999D999', 'NLS_NUMERIC_CHARACTERS = ''.,'''), '.') AS Net_WT1_bkp,
    (SELECT COUNT(DISTINCT Lot_Number) FROM item_details WHERE delivery_id = lw.delivery_id) AS Lot_dscCNT,
    COUNT(DISTINCT lift_no) AS lift_dscCNT,
    RTRIM(TO_CHAR(ROUND(SUM(lift_gross_wt)), 'fm999G999G999D999', 'NLS_NUMERIC_CHARACTERS = ''.,'''), '.') AS gross_cnvt_WT1_bkp,
    delivery_name,
    LISTAGG(DISTINCT lift_no, ',') WITHIN GROUP (ORDER BY lift_no) AS LIFT_NO,
    RTRIM(
      TO_CHAR(
        SUM(lift_net_wt),
        'fm999G999G999D999',
        'NLS_NUMERIC_CHARACTERS = ''.,'''
      ),
      '.'
    ) AS Net_WT1,
    RTRIM(
      TO_CHAR(
        SUM(lift_gross_wt),
        'fm999G999G999D999',
        'NLS_NUMERIC_CHARACTERS = ''.,'''
      ),
      '.'
    ) AS gross_cnvt_WT1,
    delivery_id,
    (SELECT MIN(Temple_item) FROM item_details WHERE delivery_id = lw.delivery_id) as Temple_item
  FROM lift_weights lw
  GROUP BY delivery_name, delivery_id
  ORDER BY delivery_name
),
shipment_configs AS (
    SELECT DISTINCT
      wnd.delivery_id,
      wnd.delivery_name AS shipment_number,
      wdd.sales_order_number,
      wdd.organization_id,
      wnd.actual_ship_date,
      fabuv.bu_name AS app_bu_name,
      ship_party.party_name AS app_customer,
	  hps.party_site_number  AS app_party_site_num,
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
    LEFT JOIN hz_party_sites hps
          ON wdd.ship_to_party_site_id = hps.party_site_id
		 AND wdd.ship_to_party_id = hps.party_id
),

all_matching_configs AS (
    SELECT
      sc.*,
      hre.extn_attribute_char023 AS no_of_copies,
      hre.extn_attribute_char006 AS record_rank,
      hre.extn_attribute_char021 AS config_item_number,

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

final_data AS (
  SELECT
    bd.*,
    '1' AS no_of_copies,
    '1' AS record_rank,
    '1' AS match_rank,
    1 AS copy_no
  FROM base_data bd
  WHERE :pEvent IS NULL

  UNION ALL

  SELECT
    RTRIM(TO_CHAR(ROUND(SUM(lw.lift_net_wt)), 'fm999G999G999D999', 'NLS_NUMERIC_CHARACTERS = ''.,'''), '.') AS Net_WT1_bkp,
    (SELECT COUNT(DISTINCT id.Lot_Number) 
     FROM item_details id 
     JOIN best_config_per_item bcpi ON id.delivery_id = bcpi.delivery_id AND id.Temple_item = bcpi.item_number
     WHERE id.delivery_id = lw.delivery_id AND bcpi.record_rank = dc.record_rank AND bcpi.rn = 1) AS Lot_dscCNT,
    COUNT(DISTINCT lw.lift_no) AS lift_dscCNT,
    RTRIM(TO_CHAR(ROUND(SUM(lw.lift_gross_wt)), 'fm999G999G999D999', 'NLS_NUMERIC_CHARACTERS = ''.,'''), '.') AS gross_cnvt_WT1_bkp,
    lw.delivery_name,
    LISTAGG(DISTINCT lw.lift_no, ',') WITHIN GROUP (ORDER BY lw.lift_no) AS LIFT_NO,
    RTRIM(
      TO_CHAR(
        SUM(lw.lift_net_wt),
        'fm999G999G999D999',
        'NLS_NUMERIC_CHARACTERS = ''.,'''
      ),
      '.'
    ) AS Net_WT1,
    RTRIM(
      TO_CHAR(
        SUM(lw.lift_gross_wt),
        'fm999G999G999D999',
        'NLS_NUMERIC_CHARACTERS = ''.,'''
      ),
      '.'
    ) AS gross_cnvt_WT1,
    lw.delivery_id,
    (SELECT MIN(id.Temple_item) 
     FROM item_details id 
     JOIN best_config_per_item bcpi ON id.delivery_id = bcpi.delivery_id AND id.Temple_item = bcpi.item_number
     WHERE id.delivery_id = lw.delivery_id AND bcpi.record_rank = dc.record_rank AND bcpi.rn = 1) as Temple_item,
    dc.no_of_copies,
    dc.record_rank,
    dc.record_rank AS match_rank,
    1 AS copy_no
  FROM lift_weights lw
  INNER JOIN delivery_configs dc ON lw.delivery_id = dc.delivery_id
  WHERE :pEvent IS NOT NULL
    AND EXISTS (
      SELECT 1 
      FROM item_details id 
      JOIN best_config_per_item bcpi ON id.delivery_id = bcpi.delivery_id AND id.Temple_item = bcpi.item_number
      WHERE id.delivery_id = lw.delivery_id 
        AND id.lift_no = lw.lift_no
        AND bcpi.record_rank = dc.record_rank 
        AND bcpi.rn = 1
    )
  GROUP BY lw.delivery_name, lw.delivery_id, dc.no_of_copies, dc.record_rank
)
SELECT DISTINCT
  fd.delivery_id,
  fd.no_of_copies,
  fd.record_rank,
  fd.match_rank,
  fd.Net_WT1,
  fd.gross_cnvt_WT1,
  fd.Lot_dscCNT,
  fd.lift_dscCNT,
  fd.delivery_name,
  fd.LIFT_NO,
  fd.copy_no,
  '1' AS G1_KEY
FROM final_data fd
WHERE 1=1
  AND (:pEvent IS NULL OR fd.record_rank IS NOT NULL)
ORDER BY fd.delivery_name, TO_NUMBER(fd.record_rank)
