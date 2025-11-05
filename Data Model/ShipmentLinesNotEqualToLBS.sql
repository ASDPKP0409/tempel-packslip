SELECT  DISTINCT
 
  TO_CHAR(
  ROUND(
    SUM(Net_weight), 0
  ),
  'FM999G999G999',
  'NLS_NUMERIC_CHARACTERS = ''.,'''
) AS Quantity2,
TO_CHAR(
  ROUND(SUM(Net_weight2), 3),
  'FM999G999G9990D000',
  'NLS_NUMERIC_CHARACTERS = ''.,'''
) AS Quantity1,

   TO_CHAR(
  ROUND(
    SUM(CONVERTED_QUANTITY), 0
  ),
  'FM999G999G999',
  'NLS_NUMERIC_CHARACTERS = ''.,'''
) AS CONVERTED_QUANTITY,
CASE
  WHEN UOM = 'lbs' THEN 
    TO_CHAR(
      ROUND(SUM(Net_weight), 0),
      'FM999G999G999',
      'NLS_NUMERIC_CHARACTERS = ''.,'''
    )
    
  WHEN UOM IN ('mpc', 'inc', 'in') THEN 
    TO_CHAR(
      ROUND(SUM(Net_weight2), 3),
      'FM999G999G9990D000',
      'NLS_NUMERIC_CHARACTERS = ''.,'''
    )

  ELSE 
    TO_CHAR(
      ROUND(SUM(CONVERTED_QUANTITY), 0),
      'FM999G999G999',
      'NLS_NUMERIC_CHARACTERS = ''.,'''
    )
END AS Quantity,
	
   
  rtrim(TO_CHAR(ROUND(SUM(gross_cnvt1), 3), 'fm999G999G999D999', 'NLS_NUMERIC_CHARACTERS = ''.,'''), '.') AS gross_wet1,

  rtrim(TO_CHAR(ROUND(SUM(tare_cnvt1), 3), 'fm999G999G999D999', 'NLS_NUMERIC_CHARACTERS = ''.,'''), '.') AS tare_wet1,

  rtrim(TO_CHAR(ROUND(SUM(Net_weight1), 3), 'fm999G999G999D999', 'NLS_NUMERIC_CHARACTERS = ''.,'''), '.') AS Net_wet1,
   -- rtrim(TO_CHAR(ROUND(SUM(Net_weight2), 3), 'fm999G999G999D999', 'NLS_NUMERIC_CHARACTERS = ''.,'''), '.') AS Net_weight2,

  SOURCE_HEADER_NUMBER,
  UOM1,
  UOM,
  customer_part_id,
  description,
  Temple_item,
  SOLN,
  CUSTOMER_PO_LINE_NUMBER AS POLNO,
  delivery_name
FROM (
  SELECT 
    wd.SOURCE_HEADER_NUMBER,
    wd.REQUESTED_QUANTITY_UOM UOM1,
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
    WD.CONVERTED_QUANTITY,
    wnd.delivery_name,

    CASE
      WHEN wd.requested_quantity_uom = 'lbs' THEN
        ROUND(
          NVL(wd.shipped_quantity, 0)
          / NULLIF(
              SUM(NVL(wd.shipped_quantity,1))
              OVER (
                PARTITION BY lt.c_attribute11, wd.requested_quantity_uom
              ), 0
          )
          * NVL(
              CASE
                WHEN REGEXP_LIKE(lt.c_attribute12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute12)
                ELSE 0
              END, 0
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
          ) = 1 THEN
            ROUND(
              NVL(
                CASE
                  WHEN REGEXP_LIKE(lt.c_attribute12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute12)
                  ELSE 0
                END, 0
            ))
          ELSE
            ROUND(
              (
                ROUND(
                  1 / (
                    SELECT a.conversion_rate
                    FROM rcs_item_uom_conversions a
                    WHERE a.inventory_item_id = wd.inventory_item_id
                      AND a.transaction_uom_code = 'lbs'
                      AND ROWNUM = 1
                  ) * wd.shipped_quantity, 3
                )
                /
                (
                  SELECT SUM(ROUND((1 / a.conversion_rate) * c.shipped_quantity, 3))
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
            , 0)
        END
    END AS gross_cnvt1,

    CASE
      WHEN wd.requested_quantity_uom = 'lbs' THEN
        ROUND(
          NVL(wd.shipped_quantity, 0)
          / NULLIF(
              SUM(NVL(wd.shipped_quantity,1))
              OVER (
                PARTITION BY lt.c_attribute11, wd.requested_quantity_uom
              ), 0
          )
          * NVL(
              CASE
                WHEN REGEXP_LIKE(lt.c_attribute13, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute13)
                ELSE 0
              END, 0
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
          ) = 1 THEN
            ROUND(
              NVL(
                CASE
                  WHEN REGEXP_LIKE(lt.c_attribute13, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute13)
                  ELSE 0
                END, 0
            ))
          ELSE
            ROUND(
              (
                ROUND(
                  1 / (
                    SELECT a.conversion_rate
                    FROM rcs_item_uom_conversions a
                    WHERE a.inventory_item_id = wd.inventory_item_id
                      AND a.transaction_uom_code = 'lbs'
                      AND ROWNUM = 1
                  ) * wd.shipped_quantity, 3
                )
                /
                (
                  SELECT SUM(ROUND((1 / a.conversion_rate) * c.shipped_quantity, 3))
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
                    WHEN REGEXP_LIKE(lt.c_attribute13, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute13)
                    ELSE 0
                  END, 0
              )
            , 0)
        END
    END AS tare_cnvt1,

    CASE
      WHEN wd.requested_quantity_uom = 'lbs' THEN
        ROUND(
          NVL(wd.shipped_quantity, 0)
          / NULLIF(
              SUM(NVL(wd.shipped_quantity,1))
              OVER (
                PARTITION BY lt.c_attribute11, wd.requested_quantity_uom
              ), 0
          )
          * (
            NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute12) ELSE 0 END, 0) -
            NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute13, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute13) ELSE 0 END, 0)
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
          ) = 1 THEN
            ROUND(
              NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute12) ELSE 0 END, 0) -
              NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute13, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute13) ELSE 0 END, 0)
            , 0)
          ELSE
            ROUND(
              (
                ROUND(
                  1 / (
                    SELECT a.conversion_rate
                    FROM rcs_item_uom_conversions a
                    WHERE a.inventory_item_id = wd.inventory_item_id
                      AND a.transaction_uom_code = 'lbs'
                      AND ROWNUM = 1
                  ) * wd.shipped_quantity, 3
                )
                /
                (
                  SELECT SUM(ROUND((1 / a.conversion_rate) * c.shipped_quantity, 3))
                  FROM rcs_item_uom_conversions a
                  JOIN wsh_delivery_details c ON a.inventory_item_id = c.inventory_item_id
                  JOIN wsh_delivery_assignments e ON c.delivery_detail_id = e.delivery_detail_id
                  JOIN inv_lot_numbers d ON c.inventory_item_id = d.inventory_item_id AND c.lot_number = d.lot_number
                  WHERE a.transaction_uom_code = 'lbs'
                    AND e.delivery_id = wnd.delivery_id
                    AND d.c_attribute11 = lt.c_attribute11
                )
              )
              * (
                NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute12) ELSE 0 END, 0) -
                NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute13, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute13) ELSE 0 END, 0)
              )
            , 0)
        END
    END AS Net_weight,
	CASE
  WHEN wd.requested_quantity_uom = 'lbs' THEN
    ROUND(
      NVL(wd.shipped_quantity, 0)
      / NULLIF(
          SUM(NVL(wd.shipped_quantity, 1)) OVER (
            PARTITION BY lt.c_attribute11, wd.requested_quantity_uom
          ), 0
      )
      * (
        NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute12) ELSE 0 END, 0) -
        NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute13, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute13) ELSE 0 END, 0)
      )
    , 3)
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
        , 3)
      ELSE
        ROUND(
          (
            ROUND(
              1 / (
                SELECT a.conversion_rate
                FROM rcs_item_uom_conversions a
                WHERE a.inventory_item_id = wd.inventory_item_id
                  AND a.transaction_uom_code = 'lbs'
                  AND ROWNUM = 1
              ) * wd.shipped_quantity, 3
            )
            /
            (
              SELECT SUM(ROUND((1 / a.conversion_rate) * c.shipped_quantity, 3))
              FROM rcs_item_uom_conversions a
              JOIN wsh_delivery_details c ON a.inventory_item_id = c.inventory_item_id
              JOIN wsh_delivery_assignments e ON c.delivery_detail_id = e.delivery_detail_id
              JOIN inv_lot_numbers d ON c.inventory_item_id = d.inventory_item_id AND c.lot_number = d.lot_number
              WHERE a.transaction_uom_code = 'lbs'
                AND e.delivery_id = wnd.delivery_id
                AND d.c_attribute11 = lt.c_attribute11
            )
          )
          * (
            NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute12) ELSE 0 END, 0) -
            NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute13, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute13) ELSE 0 END, 0)
          )
        , 3)
    END
END AS Net_weight2,



    CASE
      WHEN wd.requested_quantity_uom = 'lbs' THEN
        ROUND(
          NVL(wd.shipped_quantity, 0)
          / NULLIF(
              SUM(NVL(wd.shipped_quantity,1))
              OVER (
                PARTITION BY lt.c_attribute11, wd.requested_quantity_uom
              ), 0
          )
          * (
            NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute12) ELSE 0 END, 0) -
            NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute13, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute13) ELSE 0 END, 0)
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
          ) = 1 THEN
            ROUND(
              NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute12) ELSE 0 END, 0) -
              NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute13, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute13) ELSE 0 END, 0)
            , 0)
          ELSE
            ROUND(
              (
                ROUND(
                  1 / (
                    SELECT a.conversion_rate
                    FROM rcs_item_uom_conversions a
                    WHERE a.inventory_item_id = wd.inventory_item_id
                      AND a.transaction_uom_code = 'lbs'
                      AND ROWNUM = 1
                  ) * wd.shipped_quantity, 3
                )
                /
                (
                  SELECT SUM(ROUND((1 / a.conversion_rate) * c.shipped_quantity, 3))
                  FROM rcs_item_uom_conversions a
                  JOIN wsh_delivery_details c ON a.inventory_item_id = c.inventory_item_id
                  JOIN wsh_delivery_assignments e ON c.delivery_detail_id = e.delivery_detail_id
                  JOIN inv_lot_numbers d ON c.inventory_item_id = d.inventory_item_id AND c.lot_number = d.lot_number
                  WHERE a.transaction_uom_code = 'lbs'
                    AND e.delivery_id = wnd.delivery_id
                    AND d.c_attribute11 = lt.c_attribute11
                )
              )
              * (
                NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute12, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute12) ELSE 0 END, 0) -
                NVL(CASE WHEN REGEXP_LIKE(lt.c_attribute13, '^[0-9]+\.?[0-9]*$') THEN TO_NUMBER(lt.c_attribute13) ELSE 0 END, 0)
              )
            , 0)
        END
    END AS Net_weight1

  FROM 
    Wsh_delivery_details Wd
    JOIN Wsh_delivery_assignments Wda ON Wd.Delivery_detail_id = Wda.Delivery_detail_id
    JOIN Wsh_new_deliveries Wnd ON Wda.Delivery_id = Wnd.Delivery_id
    LEFT JOIN inv_lot_numbers lt ON wd.lot_number = lt.lot_number
                                 AND wd.inventory_item_id = lt.inventory_item_id
                                 AND wd.organization_id = lt.organization_id
)
-- WHERE DELIVERY_NAME = '77008'
GROUP BY 
  SOURCE_HEADER_NUMBER,
  UOM1,
  customer_part_id,
  description,
  Temple_item,
  UOM,
  SOLN,
  CUSTOMER_PO_LINE_NUMBER,
  delivery_name
ORDER BY SOLN