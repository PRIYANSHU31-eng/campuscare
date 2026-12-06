package com.campuscare.app

import org.json.JSONObject
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.roundToLong
import kotlin.math.sin
import kotlin.math.sqrt

// Plain-language readings of the triage results, ported from the website's app/plain.ts so that staff read
// the same sentences on the phone as on the web.

fun matchLabel(score: Double): String = when {
    score >= 0.6 -> "Very likely the same"
    score >= 0.45 -> "Likely the same"
    else -> "Possibly the same"
}

/** Why two reports look alike, in words: place, time, wording, photo, and a category warning. */
fun matchReasons(parts: JSONObject): List<String> {
    val out = mutableListOf<String>()
    val space = parts.double("space")
    val time = parts.double("time")
    if (space >= 0.999) out.add("same room") else if (space >= 0.5) out.add("next to each other") else if (space >= 0.3) out.add("same building")
    if (time >= 0.9) out.add("reported within a day") else if (time >= 0.5) out.add("within a week")
    if (parts.double("text") >= 0.4) out.add("similar wording")
    if (!parts.isNull("photo")) {
        val photo = parts.double("photo")
        if (photo >= 0.8) out.add("same photo") else if (photo != 0.0) out.add("similar photo")
    }
    if (parts.double("category", 1.0) < 1.0) out.add("filed under different categories")
    return out
}

private fun factorText(f: JSONObject): String? {
    val detail = f.string("detail")
    return when (f.string("key")) {
        "severity" -> "$detail faults are urgent by default"
        "safety" -> "Possible safety risk: $detail"
        "crowd" -> "Affects others: $detail"
        "age" -> "Waiting $detail"
        "staff" -> "Staff marked it $detail priority"
        "credibility" -> "Reported by someone whose reports are usually confirmed"
        else -> null
    }
}

/** Why a complaint ranks where it does: safety words first whenever any were found, then the largest other factor. */
fun priorityReason(factors: List<JSONObject>): String {
    val safety = factors.firstOrNull { it.string("key") == "safety" && it.double("value") > 0.0 }
    val rest = factors.filter { it !== safety }.sortedByDescending { it.double("contribution") }
    return listOfNotNull(safety, rest.firstOrNull()).mapNotNull { factorText(it) }.joinToString(". ")
}

fun reporterLine(credibility: JSONObject): String {
    val verified = credibility.double("alpha", 1.0) - 1.0
    val total = credibility.int("reports")
    if (total == 0) return "No reviewed reports yet"
    return "${plainNumber(verified)} of $total reviewed report${if (total == 1) "" else "s"} confirmed"
}

fun technicianReason(technician: JSONObject, category: String): String {
    val load = technician.int("load")
    val done = technician.obj("resolved").int(category)
    val history = if (done > 0) ", has fixed $done ${category.lowercase()} problem${if (done == 1) "" else "s"} before" else ""
    return "$load open job${if (load == 1) "" else "s"}$history"
}

fun daysText(from: Long, to: Long): String {
    val days = maxOf(1L, ((to - from) / 86_400_000.0).roundToLong())
    return if (days == 1L) "1 day" else "$days days"
}

/** Join a short list as "a, b and c". */
fun listText(items: List<String>): String =
    if (items.size < 2) items.joinToString("") else items.dropLast(1).joinToString(", ") + " and " + items.last()

/** Whole numbers without a decimal point, as JavaScript prints them. */
fun plainNumber(value: Double): String =
    if (!value.isInfinite() && !value.isNaN() && value == Math.floor(value)) value.toLong().toString() else value.toString()

/** Great-circle distance in metres, as distance() in lib/domain.ts. */
fun haversine(latitude1: Double, longitude1: Double, latitude2: Double, longitude2: Double): Double {
    val rad = Math.PI / 180
    val p = (latitude2 - latitude1) * rad
    val q = (longitude2 - longitude1) * rad
    val h = sin(p / 2) * sin(p / 2) + cos(latitude1 * rad) * cos(latitude2 * rad) * sin(q / 2) * sin(q / 2)
    return 6371000 * 2 * atan2(sqrt(h), sqrt(maxOf(0.0, 1 - h)))
}
