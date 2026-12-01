package com.dida.passenger_phone

import android.nfc.cardemulation.HostApduService
import android.os.Bundle
import java.nio.charset.StandardCharsets

/**
 * Host Card Emulation service for phone-to-phone fare payment.
 *
 * The passenger app pushes the short-lived single-use token into this service.
 * The driver app selects the DiDa AID and receives the token as the response
 * payload. The backend consumes the token when it charges the fare.
 */
class PhonePayApduService : HostApduService() {
    override fun processCommandApdu(commandApdu: ByteArray?, extras: Bundle?): ByteArray {
        if (commandApdu == null) {
            return status(0x6F, 0x00)
        }

        if (!isSelectDiDaAid(commandApdu)) {
            return status(0x6D, 0x00)
        }

        val token = currentToken?.trim()?.lowercase()
        if (token.isNullOrEmpty() || !TOKEN_PATTERN.matches(token)) {
            return status(0x6A, 0x82)
        }

        return token.toByteArray(StandardCharsets.US_ASCII) + status(0x90, 0x00)
    }

    override fun onDeactivated(reason: Int) {
        // The reader disconnected. The token remains valid until the server
        // consumes it or it expires, so a failed read can be retried.
    }

    private fun isSelectDiDaAid(apdu: ByteArray): Boolean {
        if (apdu.size < 5) return false
        if (apdu[0] != 0x00.toByte() ||
            apdu[1] != 0xA4.toByte() ||
            apdu[2] != 0x04.toByte() ||
            apdu[3] != 0x00.toByte()
        ) {
            return false
        }

        val aidLength = apdu[4].toInt() and 0xFF
        if (apdu.size < 5 + aidLength) return false

        val aid = apdu.copyOfRange(5, 5 + aidLength)
        return aid.contentEquals(DIDA_AID)
    }

    private fun status(sw1: Int, sw2: Int): ByteArray = byteArrayOf(sw1.toByte(), sw2.toByte())

    companion object {
        private val DIDA_AID = byteArrayOf(
            0xF0.toByte(), 0x44.toByte(), 0x49.toByte(), 0x44.toByte(),
            0x41.toByte(), 0x50.toByte(), 0x41.toByte(), 0x59.toByte()
        )
        private val TOKEN_PATTERN = Regex("^[a-f0-9]{32}$")

        @Volatile
        private var currentToken: String? = null

        fun setToken(token: String?) {
            currentToken = token
        }
    }
}
