package com.keyreative.porta.display

import java.io.DataInputStream

internal fun readVideoConfiguration(input: DataInputStream, waiting: (String) -> Unit): StreamConfig {
    while (true) {
        val codec = input.readUnsignedByte()
        val width = input.readUnsignedShort()
        val height = input.readUnsignedShort()
        if (codec != 0) {
            require(codec in 1..2 && width in 2..1920 && height in 2..1200)
            return StreamConfig(codec, width, height)
        }
        require(width == 0)
        waiting(when (height) {
            1 -> "Mac is locked\nUnlock on your Mac to resume"
            2 -> "Waiting for your Mac session"
            else -> throw IllegalArgumentException("Unknown host status")
        })
    }
}
