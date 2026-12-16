# pedidos-web-client

Aplicación Spring MVC con JSP. Muestra las pantallas, mantiene la sesión y controla los roles. No tiene base de datos: todos los datos llegan por HTTP desde el Gateway.

| Dato | Valor |
|---|---|
| URL | http://localhost:8081/sistema-pedidos/ |
| Origen de los datos | `GATEWAY_URL`, por defecto `http://localhost:18080` |
| Tiempos de espera | `WEB_CONNECT_TIMEOUT_MS` (2000) y `WEB_READ_TIMEOUT_MS` (7000) |
| Claves obligatorias | `PEDIDOS_OPERADOR_PASSWORD` y `PEDIDOS_CONSULTA_PASSWORD` |

## Rutas

| Ruta | Rol |
|---|---|
| `GET /pedidos` | OPERADOR, CONSULTA |
| `POST /pedidos` | OPERADOR |
| `GET /reportes/pedidos` | OPERADOR, CONSULTA |
| `GET /supervision/pedidos?estado=PENDIENTE` | OPERADOR, CONSULTA |
| `POST /supervision/pedidos/{id}/revisar` | OPERADOR |
| `GET /actuator/health` | Con sesión |

Los formularios llevan token CSRF. Después de registrar o revisar con éxito se redirige al listado, así que recargar la página no repite la operación.

Los usuarios son `operador` y `consulta`.

## Ejecución

Con las claves definidas como variables de entorno:

```powershell
mvn spring-boot:run
```

`mvn test` no necesita el Gateway ni las claves.

El arranque del sistema completo está en el [README principal](../README.md).
