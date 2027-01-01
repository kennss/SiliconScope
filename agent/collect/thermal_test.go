//
//  File:      thermal_test.go
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Tests for reading processor and memory temperatures from a made-up /sys/class/hwmon.
//  Notes:     The Intel tree is what an i9-9900K with four DDR4 modules has.
//
package collect

import (
	"os"
	"path/filepath"
	"reflect"
	"strconv"
	"strings"
	"testing"
)

// hwmon writes a tree of chips: file name → content, as the kernel lays them out.
func hwmon(t *testing.T, chips map[string]map[string]string) string {
	t.Helper()
	root := t.TempDir()
	for chip, files := range chips {
		dir := filepath.Join(root, chip)
		if err := os.Mkdir(dir, 0o755); err != nil {
			t.Fatal(err)
		}
		for name, content := range files {
			if err := os.WriteFile(filepath.Join(dir, name), []byte(content+"\n"), 0o644); err != nil {
				t.Fatal(err)
			}
		}
	}
	return root
}

// flat is "CPU: Package id 0 42, Core 0 33" for each group.
func flat(th *Thermal) []string {
	var out []string
	for _, g := range th.Sensors {
		var parts []string
		for _, s := range g.Sensors {
			parts = append(parts, s.Name+" "+strconv.FormatFloat(s.Celsius, 'f', -1, 64))
		}
		out = append(out, g.Category+": "+strings.Join(parts, ", "))
	}
	return out
}

func TestIntelPackageCoresAndMemoryModules(t *testing.T) {
	th := readThermal(hwmon(t, map[string]map[string]string{
		"hwmon0":  {"name": "nvme", "temp1_input": "38850", "temp1_label": "Composite"},
		"hwmon2":  {"name": "coretemp", "temp1_input": "42000", "temp1_label": "Package id 0", "temp2_input": "33000", "temp2_label": "Core 0", "temp10_input": "43000", "temp10_label": "Core 8"},
		"hwmon9":  {"name": "jc42", "temp1_input": "37000"},
		"hwmon10": {"name": "jc42", "temp1_input": "41250"},
	}))
	want := []string{"CPU: Package id 0 42, Core 0 33, Core 8 43", "Memory: DIMM 1 37, DIMM 2 41.3"}
	if got := flat(th); !reflect.DeepEqual(got, want) {
		t.Errorf("got %v, want %v", got, want)
	}
	if *th.CPUCelsius != 42 || *th.CPUMaxCelsius != 43 {
		t.Errorf("cpu %v, max %v", *th.CPUCelsius, *th.CPUMaxCelsius)
	}
}

func TestAMDControlTemperatureGivesWayToTheDie(t *testing.T) {
	th := readThermal(hwmon(t, map[string]map[string]string{
		"hwmon0": {"name": "k10temp", "temp1_input": "87000", "temp1_label": "Tctl", "temp2_input": "60000", "temp2_label": "Tdie"},
	}))
	if *th.CPUCelsius != 60 || *th.CPUMaxCelsius != 60 {
		t.Errorf("cpu %v, max %v, want the die's 60", *th.CPUCelsius, *th.CPUMaxCelsius)
	}
	// Most Ryzens have only Tctl, and there it is the die.
	th = readThermal(hwmon(t, map[string]map[string]string{
		"hwmon0": {"name": "k10temp", "temp1_input": "55500", "temp1_label": "Tctl"},
	}))
	if *th.CPUCelsius != 55.5 {
		t.Errorf("cpu %v, want 55.5", *th.CPUCelsius)
	}
}

func TestUnlabelledBoardSensor(t *testing.T) {
	th := readThermal(hwmon(t, map[string]map[string]string{"hwmon0": {"name": "cpu_thermal", "temp1_input": "48312"}}))
	if got := flat(th); !reflect.DeepEqual(got, []string{"CPU: CPU 48.3"}) {
		t.Errorf("got %v", got)
	}
}

func TestNoSensorsIsAbsentNotZero(t *testing.T) {
	if th := readThermal(t.TempDir()); th != nil {
		t.Errorf("empty tree: %+v", th)
	}
	dead := hwmon(t, map[string]map[string]string{"hwmon0": {"name": "coretemp", "temp1_input": "0", "temp2_input": "junk"}})
	if th := readThermal(dead); th != nil {
		t.Errorf("unwired sensors: %+v", th)
	}
}
