#CARGA DE DATOS
#'open' detecta automáticamente que es CSV y crea una tabla
let df_raw = open "estudio_mercado_ordenado.csv"

#LIMPIEZA Y CONVERSIÓN
#Iteramos sobre cada fila con 'each' y actualizamos las columnas
let df_clean = ($df_raw | each {|row|
    #Convertimos "MAT_2024" -> "2024" (entero)
    #Convertimos los totales a números enteros
    $row 
    | update "AÑO" ($row."AÑO" | str substring 4.. | into int)
    | update "TOTAL MATRICULADOS" ($row."TOTAL MATRICULADOS" | into int)
    | update "TOTAL MATRICULADOS PRIMER AÑO" (if ($row."TOTAL MATRICULADOS PRIMER AÑO" | is-empty) { 0 } else { $row."TOTAL MATRICULADOS PRIMER AÑO" | into int })
})

#FILTRADO
#Usamos 'where' que es el filtro de Nushell
let df_filtered = ($df_clean | where {|row|
    let nombre = ($row."NOMBRE CARRERA" | str downcase)
    
    #Lógica de inclusión (estad o dato)
    let incluye = ($nombre | str contains "estad") or ($nombre | str contains "dato")
    
    #Lógica de exclusión
    let excluye = ($nombre | str contains "magister") or ($nombre | str contains "doctorado") or ($nombre | str contains "diplomado") or ($nombre | str contains "licenciatura")

    #Retornamos verdadero si cumple inclusión Y NO exclusión
    $incluye and not $excluye
})

#PIVOTEO MANUAL
#Primero creamos una clave única para agrupar
let df_grouped = ($df_filtered | each {|row| 
    $row | insert "ID_AGRUPACION" $"($row.'NOMBRE INSTITUCIÓN')|($row.'NOMBRE SEDE')|($row.'NOMBRE CARRERA')"
} | group-by "ID_AGRUPACION")

#Ahora transformamos cada grupo en una sola fila ancha
let df_final = ($df_grouped | transpose key rows | each {|entry|
    let filas = $entry.rows
    let primera = ($filas | first) # Para sacar los nombres
    
    #Función auxiliar para buscar el valor de un año específico en este grupo
    let buscar_valor = {|anio col|
        let encontrado = ($filas | where AÑO == $anio)
        if ($encontrado | is-empty) { 0 } else { $encontrado | get $col | first }
    }

    #Construimos el registro final
    {
        "NOMBRE INSTITUCIÓN": $primera."NOMBRE INSTITUCIÓN",
        "NOMBRE SEDE":        $primera."NOMBRE SEDE",
        "NOMBRE CARRERA":     $primera."NOMBRE CARRERA",
        
        #Totales Matriculados (T)
        "T20": (do $buscar_valor 2020 "TOTAL MATRICULADOS"),
        "T21": (do $buscar_valor 2021 "TOTAL MATRICULADOS"),
        "T22": (do $buscar_valor 2022 "TOTAL MATRICULADOS"),
        "T23": (do $buscar_valor 2023 "TOTAL MATRICULADOS"),
        "T24": (do $buscar_valor 2024 "TOTAL MATRICULADOS"),
        
        #Primer Año (P)
        "P20": (do $buscar_valor 2020 "TOTAL MATRICULADOS PRIMER AÑO"),
        "P21": (do $buscar_valor 2021 "TOTAL MATRICULADOS PRIMER AÑO"),
        "P22": (do $buscar_valor 2022 "TOTAL MATRICULADOS PRIMER AÑO"),
        "P23": (do $buscar_valor 2023 "TOTAL MATRICULADOS PRIMER AÑO"),
        "P24": (do $buscar_valor 2024 "TOTAL MATRICULADOS PRIMER AÑO"),
    }
})

#MOSTRAR Y GUARDAR
$df_final | save "ies_last_5_years_data.csv" --force
echo "¡Archivo generado con éxito usando Nushell!"
