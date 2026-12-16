package com.isil.pe.revision;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doAnswer;

import com.isil.pe.dto.RevisionDto;
import com.isil.pe.exception.PedidoYaRevisadoException;
import com.isil.pe.repository.PedidoRevisionJdbcRepository;
import com.isil.pe.service.PedidoRevisionService;
import java.time.LocalDateTime;
import java.util.List;
import java.util.concurrent.Callable;
import java.util.concurrent.CyclicBarrier;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.dao.DataAccessException;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;

/** Transacción de la revisión contra una base de prueba real. */
class PedidoRevisionServiceTest extends BaseRevisionTest {

  @Autowired
  private PedidoRevisionService service;

  /** Ejecuta el repositorio real; solo permite observar qué ocurre entre el UPDATE y el INSERT. */
  @MockitoSpyBean
  private PedidoRevisionJdbcRepository repository;

  @Test
  void revisionValidaConfirmaBanderaYRevision() {
    long id = crearPedidoPendiente("Rosa Quispe");

    RevisionDto revision = service.revisar(id, "  Conforme  ");

    assertThat(revision.pedidoId()).isEqualTo(id);
    assertThat(revision.revisado()).isTrue();
    assertThat(estaRevisado(id)).isTrue();
    assertThat(revisionesDe(id)).singleElement()
        .satisfies(fila -> assertThat(fila.get("observacion")).isEqualTo("Conforme"));
    LocalDateTime guardada =
        jdbc.queryForObject("SELECT fecha_revision FROM pedido_revision WHERE pedido_id = ?", LocalDateTime.class, id);
    assertThat(guardada).isEqualTo(revision.fechaRevision());
  }

  /** C6: la base rechaza el INSERT cuando el UPDATE ya se ejecutó, y el UPDATE se revierte. */
  @Test
  void falloEnElInsertRevierteElUpdate() {
    long id = crearPedidoPendiente("Luis Rojas");
    AtomicReference<Boolean> banderaAntesDelInsert = new AtomicReference<>();
    doAnswer(llamada -> {
      banderaAntesDelInsert.set(estaRevisado(id));
      return llamada.callRealMethod();
    }).when(repository).insertarRevision(eq(id), anyString(), any());
    jdbc.execute("ALTER TABLE pedido_revision ADD CONSTRAINT ck_fallo_de_prueba CHECK (observacion <> 'Forzar fallo')");

    try {
      assertThatThrownBy(() -> service.revisar(id, "Forzar fallo"))
          .isInstanceOf(DataAccessException.class);
    } finally {
      jdbc.execute("ALTER TABLE pedido_revision DROP CONSTRAINT ck_fallo_de_prueba");
    }

    assertThat(banderaAntesDelInsert).as("el UPDATE se ejecutó dentro de la transacción").hasValue(true);
    assertThat(estaRevisado(id)).as("el pedido vuelve a quedar pendiente").isFalse();
    assertThat(revisionesDe(id)).isEmpty();

    service.revisar(id, "Conforme tras corregir");
    assertThat(estaRevisado(id)).as("el pedido se puede revisar después").isTrue();
  }

  @Test
  void laClaveUnicaImpideUnaSegundaRevisionAunqueLaBanderaSigaPendiente() {
    long id = crearPedidoPendiente("Ana Torres");
    jdbc.update("INSERT INTO pedido_revision (pedido_id, observacion, fecha_revision) VALUES (?, 'Previa', ?)",
        id, LocalDateTime.now());

    assertThatThrownBy(() -> service.revisar(id, "Otra")).isInstanceOf(PedidoYaRevisadoException.class);

    assertThat(estaRevisado(id)).isFalse();
    assertThat(revisionesDe(id)).singleElement()
        .satisfies(fila -> assertThat(fila.get("observacion")).isEqualTo("Previa"));
  }

  @Test
  void dosRevisionesSimultaneasDejanUnaSola() throws Exception {
    long id = crearPedidoPendiente("Carmen Díaz");
    CyclicBarrier salida = new CyclicBarrier(2);
    try (ExecutorService hilos = Executors.newFixedThreadPool(2)) {
      Callable<String> intento = () -> {
        salida.await();
        try {
          service.revisar(id, "Simultánea");
          return "revisado";
        } catch (PedidoYaRevisadoException e) {
          return "duplicado";
        }
      };
      List<Future<String>> intentos = List.of(hilos.submit(intento), hilos.submit(intento));

      assertThat(List.of(intentos.get(0).get(), intentos.get(1).get()))
          .containsExactlyInAnyOrder("revisado", "duplicado");
    }
    assertThat(revisionesDe(id)).hasSize(1);
  }
}
