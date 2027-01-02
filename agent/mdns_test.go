//
//  File:      mdns_test.go
//  Created:   2027-01-02
//  Updated:   2027-01-02
//  Developer: Kennt Kim / Calida Lab
//  Overview:  What the agent tells the whole network about its machine, without a token.
//  Notes:     A new record has to be added here too. Ask first whether everyone may read it.
//
package main

import (
	"slices"
	"testing"

	"github.com/kennss/SiliconScope/agent/collect"
)

func TestTXTRecordsLeaveOutTheMachineID(t *testing.T) {
	s := collect.MachineMetrics{MachineID: "m", Hostname: "box", OS: "Ubuntu", GPUs: []collect.GPU{{Name: "RTX 3090"}}}
	want := []string{"host=box", "gpu=RTX 3090", "os=Ubuntu", "ver=" + agentVersion, "secure=1", "fp=f"}
	if got := txtRecords(s, "f"); !slices.Equal(got, want) {
		t.Errorf("txtRecords = %q, want %q", got, want)
	}
}
