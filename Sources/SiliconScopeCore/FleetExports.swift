//
//  File:      FleetExports.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Re-exports SiliconScopeFleet, so `import SiliconScopeCore` still brings in the types
//             that used to be declared here (MachineMetrics, PowerSample, BandwidthSample, …).
//  Notes:     Core's own public types are built from them (SystemSnapshot holds a PowerSample), so
//             anyone using Core needs both modules. Re-exporting keeps code outside this package that
//             links Core (docs/library.md) compiling without a second import.
//
@_exported import SiliconScopeFleet
