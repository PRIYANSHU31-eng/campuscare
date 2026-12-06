package com.campuscare.app

/**
 * The 64-bit perceptual fingerprint (dHash) the website stores with each report photo, ported from
 * grayscale(), dHash() and hamming() in lib/algorithms.ts. The server keeps a hash only if it is 16
 * lowercase hex characters, and flags two reports whose photos are 6 bits or fewer apart.
 */
object PhotoFingerprint {
    private val pattern = Regex("^[0-9a-f]{16}$")

    fun isHash(value: String?): Boolean = value != null && pattern.matches(value)

    /** Grey values from packed ARGB pixels, weighted exactly as the website does. */
    fun grey(argb: IntArray): DoubleArray = DoubleArray(argb.size) { i ->
        val pixel = argb[i]
        0.299 * ((pixel shr 16) and 0xff) + 0.587 * ((pixel shr 8) and 0xff) + 0.114 * (pixel and 0xff)
    }

    /** One bit per pair of horizontal neighbours on a 9 × 8 grid: set when the left pixel is brighter. */
    fun dHash(grey: DoubleArray): String {
        require(grey.size == 72) { "dHash expects 9 × 8 = 72 grey values." }
        val hex = StringBuilder(16)
        for (y in 0 until 8) {
            var byte = 0
            for (x in 0 until 8) byte = (byte shl 1) or (if (grey[y * 9 + x] > grey[y * 9 + x + 1]) 1 else 0)
            hex.append(Character.forDigit(byte shr 4, 16)).append(Character.forDigit(byte and 0xf, 16))
        }
        return hex.toString()
    }

    /** Bits that differ between two fingerprints; 64 when either is missing or malformed. */
    fun hamming(a: String?, b: String?): Int {
        if (a == null || b == null || !isHash(a) || !isHash(b)) return 64
        var distance = 0
        for (i in 0 until 16) distance += Integer.bitCount(Character.digit(a[i], 16) xor Character.digit(b[i], 16))
        return distance
    }
}
