SELECT DISTINCT wnd.delivery_name,dha.CUSTOMER_PO_NUMBER CUST_PO_NUMBER
FROM doo_headers_all           dha,
     doo_lines_all             dla,
     doo_fulfill_lines_all     dfla,
        wsh_delivery_assignments  wda,
     wsh_new_deliveries        wnd,
     wsh_delivery_details      wdd,
     --EFF
     doo_fulfill_lines_eff_b   dflet
  WHERE 1=1
    AND dha.header_id          = dla.header_id
    AND dla.line_id            = dfla.line_id
    AND dfla.fulfill_line_id   = wdd.source_shipment_id
    AND wdd.delivery_detail_id = wda.delivery_detail_id
    AND wda.delivery_id        = wnd.delivery_id
    AND dfla.fulfill_line_id   = dflet.fulfill_line_id
    --AND wda.delivery_id =         '36009'
    AND ROWNUM = 1