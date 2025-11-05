SELECT DISTINCT
    TO_CHAR(
        ROUND(SUM(b.gross_lbs1), 0),
        'fM999G999G999',
        'NLS_NUMERIC_CHARACTERS = ''.,'''
    ) AS gross_cnvt_WT2,  -- Renamed here
    b.delivery_id
FROM (
    SELECT
        SUM(DISTINCT a.gross_lbs) AS gross_lbs1,
        COUNT(a.total_skid) AS total_skid1,
        a.delivery_id
    FROM (
        SELECT 
            ROUND(
                CASE
                    WHEN REGEXP_LIKE(lt.c_attribute12, '^(\+|-)?[0-9]*((.)?[0-9])[0-9]*$')
                    THEN TO_NUMBER(lt.c_attribute12)
                    ELSE 0
                END,
                0
            ) AS gross_lbs,
            lt.c_attribute11 AS total_skid,
            wnd.delivery_id,
            wnd.organization_id,
            lt.c_attribute12,
            lt.c_attribute11
        FROM 
            doo_fulfill_lines_all dfla,
            wsh_delivery_assignments wds,
            wsh_new_deliveries wnd,
            wsh_delivery_details wdd,
            inv_lot_numbers lt
        WHERE 
            dfla.fulfill_line_id = wdd.source_shipment_id
            AND wdd.delivery_detail_id = wds.delivery_detail_id
            AND wds.delivery_id = wnd.delivery_id
            AND wdd.lot_number = lt.lot_number
 --AND wds.delivery_id  =36009
            AND lt.c_attribute11 IS NOT NULL
            AND wdd.inventory_item_id = lt.inventory_item_id
            AND wdd.organization_id = lt.organization_id
    ) a
    GROUP BY a.delivery_id, a.gross_lbs, a.total_skid
) b
WHERE 1=2
GROUP BY b.delivery_id
HAVING COUNT(b.total_skid1) > 0