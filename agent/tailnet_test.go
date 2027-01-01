//
//  File:      tailnet_test.go
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The address an agent says it is reached at over Tailscale, and that adding it leaves the rest
//             of the /metrics body as it was.
//  Notes:     TestTailnetIPHere only logs what this machine has: run it with -v on a machine to check.
//

package main

import (
	"context"
	"encoding/json"
	"net/netip"
	"testing"

	"github.com/kennss/SiliconScope/agent/collect"
)

func TestTailnetAddress(t *testing.T) {
	ip := netip.MustParseAddr("100.101.102.103")
	for _, c := range []struct {
		listen string
		ip     netip.Addr
		want   string
	}{
		{":7799", ip, "100.101.102.103:7799"},
		{"0.0.0.0:9000", ip, "100.101.102.103:9000"},
		{"[::]:7799", ip, "100.101.102.103:7799"},
		{"100.101.102.103:7799", ip, "100.101.102.103:7799"},
		{"192.168.0.9:7799", ip, ""}, // it doesn't answer at the tailnet address
		{"127.0.0.1:7799", ip, ""},
		{":7799", netip.Addr{}, ""},
		{"nonsense", ip, ""},
	} {
		if got := tailnetAddress(c.listen, c.ip); got != c.want {
			t.Errorf("tailnetAddress(%q, %v) = %q, want %q", c.listen, c.ip, got, c.want)
		}
	}
}

func TestParseTailnetIP(t *testing.T) {
	for out, want := range map[string]string{
		"100.101.102.103\n":                          "100.101.102.103",
		"100.101.102.103\nfd7a:115c:a1e0::1\n":       "100.101.102.103",
		"192.168.0.9\n":                              "invalid IP",
		"no current Tailscale IPs; state: Stopped\n": "invalid IP",
		"": "invalid IP",
	} {
		if got := parseTailnetIP(out).String(); got != want {
			t.Errorf("parseTailnetIP(%q) = %s, want %s", out, got, want)
		}
	}
}

func TestServedKeepsTheSampleFlat(t *testing.T) {
	sample := collect.MachineMetrics{MachineID: "m", Hostname: "box", GPUs: []collect.GPU{}, Disks: []collect.Disk{}}
	keys := func(v any) map[string]any {
		data, err := json.Marshal(v)
		if err != nil {
			t.Fatal(err)
		}
		var m map[string]any
		if err := json.Unmarshal(data, &m); err != nil {
			t.Fatal(err)
		}
		return m
	}
	plain, off, on := keys(sample), keys(served{MachineMetrics: sample}), keys(served{sample, "100.101.102.103:7799"})
	if len(off) != len(plain) {
		t.Errorf("off a tailnet the body has %d keys, want the sample's %d", len(off), len(plain))
	}
	if on["tailnetAddress"] != "100.101.102.103:7799" || on["hostname"] != "box" || len(on) != len(plain)+1 {
		t.Errorf("unexpected body: %v", on)
	}
}

func TestTailnetIPHere(t *testing.T) {
	t.Logf("interface: %v, command: %v", tailnetInterfaceIP(), tailnetCommandIP(context.Background()))
}
