package com.campuscare.app

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/*
 * Hallmark Console, the graphite dark system the website uses (app/tokens.css), converted from OKLCH to sRGB.
 * Amber marks a person, the one primary action on a screen or the current step. Cool blue marks a measured
 * reading: ids, times, counts and scores. Green and red are for status only. No shadows, 1 dp hairlines,
 * radius 10 for cards, 6 for controls and 4 for chips.
 */
val Paper = Color(0xFF0D1013)
val Paper2 = Color(0xFF15191C)
val Paper3 = Color(0xFF06080B)
val Hover = Color(0xFF1E2226)
val Ink = Color(0xFFECEFF2)
val Ink2 = Color(0xFFC3C8CC)
val Ink3 = Color(0xFF9DA2A8)
val Hairline = Color(0xFF2D3135)
val HairlineStrong = Color(0xFF484E54)
val Signal = Color(0xFFF7B83D)
val SignalInk = Color(0xFF1C0E00)
val SignalSoft = Color(0xFF38280A)
val SignalLine = Color(0xFF6B552D)
val Cool = Color(0xFF6EBCFC)
val CoolSoft = Color(0xFF142E43)
val CoolLine = Color(0xFF314D65)
val Ok = Color(0xFF61CB7C)
val OkSoft = Color(0xFF162519)
val OkLine = Color(0xFF2D533B)
val Bad = Color(0xFFF66D67)
val BadSoft = Color(0xFF2F1A18)
val BadLine = Color(0xFF6C3937)
val Serious = Color(0xFFF08E54)

/** The website uses Atkinson Hyperlegible Mono for readings; the system monospace stands in for it. */
val Mono: FontFamily = FontFamily.Monospace

val categories = listOf("Electrical", "Plumbing", "Furniture", "Classroom technology", "Drinking water", "Appliances", "Lifts", "Gym equipment", "Other")

private val ConsoleColors = darkColorScheme(
    primary = Ink, onPrimary = Paper, primaryContainer = Hover, onPrimaryContainer = Ink, inversePrimary = Paper,
    secondary = Ink2, onSecondary = Paper, secondaryContainer = Hover, onSecondaryContainer = Ink,
    tertiary = Cool, onTertiary = Paper, tertiaryContainer = CoolSoft, onTertiaryContainer = Ink,
    background = Paper, onBackground = Ink, surface = Paper, onSurface = Ink, surfaceVariant = Paper2, onSurfaceVariant = Ink3,
    surfaceTint = Paper, inverseSurface = Ink, inverseOnSurface = Paper,
    error = Bad, onError = Paper, errorContainer = BadSoft, onErrorContainer = Ink,
    outline = HairlineStrong, outlineVariant = Hairline, scrim = Color(0xFF020305),
    surfaceBright = Hover, surfaceDim = Paper3, surfaceContainerLowest = Paper3, surfaceContainerLow = Paper,
    surfaceContainer = Paper2, surfaceContainerHigh = Paper2, surfaceContainerHighest = Hover,
)

private val ConsoleShapes = Shapes(
    extraSmall = RoundedCornerShape(4.dp), small = RoundedCornerShape(6.dp), medium = RoundedCornerShape(10.dp),
    large = RoundedCornerShape(10.dp), extraLarge = RoundedCornerShape(10.dp),
)

@Composable fun CampusTheme(content: @Composable () -> Unit) {
    MaterialTheme(colorScheme = ConsoleColors, shapes = ConsoleShapes, content = content)
}

fun categoryIcon(name: String): ImageVector = when (name) {
    "Electrical" -> Icons.Outlined.Bolt
    "Plumbing", "Drinking water" -> Icons.Outlined.WaterDrop
    "Furniture" -> Icons.Outlined.Chair
    "Classroom technology" -> Icons.Outlined.Tv
    "Appliances" -> Icons.Outlined.LocalLaundryService
    "Lifts" -> Icons.Outlined.Elevator
    "Gym equipment" -> Icons.Outlined.FitnessCenter
    else -> Icons.Outlined.Build
}

/** The building mark from the website's favicon. */
@Composable fun BrandMark(size: Dp = 32.dp) {
    Surface(Modifier.size(size), shape = RoundedCornerShape(8.dp), color = Paper2, border = BorderStroke(1.dp, Hairline)) {
        Box(contentAlignment = Alignment.Center) {
            Icon(painterResource(R.drawable.ic_campuscare_mark), null, Modifier.size(size * 0.7f), tint = Ink)
        }
    }
}

@Composable fun ScreenTitle(title: String, subtitle: String? = null) {
    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Text(title, fontSize = 24.sp, lineHeight = 30.sp, fontWeight = FontWeight.Medium, color = Ink)
        if (subtitle != null) Text(subtitle, fontSize = 14.sp, lineHeight = 20.sp, color = Ink3)
    }
}

@Composable fun Panel(modifier: Modifier = Modifier, content: @Composable ColumnScope.() -> Unit) {
    Surface(modifier.fillMaxWidth(), shape = RoundedCornerShape(10.dp), color = Paper2, border = BorderStroke(1.dp, Hairline)) {
        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp), content = content)
    }
}

@Composable fun SectionHeading(title: String, action: String? = null, onClick: () -> Unit = {}) {
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text(title, Modifier.weight(1f), fontSize = 17.sp, fontWeight = FontWeight.Medium, color = Ink)
        if (action != null) TextButton(onClick) { Text(action, fontSize = 14.sp, color = Ink2) }
    }
}

/** The one amber action on a screen. */
@Composable fun PrimaryButton(text: String, enabled: Boolean = true, onClick: () -> Unit) {
    Button(onClick, Modifier.fillMaxWidth().heightIn(min = 48.dp), enabled = enabled, shape = RoundedCornerShape(6.dp),
        colors = ButtonDefaults.buttonColors(containerColor = Signal, contentColor = SignalInk, disabledContainerColor = Hover, disabledContentColor = Ink3),
        elevation = null) { Text(text, fontSize = 15.sp, fontWeight = FontWeight.Medium) }
}

@Composable fun SecondaryButton(text: String, modifier: Modifier = Modifier, enabled: Boolean = true, icon: ImageVector? = null, onClick: () -> Unit) {
    OutlinedButton(onClick, modifier.heightIn(min = 44.dp), enabled = enabled, shape = RoundedCornerShape(6.dp), border = BorderStroke(1.dp, HairlineStrong),
        colors = ButtonDefaults.outlinedButtonColors(contentColor = Ink, disabledContentColor = Ink3)) {
        if (icon != null) { Icon(icon, null, Modifier.size(18.dp)); Spacer(Modifier.width(8.dp)) }
        Text(text, fontSize = 14.sp, fontWeight = FontWeight.Medium)
    }
}

enum class ButtonKind { Primary, Outline, Ghost }

/** A compact button for rows in a list. */
@Composable fun SmallButton(text: String, kind: ButtonKind = ButtonKind.Outline, enabled: Boolean = true, onClick: () -> Unit) {
    val padding = PaddingValues(horizontal = 14.dp, vertical = 6.dp)
    when (kind) {
        ButtonKind.Primary -> Button(onClick, Modifier.heightIn(min = 36.dp), enabled = enabled, shape = RoundedCornerShape(6.dp),
            colors = ButtonDefaults.buttonColors(containerColor = Signal, contentColor = SignalInk, disabledContainerColor = Hover, disabledContentColor = Ink3),
            elevation = null, contentPadding = padding) { Text(text, fontSize = 13.sp, fontWeight = FontWeight.Medium) }
        ButtonKind.Outline -> OutlinedButton(onClick, Modifier.heightIn(min = 36.dp), enabled = enabled, shape = RoundedCornerShape(6.dp),
            border = BorderStroke(1.dp, HairlineStrong), colors = ButtonDefaults.outlinedButtonColors(contentColor = Ink, disabledContentColor = Ink3),
            contentPadding = padding) { Text(text, fontSize = 13.sp, fontWeight = FontWeight.Medium) }
        ButtonKind.Ghost -> TextButton(onClick, Modifier.heightIn(min = 36.dp), enabled = enabled, shape = RoundedCornerShape(6.dp),
            contentPadding = padding) { Text(text, fontSize = 13.sp, color = if (enabled) Ink2 else Ink3) }
    }
}

@Composable fun Notice(text: String, error: Boolean = false) {
    Surface(color = if (error) BadSoft else Paper2, shape = RoundedCornerShape(6.dp), border = BorderStroke(1.dp, if (error) BadLine else Hairline)) {
        Row(Modifier.fillMaxWidth().padding(12.dp), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Icon(if (error) Icons.Outlined.ErrorOutline else Icons.Outlined.Info, null, tint = if (error) Bad else Ink3, modifier = Modifier.size(18.dp))
            Text(text, color = if (error) Ink else Ink2, fontSize = 14.sp, lineHeight = 20.sp)
        }
    }
}

@Composable fun fieldColors(): TextFieldColors = OutlinedTextFieldDefaults.colors(
    focusedTextColor = Ink, unfocusedTextColor = Ink, disabledTextColor = Ink3,
    focusedContainerColor = Paper3, unfocusedContainerColor = Paper3, disabledContainerColor = Paper3,
    cursorColor = Signal, focusedBorderColor = Signal, unfocusedBorderColor = HairlineStrong, disabledBorderColor = Hairline,
    focusedLabelColor = Signal, unfocusedLabelColor = Ink3, focusedLeadingIconColor = Ink2, unfocusedLeadingIconColor = Ink3,
    focusedPlaceholderColor = Ink3, unfocusedPlaceholderColor = Ink3,
)

@Composable fun FormField(label: String, value: String, onValueChange: (String) -> Unit, multiline: Boolean = false, modifier: Modifier = Modifier) {
    OutlinedTextField(value, onValueChange, modifier.fillMaxWidth(), label = { Text(label) }, singleLine = !multiline,
        minLines = if (multiline) 3 else 1, shape = RoundedCornerShape(6.dp), colors = fieldColors())
}

@Composable fun Picker(label: String, value: String, options: List<Pair<String, String>>, onSelect: (String) -> Unit, enabled: Boolean = true) {
    var expanded by remember { mutableStateOf(false) }
    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Text(label, color = Ink3, fontSize = 13.sp)
        Box {
            OutlinedButton({ expanded = true }, Modifier.fillMaxWidth().heightIn(min = 48.dp), enabled = enabled && options.isNotEmpty(),
                shape = RoundedCornerShape(6.dp), border = BorderStroke(1.dp, HairlineStrong),
                colors = ButtonDefaults.outlinedButtonColors(containerColor = Paper3, contentColor = Ink, disabledContainerColor = Paper3, disabledContentColor = Ink3),
                contentPadding = PaddingValues(start = 14.dp, end = 10.dp)) {
                val selected = options.find { it.first == value }?.second
                Text(selected ?: "Select ${label.lowercase()}", Modifier.weight(1f), color = if (selected == null) Ink3 else Ink, fontSize = 15.sp,
                    fontWeight = FontWeight.Normal, maxLines = 2, overflow = TextOverflow.Ellipsis)
                Icon(Icons.Outlined.ExpandMore, null, tint = Ink3)
            }
            DropdownMenu(expanded, { expanded = false }, modifier = Modifier.heightIn(max = 360.dp)) {
                options.forEach { (id, name) ->
                    DropdownMenuItem(text = { Text(name, color = if (id == value) Ink else Ink2) }, onClick = { onSelect(id); expanded = false })
                }
            }
        }
    }
}

/** A filter toggle, like the website's segmented filters. */
@Composable fun FilterTag(label: String, selected: Boolean, onClick: () -> Unit) {
    Surface(onClick, shape = RoundedCornerShape(6.dp), color = if (selected) Hover else Color.Transparent,
        border = BorderStroke(1.dp, if (selected) HairlineStrong else Hairline)) {
        Text(label, Modifier.padding(horizontal = 12.dp, vertical = 7.dp), fontSize = 13.sp, color = if (selected) Ink else Ink2)
    }
}

enum class Tone { Amber, Blue, Green, Rose, Neutral }

/** Matches statusColor in lib/domain.ts. */
fun statusTone(label: String): Tone = when (label) {
    "Resolved", "Closed" -> Tone.Green
    "Pending verification", "Needs information", "On hold", "Reopening requested" -> Tone.Amber
    "Not confirmed" -> Tone.Rose
    else -> Tone.Blue
}

/** The website's .pill: a 1 dp border, a soft fill and ink text. */
@Composable fun Pill(label: String, tone: Tone = Tone.Neutral) {
    val line = when (tone) { Tone.Amber -> SignalLine; Tone.Blue -> CoolLine; Tone.Green -> OkLine; Tone.Rose -> BadLine; Tone.Neutral -> HairlineStrong }
    val fill = when (tone) { Tone.Amber -> SignalSoft; Tone.Blue -> CoolSoft; Tone.Green -> OkSoft; Tone.Rose -> BadSoft; Tone.Neutral -> Color.Transparent }
    Surface(color = fill, shape = RoundedCornerShape(4.dp), border = BorderStroke(1.dp, line)) {
        Text(label, Modifier.padding(horizontal = 7.dp, vertical = 3.dp), fontSize = 12.sp, color = if (tone == Tone.Neutral) Ink2 else Ink, maxLines = 1)
    }
}

@Composable fun StatusPill(label: String) { Pill(label, statusTone(label)) }

/** A measured reading: monospace and cool blue unless a colour is given. */
@Composable fun Reading(text: String, modifier: Modifier = Modifier, size: TextUnit = 13.sp, color: Color = Cool) {
    Text(text, modifier, color = color, fontSize = size, fontFamily = Mono, maxLines = 1)
}

/** The website's PriorityBadge: the score as a reading, then the band. */
@Composable fun PriorityTag(score: Int, band: String) {
    if (band.isEmpty()) return
    val color = when (band) { "Critical" -> Bad; "High" -> Serious; "Medium" -> Ink2; else -> Ink3 }
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(5.dp)) {
        Reading(score.toString())
        Text(band, color = color, fontSize = 12.sp, maxLines = 1)
    }
}

/** People are amber. */
@Composable fun Avatar(name: String, size: Dp = 36.dp) {
    Surface(Modifier.size(size), shape = RoundedCornerShape(6.dp), color = SignalSoft, border = BorderStroke(1.dp, SignalLine)) {
        Box(contentAlignment = Alignment.Center) {
            Text(initials(name), color = Signal, fontSize = (size.value * 0.36f).sp, fontWeight = FontWeight.Medium, maxLines = 1)
        }
    }
}

@Composable fun CountTile(label: String, value: Int, modifier: Modifier = Modifier, onClick: (() -> Unit)? = null) {
    Surface(modifier, color = Paper2, shape = RoundedCornerShape(10.dp), border = BorderStroke(1.dp, Hairline)) {
        Column(Modifier.fillMaxWidth().clickable(enabled = onClick != null) { onClick?.invoke() }.padding(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Reading(value.toString(), size = 22.sp, color = if (value > 0) Cool else Ink3)
            Text(label, fontSize = 12.sp, lineHeight = 16.sp, color = Ink3, maxLines = 2, minLines = 2)
        }
    }
}

@Composable fun TicketCard(t: JSONObject, onClick: () -> Unit) {
    Surface(onClick, shape = RoundedCornerShape(10.dp), border = BorderStroke(1.dp, Hairline), color = Paper2, modifier = Modifier.fillMaxWidth()) {
        Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Reading(t.string("ticket_no"), size = 12.sp)
                Icon(categoryIcon(t.string("category")), null, Modifier.size(16.dp), tint = Ink3)
                Text(t.string("category"), Modifier.weight(1f), fontSize = 12.sp, color = Ink3, maxLines = 1, overflow = TextOverflow.Ellipsis)
                if (t.has("priority_band")) PriorityTag(t.int("priority_score"), t.string("priority_band"))
            }
            Text(t.string("title"), fontSize = 16.sp, lineHeight = 22.sp, fontWeight = FontWeight.Medium, color = Ink, maxLines = 2, overflow = TextOverflow.Ellipsis)
            val place = listOf(t.string("building"), t.string("floor"), t.string("room")).filter { it.isNotEmpty() }.joinToString(", ")
            if (place.isNotEmpty()) Text(place, color = Ink3, fontSize = 13.sp, maxLines = 2, overflow = TextOverflow.Ellipsis)
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween) {
                StatusPill(ticketStatus(t))
                Text(ago(t.long("created_at")), color = Ink3, fontSize = 12.sp)
            }
        }
    }
}

@Composable fun EmptyState(title: String, body: String, icon: ImageVector = Icons.Outlined.TaskAlt) {
    Column(Modifier.fillMaxWidth().padding(horizontal = 24.dp, vertical = 28.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Icon(icon, null, Modifier.size(32.dp), tint = Ink3)
        Text(title, fontSize = 16.sp, fontWeight = FontWeight.Medium, color = Ink, textAlign = TextAlign.Center)
        Text(body, color = Ink3, fontSize = 14.sp, lineHeight = 20.sp, textAlign = TextAlign.Center)
    }
}

@Composable fun MenuRow(text: String, icon: ImageVector, onClick: () -> Unit) {
    Row(Modifier.fillMaxWidth().clickable(onClick = onClick).padding(vertical = 12.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        Icon(icon, null, Modifier.size(20.dp), tint = Ink3)
        Text(text, Modifier.weight(1f), fontSize = 15.sp, color = Ink)
        Icon(Icons.Outlined.ChevronRight, null, tint = Ink3)
    }
}

fun roleName(role: String): String = when (role) {
    "admin" -> "Administrator"
    "verifier" -> "Verifier"
    "technician" -> "Maintenance staff"
    else -> "Reporter"
}

fun initials(name: String): String =
    name.split(' ', '@', '.').filter { it.isNotEmpty() }.take(2).joinToString("") { it.take(1) }.uppercase().ifEmpty { "U" }

fun capitalise(text: String): String = text.replaceFirstChar { it.uppercase() }

/** The website's ago(): hours for the first day, then days. */
fun ago(time: Long, now: Long = System.currentTimeMillis()): String {
    if (time <= 0L) return ""
    val hours = maxOf(0L, (now - time) / 3_600_000L)
    return when {
        hours < 1 -> "Just now"
        hours < 24 -> "${hours}h ago"
        else -> "${hours / 24}d ago"
    }
}

fun shortDate(time: Long): String = if (time == 0L) "" else SimpleDateFormat("d MMM, h:mm a", Locale.getDefault()).format(Date(time))
