//
//  File:      WireList.kt
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  A wire array that decodes `null`, or something unreadable, as empty instead of failing the
//             whole payload. The Kotlin counterpart of DefaultEmpty.swift.
//  Notes:     Go marshals a nil slice as `null`, and an agent on a machine without an NVIDIA GPU once sent
//             "gpus": null, which took that machine offline in the viewer (#33). Agents in the field are not
//             updated with the viewer, so the viewer is the tolerant side. An absent key is covered by the
//             property's own default value.
//
package ai.calidalab.siliconscope.fleet

import kotlinx.serialization.KSerializer
import kotlinx.serialization.Serializable
import kotlinx.serialization.SerializationException
import kotlinx.serialization.builtins.ListSerializer
import kotlinx.serialization.descriptors.SerialDescriptor
import kotlinx.serialization.encoding.Decoder
import kotlinx.serialization.encoding.Encoder
import kotlinx.serialization.json.JsonDecoder

typealias WireList<T> = @Serializable(WireListSerializer::class) List<T>

class WireListSerializer<T>(element: KSerializer<T>) : KSerializer<List<T>> {
    private val list = ListSerializer(element)
    override val descriptor: SerialDescriptor = list.descriptor

    override fun deserialize(decoder: Decoder): List<T> {
        val json = decoder as? JsonDecoder ?: return list.deserialize(decoder)
        val value = json.decodeJsonElement()
        return try {
            json.json.decodeFromJsonElement(list, value)
        } catch (_: SerializationException) {
            emptyList()
        } catch (_: IllegalArgumentException) {
            emptyList()
        }
    }

    override fun serialize(encoder: Encoder, value: List<T>) = list.serialize(encoder, value)
}
