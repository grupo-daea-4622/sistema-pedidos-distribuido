<%@ page contentType="text/html;charset=UTF-8" pageEncoding="UTF-8" %>
<%@ taglib prefix="c" uri="jakarta.tags.core" %>
<%@ taglib prefix="fmt" uri="jakarta.tags.fmt" %>
<%@ taglib prefix="fn" uri="jakarta.tags.functions" %>

<!doctype html>
<html lang="es">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Supervisión de pedidos - ISIL</title>
    <c:url var="cssUrl" value="/assets/css/app.css"/>
    <link rel="stylesheet" href="${cssUrl}">
</head>
<body>
<c:set var="esOperador" value="${pageContext.request.isUserInRole('OPERADOR')}"/>
<c:url var="supervisionUrl" value="/supervision/pedidos"/>
<div class="contenedor">
    <header class="cabecera">
        <div>
            <p class="eyebrow">Spring MVC + API Gateway</p>
            <h1>Supervisión de pedidos</h1>
            <p class="subtitulo">Cada pedido se revisa una sola vez. La revisión no modifica el stock.</p>
        </div>
        <div class="acciones-cabecera">
            <c:url var="pedidosUrl" value="/pedidos"/>
            <a href="${pedidosUrl}" class="boton-link boton-link-secundario">
                <span aria-hidden="true">←</span>
                Volver a pedidos
            </a>
            <c:url var="logoutUrl" value="/logout"/>
            <form method="post" action="${logoutUrl}">
                <input type="hidden" name="${_csrf.parameterName}" value="${_csrf.token}">
                <button type="submit">Cerrar sesión</button>
            </form>
        </div>
    </header>

    <c:if test="${not empty error}">
        <div class="alerta error" role="alert"><c:out value="${error}"/></div>
    </c:if>
    <c:if test="${not empty exito}">
        <div class="alerta exito" role="status"><c:out value="${exito}"/></div>
    </c:if>

    <c:if test="${not empty resumen}">
        <section class="tarjeta">
            <h2>Resumen</h2>
            <dl class="resumen">
                <div><dt>Pedidos</dt><dd id="totalPedidos"><c:out value="${resumen.totalPedidos}"/></dd></div>
                <div><dt>Revisados</dt><dd id="totalRevisados"><c:out value="${resumen.totalRevisados}"/></dd></div>
                <div><dt>Pendientes</dt><dd id="totalPendientes"><c:out value="${resumen.totalPendientes}"/></dd></div>
                <div>
                    <dt>Avance</dt>
                    <dd id="porcentajeRevisado">
                        <fmt:formatNumber value="${resumen.porcentajeRevisado}"
                                          minFractionDigits="2" maxFractionDigits="2"/> %
                    </dd>
                </div>
            </dl>
        </section>
    </c:if>

    <section class="tarjeta">
        <div class="titulo-tabla titulo-tabla-acciones">
            <h2>Pedidos</h2>
            <form method="get" action="${supervisionUrl}" class="filtro">
                <label>
                    Estado
                    <select name="estado">
                        <option value="">Todos</option>
                        <option value="PENDIENTE" ${estado eq 'PENDIENTE' ? 'selected' : ''}>Pendientes</option>
                        <option value="REVISADO" ${estado eq 'REVISADO' ? 'selected' : ''}>Revisados</option>
                    </select>
                </label>
                <button type="submit">Filtrar</button>
            </form>
        </div>

        <%-- Sin resumen, la consulta falló: una tabla vacía diría que no hay pedidos. --%>
        <c:if test="${not empty resumen}">
        <div class="tabla-scroll">
            <table>
                <thead>
                <tr>
                    <th>ID</th>
                    <th>Estado</th>
                    <th>Cliente</th>
                    <th>Producto</th>
                    <th>Total</th>
                    <th>Observación</th>
                    <th>Fecha de revisión</th>
                </tr>
                </thead>
                <tbody>
                <c:forEach var="pedido" items="${pedidos}">
                    <tr id="pedido-${pedido.pedidoId}">
                        <td><c:out value="${pedido.pedidoId}"/></td>
                        <td>
                            <span class="estado ${pedido.revisado ? 'estado-revisado' : 'estado-pendiente'}">
                                ${pedido.revisado ? 'Revisado' : 'Pendiente'}
                            </span>
                        </td>
                        <td><c:out value="${pedido.cliente}"/></td>
                        <td><c:out value="${pedido.productoCodigo}"/></td>
                        <td class="importe">
                            S/ <fmt:formatNumber value="${pedido.total}"
                                                 minFractionDigits="2" maxFractionDigits="2"/>
                        </td>
                        <c:choose>
                            <c:when test="${pedido.revisado}">
                                <td><c:out value="${pedido.observacion}"/></td>
                                <td><c:out value="${pedido.fechaRevisionTexto}"/></td>
                            </c:when>
                            <c:when test="${esOperador}">
                                <td colspan="2">
                                    <c:url var="revisarUrl" value="/supervision/pedidos/${pedido.pedidoId}/revisar"/>
                                    <form method="post" action="${revisarUrl}" class="form-revision">
                                        <input type="hidden" name="${_csrf.parameterName}" value="${_csrf.token}">
                                        <input type="hidden" name="estado" value="${fn:escapeXml(estado)}">
                                        <input name="observacion" required maxlength="250"
                                               aria-label="Observación del pedido ${pedido.pedidoId}"
                                               placeholder="Ej. Conforme"
                                               value="${pedido.pedidoId eq pedidoIngresado ? fn:escapeXml(observacionIngresada) : ''}">
                                        <button type="submit">Revisar</button>
                                    </form>
                                </td>
                            </c:when>
                            <c:otherwise>
                                <td colspan="2" class="subtitulo">Por revisar</td>
                            </c:otherwise>
                        </c:choose>
                    </tr>
                </c:forEach>

                <c:if test="${empty pedidos}">
                    <tr>
                        <td colspan="7" class="sin-datos">No hay pedidos para mostrar.</td>
                    </tr>
                </c:if>
                </tbody>
            </table>
        </div>
        </c:if>
    </section>
</div>
</body>
</html>
