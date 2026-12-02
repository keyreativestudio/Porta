package com.keyreative.porta.display

import android.app.Activity
import android.graphics.Color
import android.os.Bundle
import android.os.SystemClock
import android.view.*
import android.widget.*
import java.io.*
import java.net.*
import java.util.concurrent.atomic.AtomicBoolean

class Receiver : Activity(), SurfaceHolder.Callback {
    private lateinit var root: FrameLayout
    private lateinit var view: SurfaceView
    private lateinit var panel: LinearLayout
    private lateinit var label: TextView
    private lateinit var reconnect: Button
    private var foreground = false
    private var worker: Link? = null
    private var videoWidth = 0
    private var videoHeight = 0
    @Volatile private var preferAvc = false

    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or WindowManager.LayoutParams.FLAG_SECURE)
        root = FrameLayout(this).apply { setBackgroundColor(Color.BLACK) }
        view = SurfaceView(this)
        root.addView(view, FrameLayout.LayoutParams(-1,-1,Gravity.CENTER))
        panel = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL; gravity = Gravity.CENTER
            setBackgroundColor(Color.rgb(20,25,32))
        }
        label = TextView(this).apply { textSize = 22f; text = "Waiting for Mac"; setTextColor(Color.WHITE) }
        panel.addView(label)
        reconnect = Button(this).apply { text = "Reconnect"; setOnClickListener { restart() } }
        panel.addView(reconnect)
        root.addView(panel, FrameLayout.LayoutParams(-1,-1))
        setContentView(root)
        root.addOnLayoutChangeListener { _,_,_,_,_,_,_,_,_ -> fit() }
        view.holder.addCallback(this)
        fullscreen()
    }
    private fun fullscreen() {
        window.insetsController?.apply {
            hide(WindowInsets.Type.systemBars())
            systemBarsBehavior = WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
        }
    }
    override fun onWindowFocusChanged(focus: Boolean) { super.onWindowFocusChanged(focus); if (focus) fullscreen() }
    override fun onResume() { super.onResume(); foreground = true; start() }
    override fun onPause() { foreground = false; stop(); super.onPause() }
    override fun surfaceCreated(holder: SurfaceHolder) { start() }
    override fun surfaceDestroyed(holder: SurfaceHolder) { stop() }
    override fun surfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) {}
    private fun start() {
        if (!foreground || worker != null || !view.holder.surface.isValid) return
        val link = Link(view.holder.surface)
        worker = link
        Thread(link, "Porta USB").start()
    }
    private fun stop() { val old = worker; worker = null; old?.cancel(); waiting("Waiting for Mac") }
    private fun restart() { stop(); start() }
    private fun waiting(text: String) {
        val locked = text.startsWith("Mac is locked")
        if (locked) {
            panel.setBackgroundResource(resources.getIdentifier("ember_ridge", "drawable", packageName))
        } else {
            panel.setBackgroundColor(Color.rgb(20,25,32))
        }
        label.gravity = Gravity.CENTER
        label.text = text
        reconnect.visibility = if (locked) View.GONE else View.VISIBLE
        panel.visibility = View.VISIBLE
    }
    private fun fit() {
        if (videoWidth <= 0 || root.width <= 0 || root.height <= 0) return
        val factor = minOf(root.width.toDouble()/videoWidth, root.height.toDouble()/videoHeight)
        val w = (videoWidth*factor).toInt(); val h = (videoHeight*factor).toInt()
        if (view.layoutParams.width != w || view.layoutParams.height != h)
            view.layoutParams = FrameLayout.LayoutParams(w,h,Gravity.CENTER)
    }
    private inner class Link(val surface: Surface) : Runnable {
        @Volatile private var running = true
        @Volatile private var socket: Socket? = null
        private var hadFrames = false
        fun cancel() { running = false; runCatching { socket?.close() } }
        private fun ui(action: () -> Unit) = runOnUiThread { if (worker === this && running) action() }

        override fun run() {
            var backoff = 500L
            while (running) {
                val client = Socket()
                socket = client
                try {
                    if (!running) break
                    client.connect(InetSocketAddress("127.0.0.1",43872),1500)
                    client.tcpNoDelay = true; client.soTimeout = 8000
                    ui { waiting("Connecting") }
                    stream(client)
                } catch (e: Exception) {
                    if (running && e !is ConnectException) Elog.w("USB session ended: ${e.javaClass.simpleName}")
                } finally { runCatching { client.close() } }
                if (!running) break
                val state = "Waiting for display service"
                ui { waiting(if (hadFrames && state == "Waiting for display service") "Reconnecting" else state) }
                if (hadFrames) backoff = 500
                hadFrames = false
                SystemClock.sleep(backoff)
                backoff = (backoff*2).coerceAtMost(4000)
            }
        }
        private fun stream(client: Socket) {
            val input = DataInputStream(BufferedInputStream(client.getInputStream(),128*1024))
            val output = client.getOutputStream()
            val challenge = ByteArray(36).also(input::readFully)
            require(String(challenge,0,4,Charsets.US_ASCII) == "KD01")
            val choice = if (!preferAvc && DeviceCaps.decoders().containsKey(1)) 1 else 2
            val sig = Identity.sign(challenge + choice.toByte())
            output.write(byteArrayOf(choice.toByte(),sig.size.toByte()) + sig)
            val cfg = readVideoConfiguration(input) { message ->
                ui { waiting(message) }
                output.write(3)
            }
            ui { videoWidth=cfg.width; videoHeight=cfg.height; fit() }
            fun control(n: Int) {
                synchronized(output) { try { output.write(n) } catch (_: IOException) { runCatching { client.close() } } }
            }
            val presented = AtomicBoolean()
            val decoderActive = AtomicBoolean(true)
            val decoder = VideoDecoder(surface, object : VideoDecoder.Listener {
                override fun onAck(streamId: Long, frameId: Long, decodeUs: Long, rendered: Boolean, hostPtsUs: Long) {
                    control(1)
                    if (frameId % 120 == 0L) Elog.i("frame=$frameId decoderUs=$decodeUs released=$rendered")
                }
                override fun onKeyframeNeeded() = control(2)
                override fun onPresented() {
                    if (presented.compareAndSet(false,true)) {
                        Elog.i("Connected: first frame presented ${cfg.width}x${cfg.height}")
                        ui {
                            if (decoderActive.get()) {
                                panel.visibility = View.GONE
                                label.text = "Connected"
                                fullscreen()
                            }
                        }
                    }
                }
                override fun onDecoderStarted(name: String, config: StreamConfig) {}
                override fun onCodecFailure() { if (cfg.codec == 1) preferAvc=true; client.close() }
            })
            try {
                decoder.onConfig(cfg)
                var sequence = 0L
                val began = SystemClock.elapsedRealtime()
                while (running) {
                    val header = input.readInt()
                    if (!presented.get() && SystemClock.elapsedRealtime()-began > 10000) {
                        if (cfg.codec==1 && sequence>0) preferAvc=true
                        throw IOException("First frame timeout")
                    }
                    if (header == 0) { control(3); continue }
                    val size = header and Int.MAX_VALUE
                    require(size in 1..4*1024*1024)
                    val bytes = ByteArray(size).also(input::readFully)
                    decoder.onFrame(VideoFrame(++sequence,bytes,header<0),System.nanoTime())
                    hadFrames = presented.get()
                }
            } finally {
                decoderActive.set(false)
                ui { waiting("Reconnecting") }
                decoder.release()
            }
        }
    }
}
