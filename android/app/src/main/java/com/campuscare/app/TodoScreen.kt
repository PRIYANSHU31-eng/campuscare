package com.campuscare.app

import android.content.Context
import android.content.SharedPreferences
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch
import org.json.JSONObject

private fun notSameKey(orgId: String) = "notsame.$orgId"

private fun readNotSame(prefs: SharedPreferences, orgId: String): Set<String> =
    prefs.getString(notSameKey(orgId), "").orEmpty().split('\n').filter { it.isNotEmpty() }.toSet()

/** "Not the same" is remembered on this phone, like the website remembers it in the browser. */
private fun saveNotSame(prefs: SharedPreferences, orgId: String, current: Set<String>, key: String): Set<String> {
    val next = (current.toList() + key).takeLast(200)
    prefs.edit().putString(notSameKey(orgId), next.joinToString("\n")).apply()
    return next.toSet()
}

/** Staff To do: the decisions the triage algorithms suggest. Nothing changes until someone confirms. */
@Composable fun TodoScreen(state: AppState, onOpen: (String) -> Unit) {
    val context = LocalContext.current
    val prefs = remember { context.getSharedPreferences("campuscare", Context.MODE_PRIVATE) }
    val scope = rememberCoroutineScope()
    val listState = rememberLazyListState()
    var notSame by remember(state.orgId) { mutableStateOf(readNotSame(prefs, state.orgId)) }
    var loading by remember { mutableStateOf(false) }
    var busy by remember { mutableStateOf("") }
    var confirm by remember { mutableStateOf("") }
    var message by remember { mutableStateOf("") }
    var failure by remember { mutableStateOf("") }
    val admin = state.isAdmin

    fun load(workspaceToo: Boolean) {
        if (loading) return
        scope.launch {
            loading = true; failure = ""
            try {
                if (workspaceToo) state.refresh()
                state.loadInsights()
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                failure = e.message ?: "The To do list could not be loaded. Please retry."
            } finally { loading = false }
        }
    }

    fun act(key: String, ticket: JSONObject, values: JSONObject, done: String) {
        if (busy.isNotEmpty()) return
        scope.launch {
            busy = key; failure = ""; message = ""
            try {
                state.action("ticket_action", values.put("ticketId", ticket.string("id")).put("version", ticket.int("version")))
                message = done
                state.refresh()
                state.loadInsights()
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                failure = e.message ?: "This change could not be saved. Please retry."
            } finally { busy = ""; confirm = "" }
        }
    }

    fun assignAll(ready: List<TodoJob>) {
        if (busy.isNotEmpty()) return
        scope.launch {
            busy = "all"; failure = ""; message = ""
            var assigned = 0
            try {
                for (job in ready) {
                    val technician = job.technician ?: continue
                    state.action("ticket_action", jsonObject("ticketId" to job.ticket.string("id"), "version" to job.ticket.int("version"),
                        "event" to "assign", "assigneeId" to technician.string("id"), "note" to "Assigned from the suggested plan."))
                    assigned++
                }
                message = "$assigned job${if (assigned == 1) "" else "s"} assigned."
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                failure = "$assigned assigned, then: ${e.message ?: "the next assignment failed."}"
            } finally {
                busy = ""
                try { state.refresh(); state.loadInsights() } catch (e: CancellationException) { throw e } catch (e: Exception) { }
            }
        }
    }

    LaunchedEffect(state.orgId) { if (state.insights == null) load(false) }

    val data = state.insights
    val workspace = state.workspace
    val todo = remember(data, workspace, notSame) { data?.let { buildTodo(it, state.tickets, workspace.objects("buildings"), notSame) } }

    LazyColumn(Modifier.fillMaxSize(), state = listState, contentPadding = PaddingValues(16.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
        item(key = "head") {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.weight(1f)) { ScreenTitle("To do", "What the triage suggests. Nothing changes until you confirm it.") }
                    IconButton({ load(true) }, enabled = !loading && busy.isEmpty()) { Icon(Icons.Outlined.Refresh, "Refresh To do", tint = Ink2) }
                }
                if (loading) LinearProgressIndicator(Modifier.fillMaxWidth(), color = Ink2, trackColor = Hairline)
                if (message.isNotEmpty()) Notice(message)
                if (failure.isNotEmpty()) Notice(failure, true)
            }
        }
        if (todo == null) {
            item(key = "waiting") {
                if (!loading && failure.isEmpty()) EmptyState("Nothing loaded yet", "Pull the latest triage with the refresh button.", Icons.Outlined.TaskAlt)
            }
        } else {
            item(key = "summary") {
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    CountTile("Jobs to assign", todo.ready.size, Modifier.weight(1f)) { scope.launch { listState.animateScrollToItem(2) } }
                    CountTile("Possible duplicates", todo.pairs.size, Modifier.weight(1f)) { scope.launch { listState.animateScrollToItem(3) } }
                    CountTile("Photos to check", todo.photos.size, Modifier.weight(1f)) { scope.launch { listState.animateScrollToItem(4) } }
                    CountTile("Repeated problems", todo.spots.size, Modifier.weight(1f)) { scope.launch { listState.animateScrollToItem(5) } }
                }
            }
            item(key = "assign") {
                Panel {
                    SectionHead("Jobs to assign", "Verified complaints waiting for a technician. The suggestion balances everyone’s workload and who has fixed this kind of problem before.")
                    if (admin && todo.ready.size > 1) SmallButton(if (busy == "all") "Assigning…" else "Assign all ${todo.ready.size}", ButtonKind.Primary, busy.isEmpty()) { assignAll(todo.ready) }
                    if (todo.jobs.isEmpty()) Quiet("Nothing is waiting for a technician.")
                    todo.jobs.forEach { job ->
                        val ticket = job.ticket
                        val technician = job.technician
                        HorizontalDivider(color = Hairline)
                        TicketLine(ticket, onOpen)
                        if (technician == null) Quiet("No technician has room for this job right now.")
                        else Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                            Avatar(technician.string("name"), 30.dp)
                            Column(Modifier.weight(1f)) {
                                Text(technician.string("name"), color = Ink, fontSize = 14.sp, fontWeight = FontWeight.Medium, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                Text(technicianReason(technician, ticket.string("category")), color = Ink3, fontSize = 12.sp)
                            }
                            if (admin) {
                                val key = "assign-" + ticket.string("id")
                                SmallButton(if (busy == key) "Assigning…" else "Assign", enabled = busy.isEmpty()) {
                                    act(key, ticket, jsonObject("event" to "assign", "assigneeId" to technician.string("id"), "note" to "Assigned from the suggested plan."),
                                        "${ticket.string("ticket_no")} assigned to ${technician.string("name")}.")
                                }
                            }
                        }
                    }
                    if (!admin && todo.jobs.isNotEmpty()) Quiet("An administrator assigns jobs.")
                    if (todo.technicianCount == 0) Quiet("Add a technician in People to get suggestions.")
                }
            }
            item(key = "duplicates") {
                Panel {
                    SectionHead("Possible duplicates", "Two reports that look like the same problem. Merging keeps one complaint and moves the reporter onto it.")
                    if (todo.pairs.isEmpty()) Quiet("No reports look like the same problem.")
                    todo.pairs.take(12).forEach { pair ->
                        val duplicateNo = pair.duplicate.string("ticket_no")
                        val originalNo = pair.original.string("ticket_no")
                        HorizontalDivider(color = Hairline)
                        Pill(matchLabel(pair.score))
                        TicketLine(pair.duplicate, onOpen, ago(pair.duplicate.long("created_at")))
                        TicketLine(pair.original, onOpen, ago(pair.original.long("created_at")))
                        if (pair.reasons.isNotEmpty()) Text(capitalise(listText(pair.reasons)) + ".", color = Ink2, fontSize = 13.sp)
                        if (confirm == pair.key) {
                            Text("Merge $duplicateNo into $originalNo?", color = Ink, fontSize = 14.sp)
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                val key = "merge-" + pair.key
                                SmallButton(if (busy == key) "Merging…" else "Yes, merge", ButtonKind.Primary, busy.isEmpty()) {
                                    act(key, pair.duplicate, jsonObject("event" to "duplicate", "duplicateId" to pair.original.string("id"), "note" to "Same problem as $originalNo."),
                                        "$duplicateNo merged into $originalNo.")
                                }
                                SmallButton("Cancel", ButtonKind.Ghost) { confirm = "" }
                            }
                        } else Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            SmallButton("Merge", enabled = busy.isEmpty()) { confirm = pair.key }
                            SmallButton("Not the same", ButtonKind.Ghost) { notSame = saveNotSame(prefs, state.orgId, notSame, pair.key) }
                        }
                    }
                }
            }
            item(key = "photos") {
                Panel {
                    SectionHead("Photos to check", "The same photo was sent with two different reports. It may be a mistake, or an old photo reused.")
                    if (todo.photos.isEmpty()) Quiet("Every photo is unique.")
                    todo.photos.forEach { photo ->
                        HorizontalDivider(color = Hairline)
                        TicketLine(photo.newer, onOpen)
                        Text("${photo.newer.string("ticket_no")} uses the same photo as ${photo.older.string("ticket_no")}.", color = Ink2, fontSize = 13.sp)
                        if (isReviewable(photo.newer)) {
                            val key = "photo-" + photo.key
                            SmallButton(if (busy == key) "Sending…" else "Ask the reporter", enabled = busy.isEmpty()) {
                                act(key, photo.newer, jsonObject("event" to "needs_info", "note" to "The photo on this report matches another report. Please confirm the problem or send a fresh photo."),
                                    "Asked the reporter of ${photo.newer.string("ticket_no")} for a fresh photo.")
                            }
                        } else SmallButton("Open", ButtonKind.Ghost) { onOpen(photo.newer.string("id")) }
                    }
                }
            }
            item(key = "places") {
                Panel {
                    SectionHead("Repeated problems", "Several reports from one spot in a short time. Worth inspecting the whole area, not only each fault.")
                    if (todo.spots.isEmpty()) Quiet("No spot has repeated reports right now.")
                    todo.spots.forEach { spot ->
                        HorizontalDivider(color = Hairline)
                        Text("${spot.place}: ${spot.reports} reports in ${spot.days}", color = Ink, fontSize = 15.sp, fontWeight = FontWeight.Medium)
                        val numbers = spot.tickets.take(4).joinToString(", ") { it.string("ticket_no") }
                        val mostly = if (spot.mainCategory.isNotEmpty()) "Mostly ${spot.mainCategory.lowercase()}" else ""
                        Text(listOf(mostly, numbers).filter { it.isNotEmpty() }.joinToString(". "), color = Ink3, fontSize = 13.sp)
                        val latest = spot.tickets.firstOrNull()
                        if (latest != null) SmallButton("Open the latest", ButtonKind.Ghost) { onOpen(latest.string("id")) }
                    }
                }
            }
            item(key = "first") {
                Panel {
                    SectionHead("Fix first", "The most urgent open complaints, with the main reason for each.")
                    if (todo.fixFirst.isEmpty()) Quiet("No open complaints.")
                    todo.fixFirst.forEach { t ->
                        val priority = t.obj("priority")
                        HorizontalDivider(color = Hairline)
                        Row(Modifier.fillMaxWidth().clickable { onOpen(t.string("id")) }, verticalAlignment = Alignment.Top, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                                Text(t.string("title"), color = Ink, fontSize = 15.sp, fontWeight = FontWeight.Medium, maxLines = 2, overflow = TextOverflow.Ellipsis)
                                Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                                    Reading(t.string("ticketNo"), size = 12.sp)
                                    Text(t.string("category"), color = Ink3, fontSize = 12.sp, maxLines = 1)
                                }
                                val reason = priorityReason(priority.objects("factors"))
                                if (reason.isNotEmpty()) Text("$reason.", color = Ink2, fontSize = 13.sp)
                            }
                            PriorityTag(priority.int("score"), priority.string("band"))
                        }
                    }
                }
            }
            item(key = "foot") {
                Panel {
                    SectionHead("Reporters to watch", "People whose reports are often not confirmed.")
                    if (todo.watch.isEmpty()) Quiet("No reporter has a poor record.")
                    todo.watch.forEach { reporter ->
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                            Avatar(reporter.string("name"), 30.dp)
                            Column {
                                Text(reporter.string("name"), color = Ink, fontSize = 14.sp, fontWeight = FontWeight.Medium)
                                Text(reporterLine(reporter.obj("credibility")), color = Ink3, fontSize = 12.sp)
                            }
                        }
                    }
                    HorizontalDivider(color = Hairline)
                    Text("This week", color = Ink, fontSize = 17.sp, fontWeight = FontWeight.Medium)
                    val week = todo.thisWeek
                    if (week == null) Quiet("No reports yet.")
                    else {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            Reading(week.reported.toString(), size = 20.sp)
                            Text("reported,", color = Ink2, fontSize = 14.sp)
                            Reading(week.resolved.toString(), size = 20.sp)
                            Text("fixed", color = Ink2, fontSize = 14.sp)
                        }
                        val last = todo.lastWeek
                        if (last != null) Text("Last week ${last.reported} reported, ${last.resolved} fixed.", color = Ink3, fontSize = 13.sp)
                    }
                }
            }
        }
    }
}

@Composable private fun SectionHead(title: String, body: String) {
    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Text(title, color = Ink, fontSize = 17.sp, fontWeight = FontWeight.Medium)
        Text(body, color = Ink3, fontSize = 13.sp, lineHeight = 18.sp)
    }
}

@Composable private fun Quiet(text: String) { Text(text, color = Ink3, fontSize = 14.sp) }

/** A complaint in a list: its title, then its number, place and category. */
@Composable private fun TicketLine(t: JSONObject, onOpen: (String) -> Unit, extra: String = "") {
    Column(Modifier.fillMaxWidth().clickable { onOpen(t.string("id")) }, verticalArrangement = Arrangement.spacedBy(3.dp)) {
        Text(t.string("title"), color = Ink, fontSize = 15.sp, fontWeight = FontWeight.Medium, maxLines = 2, overflow = TextOverflow.Ellipsis)
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
            Reading(t.string("ticket_no"), size = 12.sp)
            Text(listOf(t.string("building"), t.string("room"), t.string("category"), extra).filter { it.isNotEmpty() }.joinToString(", "),
                color = Ink3, fontSize = 12.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
    }
}
