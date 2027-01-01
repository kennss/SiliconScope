//
//  File:      SiliconScopeApp.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The process: it holds the one FleetModel.
//  Notes:     Created on first use, from MainActivity.
//
package ai.calidalab.siliconscope

import android.app.Application

class SiliconScopeApp : Application() {
    val fleet by lazy { FleetModel(this) }
}
