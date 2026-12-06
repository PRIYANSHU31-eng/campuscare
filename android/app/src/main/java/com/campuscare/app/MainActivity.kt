package com.campuscare.app

import android.os.Bundle
import android.webkit.CookieManager
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.ViewModel
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch

class MainActivity : ComponentActivity() {
    private val model by viewModels<CampusViewModel>()
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // The app is always dark, whatever the phone's own theme, so the system bar icons stay light.
        enableEdgeToEdge(
            statusBarStyle = SystemBarStyle.dark(android.graphics.Color.TRANSPARENT),
            navigationBarStyle = SystemBarStyle.dark(android.graphics.Color.TRANSPARENT),
        )
        val prefs = getSharedPreferences("campuscare", MODE_PRIVATE)
        if (BuildConfig.DEBUG && intent.hasExtra("server")) runCatching { ApiClient.normaliseBaseUrl(intent.getStringExtra("server")!!) }.onSuccess { prefs.edit().putString("server", it).apply() }
        setContent { CampusTheme { CampusApp(model) } }
    }
}

class CampusViewModel : ViewModel() {
    private var current: AppState? = null
    fun forServer(server: String): AppState {
        if (current?.api?.baseUrl != server) current = AppState(ApiClient(server))
        return current!!
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable fun CampusApp(model: CampusViewModel) {
    val context = LocalContext.current
    val prefs = remember { context.getSharedPreferences("campuscare", 0) }
    var server by remember { mutableStateOf(prefs.getString("server", DEFAULT_BASE_URL)!!) }
    val state = remember(server) { model.forServer(server).apply { if (orgId.isEmpty()) orgId = prefs.getString("organisation", "").orEmpty() } }
    val scope = rememberCoroutineScope()
    var tab by rememberSaveable { mutableStateOf("Home") }
    var overlay by rememberSaveable { mutableStateOf("") }
    var filter by rememberSaveable { mutableStateOf("All") }
    fun work(block: suspend () -> Unit) { scope.launch { state.loading = true; state.error = ""; try { block() } catch (e: Exception) { if (e is CancellationException) throw e; state.error = e.message ?: "Please try again."; if (e is ApiException && e.signInRequired) { state.clearAccess(); overlay = "" } } finally { state.loading = false } } }
    fun openTicket(id: String) { work { state.openTicket(id); overlay = "detail" } }
    fun refreshAll() { work { state.connect(); if (state.insights != null) state.loadInsights() } }
    LaunchedEffect(state) { state.loading = true; try { state.connect() } catch (e: Exception) { if (e is CancellationException) throw e; state.error = e.message.orEmpty(); if (e is ApiException && e.signInRequired) state.clearAccess() } finally { state.loading = false } }
    BackHandler(overlay.isNotEmpty() || tab != "Home") { if (overlay.isNotEmpty()) overlay = "" else tab = "Home" }
    if (overlay == "signin") {
        AuthScreen(state.api, onBack = { overlay = "" }, onSuccess = { work { state.connect(); overlay = "" } }); return
    }
    if (overlay == "server") {
        ServerScreen(server, onBack = { overlay = "" }, onSave = { value ->
            CookieManager.getInstance().removeAllCookies(null)
            server = value; prefs.edit().putString("server", value).apply(); overlay = ""; tab = "Home"
        }); return
    }
    if (!state.authenticated) {
        WelcomeScreen(state.loading, state.error, onSignIn = { overlay = "signin" }, onServer = { overlay = "server" }); return
    }
    if (overlay == "report") {
        ReportScreen(state, onBack = { overlay = "" }, onCreated = { id -> work { state.refresh(); state.openTicket(id); overlay = "detail" } }, onFollow = { ticket -> work { state.action("follow", jsonObject("ticketId" to ticket.string("id"))); state.refresh(); state.openTicket(ticket.string("id")); overlay = "detail" } }); return
    }
    if (overlay == "detail" && state.detail != null) {
        TicketScreen(state, onBack = { overlay = "" }, onChanged = { work { state.refresh(); state.openTicket(state.detail!!.obj("ticket").string("id")) } }, onOpen = { openTicket(it) }); return
    }
    if (overlay in listOf("Locations", "People", "Settings")) {
        ManagementScreen(state, overlay, onBack = { overlay = "" }, onChanged = { work { state.connect() } }); return
    }
    val current = if (tab == "To do" && !state.canReview) "Home" else tab
    val unread = state.workspace.arr("notifications").objects().count { it.long("read_at") == 0L }
    val tabs = buildList {
        add("Home" to Icons.Outlined.Home)
        add("Helpdesk" to Icons.Outlined.ConfirmationNumber)
        if (state.canReview) add("To do" to Icons.Outlined.TaskAlt)
        add("Updates" to Icons.Outlined.NotificationsNone)
        add("Profile" to Icons.Outlined.PersonOutline)
    }
    Scaffold(containerColor = Paper, topBar = {
        Surface(color = Paper) {
            Column(Modifier.statusBarsPadding()) {
                Row(Modifier.fillMaxWidth().padding(start = 16.dp, end = 4.dp, top = 8.dp, bottom = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                    BrandMark()
                    Spacer(Modifier.width(12.dp))
                    Column(Modifier.weight(1f)) {
                        Text("campuscare", color = Ink, fontWeight = FontWeight.Medium, fontSize = 16.sp)
                        Text(state.organisation.string("name", "BMSIT"), color = Ink3, fontSize = 13.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    }
                    IconButton({ refreshAll() }) { Icon(Icons.Outlined.Refresh, "Refresh", tint = Ink2) }
                    BadgedBox(badge = { if (unread > 0) Badge(containerColor = Cool, contentColor = Paper) { Text(if (unread > 9) "9+" else unread.toString()) } }) {
                        IconButton({ tab = "Updates" }) { Icon(Icons.Outlined.NotificationsNone, "Updates", tint = Ink2) }
                    }
                }
                if (state.loading) LinearProgressIndicator(Modifier.fillMaxWidth(), color = Ink2, trackColor = Hairline)
                else HorizontalDivider(color = Hairline)
            }
        }
    }, bottomBar = {
        Column {
            HorizontalDivider(color = Hairline)
            NavigationBar(containerColor = Paper, tonalElevation = 0.dp) {
                tabs.forEach { (name, icon) ->
                    NavigationBarItem(selected = current == name, onClick = { tab = name }, icon = { Icon(icon, name) }, label = { Text(name, fontSize = 12.sp) },
                        colors = NavigationBarItemDefaults.colors(selectedIconColor = Ink, selectedTextColor = Ink, indicatorColor = Hover, unselectedIconColor = Ink3, unselectedTextColor = Ink3))
                }
            }
        }
    }) { padding ->
        Column(Modifier.padding(padding).fillMaxSize()) {
            if (state.error.isNotEmpty()) Row(Modifier.padding(horizontal = 16.dp, vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) { Box(Modifier.weight(1f)) { Notice(state.error, true) }; IconButton({ state.error = "" }) { Icon(Icons.Outlined.Close, "Dismiss error", tint = Ink2) } }
            when (current) {
                "Home" -> HomeScreen(state, onReport = { overlay = "report" }, onHelpdesk = { value -> filter = value; tab = "Helpdesk" }, onManage = { overlay = it }, onTodo = { tab = "To do" }, onTicket = { openTicket(it) })
                "Helpdesk" -> HelpdeskScreen(state, filter, { filter = it }, { overlay = "report" }, { openTicket(it) })
                "To do" -> TodoScreen(state, onOpen = { openTicket(it) })
                "Updates" -> UpdatesScreen(state, onRead = { work { state.action("read_notifications"); state.refresh() } }, onTicket = { openTicket(it) })
                "Profile" -> ProfileScreen(state, onManage = { overlay = it }, onServer = { overlay = "server" }, onSignOut = {
                    scope.launch {
                        state.loading = true
                        state.clearAccess()
                        runCatching { state.api.signOut() }
                        CookieManager.getInstance().removeAllCookies(null)
                        state.clearAccess(); state.loading = false; state.error = ""; tab = "Home"
                    }
                })
            }
        }
    }
}

@Composable private fun WelcomeScreen(loading: Boolean, error: String, onSignIn: () -> Unit, onServer: () -> Unit) {
    Column(Modifier.fillMaxSize().background(Paper).systemBarsPadding().verticalScroll(rememberScrollState()).padding(24.dp), verticalArrangement = Arrangement.spacedBy(18.dp)) {
        Spacer(Modifier.height(28.dp))
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            BrandMark(44.dp)
            Text("campuscare", color = Ink, fontSize = 22.sp, fontWeight = FontWeight.Medium)
        }
        Text("Report a fault on campus.\nFollow it until it is fixed.", fontSize = 28.sp, lineHeight = 35.sp, fontWeight = FontWeight.Medium, color = Ink)
        Text("For BMSIT students and staff. Sign in with your college email and the code we send to it.", color = Ink2, fontSize = 16.sp, lineHeight = 24.sp)
        Panel {
            FeatureLine(Icons.Outlined.LocationOn, "Report on site", "A fresh location check and a camera photo go with every new complaint.")
            FeatureLine(Icons.Outlined.TaskAlt, "Track from anywhere", "See updates, confirm a repair or ask for a review from home.")
            FeatureLine(Icons.Outlined.FactCheck, "Triage for staff", "Verifiers and administrators see what to fix first, likely duplicates and reused photos.")
        }
        if (error.isNotEmpty()) Notice(error, true)
        if (loading) LinearProgressIndicator(Modifier.fillMaxWidth(), color = Ink2, trackColor = Hairline)
        PrimaryButton("Sign in and verify BMSIT email", !loading, onSignIn)
        Text("Use your official BMSIT account, then enter the code sent to that mailbox. Students need an approved, current enrolment record.", fontSize = 13.sp, lineHeight = 19.sp, color = Ink3)
        TextButton(onServer, Modifier.align(Alignment.CenterHorizontally)) { Text("Connection settings", color = Ink2) }
    }
}

@Composable private fun FeatureLine(icon: ImageVector, title: String, body: String) {
    Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        Icon(icon, null, tint = Ink3, modifier = Modifier.size(20.dp))
        Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Text(title, fontWeight = FontWeight.Medium, color = Ink, fontSize = 15.sp)
            Text(body, color = Ink3, fontSize = 14.sp, lineHeight = 20.sp)
        }
    }
}

@Composable private fun HomeScreen(state: AppState, onReport: () -> Unit, onHelpdesk: (String) -> Unit, onManage: (String) -> Unit, onTodo: () -> Unit, onTicket: (String) -> Unit) {
    val tickets = state.tickets
    val open = tickets.count { isLive(it) }
    val review = tickets.count { isReviewable(it) || it.string("reopen") == "pending" }
    val resolved = tickets.count { it.string("status") in listOf("resolved", "closed") }
    // Staff see the most urgent open complaints first; everyone else sees their latest.
    val shown = if (state.canReview) tickets.filter { isLive(it) }.sortedByDescending { it.int("priority_score") }.take(4) else tickets.take(4)
    val firstName = state.user.string("name").substringBefore(' ').ifBlank { "there" }
    LazyColumn(Modifier.fillMaxSize(), contentPadding = PaddingValues(16.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
        item { ScreenTitle("Hello, $firstName", "Report a fault, then follow it until it is fixed.") }
        if (state.organisation.bool("demo")) item { Notice("Demo workspace with sample records. Set up real reporting boundaries before a live report.") }
        item {
            Panel {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Text("Something needs fixing?", fontSize = 18.sp, fontWeight = FontWeight.Medium, color = Ink)
                        Text("Tell the facilities team in three steps. You need to be on campus to report.", fontSize = 14.sp, lineHeight = 20.sp, color = Ink3)
                    }
                    Icon(Icons.Outlined.Handyman, null, Modifier.size(30.dp), tint = Ink3)
                }
                PrimaryButton("Raise complaint", enabled = !state.loading && state.workspace.has("member"), onClick = onReport)
            }
        }
        item {
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                QuickTile("My requests", Icons.Outlined.ConfirmationNumber, Modifier.weight(1f)) { onHelpdesk("Mine") }
                if (state.canReview) QuickTile("Review queue", Icons.Outlined.FactCheck, Modifier.weight(1f)) { onHelpdesk("Review") }
                else QuickTile("Following", Icons.Outlined.Bookmarks, Modifier.weight(1f)) { onHelpdesk("Following") }
                if (state.canReview) QuickTile("To do", Icons.Outlined.TaskAlt, Modifier.weight(1f), onTodo)
                else QuickTile("Locations", Icons.Outlined.Apartment, Modifier.weight(1f)) { onManage("Locations") }
                QuickTile("Emergency", Icons.Outlined.SupportAgent, Modifier.weight(1f)) { onManage("Settings") }
            }
        }
        item {
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                CountTile("Open", open, Modifier.weight(1f))
                CountTile("In review", review, Modifier.weight(1f))
                CountTile("Resolved", resolved, Modifier.weight(1f))
            }
        }
        item { SectionHeading(if (state.canReview) "Needs your attention" else "Recent complaints", "View all") { onHelpdesk("All") } }
        if (shown.isEmpty()) item { EmptyState(if (state.canReview) "Nothing open" else "No complaints yet", if (state.canReview) "Open complaints will appear here, most urgent first." else "A new issue will appear here after you submit it.") }
        items(shown, key = { it.string("id") }) { t -> TicketCard(t) { onTicket(t.string("id")) } }
        item { Text("Location is requested only while you report. You choose the floor and room yourself.", color = Ink3, fontSize = 12.sp, modifier = Modifier.padding(vertical = 8.dp)) }
    }
}

@Composable private fun QuickTile(label: String, icon: ImageVector, modifier: Modifier, onClick: () -> Unit) {
    Surface(onClick, modifier, shape = RoundedCornerShape(10.dp), color = Paper2, border = BorderStroke(1.dp, Hairline)) {
        Column(Modifier.padding(horizontal = 6.dp, vertical = 14.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Icon(icon, null, Modifier.size(22.dp), tint = Ink2)
            Text(label, fontSize = 12.sp, lineHeight = 16.sp, color = Ink2, maxLines = 2, minLines = 2, textAlign = TextAlign.Center)
        }
    }
}

@Composable private fun HelpdeskScreen(state: AppState, filter: String, onFilter: (String) -> Unit, onReport: () -> Unit, onTicket: (String) -> Unit) {
    var search by remember { mutableStateOf("") }; var category by remember { mutableStateOf("All categories") }; var status by remember { mutableStateOf("All statuses") }
    val following = state.workspace.arr("following").strings()
    val tickets = state.tickets.filter { t ->
        (filter != "Mine" || t.bool("own")) && (filter != "Following" || t.string("id") in following) && (filter != "Review" || t.string("verification") in listOf("pending", "needs_info") || t.string("reopen") == "pending") && (filter != "Assigned" || t.string("assignee_id") == state.member.string("id")) && (category == "All categories" || t.string("category") == category) && (status == "All statuses" || ticketStatus(t) == status) && (search.isBlank() || listOf("title", "ticket_no", "building", "room").any { t.string(it).contains(search, true) })
    }
    val filters = listOf("All", "Mine", "Following") + if (state.canReview) listOf("Review", "Assigned") else if (state.member.string("role") == "technician") listOf("Assigned") else emptyList()
    Column(Modifier.fillMaxSize()) {
        LazyColumn(Modifier.weight(1f), contentPadding = PaddingValues(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            item { ScreenTitle("Helpdesk") }
            item { Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(8.dp)) { filters.forEach { name -> FilterTag(name, filter == name) { onFilter(name) } } } }
            item { OutlinedTextField(search, { search = it }, Modifier.fillMaxWidth(), singleLine = true, placeholder = { Text("Search complaints") }, leadingIcon = { Icon(Icons.Outlined.Search, null) }, shape = RoundedCornerShape(6.dp), colors = fieldColors()) }
            item { Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) { Box(Modifier.weight(1f)) { Picker("Category", category, (listOf("All categories") + categories).map { it to it }, { category = it }) }; Box(Modifier.weight(1f)) { Picker("Status", status, (listOf("All statuses") + state.tickets.map(::ticketStatus).distinct()).map { it to it }, { status = it }) } } }
            item { Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) { Reading(tickets.size.toString()); Text(if (tickets.size == 1) "complaint" else "complaints", fontSize = 13.sp, color = Ink3) } }
            if (tickets.isEmpty()) item { EmptyState("Nothing here yet", "Try another filter, or report a new issue.") }
            items(tickets, key = { it.string("id") }) { ticket -> TicketCard(ticket) { onTicket(ticket.string("id")) } }
        }
        HorizontalDivider(color = Hairline)
        Box(Modifier.background(Paper).padding(horizontal = 16.dp, vertical = 12.dp)) { PrimaryButton("Raise complaint", enabled = !state.loading && state.workspace.has("member"), onClick = onReport) }
    }
}

@Composable private fun UpdatesScreen(state: AppState, onRead: () -> Unit, onTicket: (String) -> Unit) {
    val notifications = state.workspace.arr("notifications").objects()
    LazyColumn(contentPadding = PaddingValues(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
        item { SectionHeading("Updates", "Mark all read", onRead) }
        if (notifications.isEmpty()) item { EmptyState("You’re all caught up", "Updates about your complaints will appear here.", Icons.Outlined.NotificationsNone) }
        items(notifications) { n ->
            val unread = n.long("read_at") == 0L
            Surface(onClick = { onTicket(n.string("complaint_id")) }, color = if (unread) Paper2 else Paper, shape = RoundedCornerShape(10.dp), border = BorderStroke(1.dp, Hairline)) {
                Row(Modifier.fillMaxWidth().padding(14.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    Icon(if (unread) Icons.Outlined.NotificationsActive else Icons.Outlined.NotificationsNone, null, Modifier.size(20.dp), tint = if (unread) Ink else Ink3)
                    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text(n.string("message"), color = if (unread) Ink else Ink2, fontWeight = if (unread) FontWeight.Medium else FontWeight.Normal, fontSize = 14.sp, lineHeight = 20.sp)
                        Reading(shortDate(n.long("created_at")), size = 12.sp)
                    }
                    if (unread) Pill("New")
                }
            }
        }
    }
}

@Composable private fun ProfileScreen(state: AppState, onManage: (String) -> Unit, onServer: () -> Unit, onSignOut: () -> Unit) {
    LazyColumn(contentPadding = PaddingValues(16.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
        item { ScreenTitle("My profile") }
        item {
            Panel {
                Row(horizontalArrangement = Arrangement.spacedBy(14.dp), verticalAlignment = Alignment.CenterVertically) {
                    Avatar(state.user.string("name", "CampusCare"), 52.dp)
                    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                        Text(state.user.string("name"), fontSize = 17.sp, fontWeight = FontWeight.Medium, color = Ink)
                        Text(state.user.string("email"), fontSize = 13.sp, color = Ink3, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        Spacer(Modifier.height(4.dp))
                        Pill(roleName(state.member.string("role")))
                    }
                }
            }
        }
        item {
            Panel {
                FeatureLine(Icons.Outlined.Shield, "Your access", "${state.organisation.string("name")}, ${state.member.string("site_scope").let { if (it == "*") "all authorised sites" else "selected sites" }}")
                FeatureLine(Icons.Outlined.LocationOn, "Location and camera", "Asked for only while you report a new issue. Progress stays available from anywhere.")
            }
        }
        item {
            Panel {
                if (state.isAdmin) {
                    MenuRow("People and access", Icons.Outlined.Groups) { onManage("People") }
                    MenuRow("Workspace settings", Icons.Outlined.Settings) { onManage("Settings") }
                }
                MenuRow("Locations", Icons.Outlined.Apartment) { onManage("Locations") }
                MenuRow("Connection settings", Icons.Outlined.Link, onServer)
                MenuRow("Sign out", Icons.Outlined.Logout, onSignOut)
            }
        }
        item { Text("CampusCare for Android ${BuildConfig.VERSION_NAME}\nBMSIT campus maintenance.", color = Ink3, fontSize = 12.sp, lineHeight = 18.sp) }
    }
}
