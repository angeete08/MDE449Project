"""Portable this-week edits: exercise swaps, moved workouts and skipped workouts.

A week stores its edits in an optional "changes" field. The generated plan stays the
baseline; edits are applied on top, so saved weeks can still be validated exactly.
"""

# Exercises in one group train a similar area. Bird dog is the equipment-free back option.
glob EXERCISE_GROUPS: list[list[str]] = [
    ["Chair squat", "Reverse lunge", "Calf raise", "Goblet squat", "Dumbbell reverse lunge", "Leg press",
        "Glute bridge", "Dumbbell Romanian deadlift", "Leg curl machine"],
    ["Incline push-up", "Wall push-up", "Dumbbell floor press", "Dumbbell shoulder press", "Chest press machine", "Cable chest press"],
    ["Dumbbell row", "Seated cable row", "Lat pulldown", "Bird dog"],
    ["Dead bug", "Bird dog"]
];

def exercise_gear(name: str) -> str {
    if name in ["Leg press", "Leg curl machine", "Chest press machine", "Cable chest press", "Seated cable row", "Lat pulldown"] { return "gym"; }
    if name in ["Goblet squat"] or "Dumbbell" in name { return "dumbbells"; }
    return "no equipment";
}

def swap_options(name: str, taken: list[str]) -> list[str] {
    options: list[str] = [];
    for group in EXERCISE_GROUPS {
        if name in group {
            for other in group {
                if other != name and other not in taken and other not in options { options.append(other); }
            }
        }
    }
    return options;
}

def is_skipped(week: dict[str, any], index: int) -> bool {
    return index in week.get("changes", {}).get("skipped", []);
}

# slots[i] names the generated day whose workout now sits on day i.
def apply_changes(base: list[dict[str, any]], changes: dict[str, any]) -> list[dict[str, any]] {
    slots = changes.get("slots", [0, 1, 2, 3, 4, 5, 6]);
    swaps = changes.get("swaps", {});
    result: list[dict[str, any]] = [];
    for (i, place) in enumerate(base) {
        moved: dict[str, any] = {**base[slots[i]], "day": place["day"], "index": i};
        if place.get("date") { moved["date"] = place["date"]; }
        chosen = swaps.get(str(i), {});
        moved["exercises"] = [{**e, "name": chosen.get(str(j), e["name"])} for (j, e) in enumerate(moved["exercises"])];
        result.append(moved);
    }
    return result;
}

# Server-side check of a stored "changes" value. Returns only meaningful fields.
def clean_changes(value: any, base: list[dict[str, any]]) -> dict[str, any] {
    if not isinstance(value, dict) { raise ValueError("Invalid plan changes."); }
    for key in value {
        if key not in ["slots", "swaps", "skipped"] { raise ValueError("Invalid plan changes."); }
    }
    clean: dict[str, any] = {};
    slots = value.get("slots", [0, 1, 2, 3, 4, 5, 6]);
    if not isinstance(slots, list) or any([not isinstance(s, int) or isinstance(s, bool) for s in slots]) or sorted(slots) != list(range(7)) {
        raise ValueError("Invalid moved workouts.");
    }
    if slots != list(range(7)) { clean["slots"] = list(slots); }
    plan = apply_changes(base, clean);
    swaps = value.get("swaps", {});
    if not isinstance(swaps, dict) { raise ValueError("Invalid exercise swaps."); }
    kept: dict[str, any] = {};
    for (key, chosen) in swaps.items() {
        if key not in [str(i) for i in range(7)] or not isinstance(chosen, dict) { raise ValueError("Invalid exercise swaps."); }
        exercises = plan[int(key)]["exercises"];
        mine: dict[str, str] = {};
        for (spot, name) in chosen.items() {
            if spot not in [str(i) for i in range(len(exercises))] or not isinstance(name, str) { raise ValueError("Invalid exercise swap."); }
            original = exercises[int(spot)]["name"];
            if name == original { continue; }
            if name not in swap_options(original, []) { raise ValueError("Choose a listed alternative exercise."); }
            mine[spot] = name;
        }
        if mine {
            names = [mine.get(str(j), e["name"]) for (j, e) in enumerate(exercises)];
            if len(set(names)) != len(names) { raise ValueError("That exercise is already in this workout."); }
            kept[key] = mine;
        }
    }
    if kept { clean["swaps"] = kept; }
    skipped = value.get("skipped", []);
    if not isinstance(skipped, list) { raise ValueError("Invalid skipped workouts."); }
    for index in skipped {
        if not isinstance(index, int) or isinstance(index, bool) or index not in range(7) or plan[index]["rest"] { raise ValueError("Invalid skipped workout."); }
    }
    if len(set(skipped)) != len(skipped) { raise ValueError("Invalid skipped workouts."); }
    if skipped { clean["skipped"] = sorted(skipped); }
    return clean;
}
