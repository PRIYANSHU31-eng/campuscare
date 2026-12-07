package com.campuscare.app

import android.graphics.BitmapFactory
import androidx.compose.foundation.Image
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.util.Locale

@OptIn(ExperimentalMaterial3Api::class)
@Composable fun TicketScreen(state: AppState, onBack: () -> Unit, onChanged: () -> Unit, onOpen: (String) -> Unit = {}) {
    val data = state.detail ?: return; val ticket = data.obj("ticket"); val scope = rememberCoroutineScope()
    val id = ticket.string("id")
    // Reviewers get the triage analysis with the complaint; for everyone else it is empty.
    val analysis = data.obj("analysis")
    val listed = state.tickets.find { it.string("id") == id }
    var image by remember(id) { mutableStateOf<ByteArray?>(null) }
    var shownHash by remember(id) { mutableStateOf<String?>(null) }
    var imageError by remember { mutableStateOf("") }; var error by remember { mutableStateOf("") }; var busy by remember { mutableStateOf(false) }
    var action by remember { mutableStateOf("") }; var note by remember { mutableStateOf("") }
    var assignee by remember(id) { mutableStateOf(analysis.obj("suggestion").string("technicianId")) }
    var duplicate by remember { mutableStateOf("") }; var priority by remember { mutableStateOf(ticket.string("priority", "Medium")) }
    val actions = availableActions(ticket, state.member, data.bool("own"))
    LaunchedEffect(id, data.obj("evidence").bool("available")) {
        if (data.obj("evidence").bool("available")) try {
            val bytes = state.api.photo(state.orgId, id)
            image = bytes
            shownHash = withContext(Dispatchers.Default) { photoFingerprint(bytes) }
        } catch (e: CancellationException) { throw e } catch (e: Exception) { imageError = e.message.orEmpty() }
    }
    Scaffold(topBar = { TopAppBar(title = { Reading(ticket.string("ticket_no"), size = 16.sp) }, navigationIcon = { IconButton(onBack) { Icon(Icons.Outlined.ArrowBack, "Back") } }, actions = { IconButton({ onChanged() }) { Icon(Icons.Outlined.Refresh, "Refresh complaint", tint = Ink2) } }) }, containerColor = Paper) { padding ->
        Column(Modifier.padding(padding).imePadding().verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                StatusPill(ticketStatus(ticket))
                val scored = analysis.has("priority")
                PriorityTag(if (scored) analysis.obj("priority").int("score") else listed?.int("priority_score") ?: 0,
                    if (scored) analysis.obj("priority").string("band") else listed?.string("priority_band").orEmpty())
            }
            Text(ticket.string("title"), fontSize = 24.sp, lineHeight = 30.sp, fontWeight = FontWeight.Medium, color = Ink)
            Text(listOf(ticket.string("building"), ticket.string("floor"), ticket.string("room")).filter { it.isNotEmpty() }.joinToString(", "), color = Ink3)
            Panel {
                Text("Complaint details", fontWeight = FontWeight.Medium, fontSize = 17.sp, color = Ink)
                Text(ticket.string("description"), color = Ink2, lineHeight = 22.sp)
                Text("Item: ${ticket.string("item")}", fontSize = 14.sp, color = Ink2)
                Text(ticket.string("category"), color = Ink3, fontSize = 13.sp)
                if (ticket.string("verification") == "verified") Text("Staff set the priority to ${ticket.string("priority", "Medium").lowercase()}.", color = Ink3, fontSize = 13.sp)
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text("Reported", color = Ink3, fontSize = 13.sp)
                    Reading(shortDate(ticket.long("created_at")))
                }
                if (ticket.string("assignee_name").isNotEmpty()) Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text("Assigned to", color = Ink3, fontSize = 13.sp)
                    Text(ticket.string("assignee_name"), color = Signal, fontSize = 13.sp, fontWeight = FontWeight.Medium)
                }
                if (ticket.bool("demo")) Notice("Fictional sample complaint. No real photo or location was collected.")
            }
            Panel {
                Text("Photo and location", fontSize = 17.sp, fontWeight = FontWeight.Medium, color = Ink)
                val bitmap = remember(image) { image?.let { BitmapFactory.decodeByteArray(it, 0, it.size) } }
                if (bitmap != null) Image(bitmap.asImageBitmap(), "Complaint evidence", Modifier.fillMaxWidth().height(240.dp), contentScale = ContentScale.Fit)
                if (imageError.isNotEmpty()) Notice(imageError, true)
                if (data.obj("evidence").bool("available")) {
                    val e = data.obj("evidence")
                    Text("Location check passed at capture", color = Ok, fontSize = 14.sp)
                    Reading("${"%.5f".format(Locale.US, e.double("latitude"))}, ${"%.5f".format(Locale.US, e.double("longitude"))}, ±${e.double("accuracy").toInt()} m")
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                        Text("Received", color = Ink3, fontSize = 13.sp)
                        Reading(shortDate(e.long("received_at")))
                    }
                    Text("The reporter chose the floor and room. Staff review this supporting evidence.", fontSize = 13.sp, color = Ink3)
                } else Text(if (ticket.bool("demo")) "No evidence is attached to sample records." else "Evidence is private to the reporter and authorised staff.", color = Ink3, fontSize = 14.sp)
            }
            if (analysis.has("priority")) Panel {
                Text("Triage", fontSize = 17.sp, fontWeight = FontWeight.Medium, color = Ink)
                val reason = priorityReason(analysis.obj("priority").objects("factors"))
                if (reason.isNotEmpty()) Text("$reason.", color = Ink2, fontSize = 14.sp, lineHeight = 20.sp)
                val credibility = analysis.obj("credibility")
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Pill(credibility.string("label", "New reporter"))
                    Text(reporterLine(credibility), Modifier.weight(1f), color = Ink3, fontSize = 13.sp)
                }
                val suggested = analysis.obj("suggestion").string("technicianId")
                val technician = state.workspace.objects("members").find { suggested.isNotEmpty() && it.string("id") == suggested }
                if (technician != null) Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    Text("Suggested technician", color = Ink3, fontSize = 13.sp)
                    Text(technician.string("name"), color = Signal, fontSize = 13.sp, fontWeight = FontWeight.Medium)
                }
                val duplicates = analysis.objects("duplicates")
                if (duplicates.isNotEmpty()) {
                    HorizontalDivider(color = Hairline)
                    Text("Possible duplicates", color = Ink, fontSize = 14.sp, fontWeight = FontWeight.Medium)
                    duplicates.forEach { match ->
                        val why = matchReasons(match.obj("parts"))
                        val label = matchLabel(match.double("score"))
                        Column(Modifier.fillMaxWidth().clickable { onOpen(match.string("id")) }, verticalArrangement = Arrangement.spacedBy(2.dp)) {
                            Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                                Reading(match.string("ticketNo"), size = 12.sp)
                                Text(match.string("title"), color = Ink, fontSize = 14.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                            }
                            Text(if (why.isEmpty()) "$label." else "$label: ${listText(why)}.", color = Ink3, fontSize = 12.sp)
                        }
                    }
                }
                val stored = analysis.string("photoHash")
                val reuse = analysis.objects("reuse")
                if (stored.isNotEmpty() || reuse.isNotEmpty()) {
                    HorizontalDivider(color = Hairline)
                    Text("Photo fingerprint", color = Ink, fontSize = 14.sp, fontWeight = FontWeight.Medium)
                    if (stored.isNotEmpty()) Reading(stored)
                    val shown = shownHash
                    if (shown != null && PhotoFingerprint.isHash(stored)) Text("${PhotoFingerprint.hamming(shown, stored)} of 64 bits from the photo shown.", color = Ink3, fontSize = 12.sp)
                    reuse.forEach { other ->
                        Text("Same photo as ${other.string("ticketNo")}, ${other.int("distance")} bits apart.", Modifier.clickable { onOpen(other.string("id")) }, color = Ink2, fontSize = 13.sp)
                    }
                }
            }
            if (actions.isNotEmpty()) Panel {
                Text("Next action", fontSize = 17.sp, fontWeight = FontWeight.Medium, color = Ink)
                if (error.isNotEmpty()) Notice(error, true)
                Picker("Action", action, actions, { action = it })
                if (action == "assign") Picker("Assign to", assignee, state.workspace.arr("members").objects().filter { m -> m.bool("active") && m.string("role") in listOf("admin", "technician") && (m.string("role") == "admin" || m.string("site_scope") == "*" || ticket.string("site_id") in m.string("site_scope").split(',')) }.map { it.string("id") to it.string("name") }, { assignee = it })
                if (action == "duplicate") Picker("Original complaint", duplicate, state.tickets.filter { it.string("id") != id && it.string("verification") != "duplicate" }.map { it.string("id") to (it.string("ticket_no") + ", " + it.string("title")) }, { duplicate = it })
                if (action == "verify") Picker("Verified priority", priority, listOf("Low", "Medium", "High").map { it to it }, { priority = it })
                if (action.isNotEmpty()) {
                    FormField(if (action == "resolve") "Repair summary" else "Note or reason", note, { note = it.take(2000) }, multiline = true)
                    if (action == "request_reopen") Text("Reopening concerns this same fault and needs staff review. A different fault needs a new on-site report.", color = Ink3, fontSize = 13.sp)
                    PrimaryButton(if (busy) "Saving…" else "Save update", !busy && note.trim().length >= 4 && (action != "assign" || assignee.isNotEmpty()) && (action != "duplicate" || duplicate.isNotEmpty())) {
                        scope.launch { busy = true; error = ""; try {
                            val values = jsonObject("ticketId" to id, "event" to action, "note" to note.trim(), "version" to ticket.int("version"), "priority" to priority)
                            if (action == "assign" && assignee.isNotEmpty()) values.put("assigneeId", assignee)
                            if (action == "duplicate" && duplicate.isNotEmpty()) values.put("duplicateId", duplicate)
                            state.action("ticket_action", values); state.detail = state.api.detail(state.orgId, id); state.refresh(); action = ""; note = ""
                        } catch (e: Exception) { error = e.message.orEmpty() } finally { busy = false } }
                    }
                }
            }
            Panel {
                Text("Activity", fontSize = 17.sp, fontWeight = FontWeight.Medium, color = Ink)
                val events = data.arr("events").objects()
                if (events.isEmpty()) Text("Detailed updates are available to the reporter and authorised staff.", color = Ink3, fontSize = 14.sp)
                events.forEach { event ->
                    HorizontalDivider(color = Hairline)
                    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Text(capitalise(event.string("action").replace('_', ' ')), fontWeight = FontWeight.Medium, color = Ink, fontSize = 14.sp)
                        if (event.string("note").isNotEmpty()) Text(event.string("note"), fontSize = 14.sp, color = Ink2)
                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                            Text(event.string("actor"), color = Signal, fontSize = 12.sp)
                            Reading(shortDate(event.long("created_at")), size = 12.sp)
                        }
                    }
                }
            }
        }
    }
}
