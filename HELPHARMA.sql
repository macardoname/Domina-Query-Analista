--DROP MATERIALIZED VIEW reportes.prueba_helpharma;

CREATE MATERIALIZED VIEW reportes.prueba_helpharma AUTO REFRESH YES AS     
     
WITH dias_gestion AS (
    
          SELECT ENV.fuente,
                 ENV.id_envio,
                 COALESCE(ENV.fecha_comprobado, ENV.fecha_recepcionado) AS fecha_rec_fisico,
                 COALESCE(ENV.primera_fecha_gestion, fa.fecha) AS fecha_gestion,
                 SUM( CASE WHEN b.es_festivo = FALSE AND b.dia_de_la_semana <> 'SABADO' THEN 1 ELSE 0 END) AS dias_gestion
            FROM reportes.star_envios ENV
           INNER JOIN domina.dim_cliente CL ON ENV.id_cliente = CL.id_cliente
           INNER JOIN domina.dim_producto PR ON ENV.id_producto = PR.id_producto
           INNER JOIN reportes.star_fecha_actual fa ON 1 = 1
            LEFT JOIN domina.dim_fecha b ON b.fecha > COALESCE(ENV.fecha_comprobado, ENV.fecha_recepcionado) AND b.fecha <= COALESCE(ENV.primera_fecha_gestion, fa.fecha)
           WHERE ENV.registro_borrado = 'N'
             AND CL.cliente = 'HELPHARMA S.A.S'
             AND PR.tipo_producto_financiero = 'MEDICAMENTOS'
             AND ENV.fuente = 'ORION'
           GROUP BY 1,2,3,4)

     ,dias_distribucion AS (
          
          SELECT ENV.fuente,
                 ENV.id_envio,
                 COALESCE(ENV.fecha_comprobado, ENV.fecha_recepcionado) AS fecha_rec_fisico,
                 COALESCE(ENV.ultima_fecha_gestion, fa.fecha) AS fecha_gestion_final,
                 SUM(CASE WHEN b.es_festivo = FALSE AND b.dia_de_la_semana <> 'SABADO' THEN 1 ELSE 0 END) AS dias_distribucion
            FROM reportes.star_envios ENV
           INNER JOIN domina.dim_cliente CL ON ENV.id_cliente = CL.id_cliente
           INNER JOIN domina.dim_producto PR ON ENV.id_producto = PR.id_producto
           INNER JOIN reportes.star_fecha_actual fa ON 1 = 1
            LEFT JOIN domina.dim_fecha b ON b.fecha > COALESCE(ENV.fecha_comprobado, ENV.fecha_recepcionado) AND b.fecha <= COALESCE(ENV.ultima_fecha_gestion, fa.fecha)
           WHERE ENV.registro_borrado = 'N'
             AND CL.cliente = 'HELPHARMA S.A.S'
             AND PR.tipo_producto_financiero = 'MEDICAMENTOS'
             AND ENV.fuente = 'ORION'
           GROUP BY 1,2,3,4)

     ,devoluciones AS (

          SELECT TRA.fuente,
                 TRA.id_envio,
                 COUNT(*) AS cantidad_devoluciones
            FROM reportes.star_tracking TRA
           INNER JOIN domina.dim_cliente CL ON TRA.id_cliente = CL.id_cliente
           INNER JOIN domina.dim_producto PR ON TRA.id_producto = PR.id_producto
           INNER JOIN domina.dim_estado_cliente ESTC ON TRA.id_estado_cliente = ESTC.id_estado_cliente
           WHERE ESTC.homologado = 'DEVOLUCION'
             AND CL.cliente = 'HELPHARMA S.A.S'
             AND PR.tipo_producto_financiero = 'MEDICAMENTOS'
             AND TRA.fuente = 'ORION'
           GROUP BY TRA.fuente, TRA.id_envio)

     ,complemento AS (

          SELECT *
            FROM (SELECT COM.fuente_id_envio AS id_envio,
                         COM.parametro,
                         COM.valor_parametro
                    FROM domina.fact_complementos COM
                   INNER JOIN reportes.star_envios ENV ON ENV.id_envio = COM.fuente_id_envio AND ENV.fuente = 'ORION'
                   INNER JOIN domina.dim_cliente CL ON ENV.id_cliente = CL.id_cliente
                   INNER JOIN domina.dim_producto PR ON ENV.id_producto = PR.id_producto
                   WHERE COM.registro_borrado = 'N'
                     AND CL.cliente = 'HELPHARMA S.A.S'
                     AND PR.tipo_producto_financiero = 'MEDICAMENTOS'
                     AND COM.parametro IN ('tarifa',
          		                       'valor a recaudar',
          		                       'CUOTA MODERADORA',
          		                       'FLETE',
          		                       'PRESTADOR',
          		                       'PLANTA DE REALCE'))
          PIVOT (MAX(valor_parametro) FOR parametro IN ('tarifa' AS tarifa,
                                                        'valor a recaudar' AS recaudar,
                                                        'CUOTA MODERADORA' AS cuota,
                                                        'FLETE' AS flete,
                                                        'PRESTADOR' AS prestador,
                                                        'PLANTA DE REALCE' AS planta)))

     ,max_indices AS (

          SELECT UM.fuente,
                 UM.id_envio,
                 MAX(UM.consecutivo_envio) AS max_indice_entrega,
             	 COUNT(CASE WHEN est.homologado = 'DEVOLUCION' THEN 1 END) AS devoluciones
            FROM reportes.star_ultima_milla UM
           INNER JOIN domina.dim_cliente CL ON UM.id_cliente = CL.id_cliente
           INNER JOIN domina.dim_producto PR ON UM.id_producto = PR.id_producto
            LEFT JOIN domina.dim_estado_cliente est ON UM.id_estado_gestion = est.id_estado_cliente
           WHERE CL.cliente = 'HELPHARMA S.A.S'
             AND PR.tipo_producto_financiero = 'MEDICAMENTOS'
             AND UM.fuente = 'ORION'
           GROUP BY 1,2)

     ,fechas_tracking AS (

          SELECT TRA.fuente,
	         TRA.id_envio,
	         TRA.id_tracking_fuente,
	         TRA.fecha_tracking,
        	 TRA.id_estado_cliente,
        	 est.estado
        FROM reportes.star_tracking TRA
       INNER JOIN domina.dim_cliente CL ON TRA.id_cliente = CL.id_cliente
       INNER JOIN domina.dim_producto PR ON TRA.id_producto = PR.id_producto
        LEFT JOIN domina.dim_estado_cliente est ON TRA.id_estado_cliente = est.id_estado_cliente
       WHERE est.estado IN ('Bodega confirmacion',
       						'DEVOLUCIÓN EN TRANSPORTE ORIGEN', 
       						'DESPACHO ASIGNADO',
       						'RECEPCION DEVOLUCIÓN BODEGA',
       						'DESPACHO EFECTIVO AL REMITENTE',
       						'DESPACHO EFECTIVO DIGITALIZADA')
         AND CL.cliente = 'HELPHARMA S.A.S'
         AND PR.tipo_producto_financiero = 'MEDICAMENTOS'
         AND TRA.fuente = 'ORION'
     QUALIFY ROW_NUMBER() OVER (PARTITION BY TRA.fuente, TRA.id_envio ORDER BY TRA.fecha_tracking DESC) = 1)
         
, fecha_papeleria_reportada AS (

    SELECT 
        TRA.fuente,
        TRA.id_envio,
        MIN(DATE(TRA.fecha_tracking)) AS fecha_papeleria_reportada
     FROM reportes.star_tracking TRA
    INNER JOIN domina.dim_cliente CL 
       ON TRA.id_cliente = CL.id_cliente
    INNER JOIN domina.dim_producto PR 
       ON TRA.id_producto = PR.id_producto
    INNER JOIN domina.dim_estado_cliente EST 
       ON TRA.id_estado_cliente = EST.id_estado_cliente
    WHERE EST.estado = 'PAPELERIA REPORTADA'
      AND CL.cliente = 'HELPHARMA S.A.S'
      AND PR.tipo_producto_financiero = 'MEDICAMENTOS'
    GROUP BY 
        TRA.fuente,
        TRA.id_envio
)         

 , retorno AS(
 
 	SELECT ENV.fuente,
 		   ENV.id_envio,
 		   CASE WHEN estg.homologado = 'ENTREGADO' THEN DATE(pre.fecha_papeleria_reportada)
       		    WHEN estg.homologado IN ('DEVOLUCION', 'NOVEDAD') THEN DATE(ft.fecha_tracking) END AS fecha_retorno,
           CASE WHEN estg.homologado = 'ENTREGADO' AND pre.fecha_papeleria_reportada IS NOT NULL THEN 'PAPELERIA REPORTADA'
       		    WHEN estg.homologado IN ('DEVOLUCION','NOVEDAD') THEN ft.estado END AS estado_retorno
 	FROM reportes.star_envios ENV
   INNER JOIN domina.dim_cliente CL ON ENV.id_cliente = CL.id_cliente
   INNER JOIN domina.dim_producto PR ON ENV.id_producto = PR.id_producto
    LEFT JOIN domina.dim_estado_cliente estg ON estg.id_estado_cliente = ENV.id_ultimo_estado_gestion
    LEFT JOIN fecha_papeleria_reportada pre 
      ON pre.fuente = ENV.fuente 
     AND pre.id_envio = ENV.id_envio
    LEFT JOIN fechas_tracking ft 
      ON ft.fuente = ENV.fuente 
     AND ft.id_envio = ENV.id_envio
    WHERE ENV.registro_borrado = 'N'
      AND CL.cliente = 'HELPHARMA S.A.S'
      AND PR.tipo_producto_financiero = 'MEDICAMENTOS')
      
, dias_retorno AS (

    SELECT 
        ENV.fuente,
        ENV.id_envio,
        rt.fecha_retorno,
        ENV.fecha_envio,
        ENV.ultima_fecha_gestion,
        /* dias habiles desde fecha_envio */
        SUM(
            CASE 
                WHEN b.fecha > ENV.fecha_envio
                 AND b.fecha <= rt.fecha_retorno
                 AND b.es_festivo = FALSE
                 AND b.dia_de_la_semana <>'SABADO'
                THEN 1 ELSE 0 
            END
        ) AS dias_desde_envio,
        /* dias habiles desde ultima gestion */
        SUM(
            CASE 
                WHEN b.fecha > ENV.ultima_fecha_gestion
                 AND b.fecha <= rt.fecha_retorno
                 AND b.es_festivo = FALSE
                 AND b.dia_de_la_semana <>'SABADO'
                THEN 1  ELSE 0 
            END) AS dias_desde_ultima_gestion
     FROM reportes.star_envios ENV
     LEFT JOIN retorno rt 
       ON ENV.fuente = rt.fuente 
      AND ENV.id_envio = rt.id_envio
     LEFT JOIN domina.dim_fecha b
       ON b.fecha > LEAST(ENV.fecha_envio, ENV.ultima_fecha_gestion)
      AND b.fecha <= rt.fecha_retorno
    GROUP BY 1, 2, 3, 4, 5
)

     SELECT se.fecha_actualizacion,
            se.fuente,
            se.fecha_envio,
            se.cuenta AS id_registro,
            fo.fuente_id_orden AS orden,
            se.id_envio,
            COM.prestador,
            se.fecha_comprobado,
            CASE 
	            WHEN se.id_estado_comprobado IS NOT NULL THEN 'COMPROBADO'
			 	ELSE EST.homologado 
			END AS estado_comprobado,
            se.primera_fecha_gestion AS fecha_primera_gestion,
            se.id_primer_estado_gestion,
            dg.dias_gestion,
            se.id_ans,
            ans.ans,
	       CASE -- Cálculo de fecha límite ANS
		        WHEN ans.ans = 1 THEN b.dia_habil_siguiente_sin_sab
                WHEN ans.ans = 2 THEN c.dia_habil_siguiente_sin_sab
                WHEN ans.ans = 3 THEN d.dia_habil_siguiente_sin_sab
                WHEN ans.ans = 4 THEN e.dia_habil_siguiente_sin_sab
                WHEN ans.ans = 5 THEN f.dia_habil_siguiente_sin_sab
                WHEN ans.ans = 6 THEN g.dia_habil_siguiente_sin_sab
                WHEN ans.ans = 7 THEN h.dia_habil_siguiente_sin_sab
                WHEN ans.ans = 8 THEN i.dia_habil_siguiente_sin_sab 
            END AS fecha_limite_ans, 
            CASE
				WHEN se.fecha_comprobado IS NULL AND EST.homologado = 'FISICO NO RECIBIDO' THEN 'No recibido'
				WHEN se.fecha_comprobado IS NULL AND se.primera_fecha_gestion IS NOT NULL THEN 'Sin Comprobar'
				WHEN se.fecha_comprobado IS NULL AND EST.homologado = 'RECEPCIONADO' THEN 'En Proceso'
				WHEN se.fecha_comprobado IS NOT NULL AND se.primera_fecha_gestion IS NULL THEN 'No'
				WHEN se.fecha_comprobado IS NOT NULL AND se.primera_fecha_gestion IS NOT NULL THEN 'Si'
		    END AS es_gestion_inicial,
            CASE -- Evaluación de ANS gestión inicial
	       	  	WHEN fecha_limite_ans IS NULL THEN NULL
	       	  	WHEN se.fecha_comprobado IS NULL AND EST.homologado = 'FISICO NO RECIBIDO' THEN 'No recibido'
	       	  	WHEN se.primera_fecha_gestion IS NOT NULL AND se.primera_fecha_gestion <= fecha_limite_ans THEN 'Dentro de ANS'
                WHEN se.primera_fecha_gestion IS NOT NULL AND se.primera_fecha_gestion > fecha_limite_ans THEN 'Fuera de ANS'
                WHEN se.primera_fecha_gestion IS NULL AND fa.fecha <= fecha_limite_ans THEN 'Dentro de Limite'
                WHEN se.primera_fecha_gestion IS NULL AND fa.fecha > fecha_limite_ans THEN 'Fuera de Limite'    
                END AS ans_gestion_inicial, 
       	  se.fecha_ultimo_estado,
       	  se.id_ultimo_estado,
       	  se.ultima_fecha_gestion AS fecha_ultima_distribucion,
       	  se.id_ultimo_estado_gestion AS id_ultimo_estado_distribucion,
       	  dd.dias_distribucion AS dias_distribucion,
       	  CASE 
	       	  WHEN fecha_limite_ans IS NULL THEN NULL
	       	  WHEN se.fecha_comprobado IS NULL AND EST.homologado = 'FISICO NO RECIBIDO' THEN 'No recibido'
	       	  WHEN se.ultima_fecha_gestion IS NOT NULL AND se.ultima_fecha_gestion <= fecha_limite_ans THEN 'Dentro de ANS'
	    	  WHEN se.ultima_fecha_gestion IS NOT NULL AND se.ultima_fecha_gestion >  fecha_limite_ans THEN 'Fuera de ANS'
          END AS ans_ultima_gestion,
       	  se.id_producto,
       	  se.id_ultimo_mensajero,
       	  COM.tarifa,
       	  CAST(CASE WHEN COM.recaudar IN ('PAQUETEO','.') THEN NULL ELSE TRIM(TRANSLATE(COM.recaudar,'$,.','')) END AS NUMERIC) AS valor_a_recaudar, 
       	  COM.cuota,
       	  COM.flete,
       	  COM.planta,
       	  se.id_ciudad_origen,
       	  se.cambios_ciudad_destino,
       	  se.id_ciudad_destino_actual,
       	  se.direccion_actual,
       	  se.latitud,
       	  se.longitud,
       	  CASE 
	       	  WHEN valor_a_recaudar IS NULL OR valor_a_recaudar = 0 THEN 'Sin Recaudo'
              WHEN valor_a_recaudar < 0 THEN 'Revisar'
              WHEN valor_a_recaudar > 0 THEN 'Recaudo'
              ELSE 'Sin Recaudo' 
          END AS estado_recaudo,
       	  COALESCE(MAI.max_indice_entrega,0) AS cantidad_visitas,
       	  COALESCE(MAI.devoluciones, 0) AS cantidad_devoluciones,
       	  rt.fecha_retorno,
       	  rt.estado_retorno,
       	  CASE -- Cálculo de vencimiento ANS para despacho
	       	  WHEN ans.ans = 1 THEN b.dia_habil_siguiente
              WHEN ans.ans = 2 THEN c.dia_habil_siguiente
              WHEN ans.ans = 3 THEN d.dia_habil_siguiente
              WHEN ans.ans = 4 THEN e.dia_habil_siguiente
              WHEN ans.ans = 5 THEN f.dia_habil_siguiente
              WHEN ans.ans = 6 THEN g.dia_habil_siguiente
              WHEN ans.ans = 7 THEN h.dia_habil_siguiente
              WHEN ans.ans = 8 THEN i.dia_habil_siguiente 
           END AS fecha_vence_ans_despacho, 
	       CASE -- Validacion ANS despacho,
		       WHEN est.homologado = 'FISICO NO RECIBIDO' THEN 'No Aplica'  
               WHEN rt.fecha_retorno IS NULL THEN CASE WHEN fa.fecha <= fecha_vence_ans_despacho THEN 'Dentro de Límite' ELSE 'Fuera de Límite' END
               WHEN rt.fecha_retorno <= fecha_vence_ans_despacho THEN 'Dentro de ANS'  
               WHEN rt.fecha_retorno > fecha_vence_ans_despacho THEN 'Fuera de ANS' 
               ELSE NULL 
           END AS ans_despacho, 
           dpr.dias_desde_envio,
		   dpr.dias_desde_ultima_gestion
      FROM reportes.star_envios se
      INNER JOIN domina.dim_cliente dc ON dc.id_cliente = se.id_cliente
      INNER JOIN domina.dim_producto dp ON se.id_producto = dp.id_producto
      INNER JOIN domina.fact_orden fo ON fo.id_orden = se.id_orden_dwh
      INNER JOIN reportes.star_fecha_actual fa ON 1 = 1
       LEFT JOIN domina.dim_ans ans ON se.id_ans = ans.id_ans
       LEFT JOIN domina.dim_estado_cliente est ON est.id_estado_cliente = se.id_ultimo_estado
       LEFT JOIN domina.dim_estado_cliente est2 ON se.id_ultimo_estado_gestion = est2.id_estado_cliente
       LEFT JOIN dias_distribucion dd ON dd.fuente = se.fuente  AND dd.id_envio = se.id_envio -- CTE dias distribucion
       LEFT JOIN dias_gestion dg ON dg.fuente = se.fuente AND dg.id_envio = se.id_envio
       LEFT JOIN complemento COM ON se.id_envio = COM.id_envio
       LEFT JOIN max_indices MAI  ON se.id_envio = MAI.id_envio -- JOIN para extraer los indices de asignacion y gestion
       LEFT JOIN dias_retorno dpr ON se.fuente = dpr.fuente AND se.id_envio = dpr.id_envio
       LEFT JOIN retorno rt ON se.fuente = rt.fuente AND se.id_envio = rt.id_envio
       -- Dimensión de fechas para días hábiles desde fecha comprobado o recepcionado
       LEFT JOIN domina.dim_fecha b ON se.fecha_comprobado = b.fecha 
       LEFT JOIN domina.dim_fecha c ON b.dia_habil_siguiente_sin_sab = c.fecha
       LEFT JOIN domina.dim_fecha d ON c.dia_habil_siguiente_sin_sab = d.fecha
       LEFT JOIN domina.dim_fecha e ON d.dia_habil_siguiente_sin_sab = e.fecha
       LEFT JOIN domina.dim_fecha f ON e.dia_habil_siguiente_sin_sab = f.fecha
       LEFT JOIN domina.dim_fecha g ON f.dia_habil_siguiente_sin_sab = g.fecha
       LEFT JOIN domina.dim_fecha h ON g.dia_habil_siguiente_sin_sab = h.fecha
       LEFT JOIN domina.dim_fecha i ON h.dia_habil_siguiente_sin_sab = i.fecha
       WHERE dc.cliente = 'HELPHARMA S.A.S'
         AND se.registro_borrado = 'N'
         AND dp.tipo_producto_financiero = 'MEDICAMENTOS'
         AND se.fuente = 'ORION'