//
//  File:      identity.go
//  Created:   2027-01-02
//  Updated:   2027-01-02
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The machine id an agent sends: made from the system's own identifier, which itself
//             never leaves the machine.
//  Notes:     machine-id(5) calls /etc/machine-id confidential and asks applications to send a hash
//             keyed by it instead; this is the way sd_id128_get_machine_app_specific does it. The Mac
//             agent does the same (MachineIdentity.swift), and both are tested with one vector.
//             Changing the key or the length gives every machine a new id.
//
package collect

import (
	"crypto/hmac"
	"crypto/sha256"
	"encoding/hex"
)

// machineIDPurpose keeps this id apart from one another application makes from the same identifier.
const machineIDPurpose = "ai.calidalab.SiliconScope.machine-id"

// publishedID is the id to send for a machine whose system identifier is systemID: 32 hex digits,
// always the same for the same machine, and no way back to systemID.
func publishedID(systemID string) string {
	mac := hmac.New(sha256.New, []byte(systemID))
	mac.Write([]byte(machineIDPurpose))
	return hex.EncodeToString(mac.Sum(nil)[:16])
}
