<%@ page contentType="text/html;charset=UTF-8" pageEncoding="UTF-8" %>
<%@ taglib prefix="c" uri="jakarta.tags.core" %>

<!doctype html>
<html lang="es">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>No se pudo completar la operación - ISIL</title>
    <c:url var="cssUrl" value="/assets/css/app.css"/>
    <link rel="stylesheet" href="${cssUrl}">
</head>
<body>
<div class="contenedor">
    <section class="tarjeta">
        <h1>No se pudo completar la operación</h1>
        <div class="alerta error" role="alert">
            <%-- status solo llega cuando el error lo detecta el framework, con un texto en inglés. --%>
            <c:choose>
                <c:when test="${status eq 400}">La solicitud tiene un dato con formato incorrecto.</c:when>
                <c:when test="${status eq 403}">Su usuario no tiene permiso para esta operación, o el formulario venció.</c:when>
                <c:when test="${status eq 404}">La página solicitada no existe.</c:when>
                <c:when test="${not empty status}">Ocurrió un error inesperado. Intente nuevamente.</c:when>
                <c:otherwise><c:out value="${error}" default="Ocurrió un error inesperado."/></c:otherwise>
            </c:choose>
        </div>
        <c:url var="pedidosUrl" value="/pedidos"/>
        <a href="${pedidosUrl}" class="boton-link boton-link-secundario">Volver a pedidos</a>
    </section>
</div>
</body>
</html>
