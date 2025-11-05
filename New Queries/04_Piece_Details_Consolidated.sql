-- =====================================================================
-- CONSOLIDATED QUERY 4: Piece Details
-- Consolidates: PieceRows.sql + PieceSumRow.sql
-- Purpose: Provides detailed piece/row information and aggregated sums
--          for non-lbs UOM shipments
-- =====================================================================

WITH
-- ===== Base detail data for pieces and rows =====
piece_details AS (
  SELECT DISTINCT
    wd.lot_number                   AS lot_number,
    wd.sales_order_number,
    wd.source_header_number,
    wd.source_shipment_id,
    wd.sales_order_line_number      AS lno,
    wd.src_requested_quantity       AS pieces,
    lt.c_attribute1                 AS millcoil,
    lt.c_attribute11                AS lift_no,
    lt.c_attribute11                AS skid,
    lt.c_attribute12                AS gross_wt,
    lt.c_attribute13                AS tare_wt,
    wnd.delivery_name,

    -- Customer part ID lookup (same logic across all queries)
    NVL(
      NVL(
        (SELECT dee.attribute_char2
           FROM doo_fulfill_lines_eff_b dee,
                doo_fulfill_lines_all   dfla
          WHERE dee.fulfill_line_id = dfla.fulfill_line_id
            AND dfla.fulfill_line_id = wd.source_shipment_id
            AND ROWNUM = 1),
        (SELECT ib.attribute3
           FROM egp_item_relationships_b ib
          WHERE ib.inventory_item_id = wd.inventory_item_id
            AND ROWNUM = 1)
      ),
      (SELECT ec.customer_item_number
         FROM egp_customer_items ec,
              doo_fulfill_lines_all dfla
        WHERE ec.customer_item_id = dfla.customer_item_id
          AND dfla.fulfill_line_id = wd.source_shipment_id
          AND ROWNUM = 1)
    ) AS customer_part_id,

    -- Display line number
    (SELECT dl.display_line_number
       FROM doo_fulfill_lines_all df,
            doo_lines_all         dl
      WHERE df.fulfill_line_id = wd.source_shipment_id
        AND dl.line_id = df.line_id
        AND df.status_code <> 'BACKORDERED') AS soln,

    -- Net weight calculation (gross - tare converted to rows)
    (inv_convert.inv_um_convert(esib.inventory_item_id, NULL, lt.c_attribute12,
                                esib.primary_uom_code, 'row', NULL, NULL) -
     inv_convert.inv_um_convert(esib.inventory_item_id, NULL, lt.c_attribute13,
                                esib.primary_uom_code, 'row', NULL, NULL)) AS net_weight,

    -- Row weight (tare converted to rows)
    inv_convert.inv_um_convert(esib.inventory_item_id, NULL, lt.c_attribute13,
                               esib.primary_uom_code, 'row', NULL, NULL) AS row_wt

  FROM wsh_delivery_details      wd
  JOIN inv_lot_numbers           lt   ON wd.lot_number       = lt.lot_number
                                      AND wd.inventory_item_id = lt.inventory_item_id
  JOIN egp_system_items_b        esib ON esib.inventory_item_id = wd.inventory_item_id
                                      AND esib.organization_id    = wd.organization_id
  LEFT JOIN wsh_delivery_assignments wda ON wd.delivery_detail_id = wda.delivery_detail_id
  LEFT JOIN wsh_new_deliveries       wnd ON wda.delivery_id       = wnd.delivery_id
  WHERE wd.src_requested_quantity_uom <> 'lbs'
),

-- ===== Aggregated summary data =====
piece_summary AS (
  SELECT
    source_header_number        AS sales_order_number,
    delivery_name,
    SUM(pieces)                 AS pieces_sum,
    SUM(row_wt)                 AS row_wt_sum
  FROM piece_details
  GROUP BY source_header_number, delivery_name
)

-- ===== FINAL OUTPUT: Both detail and summary data =====
-- Detail rows (from PieceRows.sql)
SELECT
  lot_number,
  sales_order_number,
  millcoil,
  lift_no,
  customer_part_id,
  source_shipment_id,
  skid,
  lno,
  soln,
  tare_wt,
  gross_wt,
  pieces,
  net_weight,
  row_wt,
  delivery_name,
  CAST(NULL AS NUMBER) AS pieces_sum,
  CAST(NULL AS NUMBER) AS row_wt_sum,
  'PIECE_DETAIL' AS data_source
FROM piece_details

UNION ALL

-- Summary rows (from PieceSumRow.sql)
SELECT
  CAST(NULL AS VARCHAR2(100)) AS lot_number,
  sales_order_number,
  CAST(NULL AS VARCHAR2(100)) AS millcoil,
  CAST(NULL AS VARCHAR2(100)) AS lift_no,
  CAST(NULL AS VARCHAR2(100)) AS customer_part_id,
  CAST(NULL AS NUMBER) AS source_shipment_id,
  CAST(NULL AS VARCHAR2(100)) AS skid,
  CAST(NULL AS VARCHAR2(100)) AS lno,
  CAST(NULL AS VARCHAR2(100)) AS soln,
  CAST(NULL AS VARCHAR2(100)) AS tare_wt,
  CAST(NULL AS VARCHAR2(100)) AS gross_wt,
  CAST(NULL AS NUMBER) AS pieces,
  CAST(NULL AS NUMBER) AS net_weight,
  CAST(NULL AS NUMBER) AS row_wt,
  delivery_name,
  pieces_sum,
  row_wt_sum,
  'PIECE_SUMMARY' AS data_source
FROM piece_summary

ORDER BY data_source, sales_order_number, soln
