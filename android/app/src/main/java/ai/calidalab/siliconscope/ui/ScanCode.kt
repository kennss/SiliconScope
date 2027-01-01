//
//  File:      ScanCode.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Reads a pairing link off a screen with the camera: the QR code the Mac app shows for a machine.
//             Counterpart of ScanCodeView.swift.
//  Notes:     The camera runs only while this is on screen. Another QR code than a pairing link is said to be one,
//             and scanning goes on.
//
package ai.calidalab.siliconscope.ui

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.util.Size
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts.RequestPermission
import androidx.camera.compose.CameraXViewfinder
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.Preview
import androidx.camera.core.SurfaceRequest
import androidx.camera.core.resolutionselector.AspectRatioStrategy
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.lifecycle.awaitInstance
import androidx.camera.viewfinder.core.ImplementationMode
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.LocalLifecycleOwner
import ai.calidalab.siliconscope.fleet.PairingLink
import java.util.concurrent.Executors
import kotlinx.coroutines.awaitCancellation

private enum class CameraState { ASKING, READY, REFUSED, MISSING }

@Composable
fun ScanCode(onLink: (PairingLink) -> Unit) {
    val context = LocalContext.current
    val haptics = LocalHapticFeedback.current
    var sawOtherCode by remember { mutableStateOf(false) }
    var camera by remember {
        mutableStateOf(
            when {
                !context.packageManager.hasSystemFeature(PackageManager.FEATURE_CAMERA_ANY) -> CameraState.MISSING
                mayUseCamera(context) -> CameraState.READY
                else -> CameraState.ASKING
            },
        )
    }
    val permission = rememberLauncherForActivityResult(RequestPermission()) { camera = if (it) CameraState.READY else CameraState.REFUSED }
    LaunchedEffect(Unit) { if (camera == CameraState.ASKING) permission.launch(Manifest.permission.CAMERA) }

    Box(Modifier.fillMaxSize().background(Palette.bg).clipToBounds(), Alignment.Center) {
        when (camera) {
            CameraState.ASKING -> {}
            CameraState.READY -> {
                CodeReader(onMissing = { camera = CameraState.MISSING }) { code ->
                    val link = PairingLink.parse(code)
                    if (link == null) sawOtherCode = true else {
                        haptics.performHapticFeedback(HapticFeedbackType.Confirm)
                        onLink(link)
                    }
                }
                Paragraph(
                    if (sawOtherCode) "That code isn't a pairing link." else "Point the camera at the QR code SiliconScope shows on the Mac.",
                    Type.system(15f), Palette.text,
                    Modifier.align(Alignment.BottomCenter).navigationBarsPadding().padding(16.dp)
                        .background(Palette.bg.copy(alpha = 0.8f), RoundedCornerShape(Radius.card)).padding(Space.card),
                    align = TextAlign.Center,
                )
            }
            CameraState.REFUSED -> Message("SiliconScope isn't allowed to use the camera.", "Open Settings") { openSettings(context) }
            CameraState.MISSING -> Message("This device has no camera to scan with. Paste the pairing link instead.")
        }
    }
}

private fun mayUseCamera(context: Context) = context.checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED

@Composable
private fun Message(text: String, action: String? = null, perform: () -> Unit = {}) {
    Column(Modifier.padding(16.dp), Arrangement.spacedBy(Space.section), Alignment.CenterHorizontally) {
        Paragraph(text, Type.system(17f), Palette.text, align = TextAlign.Center)
        if (action != null) Line(action, Type.system(17f), Palette.accent, Modifier.tap(onClick = perform).semantics { role = Role.Button })
    }
}

/** The camera's picture, reporting each QR code that comes into it. */
@Composable
private fun CodeReader(onMissing: () -> Unit, onCode: (String) -> Unit) {
    val context = LocalContext.current
    val view = LocalView.current
    val owner = LocalLifecycleOwner.current
    val report by rememberUpdatedState(onCode)
    var surface by remember { mutableStateOf<SurfaceRequest?>(null) }
    val preview = remember { Preview.Builder().build().apply { setSurfaceProvider { surface = it } } }

    // The activity handles rotation itself, so the camera has to be told which way up the picture is now.
    LocalConfiguration.current
    SideEffect { view.display?.let { preview.targetRotation = it.rotation } }

    LaunchedEffect(owner) {
        val provider = ProcessCameraProvider.awaitInstance(context)
        val camera = listOf(CameraSelector.DEFAULT_BACK_CAMERA, CameraSelector.DEFAULT_FRONT_CAMERA).firstOrNull(provider::hasCamera)
        if (camera == null) {
            onMissing()
            return@LaunchedEffect
        }
        val thread = Executors.newSingleThreadExecutor()
        // A link with its token makes a fine pattern, which has to be read from a comfortable distance too. 16:9 leaves out
        // only what an upright phone doesn't show either, and has sizes between 1920 and the whole sensor's.
        val sizes = ResolutionSelector.Builder()
            .setAspectRatioStrategy(AspectRatioStrategy.RATIO_16_9_FALLBACK_AUTO_STRATEGY)
            .setResolutionStrategy(ResolutionStrategy(Size(2560, 1440), ResolutionStrategy.FALLBACK_RULE_CLOSEST_LOWER_THEN_HIGHER))
            .build()
        val analysis = ImageAnalysis.Builder().setResolutionSelector(sizes).build()
        analysis.setAnalyzer(thread, CodeAnalyzer { code -> view.post { report(code) } })
        try {
            provider.bindToLifecycle(owner, camera, preview, analysis)
            awaitCancellation()
        } finally {
            provider.unbind(preview, analysis)
            thread.shutdown()
        }
    }
    // Drawn with the rest of the sheet, so that it moves with it and keeps its corners.
    surface?.let { CameraXViewfinder(it, Modifier.fillMaxSize(), ImplementationMode.EMBEDDED) }
}
