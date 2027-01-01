//
//  File:      AddMachineSheet.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Adds a machine, or pairs one that was found on the network. A pairing link fills in everything;
//             without one, an address and a token can be typed. Counterpart of AddMachineView.swift.
//  Notes:     The link's name is the machine's pairing key and can't be edited here, but its address can: a Mac
//             prints its home address, and reaching it from outside needs its Tailscale one. The token is a secret,
//             so it is never shown, only whether there is one.
//
package ai.calidalab.siliconscope.ui

import android.content.ClipboardManager
import android.content.Context
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import ai.calidalab.siliconscope.R
import ai.calidalab.siliconscope.fleet.FleetAddress
import ai.calidalab.siliconscope.fleet.FleetEntry
import ai.calidalab.siliconscope.fleet.FleetPoller
import ai.calidalab.siliconscope.fleet.PairingLink
import ai.calidalab.siliconscope.fleet.Tailnet

/** What has been filled in. [machine]: the listed machine to pair, or null to add one. */
private class AddForm(val machine: FleetEntry?, link: PairingLink?) {
    var pasted by mutableStateOf("")   // a pairing link, or just the token when pairing
    var link by mutableStateOf(link)
    var host by mutableStateOf(link?.host.orEmpty())
    var port by mutableStateOf((link?.port ?: PairingLink.DEFAULT_PORT).toString())
    var name by mutableStateOf("")
    var token by mutableStateOf("")

    private val portNumber get() = port.trim().toIntOrNull()?.takeIf { it in 1..65_535 }
    val isForAnotherMachine get() = machine != null && link != null && machine.pairingKey != link?.name
    val canCommit
        get() = if (link == null && machine != null) pasted.isNotBlank()
        else host.isNotBlank() && portNumber != null && !isForAnotherMachine

    fun paste(text: String) {
        pasted = text
        PairingLink.parse(text)?.let(::absorb)
    }

    fun absorb(parsed: PairingLink) {
        link = parsed
        host = parsed.host
        port = parsed.port.toString()
    }

    fun commit(poller: FleetPoller) {
        val link = link
        val host = host.trim()
        val port = portNumber
        if (link != null && port != null) {
            poller.apply(link.copy(host = host, port = port))
        } else if (machine != null) {
            poller.pair(machine.pairingKey, pasted.trim())
        } else if (port != null) {
            val name = name.trim().ifEmpty { host }
            val token = token.trim()
            if (token.isEmpty()) poller.add(FleetAddress(name, host, port))
            else poller.apply(PairingLink(name, host, port, token))
        }
    }
}

@Composable
fun AddMachineSheet(poller: FleetPoller, machine: FleetEntry?, link: PairingLink?, onClosed: () -> Unit) {
    val form = remember { AddForm(machine, link) }
    var isScanning by remember { mutableStateOf(false) }
    val title = when {
        isScanning -> "Scan QR code"
        machine == null -> "Add machine"
        else -> "Pair ${machine.displayName}"
    }
    Sheet(
        title, onClosed, Palette.sheet,
        left = SheetButton("Cancel") { close -> if (isScanning) isScanning = false else close() },
        right = if (isScanning) null
        else SheetButton(if (machine == null) "Add" else "Pair", form.canCommit, isStrong = true) { close -> form.commit(poller); close() },
    ) { close ->
        if (isScanning) {
            BackHandler { isScanning = false }
            ScanCode { scanned ->
                isScanning = false
                form.absorb(scanned)
                // Pointing the camera at the code is the yes. A link for another machine is shown instead.
                if (form.canCommit) {
                    form.commit(poller)
                    close()
                }
            }
        } else {
            Column(Modifier.imePadding().verticalScroll(rememberScrollState()).padding(horizontal = 16.dp).padding(top = 6.dp).navigationBarsPadding()) {
                val read = form.link
                if (read != null) {
                    LinkSection(form, read)
                    FormSection("Address", addressFooter(form.host), { HostField(form) }, { PortField(form) })
                } else {
                    FormSection(
                        footer = "SiliconScope on a Mac shows the code: for that Mac in Settings, under Share this Mac to Fleet, and for the " +
                            "machines paired with it in the Devices list, with a right-click.",
                        rows = arrayOf({ FormButton("Scan QR code", R.drawable.ic_scan) { isScanning = true } }),
                    )
                    PasteSection(form)
                    if (machine == null) TypedSection(form)
                }
            }
        }
    }
}

@Composable
private fun PasteSection(form: AddForm) {
    val context = LocalContext.current
    val isNew = form.machine == null
    FormSection(
        "Pairing link",
        if (isNew) "The agent installer prints it. It contains the machine's token, so treat it like a password."
        else "The agent installer prints a link. For a Mac that shares from the SiliconScope app, copy the token in its Settings. Treat either like a password.",
        { FormField(if (isNew) "sscope://pair?…" else "Pairing link or token", form.pasted, form::paste, keyboard = KeyboardType.Ascii) },
        { FormButton("Paste") { clipboardText(context)?.let(form::paste) } },
    )
}

@Composable
private fun LinkSection(form: AddForm, link: PairingLink) = FormSection(
    "Pairing link", null,
    {
        Line("Machine", Type.system(17f), Palette.secondary, Modifier.weight(1f))
        Line(link.name, Type.system(17f), Color.White)
    },
    {
        if (form.isForAnotherMachine) Line("This link is for another machine.", Type.system(17f), Palette.critical, minScale = 0.8f)
        else {
            Icon(R.drawable.ic_verified, Palette.good, 22.dp)
            Line("The link includes the token", Type.system(17f), Palette.good, minScale = 0.8f)
        }
    },
    { FormButton("Use another link") { form.link = null; form.pasted = "" } },
)

@Composable
private fun TypedSection(form: AddForm) = FormSection(
    "Or enter it yourself",
    "Use the name the machine shows on your home network, if it is listed there too, so it stays one machine.",
    { HostField(form) },
    { PortField(form) },
    { FormField("Name (optional)", form.name, { form.name = it }) },
    { FormField("Token", form.token, { form.token = it }, isSecret = true) },
)

@Composable
private fun RowScope.HostField(form: AddForm) =
    FormField("100.x… or a name", form.host, { form.host = it }, label = "Host", keyboard = KeyboardType.Uri)

@Composable
private fun RowScope.PortField(form: AddForm) =
    FormField("7799", form.port, { form.port = it }, label = "Port", keyboard = KeyboardType.Number)

private fun addressFooter(host: String) =
    if (Tailnet.contains(host.trim())) "A Tailscale address: it works anywhere while Tailscale is on."
    else "An address at home works only there. A machine on Tailscale with an up-to-date agent also tells this phone its " +
        "Tailscale address, which is used when you are away. Otherwise enter that address (100.x…) here."

private fun clipboardText(context: Context): String? =
    context.getSystemService(ClipboardManager::class.java).primaryClip?.takeIf { it.itemCount > 0 }?.getItemAt(0)?.coerceToText(context)?.toString()
