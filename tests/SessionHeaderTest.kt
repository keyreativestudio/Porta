package com.keyreative.porta.display

import java.io.ByteArrayInputStream
import java.io.DataInputStream
import java.io.EOFException
import java.io.File

fun main(args: Array<String>) {
    fun parse(bytes: ByteArray, wait: (String) -> Unit = {}) =
        readVideoConfiguration(DataInputStream(ByteArrayInputStream(bytes)), wait)

    val messages = mutableListOf<String>()
    val cfg = parse(File(args.single()).readBytes()) { messages.add(it) }
    check(cfg.codec == 1 && cfg.width == 1920 && cfg.height == 1200)
    check(messages.size == 3 && messages[0].startsWith("Mac is locked") && messages[0] == messages[1])
    check(messages[2] == "Waiting for your Mac session")
    val legacy = parse(byteArrayOf(2, 7, -128, 4, 56)) { error("Unexpected wait state") }
    check(legacy.width == 1920 && legacy.height == 1080)
    check(runCatching { parse(byteArrayOf(0,0,0,0,1)) }.exceptionOrNull() is EOFException)
    check(runCatching { parse(byteArrayOf(0,0,0,0,99)) }.exceptionOrNull() is IllegalArgumentException)
    check(runCatching { parse(byteArrayOf(0,0,1,0,1)) }.exceptionOrNull() is IllegalArgumentException)
    println("Android lock status, heartbeat, same-stream resume, legacy video and invalid headers passed")
}
