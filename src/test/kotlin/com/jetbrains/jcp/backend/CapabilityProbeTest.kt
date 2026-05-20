package com.jetbrains.jcp.backend

import com.jetbrains.jcp.backend.controller.HealthController
import com.jetbrains.jcp.backend.controller.RootController
import org.junit.jupiter.api.Test
import org.springframework.beans.factory.annotation.Autowired
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest
import org.springframework.context.annotation.Import
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.MockMvc
import org.springframework.test.web.servlet.get

@WebMvcTest(controllers = [HealthController::class, RootController::class])
@Import(HealthController::class, RootController::class)
class CapabilityProbeTest {

    @Autowired
    private lateinit var mockMvc: MockMvc

    @Test
    fun `health endpoint returns UP status`() {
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

    @Test
    fun `ping endpoint returns pong`() {
        mockMvc.get("/api/ping")
            .andExpect {
                status { isOk() }
                content { contentTypeCompatibleWith(MediaType.APPLICATION_JSON) }
                jsonPath("$.message") { value("pong") }
            }
    }

    @Test
    fun `root endpoint lists service info and available endpoints`() {
        mockMvc.get("/")
            .andExpect {
                status { isOk() }
                content { contentTypeCompatibleWith(MediaType.APPLICATION_JSON) }
                jsonPath("$.service") { value("jcp-backend-service") }
                jsonPath("$.status") { value("running") }
                jsonPath("$.endpoints") { isArray() }
                jsonPath("$.endpoints[0]") { value("/api/health") }
            }
    }
}
