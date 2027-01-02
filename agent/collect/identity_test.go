//
//  File:      identity_test.go
//  Created:   2027-01-02
//  Updated:   2027-01-02
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The machine id sent is the agreed hash of the system's identifier.
//  Notes:     The expected value was computed with Python's hmac. MachineIdentityTests.swift has the
//             same one, so the Mac and Go agents can't drift apart.
//
package collect

import "testing"

func TestPublishedID(t *testing.T) {
	const want = "9399cddd920ff333d6342bc581c2489e"
	if got := publishedID("0123456789abcdef0123456789abcdef"); got != want {
		t.Errorf("publishedID = %q, want %q", got, want)
	}
}
