package com.keyreative.porta.display

import android.content.ContentProvider
import android.content.ContentValues
import android.database.Cursor
import android.database.MatrixCursor
import android.net.Uri
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import java.security.KeyPairGenerator
import java.security.KeyStore
import java.security.Signature
import java.security.spec.ECGenParameterSpec

object Identity {
    private const val alias = "Porta receiver"
    private val store by lazy { KeyStore.getInstance("AndroidKeyStore").apply { load(null) } }
    @Synchronized fun publicKey(): ByteArray {
        if (!store.containsAlias(alias)) {
            val params = KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_SIGN)
                .setAlgorithmParameterSpec(ECGenParameterSpec("secp256r1"))
                .setDigests(KeyProperties.DIGEST_SHA256).build()
            KeyPairGenerator.getInstance("EC", "AndroidKeyStore").apply { initialize(params); generateKeyPair() }
        }
        return store.getCertificate(alias).publicKey.encoded
    }
    @Synchronized fun sign(challenge: ByteArray): ByteArray {
        publicKey()
        return Signature.getInstance("SHA256withECDSA").run {
            initSign(store.getKey(alias, null) as java.security.PrivateKey)
            update(challenge)
            sign()
        }
    }
}

// adb shell can enroll the public verification key once. The private key stays on the tablet.
class Enrollment : ContentProvider() {
    override fun onCreate() = true
    override fun query(uri: Uri, projection: Array<String>?, selection: String?, args: Array<String>?, order: String?): Cursor {
        require(uri.path == "/key")
        return MatrixCursor(arrayOf("publicKey")).apply { addRow(arrayOf(Base64.encodeToString(Identity.publicKey(), Base64.NO_WRAP))) }
    }
    override fun getType(uri: Uri) = "vnd.android.cursor.item/key"
    override fun insert(uri: Uri, values: ContentValues?): Uri? = throw UnsupportedOperationException()
    override fun delete(uri: Uri, selection: String?, args: Array<String>?) = throw UnsupportedOperationException()
    override fun update(uri: Uri, values: ContentValues?, selection: String?, args: Array<String>?) = throw UnsupportedOperationException()
}
