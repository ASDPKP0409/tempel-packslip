SELECT DISTINCT 
WD.LOT_NUMBER Lot_Number,
wd.SALES_ORDER_NUMBER,
lt.C_ATTRIBUTE1 MILLCOIL,
lt.C_ATTRIBUTE11 lift_no,
NVL(    NVL((SELECT DEE.ATTRIBUTE_CHAR2 FROM Doo_Fulfill_Lines_Eff_b DEE,
  doo_fulfill_lines_all      dfla
        where dee.fulfill_line_id = dfla.fulfill_line_id 
        AND  dfla.fulfill_line_id  = wd.Source_shipment_id AND ROWNUM = 1),
        (SELECT IB.ATTRIBUTE3 FROM EGP_ITEM_RELATIONSHIPS_B IB 
                WHERE IB.INVENTORY_ITEM_ID = WD.INVENTORY_ITEM_ID
                AND ROWNUM = 1)),
                (SELECT ec.CUSTOMER_ITEM_NUMBER
FROM EGP_CUSTOMER_ITEMS EC,doo_fulfill_lines_all      dfla
WHERE ec.CUSTOMER_ITEM_ID = dfla.customer_item_id --100002052517391
AND dfla.fulfill_line_id  = wd.Source_shipment_id 
AND ROWNUM = 1))customer_part_id,
Source_shipment_id,
lt.C_ATTRIBUTE11 skid,
wd.SALES_ORDER_LINE_NUMBER LNO,
 (SELECT dl.DISPLAY_LINE_NUMBER FROM doo_fulfill_lines_all df,DOO_LINES_ALL dl 
where 
df.fulfill_line_id  = wd.Source_shipment_id 
AND dl.LINE_ID = df.line_id
AND df.STATUS_CODE <> 'BACKORDERED' )SOLN,
--LT.C_ATTRIBUTE14 Gross,
LT.C_ATTRIBUTE13 Tare_wt,
LT.C_ATTRIBUTE12 Gross_Wt ,
SRC_REQUESTED_QUANTITY Pieces,
(inv_convert.inv_um_convert(esib.INVENTORY_ITEM_ID, NULL, LT.C_ATTRIBUTE12, esib.PRIMARY_UOM_CODE, 'row', NULL, NULL)-inv_convert.inv_um_convert(esib.INVENTORY_ITEM_ID, NULL, LT.C_ATTRIBUTE13, esib.PRIMARY_UOM_CODE, 'row', NULL, NULL)) Net_weight,
inv_convert.inv_um_convert(esib.INVENTORY_ITEM_ID, NULL, LT.C_ATTRIBUTE13, esib.PRIMARY_UOM_CODE, 'row', NULL, NULL)row_wt,
wnd.delivery_name
 FROM Wsh_delivery_details Wd,INV_LOT_NUMBERS lt,
 egp_system_items_b esib
      ,Wsh_delivery_assignments Wda
    ,Wsh_new_deliveries Wnd
WHERE 1=1--Source_shipment_id = 300000640529329
AND wd.lot_number = lt.lot_number
AND wd.INVENTORY_ITEM_ID = lt.INVENTORY_ITEM_ID
AND wd.SRC_REQUESTED_QUANTITY_UOM <> 'lbs'
AND Wd.Delivery_detail_id = Wda.Delivery_detail_id(+)
    AND Wda.Delivery_id = Wnd.Delivery_id(+)
--AND wd.SALES_ORDER_NUMBER = '67'
AND esib.INVENTORY_ITEM_ID = wd.INVENTORY_ITEM_ID
AND esib.organization_id = Wd.ORGANIZATION_ID
ORDER BY SOLN