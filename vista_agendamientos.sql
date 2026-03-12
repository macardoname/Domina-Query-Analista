WITH  telefono AS (

            SELECT *
              FROM (SELECT TEL.fuente,
                           TEL.fuente_id_envio id_envio,
                           TEL.label,
                           LAST_VALUE (TEL.telefono) OVER (partition BY TEL.fuente, TEL.fuente_id_envio, TEL.id_envio, TEL.label order by TEL.fecha_creacion, TEL.fuente_id_telefono rows between unbounded preceding and unbounded following) telefono
                      FROM domina.fact_envios_telefonos TEL 
                     WHERE label IN ('CELULAR TITULAR')
                   QUALIFY row_number() OVER(partition by TEL.fuente, TEL.fuente_id_envio, TEL.id_envio, TEL.label order by TEL.fecha_creacion, TEL.fuente_id_telefono) = 1)
            PIVOT (MAX(telefono) FOR label IN ('CELULAR TITULAR' AS telefono)))
          
    ,distribucion AS ( 
               
            SELECT TRA.fuente, 
                   TRA.id_envio,
                   last_value(TRA.id_estado_cliente) over(partition by TRA.fuente, TRA.id_envio order by TRA.fecha_tracking rows between unbounded preceding and unbounded following) id_estado_distribucion,
                   last_value(TRA.fecha_tracking) over(partition by TRA.fuente, TRA.id_envio order by TRA.fecha_tracking rows between unbounded preceding and unbounded following) ul_fecha
              FROM reportes.star_tracking TRA
             INNER JOIN  domina.dim_estado EST ON TRA.id_estado = EST.id_estado
             WHERE EST.fuente_modulo = 'SOPORTE' 
               AND TRA.fuente = 'POLARIX'
           QUALIFY row_number() OVER(partition by TRA.fuente, TRA.id_envio order by TRA.fecha_tracking) = 1)
          
	,estado_distribucion AS ( 
          
          SELECT TRA.fuente, 
                 TRA.id_envio,
                 last_value(TRA.id_estado_cliente) over(partition by TRA.fuente, TRA.id_envio order by TRA.fecha_tracking rows between unbounded preceding and unbounded following) id_ultimo_estado_distribucion,
                 last_value(TRA.fecha_tracking) over(partition by TRA.fuente, TRA.id_envio order by TRA.fecha_tracking rows between unbounded preceding and unbounded following) fecha_registro
            FROM reportes.star_tracking TRA
           INNER JOIN  domina.dim_estado EST ON TRA.id_estado = EST.id_estado
           WHERE TRA.fuente = 'POLARIX' 
             AND EST.estado in ('EN CIUDAD DESTINO',
                                'COMPROBADO',
                                'ASIG. A COURRIER ALIADO',
                                'ASIG. A CIUDAD DESTINO',
                                'ASIG. A SEDE DESTINO',
                                'EN SEDE DESTINO')
         QUALIFY row_number() OVER(partition by TRA.fuente, TRA.id_envio order by TRA.fecha_tracking DESC) = 1)
     
     ,estado_agenda AS ( 
          
          SELECT TRA.fuente, 
                 TRA.id_envio,
                 last_value(TRA.fecha_tracking) over(partition by TRA.fuente, TRA.id_envio order by TRA.fecha_tracking rows between unbounded preceding and unbounded following) fecha_agenda,
                 last_value(TRA.id_usuario) over(partition by TRA.fuente, TRA.id_envio order by TRA.fecha_tracking rows between unbounded preceding and unbounded following) id_usuario_agenda
            FROM reportes.star_tracking TRA
           INNER JOIN  domina.dim_estado EST ON TRA.id_estado = EST.id_estado
           WHERE TRA.fuente = 'POLARIX' 
             AND EST.estado in ('AGENDADO SIN CITA',
                                'PROGRAMADO EN FRIO',
                                'AGENDADO',
                                'AGENDADO URGENTE',
                                'AGENDADO CENTRO DE CORRESPONDENCIA',
                                'AGENDADO WHATSAPP',
                                'AGENDADO SUCURSAL')
           QUALIFY row_number() OVER(partition by TRA.fuente, TRA.id_envio order by TRA.fecha_tracking DESC) = 1)
     
     ,estado_traslado AS ( 
          
          SELECT TRA.fuente, 
                 TRA.id_envio,
                 last_value(TRA.fecha_tracking) over(partition by TRA.fuente, TRA.id_envio order by TRA.fecha_tracking rows between unbounded preceding and unbounded following) fecha_primer_traslado,
                 last_value(USU.id_ciudad) over(partition by TRA.fuente, TRA.id_envio order by TRA.fecha_tracking rows between unbounded preceding and unbounded following) id_ciudad_traslado_soporte
            FROM reportes.star_tracking TRA
           INNER JOIN  domina.dim_estado EST ON TRA.id_estado = EST.id_estado
            LEFT JOIN  domina.dim_mensajero USU ON TRA.id_usuario = USU.id_mensajero
           WHERE TRA.fuente = 'POLARIX' 
             AND EST.estado in ('ASIG. A COURRIER ALIADO',
                                'ASIG. A CIUDAD DESTINO',
                                'ASIG. A SEDE DESTINO')
           QUALIFY row_number() OVER(partition by TRA.fuente, TRA.id_envio order by TRA.fecha_tracking DESC) = 1)

     ,ubicacion AS (
   
            SELECT fuente,
                   fuente_id_envio AS id_envio,
                   last_value(validacion_geo) over(partition by fuente, fuente_id_envio order by fuente_id_direccion rows between unbounded preceding and unbounded following) validaagrega,
                   last_value(validacion_placa_geo) over(partition by fuente, fuente_id_envio order by fuente_id_direccion rows between unbounded preceding and unbounded following) validaplaca,
                   last_value(nivel_socioeconomico) over(partition by fuente, fuente_id_envio order by fuente_id_direccion rows between unbounded preceding and unbounded following) nivsocio,
                   last_value(barrio) over(partition by fuente, fuente_id_envio order by fuente_id_direccion rows between unbounded preceding and unbounded following) barrio,
                   last_value(localidad_geo) over(partition by fuente, fuente_id_envio order by fuente_id_direccion rows between unbounded preceding and unbounded following) localidad,
                   last_value(zona_postal) over(partition by fuente, fuente_id_envio order by fuente_id_direccion rows between unbounded preceding and unbounded following) zona_postal, 
                   last_value(direccion_geo) over(partition by fuente, fuente_id_envio order by fuente_id_direccion rows between unbounded preceding and unbounded following) direccion_geo,
                   last_value(longitud) over(partition by fuente, fuente_id_envio order by fuente_id_direccion rows between unbounded preceding and unbounded following) coordenada_x,
                   last_value(latitud) over(partition by fuente, fuente_id_envio order by fuente_id_direccion rows between unbounded preceding and unbounded following) coordenada_y,
                   last_value(zona_postal) over(partition by fuente, fuente_id_envio order by fuente_id_direccion rows between unbounded preceding and unbounded following) zonapostal,
                   last_value(zona_1) over(partition by fuente, fuente_id_envio order by fuente_id_direccion rows between unbounded preceding and unbounded following) zona_1,
                   last_value(proveedor_geo) over(partition by fuente, fuente_id_envio order by fuente_id_direccion rows between unbounded preceding and unbounded following) proveedor_geo
              FROM domina.fact_envios_destino
             WHERE fuente = 'POLARIX'
           QUALIFY row_number() OVER(partition by fuente, fuente_id_envio order by fuente_id_direccion) = 1)

     ,complemento AS (

          SELECT *
            FROM (SELECT fuente,
                         fuente_id_envio AS id_envio,
                         parametro,
                         valor_parametro
                    FROM domina.fact_complementos
                   WHERE registro_borrado = 'N'
                     AND fuente = 'POLARIX'
                     AND parametro IN ('CLIENTE NAME',
                                       'GUIAS COMP|FECHA CITA DOMINA',
                                       'DOCUMENTOS A RECOLECTAR',
                                       'DOCUMENTOS A DILIGENCIAR',
                                       'TIPO ARCHIVO',
                                       'REQUIERE PAGARE',
                                       'TIPO EMISION',
                                       'TIPO TARJETA',
                                       'TIPO DE ENTREGA',
                                       'PROCESO',
                                       'SEGMENTO DEL CLIENTE',
                                       'ACTIVIDAD ECONOMICA',
                                       'SEGUROS',
                                       'PRODUCTOS',
                                       'TIPO PRODUCTO',
                                       'TOTAL CAMPANA',
                                       'PAGARE PNA',
                                       'TIPO CLIENTE',
                                       'COD'))
          PIVOT (MAX(valor_parametro) FOR parametro IN ('CLIENTE NAME' AS cliente_name,
                                                        'GUIAS COMP|FECHA CITA DOMINA' AS fecha_cita_domina,
                                                        'DOCUMENTOS A RECOLECTAR' AS documento_recolectar,
                                                        'DOCUMENTOS A DILIGENCIAR' AS documento_diligenciar,
                                                        'TIPO ARCHIVO' AS tipoarchivo,
                                                        'REQUIERE PAGARE' AS req_pagare,
                                                        'TIPO EMISION' AS tipoemision,
                                                        'TIPO TARJETA' AS tipotarjeta,
                                                        'TIPO DE ENTREGA' AS tipo_entrega,
                                                        'SEGMENTO DEL CLIENTE' AS segmento ,
                                                        'ACTIVIDAD ECONOMICA' AS actividadeconomica,
                                                        'SEGUROS' AS productocredito,
                                                        'PRODUCTOS' AS tipo_tarjeta,
                                                        'TIPO PRODUCTO' AS tipo_prod,
                                                        'TOTAL CAMPANA' AS tipo_campana,
                                                        'PAGARE PNA' AS pagare_pna,
                                                        'TIPO CLIENTE' AS tip_client,
                                                        'COD' AS cod_proceso)))
     
     ,inventario AS (

          SELECT fuente,
                 fuente_id_envio AS id_envio,
                 last_value(id_usuario) over(partition by fuente, fuente_id_envio order by fuente_id_envio_inventario rows between unbounded preceding and unbounded following) id_usuario_entrada
            FROM domina.fact_envios_inventario
          WHERE fuente = 'POLARIX'
            AND descripcion = 'In'
        QUALIFY row_number() OVER(partition by fuente, fuente_id_envio order by fuente_id_envio_inventario) = 1)
     
     ,lotes AS (

          SELECT EL.fuente,
                 EL.fuente_id_envio AS id_envio,
                 last_value(EL.fuente_id_lote) over(partition by EL.fuente, EL.fuente_id_envio order by EL.fuente_id_envio_lote rows between unbounded preceding and unbounded following) idlote,
                 last_value(EL.activo) over(partition by EL.fuente, EL.fuente_id_envio order by EL.fuente_id_envio_lote rows between unbounded preceding and unbounded following) activo,
                 CASE WHEN EL.descripcion = 'Out' THEN  EL.codigo_lote||'-0' ELSE EL.posicion END AS posicion,
                 EL.codigo_lote,
                 BO.id_ciudad id_ciudad_inventario,
                 EL.nivel,
                 BO.fuente_id_bodega AS idbodega,
                 ES.estante,
                 EL.posicion posicion_new,
                 NULL posicion_order,
                 EL.codigo_lote codigo_lote_new
            FROM domina.fact_envios_lotes EL
           INNER JOIN domina.dim_estante ES ON EL.id_estante = ES.id_estante AND EL.fuente = ES.fuente
           INNER JOIN domina.dim_bodega BO  ON ES.id_bodega = BO.id_bodega
           WHERE EL.fuente = 'POLARIX'
             AND EL.registro_borrado = 'N'
        QUALIFY row_number() OVER(partition by EL.fuente, EL.fuente_id_envio order by EL.fuente_id_envio_lote DESC) = 1)
     
     ,salida_sede AS (

          SELECT tra.fuente,
                 tra.id_envio,
                 MAN.subsede_origen,
                 MAN.subsede_destino
            FROM reportes.star_tracking TRA
           INNER JOIN domina.fact_manifiestos MAN
              ON TRA.fuente_id_proceso = MAN.fuente_id_soporte AND TRA.fuente = MAN.fuente AND TRA.id_envio = MAN.fuente_id_envio
           WHERE TRA.fuente = 'POLARIX'
             AND MAN.fuente = 'POLARIX'
             AND MAN.tipo_manifiesto = 'SALIDA SEDE'
         QUALIFY row_number() OVER(partition by TRA.fuente, TRA.id_envio order by TRA.fecha_tracking DESC) = 1)
     
 , citas AS (

    	SELECT TRA.fuente,
    		   TRA.id_envio,
    		   TRA.fecha_cita, 
    		   TRA.hora_cita,
    		   TRA.fecha_tracking AS fecha_agenda
    	  FROM reportes.star_tracking TRA
    	 WHERE TRA.fuente = 'POLARIX'
      	   AND TRA.registro_borrado = 'N'
      	   AND TRA.fecha_cita IS NOT NULL
       QUALIFY ROW_NUMBER() OVER (  PARTITION BY TRA.fuente, TRA.id_envio, TRA.fecha_cita ORDER BY TRA.fecha_tracking DESC ) = 1)

 , asignacion AS (

    	SELECT id_envio,
    		   fecha_cita,
    		   fecha_asignacion,
    		   estado_asignado,
    		   id_usuario,
    		   id_sede_registro
	    FROM (
	        SELECT
	            c.id_envio,
	            c.fecha_cita,
	            st.fecha_tracking AS fecha_asignacion,
	            ec.estado AS estado_asignado,
	            st.id_usuario,
	            st.id_ultima_sede_registro AS id_sede_registro,

            ROW_NUMBER() OVER ( PARTITION BY c.id_envio, c.fecha_cita  ORDER BY st.fecha_tracking) AS rn
        FROM citas c
        JOIN reportes.star_tracking st
          ON st.id_envio = c.id_envio
         AND st.fecha_tracking > c.fecha_agenda
         AND st.fuente = 'POLARIX'
        JOIN domina.dim_estado_cliente ec
          ON ec.id_estado_cliente = st.id_estado_cliente
         AND ec.homologado IN ( 'ASIGNADO A ZONA',
         						'COURIER',
         						'ASIGNADO ENVIO AL EXTERIOR') 
         						) WHERE rn = 1)

,  reagenda AS (

		SELECT id_envio,
			   fecha_cita,
			   fecha_tracking AS fecha_reagenda,
			   estado AS estado_reagendado
	    FROM (
	        SELECT
	            c.id_envio,
	            c.fecha_cita,
	            st.fecha_tracking,
	            ec.estado,
	            ROW_NUMBER() OVER ( PARTITION BY c.id_envio, c.fecha_cita  ORDER BY st.fecha_tracking ) AS rn
	        FROM citas c
	        JOIN reportes.star_tracking st
	          ON st.id_envio = c.id_envio
	         AND st.fecha_tracking < c.fecha_agenda
	         AND st.fuente = 'POLARIX'
	        JOIN domina.dim_estado_cliente ec
	          ON ec.id_estado_cliente = st.id_estado_cliente
	         AND ec.estado = 'REAGENDAR'  )  WHERE rn = 1)

,estado_registro AS (

    SELECT
        id_envio,
        fecha_cita,
        fecha_registro_estado,
        estado_registro,
        id_usuario_registro
    FROM (
        SELECT
            c.id_envio,
            c.fecha_cita,
            tra.fecha_tracking AS fecha_registro_estado,
            est.estado AS estado_registro,
            tra.id_usuario AS id_usuario_registro,
            ROW_NUMBER() OVER ( PARTITION BY c.id_envio, c.fecha_cita ORDER BY tra.fecha_tracking DESC ) AS rn
        FROM citas c
        JOIN reportes.star_tracking tra
          ON tra.id_envio = c.id_envio
         AND tra.fecha_tracking < c.fecha_agenda
         AND tra.fuente = 'POLARIX'
        JOIN domina.dim_estado_cliente est
          ON tra.id_estado_cliente = est.id_estado_cliente
         AND ( est.homologado = 'COURIER'
    	  OR est.estado IN ( 'EN CIUDAD DESTINO',
    	  					 'EN SEDE DESTINO-ENTREGAS ESPECIALES',
    	  					 'EN SEDE DESTINO-PAQUETEO',
    	  					 'COMPROBADO',
    	  					 'ASIG. A CIUDAD DESTINO'))  ) WHERE rn = 1)

     /*Para todos los datos de dirreción, se debe traer el direccion id del tracking y aplicar la logica del reporte*/
     SELECT ENV.fuente,
            ENV.id_envio,
            ENV.cuenta AS idguia2,
            ENV.id_destinatario AS dest2,
            ENV.destinatario AS dest1,
            CASE WHEN ENV.ultima_homologacion_asignacion = 'ASIGNADO ENVIO AL EXTERIOR' THEN COALESCE(ENV.direccion_guia,ENV.direccion_actual) ELSE ENV.direccion_actual END AS direccion,
            ORD.fuente_id_orden as idorden,
            ENV.id_cliente_fuente AS idcliente,
            DIS.id_ultimo_estado_distribucion,
            NULL AS usuarios_estado,              ------------- pendiente calcular
            TEL.telefono,
            LOT.posicion,
            LOT.codigo_lote,
            LOT.id_ciudad_inventario,   
            LOT.nivel,
            LOT.idbodega,   
            LOT.estante,                   
            AGE.fecha_agenda,
            AGE.id_usuario_agenda,
            NULL  AS direstandar,                 ------------- direccion - datosgeo->>'direcciongeo'
            UBI.validaagrega,
            UBI.validaplaca,
            UBI.nivsocio,
            NULL  AS datos_geo_barrio,            ------------- direccion - datosgeo->>'barrio'
            UBI.localidad,
            UBI.zona_postal, 
            NULL  AS datos_geo_zona_1,            ------------- direccion - datosgeo->>'zona1'
            NULL  AS datos_geo_coordenada_x,      ------------- direccion - datosgeo->>'coordenada_y'
            NULL  AS datos_geo_proveedor,         ------------- direccion - datosgeo->> proveedor_geo
            DIS.fecha_registro::DATE AS fecha_registro,
            INV.id_usuario_entrada,
            CASE WHEN AGE.fecha_agenda IS NOT NULL AND AGE.fecha_agenda < TRE.fecha_primer_traslado  THEN TRE.fecha_primer_traslado ELSE NULL END fecha_primer_traslado,
            NULL AS id_ciudad_traslado,           ------------- Traer Ciudad Origen de la tabla Soporte  
            CASE WHEN AGE.fecha_agenda IS NOT NULL AND AGE.fecha_agenda < TRE.fecha_primer_traslado  THEN TRE.id_ciudad_traslado_soporte ELSE NULL END id_ciudad_traslado_soporte,
            COM.cliente_name,
            CASE WHEN cambios_direccion >= 1 THEN 'SI' ELSE 'NO' END AS actualiza_direccion,
            NULL AS funcionario,                  ------------- Traer el campo Funcionario de la tabla Terceros
            NULL AS mensajero_virtual,            ------------- Traer los complementos (fecha_mensajero_virtual y mensajero_virtual) de la tabla guias_comp
            COM.fecha_cita_domina,
            NULL AS fecha_gestion_cita,           ------------- Traer los complementos (fecha_gestion_cita_domina y fecha_gestion_cita) de la tabla guias_comp
            ENV.id_producto,
            ENV.id_cliente,
            ENV.id_ciudad_destino_guia AS id_ciudad_destino,
            c.fecha_cita::date AS fecha_cita,
            c.hora_cita,
            c.fecha_agenda::date AS fecha_agenda,
            TRIM(SPLIT_PART(c.hora_cita,'-',1)) hora_cita_inicial,
            TRIM(SPLIT_PART(c.hora_cita,'-',2)) hora_cita_final,
            DATE(a.fecha_asignacion) AS fecha_asignacion,                      --- Nueva columna
		    COALESCE(a.estado_asignado,'SIN ASIGNAR') AS estado_asignado,      --- Nueva columna
		    CASE 
		    	WHEN c.hora_cita = '06:00 - 07:00' AND direccion LIKE 'Sucursal,%' THEN 'AGENDADO SUCURSAL'
		        WHEN c.hora_cita = '06:00 - 07:00' THEN 'PROGRAMACION EN FRIO'
		        WHEN c.hora_cita IN ('07:00 - 17:00', '08:00 - 10:00', '08:00 - 12:00', '08:00 - 17:00',
		                              '10:00 - 12:00', '13:00 - 15:00', '13:00 - 17:00', '15:00 - 17:00') 
		            THEN 'AGENDADO'
		        ELSE 'OTRO'
		    END AS tipo_agenda,                             --- Nueva columna
		    CASE
		    	WHEN DATE(c.fecha_cita) = DATE(a.fecha_asignacion) THEN 'SI'
		    	ELSE 'NO'
		    END AS salida_zona,
		    DATE(ra.fecha_reagenda) AS fecha_reagenda,
    		ra.estado_reagendado,
		    CASE
		    	WHEN DATE(c.fecha_cita) <> DATE(a.fecha_asignacion) AND ra.fecha_reagenda IS NOT NULL THEN 'REAGENDADO'
		    	WHEN DATE(c.fecha_cita) <> DATE(a.fecha_asignacion) AND ra.fecha_reagenda IS NULL THEN 'SIN GESTION'
		    	WHEN DATE(c.fecha_cita) = DATE(a.fecha_asignacion) THEN 'EN ZONA'
		    END AS gestion_reagenda, 
		    a.id_usuario AS id_usuario_registro,          --- Nueva columna
		    a.id_sede_registro,             				--- Nueva columna
		    dc.id_sede AS id_sede_destino,
		    CASE
		    	WHEN dc.id_sede <> a.id_sede_registro 
		    		AND DATE(c.fecha_cita) <> DATE(a.fecha_asignacion)
		    		AND REG.estado_registro  IN (
		    			'EN CIUDAD DESTINO',
		    			'EN SEDE DESTINO-ENTREGAS ESPECIALES',
		    			'EN SEDE DESTINO-PAQUETEO','COMPROBADO')
		    		THEN 'SIN RETORNO'
		    	WHEN REG.estado_registro  IN (
		    			'EN CIUDAD DESTINO',
		    			'EN SEDE DESTINO-ENTREGAS ESPECIALES',
		    			'EN SEDE DESTINO-PAQUETEO','COMPROBADO')
		    		THEN 'EN SEDE DESTINO'
		    	WHEN REG.estado_registro  = 'ASIG. A CIUDAD DESTINO' 
		    		THEN 'EN TRASLADO'
		    	WHEN REG.estado_registro = 'COURIER' 
		    		THEN 'COURIER'
		    	WHEN REG.estado_registro IS NULL 
		    		THEN 'SIN COMPROBACION'
		    END AS valida_registro,
            REG.fecha_registro_estado::date fecha_registro_estado ,               	-------- Nueva Columna
			REG.estado_registro,     		        								-------- Nueva Columna
			REG.id_usuario_registro,             	 								-------- Nueva Columna
            ENV.id_ultimo_estado_gestion,
            COM.documento_recolectar,
            COM.documento_diligenciar,
            COM.tipoarchivo,
            COM.req_pagare,
            COM.tipoemision,
            COM.tipotarjeta,
            COM.tipo_entrega,
            COM.segmento ,
            COM.actividadeconomica,
            COM.productocredito,
            COM.tipo_tarjeta,
            COM.tipo_prod,
            COM.tipo_campana,
            COM.pagare_pna,
            CASE WHEN CLI.cliente = 'BANCOLOMBIA' THEN COM.tip_client ELSE NULL END tip_client,
            NULL AS tipoproceso,                ------------- TIPO PROCESO ??????? (tabla tipoproceso)
            UBI.direccion_geo,
            UBI.coordenada_x,
            UBI.coordenada_y,
            UBI.zonapostal,
            UBI.zona_1,
            NULL AS zona_2,                     ------------- Traer de Direcciones
            NULL AS zona_3,                     ------------- Traer de Direcciones
            UBI.proveedor_geo,
            UBI.barrio,
            ENV.estado_geo,
            NULL AS estgeo,                     ------------- direccion - datosgeo->>'estadogeo'
            NULL AS descgeo,                    ------------- direccion - datosgeo->>'estadogeo'
            NULL AS calfgeo,                    ------------- direccion - datosgeo->>'estadogeo'
            NULL AS homogeo,                    ------------- direccion - datosgeo->>'estadogeo'
            CG.estado estado_geo_actual,
            CG.descripcion descripcion_geo_actual,
            CG.calificacion calificacion_geo_actual,
            CG.homologacion homoestado,
            LOT.activo,
            LOT.idlote,
            NULL AS cliente_guia_principal,     ------------- guias_papeleriarecuperacion
            NULL AS observacion_jsondoc,        ------------- guias_papeleriarecuperacion
            NULL AS fecha_entrega_jsondoc,      ------------- guias_papeleriarecuperacion
            NULL AS fecha_ingreso_jsondoc,      ------------- guias_papeleriarecuperacion
            NULL AS novedad_jsondoc,            ------------- guias_papeleriarecuperacion
            NULL AS doc_pap_recuperacion_jsondoc,   --------- guias_papeleriarecuperacion
            COM.cod_proceso,
            SSE.subsede_origen AS unidad_negocio_origen,
            SSE.subsede_destino AS unidad_negocio_destino,
            LOT.posicion_new,    
            LOT.posicion_order,             
            LOT.codigo_lote_new,            
            NULL AS gestion,                    ------------- Calcular Tracking
            NULL AS idmot,                      ------------- Calcular Tracking
            NULL AS motivo_reagenda,            ------------- Calcular Tracking
            NULL AS documentodiligencia,        ------------- documentos_colpatria
            NULL AS documentorecolectar,        ------------- documentos_colpatria
            NULL AS tipo_proceso,               ------------- TIPO PROCESO ??????? (tablas tipo_entrega_producto tipos_procesos_entregas tipo_entrega)
            ENV.ultima_fecha_gestion AS fecha_estado,
            ULT.ul_fecha AS fecha_ultimo_estado_distribucion,
            ULT.id_estado_distribucion
      FROM reportes.star_envios ENV
      INNER JOIN citas c ON ENV.fuente = c.fuente AND ENV.id_envio = c.id_envio
      LEFT JOIN asignacion a ON c.id_envio = a.id_envio AND c.fecha_cita = a.fecha_cita
      LEFT JOIN reagenda ra ON c.id_envio = ra.id_envio AND c.fecha_cita = ra.fecha_cita
      LEFT JOIN estado_registro REG ON c.id_envio = REG.id_envio AND c.fecha_cita = REG.fecha_cita
      INNER JOIN domina.fact_orden ORD ON ENV.id_orden_dwh = ORD.id_orden
      INNER JOIN domina.dim_cliente CLI ON ENV.id_cliente = CLI.id_cliente 
      INNER JOIN domina.dim_producto PRO ON ENV.id_producto = PRO.id_producto
       LEFT JOIN salida_sede SSE ON ENV.fuente = SSE.fuente AND ENV.id_envio = SSE.id_envio
       LEFT JOIN complemento COM ON ENV.fuente = COM.fuente AND ENV.id_envio = COM.id_envio
       LEFT JOIN telefono TEL ON ENV.fuente = TEL.fuente AND ENV.id_envio = TEL.id_envio
       LEFT JOIN estado_distribucion DIS ON ENV.fuente = DIS.fuente AND ENV.id_envio = DIS.id_envio
       LEFT JOIN distribucion ULT ON ENV.fuente = ULT.fuente AND ENV.id_envio = ULT.id_envio
       LEFT JOIN estado_agenda AGE ON ENV.fuente = AGE.fuente AND ENV.id_envio = AGE.id_envio
       LEFT JOIN estado_traslado TRE ON ENV.fuente = TRE.fuente AND ENV.id_envio = TRE.id_envio
       LEFT JOIN ubicacion UBI ON ENV.fuente = UBI.fuente AND ENV.id_envio = UBI.id_envio
       LEFT JOIN domina.dim_calificacion_geo CG ON CG.estado = ENV.estado_geo
       LEFT JOIN inventario INV ON ENV.fuente = INV.fuente AND ENV.id_envio = INV.id_envio
       LEFT JOIN lotes LOT ON ENV.fuente = LOT.fuente AND ENV.id_envio = LOT.id_envio
       LEFT JOIN domina.dim_ciudad dc ON dc.id_ciudad = ENV.id_ciudad_destino_guia --- Para comparar la sed
      WHERE ENV.fuente = 'POLARIX'
        AND NOT (CLI.cliente = 'BANCOLOMBIA' AND PRO.producto IN ('TELEVENTAS','REDIFERIDO CONSUMO PROACTIVA','REDIFERIDOS CONTENER'))
        AND ENV.id_envio IN ('78056372') --, '78026462', '78056372'
      ORDER BY ENV.id_envio, c.fecha_cita