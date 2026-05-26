package com.jetbrains.jcp.backend.integration

import com.jetbrains.jcp.backend.controller.HealthController
import com.jetbrains.jcp.backend.controller.RootController
import org.junit.jupiter.api.DisplayName
import org.junit.jupiter.api.Nested
import org.junit.jupiter.api.Test
import org.springframework.beans.factory.annotation.Autowired
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.MockMvc
import org.springframework.test.web.servlet.get

@WebMvcTest(controllers = [HealthController::class, RootController::class])
@DisplayName("Wave1 Payload Probe")
class Wave1PayloadProbeTest {

    @Autowired
    private lateinit var mockMvc: MockMvc

    @Nested
    @DisplayName("GET /api/health")
    inner class HealthEndpoint {

        @Test
        fun `returns 200 with UP status`() {
            mockMvc.get("/api/health")
                .andExpect {
                    status { isOk() }
                    content { contentTypeCompatibleWith(MediaType.APPLICATION_JSON) }
                    jsonPath("$.status") { value("UP") }
                    jsonPath("$.service") { value("jcp-backend-service") }
                    jsonPath("$.version") { value("1.0.0-SNAPSHOT") }
                    jsonPath("$.timestamp") { exists() }
                }
        }
    }

    @Nested
    @DisplayName("GET /api/ping")
    inner class PingEndpoint {

        @Test
        fun `returns 200 with pong message`() {
            mockMvc.get("/api/ping")
                .andExpect {
                    status { isOk() }
                    content { contentTypeCompatibleWith(MediaType.APPLICATION_JSON) }
                    jsonPath("$.message") { value("pong") }
                }
        }
    }

    @Nested
    @DisplayName("GET /")
    inner class RootEndpoint {

        @Test
        fun `returns 200 with service info and endpoint list`() {
            mockMvc.get("/")
                .andExpect {
                    status { isOk() }
                    content { contentTypeCompatibleWith(MediaType.APPLICATION_JSON) }
                    jsonPath("$.service") { value("jcp-backend-service") }
                    jsonPath("$.status") { value("running") }
                    jsonPath("$.endpoints") { isArray() }
                    jsonPath("$.endpoints[0]") { value("/api/health") }
                    jsonPath("$.endpoints[1]") { value("/api/ping") }
                    jsonPath("$.endpoints[2]") { value("/actuator/health") }
                }
        }
    }
}
