package com.isil.pe;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.cloud.netflix.eureka.server.EnableEurekaServer;

// @EnableEurekaServer: Habilita las funcionalidades de Netflix Eureka Server dentro de una
// 						aplicación Spring Boot, convirtiéndola en un servidor de registro
// 						y descubrimiento de servicios.
@EnableEurekaServer
@SpringBootApplication
public class DiscoveryServerApplication {

	public static void main(String[] args) {
		SpringApplication.run(DiscoveryServerApplication.class, args);
	}

}
