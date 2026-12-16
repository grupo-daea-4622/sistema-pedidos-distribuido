package com.isil.edu.pe.spedidos.config;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.security.config.Customizer;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.core.userdetails.User;
import org.springframework.security.core.userdetails.UserDetails;
import org.springframework.security.core.userdetails.UserDetailsService;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.provisioning.InMemoryUserDetailsManager;
import org.springframework.security.web.SecurityFilterChain;

/**
 * Configuración de seguridad de la aplicación.
 */
@Configuration
public class SecurityConfig {

  @Bean
  public SecurityFilterChain securityFilterChain(HttpSecurity httpSecurity) throws Exception {
    return httpSecurity.authorizeHttpRequests(auth -> auth
            .requestMatchers("/assets/**").permitAll()
            .requestMatchers("/actuator/health", "/actuator/health/**")
              .hasAnyRole("OPERADOR", "CONSULTA")
            .requestMatchers("/actuator/**").hasRole("OPERADOR")
            .requestMatchers(HttpMethod.POST, "/pedidos")
              .hasAnyRole("OPERADOR")
            .requestMatchers(HttpMethod.GET, "/pedidos")
              .hasAnyRole("OPERADOR", "CONSULTA")
            .requestMatchers(HttpMethod.GET, "/reportes/pedidos", "/reportes/pedidos/**")
              .hasAnyRole("OPERADOR", "CONSULTA")
            .requestMatchers(HttpMethod.GET, "/supervision/pedidos")
              .hasAnyRole("OPERADOR", "CONSULTA")
            .requestMatchers(HttpMethod.POST, "/supervision/pedidos/*/revisar")
              .hasRole("OPERADOR")
            .anyRequest().authenticated()
        )
        .formLogin(Customizer.withDefaults())
        .logout(Customizer.withDefaults())
        .build();
  }

  @Bean
  public PasswordEncoder passwordEncoder() {
    return new BCryptPasswordEncoder();
  }

  @Bean
  public UserDetailsService userDetailsService(
      PasswordEncoder encoder,
      @Value("${demo.security.operador-password}")
      String operadorPassword,
      @Value("${demo.security.consulta-password}")
      String consultaPassword) {

    UserDetails operador = User.withUsername("operador")
        .password(encoder.encode(operadorPassword))
        .roles("OPERADOR")
        .build();
    UserDetails consulta = User.withUsername("consulta")
        .password(encoder.encode(consultaPassword))
        .roles("CONSULTA")
        .build();

    return new InMemoryUserDetailsManager(operador, consulta);
  }

}
