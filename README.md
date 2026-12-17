# Sistema de Pedidos distribuido

Evaluación Integral de Desarrollo de Aplicaciones Empresariales Avanzado, NRC 4622, periodo 2026-20.

El sistema registra pedidos, reserva stock en un servicio Jakarta EE y permite que un supervisor revise cada pedido una sola vez. La revisión se guarda en MySQL dentro de una transacción local y se consulta por HTTP desde el servicio de Reportes.

| Dato | Valor |
|---|---|
| Repositorio | https://github.com/grupo-daea-4622/sistema-pedidos-distribuido |
| Rama evaluada | `feature/ei-grupo-07` |
| Commit inicial (código del docente sin cambios) | `61bb2d6`, etiqueta `base-docente` |
| Commit final | el último de la rama; figura completo en el informe |

![Arquitectura final](docs/arquitectura-final.png)

La arquitectura de partida está en [docs/arquitectura-inicial.png](docs/arquitectura-inicial.png). Ambos diagramas se escribieron en PlantUML; las fuentes son `docs/arquitectura-inicial.puml` y `docs/arquitectura-final.puml`.

## Proyectos

| Proyecto | Tecnología | Puerto y ruta base | Responsabilidad |
|---|---|---|---|
| `discovery-server` | Spring Boot, Eureka Server | 8761 | Registro de servicios |
| `api-gateway` | Spring Cloud Gateway (WebMVC) | 18080 | Entrada única. Enruta y traduce caídas a 503 o 504 |
| `inventario-service` | Jakarta EE 11, WildFly 41, JPA | 8082, `/inventario-service` | Catálogo, stock y reservas en SQL Server |
| `pedidos-service` | Spring Boot, JDBC | 8085 | Pedidos y revisiones en MySQL |
| `pedidos-reportes-service` | Spring Boot, JDBC, RestClient | 8083, `/pedidos-reportes-service` | Consultas, filtros y estadísticas |
| `pedidos-web-client` | Spring MVC, JSP, Spring Security | 8081, `/sistema-pedidos` | Pantallas, sesión y roles |

Inventario no se registra en Eureka. El Gateway y Pedidos lo llaman por una URL configurable.

## Requisitos

| Software | Versión probada |
|---|---|
| Windows 11 con PowerShell 5.1 | |
| JDK | 21 (Temurin 21.0.12) |
| Maven | 3.10.0 |
| MySQL | 8.4 |
| SQL Server | 2025 Express |
| Docker Desktop | Opcional, solo para alojar las dos bases |
| Postman, o Postman CLI | CLI 1.75.0 |

Spring Boot 4.1.1, Spring Cloud 2025.1.5 y WildFly 41.0.0 los descarga Maven. La primera compilación necesita internet.

Los puertos 3306, 1433, 8761, 18080, 8081, 8082, 8083 y 8085 deben estar libres.

## Puesta en marcha

```powershell
git clone --branch feature/ei-grupo-07 https://github.com/grupo-daea-4622/sistema-pedidos-distribuido.git
cd sistema-pedidos-distribuido
```

Ejecute los comandos desde la raíz del repositorio.

### 1. Claves

```powershell
powershell -ExecutionPolicy Bypass -File scripts\crear-entorno.ps1
```

Crea `.env` con claves aleatorias. Las de los usuarios web son `PEDIDOS_OPERADOR_PASSWORD` y `PEDIDOS_CONSULTA_PASSWORD`. El archivo no se sube al repositorio.

### 2. Bases de datos

Con Docker, este comando levanta las dos bases y ejecuta los scripts en orden:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\preparar-bases.ps1
```

Con instalaciones propias, ejecute los mismos scripts con una cuenta administradora:

1. MySQL: `database/mysql/01_crear_pedidosdb.sql`.
2. MySQL: en la misma sesión, defina `SET @clave_pedidos = '...';` y `SET @clave_reportes = '...';` con los valores de `.env`, y ejecute `02_crear_usuarios.sql`.
3. MySQL: `03_migracion_revision.sql`. Agrega `pedido.revisado` y la tabla `pedido_revision`. Se puede repetir y conserva los pedidos existentes, que quedan como pendientes.
4. SQL Server: `inventario-service/database/01_crear_inventario.sql` en SSMS, con el modo SQLCMD activo y la línea `:setvar INVENTARIO_DB_PASSWORD "..."` al inicio. SQL Server debe aceptar el inicio de sesión de SQL y conexiones TCP en el puerto 1433.

Los usuarios de MySQL se crean con `@'%'`. Si ya existe una cuenta con el mismo nombre en `@'localhost'`, MySQL usará esa.

### 3. Arranque

```powershell
powershell -ExecutionPolicy Bypass -File scripts\iniciar.ps1
```

El script compila y arranca en este orden: Inventario, Eureka, Pedidos, Reportes, Gateway y Web. Termina con `Sistema listo.` cuando los tres servicios figuran UP en Eureka y todo responde por el Gateway durante 18 segundos seguidos. Los servicios se registran en Eureka como `localhost`. Los registros quedan en `logs/`.

Para arrancar a mano, cargue las variables de `.env` en cada terminal y ejecute `mvn clean wildfly:run` en `inventario-service` y `mvn spring-boot:run` en los otros cinco proyectos, en el mismo orden.

| Pantalla | URL |
|---|---|
| Pedidos | http://localhost:8081/sistema-pedidos/ |
| Supervisión | http://localhost:8081/sistema-pedidos/supervision/pedidos |
| Eureka | http://localhost:8761/ |

Ingrese con `operador` (registra y revisa) o `consulta` (solo lectura).

### 4. Detener y reiniciar datos

```powershell
powershell -ExecutionPolicy Bypass -File scripts\detener.ps1
```

```powershell
powershell -ExecutionPolicy Bypass -File scripts\reiniciar-datos.ps1
```

El segundo borra los pedidos y devuelve el stock a 10, 20 y 30 unidades. Con instalaciones propias, ejecute `database/mysql/reset_demo.sql` e `inventario-service/database/02_reset_stock_demo.sql`.

## Variables

Solo las claves son obligatorias. Las demás tienen un valor por defecto para ejecución local.

| Variable | Proyecto | Valor por defecto |
|---|---|---|
| `PEDIDOS_DB_PASSWORD` | Pedidos | sin valor |
| `REPORTES_DB_PASSWORD` | Reportes | sin valor |
| `INVENTARIO_DB_PASSWORD` | Inventario | sin valor |
| `PEDIDOS_OPERADOR_PASSWORD`, `PEDIDOS_CONSULTA_PASSWORD` | Web | sin valor |
| `MYSQL_ROOT_PASSWORD`, `MSSQL_SA_PASSWORD` | Docker Compose | sin valor |
| `EUREKA_URL` | Gateway, Pedidos y Reportes | `http://localhost:8761/eureka/` |
| `GATEWAY_URL` | Web | `http://localhost:18080` |
| `INVENTARIO_ORIGIN` | Gateway | `http://localhost:8082` |
| `INVENTARIO_URL` | Pedidos | `http://localhost:8082/inventario-service/api/inventario` |
| `PEDIDOS_URL` | Reportes | `http://pedidos-service` (nombre en Eureka). Con puerto, llamada directa |
| `PEDIDOS_DB_URL`, `REPORTES_DB_URL` | Pedidos, Reportes | `jdbc:mysql://localhost:3306/pedidosdb?serverTimezone=America/Lima` |
| `PEDIDOS_DB_USERNAME`, `REPORTES_DB_USERNAME` | Pedidos, Reportes | `spedidos_app`, `spedidos_reportes` |
| `WEB_CONNECT_TIMEOUT_MS`, `WEB_READ_TIMEOUT_MS` | Web | `2000`, `7000` |
| `GATEWAY_CONNECT_TIMEOUT`, `GATEWAY_READ_TIMEOUT` | Gateway | `1s`, `5s` |
| `INVENTARIO_CONNECT_TIMEOUT_MS`, `INVENTARIO_READ_TIMEOUT_MS` | Pedidos | `1000`, `3000` |
| `PEDIDOS_CONNECT_TIMEOUT_MS`, `PEDIDOS_READ_TIMEOUT_MS` | Reportes | `1000`, `3500` |
| `PEDIDOS_DB_CONNECT_TIMEOUT_MS`, `REPORTES_DB_CONNECT_TIMEOUT_MS` | Pedidos, Reportes | `3000` |

## Rutas publicadas por el Gateway

Base: `http://localhost:18080`

| Método y ruta | Destino | Respuestas |
|---|---|---|
| `GET /api/v1/pedidos` | `lb://pedidos-service` | 200 |
| `POST /api/v1/pedidos` | `lb://pedidos-service` | 201, 400, 503 |
| `POST /api/v1/pedidos/{id}/revisiones` | `lb://pedidos-service` | 201, 400, 404, 409 |
| `GET /api/v1/reportes/**` | `lb://pedidos-reportes-service` | 200, 400, 404, 503 |
| `GET /api/v1/reportes/revisiones?estado=PENDIENTE` | `lb://pedidos-reportes-service` | 200, 400, 503 |
| `GET /api/v1/reportes/estadisticas/revisiones` | `lb://pedidos-reportes-service` | 200, 503 |
| `GET /api/v1/inventario/productos` | Inventario, HTTP directo | 200 |
| `GET /api/v1/inventario/productos/codigo/{codigo}/stock` | Inventario, HTTP directo | 200, 404 |

`estado` acepta `PENDIENTE` o `REVISADO`. Sin el parámetro se listan todos los pedidos.

El Gateway responde 503 si el destino no está disponible y 504 si tarda más de 5 segundos. No publica la reserva de stock (`POST .../reservas`) ni el listado interno `GET /api/v1/pedidos/revisiones`, que solo usa Reportes. Ambas rutas devuelven 404.

El health de cada aplicación Spring está en `/actuator/health`. El de la Web pide sesión.

## Ejemplos JSON

Registrar un pedido, `POST /api/v1/pedidos`:

```json
{ "cliente": "Ana Torres", "productoCodigo": "TEC-001", "cantidad": 2 }
```

Respuesta 201:

```json
{
  "id": 1,
  "cliente": "Ana Torres",
  "productoCodigo": "TEC-001",
  "productoNombre": "Teclado",
  "precioUnitario": 120.00,
  "cantidad": 2,
  "total": 240.00,
  "fecha": "2026-12-16T11:22:03.4121384"
}
```

Revisar el pedido, `POST /api/v1/pedidos/1/revisiones`:

```json
{ "observacion": "Conforme" }
```

Respuesta 201:

```json
{ "pedidoId": 1, "revisado": true, "observacion": "Conforme", "fechaRevision": "2026-12-16T11:22:03.526477" }
```

Repetir la revisión, respuesta 409:

```json
{
  "detail": "El pedido con ID 1 ya fue revisado.",
  "instance": "/api/v1/pedidos/1/revisiones",
  "status": 409,
  "title": "Conflict"
}
```

Listado filtrado, `GET /api/v1/reportes/revisiones?estado=REVISADO`:

```json
[
  {
    "pedidoId": 1,
    "cliente": "Ana Torres",
    "productoCodigo": "TEC-001",
    "total": 240.00,
    "revisado": true,
    "observacion": "Conforme",
    "fechaRevision": "2026-12-16T11:22:03.526477"
  }
]
```

Resumen, `GET /api/v1/reportes/estadisticas/revisiones`:

```json
{ "totalPedidos": 3, "totalRevisados": 1, "totalPendientes": 2, "porcentajeRevisado": 33.33 }
```

## Pruebas

### Java

```powershell
powershell -ExecutionPolicy Bypass -File scripts\ejecutar-pruebas.ps1
```

Ejecuta `mvn test` en los seis proyectos y repite las pruebas de `pedidos-service` sobre MySQL, en la base aparte `pedidosdb_prueba`. Esta segunda parte necesita los contenedores. `mvn test` por sí solo usa H2 y no requiere ninguna base ni el archivo `.env`.

| Prueba pedida | Clase |
|---|---|
| Revisión válida con commit real | `PedidoRevisionServiceTest.revisionValidaConfirmaBanderaYRevision` |
| Rollback real si falla el INSERT después del UPDATE | `PedidoRevisionServiceTest.falloEnElInsertRevierteElUpdate` |
| Contrato HTTP 409 y 400 con MockMvc | `PedidoRevisionApiTest` |

### Postman

Importe en Postman los dos archivos de `postman/`, elija el entorno `EI 4622 Local` y ejecute la colección completa en el Runner. También por consola:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\ejecutar-postman.ps1
```

La colección registra sus propios pedidos, por lo que se puede repetir. Cada ejecución descuenta 3 unidades de TEC-001.

### Punta a punta

```powershell
powershell -ExecutionPolicy Bypass -File scripts\qa.ps1 -Fase 5
```

Comprueba respuestas HTTP, pantallas, datos en MySQL y SQL Server, Eureka y fallos controlados. Durante la ejecución pausa un momento SQL Server, y detiene y vuelve a iniciar `inventario-service` y `pedidos-service`. Tarda unos 5 minutos. Necesita los contenedores, Postman CLI y al menos 15 unidades de TEC-001; ejecute antes `reiniciar-datos.ps1`.

### Fallos provocados

```powershell
powershell -ExecutionPolicy Bypass -File scripts\demostrar-fallos.ps1
```

Muestra los datos antes y después de cuatro fallos. Necesita los contenedores y el sistema iniciado con `iniciar.ps1`.

1. Falla el INSERT de la revisión: la transacción revierte todo.
2. Falla el INSERT del pedido: el stock queda descontado sin pedido.
3. SQL Server no contesta y vence la espera de la reserva: no se guarda el pedido y el stock puede cambiar después.
4. Inventario está detenido: no cambia nada.

## Evidencias

| Carpeta | Contenido |
|---|---|
| `evidencias/fase-5` | Capturas de C1 a C7, de la aplicación de Postman y de la terminal (MySQL, SQL Server y Maven); solicitudes y respuestas HTTP, fallos provocados y datos de ambas bases |
| `evidencias/postman` | Resultado del Runner en HTML, texto y JUnit |
| `evidencias/qa` | `mvn test` y comprobaciones de punta a punta por fase |
| `evidencias/fase-0` | El sistema base antes de los cambios |

## Limitaciones

- La reserva de stock y el pedido están en bases distintas. Si MySQL falla después de que Inventario confirmó la reserva, el stock queda descontado sin pedido. El sistema lo informa, no repite la reserva y requiere una corrección manual.
- Si una solicitud vence por tiempo, su resultado puede estar confirmado. Hay que consultar el pedido antes de repetirla.
- El Gateway y los servicios no piden autenticación propia. La sesión y los roles se controlan en la Web, y los puertos internos no deben exponerse fuera del equipo.
- Cada servicio se ejecuta con una sola instancia.
- Los listados no tienen paginación.
- Los scripts de arranque y prueba son para Windows.

## Problemas frecuentes

| Síntoma | Solución |
|---|---|
| `Unable to establish loopback connection` o `No XNIO provider found` | Java no pudo crear un socket en la carpeta temporal. Los scripts ya lo corrigen. Si ejecuta Maven a mano, cree `C:\Users\Public\ei4622` y defina `JAVA_TOOL_OPTIONS=-Djdk.net.unixdomain.tmpdir=C:\Users\Public\ei4622` |
| Las JSP no se encuentran al ejecutar el WAR con `java -jar` | Ocurre si la ruta del proyecto tiene espacios. Use `mvn spring-boot:run` |
| El Gateway responde 503 al reiniciar un servicio a mano | Espere unos 20 segundos. Eureka muestra el servicio UP antes de que el Gateway renueve su copia del registro |
| `Docker no pudo iniciar las bases de datos` | Los volúmenes se crearon con otro `.env`. Recupere ese archivo o borre los datos de prueba con `docker compose down -v` |
