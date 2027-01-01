//
//  File:      ThermalLimits.swift
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The temperatures at which a die is worth a second look. One definition for the throttle
//             detectors (SiliconScopeCore, as `MetricsEngine.Thermal`) and the temperature colours of both
//             apps: two copies of a number like this drift, and then the app disagrees with itself about
//             what "hot" means.
//  Notes:     Not a linear share of anything: an Apple-Silicon die idles in the 40s and works comfortably
//             into the 70s, so 80 °C is where a reading starts to mean something and 95 °C is where it is
//             the story.
//

public enum ThermalLimits {
    public static let warnCelsius: Double = 80
    public static let criticalCelsius: Double = 95
}
