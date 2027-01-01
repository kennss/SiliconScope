//
//  File:      thermal.go
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  How warm the processor and the memory modules are, from the kernel's sensor drivers (hwmon).
//  Notes:     Readable by anyone: no root, no lm-sensors. Only the chips named below are read — asking an NVMe
//             drive for its temperature sends it a command, and a board's unlabelled sensors say nothing.
//             Memory modules report only where a driver for their sensor is loaded: jc42 (DDR4), spd5118
//             (DDR5). GPUs report their own temperature (collector.go). A virtual machine has none of these, and
//             then the whole block is absent. Plain file reads, so this builds (and is tested) everywhere.
//
package collect

import (
	"os"
	"path/filepath"
	"sort"
	"strconv"
	"strings"
)

const hwmonRoot = "/sys/class/hwmon"

// cpuChips are the hwmon drivers of processors: Intel, AMD (in the kernel, and the out-of-tree
// zenpower), and the SoCs of ARM boards such as the Raspberry Pi.
var cpuChips = map[string]bool{
	"coretemp": true, "k10temp": true, "zenpower": true, "cpu_thermal": true, "soc_thermal": true,
}

var memoryChips = map[string]bool{"jc42": true, "spd5118": true}

// readThermal reads the processor's and the memory modules' sensors, or nil when there are none.
func readThermal(root string) *Thermal {
	chips, _ := filepath.Glob(filepath.Join(root, "hwmon*"))
	// hwmon10 after hwmon9, so modules keep their order.
	sort.Slice(chips, func(i, j int) bool { return trailingNumber(chips[i]) < trailingNumber(chips[j]) })
	var cpu, memory []Sensor
	for _, chip := range chips {
		name := strings.TrimSpace(readText(filepath.Join(chip, "name")))
		switch {
		case cpuChips[name]:
			cpu = append(cpu, chipSensors(chip, name)...)
		case memoryChips[name]:
			for _, s := range chipSensors(chip, name) {
				s.Name = "DIMM " + strconv.Itoa(len(memory)+1)
				memory = append(memory, s)
			}
		}
	}
	cpu = withoutControlTemperature(cpu)
	if len(cpu) == 0 && len(memory) == 0 {
		return nil
	}
	t := &Thermal{Sensors: []SensorGroup{}}
	if len(cpu) > 0 {
		// The driver's first sensor is the whole package; the rest are its cores or dies.
		whole, hottest := cpu[0].Celsius, cpu[0].Celsius
		for _, s := range cpu {
			hottest = max(hottest, s.Celsius)
		}
		t.CPUCelsius, t.CPUMaxCelsius = &whole, &hottest
		t.Sensors = append(t.Sensors, SensorGroup{Category: "CPU", Sensors: cpu})
	}
	if len(memory) > 0 {
		t.Sensors = append(t.Sensors, SensorGroup{Category: "Memory", Sensors: memory})
	}
	return t
}

// chipSensors reads every temperature of one hwmon chip, in the driver's order.
func chipSensors(chip, driver string) []Sensor {
	inputs, _ := filepath.Glob(filepath.Join(chip, "temp*_input"))
	sort.Slice(inputs, func(i, j int) bool { return sensorNumber(inputs[i]) < sensorNumber(inputs[j]) })
	var sensors []Sensor
	for _, input := range inputs {
		milli, err := strconv.Atoi(strings.TrimSpace(readText(input)))
		celsius := float64(milli) / 1000
		// A sensor that isn't wired up reads 0, or the end of its range.
		if err != nil || celsius <= 0 || celsius >= 125 {
			continue
		}
		label := strings.TrimSpace(readText(strings.TrimSuffix(input, "_input") + "_label"))
		if label == "" {
			label = "CPU"
		}
		sensors = append(sensors, Sensor{
			RawName: driver + "/" + strings.TrimSuffix(filepath.Base(input), "_input"),
			Name:    label,
			Celsius: round1(celsius),
		})
	}
	return sensors
}

// withoutControlTemperature drops AMD's Tctl where the real die temperature is there too: Tctl is
// what the fans are run by, and on some Ryzen and Threadripper models it is 10–27 °C above the die.
func withoutControlTemperature(sensors []Sensor) []Sensor {
	hasDie := false
	for _, s := range sensors {
		hasDie = hasDie || s.Name == "Tdie"
	}
	if !hasDie {
		return sensors
	}
	var kept []Sensor
	for _, s := range sensors {
		if s.Name != "Tctl" {
			kept = append(kept, s)
		}
	}
	return kept
}

func readText(path string) string {
	b, err := os.ReadFile(path)
	if err != nil {
		return ""
	}
	return string(b)
}

// trailingNumber is the 12 of ".../hwmon12".
func trailingNumber(path string) int {
	base := filepath.Base(path)
	n, _ := strconv.Atoi(strings.TrimLeft(base, "abcdefghijklmnopqrstuvwxyz"))
	return n
}

// sensorNumber is the 3 of ".../temp3_input".
func sensorNumber(path string) int {
	return trailingNumber(strings.TrimSuffix(path, "_input"))
}
