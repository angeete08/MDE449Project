"""Server-side planning rules. JSON dictionaries are the browser boundary."""
import copy;
import random;
import from datetime { date, timedelta }
import from uuid { uuid4, UUID }

import from planning_rules { validate_profile, generate_week, meal_catalog }
import from workout_rules { completed_indices }
import from routine_rules { routine_week }
import from plan_changes { apply_changes, clean_changes, is_skipped, swap_options }
import from weekly_checkin { CHECKIN_ANSWERS, next_offsets }

def meal_ideas(diet: str, calories: int) -> list[dict[str, any]] {
    target = max(250, min(700, calories // 4));
    pool = meal_catalog(diet);
    preferred = [meal for meal in pool if abs(meal["calories"] - target) <= 220];
    choices = preferred if len(preferred) >= 3 else pool;
    available = copy.deepcopy(choices);
    selected: list[dict[str, any]] = [];
    while len(selected) < 3 {
        index = int(random.random() * len(available));
        selected.append(available.pop(index));
    }
    return selected;
}

def validate_meals(diet: str, meals: any) -> list[dict[str, any]] {
    if not isinstance(meals, list) or len(meals) != 3 { raise ValueError("Invalid saved meals."); }
    catalog = meal_catalog(diet);
    cleaned: list[dict[str, any]] = [];
    names: list[str] = [];
    for meal in meals {
        if not isinstance(meal, dict) or meal.get("name") in names { raise ValueError("Invalid saved meals."); }
        candidates = [item for item in catalog if item["name"] == meal.get("name")];
        if len(candidates) != 1 or meal.get("calories") != candidates[0]["calories"] or meal.get("detail") != candidates[0]["detail"] { raise ValueError("Invalid saved meals."); }
        names.append(meal["name"]);
        cleaned.append(copy.deepcopy(candidates[0]));
    }
    return cleaned;
}

def:pub meal_video(meal: str, detail: str) -> dict[str, any] {
    videos = {
        "Greek yogurt oat bowl": ("2vMCN-2v578", "Greek Yogurt Oatmeal Recipe", "101,321 views"),
        "Chickpea quinoa salad": ("uQ-G9Hb-H8s", "Quinoa and Chickpea salad Recipe | High Protein Vegetarian and Vegan Meal Ideas", "54,190 views"),
        "Tofu vegetable stir-fry": ("Cr4kg0jzdG4", "Sweet and sour Tofu recipe | Chilly Tofu recipe | Tofu With Stir Fry vegetable | Tofu recipe", "3,514,820 views"),
        "Lentil grain bowl": ("eQ4WNVopXV8", "Chicken And Berry Grain Bowl By Jamie Oliver", "30,161 views"),
        "Black bean sweet potato bowl": ("VWaSVPiZqD4", "Easy Black Bean & Sweet Potato Burrito Bowl Recipe | Delicious & Healthy", "214 views"),
        "Edamame soba salad": ("6PeG45T4qg8", "The Kyoto - Chicken Soba Salad", "73,162 views"),
        "Spinach egg skillet": ("BWmNcg8npqQ", "Spinach and Mushroom Egg Skillet | Quick & Easy ONE-PAN Recipe", "26,796 views"),
        "Spinach and egg skillet": ("BWmNcg8npqQ", "Spinach and Mushroom Egg Skillet | Quick & Easy ONE-PAN Recipe", "26,796 views"),
        "Chicken avocado salad": ("rzlqkJf0Wus", "Perfect CHICKEN MANGO and AVOCADO SALAD + Easy Dressing", "3,356,394 views"),
        "Salmon broccoli plate": ("XKH-F_T0-Vc", "Salmon and Broccoli Quiche Recipe", "100,329 views"),
        "Salmon with broccoli": ("PdqgZz5qnJc", "How to Make One-Pan Roasted Salmon with Broccoli and Red Potatoes", "72,353 views"),
        "Turkey lettuce wraps": ("JqtWfNBBFHY", "Turkey Club Lettuce Wraps", "56,602 views"),
        "Shrimp cauliflower rice": ("Zi6oov9ur5U", "Cauliflower Shrimp Fried Rice", "149,955 views"),
        "Greek chicken salad": ("Zh9lPzgbzJU", "Creamy chicken salad recipe with Greek yogurt dressing", "1,856,821 views"),
        "Cottage cheese berry bowl": ("ta9lWW1BOiA", "My VIRAL Cottage Cheese Bowl That Blew Up The Internet", "1,150,315 views"),
        "Chicken rice bowl": ("Sw_FsOnLuCg", "Vietnamese Lemongrass Grilled Chicken Rice Bowl", "474,040 views"),
        "Turkey lentil chili": ("z5Z2SYbMQ7E", "Turkey Lentil Chili in the Slow Cooker | Fall Recipe", "6,493 views"),
        "Tuna white bean salad": ("GXUx0eCzhpU", "Spanish White Bean & Tuna Salad | Heart-Healthy 10 Minute Recipe", "34,538 views"),
        "Salmon quinoa bowl": ("o0g_PalCTfE", "Vibrant Mediterranean Roasted Salmon and Vegetable Quinoa Bowl", "23,644 views"),
        "Egg cottage cheese toast": ("CVRFSvMrP5E", "Cottage Cheese Bread! High Protein, No Flour!", "445,625 views"),
        "Peanut butter overnight oats": ("YIS9Y1xqGdQ", "Peanut Butter Overnight Oats | Minimalist Baker Recipes", "354,355 views"),
        "Chicken grain bowl": ("yiqjzJA_VKo", "Southwest Chicken Grain Bowl", "33,356 views"),
        "Bean vegetable tacos": ("JlrVEPbLc_A", "Vegetarian Crunchy Black Bean Tacos", "109,551 views"),
        "Bean and vegetable tacos": ("JlrVEPbLc_A", "Vegetarian Crunchy Black Bean Tacos", "109,551 views"),
        "Turkey hummus wrap": ("Zy1WXNLu9aM", "Easy Turkey & Veggie Hummus Wrap", "5,498 views"),
        "Salmon sweet potato plate": ("ODE0tjJV6yc", "Cook This Amazing Salmon & Sweet Potato Plate", "3,324 views"),
        "Vegetable egg fried rice": ("g1MFKoAj0wQ", "Vegetable Fried Rice | Egg Fried Rice Recipe", "77,195 views")
    };
    video = videos.get(meal);
    if not video { return {"url": "https://www.youtube.com/results?search_query=" + meal, "thumbnail": "", "fallback": "", "title": meal, "views": ""}; }
    video_id = video[0];
    return {"url": "https://www.youtube.com/watch?v=" + video_id, "thumbnail": "https://i.ytimg.com/vi/" + video_id + "/maxresdefault.jpg", "fallback": "https://i.ytimg.com/vi/" + video_id + "/hqdefault.jpg", "title": video[1], "views": video[2]};
}

def monday(value: str = "") -> str {
    day = date.fromisoformat(value) if value else date.today();
    return (day - timedelta(days=day.weekday())).isoformat();
}

def offsets(value: dict[str, any]) -> dict[str, any] {
    result: dict[str, any] = {};
    for key in ["strength", "cardio"] {
        number = value.get(key);
        if not isinstance(number, int) or isinstance(number, bool) or abs(number) > 4 { raise ValueError("Invalid saved difficulty."); }
        result[key] = number;
    }
    return result;
}

def date_plan(plan: list[dict[str, any]], start: str) -> list[dict[str, any]] {
    for (i, day) in enumerate(plan) { day["date"] = (date.fromisoformat(start) + timedelta(days=i)).isoformat(); }
    return plan;
}

def memory_note(week: dict[str, any]) -> str {
    start = week["starting_offsets"];
    source = week["source_week"];
    prefix = "Starting baseline. ";
    if source { prefix = "Based on your saved difficulty at the end of the week of " + source + ". "; }
    if week["legacy_dates"] { prefix = "Imported older plan: dates were assigned during migration, not recorded originally. Legacy shared difficulty was retained for both training types. "; }
    return prefix + "Strength starts at " + str(10 + start["strength"]) + " reps per set; cardio starts at " + str(20 + start["cardio"] * 2) + " minutes. Previous ratings are not counted again.";
}

def make_state(p: dict[str, any], start_date: str = "", inherited: dict[str, any] | None = None, source_week: str = "") -> dict[str, any] {
    clean = validate_profile(p);
    start = monday(start_date);
    level = offsets(inherited) if inherited is not None else {"strength": 0, "cardio": 0};
    return {"schema_version": 2, "week_id": str(uuid4()), "start_date": start, "end_date": (date.fromisoformat(start) + timedelta(days=6)).isoformat(), "source_week": source_week, "legacy_dates": False, "profile": clean, "offsets": level, "starting_offsets": copy.deepcopy(level), "feedback": {}, "plan": date_plan(generate_week(clean, level["strength"], level["cardio"]), start), "meals": meal_ideas(clean["diet"], clean["calories"]), "history": []};
}

# The generated week before this week's swaps, moves and skips.
def base_plan(week: dict[str, any], level: dict[str, any]) -> list[dict[str, any]] {
    if "routine" in week { return date_plan(routine_week(week["profile"], week["routine"], level["strength"], level["cardio"]), week["start_date"]); }
    return date_plan(generate_week(week["profile"], level["strength"], level["cardio"]), week["start_date"]);
}

# A snapshot has no nested history. Old workout amounts are retained exactly.
def validate_week(state: dict[str, any], migration_date: str = "") -> dict[str, any] {
    profile = validate_profile(state.get("profile", {}));
    legacy = "schema_version" not in state;
    level: dict[str, any] = {};
    if legacy {
        old_offset = state.get("offset", 0);
        level = offsets({"strength": old_offset, "cardio": old_offset});
    } else {
        if state.get("schema_version") != 2 { raise ValueError("Unsupported saved data version."); }
        level = offsets(state.get("offsets", {}));
    }
    clean = make_state(profile, migration_date, level);
    if legacy { clean["legacy_dates"] = True; }
    else {
        start = state.get("start_date", "");
        if not isinstance(start, str) or not start or monday(start) != start { raise ValueError("Invalid week start date."); }
        week_id = state.get("week_id", "");
        if not isinstance(week_id, str) or str(UUID(week_id)) != week_id { raise ValueError("Invalid week ID."); }
        source = state.get("source_week", "");
        if source and (not isinstance(source, str) or monday(source) != source or source >= start) { raise ValueError("Invalid source week."); }
        if not isinstance(state.get("legacy_dates"), bool) { raise ValueError("Invalid migration flag."); }
        clean = make_state(profile, start, level, source);
        clean["week_id"] = week_id;
        clean["starting_offsets"] = offsets(state.get("starting_offsets", {}));
        clean["legacy_dates"] = state["legacy_dates"];
    }
    if "routine" in state {
        if not isinstance(state["routine"], dict) { raise ValueError("Invalid saved routine."); }
        settings = {key: state["routine"].get(key) for key in ["weekdays", "region", "minutes"]};
        for key in ["goal_note", "constraints"] {
            value = state["routine"].get(key, "");
            if not isinstance(value, str) or len(value) > 1000 { raise ValueError("Invalid routine note."); }
            if value { settings[key] = value; }
        }
        clean["routine"] = settings;
        clean["plan"] = base_plan(clean, level);
    }
    if "changes" in state {
        changes = clean_changes(state["changes"], clean["plan"]);
        if changes {
            clean["plan"] = apply_changes(clean["plan"], changes);
            clean["changes"] = changes;
        }
    }
    feedback = state.get("feedback", {});
    plan = state.get("plan", []);
    if not isinstance(feedback, dict) or not isinstance(plan, list) or len(plan) != 7 { raise ValueError("Invalid saved week."); }
    for (i, day) in enumerate(clean["plan"]) {
        old = plan[i];
        if not isinstance(old, dict) or old.get("day") != day["day"] or old.get("rest") != day["rest"] or old.get("title") != day["title"] { raise ValueError("Invalid saved workout."); }
        exercises = old.get("exercises", []);
        if not isinstance(exercises, list) or len(exercises) != len(day["exercises"]) { raise ValueError("Invalid saved exercises."); }
        for (j, exercise) in enumerate(day["exercises"]) {
            stored = exercises[j];
            if not isinstance(stored, dict) or stored.get("name") != exercise["name"] { raise ValueError("Invalid saved exercise."); }
            metric = "duration" if "duration" in exercise else "reps";
            value = stored.get(metric);
            low = (5 if j == 1 or "routine" in clean else 10) if metric == "duration" else 6;
            high = (5 if j == 1 else (123 if "routine" in clean else 40)) if metric == "duration" else 16;
            if not isinstance(value, int) or isinstance(value, bool) or not low <= value <= high { raise ValueError("Invalid saved exercise amount."); }
            if "sets" in exercise and stored.get("sets") != exercise["sets"] { raise ValueError("Invalid saved sets."); }
            exercise[metric] = value;
        }
    }
    for (key, rating) in feedback.items() {
        if key not in [str(i) for i in range(7)] or rating not in ["easy", "right", "hard"] or clean["plan"][int(key)]["rest"] { raise ValueError("Invalid saved feedback."); }
    }
    saved_meals = state.get("meals", []);
    clean["meals"] = meal_ideas(profile["diet"], profile["calories"]) if legacy and not saved_meals else validate_meals(profile["diet"], saved_meals);
    clean["feedback"] = copy.deepcopy(feedback);
    if "completed" in state {
        done = state["completed"];
        if not isinstance(done, dict) { raise ValueError("Invalid exercise completions."); }
        for (key, values) in done.items() {
            if key not in [str(i) for i in range(7)] or not isinstance(values, list) {
                raise ValueError("Invalid exercise completion day.");
            }
            for value in values {
                if not isinstance(value, int) or isinstance(value, bool) or value not in range(len(clean["plan"][int(key)]["exercises"])) {
                    raise ValueError("Invalid exercise completion.");
                }
            }
            if len(values) != len(set(values)) { raise ValueError("Duplicate exercise completion."); }
        }
        clean["completed"] = copy.deepcopy(done);
    }
    if "checkin" in state {
        checkin = state["checkin"];
        if not isinstance(checkin, dict) or set(checkin) != {"answer", "date"} or checkin["answer"] not in CHECKIN_ANSWERS
            or not isinstance(checkin["date"], str) or not clean["start_date"] <= checkin["date"] <= clean["end_date"] {
            raise ValueError("Invalid weekly check-in.");
        }
        date.fromisoformat(checkin["date"]);
        clean["checkin"] = {"answer": checkin["answer"], "date": checkin["date"]};
    }
    for index in clean.get("changes", {}).get("skipped", []) {
        if str(index) in feedback or completed_indices(clean, clean["plan"][index]) { raise ValueError("A logged workout cannot be skipped."); }
    }
    clean["memory_note"] = memory_note(clean);
    del clean["history"];
    return clean;
}

def validate_state(state: dict[str, any], migration_date: str = "") -> dict[str, any] {
    clean = validate_week(state, migration_date);
    history = state.get("history", []);
    if not isinstance(history, list) { raise ValueError("Invalid saved history."); }
    clean["history"] = [];
    seen: list[str] = [];
    previous = "";
    for item in history {
        if not isinstance(item, dict) or "history" in item { raise ValueError("Invalid history snapshot."); }
        week = validate_week(item);
        if week["week_id"] in seen or week["start_date"] >= clean["start_date"] or (previous and week["start_date"] <= previous) { raise ValueError("Duplicate or unordered history."); }
        seen.append(week["week_id"]);
        previous = week["start_date"];
        clean["history"].append(week);
    }
    if clean["week_id"] in seen { raise ValueError("Duplicate current week."); }
    # Retain plans accidentally advanced into the future by older versions.
    # Omit the optional field when empty to preserve existing saved snapshots.
    upcoming = state.get("upcoming", []);
    if not isinstance(upcoming, list) { raise ValueError("Invalid upcoming weeks."); }
    future: list[dict[str, any]] = [];
    previous = str(clean["start_date"]);
    for item in upcoming {
        if not isinstance(item, dict) or "history" in item or "upcoming" in item { raise ValueError("Invalid upcoming snapshot."); }
        week = validate_week(item);
        if week["week_id"] in seen or week["week_id"] == clean["week_id"] or week["start_date"] <= previous { raise ValueError("Duplicate or unordered upcoming weeks."); }
        seen.append(str(week["week_id"]));
        previous = str(week["start_date"]);
        future.append(week);
    }
    if future { clean["upcoming"] = future; }
    return clean;
}

# Calendar navigation is separate from sequential creation used by the legacy UI.
# This function is idempotent for the same week and never discards a saved week.
def current_week_state(profile: dict[str, any], previous: dict[str, any], today: str) -> dict[str, any] {
    target = monday(today);
    old = validate_state(previous);
    weeks = old.pop("history") as list[dict[str, any]];
    weeks.extend(old.pop("upcoming", []) as list[dict[str, any]]);
    weeks.append(old);
    weeks.sort(key=lambda (week: dict[str, any]) { return str(week["start_date"]); });
    past = [week for week in weeks if str(week["start_date"]) < target];
    future = [week for week in weeks if str(week["start_date"]) > target];
    matches = [week for week in weeks if week["start_date"] == target];
    selected: dict[str, any] = {};
    if matches {
        selected = matches[0];
    } else {
        # Never inherit difficulty from a week that has not happened yet.
        source = past[-1] if past else None;
        selected = make_state(profile, target, next_offsets(source) if source else None, str(source["start_date"]) if source else "");
        selected.pop("history");
    }
    selected["history"] = past;
    if future { selected["upcoming"] = future; }
    selected["memory_note"] = memory_note(selected);
    return selected;
}

def preview_week_state(profile: dict[str, any], previous: dict[str, any], today: str) -> dict[str, any] {
    current = current_week_state(profile, previous, today);
    target = (date.fromisoformat(str(current["start_date"])) + timedelta(days=7)).isoformat();
    for week in (current.get("upcoming", []) as list[dict[str, any]]) {
        if week["start_date"] == target { return copy.deepcopy(week); }
    }
    preview = make_state(profile, target, next_offsets(current), str(current["start_date"]));
    preview["memory_note"] = memory_note(preview);
    return preview;
}

def update_feedback(state: dict[str, any], index: int, rating: str) -> dict[str, any] {
    clean = validate_state(state);
    if not isinstance(index, int) or isinstance(index, bool) or not 0 <= index <= 6 or rating not in ["easy", "right", "hard"] { raise ValueError("Invalid workout feedback."); }
    key = str(index);
    if clean["plan"][index]["rest"] { raise ValueError("Choose a workout day."); }
    if key in clean["feedback"] { raise ValueError("This workout has already been logged."); }
    if is_skipped(clean, index) { raise ValueError("Undo the skip before rating this workout."); }
    kind = "cardio" if clean["plan"][index]["title"] == "Cardio & mobility" else "strength";
    delta = 1 if rating == "easy" else (-1 if rating == "hard" else 0);
    before = clean["offsets"][kind];
    clean["offsets"][kind] = max(-4, min(4, before + delta));
    if before != clean["offsets"][kind] {
        updated = apply_changes(base_plan(clean, clean["offsets"]), clean.get("changes", {}));
        for i in range(index + 1, 7) {
            same_kind = (updated[i]["title"] == "Cardio & mobility") == (kind == "cardio");
            if not updated[i]["rest"] and same_kind and str(i) not in clean["feedback"] and not completed_indices(clean, clean["plan"][i]) { clean["plan"][i] = updated[i]; }
        }
    }
    clean["feedback"][key] = rating;
    return clean;
}

# Edits to the current week only. Each returns a fully validated copy; logged work never changes.
def open_workout(state: dict[str, any], index: int) -> dict[str, any] {
    if not isinstance(index, int) or isinstance(index, bool) or index not in range(7) or state["plan"][index]["rest"] { raise ValueError("Choose a workout day."); }
    if str(index) in state["feedback"] { raise ValueError("This workout has already been logged."); }
    return state["plan"][index];
}

def with_changes(clean: dict[str, any], changes: dict[str, any]) -> dict[str, any] {
    base = base_plan(clean, clean["offsets"]);
    checked = clean_changes(changes, base);
    plan = apply_changes(base, checked);
    # Each workout keeps its saved amounts, wherever it now sits.
    slots = checked.get("slots", list(range(7)));
    old_slots = clean.get("changes", {}).get("slots", list(range(7)));
    for (i, day) in enumerate(plan) {
        saved = clean["plan"][old_slots.index(slots[i])];
        for (j, exercise) in enumerate(day["exercises"]) {
            metric = "duration" if "duration" in exercise else "reps";
            exercise[metric] = saved["exercises"][j][metric];
        }
    }
    # Pin legacy rating-implied completion before any day is rearranged.
    done = {str(d["index"]): completed_indices(clean, d) for d in clean["plan"]};
    result: dict[str, any] = {**clean, "plan": plan, "completed": done, "changes": checked};
    return validate_state(result);
}

def swap_exercise(state: dict[str, any], index: int, exercise: int, name: str, today: str) -> dict[str, any] {
    clean = validate_state(state);
    day = open_workout(clean, index);
    if day["date"] < today { raise ValueError("Move a missed workout to another day before swapping its exercises."); }
    if not isinstance(exercise, int) or isinstance(exercise, bool) or exercise not in range(len(day["exercises"])) { raise ValueError("Choose a valid exercise."); }
    if exercise in completed_indices(clean, day) { raise ValueError("Completed exercises stay unchanged."); }
    names = [e["name"] for e in day["exercises"]];
    if name not in swap_options(names[exercise], names) { raise ValueError("Choose a listed alternative exercise."); }
    changes = copy.deepcopy(clean.get("changes", {}));
    swaps = changes.get("swaps", {});
    swaps[str(index)] = {**swaps.get(str(index), {}), str(exercise): name};
    changes["swaps"] = swaps;
    return with_changes(clean, changes);
}

def move_workout(state: dict[str, any], index: int, target: int, today: str) -> dict[str, any] {
    clean = validate_state(state);
    day = open_workout(clean, index);
    if completed_indices(clean, day) { raise ValueError("A started workout stays on its day."); }
    if not isinstance(target, int) or isinstance(target, bool) or target not in range(7) or not clean["plan"][target]["rest"] { raise ValueError("Choose a rest day this week."); }
    if clean["plan"][target]["date"] < today { raise ValueError("Choose today or a later rest day."); }
    changes = copy.deepcopy(clean.get("changes", {}));
    slots = changes.get("slots", list(range(7)));
    (slots[index], slots[target]) = (slots[target], slots[index]);
    changes["slots"] = slots;
    swaps = changes.get("swaps", {});
    if str(index) in swaps { swaps[str(target)] = swaps.pop(str(index)); }
    changes["swaps"] = swaps;
    changes["skipped"] = [i for i in changes.get("skipped", []) if i != index];
    return with_changes(clean, changes);
}

def skip_workout(state: dict[str, any], index: int, skipped: bool) -> dict[str, any] {
    clean = validate_state(state);
    day = open_workout(clean, index);
    if not isinstance(skipped, bool) { raise ValueError("Choose skip or undo."); }
    if skipped and completed_indices(clean, day) { raise ValueError("A started workout cannot be skipped."); }
    changes = copy.deepcopy(clean.get("changes", {}));
    others = [i for i in changes.get("skipped", []) if i != index];
    changes["skipped"] = others + [index] if skipped else others;
    return with_changes(clean, changes);
}

def save_checkin(state: dict[str, any], answer: str, today: str) -> dict[str, any] {
    clean = validate_state(state);
    if answer not in CHECKIN_ANSWERS { raise ValueError("Choose a check-in answer."); }
    if not clean["start_date"] <= today <= clean["end_date"] { raise ValueError("Check in during this week."); }
    return validate_state({**clean, "checkin": {"answer": answer, "date": today}});
}

def:pub create_plan(profile: dict[str, any], previous: dict[str, any] | None = None, start_date: str = "") -> dict[str, any] {
    try {
        state = make_state(profile, start_date);
        if previous {
            old = validate_state(previous, start_date);
            next_start = (date.fromisoformat(old["start_date"]) + timedelta(days=7)).isoformat();
            state = current_week_state(profile, old, next_start);
        }
        state["memory_note"] = memory_note(state);
        return {"ok": True, "state": state, "message": "New week ready. Previous workouts are archived and difficulty is carried forward." if previous else "Your first week is ready."};
    } except (ValueError, TypeError, KeyError, IndexError, AttributeError, OverflowError) as error { return {"ok": False, "message": str(error)}; }
}

def:pub submit_feedback(state: dict[str, any], index: int, rating: str) -> dict[str, any] {
    try {
        updated = update_feedback(state, index, rating);
        return {"ok": True, "state": updated, "message": "Workout logged. Only later unlogged workouts of the same type may change. Your saved difficulty will carry into the next week."};
    } except (ValueError, TypeError, KeyError, IndexError, AttributeError, OverflowError) as error { return {"ok": False, "message": str(error)}; }
}

def:pub restore_plan(state: dict[str, any], migration_date: str = "") -> dict[str, any] {
    try { return {"ok": True, "state": validate_state(state, migration_date), "message": "Your current week and workout history are restored."}; }
    except (ValueError, TypeError, KeyError, IndexError, AttributeError, OverflowError) { return {"ok": False, "message": "Saved data could not be restored. It has not been overwritten. Retry loading, or explicitly clear saved data to start over."}; }
}
