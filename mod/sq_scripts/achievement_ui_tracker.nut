//============================================================================================================
//
//	Achievement UI Tracker
//
//	Press F10 during a mission to show or hide an achievement tracker panel:
//	  - loot collected out of the mission's total possible loot
//	  - playthrough progress for Rest in Pieces, Pleasant Dreams, Subtle Entrance,
//	    Breaking and Entering, Spend money to make money, Aerial Assault and Lights Out
//	  - whether the run is still eligible for Pacifist, Master Thief and Expert
//
//	Pacifist, Master Thief and Expert are judged by the game when the campaign ends (after the final
//	cutscene), all in one check in the executable:
//	  Pacifist      DrSCmDmgDeal <= 19
//	  Master Thief  DrSCmLootTotal != 0 && DrSCmLoot == DrSCmLootTotal
//	  Expert        DrAchMinDifficulty >= 2
//	None of these looks at where the run started, so a mission-select run can still earn Pacifist, and
//	Master Thief as long as it includes a mission with loot. Mission-select runs start with
//	DrAchMinDifficulty at 0, so they can't earn Expert.
//
//	F10 is unbound in the game's default controls (F1-F9 are inventory shortcuts).
//
//	All values come from the game's own stat counters (quest variables). The game only adds a
//	mission's stats to the playthrough totals ("DrSCm...") when the mission ends, so live progress
//	is playthrough total + this mission's count.
//
//============================================================================================================

// --- Settings ---------------------------------------------------------------------------------------------
const AUT_TOGGLE_KEY  = 0x844;   // F10: special-key flag (0x800) | scancode 0x44
const AUT_KEY_SPECIAL = 0x800;
const AUT_PANEL_X     = 40;      // panel position (pixels from the top-left corner)
const AUT_PANEL_Y     = 120;

// Total possible loot per map file. Map files follow strings/english/TITLES.STR (title_N = missN.mis).
// These are the Expert totals; missions whose total changes with difficulty are listed below.
::g_AUTLootTotals <- {
	miss1  = 50,     // A Keeper's Training
	miss2  = 1429,   // Lord Bafford's Manor
	miss3  = 1688,   // Break from Cragscleft Prison
	miss4  = 2450,   // Down in the Bonehoard
	miss5  = 2705,   // Assassins
	miss15 = 2716,   // Thieves' Guild
	miss6  = 2656,   // The Sword (per the game's Expert end-of-mission screen)
	miss7  = 2635,   // The Haunted Cathedral
	miss16 = 2812,   // The Mage Towers
	miss9  = 3205,   // The Lost City
	miss17 = 2920,   // Song of the Caverns
	miss10 = 2758,   // Undercover
	miss11 = 2126,   // Return to the Cathedral
	miss12 = 1980,   // Escape! (plus the purse holding the previous mission's loot, added in UpdateLootMax)
	miss13 = 100,    // Strange Bedfellows
	miss14 = 0,      // Into the Maw of Chaos
};

// Totals on Normal (difficulty 0) and Hard (difficulty 1), where they differ from Expert.
::g_AUTLootTotalsNormal <- {
	miss3  = 1938,   // Break from Cragscleft Prison
	miss4  = 2265,   // Down in the Bonehoard
	miss7  = 2835,   // The Haunted Cathedral
};
::g_AUTLootTotalsHard <- {
	miss3  = 1738,   // Break from Cragscleft Prison
	miss4  = 2215,   // Down in the Bonehoard
	miss7  = 2835,   // The Haunted Cathedral
};

// Panel visibility survives script reloads (e.g. moving to the next mission).
if (!("g_AUTVisible" in getroottable())) ::g_AUTVisible <- false;

if ("g_AUTTracker" in getroottable() && ::g_AUTTracker != null) {
	DarkOverlay.RemoveHandler(::g_AUTTracker);
	::g_AUTTracker = null;
}

class AUTTracker extends IDarkOverlayHandler
{
	m_failed      = false;
	m_map         = null;
	m_lootMax     = -1;     // -1 = unknown map (e.g. fan missions)
	m_sawKeyDown  = false;

	// --- Keybind -------------------------------------------------------------------------------------------

	function BoundKeyLabel()
	{
		try {
			local desc = DarkUI.DescribeKeyBinding("set aut_toggle 1");
			if (desc != null) return desc.tostring();
		} catch (e) {
		}
		return "";
	}

	function HasCustomBind()
	{
		try {
			return DarkUI.IsCommandBound("set aut_toggle 1");
		} catch (e) {
		}
		return false;
	}

	// --- Input ---------------------------------------------------------------------------------------------

	function HandleKey(ch, keycode)
	{
		if (HasCustomBind()) return false;
		if ((keycode & (0xFF | AUT_KEY_SPECIAL)) != AUT_TOGGLE_KEY) return false;

		local isDown = (keycode & KB_FLAG_DOWN) != 0;
		if (isDown) m_sawKeyDown = true;

		// Toggle on press. Fallback: if this engine only ever reports releases, toggle on those.
		if (isDown || !m_sawKeyDown) {
			::g_AUTVisible = !::g_AUTVisible;
		}
		return true;   // F10 is ours; don't pass it on
	}

	// --- Drawing -------------------------------------------------------------------------------------------

	function DrawHUD()
	{
		if (m_failed) return;

		if (Engine.ConfigIsDefined("aut_toggle")) {
			Debug.Command("unset", "aut_toggle");
			::g_AUTVisible = !::g_AUTVisible;
		}

		// Only capture raw F10 keypresses when no user.bnd toggle key is bound.
		if (!HasCustomBind()) {
			DarkOverlay.SetKeyboardInputCapture(true);
		}

		if (!::g_AUTVisible) return;
		if (Q("HideInterface") != 0) return;

		try {
			Draw();
		} catch (e) {
			m_failed = true;
			print("[AchievementUITracker] disabled after error: " + e);
		}
	}

	function Q(name)
	{
		return Quest.Exists(name) ? Quest.Get(name) : 0;
	}

	function MapName()
	{
		local name = string();
		Version.GetMap(name);
		name = name.tostring().tolower();
		if (name.len() > 4 && name.slice(-4) == ".mis") name = name.slice(0, -4);
		return name;
	}

	function Difficulty()
	{
		if (Quest.Exists("difficulty")) return Quest.Get("difficulty");
		return Q("Difficulty");
	}

	// Value of the loot the player is carrying right now. The quest variable TOTAL_LOOT is only
	// updated when a mission ends, so it can't be used for live progress.
	function CarriedLoot()
	{
		local player = Object.Named("Player");
		if (player == 0) return 0;
		local total = 0;
		foreach (l in Link.GetAll("Contains", player)) {
			local obj = sLink(l).dest;
			if (!Property.Possessed(obj, "Loot")) continue;
			foreach (field in ["Gold", "Gems", "Art"]) {
				local v = Property.Get(obj, "Loot", field);
				if (v != null) total += v.tointeger();
			}
		}
		return total;
	}

	function UpdateLootMax()
	{
		local map = MapName();
		if (map == m_map) return;
		m_map = map;

		if (!(map in ::g_AUTLootTotals)) {
			m_lootMax = -1;
			print("[AchievementUITracker] no loot total known for map '" + map + "'");
			return;
		}
		m_lootMax = ::g_AUTLootTotals[map];
		local diff = Difficulty();
		if (diff == 0 && map in ::g_AUTLootTotalsNormal) m_lootMax = ::g_AUTLootTotalsNormal[map];
		if (diff == 1 && map in ::g_AUTLootTotalsHard)   m_lootMax = ::g_AUTLootTotalsHard[map];
		// Escape!: a purse (script LastMissionLoot) hands back the loot from the previous mission, and the
		// game counts it in this mission's total. Its value is the money the mission started with.
		if (map == "miss12") m_lootMax += Q("DrSMoneyStart");
		print("[AchievementUITracker] " + map + ": total possible loot " + m_lootMax);
	}

	function Draw()
	{
		UpdateLootMax();

		local COLOR_TEXT   = [239, 215, 191];
		local COLOR_HEADER = [251, 251, 254];
		local COLOR_GOOD   = [148, 255, 82];
		local COLOR_BAD    = [208, 69, 58];
		local COLOR_NOTE   = [148, 150, 148];

		local rows = [];   // each row: [name, value, color] or [header text]

		// Mission
		local loot = CarriedLoot();
		rows.push(["Mission"]);
		if (m_lootMax >= 0) {
			rows.push(["Loot", loot + " / " + m_lootMax, loot >= m_lootMax ? COLOR_GOOD : COLOR_TEXT]);
		} else {
			rows.push(["Loot", loot + " / ?", COLOR_TEXT]);
		}

		// Playthrough progress
		local function progress(name, value, goal) {
			rows.push([name, value + " / " + goal, value >= goal ? COLOR_GOOD : COLOR_TEXT]);
		}
		rows.push(["Playthrough progress"]);
		progress("Rest in Pieces",            Q("DrAchAsperseZombies"),                      10);
		progress("Pleasant Dreams",           Q("DrSCmKnockout") + Q("DrSKnockout"),           50);
		progress("Subtle Entrance",           Q("DrAchBreakDoors"),                           3);
		progress("Breaking and Entering",     Q("DrSCmLockPickDoors") + Q("DrSLockPickDoors"), 25);
		progress("Spend money to make money", Q("DrAchFindAllLoot"),                          3);
		progress("Aerial Assault",            Q("DrSCmAerials") + Q("DrSAerials"),             10);
		progress("Lights Out",                Q("DrAchDouseTorches"),                         100);

		// Eligibility
		local function eligible(name, ok, note) {
			rows.push([name, ok ? "Yes" : "No", ok ? COLOR_GOOD : COLOR_BAD, note]);
		}
		local damage = Q("DrSCmDmgDeal") + Q("DrSDmgDealt");
		local missed = Q("DrSCmLootTotal") - Q("DrSCmLoot");
		rows.push(["Still eligible this playthrough?"]);
		eligible("Pacifist", damage < 20, "damage dealt " + damage + ", must stay under 20");
		if (missed > 0) {
			eligible("Master Thief", false, "loot missed in finished missions: " + missed);
		} else if (Q("DrSCmLootTotal") == 0 && m_lootMax == 0) {
			// The game needs a non-zero campaign loot total, so a run that only plays the final mission can't earn it.
			eligible("Master Thief", false, "no loot in this run");
		} else {
			eligible("Master Thief", true, "loot missed in finished missions: 0");
		}
		// DrAchMinDifficulty (lowest difficulty played this run) doesn't exist until the game first records
		// it, e.g. in A Keeper's Training on a new game; until then the current difficulty is the minimum.
		// Mission-select runs set it to 0 at the start.
		local minDiff = Quest.Exists("DrAchMinDifficulty") ? Quest.Get("DrAchMinDifficulty") : Difficulty();
		eligible("Expert",       Difficulty() == 2 && minDiff >= 2, null);

		// Measure
		local w = int_ref(), h = int_ref();
		DarkOverlay.GetStringSize("Ag", w, h);
		local lineH = h.tointeger() + 4;
		local nameW = 0;
		foreach (row in rows) {
			if (row.len() == 1) continue;
			DarkOverlay.GetStringSize(row[0], w, h);
			if (w.tointeger() > nameW) nameW = w.tointeger();
		}
		local valueX = AUT_PANEL_X + 16 + nameW + 24;

		// Draw
		local y = AUT_PANEL_Y;
		foreach (row in rows) {
			if (row.len() == 1) {
				y += lineH / 2;
				Text(row[0], AUT_PANEL_X, y, COLOR_HEADER);
				y += lineH;
				continue;
			}
			Text(row[0], AUT_PANEL_X + 16, y, COLOR_TEXT);
			local valueText = row[1];
			Text(valueText, valueX, y, row[2]);
			if (row.len() > 3 && row[3] != null) {
				DarkOverlay.GetStringSize(valueText, w, h);
				Text("(" + row[3] + ")", valueX + w.tointeger() + 12, y, COLOR_NOTE);
			}
			y += lineH;
		}
		local bound = BoundKeyLabel();
		local hint = (bound != "") ? (bound + ": hide") : "F10: hide";
		Text(hint, AUT_PANEL_X, y + lineH / 2, COLOR_NOTE);
	}

	function Text(text, x, y, color)
	{
		DarkOverlay.SetTextColor(0, 0, 0);
		DarkOverlay.DrawString(text, x + 1, y + 1);
		DarkOverlay.SetTextColor(color[0], color[1], color[2]);
		DarkOverlay.DrawString(text, x, y);
	}
}

::g_AUTTracker <- AUTTracker();
DarkOverlay.AddHandler(::g_AUTTracker);
print("[AchievementUITracker] registered (F10 toggles the tracker)");
