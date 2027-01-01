//
//  File:      tailnet.go
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Where this agent is reached over Tailscale, sent with every /metrics answer. A viewer that
//             was paired on the local network learns from it the address that works everywhere else, so
//             the machine doesn't have to be added a second time by its 100.x address.
//  Notes:     Only token holders see it: it is in the answer, not in the mDNS advertisement.
//             The address comes from Tailscale's interface ("tailscale0", "Tailscale" on Windows). Where
//             tailscaled runs without one (--tun=userspace-networking, the Synology package's default),
//             the `tailscale` command is asked instead. 100.64.0.0/10 alone proves nothing: it is also
//             the carriers' shared range (CGNAT), so an address in it on any other interface is ignored.
//

package main

import (
	"context"
	"net"
	"net/netip"
	"os"
	"os/exec"
	"strings"
	"sync/atomic"
	"time"

	"github.com/kennss/SiliconScope/agent/collect"
)

// served is the body of GET /metrics: the sample, and where this agent is reached over Tailscale.
type served struct {
	collect.MachineMetrics
	// "100.101.102.103:7799". Absent when this machine isn't on a tailnet.
	TailnetAddress string `json:"tailnetAddress,omitempty"`
}

// tailnetRefresh is how often the address is looked up again: it changes only when Tailscale is
// started, stopped or signed in elsewhere.
const tailnetRefresh = time.Minute

// synologyTailscale is the command inside Synology's package, which isn't on PATH.
const synologyTailscale = "/var/packages/Tailscale/target/bin/tailscale"

var tailnetRange = netip.MustParsePrefix("100.64.0.0/10")

// tailnetReporter keeps the current address, so a request never waits for a lookup.
type tailnetReporter struct{ current atomic.Value }

func (t *tailnetReporter) address() string {
	s, _ := t.current.Load().(string)
	return s
}

// run looks the address up now and then every tailnetRefresh, until ctx ends. listen is the address
// the server was given.
func (t *tailnetReporter) run(ctx context.Context, listen string) {
	ticker := time.NewTicker(tailnetRefresh)
	defer ticker.Stop()
	for {
		t.current.Store(tailnetAddress(listen, tailnetIP(ctx)))
		select {
		case <-ticker.C:
		case <-ctx.Done():
			return
		}
	}
}

// tailnetAddress is where a server listening on `listen` answers at ip: "" when there is no ip, or when
// the server was told to listen on one other address only.
func tailnetAddress(listen string, ip netip.Addr) string {
	host, port, err := net.SplitHostPort(listen)
	if err != nil || !ip.IsValid() {
		return ""
	}
	if host != "" {
		bound, err := netip.ParseAddr(host)
		if err != nil || (!bound.IsUnspecified() && bound != ip) {
			return ""
		}
	}
	return net.JoinHostPort(ip.String(), port)
}

// tailnetIP is this machine's Tailscale IPv4 address, or the zero Addr when it has none.
func tailnetIP(ctx context.Context) netip.Addr {
	if ip := tailnetInterfaceIP(); ip.IsValid() {
		return ip
	}
	return tailnetCommandIP(ctx)
}

func tailnetInterfaceIP() netip.Addr {
	interfaces, err := net.Interfaces()
	if err != nil {
		return netip.Addr{}
	}
	for _, i := range interfaces {
		if !strings.HasPrefix(strings.ToLower(i.Name), "tailscale") {
			continue
		}
		addrs, err := i.Addrs()
		if err != nil {
			continue
		}
		for _, a := range addrs {
			if p, err := netip.ParsePrefix(a.String()); err == nil && tailnetRange.Contains(p.Addr()) {
				return p.Addr()
			}
		}
	}
	return netip.Addr{}
}

func tailnetCommandIP(ctx context.Context) netip.Addr {
	command, err := exec.LookPath("tailscale")
	if err != nil {
		if _, err := os.Stat(synologyTailscale); err != nil {
			return netip.Addr{}
		}
		command = synologyTailscale
	}
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()
	out, err := exec.CommandContext(ctx, command, "ip", "-4").Output()
	if err != nil { // stopped or signed out
		return netip.Addr{}
	}
	return parseTailnetIP(string(out))
}

// parseTailnetIP reads the address `tailscale ip -4` prints.
func parseTailnetIP(out string) netip.Addr {
	line, _, _ := strings.Cut(strings.TrimSpace(out), "\n")
	ip, err := netip.ParseAddr(strings.TrimSpace(line))
	if err != nil || !tailnetRange.Contains(ip) {
		return netip.Addr{}
	}
	return ip
}
