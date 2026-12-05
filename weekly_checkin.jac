"""Portable weekly check-in: a summary of the week and how it shapes the next one."""
import from workout_rules { completed_indices }
import from plan_changes { is_skipped }

glob CHECKIN_ANSWERS: list[str] = ["working", "too_hard", "too_easy"];

def week_summary(week: dict[str, any]) -> dict[str, int] {
    planned = 0;
    done = 0;
    started = 0;
    skipped = 0;
    ratings = {"easy": 0, "right": 0, "hard": 0};
    for day in week["plan"] {
        if day["rest"] { continue; }
        planned += 1;
        checked = len(completed_indices(week, day));
        rating = week["feedback"].get(str(day["index"]), "");
        if rating { ratings[rating] += 1; }
        if is_skipped(week, int(day["index"])) { skipped += 1; }
        elif rating or (checked > 0 and checked == len(day["exercises"])) { done += 1; }
        elif checked > 0 { started += 1; }
    }
    return {"planned": planned, "done": done, "started": started, "skipped": skipped,
        "easy": ratings["easy"], "right": ratings["right"], "hard": ratings["hard"]};
}

def checkin_step(week: dict[str, any]) -> int {
    answer = week.get("checkin", {}).get("answer", "");
    return -1 if answer == "too_hard" else (1 if answer == "too_easy" else 0);
}

# Starting difficulty for the week after this one: saved ratings plus one check-in step.
def next_offsets(week: dict[str, any]) -> dict[str, int] {
    step = checkin_step(week);
    level = week["offsets"];
    return {"strength": max(-4, min(4, level["strength"] + step)), "cardio": max(-4, min(4, level["cardio"] + step))};
}

def checkin_note(week: dict[str, any]) -> str {
    answer = week.get("checkin", {}).get("answer", "");
    if not answer { return ""; }
    after = next_offsets(week);
    if answer == "working" { return "Next week keeps the difficulty your ratings saved."; }
    if after == week["offsets"] { return "Next week stays at the " + ("easiest" if answer == "too_hard" else "hardest") + " level Stride offers."; }
    if answer == "too_hard" { return "Next week starts a step easier: 1 fewer rep per set and 2 fewer cardio minutes."; }
    return "Next week starts a step harder: 1 more rep per set and 2 more cardio minutes.";
}
