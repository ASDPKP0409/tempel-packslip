WITH base_data AS (
    SELECT b.item_number,
           a.inventory_item_id,
           b.organization_id,
           (select iop.organization_code from inv_org_parameters iop where iop.organization_id = b.organization_id fetch first 1 row only) as org_code,
           a.transaction_uom_code,
           a.primary_uom_code,
           a.conversion_rate,
           c.shipped_quantity,
           c.delivery_detail_id,
           d.c_attribute11 AS lift_number,
           d.c_attribute12 AS lift_weight,
           d.c_attribute13 AS tare_weight,
           ROW_NUMBER() OVER (PARTITION BY c.delivery_detail_id, d.c_attribute11 ORDER BY b.item_number) AS rn,
		   e.delivery_id,
		   CASE
        WHEN :p_template IN ('Lift SOL UoM Not equal lbs', 'Lift SOL UoM equal lbs') THEN NULL
        ELSE d.LOT_NUMBER
       END AS Lot_Number,
d.C_ATTRIBUTE1 MILLCOIL,
d.C_ATTRIBUTE11 lift_no,
CASE WHEN SRC_REQUESTED_QUANTITY_UOM <> 'lbs' AND b.PRIMARY_UOM_CODE = 'row' THEN 
greatest(inv_convert.inv_um_convert(c.inventory_item_id, 
                0, ----Precision
                c.shipped_quantity,---Quantity to be Converted
				c.SRC_REQUESTED_QUANTITY_UOM,-- From UOM CODE
               'pcs', ---TO UOM CODE
                NULL,   ----FROM UOM NAME
                NULL ),0) END pcs,
				CASE WHEN SRC_REQUESTED_QUANTITY_UOM <> 'lbs' AND b.PRIMARY_UOM_CODE = 'row' THEN 
greatest(inv_convert.inv_um_convert(c.inventory_item_id, 
                0, ----Precision
                c.shipped_quantity,---Quantity to be Converted
				c.SRC_REQUESTED_QUANTITY_UOM,-- From UOM CODE
               'row', ---TO UOM CODE
                NULL,   ----FROM UOM NAME
                NULL ),0) END rws,
								CASE WHEN SRC_REQUESTED_QUANTITY_UOM = 'lbs' AND b.PRIMARY_UOM_CODE = 'row' THEN 
                c.shipped_quantity ---Quantity to be Converted
 END lbs_row,
 CASE WHEN SRC_REQUESTED_QUANTITY_UOM = 'pcs' AND b.PRIMARY_UOM_CODE = 'pcs' THEN 
                c.shipped_quantity ---Quantity to be Converted
 END pcs1,
				
NVL(	NVL((SELECT DEE.ATTRIBUTE_CHAR2 FROM Doo_Fulfill_Lines_Eff_b DEE,
  doo_fulfill_lines_all      dfla
		where dee.fulfill_line_id = dfla.fulfill_line_id 
		AND  dfla.fulfill_line_id  = c.Source_shipment_id AND ROWNUM = 1),
		(SELECT IB.ATTRIBUTE3 FROM EGP_ITEM_RELATIONSHIPS_B IB 
				WHERE IB.INVENTORY_ITEM_ID = c.INVENTORY_ITEM_ID
				AND ROWNUM = 1)),
				(SELECT ec.CUSTOMER_ITEM_NUMBER
FROM EGP_CUSTOMER_ITEMS EC,doo_fulfill_lines_all dfla
WHERE ec.CUSTOMER_ITEM_ID = dfla.customer_item_id --100002052517391
AND dfla.fulfill_line_id  = c.Source_shipment_id 
AND ROWNUM = 1))customer_part_id
    FROM   rcs_item_uom_conversions a
    JOIN   egp_system_items_b b ON a.inventory_item_id = b.inventory_item_id
    JOIN   wsh_delivery_details c ON a.inventory_item_id = c.inventory_item_id
    JOIN   wsh_delivery_assignments e ON c.delivery_detail_id = e.delivery_detail_id
    JOIN   inv_lot_numbers d ON c.inventory_item_id = d.inventory_item_id
                             AND c.lot_number = d.lot_number
    WHERE  a.transaction_uom_code = 'lbs'
  -- AND    e.delivery_id = '72003'
),
lift_counts AS (
    SELECT lift_number,
           COUNT(DISTINCT delivery_detail_id) AS actual_lift_count
    FROM base_data
    WHERE rn = 1
    GROUP BY lift_number
)
SELECT DISTINCT bd.item_number,
       bd.transaction_uom_code,
       bd.primary_uom_code,
       bd.conversion_rate,
	   bd.delivery_id,
	   bd.Lot_Number,
	   bd.MILLCOIL,
	   bd.lift_no,
	   bd.customer_part_id,
	   bd.rws,
	   bd.pcs,
	   bd.pcs1,
	   round(bd.lbs_row) AS lbs_row,
       ROUND((1 / bd.conversion_rate) * bd.shipped_quantity, 3) AS inverse_conversion_rate2,
       bd.inventory_item_id,
      --  bd.delivery_detail_id,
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
       SUM(ROUND((1 / bd.conversion_rate) * bd.shipped_quantity, 3))
           OVER (PARTITION BY bd.lift_number, bd.delivery_detail_id) AS uom_conv_sum,
       SUM(CASE
               WHEN lc.actual_lift_count = 1
               THEN ROUND((1 / bd.conversion_rate) * bd.shipped_quantity, 3)
               ELSE 0
           END) OVER () AS unique_lifts_sum,
       SUM(CASE
               WHEN lc.actual_lift_count > 1
               THEN ROUND((1 / bd.conversion_rate) * bd.shipped_quantity, 3)
               ELSE 0
           END) OVER () AS similar_lifts_sum,
       SUM(ROUND((1 / bd.conversion_rate) * bd.shipped_quantity, 3))
           OVER () AS total_uom_conv_sum,
       CASE
           WHEN lc.actual_lift_count = 1 THEN 100.00
           ELSE NULL
       END AS unique_lift_percentage,
       CASE
           WHEN lc.actual_lift_count > 1 THEN
               ROUND(
                   (ROUND((1 / bd.conversion_rate) * bd.shipped_quantity, 3) /
                    SUM(ROUND((1 / bd.conversion_rate) * bd.shipped_quantity, 3))
                        OVER (PARTITION BY bd.lift_number)) * 100, 2
               )
           ELSE NULL
       END AS similar_lift_percentage,
       CASE
           WHEN lc.actual_lift_count = 1 THEN bd.lift_weight
           ELSE NULL
       END AS unique_lift_weight_calc,
       CASE
           WHEN lc.actual_lift_count > 1 THEN
               ROUND(
                   (ROUND((1 / bd.conversion_rate) * bd.shipped_quantity, 3) /
                    SUM(ROUND((1 / bd.conversion_rate) * bd.shipped_quantity, 3))
                        OVER (PARTITION BY bd.lift_number)) * bd.lift_weight, 2
               )
           ELSE NULL
       END AS similar_lift_weight_calc,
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
       END) AS Net_weight
FROM base_data bd
JOIN lift_counts lc ON bd.lift_number = lc.lift_number
WHERE bd.rn = 1
ORDER BY CASE
             WHEN lc.actual_lift_count = 1 THEN 'UNIQUE_LIFTS'
             ELSE 'SIMILAR_LIFTS'
         END, bd.lift_number