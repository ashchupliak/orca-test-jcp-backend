package com.jetbrains.jcp.backend

import com.jetbrains.jcp.backend.controller.HealthController
import com.jetbrains.jcp.backend.controller.RootController
import org.junit.jupiter.api.Test
import org.springframework.beans.factory.annotation.Autowired
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest
import org.springframework.test.web.servlet.MockMvc
import org.springframework.test.web.servlet.get

@WebMvcTest(controllers = [HealthController::class, RootController::class])
class CapabilityProbeTest {

    @Autowired
    lateinit var mockMvc: MockMvc

    @Test
    fun `GET slash returns service info`() {
        mockMvc.get("/").andExpect {
            status { isOk() }
            jsonPath("$.service") { value("jcp-backend-service") }
            jsonPath("$.status") { value("running") }
            jsonPath("$.endpoints") { isArray() }
        }
    }

    @Test
    fun `GET api-health returns UP status`() {
        mockMvc.get("/api/health").andExpect {
            status { isOk() }
            jsonPath("$.status") { value("UP") }
            jsonPath("$.service") { value("jcp-backend-service") }
            jsonPath("$.timestamp") { exists() }
            jsonPath("$.version") { value("1.0.0-SNAPSHOT") }
        }
    }

    @Test
    fun `GET api-ping returns pong`() {
        mockMvc.get("/api/ping").andExpect {
            status { isOk() }
            jsonPath("$.message") { value("pong") }
        }
    }
}
