//
//  File:      MachineMetricsTest.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  That real payloads decode, older and newer than this app, and that nothing unreadable in one takes
//             the machine off the screen.
//  Notes:     See WireList about null arrays (#33).
//
package ai.calidalab.siliconscope.fleet

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class MachineMetricsTest {
    @Test fun aGpuBoxDecodes() {
        val m = decode(sample("linux-gpu"))   // has keys this app does not know
        assertEquals("gpu-box", m.hostname)
        assertEquals(listOf("whisper", "ollama"), m.gpus.single().processes.map { it.displayName })
        assertEquals(61.1, m.celsius(SensorCategory.CPU)!!, 0.0)
        assertEquals(42.0, m.celsius(SensorCategory.MEMORY)!!, 0.0)
        assertNull(m.apple)
        assertNull(m.io)
    }

    @Test fun aMacDecodes() {
        val m = decode(sample("mac"))
        assertEquals("2E+8P", m.cpu.levels!!.summary)
        assertEquals(listOf(SensorCategory.CPU, SensorCategory.GPU, SensorCategory.MEMORY, SensorCategory.BATTERY), m.sensorGroups.map { it.category })
        assertEquals("1546 / 1636 rpm", m.fansText)
        assertEquals(AIRuntimeKind.OLLAMA, m.aiRuntime!!.running.single().kind)
    }

    @Test fun aNullArrayIsEmpty() {
        val m = decode(sample("nas"))
        assertTrue(m.gpus.isEmpty())
        assertEquals(0, m.containers!!.size)
        assertNull(m.processes)
    }

    @Test fun anUnreadableArrayIsEmptyToo() {
        val m = decode(sample("nas").replace("\"gpus\": null", "\"gpus\": [{\"index\": \"zero\"}]"))
        assertTrue(m.gpus.isEmpty())
    }

    @Test fun theProjectNamesAPythonProcess() {
        fun name(path: String) = FleetGPUProc(1, path, 0).displayName
        assertEquals("ComfyUI", name("/home/me/ComfyUI/venv/bin/python"))
        assertEquals("whisper-bench", name("/opt/whisper-bench/bin/python3"))
        assertEquals("python3", name("/usr/bin/python3"))
        assertEquals("python3", name("/usr/local/bin/python3"))
        assertEquals("ollama", name("/usr/local/bin/ollama"))
    }
}
