package com.keyreative.porta.display

import android.media.MediaCodecInfo
import android.media.MediaCodecList
import android.util.Log

data class StreamConfig(val codec: Int, val width: Int, val height: Int, val streamId: Long = 1)
data class VideoFrame(val frameId: Long, val buffer: ByteArray, val keyframe: Boolean) {
    val streamId = 1L
    val ptsUs = 0L
    val dataOffset = 0
    val dataLength get() = buffer.size
}
object DeviceCaps {
    fun mimeOf(codec: Int) = if (codec == 1) "video/hevc" else "video/avc"
    private val choices by lazy {
        val list = MediaCodecList(MediaCodecList.REGULAR_CODECS).codecInfos
        listOf(1, 2).mapNotNull { codec ->
            val mime = mimeOf(codec)
            val best = list.firstOrNull { info ->
                !info.isEncoder && info.isHardwareAccelerated && !info.isAlias &&
                    info.supportedTypes.contains(mime) && runCatching {
                    info.getCapabilitiesForType(mime).videoCapabilities.isSizeSupported(1920, 1200)
                }.getOrDefault(false)
            }
            best?.let { codec to it }
        }.toMap()
    }
    fun decoders(): Map<Int, MediaCodecInfo> = choices
}
object Elog {
    fun i(msg: String) = Log.i("Porta", msg)
    fun w(msg: String) = Log.w("Porta", msg)
    fun e(msg: String) = Log.e("Porta", msg)
}
