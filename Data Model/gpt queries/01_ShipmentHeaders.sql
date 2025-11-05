WITH cust_bill_to
AS (
	SELECT hp.party_name
		,hp.party_number
		,hca.account_number
		,hl.address1
		,hl.address2
		,hl.address3
		,hl.address4
		,hl.city
		,hl.postal_code
		,hl.STATE
		,hl.province
		,hl.county
		,hl.country
		,hcasua.location
		,hps.party_site_number
		,hps.party_site_name
		,hp.party_id
		,hca.cust_account_id
		,hcasa.cust_acct_site_id
		,hcasua.site_use_id
		,hps.party_site_id
		,hl.location_id
	FROM hz_parties hp
		,hz_cust_accounts hca
		,hz_cust_acct_sites_all hcasa
		,hz_cust_site_uses_all hcasua
		,hz_party_sites hps
		,hz_locations hl
	WHERE 1 = 1
		AND hp.party_id = hca.party_id
		AND hca.cust_account_id = hcasa.cust_account_id
		AND hcasa.cust_acct_site_id = hcasua.cust_acct_site_id
		AND hcasa.party_site_id = hps.party_site_id
		AND hps.location_id = hl.location_id
		AND hcasua.site_use_code = 'BILL_TO'
	)
	,
	ship_mthd AS (SELECT  dfla.source_order_number ,
        PartyPEO.party_name
        ||
        ' '
        ||
        ModeOfTransportPEO.MEANING
        ||
        ' '
        ||
        ServiceLevelPEO.MEANING Ship_Method          ,
        dfla.CARRIER_ID                                ,
        MXM_CAR.SOURCE_VALUE  S1                         ,
        PartyPEO.party_name                            ,
        dfla.SHIP_MODE_OF_TRANSPORT                    ,
        MXM_MOT.SOURCE_VALUE  S2                         ,
        ModeOfTransportPEO.MEANING "Mode of Transport" ,
        dfla.SHIP_CLASS_OF_SERVICE                     ,
        MXM_LOS.SOURCE_VALUE                           ,
        ServiceLevelPEO.MEANING "Service Level"        ,
        wogs.SHIP_METHOD_CODE                          ,
        wogs.ORG_CARRIER_SERVICE_ID                    ,
        wogs.ENABLED_FLAG
FROM    fusion.doo_fulfill_lines_all dfla     ,
        fusion.msc_xref_mapping mxm_LOS       ,
        fusion.msc_xref_mapping mxm_MOT       ,
        fusion.msc_xref_mapping mxm_CAR       ,
        fusion.RCS_LOOKUPS ModeOfTransportPEO ,
        fusion.RCS_LOOKUPS ServiceLevelPEO    ,
        fusion.HZ_PARTIES PartyPEO            ,
        fusion.WSH_ORG_CARRIER_SERVICES wogs
WHERE
        (
                dfla.SHIP_CLASS_OF_SERVICE = mxm_LOS.target_value
                AND mxm_LOS.entity_name    = 'WSH_SERVICE_LEVELS'
        )
        AND
        (
                ServiceLevelPEO.LOOKUP_CODE     = MXM_LOS.SOURCE_VALUE
                AND ServiceLevelPEO.LOOKUP_TYPE = 'WSH_SERVICE_LEVELS'
        )
        AND
        (
                dfla.SHIP_MODE_OF_TRANSPORT = mxm_MOT.target_value
                AND mxm_MOT.entity_name     = 'WSH_MODE_OF_TRANSPORT'
        )
        AND
        (
                ModeOfTransportPEO.LOOKUP_CODE     = MXM_MOT.SOURCE_VALUE
                AND ModeOfTransportPEO.LOOKUP_TYPE = 'WSH_MODE_OF_TRANSPORT'
        )
        AND
        (
                TO_CHAR(dfla.CARRIER_ID) = mxm_CAR.target_value
                AND mxm_CAR.entity_name  = 'CARRIERS'
        )
        AND PartyPEO.party_id = mxm_CAR.source_value
        AND
        (
                TO_CHAR(wogs.CARRIER_ID)   = MXM_CAR.SOURCE_VALUE
                AND wogs.SERVICE_LEVEL     = MXM_LOS.SOURCE_VALUE
                AND wogs.MODE_OF_TRANSPORT = MXM_MOT.SOURCE_VALUE
        )
        --AND dfla.source_order_number = '764'
		)
	,cust_ship_to
AS (
	SELECT hp.party_name
		,hp.party_number
		,hca.account_number
		,hl.address1
		,hl.address2
		,hl.address3
		,hl.address4
		,hl.city
		,hl.postal_code
		,hl.STATE
		,hl.province
		,hl.county
		,hl.country
		,hcasua.location
		,hps.party_site_number
		,hps.party_site_name
		,hp.party_id
		,hca.cust_account_id
		,hcasa.cust_acct_site_id
		,hcasua.site_use_id
		,hps.party_site_id
		,hl.location_id
	FROM hz_parties hp
		,hz_cust_accounts hca
		,hz_cust_acct_sites_all hcasa
		,hz_cust_site_uses_all hcasua
		,hz_party_sites hps
		,hz_locations hl
	WHERE 1 = 1
		AND hp.party_id = hca.party_id
		AND hca.cust_account_id = hcasa.cust_account_id
		AND hcasa.cust_acct_site_id = hcasua.cust_acct_site_id
		AND hcasa.party_site_id = hps.party_site_id
		AND hps.location_id = hl.location_id
		AND hcasua.site_use_code = 'SHIP_TO'
	),
	base_data as(

SELECT DISTINCT 
	
	--,(dla.display_line_number || '.' || dfla.fulfill_line_number) line_number
	:p_template Line_id
	--,dfla.fulfill_line_id fulfill_line_id
	--,dfla.ordered_qty ORDERED_QUANTITY
	--,dfla.unit_selling_price SELLING_PRICE
	--,dfla.ordered_uom UNITOFMEASURE
	--,dfla.extended_amount Amount
	,esib.item_number Tempel_Item
	,TO_CHAR(CAST(dfla.REQUEST_SHIP_DATE AS TIMESTAMP) AT TIME ZONE 'US/Pacific', 'DD-MON-YYYY','NLS_DATE_LANGUAGE = AMERICAN') REQUEST_SHIP_DATE
	,TO_CHAR(CAST(dfla.PROMISE_SHIP_DATE AS TIMESTAMP) AT TIME ZONE 'US/Pacific', 'DD-MON-YYYY','NLS_DATE_LANGUAGE = AMERICAN') PROMISE_SHIP_DATE
	--,(SELECT NVL(dflet.ATTRIBUTE_CHAR3,dfla.CUSTOMER_PO_NUMBER) FROM doo_fulfill_lines_eff_b dflet 
	--		WHERE 1=1
      --      AND  dflet.fulfill_line_id = dfla.fulfill_line_id AND ROWNUM = 1)Cust_PO
	--,dflet.ATTRIBUTE_CHAR1 Cust_SO_LNo
	,Wnd.Delivery_name Shipment_no
	--,to_char(wnd.initial_pickup_date, 'DD-MON-YYYY') 
	/*, CASE WHEN TO_CHAR(CAST(wnd.initial_pickup_date AS TIMESTAMP) AT TIME ZONE 'US/Pacific', 'DD-MON-YYYY','NLS_DATE_LANGUAGE = AMERICAN') IS NOT NULL 
	AND TO_CHAR(CAST(wnd.ACTUAL_SHIP_DATE AS TIMESTAMP) AT TIME ZONE 'US/Pacific', 'DD-MON-YYYY','NLS_DATE_LANGUAGE = AMERICAN') IS NULL 
	THEN TO_CHAR(CAST(wnd.initial_pickup_date AS TIMESTAMP) AT TIME ZONE 'US/Pacific', 'DD-MON-YYYY','NLS_DATE_LANGUAGE = AMERICAN') 
	ELSE TO_CHAR(CAST(wnd.ACTUAL_SHIP_DATE AS TIMESTAMP) AT TIME ZONE 'US/Pacific', 'DD-MON-YYYY','NLS_DATE_LANGUAGE = AMERICAN') END*/ 
	   , TO_CHAR(
      CAST(
        CASE
          WHEN wdd.released_status <> 'C' THEN SYSDATE
          ELSE wnd.actual_ship_date
        END AS TIMESTAMP WITH TIME ZONE
      )
      AT TIME ZONE (
        SELECT hla.timezone_code
        FROM   inv_organization_definitions_v iod
        JOIN   hr_locations_all        hla ON iod.location_id = hla.location_id
        JOIN   xle_entity_profiles     xep ON iod.legal_entity = xep.legal_entity_id
        WHERE  iod.organization_id = wnd.organization_id
      ),
      'DD-MON-YYYY',
      'NLS_DATE_LANGUAGE=AMERICAN'
    ) ship_date 
	--,wnd.freight_terms_code freight_terms_code
	,wnd.ship_method_code ship_method
	,wnd.waybill c_waybill
	,wnd.bill_of_lading_number BOL
	,loc_whse.address_line_1 warehousel_addr1
	,loc_whse.address_line_2 warehouse_addr2
	,loc_whse.address_line_3 warehouse_addr3
	,loc_whse.address_line_4 warehouse_addr4
	,loc_whse.TOWN_OR_CITY,loc_whse.REGION_2,loc_whse.postal_code pos,loc_whse.REGION_1
	,loc_whse.derived_locale || ' ' || loc_whse.postal_code warehouse_city
	,loc_whse.COUNTRY warehouse_country
	,(
		SELECT rt.name
		FROM ra_terms rt
		WHERE 1 = 1
			AND DOO_CROSS_REFERENCE.GETFULFILLMENTVALUE('TERM_ID', 'PAYMENT_TERMS', dha.PAYMENT_TERM_ID) = rt.term_id
			AND ROWNUM = 1
		) PAYMENTTERM
	,(
		SELECT hp.party_name
		FROM fusion.doo_headers_all dha
			,DOO_SALES_CREDITS DSC
			,JTF_RS_SALESREPS JRS
			,HZ_PARTIES HP
		WHERE 1 = 1
			AND DSC.header_id = dha.header_id
			AND dsc.salesperson_id = jrs.RESOURCE_ID
			AND submitted_flag = 'Y'
			AND dha.creation_date BETWEEN jrs.START_DATE_ACTIVE
				AND jrs.end_date_active
			AND jrs.RESOURCE_ID = PARTY_ID
			AND ROWNUM = 1
		) Salesperson
	--,dha.order_number
	--,wdd.REQUESTED_QUANTITY
	--,wdd.REQUESTED_QUANTITY_UOM
	,Cust_Bill_To.address1 || '' || Cust_Bill_To.address2 || '' || Cust_Bill_To.address3 || '' || Cust_Bill_To.city || '' || Cust_Bill_To.STATE || '' || Cust_Bill_To.postal_code || '' || Cust_Bill_To.country bill_to
	,Cust_Ship_To.address1 || '' || Cust_Ship_To.address2 || '' || Cust_Ship_To.address3 || '' || Cust_Ship_To.city || '' || Cust_Ship_To.STATE || '' || Cust_Ship_To.postal_code || '' || Cust_Ship_To.country ship_to
	,Cust_Bill_To.address1
	,Cust_Bill_To.address2
	,Cust_Bill_To.address3
	,Cust_Bill_To.address4
	,Cust_Bill_To.city
	,Cust_Bill_To.STATE
	,Cust_Bill_To.postal_code
	,Cust_Bill_To.country 
	,Cust_Ship_To.address1 as ship_to_add1
	,Cust_Ship_To.address2 as ship_to_add2
	,Cust_Ship_To.address3 as ship_to_add3
	,Cust_Ship_To.address4 as ship_to_add4
	,Cust_Ship_To.city as ship_to_city
	,Cust_Ship_To.STATE as ship_to_state
	,Cust_Ship_To.postal_code as ship_to_pcode
	,Cust_Ship_To.country as ship_to_country
	,(
		SELECT mslt.meaning
		FROM fusion.MSC_SR_LOOKUP_VALUES_B mslb
			,fusion.MSC_SR_LOOKUP_VALUES_tl mslt
		WHERE mslb.lookup_code = mslt.lookup_code
			AND mslb.lookup_type = 'FOB'
			AND mslt.LANGUAGE = userenv('LANG')
			AND mslt.lookup_code = dha.FOB_POINT_CODE
		) FOB
	--,dflet.ATTRIBUTE_CHAR3 Cust_PO_LN
	,(
		SELECT acct.account_number
		FROM doo_order_addresses ad
			,hz_cust_accounts acct
		WHERE ad.header_id = dha.header_id
			AND ad.cust_acct_id = acct.cust_account_id
			AND ad.ADDRESS_USE_TYPE(+) = 'BILL_TO'
			AND ROWNUM = 1
		) Cust_acc
	,(
		(
			SELECT Party_name
			FROM Hz_parties Shp
			WHERE Shp.Party_id = Doo_cross_reference.Getfulfillmentvalue('CARRIER_ID', 'CARRIERS', dha.Carrier_id)
			) || ' ' || (
			SELECT Meaning
			FROM Rcs_lookups Rl
			WHERE Rl.Lookup_type = 'WSH_MODE_OF_TRANSPORT'
				AND Rl.Lookup_code = Doo_cross_reference.Getfulfillmentvalue('LOOKUP_CODE', 'WSH_MODE_OF_TRANSPORT', dha.Ship_mode_of_transport)
			) || ' ' || (
			SELECT Meaning
			FROM Rcs_lookups R2
			WHERE R2.Lookup_type = 'WSH_SERVICE_LEVELS'
				AND R2.Lookup_code = Doo_cross_reference.Getfulfillmentvalue('LOOKUP_CODE', 'WSH_SERVICE_LEVELS', dha.Ship_class_of_service)
			)
		) ShipMethod1,
		--(SELECT Ship_Method FROM ship_mthd SM WHERE SM.source_order_number = DFLA.source_order_number AND ROWNUM = 1)
		(select a.attribute2 ||' '|| b.carrier_name Carrier
from WSH_NEW_DELIVERIES a, WSH_CARRIERS_V b
where 1=1--a.delivery_id = '36009'
and a.attribute2 = b.attribute2
AND wnd.delivery_id = a.delivery_id
AND rownum = 1
) ShipMethod,
		Cust_Bill_To.party_name customer_name,
		Cust_Bill_To.party_site_number BILL,
		Cust_Ship_To.party_site_number ship,
		(SELECT distinct hp.PARTY_NAME FROM hz_parties HP,
hz_relationships hr,
doo_headers_all dh 
WHERE 1=1--PARTY_NAME like 'Jesse%Theberge%'
AND hp.party_id = hr.subject_id
AND dh.sold_to_party_contact_id = hr.relationship_id (+)
  AND hr.directional_flag (+) = 'F'
AND SUBJECT_TYPE = 'PERSON'
 AND (
                dh.submitted_flag = 'Y'
                OR dh.status_code = 'DOO_DRAFT'
        )
 AND dh.order_number = dha.order_number)CONTACT,
		    (Cust_Ship_To.address4||CHR(10) ||Cust_Ship_To.address1 || (CASE WHEN Cust_Ship_To.address2 IS NOT NULL THEN  CHR(10) ||Cust_Ship_To.address2 END)
					 || (CASE WHEN Cust_Ship_To.address3 IS NOT NULL THEN  CHR(10) ||Cust_Ship_To.address3 END)
					 ||  CHR(10) || Cust_Ship_To.CITY || ', '|| Cust_Ship_To.STATE || ' '|| Cust_Ship_To.postal_code  
					 || (CASE WHEN Cust_Ship_To.country IS NOT NULL THEN  CHR(10) || /*( select UPPER(territory_short_name )
						                                                               from FND_TERRITORIES_VL
									                                                  where territory_code = ship_loc.country ) */Cust_Ship_To.country
						    END) 
    
 )SHIP_1,
(  
/*
    CASE WHEN Fabuv.Bu_Name = 'TEMPEL CA BU'  THEN '5045 NORTH SERVICE ROAD' || CHR(10) || 'BURLINGTON, ON L7L 5H6' || CHR(10) || 'CANADA'
         WHEN Fabuv.Bu_Name = 'TEMPEL USA BU' THEN 'AAAAAAAAAAAAAAAAAAAAAAA' || CHR(10) || 'BBBBBBBBBBBBBBBBBBBBBB' || CHR(10) || 'CCCCCC'
    END
*/ select ADDRESS_LINE_1 || CHR(10)  || ADDRESS_LINE_2
                         || TOWN_OR_CITY || ','|| REGION_3 || ' '|| POSTAL_CODE
                         || CHR(10) ||  a.country /*( select UPPER(territory_short_name )
						                   from FND_TERRITORIES_VL
									      where territory_code = a.country
						               ) */ -- 09-MAY-25
     from hr_locations a 
	where location_id = Fabuv.location_id
	AND ROWNUM =1
 ) BU_ADDRESS,
 wnd.attribute1 Load_number,
 dha.order_number,
 dha.header_id,
 	      DECODE(loc_whse.address_line_4,NULL,'',loc_whse.address_line_4|| CHR(10) )||
	      DECODE(loc_whse.address_line_1,NULL,'',loc_whse.address_line_1|| CHR(10) )||
		  DECODE(loc_whse.address_line_2,NULL,'',loc_whse.address_line_2|| CHR(10) )||
		  DECODE(loc_whse.address_line_3,NULL,'',loc_whse.address_line_3|| CHR(10) )||
	    --  loc_whse.town_or_city||', '||DECODE(loc_whse.country,'US',loc_whse.region_1||DECODE(loc_whse.region_1,NULL,'',' ')||loc_whse.region_2, 'CA' , loc_whse.region_3 ) ||' '||loc_whse.postal_code || CHR(10)||
          loc_whse.town_or_city||', '||DECODE(loc_whse.country,'US',''||DECODE(loc_whse.region_1,NULL,'')||loc_whse.region_2, 'CA' , loc_whse.region_3 ) ||' '||loc_whse.postal_code || CHR(10)||
        
		  loc_whse.country SHIP_FROM_12
		  ,CASE
    WHEN :pEvent = 'Ship Confirm' THEN NULL
    WHEN :pEvent = 'Pre-Ship Confirm' THEN 'DRAFT'
    ELSE NULL
  END AS wmark,
   fabuv.bu_name                              AS app_bu_name,
   Wda.Delivery_id,
   (
      SELECT organization_code
      FROM inv_org_parameters
      WHERE organization_id = wnd.organization_id
    )                                          AS inventory_organization,
    (
      SELECT organization_code
      FROM inv_org_parameters
      WHERE organization_id = wdd.organization_id
    )                                          AS app_inv_org
FROM doo_headers_all dha
	,doo_lines_all dla
	,doo_fulfill_lines_all dfla
	,egp_system_items_b esib
	,egp_system_items_tl esibtl
	
	--EFF
	--doo_fulfill_lines_eff_b dflet
	,Wsh_delivery_details Wdd
	,Wsh_delivery_assignments Wda
	,Wsh_new_deliveries Wnd
	,hr_all_organization_units_f hou
	,hr_locations_all_f loc_whse
	,fnd_territories_TL terr_whse
	,Cust_Bill_To
	,Cust_Ship_To
,Fun_All_Business_Units_v Fabuv
WHERE 1 = 1
And dha.org_id         = fabuv.bu_id
	AND dha.submitted_flag = 'Y'
	AND dha.header_id = dla.header_id
	AND dla.line_id = dfla.line_id
	-- Item 
	AND dfla.inventory_item_id = esib.inventory_item_id(+)
	AND dfla.inventory_organization_id = esib.organization_id(+)
	AND dfla.inventory_item_id = esibtl.inventory_item_id(+)
	AND dfla.inventory_organization_id = esibtl.organization_id(+)
	--AND dfla.fulfill_line_id = dflet.fulfill_line_id(+)
	AND Wdd.Delivery_detail_id = Wda.Delivery_detail_id(+)
	AND Wda.Delivery_id = Wnd.Delivery_id(+)
	AND Dfla.Fulfill_Line_Id = Wdd.Source_shipment_id
	AND hou.location_id = loc_whse.location_id
	AND wnd.organization_id = hou.organization_id
	AND loc_whse.country = terr_whse.territory_code(+)
	AND decode(loc_whse.country, NULL, userenv('LANG'), terr_whse.LANGUAGE) = userenv('LANG')
	AND esibtl.LANGUAGE (+) = 'US'
	AND Dfla.Ship_To_Party_Id = Cust_Ship_To.Party_Id(+)
	AND Dfla.Ship_To_Party_Site_Id = Cust_Ship_To.Party_Site_Id(+)
	AND Dfla.Bill_To_Site_Use_Id = Cust_Bill_To.Site_Use_Id(+)
	AND dha.order_number = NVL(:p_salesorder_No, dha.order_number)
	/*AND Wnd.Delivery_name IN ( SELECT wn.Delivery_name FROM Wsh_new_deliveries wn,Wsh_delivery_assignments Wda,Wsh_delivery_details Wdd 
	where 1=1
	AND Wdd.Delivery_detail_id = Wda.Delivery_detail_id
	AND Wda.Delivery_id = Wnd.Delivery_id
	AND SOURCE_HEADER_NUMBER = NVL(:p_salesorder_No, dha.order_number)
	)*/
	AND Wnd.Delivery_name = NVL(:p_shipment_No, Wnd.Delivery_name)
	AND wnd.attribute1 = NVL(:p_Load_No, wnd.attribute1)
	--AND dflet.ATTRIBUTE_CHAR3 = NVL(:p_cust_po_no,dflet.ATTRIBUTE_CHAR3)
	
--AND ROWNUM = 1
UNION
SELECT DISTINCT 
	:p_template Line_id
	,esib.item_number Tempel_Item
  ,NULL REQUEST_SHIP_DATE
	,NULL PROMISE_SHIP_DATE
	,Wnd.Delivery_name Shipment_no
	   , TO_CHAR(
      CAST(
        CASE
          WHEN wdd.released_status <> 'C' THEN SYSDATE
          ELSE wnd.actual_ship_date
        END AS TIMESTAMP WITH TIME ZONE
      )
      AT TIME ZONE (
        SELECT hla.timezone_code
        FROM   inv_organization_definitions_v iod
        JOIN   hr_locations_all        hla ON iod.location_id = hla.location_id
        JOIN   xle_entity_profiles     xep ON iod.legal_entity = xep.legal_entity_id
        WHERE  iod.organization_id = wnd.organization_id
      ),
      'DD-MON-YYYY',
      'NLS_DATE_LANGUAGE=AMERICAN'
    ) ship_date 
	--,wnd.freight_terms_code freight_terms_code
	,wnd.ship_method_code ship_method
	,wnd.waybill c_waybill
	,wnd.bill_of_lading_number BOL
	,loc_whse.address_line_1 warehousel_addr1
	,loc_whse.address_line_2 warehouse_addr2
	,loc_whse.address_line_3 warehouse_addr3
	,loc_whse.address_line_4 warehouse_addr4
	,loc_whse.TOWN_OR_CITY,loc_whse.REGION_2,loc_whse.postal_code pos,loc_whse.REGION_1
	,loc_whse.derived_locale || ' ' || loc_whse.postal_code warehouse_city
	,loc_whse.COUNTRY warehouse_country
	,NULL PAYMENTTERM
	,NULL  Salesperson
	--,dha.order_number
	--,wdd.REQUESTED_QUANTITY
	--,wdd.REQUESTED_QUANTITY_UOM
	,Cust_Bill_To.address1 || '' || Cust_Bill_To.address2 || '' || Cust_Bill_To.address3 || '' || Cust_Bill_To.city || '' || Cust_Bill_To.STATE || '' || Cust_Bill_To.postal_code || '' || Cust_Bill_To.country bill_to
	,Cust_Ship_To.address1 || '' || Cust_Ship_To.address2 || '' || Cust_Ship_To.address3 || '' || Cust_Ship_To.city || '' || Cust_Ship_To.STATE || '' || Cust_Ship_To.postal_code || '' || Cust_Ship_To.country ship_to
	,Cust_Bill_To.address1
	,Cust_Bill_To.address2
	,Cust_Bill_To.address3
	,Cust_Bill_To.address4
	,Cust_Bill_To.city
	,Cust_Bill_To.STATE
	,Cust_Bill_To.postal_code
	,Cust_Bill_To.country 
	,Cust_Ship_To.address1 as ship_to_add1
	,Cust_Ship_To.address2 as ship_to_add2
	,Cust_Ship_To.address3 as ship_to_add3
	,Cust_Ship_To.address4 as ship_to_add4
	,Cust_Ship_To.city as ship_to_city
	,Cust_Ship_To.STATE as ship_to_state
	,Cust_Ship_To.postal_code as ship_to_pcode
	,Cust_Ship_To.country as ship_to_country
	,NULL FOB
	--,dflet.ATTRIBUTE_CHAR3 Cust_PO_LN
	,(
		SELECT acct.account_number
		FROM doo_order_addresses ad
			,hz_cust_accounts acct
		WHERE ad.header_id = itoh.header_id--dha.header_id
			AND ad.cust_acct_id = acct.cust_account_id
			AND ad.ADDRESS_USE_TYPE(+) = 'BILL_TO'
			AND ROWNUM = 1
		) Cust_acc
	,NULL ShipMethod1,
		--(SELECT Ship_Method FROM ship_mthd SM WHERE SM.source_order_number = DFLA.source_order_number AND ROWNUM = 1)
		(select a.attribute2 ||' '|| b.carrier_name Carrier
from WSH_NEW_DELIVERIES a, WSH_CARRIERS_V b
where 1=1--a.delivery_id = '36009'
and a.attribute2 = b.attribute2
AND wnd.delivery_id = a.delivery_id
AND rownum = 1
) ShipMethod,
		--Cust_Bill_To.party_name customer_name,
		(SELECT hz.PARTY_NAME FROM hz_parties hz,INV_ORG_PARAMETERS IOP 
			WHERE IOP.PARTY_ID = HZ.PARTY_ID 
			AND iop.organization_id = wnd.organization_id AND ROWNUM = 1)customer_name,
		Cust_Bill_To.party_site_number BILL,
		Cust_Ship_To.party_site_number ship,
		(SELECT 
        hzp.PARTY_NAME              
FROM    fusion.doo_headers_all dh    ,
        fusion.hz_relationships hzr   ,
        fusion.hz_contact_points hzcp ,
        fusion.hz_parties hzp
WHERE   dh.sold_to_party_contact_id = hzr.relationship_id (+)
        AND hzr.directional_flag (+) = 'F'
        AND hzr.subject_id           = hzcp.owner_table_id (+)
        AND hzcp.OWNER_TABLE_ID      = hzp.PARTY_id (+)
        AND
        (
                dh.submitted_flag = 'Y'
                OR dh.status_code = 'DOO_DRAFT'
        )
          AND dh.order_number = wdd.SOURCE_HEADER_NUMBER--dha.order_number
		  AND ROWNUM = 1
		  )CONTACT,
		    (Cust_Ship_To.address4||CHR(10) ||Cust_Ship_To.address1 || (CASE WHEN Cust_Ship_To.address2 IS NOT NULL THEN  CHR(10) ||Cust_Ship_To.address2 END)
					 || (CASE WHEN Cust_Ship_To.address3 IS NOT NULL THEN  CHR(10) ||Cust_Ship_To.address3 END)
					 ||  CHR(10) || Cust_Ship_To.CITY || ','|| Cust_Ship_To.STATE || ' '|| Cust_Ship_To.postal_code  
					 || (CASE WHEN Cust_Ship_To.country IS NOT NULL THEN  CHR(10) || /*( select UPPER(territory_short_name )
						                                                               from FND_TERRITORIES_VL
									                                                  where territory_code = ship_loc.country ) */Cust_Ship_To.country
						    END) 
    
 )SHIP_1,
(  
/*
    CASE WHEN Fabuv.Bu_Name = 'TEMPEL CA BU'  THEN '5045 NORTH SERVICE ROAD' || CHR(10) || 'BURLINGTON, ON L7L 5H6' || CHR(10) || 'CANADA'
         WHEN Fabuv.Bu_Name = 'TEMPEL USA BU' THEN 'AAAAAAAAAAAAAAAAAAAAAAA' || CHR(10) || 'BBBBBBBBBBBBBBBBBBBBBB' || CHR(10) || 'CCCCCC'
    END
*/ select ADDRESS_LINE_1 || CHR(10)  || ADDRESS_LINE_2
                         || TOWN_OR_CITY || ','|| REGION_3 || ' '|| POSTAL_CODE
                         || CHR(10) ||  a.country /*( select UPPER(territory_short_name )
						                   from FND_TERRITORIES_VL
									      where territory_code = a.country
						               ) */ -- 09-MAY-25
     from hr_locations a 
	where location_id = Fabuv.location_id
	AND ROWNUM =1
 ) BU_ADDRESS,
 wnd.attribute1 Load_number,
wdd.SOURCE_HEADER_NUMBER order_number,
wdd.SOURCE_HEADER_id  header_id,
 	      DECODE(loc_whse.address_line_4,NULL,'',loc_whse.address_line_4|| CHR(10) )||
	      DECODE(loc_whse.address_line_1,NULL,'',loc_whse.address_line_1|| CHR(10) )||
		  DECODE(loc_whse.address_line_2,NULL,'',loc_whse.address_line_2|| CHR(10) )||
		  DECODE(loc_whse.address_line_3,NULL,'',loc_whse.address_line_3|| CHR(10) )||
	    --  loc_whse.town_or_city||', '||DECODE(loc_whse.country,'US',loc_whse.region_1||DECODE(loc_whse.region_1,NULL,'',' ')||loc_whse.region_2, 'CA' , loc_whse.region_3 ) ||' '||loc_whse.postal_code || CHR(10)||
          loc_whse.town_or_city||', '||DECODE(loc_whse.country,'US',''||DECODE(loc_whse.region_1,NULL,'')||loc_whse.region_2, 'CA' , loc_whse.region_3 ) ||' '||loc_whse.postal_code || CHR(10)||
        
		  loc_whse.country SHIP_FROM_12
		  ,CASE
    WHEN :pEvent = 'Ship Confirm' THEN NULL
    WHEN :pEvent = 'Pre-Ship Confirm' THEN 'DRAFT'
    ELSE NULL
  END AS wmark,
  fabuv.bu_name                              AS app_bu_name,
  Wda.Delivery_id,
   (
      SELECT organization_code
      FROM inv_org_parameters
      WHERE organization_id = wnd.organization_id
    )                                          AS inventory_organization,
    (
      SELECT organization_code
      FROM inv_org_parameters
      WHERE organization_id = wdd.organization_id
    )                                          AS app_inv_org
FROM --doo_headers_all dha
--	,doo_lines_all dla
	--,doo_fulfill_lines_all dfla
	egp_system_items_b esib
	,egp_system_items_tl esibtl
	
	--EFF
	--doo_fulfill_lines_eff_b dflet
	,Wsh_delivery_details Wdd
	,Wsh_delivery_assignments Wda
	,Wsh_new_deliveries Wnd
	,hr_all_organization_units_f hou
	,hr_locations_all_f loc_whse
	,fnd_territories_TL terr_whse
	,Cust_Bill_To
	,Cust_Ship_To
,Fun_All_Business_Units_v Fabuv
,INV_TRANSFER_ORDER_HEADERS     itoh
	,INV_TRANSFER_ORDER_LINES       itol
	,inv_org_parameters             iop
WHERE 1 = 1
	AND    itol.header_id = itoh.header_id
	AND itoh.header_number = wdd.SOURCE_HEADER_NUMBER
	 AND wdd.source_line_type = ('TRANSFER_ORDER')	
	   AND TO_CHAR(itol.line_number) = wdd.sales_order_line_number
And itoh.REQ_BU_ID         = fabuv.bu_id
	AND iop.customer_account_number = Cust_Ship_To.account_number--added by Transfer order
	AND iop.organization_id         = itol.destination_organization_id--added by Transfer order

	-- Item 
	AND itol.inventory_item_id = esib.inventory_item_id(+)
	AND itol.SOURCE_ORGANIZATION_ID = esib.organization_id(+)
	AND itol.inventory_item_id = esibtl.inventory_item_id(+)
	AND itol.SOURCE_ORGANIZATION_ID = esibtl.organization_id(+)
	--AND dfla.fulfill_line_id = dflet.fulfill_line_id(+)
	AND Wdd.Delivery_detail_id = Wda.Delivery_detail_id(+)
	AND Wda.Delivery_id = Wnd.Delivery_id(+)
	--AND Dfla.Fulfill_Line_Id = Wdd.Source_shipment_id
	AND hou.location_id = loc_whse.location_id
	AND wnd.organization_id = hou.organization_id
	AND loc_whse.country = terr_whse.territory_code(+)
	AND decode(loc_whse.country, NULL, userenv('LANG'), terr_whse.LANGUAGE) = userenv('LANG')
	AND esibtl.LANGUAGE (+) = 'US'
	--AND Dfla.Ship_To_Party_Id = Cust_Ship_To.Party_Id(+)
	--AND Dfla.Ship_To_Party_Site_Id = Cust_Ship_To.Party_Site_Id(+)
	--AND Dfla.Bill_To_Site_Use_Id = Cust_Bill_To.Site_Use_Id(+)
	AND itoh.HEADER_NUMBER = NVL(:p_salesorder_No, itoh.HEADER_NUMBER)
	AND Wnd.Delivery_name = NVL(:p_shipment_No, Wnd.Delivery_name)
	AND wnd.attribute1 = NVL(:p_Load_No, wnd.attribute1)
	--AND dflet.ATTRIBUTE_CHAR3 = NVL(:p_cust_po_no,dflet.ATTRIBUTE_CHAR3)
AND ROWNUM = 1),
/*ref_entities_ranked AS (
  SELECT
    bd.delivery_id,
    -- Updated to new HZ_REF_ENTITIES mapping
    hre.extn_attribute_char013 AS bu,            -- Business Unit
    hre.extn_attribute_char014 AS customer,      -- Customer
    hre.extn_attribute_char010 AS shiptosite,    -- Ship to Site
	hre.extn_attribute_char012 AS inv_org,        -- Inventory Organization
    --hre.extn_attribute_char021 AS item,       -- Item
    hre.extn_attribute_char023 AS no_of_copies,  -- No of Copies
    hre.extn_attribute_char006 AS record_rank    -- Rank
  FROM base_data bd
  JOIN hz_ref_entities hre
    ON hre.attribute_category = 'ShippingTable_c'
   AND ( hre.extn_attribute_char013 IS NULL
      OR UPPER(TRIM(hre.extn_attribute_char013)) = UPPER(TRIM(bd.app_bu_name)) )
	AND ( hre.extn_attribute_char012 IS NULL
      OR UPPER(TRIM(hre.extn_attribute_char012)) = UPPER(TRIM(bd.inventory_organization)))
  AND ( hre.extn_attribute_char014 IS NULL
      OR UPPER(TRIM(hre.extn_attribute_char014)) = UPPER(TRIM(bd.CUSTOMER_NAME)) )
   AND ( hre.extn_attribute_char010 IS NULL
     OR UPPER(TRIM(hre.extn_attribute_char010)) = UPPER(TRIM(bd.SHIP)))
 /*  AND ( hre.extn_attribute_char021 IS NULL
     OR UPPER(TRIM(hre.extn_attribute_char021)) IN(     SELECT  A.item_number 
														  FROM doo_headers_all           dha,
															   doo_lines_all             dla,
															   doo_fulfill_lines_all     dfla,
															   wsh_delivery_assignments  wda,
															   wsh_new_deliveries        wnd,
															   wsh_delivery_details      wdd,
															   egp_system_items_b        A
														  WHERE 1=1
															AND dha.header_id          = dla.header_id
															AND dla.line_id            = dfla.line_id
															AND dfla.fulfill_line_id   = wdd.source_shipment_id
															AND wdd.delivery_detail_id = wda.delivery_detail_id
															AND wda.delivery_id        = wnd.delivery_id
															AND wda.delivery_id        = bd.delivery_id
															AND A.inventory_item_id    = wdd.inventory_item_id)) */
  /*WHERE :pEvent IS NOT NULL  -- Only perform matching if pEvent is populated
	AND HRE.extn_attribute_char011 = 'Y' -- Active
	AND HRE.extn_attribute_char009 IN ('Pack List', 'Tempel Pack List Report') -- Document
	AND HRE.extn_attribute_char020 = :pEvent  -- Event
),
dedup_entities AS (
  SELECT r.*
  FROM ref_entities_ranked r
  WHERE NOT EXISTS (
    SELECT 1
    FROM ref_entities_ranked h
    WHERE h.delivery_id   = r.delivery_id
      AND h.record_rank < r.record_rank
      AND (r.bu IS NULL       OR h.bu       = r.bu)
      AND (r.customer IS NULL OR h.customer = r.customer)
      AND (r.inv_org IS NULL  OR h.inv_org  = r.inv_org)
	  AND (r.shiptosite IS NULL  OR h.shiptosite  = r.shiptosite)
     -- AND (r.item IS NULL     OR h.item     = r.item)
  )
  )
  ,
final_data AS (
  -- When :pEvent is NULL, return all base_data records with defaults
  SELECT
    bd.*,
    '1' AS no_of_copies,
    '1' AS record_rank,
    '1' AS match_rank,
    1 AS copy_no
  FROM base_data bd
  WHERE :pEvent IS NULL
  UNION ALL
  -- When :pEvent is populated, only return records that match reference entities  
  SELECT
    bd.*,
    NVL(d.no_of_copies, '1') AS no_of_copies,
    NVL(d.record_rank,  '1') AS record_rank,
    NVL(d.record_rank,  '1') AS match_rank,
    1                        AS copy_no
  FROM base_data bd
  INNER JOIN dedup_entities d
    ON bd.delivery_id = d.delivery_id
	  WHERE :pEvent IS NOT NULL
)*/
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
   /*  LEFT JOIN (
      SELECT DISTINCT 
        b.inventory_item_id,
        b.organization_id,
        et.CATEGORY_NAME
      FROM egp_item_categories a
      JOIN egp_system_items_b b ON a.inventory_item_id = b.inventory_item_id
        AND a.organization_id = b.organization_id
      JOIN egp_categories_b d ON a.category_id = d.category_id
      JOIN egp_category_sets_b e ON e.category_set_id = a.category_set_id
      JOIN egp_categories_tl et ON et.CATEGORY_ID = d.CATEGORY_ID
      WHERE e.CATALOG_CODE = 'Product Family' AND et.LANGUAGE = 'US'
    ) et ON wdd.inventory_item_id = et.inventory_item_id */
),

all_matching_configs AS (
    SELECT 
      sc.*,
      hre.extn_attribute_char023 AS no_of_copies,      -- No of Copies
      hre.extn_attribute_char006 AS record_rank,       -- Rank
      hre.extn_attribute_char021 AS config_item_number, -- Item
	  hre.EXTN_ATTRIBUTE_CHAR008 as line_ids,           -- Item Catalog (repurposed)
     -- hre.extn_attribute_char020 AS config_item_catalog,
      
      
      (CASE WHEN hre.extn_attribute_char013 IS NOT NULL THEN 1 ELSE 0 END +
       CASE WHEN hre.extn_attribute_char014 IS NOT NULL THEN 1 ELSE 0 END +
	   CASE WHEN hre.extn_attribute_char012 IS NOT NULL THEN 1 ELSE 0 END +
       CASE WHEN hre.extn_attribute_char010 IS NOT NULL THEN 1 ELSE 0 END +
       CASE WHEN hre.extn_attribute_char021 IS NOT NULL THEN 1 ELSE 0 END) AS match_specificity
	   
      
    FROM shipment_configs sc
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
      --AND ((hre.extn_attribute_char010 IS NULL OR UPPER(TRIM(hre.extn_attribute_char010)) = UPPER(TRIM(sc.item_number)))
        --  AND (hre.extn_attribute_char020 IS NULL OR UPPER(TRIM(hre.extn_attribute_char020)) = UPPER(TRIM(sc.product_catalog))))
    WHERE :pEvent IS NOT NULL
),

best_config_per_item AS (
    SELECT 
      delivery_id,
      item_number,
	  line_ids,
      no_of_copies,
      record_rank,
      ROW_NUMBER() OVER (
        PARTITION BY delivery_id, item_number
        ORDER BY TO_NUMBER(record_rank), match_specificity DESC
      ) as rn
    FROM all_matching_configs
),
catalog_config_resolver AS ( 
  SELECT 
    delivery_id,
    item_number,
	line_ids,
    no_of_copies,
    record_rank
  FROM best_config_per_item 
  WHERE rn = 1
),

-- best_config_per_delivery AS (
--     SELECT 
--       delivery_id,
--       no_of_copies,
-- 	  config_item_number,
--       record_rank,
--       ROW_NUMBER() OVER (
--         PARTITION BY delivery_id 
--         ORDER BY TO_NUMBER(record_rank), match_specificity DESC
--       ) as rn
--     FROM all_matching_configs
-- ),

-- shared_config_resolver AS ( 
--   SELECT 
--     delivery_id,
--     no_of_copies,
--     config_item_number,
--     record_rank
--   FROM best_config_per_delivery 
--   WHERE rn = 1
-- ),
final_data AS (
  -- When :pEvent is NULL, return all base_data records with defaults
  SELECT
    bd.*,
     '1' AS no_of_copies,
     '1' AS record_rank,
     '1' AS match_rank,
     1 AS copy_no,
	 null as line_ids
  FROM base_data bd
  WHERE :pEvent IS NULL

  UNION ALL

  -- When :pEvent is populated, join with shared config
  SELECT
    bd.*,
     NVL(sc.no_of_copies, '1') AS no_of_copies,
     NVL(sc.record_rank, '1') AS record_rank,
     NVL(sc.record_rank, '1') AS match_rank,
     1 AS copy_no,
	 sc.line_ids
  FROM base_data bd
   INNER JOIN catalog_config_resolver sc
     ON bd.delivery_id = sc.delivery_id
 	   AND bd.Tempel_Item = sc.item_number
  WHERE :pEvent IS NOT NULL
)
SELECT DISTINCT
  fd.delivery_id  ,
LISTAGG(fd.Tempel_Item, ', ') WITHIN GROUP (ORDER BY fd.Tempel_Item) AS item_numbers,
fd.no_of_copies  AS no_of_copies,
fd.record_rank  AS record_rank,
min(fd.match_rank)  AS match_rank,
Nvl(min(fd.line_id),min(fd.Line_ids))AS Line_id,
min(fd.REQUEST_SHIP_DATE ) AS REQUEST_SHIP_DATE,
min(fd.SHIPMENT_NO ) AS SHIPMENT_NO,
min(fd.SHIP_DATE ) AS SHIP_DATE,
min(fd.SHIP_METHOD ) AS SHIP_METHOD,
min(fd.BOL ) AS BOL,
min(fd.WAREHOUSEL_ADDR1)  AS WAREHOUSEL_ADDR1,
min(fd.WAREHOUSE_ADDR2 )  AS WAREHOUSE_ADDR2,
min(fd.TOWN_OR_CITY)   AS TOWN_OR_CITY,
min(fd.REGION_2 ) AS REGION_2,
min(fd.POS )  AS POS,
min(fd.REGION_1)   AS REGION_1,
min(fd.WAREHOUSE_CITY )  AS WAREHOUSE_CITY,
min(fd.WAREHOUSE_COUNTRY)   AS WAREHOUSE_COUNTRY,
min(fd.PAYMENTTERM )  AS PAYMENTTERM,
min(fd.BILL_TO )  AS BILL_TO,
min(fd.SHIP_TO )  AS SHIP_TO,
min(fd.ADDRESS1 ) AS ADDRESS1,
min(fd.ADDRESS4  ) AS ADDRESS4,
min(fd.CITY  ) AS CITY,
min(fd.POSTAL_CODE )  AS POSTAL_CODE,
min(fd.COUNTRY )  AS COUNTRY,
min(fd.SHIP_TO_ADD1 )  AS SHIP_TO_ADD1,
min(fd.SHIP_TO_ADD4 )  AS SHIP_TO_ADD4,
min(fd.SHIP_TO_CITY )  AS SHIP_TO_CITY,
min(fd.SHIP_TO_PCODE )  AS SHIP_TO_PCODE,
min(fd.SHIP_TO_COUNTRY )  AS SHIP_TO_COUNTRY,
min(fd.CUST_ACC )  AS CUST_ACC,
min(fd.SHIPMETHOD1 )  AS SHIPMETHOD1,
min(fd.SHIPMETHOD )  AS SHIPMETHOD,
min(fd.CUSTOMER_NAME ) AS CUSTOMER_NAME,
min(fd.BILL )  AS BILL,
min(fd.SHIP )  AS SHIP,
min(fd.CONTACT )  AS CONTACT,
min(fd.SHIP_1  ) AS SHIP_1,
min(fd.BU_ADDRESS )  AS BU_ADDRESS,
min(fd.ORDER_NUMBER )  AS ORDER_NUMBER,
min(fd.SHIP_FROM_12 )  AS SHIP_FROM_12,
--fd.app_customer  AS app_customer,
min(fd.inventory_organization ) AS inventory_organization,
min(fd.load_number ) AS load_number,
min(fd.copy_no ) AS copy_no,
'1' AS G1_KEY   ,
  CASE
    WHEN :pEvent = 'Ship Confirm' THEN NULL
    WHEN :pEvent = 'Pre-Ship Confirm' THEN 'DRAFT'
    ELSE NULL
  END AS WATERMARK
FROM final_data fd
WHERE
1=1
--AND ('All' = NVL(:p_ship_from_organization,'All') OR  fd.inventory_organization IN (:p_ship_from_organization))
AND ('All' = NVL(:p_load_no,'All')  OR  fd.load_number  IN(:p_load_no))
AND ('All' = NVL(:p_shipment_No,'All')  OR  fd.shipment_no IN(:p_shipment_No))
AND ('All' = NVL(:p_salesorder_No,'All')  OR fd.ORDER_NUMBER IN(:p_salesorder_No))
--AND (:p_ship_from_organization  IS NULL OR fd.inventory_organization = :p_ship_from_organization)
--AND (:p_load_number IS NULL OR fd.load_number  = :p_load_number)
--AND (:p_shipment_number IS NULL OR fd.shipment_no  = (:p_shipment_number))
--AND (:p_order_number   IS NULL OR fd.order_num  = :p_order_number)
--AND (:p_customer_po_number  IS NULL OR fd.cust_po_num    = :p_customer_po_number)
--AND ((fd.dup_so_uom_cnt = 0 AND :p_customer_po_number IS NULL) OR (fd.dup_so_uom_cnt != 0 AND (:p_customer_po_number  IS NULL OR fd.cust_po_num  = :p_customer_po_number)))
--AND ((fd.dup_so_uom_cnt = 0 AND :p_customer_po_number IS NULL) OR (fd.dup_so_uom_cnt != 0 AND fd.cust_po_num  = :p_customer_po_number))
GROUP BY 
  fd.delivery_id,
  fd.record_rank,
  fd.no_of_copies
ORDER BY
  TO_NUMBER(fd.record_rank),
  TO_NUMBER(fd.no_of_copies),
  fd.delivery_id
