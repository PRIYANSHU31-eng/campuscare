package com.campuscare.app

import org.json.JSONObject

// The staff To do list, worked out from GET op=insights the way the website's To do view does it
// (app/insights-todo.tsx) at its Normal level. The server runs the triage algorithms; this only decides
// which of their results still need a decision, using the complaints in the current workspace.

/** Normal shows likely matches: "Likely the same" or stronger. */
const val TODO_MATCH_THRESHOLD = 0.45

class TodoJob(val ticket: JSONObject, val technician: JSONObject?)
class TodoPair(val key: String, val duplicate: JSONObject, val original: JSONObject, val score: Double, val reasons: List<String>)
class TodoPhoto(val key: String, val newer: JSONObject, val older: JSONObject)
class TodoSpot(val key: String, val place: String, val reports: Int, val days: String, val mainCategory: String, val tickets: List<JSONObject>)
class TodoWeek(val reported: Int, val resolved: Int)

class TodoList(
    val jobs: List<TodoJob>,
    val pairs: List<TodoPair>,
    val photos: List<TodoPhoto>,
    val spots: List<TodoSpot>,
    val fixFirst: List<JSONObject>,
    val watch: List<JSONObject>,
    val thisWeek: TodoWeek?,
    val lastWeek: TodoWeek?,
    val technicianCount: Int,
) {
    val ready: List<TodoJob> = jobs.filter { it.technician != null }
}

/** Still open and not set aside as a duplicate or an unconfirmed report. */
fun isLive(t: JSONObject): Boolean =
    t.string("verification") !in listOf("duplicate", "not_confirmed") && t.string("status") !in listOf("resolved", "closed")

/** Waiting for a reviewer's decision. */
fun isReviewable(t: JSONObject): Boolean = t.string("verification") in listOf("pending", "needs_info")

fun buildTodo(data: JSONObject, tickets: List<JSONObject>, buildings: List<JSONObject>, notSame: Set<String>): TodoList {
    val byId = tickets.associateBy { it.string("id") }

    // Verified jobs with a suggested technician.
    val technicians = data.objects("technicians").associateBy { it.string("id") }
    val jobs = data.obj("assignments").objects("suggestions").mapNotNull { suggestion ->
        val ticket = byId[suggestion.string("jobId")]
        if (ticket == null || ticket.string("verification") != "verified" || ticket.string("status") != "awaiting_assignment") null
        else TodoJob(ticket, technicians[suggestion.string("technicianId")])
    }

    // The same problem reported twice: the reviewable one is merged into the other (the older one when both wait).
    val pairs = data.objects("duplicates").mapNotNull { pair ->
        val key = pair.string("a") + "|" + pair.string("b")
        val match = pair.obj("match")
        val score = match.double("score")
        val a = byId[pair.string("a")]
        val b = byId[pair.string("b")]
        if (score < TODO_MATCH_THRESHOLD || a == null || b == null || !isLive(a) || !isLive(b) || key in notSame) return@mapNotNull null
        val order = when {
            isReviewable(a) && isReviewable(b) -> if (a.long("created_at") >= b.long("created_at")) a to b else b to a
            isReviewable(a) -> a to b
            isReviewable(b) -> b to a
            else -> null
        } ?: return@mapNotNull null
        TodoPair(key, order.first, order.second, score, matchReasons(match.obj("parts")))
    }

    // A photo used on two reports: ask the reporter of the newer one.
    val photos = data.objects("reuse").mapNotNull { pair ->
        val a = byId[pair.string("a")]
        val b = byId[pair.string("b")]
        if (a == null || b == null) return@mapNotNull null
        val newer = if (a.long("created_at") >= b.long("created_at")) a else b
        val older = if (newer === a) b else a
        if (isLive(newer)) TodoPhoto(pair.string("a") + "|" + pair.string("b"), newer, older) else null
    }

    // Repeated problems in one place, named after the nearest mapped building.
    val mapped = buildings.filter { !it.isNull("latitude") && !it.isNull("longitude") }
    val spots = data.objects("hotspots").map { spot ->
        val ids = spot.strings("members")
        val members = ids.mapNotNull { byId[it] }.sortedByDescending { it.long("created_at") }
        val categories = spot.obj("categories")
        val main = categories.keys().asSequence().maxByOrNull { categories.int(it) }.orEmpty()
        val latitude = spot.double("latitude")
        val longitude = spot.double("longitude")
        val near = mapped.minByOrNull { haversine(latitude, longitude, it.double("latitude"), it.double("longitude")) }?.string("name").orEmpty()
        val place = near.ifEmpty { members.firstOrNull()?.string("building").orEmpty() }.ifEmpty { "One area" }
        TodoSpot(spot.string("id"), place, ids.size, daysText(spot.long("start"), spot.long("end")), main, members)
    }

    // The most urgent open complaints.
    val fixFirst = data.objects("tickets").filter { t ->
        val listed = byId[t.string("id")]
        t.obj("priorityInput").bool("open", true) && listed != null && isLive(listed)
    }.sortedByDescending { it.obj("priority").double("score") }.take(5)

    val watch = data.objects("reporters").filter { it.obj("credibility").string("label") == "Doubtful" }
    val trend = data.objects("trend").map { TodoWeek(it.int("reported"), it.int("resolved")) }

    return TodoList(
        jobs = jobs, pairs = pairs, photos = photos, spots = spots, fixFirst = fixFirst, watch = watch,
        thisWeek = trend.lastOrNull(), lastWeek = trend.getOrNull(trend.size - 2), technicianCount = data.arr("technicians").length(),
    )
}
